-module(todo_runner).
-behaviour(gen_server).

%% Runs the todo queue ("todo run"): ~/bin/process-todo.sh (the `todo'
%% setting `script'), which deploy links to todo/process-todo.sh. One run
%% at a time. It takes minutes, so it runs as a port and this server only
%% waits for it; inky answers "working on it" at once.
%%
%% When the script exits, the owner gets one message (message_user,
%% labelled "todo"): each item it took, with the Status line of its result
%% file (todo-results/<ts>.md), or "blocked" if it wrote todo-item-<ts>.md
%% instead, or that it failed and is still queued. A run past `timeout_min'
%% (default 120) is killed and said so.

-export([start_link/0, run/0, running/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2]).
%% Pure, for tests.
-export([parse_output/1, summary/3]).

-define(DEFAULT_SCRIPT, "~/bin/process-todo.sh").
-define(DEFAULT_TIMEOUT_MIN, 120).

-record(state, {port, os_pid, started, out = [], timer}).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

-spec run() -> ok | {error, {running, integer()} | {no_script, string()} | term()}.
run() ->
    gen_server:call(?MODULE, run, 10000).

%% {true, StartedAt} while a run is going.
-spec running() -> false | {true, integer()}.
running() ->
    gen_server:call(?MODULE, running, 10000).

init([]) ->
    process_flag(trap_exit, true),
    {ok, #state{}}.

handle_call(run, _From, #state{port = Port, started = Since} = S) when Port =/= undefined ->
    {reply, {error, {running, Since}}, S};
handle_call(running, _From, #state{port = undefined} = S) ->
    {reply, false, S};
handle_call(running, _From, #state{started = Since} = S) ->
    {reply, {true, Since}, S};
handle_call(run, _From, S) ->
    Script = script(),
    case filelib:is_regular(Script) of
        false ->
            {reply, {error, {no_script, Script}}, S};
        true ->
            try open_port({spawn_executable, Script},
                          [exit_status, stderr_to_stdout, binary, use_stdio,
                           {cd, inky_files:expand("~")}]) of
                Port ->
                    {os_pid, OsPid} = erlang:port_info(Port, os_pid),
                    Ms = inky_env:get([todo, timeout_min], ?DEFAULT_TIMEOUT_MIN) * 60000,
                    io:format("TODO: running ~ts (pid ~p)~n", [Script, OsPid]),
                    {reply, ok, S#state{port = Port, os_pid = OsPid, out = [],
                                        started = erlang:system_time(second),
                                        timer = erlang:send_after(Ms, self(), timeout)}}
            catch error:Reason ->
                {reply, {error, Reason}, S}
            end
    end;
handle_call(_Req, _From, S) ->
    {reply, {error, unknown_request}, S}.

handle_cast(_Msg, S) ->
    {noreply, S}.

handle_info({Port, {data, D}}, #state{port = Port, out = Out} = S) ->
    {noreply, S#state{out = [Out, D]}};
handle_info({Port, {exit_status, Code}}, #state{port = Port} = S) ->
    {noreply, finish(S, {exit, Code})};
handle_info(timeout, #state{port = Port, os_pid = OsPid} = S) when Port =/= undefined ->
    io:format("TODO: run timed out, killing ~p~n", [OsPid]),
    %% Its children first (the claude run), then the script itself.
    P = integer_to_list(OsPid),
    os:cmd("pkill -TERM -P " ++ P ++ "; kill -TERM " ++ P ++ " 2>/dev/null"),
    try port_close(Port) catch error:badarg -> ok end,
    {noreply, finish(S, timeout)};
handle_info({'EXIT', Port, _}, #state{port = Port} = S) ->
    {noreply, S};
handle_info(_Info, S) ->
    {noreply, S}.

terminate(_Reason, _S) ->
    ok.

finish(#state{out = Out, started = Started, timer = Timer}, How) ->
    is_reference(Timer) andalso erlang:cancel_timer(Timer),
    Output = iolist_to_binary(Out),
    io:format("TODO: run finished: ~p~n~ts~n", [How, Output]),
    Text = summary(parse_output(Output), How, erlang:system_time(second) - Started),
    message_user:send(Text, <<"todo">>),
    #state{}.

script() ->
    inky_files:expand(unicode:characters_to_list(inky_env:get([todo, script], ?DEFAULT_SCRIPT))).

%%--------------------------------------------------------------------
%% Reading the script's output
%%--------------------------------------------------------------------

%% #{items => [#{item, ts, result => {done, ResultPath} | failed}],
%%   empty => boolean(), note => binary() | undefined}, from lines like
%%   --- 2026-11-06-03-14-27: - [ ] fix the A&B thing
%%       done: /home/bot/inky-work/todo-results/2026-11-06-03-14-27.md (log ...)
%%       FAILED, left at the top of the queue; see ...
%%   Queue empty.
-spec parse_output(binary()) -> map().
parse_output(Output) ->
    Lines = binary:split(Output, <<"\n">>, [global]),
    {Items, Note} = lists:foldl(fun output_line/2, {[], undefined}, Lines),
    #{items => lists:reverse(Items),
      empty => lists:member(<<"Queue empty.">>, [string:trim(L) || L <- Lines]),
      note => Note}.

output_line(L, {Items, Note}) ->
    Opts = [unicode, {capture, all_but_first, binary}],
    case {re:run(L, "^--- (\\S+): (.*)$", Opts),
          re:run(L, "^\\s+done: (\\S+)", Opts),
          re:run(L, "^\\s+FAILED", Opts)} of
        {{match, [Ts, Item]}, _, _} ->
            {[#{ts => Ts, item => strip(Item), result => unknown} | Items], Note};
        {_, {match, [Path]}, _} -> {set_result(Items, {done, Path}), Note};
        {_, _, {match, _}} -> {set_result(Items, failed), Note};
        _ ->
            case re:run(L, "^(Error: .*|Another run is already .*)$", Opts) of
                {match, [N]} -> {Items, N};
                nomatch -> {Items, Note}
            end
    end.

set_result([I | Rest], R) -> [I#{result => R} | Rest];
set_result([], _R) -> [].

%% "- [ ] fix it." -> "fix it": the summary puts ": <status>" after it.
strip(<<"- [ ] ", Rest/binary>>) -> strip(Rest);
strip(I) -> string:trim(I, trailing, " .").

%% The message for a finished run. Each done item gets its result file's
%% "Status:" line, or "blocked" if the run wrote todo-item-<ts>.md.
-spec summary(map(), {exit, integer()} | timeout, integer()) -> binary().
summary(#{items := Items, empty := Empty, note := Note}, How, Secs) ->
    Head = case How of
               timeout -> ["Todo run stopped: it ran past the time limit (",
                           inky_fmt:duration(Secs), ")."];
               {exit, _} -> ["Todo run finished (", inky_fmt:duration(Secs), ")."]
           end,
    Lines = [item_line(I) || I <- Items],
    Tail = case {Items, Note, Empty} of
               {[], N, _} when is_binary(N) -> [N];
               {_, _, true} -> ["The queue is empty."];
               {_, _, false} -> ["Some todos are still queued: \"todo\" lists them."]
           end,
    unicode:characters_to_binary(lists:join("\n", [Head | Lines] ++ Tail)).

item_line(#{item := Item, ts := Ts, result := {done, Path}}) ->
    case {status(Path), blocked(Path, Ts)} of
        {_, true} -> ["- ", Item, ": blocked, needs you (", home(blocked_path(Path, Ts)), ")"];
        {undefined, _} -> ["- ", Item, ": finished, but wrote no result file"];
        {Status, _} -> ["- ", Item, ": ", Status, " (", home(Path), ")"]
    end;
item_line(#{item := Item, result := failed}) ->
    ["- ", Item, ": FAILED, still queued (see todo-log/)"];
item_line(#{item := Item}) ->
    ["- ", Item, ": stopped before it finished, still queued"].

%% "- Status: Done" in the result file -> <<"Done">>.
status(Path) ->
    case file:read_file(Path) of
        {ok, B} ->
            case re:run(B, "^- Status:\\s*(.+)$", [multiline, unicode, {capture, all_but_first, binary}]) of
                {match, [S]} -> string:trim(S);
                nomatch -> <<"done">>
            end;
        {error, _} -> undefined
    end.

blocked(Path, Ts) -> filelib:is_regular(blocked_path(Path, Ts)).

%% todo-results/<ts>.md -> todo-item-<ts>.md, beside todo-results/.
blocked_path(Path, Ts) ->
    filename:join(filename:dirname(filename:dirname(Path)),
                  <<"todo-item-", Ts/binary, ".md">>).

home(Path) ->
    Home = list_to_binary(inky_files:expand("~")),
    P = iolist_to_binary(Path),
    case string:prefix(P, Home) of
        nomatch -> P;
        Rest -> <<"~", Rest/binary>>
    end.
