-module(esp_tests).

%% esp_link's checks of what a node sends, and /esp (esp_command.gleam).

-include_lib("eunit/include/eunit.hrl").

-define(MAC, <<"aa:bb:cc:dd:ee:ff">>).

advert_test() ->
    A = {advert, ?MAC, false, -60, {some, <<"TV">>}, none},
    ?assertEqual({ok, A}, esp_link:check_advert(A)),
    ?assertEqual(error, esp_link:check_advert({advert, <<"AA:BB:CC:DD:EE:FF">>, false, -60, none, none})),
    ?assertEqual(error, esp_link:check_advert({advert, ?MAC, false, -60, <<"TV">>, none})),
    ?assertEqual(error, esp_link:check_advert({advert, ?MAC, yes, -60, none, none})).

%% A bad advert is dropped from a scan's answer; a bad reply becomes an error.
answer_test() ->
    Good = {advert, ?MAC, true, -70, none, {some, 76}},
    ?assertEqual({ok, {heard, [Good]}},
                 esp_link:check_answer({ok, {heard, [Good, {advert, x}]}})),
    ?assertEqual({ok, {reached, 12}}, esp_link:check_answer({ok, {reached, 12}})),
    ?assertEqual({error, <<"timed out">>}, esp_link:check_answer({error, <<"timed out">>})),
    ?assertMatch({error, _}, esp_link:check_answer({ok, {reached, <<"12">>}})),
    ?assertMatch({error, _}, esp_link:check_answer(garbage)).

distance_test() ->
    ?assertEqual(1.0, esp_link:distance(-59)),
    ?assertEqual(10.0, esp_link:distance(-84)),
    ?assert(esp_link:distance(-70) < esp_link:distance(-80)).

parse_test_() ->
    P = fun esp_command:parse/1,
    [?_assertEqual(overview, P(<<"">>)),
     ?_assertEqual(last_heard, P(<<"heard">>)),
     ?_assertEqual({ask, {scan, 10000}}, P(<<"scan">>)),
     ?_assertEqual({ask, {scan, 5000}}, P(<<"scan 5s">>)),
     ?_assertMatch({unknown, _}, P(<<"scan 99">>)),
     ?_assertEqual({ask, {gatt_list, ?MAC}}, P(<<"gatt AA:BB:CC:DD:EE:FF">>)),
     ?_assertEqual({ask, {gatt_read, ?MAC, <<"2a19">>}}, P(<<"read aa:bb:cc:dd:ee:ff 2A19">>)),
     ?_assertMatch({unknown, _}, P(<<"gatt nope">>)),
     ?_assertEqual({ask, {tcp_probe, <<"192.168.1.1">>, 80}}, P(<<"tcp 192.168.1.1 80">>)),
     ?_assertEqual({ask, {http_probe, <<"router">>, 80, <<"/">>}}, P(<<"http router">>)),
     ?_assertEqual({ask, {http_probe, <<"nuc">>, 8099, <<"/Status">>}}, P(<<"http nuc 8099 /Status">>))].

describe_test() ->
    Scan = {scan, 10000},
    Maker = fun(_) -> <<"Apple">> end,
    Adverts = [{advert, ?MAC, false, -80, none, none},
               {advert, <<"11:22:33:44:55:66">>, false, -50, {some, <<"Kettle">>}, none}],
    Table = esp_command:scan_table(Adverts, Maker),
    ?assertEqual([<<"11:22:33:44:55:66  -50 Apple     Kettle">>,
                  <<"aa:bb:cc:dd:ee:ff  -80 Apple">>],
                 binary:split(Table, <<"\n">>, [global])),
    ?assertEqual({false, <<"The ESP couldn't: timed out.">>},
                 esp_command:describe(Scan, {error, <<"timed out">>})),
    {false, Read} = esp_command:describe({gatt_read, ?MAC, <<"2a19">>}, {ok, {value, <<87>>}}),
    ?assertEqual(<<"Battery Level (2a19) on aa:bb:cc:dd:ee:ff: \"W\", hex 57, 87">>, Read).

