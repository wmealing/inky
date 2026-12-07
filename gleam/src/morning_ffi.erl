-module(morning_ffi).

%% morning.gleam's view of inky: its registered name, local time, settings,
%% the saved day, and the parts of the brief (weather, reminders, what
%% message_user sent). Nothing here raises: a part that can't be had is
%% empty, or an error the brief words.

-export([name/0, chat/1, owner/0, now_ms/0, seconds_today/0, today/0, clock/1,
         setting/2, enabled/0, hub_enabled/0, file/0, read_sent/1, write_sent/2,
         weather/0, reminders/1, recent/1, send/1, log/1]).

-define(DEFAULT_FILE, "data/morning.term").
-define(WEATHER_MS, 10000).

%% A Name(Message) is the atom the actor registers as.
name() -> morning.

%% The route context's chat (inky:route/3's #{chat := ...}).
chat(#{chat := Chat}) -> Chat.

owner() -> inky_telegram:owner().

now_ms() -> erlang:system_time(millisecond).

seconds_today() ->
    {_, Time} = calendar:local_time(),
    calendar:time_to_seconds(Time).

today() -> date().

%% "14:30", local, for a system time in seconds.
clock(Seconds) ->
    {_, {H, M, _}} = calendar:system_time_to_local_time(Seconds, second),
    iolist_to_binary(io_lib:format("~2..0B:~2..0B", [H, M])).

%% [morning, Key] as a binary, Default if unset.
setting(Key, Default) ->
    unicode:characters_to_binary(inky_env:get([morning, binary_to_atom(Key)], Default)).

enabled() ->
    inky_env:get([morning, enabled], true) =/= false.

hub_enabled() ->
    inky_env:get([morning, hub], true) =/= false.

file() ->
    unicode:characters_to_binary(inky_env:get([morning, file], ?DEFAULT_FILE)).

read_sent(File) ->
    case file:consult(File) of
        {ok, [{_, _, _} = Date]} -> {ok, Date};
        _ -> {error, nil}
    end.

write_sent(File, Date) ->
    Result = case filelib:ensure_dir(File) of
                 ok -> file:write_file(File, io_lib:format("~p.~n", [Date]));
                 E -> E
             end,
    case Result of
        ok -> {ok, nil};
        {error, Reason} -> {error, iolist_to_binary(io_lib:format("~p", [Reason]))}
    end.

weather() ->
    case inky_task:run(fun() -> weather_tool:dispatch(#{<<"day">> => <<"today">>}) end, ?WEATHER_MS) of
        {ok, Text} -> {ok, Text};
        {error, timeout} -> {error, <<"it took too long">>};
        {error, {crashed, _}} -> {error, <<"it failed">>}
    end.

%% The chat's reminders as {Due, What}, Due in system seconds.
reminders(Chat) ->
    try reminder_server:list(Chat) of
        All -> [{Due, What} || #{due := Due, what := What} <- All]
    catch
        exit:_ -> []
    end.

%% message_user:recent/1, [] if it isn't running.
recent(Since) ->
    try message_user:recent(Since)
    catch exit:_ -> []
    end.

send(Text) ->
    message_user:send(Text, <<"morning">>),
    nil.

log(Text) ->
    io:format("MORNING: ~ts~n", [Text]),
    nil.
