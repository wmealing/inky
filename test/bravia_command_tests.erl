-module(bravia_command_tests).

-include_lib("eunit/include/eunit.hrl").

p(A) -> bravia_command:parse(A).

parse_test_() ->
    [?_assertEqual(help, p(<<"">>)),
     ?_assertEqual(help, p(<<"help">>)),
     ?_assertEqual(status, p(<<"status">>)),
     ?_assertEqual({power, true}, p(<<"on">>)),
     ?_assertEqual({power, false}, p(<<"Off">>)),
     ?_assertEqual({power, false}, p(<<"turn off">>)),
     ?_assertEqual({mute, true}, p(<<"mute">>)),
     ?_assertEqual({mute, false}, p(<<"unmute">>)),
     ?_assertEqual(volume_status, p(<<"volume">>)),
     ?_assertEqual({volume, 20}, p(<<"volume 20">>)),
     ?_assertEqual({volume, <<"+5">>}, p(<<"volume up">>)),
     ?_assertEqual({volume, <<"-10">>}, p(<<"vol down 10">>)),
     ?_assertEqual({unknown, <<"volume 200">>}, p(<<"volume 200">>)),
     ?_assertEqual({unknown, <<"volume loud">>}, p(<<"volume loud">>)),
     ?_assertEqual(inputs, p(<<"inputs">>)),
     ?_assertEqual({input, <<"hdmi 2">>}, p(<<"input HDMI 2">>)),
     ?_assertEqual(apps, p(<<"apps">>)),
     ?_assertEqual({app, <<"netflix">>}, p(<<"app Netflix">>)),
     ?_assertEqual({key, <<"Play">>, 1}, p(<<"play">>)),
     ?_assertEqual({key, <<"Pause">>, 1}, p(<<"Pause">>)),
     ?_assertEqual({key, <<"Return">>, 1}, p(<<"back">>)),
     ?_assertEqual({key, <<"Confirm">>, 1}, p(<<"ok">>)),
     ?_assertEqual({key, <<"Down">>, 3}, p(<<"down 3">>)),
     ?_assertEqual({key, <<"ChannelUp">>, 1}, p(<<"channel up">>)),
     ?_assertEqual({key, <<"mediaaudiotrack">>, 1}, p(<<"key MediaAudioTrack">>)),
     ?_assertEqual(keys, p(<<"keys">>)),
     ?_assertEqual({type, <<"stranger things">>}, p(<<"type Stranger Things">>)),
     ?_assertEqual({unknown, <<"type">>}, p(<<"type">>)),
     ?_assertEqual({unknown, <<"down 50">>}, p(<<"down 50">>)),
     ?_assertEqual({unknown, <<"pause now">>}, p(<<"pause now">>)),
     ?_assertEqual({unknown, <<"dance">>}, p(<<"dance">>))].

match_key_test() ->
    Keys = [{<<"Play">>, <<"p">>}, {<<"ChannelUp">>, <<"cu">>}, {<<"PowerOff">>, <<"po">>}],
    ?assertEqual({ok, <<"ChannelUp">>, <<"cu">>}, bravia_command:match_key(<<"channel up">>, Keys)),
    ?assertEqual({ok, <<"Play">>, <<"p">>}, bravia_command:match_key(<<"play">>, Keys)),
    ?assertEqual(not_found, bravia_command:match_key(<<"power">>, Keys)).

%% The TV's own inputs, as it lists them.
inputs() ->
    [#{title => T, uri => U, connected => false}
     || {T, U} <- [{<<"HDMI 1">>, <<"extInput:hdmi?port=1">>}, {<<"HDMI 2">>, <<"extInput:hdmi?port=2">>},
                   {<<"HDMI 3/ARC">>, <<"extInput:hdmi?port=3">>}, {<<"HDMI 4">>, <<"extInput:hdmi?port=4">>},
                   {<<"Video">>, <<"extInput:composite?port=1">>},
                   {<<"Screen mirroring">>, <<"extInput:widi?port=1">>}]].

match_input_test_() ->
    U = fun(Name) -> case bravia_command:match_input(Name, inputs()) of
                         {ok, #{uri := X}} -> X;
                         Other -> Other
                     end end,
    [?_assertEqual(<<"extInput:hdmi?port=2">>, U(<<"hdmi 2">>)),
     ?_assertEqual(<<"extInput:hdmi?port=2">>, U(<<"HDMI2">>)),
     ?_assertEqual(<<"extInput:hdmi?port=3">>, U(<<"hdmi 3">>)),       %% "HDMI 3/ARC"
     ?_assertEqual(<<"extInput:widi?port=1">>, U(<<"mirroring">>)),
     ?_assertEqual(not_found, U(<<"hdmi 9">>)),
     ?_assertMatch({ambiguous, [_, _, _, _]}, U(<<"hdmi">>))].

match_app_test() ->
    Apps = [#{title => <<"Netflix">>, uri => <<"n">>}, #{title => <<"YouTube">>, uri => <<"y">>},
            #{title => <<"YouTube Kids">>, uri => <<"yk">>}],
    ?assertMatch({ok, #{uri := <<"n">>}}, bravia_command:match_app(<<"netflix">>, Apps)),
    ?assertMatch({ok, #{uri := <<"y">>}}, bravia_command:match_app(<<"youtube">>, Apps)),  %% exact wins
    ?assertMatch({ok, #{uri := <<"yk">>}}, bravia_command:match_app(<<"kids">>, Apps)).

not_for_us_test() ->
    ?assertEqual(pass, bravia_command:handle(<<"/tvs">>, #{})),
    ?assertEqual(pass, bravia_command:handle(<<"is the tv on">>, #{})).

%% What reaches the TV keeps its case and inner spacing.
typed_test_() ->
    [?_assertEqual(<<"Stranger Things">>, bravia_command:typed(<<"type Stranger Things">>)),
     ?_assertEqual(<<"a  b">>, bravia_command:typed(<<"  Type   a  b ">>)),
     ?_assertEqual(<<"café"/utf8>>, bravia_command:typed(<<"type café"/utf8>>))].
