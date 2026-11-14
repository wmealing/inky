-module(track_chat_tests).

%% What counts as ownership talk, and what must be left for the model.

-include_lib("eunit/include/eunit.hrl").
-include("track.hrl").

p(T) -> track_chat:parse(T).

assignments_test() ->
    ?assertEqual({own, <<"Graviton">>, <<"Athene">>}, p(<<"Graviton belongs to Athene">>)),
    ?assertEqual({own, <<"Graviton">>, <<"Athene">>}, p(<<"Graviton belongs to Athene.">>)),
    ?assertEqual({own, <<"nbn">>, <<"house">>}, p(<<"the nbn belongs to the house">>)),
    ?assertEqual({own, <<"7a:49:f6:07:fe:1b">>, <<"Athene">>},
                 p(<<"7a:49:f6:07:fe:1b is owned by Athene">>)),
    ?assertEqual({own, <<"Graviton">>, <<"Athene">>}, p(<<"Athene owns Graviton">>)),
    ?assertEqual({own, <<"phones">>, <<"Wade">>}, p(<<"phones belong to Wade">>)).

disown_test() ->
    ?assertEqual({disown, <<"nbn">>}, p(<<"nbn belongs to nobody">>)),
    ?assertEqual({disown, <<"nbn">>}, p(<<"nbn is owned by no one">>)).

questions_are_not_assignments_test() ->
    ?assertEqual({who_owns, <<"graviton">>}, p(<<"who owns graviton?">>)),
    ?assertEqual({who_owns, <<"graviton">>}, p(<<"Who does graviton belong to?">>)),
    ?assertEqual(none, p(<<"who's home?">>)),
    ?assertEqual(none, p(<<"what is a person?">>)).

new_subject_test() ->
    ?assertEqual({new_subject, <<"Athene">>, person}, p(<<"Athene is a person">>)),
    ?assertEqual({new_subject, <<"car">>, vehicle}, p(<<"the car is a vehicle">>)),
    ?assertEqual({new_subject, <<"Ute">>, vehicle}, p(<<"Ute is a car">>)),
    ?assertEqual({new_subject, <<"house">>, place}, p(<<"the house is a place">>)),
    ?assertEqual({new_subject, <<"Rex">>, pet}, p(<<"Rex is a pet">>)),
    ?assertEqual(none, p(<<"he is a person">>)),
    ?assertNotMatch({new_subject, _, _}, p(<<"Graviton is a laptop">>)).

other_commands_test() ->
    ?assertEqual(owners, p(<<"/owners">>)),
    ?assertEqual(owners, p(<<"/owners@inkybot">>)),
    ?assertEqual({remove_subject, <<"Athene">>}, p(<<"remove owner Athene">>)).

ordinary_chat_test() ->
    ?assertEqual(none, p(<<"hi">>)),
    ?assertEqual(none, p(<<"what's the weather like">>)),
    ?assertEqual(none, p(<<"execute command uname -a">>)).

mine_test() ->
    ?assertEqual({mine, <<"Graviton">>, undefined}, p(<<"Graviton is mine">>)),
    ?assertEqual({mine, <<"Graviton">>, undefined}, p(<<"Graviton belongs to me">>)),
    ?assertEqual({mine, <<"Graviton">>, undefined}, p(<<"I own Graviton">>)),
    ?assertEqual({mine, <<"Graviton">>, laptop}, p(<<"Graviton is my laptop">>)),
    ?assertEqual({mine, <<"S24">>, phone}, p(<<"the S24 is my mobile">>)).

i_am_test() ->
    ?assertEqual({i_am, <<"Wade">>}, p(<<"I am Wade">>)),
    ?assertEqual({i_am, <<"Wade">>}, p(<<"I'm Wade">>)).

device_kind_test() ->
    ?assertEqual({device_kind, <<"Graviton">>, laptop}, p(<<"Graviton is a laptop">>)),
    ?assertEqual({device_kind, <<"nbn">>, router}, p(<<"the nbn is a modem">>)),
    ?assertEqual({device_kind, <<"3c:31:74:01:ba:87">>, tv}, p(<<"3c:31:74:01:ba:87 is a TV">>)),
    ?assertEqual({unknown_kind, <<"Graviton">>, <<"toaster">>}, p(<<"Graviton is a toaster">>)),
    %% Subject kinds still win.
    ?assertEqual({new_subject, <<"Ute">>, vehicle}, p(<<"Ute is a car">>)).

