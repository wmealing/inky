-module(ollama_worker_tests).

-include_lib("eunit/include/eunit.hrl").

msgs(N) -> [#{<<"n">> => I} || I <- lists:seq(1, N)].

%% The system prompt stays; the oldest of the rest go.
trim_keeps_system_and_newest_test() ->
    [S | Rest] = [system | msgs(50)],
    ?assertEqual([S | lists:nthtail(10, Rest)], ollama_worker:trim([S | Rest], 40)).

trim_leaves_short_history_alone_test() ->
    H = [system | msgs(3)],
    ?assertEqual(H, ollama_worker:trim(H, 40)).

call(Name, Args) -> #{<<"function">> => #{<<"name">> => Name, <<"arguments">> => Args}}.

%% A call already made, or made twice in one round, isn't run again.
new_calls_test() ->
    A = call(<<"read_sensor">>, #{<<"sensor">> => <<"appliances">>}),
    B = call(<<"where_is">>, #{}),
    ?assertEqual([A, B], ollama_worker:new_calls([A, B, A], [])),
    ?assertEqual([B], ollama_worker:new_calls([A, B], [{<<"read_sensor">>, #{<<"sensor">> => <<"appliances">>}}])),
    %% Same tool, different arguments: a new call.
    C = call(<<"read_sensor">>, #{<<"sensor">> => <<"tv">>}),
    ?assertEqual([C], ollama_worker:new_calls([C], [{<<"read_sensor">>, #{<<"sensor">> => <<"appliances">>}}])),
    %% Arguments sent as a JSON string compare equal to the object.
    D = call(<<"read_sensor">>, <<"{\"sensor\": \"appliances\"}">>),
    ?assertEqual([], ollama_worker:new_calls([D], [{<<"read_sensor">>, #{<<"sensor">> => <<"appliances">>}}])).

call_summary_test() ->
    ?assertEqual(<<"read_sensor (appliances), where_is">>,
                 ollama_worker:call_summary([call(<<"read_sensor">>, #{<<"sensor">> => <<"appliances">>}),
                                             call(<<"where_is">>, #{})])),
    Long = ollama_worker:call_summary([call(<<"read_file">>,
                                            #{<<"path">> => <<"/home/bot/inky-work/some/very/long/path.txt">>})]),
    ?assert(string:length(Long) =< length("read_file () ") + 30).

status_text_test() ->
    Steps = [<<"where_is">>, <<"read_sensor (appliances)">>],
    ?assertEqual(<<"\x{1F527} Working: step 2 of up to 4\n1. where_is\n2. read_sensor (appliances)\x{2026}"/utf8>>,
                 ollama_worker:status_text(running, Steps, 2, 4)),
    ?assertEqual(<<"\x{2705} Done in 2 steps\n1. where_is\n2. read_sensor (appliances)"/utf8>>,
                 ollama_worker:status_text(done, Steps, 2, 4)),
    ?assertMatch(<<"\x{2705} Done in 1 step\n"/utf8, _/binary>>,
                 ollama_worker:status_text(done, [<<"where_is">>], 1, 4)),
    ?assertMatch(<<"\x{26A0}\x{FE0F} Stopped at the 4-step limit"/utf8, _/binary>>,
                 ollama_worker:status_text(limit, Steps, 4, 4)).

answer_text_test() ->
    ?assertEqual(<<>>, ollama_worker:answer_text(<<"DONE">>)),
    ?assertEqual(<<>>, ollama_worker:answer_text(<<" done. \n">>)),
    ?assertEqual(<<>>, ollama_worker:answer_text(<<"**DONE**">>)),
    ?assertEqual(<<>>, ollama_worker:answer_text(<<"  ">>)),
    ?assertEqual(<<"The dryer is done.">>, ollama_worker:answer_text(<<"The dryer is done.\n">>)).

%% A fresh conversation has nothing to clear or save, and clearing twice is fine.
clear_test() ->
    {ok, Pid} = ollama_worker:start_link(),
    unlink(Pid),
    try
        ?assertEqual(none, ollama_worker:last_reply()),
        ?assertEqual({ok, 0}, ollama_worker:clear()),
        ?assertEqual({ok, 0}, ollama_worker:clear())
    after
        gen_server:stop(Pid)
    end.

%% The model's closing text is sent after several calls, or to relay a
%% reading; never after one call whose exact result is already sent.
adds_to_test() ->
    Weather = {<<"get_weather">>, #{<<"place">> => <<"Brisbane">>}},
    Home = {<<"where_is">>, #{}},
    Reading = {interpret, #{<<"role">> => <<"tool">>, <<"content">> => <<"load 0.5">>}, <<"read_sensor">>},
    ?assertNot(ollama_worker:adds_to([], [Weather])),
    ?assert(ollama_worker:adds_to([], [Weather, Home])),
    ?assert(ollama_worker:adds_to([Reading], [{<<"read_sensor">>, #{}}])).
