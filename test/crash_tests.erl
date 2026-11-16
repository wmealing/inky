-module(crash_tests).

-include_lib("eunit/include/eunit.hrl").

-behaviour(supervisor).
-export([init/1, start_child/1]).

tmp(Name) ->
    filename:join(os:getenv("TMPDIR", "/tmp"),
                  Name ++ "_" ++ integer_to_list(erlang:unique_integer([positive])) ++ ".log").

entry(At, Kind, Child) ->
    #{at => At, kind => Kind, sup => <<"some_sup">>, child => Child, reason => <<"boom">>}.

%%--------------------------------------------------------------------
%% crash_log: logger events

report(Context, Extra) ->
    #{level => error,
      msg => {report, #{label => {supervisor, Context},
                        report => [{supervisor, {local, track_source_sup}},
                                   {errorContext, Context},
                                   {reason, {timeout, {gen_server, call, [bluez]}}},
                                   {offender, [{pid, self()}, {id, track_bt},
                                               {mfargs, {track_bt, start_link, []}}]}
                                   | Extra]}},
      meta => #{time => 1700000000123456}}.

child_terminated_test() ->
    ?assertEqual({ok, #{at => 1700000000, kind => <<"crash">>, sup => <<"track_source_sup">>,
                        child => <<"track_bt">>,
                        reason => <<"{timeout,{gen_server,call,[bluez]}}">>}},
                 crash_log:event(report(child_terminated, []))).