value_text_test() ->
    ?assertEqual(<<"hex 0001, 256">>, esp_command:value_text(<<0, 1>>)),
    ?assertEqual(<<"\"RAV4\", hex 52415634, 878068050">>, esp_command:value_text(<<"RAV4">>)),
    ?assertEqual(<<"hex ff00ff00ff">>, esp_command:value_text(<<255, 0, 255, 0, 255>>)).

%% Every line of a table stays within Telegram's 50-character code blocks.
width_test() ->
    Long = {advert, ?MAC, true, -100, {some, binary:copy(<<"x">>, 40)}, {some, 16#ffff}},
    Table = esp_command:scan_table([Long], fun(_) -> <<"0xffffffff">> end),
    ?assert(lists:all(fun(L) -> string:length(L) =< 50 end,
                      binary:split(Table, <<"\n">>, [global]))).

jobs_parse_test_() ->
    P = fun esp_command:parse/1,
    [?_assertEqual(jobs, P(<<"jobs">>)),
     ?_assertEqual({load_job, <<"esp_job_sys">>}, P(<<"load esp_job_sys">>)),
     %% Names and arguments as typed.
     ?_assertEqual({call_function, <<"esp_job_sys">>, <<"gpio_read">>, <<"9">>},
                   P(<<"CALL esp_job_sys gpio_read 9">>)),
     ?_assertEqual({call_function, <<"m">>, <<"f">>, <<"\"A b\", X">>}, P(<<"call m f \"A b\", X">>)),
     ?_assertEqual({call_function, <<"m">>, <<"f">>, <<"">>}, P(<<"call m f">>)),
     ?_assertMatch({unknown, _}, P(<<"call m">>)),
     ?_assertEqual({ask, {call, <<"esp">>, <<"restart">>, term_to_binary([]), 1000}}, P(<<"restart">>))].

jobs_describe_test() ->
    Call = {call, <<"m">>, <<"f">>, term_to_binary([]), 30000},
    ?assertEqual({true, <<"m:f returned:\n#{a => 1}">>},
                 esp_command:describe(Call, {ok, {returned, term_to_binary(#{a => 1})}})),
    {false, Again} = esp_command:describe({load, <<"j">>, <<>>}, {ok, {loaded, <<"j">>, false}}),
    ?assertMatch({_, _}, binary:match(Again, <<"/esp restart">>)),
    %% The restart never answers; that's not a failure.
    {false, Restart} = esp_command:describe({call, <<"esp">>, <<"restart">>, term_to_binary([]), 1000},
                                            {error, <<"the ESP didn't answer in time">>}),
    ?assertMatch({_, _}, binary:match(Restart, <<"restarting">>)),
    ?assertEqual(35000, esp_command:timeout_ms(Call)).

jobs_answer_test() ->
    ?assertEqual({ok, {loaded, <<"j">>, true}}, esp_link:check_answer({ok, {loaded, <<"j">>, true}})),
    ?assertEqual({ok, {returned, <<131, 106>>}}, esp_link:check_answer({ok, {returned, <<131, 106>>}})),
    ?assertMatch({error, _}, esp_link:check_answer({ok, {returned, not_a_binary}})).

args_test() ->
    ?assertEqual({ok, term_to_binary([9, high, "s"])}, esp_command_ffi:encode_args(<<"9, high, \"s\"">>)),
    ?assertEqual({ok, term_to_binary([])}, esp_command_ffi:encode_args(<<"">>)),
    ?assertMatch({error, _}, esp_command_ffi:encode_args(<<"[1,">>)),
    ?assertMatch({error, _}, esp_command_ffi:job_beam(<<"no_such_module_at_all">>)),
    ?assertMatch({error, _}, esp_command_ffi:job_beam(<<"lists">>)).

%% What goes to the ESP: only AtomVM's chunks, literals uncompressed, and
%% still a module that loads.
prepare_test() ->
    {esp_job_sys, Full, _} = code:get_object_code(esp_job_sys),
    {ok, Beam} = esp_job:prepare(Full),
    {ok, esp_job_sys, Chunks} = beam_lib:all_chunks(Beam),
    ?assertEqual([], [Id || {Id, _} <- Chunks, lists:member(Id, ["Dbgi", "Docs", "Meta", "Attr", "CInf"])]),
    {"LitT", <<0:32, _/binary>>} = lists:keyfind("LitT", 1, Chunks),
    ?assert(byte_size(Beam) < byte_size(Full)).
