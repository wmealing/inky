-module(cast_tests).

-include_lib("eunit/include/eunit.hrl").

roundtrip_test() ->
    M = #{source => <<"sender-inky">>, destination => <<"receiver-0">>,
          namespace => <<"urn:x-cast:com.google.cast.receiver">>,
          payload => <<"{\"type\":\"GET_STATUS\",\"requestId\":1}">>},
    ?assertEqual(M, cast:decode(cast:encode(M))).

%% A payload over 127 bytes needs a two-byte length varint.
long_payload_test() ->
    P = binary:copy(<<"x">>, 300),
    #{payload := Out} = cast:decode(cast:encode(#{source => <<"a">>, destination => <<"b">>,
                                                  namespace => <<"c">>, payload => P})),
    ?assertEqual(P, Out).

%% Field by field, as the protobuf spec lays it out.
wire_format_test() ->
    ?assertEqual(<<16#08, 0, 16#12, 1, "s", 16#1a, 1, "d", 16#22, 1, "n", 16#28, 0, 16#32, 2, "{}">>,
                 cast:encode(#{source => <<"s">>, destination => <<"d">>, namespace => <<"n">>,
                               payload => <<"{}">>})).

%% The living-room Hub's RECEIVER_STATUS, idle on its photo frame.
status_test() ->
    R = json:decode(<<"{\"type\":\"RECEIVER_STATUS\",\"requestId\":2,\"status\":{"
                      "\"applications\":[{\"appId\":\"E8C28D3C\",\"displayName\":\"Backdrop\","
                      "\"isIdleScreen\":true,\"namespaces\":[{\"name\":\"urn:x-cast:com.google.cast.sse\"}],"
                      "\"sessionId\":\"4218\",\"statusText\":\"\",\"transportId\":\"4218\"}],"
                      "\"volume\":{\"controlType\":\"master\",\"level\":0.57,\"muted\":false,\"stepInterval\":0.02}}}">>),
    ?assertMatch(#{volume := 0.57, muted := false,
                   app := #{name := <<"Backdrop">>, idle := true, media := false, session := <<"4218">>}},
                 cast:parse_status(R)).

playing_status_test() ->
    R = json:decode(<<"{\"type\":\"RECEIVER_STATUS\",\"status\":{\"applications\":[{\"appId\":\"CC32E753\","
                      "\"displayName\":\"Spotify\",\"namespaces\":[{\"name\":\"urn:x-cast:com.google.cast.media\"}],"
                      "\"sessionId\":\"s\",\"transportId\":\"t\",\"statusText\":\"Spotify\"}],"
                      "\"volume\":{\"level\":0.3,\"muted\":true}}}">>),
    ?assertMatch(#{muted := true, app := #{name := <<"Spotify">>, idle := false, media := true}},
                 cast:parse_status(R)).

media_test() ->
    M = json:decode(<<"{\"type\":\"MEDIA_STATUS\",\"status\":[{\"playerState\":\"PAUSED\","
                      "\"media\":{\"metadata\":{\"title\":\"Song\",\"artist\":\"Band\"}}}]}">>),
    ?assertEqual(#{state => <<"PAUSED">>, title => <<"Song">>, artist => <<"Band">>}, cast:parse_media(M)),
    ?assertEqual(none, cast:parse_media(#{<<"status">> => []})).

sensor_format_test_() ->
    Base = #{configured => true, name => <<"Living Room display">>, volume => 0.57, muted => false},
    [?_assertEqual(<<"Living Room display: showing the photo frame, volume 57%.">>,
                   cast_sensor:format(Base#{app => #{idle => true, name => <<"Backdrop">>}, playing => none})),
     ?_assertEqual(<<"Living Room display: in Spotify: Song - Band (paused), volume 57% (muted).">>,
                   cast_sensor:format(Base#{muted => true, app => #{idle => false, name => <<"Spotify">>},
                                            playing => #{title => <<"Song">>, artist => <<"Band">>,
                                                         state => <<"PAUSED">>}}))].

command_parse_test_() ->
    P = fun cast_command:parse/1,
    [?_assertEqual(help, P(<<"">>)),
     ?_assertEqual({say, <<"Dinner is ready!">>}, P(<<"say Dinner is ready!">>)),
     ?_assertEqual({say, <<"line one\nline two">>}, P(<<"announce line one\nline two">>)),
     ?_assertEqual({play, <<"https://x.test/a.mp3">>}, P(<<"play https://x.test/a.mp3">>)),
     ?_assertEqual({volume, 40}, P(<<"volume 40">>)),
     ?_assertEqual({volume, 40}, P(<<"volume 40%">>)),
     ?_assertEqual({volume_step, 10}, P(<<"volume up">>)),
     ?_assertEqual({volume_step, -20}, P(<<"vol down 20">>)),
     ?_assertEqual({unknown, <<"volume 140">>}, P(<<"volume 140">>)),
     ?_assertEqual({mute, true}, P(<<"mute">>)),
     ?_assertEqual(stop, P(<<"STOP">>)),
     ?_assertEqual({unknown, <<"dance">>}, P(<<"dance">>)),
     ?_assertEqual(pass, cast_command:handle(<<"/hubble">>, #{}))].

%% hub_activity: a person using the Hub, not inky speaking on it.
hub_activity_test_() ->
    Frame = {reading, idle, 0.5, false},
    Music = {reading, {app, <<"Spotify">>, <<"PLAYING">>}, 0.5, false},
    Inky = {reading, inky, 0.5, false},
    Used = fun(Before, Now) -> hub_activity:used(Before, Now) end,
    [?_assertNot(Used(none, Music)),
     ?_assertNot(Used({some, Frame}, Frame)),
     ?_assert(Used({some, Frame}, Music)),
     ?_assert(Used({some, Music}, Frame)),
     ?_assert(Used({some, Music}, {reading, {app, <<"Spotify">>, <<"PAUSED">>}, 0.5, false})),
     ?_assert(Used({some, Frame}, {reading, idle, 0.6, false})),
     ?_assert(Used({some, Frame}, {reading, idle, 0.5, true})),
     ?_assertNot(Used({some, Frame}, {reading, idle, 0.501, false})),
     ?_assertNot(Used({some, Frame}, Inky)),
     ?_assertNot(Used({some, Inky}, Frame))].

%% cast_sensor's reading for it: the photo frame is idle, inky's clips are inky.
activity_reading_test_() ->
    App = fun(Id, Idle) -> #{id => Id, name => Id, session => <<"s">>, transport => <<"t">>,
                             text => <<>>, media => true, idle => Idle} end,
    Status = fun(A) -> #{volume => 0.5, muted => false, app => A} end,
    [?_assertEqual({reading, idle, 0.5, false},
                   cast_sensor:activity_reading(Status(undefined), none)),
     ?_assertEqual({reading, idle, 0.5, false},
                   cast_sensor:activity_reading(Status(App(<<"E8C28D3C">>, true)), none)),
     ?_assertEqual({reading, inky, 0.5, false},
                   cast_sensor:activity_reading(Status(App(<<"CC1AD845">>, false)),
                                                #{title => <<"inky">>, state => <<"PLAYING">>})),
     ?_assertEqual({reading, {app, <<"CC1AD845">>, <<"PLAYING">>}, 0.5, false},
                   cast_sensor:activity_reading(Status(App(<<"CC1AD845">>, false)),
                                                #{title => <<"News">>, state => <<"PLAYING">>})),
     ?_assertEqual({reading, {app, <<"YouTube">>, <<>>}, 0.5, false},
                   cast_sensor:activity_reading(Status(App(<<"YouTube">>, false)), none))].