kinds_test() ->
    ?assertMatch({ok, #{kind := <<"start_error">>}}, crash_log:event(report(start_error, []))),
    ?assertMatch({ok, #{kind := <<"gave_up">>}}, crash_log:event(report(shutdown, []))).

%% Progress reports and anything not from a supervisor aren't crashes.
ignored_test() ->
    ?assertEqual(ignore, crash_log:event(report(progress, []))),
    ?assertEqual(ignore, crash_log:event(#{level => error, msg => {string, "hi"}, meta => #{}})),
    ?assertEqual(ignore, crash_log:event(#{level => error, msg => {report, #{label => {proc_lib, crash}}},
                                            meta => #{}})).

%%--------------------------------------------------------------------
%% crash_log: the file

round_trip_test() ->
    Path = tmp("crash_log"),
    try
        ok = crash_log:record(Path, entry(100, <<"crash">>, <<"a">>)),
        ok = crash_log:record(Path, entry(200, <<"read_failed">>, <<"b">>)),
        ?assertEqual([entry(100, <<"crash">>, <<"a">>), entry(200, <<"read_failed">>, <<"b">>)],
                     crash_log:read(Path))
    after
        file:delete(Path)
    end.

%% A reason with tabs and newlines in it, or bytes that aren't UTF-8, still
%% makes one line.
one_line_test() ->
    {ok, E} = crash_log:event(
                #{msg => {report, #{label => {supervisor, child_terminated},
                                    report => [{supervisor, self()},
                                               {reason, <<"a\tb\nc", 255>>},
                                               {offender, [{id, {tuya, <<"plug">>}}]}]}},
                  meta => #{}}),
    Line = iolist_to_binary(crash_log:line(E)),
    ?assertEqual([E], crash_log:parse(Line)),
    ?assertEqual(<<"{tuya,<<\"plug\">>}">>, maps:get(child, E)).

skips_broken_lines_test() ->
    ?assertEqual([entry(1, <<"crash">>, <<"a">>)],
                 crash_log:parse(<<"1\tcrash\tsome_sup\ta\tboom\n17\tcra\nx\tcrash\ts\tc\tr\n">>)).

by_child_test() ->
    Es = [entry(1, <<"crash">>, <<"a">>), entry(5, <<"crash">>, <<"b">>),
          entry(3, <<"crash">>, <<"a">>), entry(2, <<"crash">>, <<"b">>),
          entry(4, <<"crash">>, <<"a">>), entry(9, <<"read_failed">>, <<"c">>)],
    ?assertMatch([{<<"a">>, _, 3, #{at := 4}}, {<<"c">>, _, 1, #{at := 9}} | _],
                 [R || {_, _, N, _} = R <- crash_log:by_child(Es), N =/= 2]),
    ?assertMatch([{<<"a">>, _, 3, _}, {<<"b">>, _, 2, #{at := 5}}, {<<"c">>, _, 1, _}],
                 crash_log:by_child(Es)).

buckets_test() ->
    Es = [entry(0, <<"crash">>, <<"a">>), entry(9, <<"crash">>, <<"a">>),
          entry(10, <<"read_failed">>, <<"b">>), entry(100, <<"crash">>, <<"a">>),
          entry(101, <<"crash">>, <<"a">>)],
    ?assertEqual([{2, 0}, {0, 1}, {0, 0}, {0, 0}, {0, 0}, {0, 0}, {0, 0}, {0, 0}, {0, 0}, {1, 0}],
                 crash_log:buckets(Es, 0, 100, 10)).

%% The handler itself, under a real supervisor: a child that dies is logged.
logger_handler_test() ->
    Path = tmp("crash_handler"),
    Id = list_to_atom("crash_tests_" ++ integer_to_list(erlang:unique_integer([positive]))),
    ok = logger:add_handler(Id, crash_log, #{level => error, config => #{file => Path}}),
    {ok, Sup} = supervisor:start_link(?MODULE, []),
    try
        [{_, Child, _, _}] = supervisor:which_children(Sup),
        Child ! crash,
        ?assertMatch([#{kind := <<"crash">>, child := <<"crash_tests_child">>,
                        reason := <<"crash_tests_boom">>} | _],
                     wait_for(Path, 50))
    after
        logger:remove_handler(Id),
        unlink(Sup),
        exit(Sup, shutdown),
        file:delete(Path)
    end.

wait_for(_Path, 0) -> [];
wait_for(Path, N) ->
    case [E || #{child := <<"crash_tests_child">>} = E <- crash_log:read(Path)] of
        [] -> receive after 20 -> wait_for(Path, N - 1) end;
        Es -> Es
    end.

init([]) ->
    {ok, {#{strategy => one_for_one, intensity => 5, period => 10},
          [#{id => crash_tests_child, start => {?MODULE, start_child, [x]}}]}}.

start_child(_) ->
    {ok, spawn_link(fun() -> receive crash -> exit(crash_tests_boom) end end)}.

%%--------------------------------------------------------------------
%% crash_chart and inky_png

png_test() ->
    C0 = inky_png:new(3, 2, {255, 255, 255}),
    C1 = inky_png:rect(C0, 1, 0, 5, 1, {1, 2, 3}),     %% clipped on the right
    C2 = inky_png:rect(C1, 2, 0, 1, 1, {9, 9, 9}),     %% over the first
    ?assertEqual({3, 2, <<0, 255, 255, 255, 1, 2, 3, 9, 9, 9,
                          0, 255, 255, 255, 255, 255, 255, 255, 255, 255>>},
                 decode(inky_png:encode(C2))).

text_test() ->
    ?assertEqual(17, inky_png:text_width("abc", 1)),
    {_, _, Raw} = decode(inky_png:encode(inky_png:text(inky_png:new(6, 7, {0, 0, 0}), 0, 0, 1,
                                                       {255, 255, 255}, "i"))),
    %% "I": the top row is 01110.
    ?assertMatch(<<0, 0, 0, 0, 255, 255, 255, 255, 255, 255, 255, 255, 255, 0, 0, 0, _/binary>>, Raw).

chart_test() ->
    Now = 1700000000,
    Es = [entry(Now - I * 3000, <<"crash">>, <<"track_bt">>) || I <- lists:seq(1, 20)]
        ++ [entry(Now - 500, <<"read_failed">>, <<"car_sensor">>), entry(1, <<"crash">>, <<"old">>)],
    Status = [{<<"inky">>, up, <<>>}, {<<"car_sensor">>, failing, <<"fail 3">>},
              {<<"track_bt">>, down, <<"restart">>}],
    {W, H, Raw} = decode(crash_chart:render(Es, Now - 2 * 86400, Now, Status)),
    ?assertEqual(800, W),
    ?assertEqual(H * (1 + 3 * W), byte_size(Raw)),
    Caption = crash_chart:caption(Es, Now - 2 * 86400, Now),
    ?assertMatch(<<"20 crashes and 1 sensor read failure in the last 2 days.\n"
                   "Last: track_bt (crash under some_sup) 50m ago: boom">>, Caption).

empty_chart_test() ->
    ?assertMatch({800, _, _}, decode(crash_chart:render([], 0, 86400, []))),
    ?assertEqual(<<"0 crashes and 0 sensor read failures in the last 1 day.">>,
                 crash_chart:caption([], 0, 86400)).

decode(<<137, "PNG", 13, 10, 26, 10, Chunks/binary>>) ->
    decode(Chunks, undefined, []).

decode(<<Len:32, Type:4/binary, Data:Len/binary, Crc:32, Rest/binary>>, Size, Idat) ->
    ?assertEqual(erlang:crc32([Type, Data]), Crc),
    case Type of
        <<"IHDR">> -> <<W:32, H:32, 8, 2, 0, 0, 0>> = Data, decode(Rest, {W, H}, Idat);
        <<"IDAT">> -> decode(Rest, Size, [Data | Idat]);
        <<"IEND">> -> {W, H} = Size, {W, H, zlib:uncompress(lists:reverse(Idat))}
    end.

%%--------------------------------------------------------------------
%% crash_command and crash_sensor

days_test() ->
    ?assertEqual({ok, 2}, crash_command:days(<<>>)),
    ?assertEqual({ok, 7}, crash_command:days(<<"7">>)),
    ?assertEqual({ok, 7}, crash_command:days(<<"7 days">>)),
    ?assertEqual({ok, 365}, crash_command:days(<<"999">>)),
    ?assertEqual(error, crash_command:days(<<"lots">>)).

not_ours_test() ->
    ?assertEqual(pass, crash_command:handle(<<"why did you crash?">>, #{})),
    ?assertEqual(pass, crash_command:handle(<<"/crashing">>, #{})).

sensor_test() ->
    Now = 10000,
    Es = [entry(Now - 10, <<"crash">>, <<"a">>), entry(Now - 20, <<"crash">>, <<"a">>),
          entry(Now - 30, <<"crash">>, <<"a">>), entry(Now - 40, <<"crash">>, <<"b">>),
          entry(Now - 5000, <<"crash">>, <<"b">>), entry(Now - 50, <<"read_failed">>, <<"c">>),
          entry(Now - 60, <<"gave_up">>, <<"d">>)],
    Reading = crash_sensor:summary(Es, Now),
    ?assertMatch([{<<"a">>, _, 3, _}, {<<"b">>, _, 1, _}, {<<"d">>, _, 1, _}],
                 maps:get(by_child, Reading)),
    ?assertMatch([{{crashing, <<"a">>}, <<"a has crashed 3 times", _/binary>>},
                  {{gave_up, <<"d">>, <<"some_sup">>}, _}],
                 crash_sensor:alerts(Reading, undefined)),
    ?assertEqual(<<"No process crashed in the last hour.">>,
                 crash_sensor:format(crash_sensor:summary([], Now))).
