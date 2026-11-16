-module(crash_log).

%% Every time a supervised process dies abnormally, one line in
%% data/crashes.log (the crash_log `file' setting overrides the path), for
%% /crashes and crash_sensor.
%%
%% The supervisor reports are taken from OTP's logger: install/0 (from
%% inky_app:start/2) adds this module as a logger handler, and log/2 keeps
%% the four kinds that say a process went down:
%%
%%   crash        child_terminated: a child exited abnormally and was restarted
%%                (or not, if transient/temporary)
%%   start_error  a child's start_link failed
%%   gave_up      the supervisor hit its restart intensity and stopped itself
%%   read_failed  not from logger: inky_sensor_server, when a sensor's reads
%%                start failing (once a streak, so a sensor whose hardware is
%%                missing costs one line, not one a poll)
%%
%% That covers every supervisor in the VM (pe4kin's, gun's and Mnesia's too),
%% with no change to the modules being watched. A clean `shutdown' or
%% `normal' exit isn't a report, so restarts by make hot don't count.
%%
%% log/2 runs in the supervisor that is reporting, so it is cheap and never
%% raises (logger would drop a handler that crashed). A line is
%% "Unix\tKind\tSupervisor\tChild\tReason", the reason printed depth-limited
%% on one line. Past ?MAX_BYTES (1MB) the older half is dropped.

-export([install/0, uninstall/0, record/4, read/0, path/0]).
%% logger handler
-export([log/2]).
%% Pure, or given the path, for tests.
-export([event/1, line/1, parse/1, read/1, record/2, since/2, by_child/1, buckets/4,
         is_crash/1]).

-define(HANDLER, inky_crash_log).
-define(MAX_BYTES, 1000000).
-define(REASON_CHARS, 300).
-define(DEPTH, 12).

-type entry() :: #{at := integer(), kind := binary(), sup := binary(),
                   child := binary(), reason := binary()}.
-export_type([entry/0]).

%% Idempotent, so an application restart in the same VM doesn't fail.
-spec install() -> ok.
install() ->
    case logger:add_handler(?HANDLER, ?MODULE, #{level => error, config => #{file => path()}}) of
        ok -> ok;
        {error, {already_exist, _}} -> ok;
        {error, Reason} -> io:format("CRASH LOG: not installed: ~p~n", [Reason])
    end.

-spec uninstall() -> ok.
uninstall() ->
    _ = logger:remove_handler(?HANDLER),
    ok.

log(Event, #{config := #{file := Path}}) ->
    try event(Event) of
        {ok, Entry} -> record(Path, Entry);
        ignore -> ok
    catch _:_ -> ok
    end;
log(_, _) ->
    ok.

%% From inky's own code (inky_sensor_server); never fails the caller.
-spec record(binary(), term(), term(), term()) -> ok.
record(Kind, Sup, Child, Reason) ->
    try record(path(), entry(erlang:system_time(second), Kind, Sup, Child, Reason))
    catch _:_ -> ok
    end.

-spec record(file:filename(), entry()) -> ok.
record(Path, Entry) ->
    case filelib:ensure_dir(Path) of
        ok ->
            _ = file:write_file(Path, line(Entry), [append]),
            prune(Path);
        _ ->
            ok
    end,
    ok.

-spec path() -> file:filename().
path() ->
    inky_env:get([crash_log, file], filename:join(track:data_dir(), "crashes.log")).

-spec read() -> [entry()].
read() ->
    read(path()).

-spec read(file:filename()) -> [entry()].
read(Path) ->
    case file:read_file(Path) of
        {ok, Bin} -> parse(Bin);
        {error, _} -> []
    end.

%%--------------------------------------------------------------------
%% Pure

%% A logger event => the entry it stands for, if it's a supervisor's report
%% of a process going down.
-spec event(logger:log_event()) -> {ok, entry()} | ignore.
event(#{msg := {report, #{label := {supervisor, Context}, report := Report}}, meta := Meta})
  when is_list(Report) ->
    case kind(Context) of
        undefined -> ignore;
        Kind ->
            At = case Meta of
                     #{time := Us} when is_integer(Us) -> Us div 1000000;
                     _ -> erlang:system_time(second)
                 end,
            {ok, entry(At, Kind, proplists:get_value(supervisor, Report),
                       child_id(proplists:get_value(offender, Report)),
                       proplists:get_value(reason, Report))}
    end;
event(_) ->
    ignore.

kind(child_terminated) -> <<"crash">>;
kind(start_error) -> <<"start_error">>;
kind(shutdown) -> <<"gave_up">>;
kind(_) -> undefined.

child_id(Offender) when is_list(Offender) ->
    proplists:get_value(id, Offender, undefined);
child_id(#{id := Id}) -> Id;
child_id(Other) -> Other.

entry(At, Kind, Sup, Child, Reason) ->
    #{at => At, kind => Kind, sup => sup_name(Sup), child => term_text(Child),
      reason => string:slice(term_text(Reason), 0, ?REASON_CHARS)}.

sup_name({local, Name}) -> term_text(Name);
sup_name({global, Name}) -> term_text(Name);
sup_name(Pid) when is_pid(Pid) -> list_to_binary(pid_to_list(Pid));
sup_name(Other) -> term_text(Other).

%% One line, no tabs, valid UTF-8 whatever the term holds.
term_text(T) when is_atom(T) -> atom_to_binary(T);
term_text(T) when is_binary(T) -> clean(T);
term_text(T) ->
    clean(case unicode:characters_to_binary(io_lib:format("~0tP", [T, ?DEPTH])) of
              B when is_binary(B) -> B;
              _ -> list_to_binary(io_lib:format("~0P", [T, ?DEPTH]))
          end).

clean(Bin) ->
    Utf8 = case unicode:characters_to_binary(Bin) of
               B when is_binary(B) -> B;
               _ -> unicode:characters_to_binary(Bin, latin1)
           end,
    re:replace(Utf8, "[\\t\\r\\n]+", " ", [global, unicode, {return, binary}]).

-spec line(entry()) -> iodata().
line(#{at := At, kind := Kind, sup := Sup, child := Child, reason := Reason}) ->
    [integer_to_binary(At), $\t, Kind, $\t, Sup, $\t, Child, $\t, Reason, $\n].

%% Lines that don't parse (a write cut short) are skipped.
-spec parse(binary()) -> [entry()].
parse(Bin) ->
    lists:flatmap(fun(Line) ->
                          try
                              [A, K, S, C, R] = binary:split(Line, <<"\t">>, [global]),
                              [#{at => binary_to_integer(A), kind => K, sup => S,
                                 child => C, reason => R}]
                          catch error:_ -> []
                          end
                  end, binary:split(Bin, <<"\n">>, [global, trim_all])).

-spec since([entry()], integer()) -> [entry()].
since(Entries, From) ->
    [E || #{at := At} = E <- Entries, At >= From].

%% A process going down, as opposed to a sensor's read failing.
-spec is_crash(entry()) -> boolean().
is_crash(#{kind := <<"read_failed">>}) -> false;
is_crash(_) -> true.

%% [{Child, Sup, Count, Last}], the most first, Last being the newest entry.
-spec by_child([entry()]) -> [{binary(), binary(), pos_integer(), entry()}].
by_child(Entries) ->
    Grouped = lists:foldl(fun(#{child := C, sup := S, at := At} = E, Acc) ->
                                  maps:update_with({C, S},
                                                   fun({N, #{at := A0} = L}) when A0 > At -> {N + 1, L};
                                                      ({N, _}) -> {N + 1, E}
                                                   end, {1, E}, Acc)
                          end, #{}, Entries),
    Rows = [{C, S, N, L} || {{C, S}, {N, L}} <- maps:to_list(Grouped)],
    lists:sort(fun({C1, _, N1, #{at := A1}}, {C2, _, N2, #{at := A2}}) ->
                       {N1, A1, C2} >= {N2, A2, C1}
               end, Rows).

%% `N' equal slices of From..To, each {Crashes, ReadFailures}.
-spec buckets([entry()], integer(), integer(), pos_integer()) ->
          [{non_neg_integer(), non_neg_integer()}].
buckets(Entries, From, To, N) ->
    Span = max(1, To - From),
    Counts = lists:foldl(
               fun(#{at := At} = E, Acc) when At >= From, At =< To ->
                       I = min(N - 1, (At - From) * N div Span),
                       {C, R} = maps:get(I, Acc, {0, 0}),
                       Acc#{I => case is_crash(E) of
                                     true -> {C + 1, R};
                                     false -> {C, R + 1}
                                 end};
                  (_, Acc) -> Acc
               end, #{}, Entries),
    [maps:get(I, Counts, {0, 0}) || I <- lists:seq(0, N - 1)].

%%--------------------------------------------------------------------

%% Over ?MAX_BYTES, keep the newer half of the lines. Written aside and
%% renamed over, so a crash part way leaves the old file whole.
prune(Path) ->
    case filelib:file_size(Path) > ?MAX_BYTES of
        false -> ok;
        true ->
            {ok, Bin} = file:read_file(Path),
            Lines = binary:split(Bin, <<"\n">>, [global, trim_all]),
            Keep = lists:nthtail(length(Lines) div 2, Lines),
            Tmp = iolist_to_binary([Path, ".tmp"]),
            ok = file:write_file(Tmp, [[L, $\n] || L <- Keep]),
            ok = file:rename(Tmp, Path)
    end.
