-module(reminder_server).
-behaviour(gen_server).

%% Owns the reminders: stores them, and sends each one when it falls due.
%%
%% Kept in DETS (data/reminders.dets, the `reminders' setting `file'), so
%% they survive restarts and deploys. One timer is set for the soonest; when
%% it fires, everything due goes out. A reminder is deleted only once
%% Telegram has it -- a failed send is retried a minute later -- and one
%% that fell due while inky was down is sent at start, marked late.

-export([start_link/0, add/3, list/1, cancel/2]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2]).
-ifdef(TEST).
-export([due_text/3]).
-endif.

-define(TABLE, reminders).
-define(DEFAULT_FILE, "data/reminders.dets").
-define(RETRY_MS, 60000).
%% erlang:send_after/3 takes at most 2^32-1 ms (~49 days); wake and re-check.
-define(MAX_WAIT_MS, 86400000).
%% Later than this and the message says it is late.
-define(LATE_S, 120).

-type reminder() :: #{id := pos_integer(), chat := integer(), what := binary(),
                      due := integer(), created := integer()}.
-export_type([reminder/0]).

-record(state, {timer}).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

-spec add(integer(), binary(), integer()) -> {ok, reminder()} | {error, term()}.
add(Chat, What, Due) ->
    gen_server:call(?MODULE, {add, Chat, What, Due}).

%% A chat's reminders, soonest first.
-spec list(integer()) -> [reminder()].
list(Chat) ->
    gen_server:call(?MODULE, {list, Chat}).

%% By number, or by words from what it says. One match is cancelled; more
%% than one comes back for the user to choose between.
-spec cancel(integer(), pos_integer() | binary()) ->
          {ok, reminder()} | not_found | {ambiguous, [reminder()]}.
cancel(Chat, Which) ->
    gen_server:call(?MODULE, {cancel, Chat, Which}).

init([]) ->
    File = inky_env:get([reminders, file], ?DEFAULT_FILE),
    ok = filelib:ensure_dir(File),
    {ok, ?TABLE} = dets:open_file(?TABLE, [{file, File}, {type, set}, {repair, true}]),
    {ok, schedule(#state{}, 0)}.

handle_call({add, Chat, What, Due}, _From, S) ->
    R = #{id => next_id(), chat => Chat, what => What, due => Due, created => now_s()},
    case dets:insert(?TABLE, {maps:get(id, R), R}) of
        ok ->
            dets:sync(?TABLE),
            {reply, {ok, R}, schedule(S, 0)};
        Error ->
            {reply, Error, S}
    end;
handle_call({list, Chat}, _From, S) ->
    {reply, of_chat(Chat), S};
handle_call({cancel, Chat, Which}, _From, S) ->
    case matching(of_chat(Chat), Which) of
        [] -> {reply, not_found, S};
        [#{id := Id} = R] ->
            dets:delete(?TABLE, Id),
            dets:sync(?TABLE),
            {reply, {ok, R}, schedule(S, 0)};
        Several -> {reply, {ambiguous, Several}, S}
    end.

handle_cast(_Msg, S) ->
    {noreply, S}.

handle_info(fire, S) ->
    Now = now_s(),
    Due = [R || R = #{due := T} <- all(), T =< Now],
    Failed = [R || R <- Due, not send(R, Now)],
    {noreply, schedule(S#state{timer = undefined}, case Failed of [] -> 0; _ -> ?RETRY_MS end)};
handle_info(_Info, S) ->
    {noreply, S}.

terminate(_Reason, _S) ->
    dets:close(?TABLE).

%% Sent and deleted, or kept for the retry. Logged once Telegram has it
%% (a failed send is retried, and would be logged every minute).
send(#{id := Id, chat := Chat, what := What, due := Due}, Now) ->
    Text = due_text(What, Due, Now),
    case inky_telegram:send(Chat, Text) of
        ok ->
            conversation_log:record(#{answer => Text, by => <<"reminder">>, chat => Chat}),
            speech:announce(reminder, <<"Reminder: ", What/binary>>),
            dets:delete(?TABLE, Id),
            dets:sync(?TABLE),
            true;
        {error, _} ->
            false
    end.

due_text(What, Due, Now) when Now - Due > ?LATE_S ->
    iolist_to_binary(["Reminder (late, was due ", reminder:when_text(Due, Now), "): ", What]);
due_text(What, _Due, _Now) ->
    <<"Reminder: ", What/binary>>.

%% One timer, for the soonest reminder (or MinMs from now, after a failed
%% send, so a Telegram outage isn't hammered).
schedule(#state{timer = Old} = S, MinMs) ->
    Old =:= undefined orelse erlang:cancel_timer(Old),
    case [T || #{due := T} <- all()] of
        [] ->
            S#state{timer = undefined};
        Dues ->
            Wait = max(MinMs, (lists:min(Dues) - now_s()) * 1000),
            S#state{timer = erlang:send_after(min(max(Wait, 0), ?MAX_WAIT_MS), self(), fire)}
    end.

all() ->
    [R || {_, R} <- dets:match_object(?TABLE, '_')].

of_chat(Chat) ->
    lists:sort(fun(#{due := A}, #{due := B}) -> A =< B end,
               [R || R = #{chat := C} <- all(), C =:= Chat]).

matching(Rs, Id) when is_integer(Id) ->
    [R || R = #{id := I} <- Rs, I =:= Id];
matching(Rs, Words) ->
    Wanted = [W || W <- string:lexemes(string:lowercase(Words), " "), W =/= <<>>],
    [R || R = #{what := What} <- Rs,
          lists:all(fun(W) -> string:find(string:lowercase(What), W) =/= nomatch end, Wanted)].

%% Small numbers people can type: one more than the highest in use.
next_id() ->
    lists:max([0 | [Id || {Id, _} <- dets:match_object(?TABLE, '_')]]) + 1.

now_s() ->
    erlang:system_time(second).