rename_test_() ->
    [?_assertEqual({rename, <<"48:5f:99:88:1c:7f">>, <<"Sony TV">>, #{explicit => false}},
                   track_chat:parse(<<"call 48:5f:99:88:1c:7f Sony TV">>)),
     ?_assertEqual({rename, <<"Android">>, <<"Sony TV">>, #{explicit => true}},
                   track_chat:parse(<<"rename Android to Sony TV">>)),
     ?_assertEqual({rename, <<"android">>, <<"Sony TV">>, #{explicit => false}},
                   track_chat:parse(<<"android is called Sony TV.">>)),
     ?_assertEqual({rename, <<"3c:31:74:01:ba:87">>, <<"The Living Room display">>, #{explicit => false}},
                   track_chat:parse(<<"name 3c:31:74:01:ba:87 \"The Living Room display\"">>)),
     %% The device keeps name/1's "the" handling; the new name is kept as typed.
     ?_assertEqual({rename, <<"nest hub">>, <<"The Hub">>, #{explicit => false}},
                   track_chat:parse(<<"call the nest hub \"The Hub\"">>)),
     %% Still a kind, not a name.
     ?_assertEqual({device_kind, <<"android">>, tv}, track_chat:parse(<<"android is a tv">>)),
     %% Parses as a rename of "me"; act/2 then needs an exact device match
     %% (exact_device/1), so it reaches the model unless a device is called "me".
     ?_assertEqual({rename, <<"me">>, <<"later">>, #{explicit => false}}, track_chat:parse(<<"call me later">>))].

forget_test_() ->
    E = fun(D) -> {forget, D, #{explicit => true, anyway => false}} end,
    [?_assertEqual(E(<<"graviton">>), p(<<"forget device graviton">>)),
     ?_assertEqual(E(<<"graviton">>), p(<<"Forget the device graviton.">>)),
     ?_assertEqual(E(<<"graviton">>), p(<<"/forget graviton">>)),
     ?_assertEqual(E(<<"graviton">>), p(<<"/devices forget graviton">>)),
     ?_assertEqual(E(<<"c7:1e:5a:36:57:a4">>), p(<<"delete device c7:1e:5a:36:57:a4">>)),
     ?_assertEqual(E(<<"Sony TV">>), p(<<"remove device Sony TV">>)),
     ?_assertEqual(E(<<"192.168.1.57">>), p(<<"forget device 192.168.1.57">>)),
     ?_assertEqual({forget, <<"graviton">>, #{explicit => true, anyway => true}},
                   p(<<"forget device graviton anyway">>)),
     %% Bare: only acts if a device has exactly that name.
     ?_assertEqual({forget, <<"graviton">>, #{explicit => false, anyway => false}}, p(<<"forget graviton">>)),
     ?_assertEqual({forget, <<"it">>, #{explicit => false, anyway => false}}, p(<<"forget it">>)),
     %% An owner is still removed as an owner.
     ?_assertEqual({remove_subject, <<"athene">>}, p(<<"remove owner athene">>))].

forget_check_test_() ->
    Disc = #track_device{id = {mac, <<"aa:bb:cc:dd:ee:ff">>}, origin = discovered},
    Conf = #track_device{id = wade_phone, origin = config},
    Home = #track_presence{macro = home, confidence = high},
    Stale = #track_presence{macro = home, confidence = low},
    [?_assertEqual(ok, track_chat:forget_check(Disc, undefined)),
     ?_assertEqual(ok, track_chat:forget_check(Disc, Stale)),
     ?_assertEqual(ok, track_chat:forget_check(Disc, #track_presence{macro = away})),
     ?_assertEqual(online, track_chat:forget_check(Disc, Home)),
     ?_assertEqual(configured, track_chat:forget_check(Conf, Home)),
     ?_assertEqual(configured, track_chat:forget_check(Conf, undefined))].
