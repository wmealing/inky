-module(track_new_tests).

-include_lib("eunit/include/eunit.hrl").
-include("track.hrl").

dev(Mac, Name, Ip) ->
    #track_device{id = {mac, Mac}, name = Name, origin = discovered,
                  meta = maps:from_list([{ip, Ip} || Ip =/= undefined])}.

one_named_device_test() ->
    T = track_new:text([dev(<<"00:11:22:33:44:55">>, <<"kitchen-speaker">>, <<"192.168.1.57">>)]),
    ?assertEqual(<<"New device on the network: kitchen-speaker (192.168.1.57, 00:11:22:33:44:55)\n"
                   "Name it with \"call 00:11:22:33:44:55 <name>\", claim it with "
                   "\"00:11:22:33:44:55 is mine\", or drop it with \"forget device 00:11:22:33:44:55\".">>, T).

%% No hostname: the name is the MAC again, so it isn't said twice.
unnamed_device_is_its_address_test() ->
    T = track_new:text([dev(<<"00:11:22:33:44:55">>, <<"00:11:22:33:44:55">>, <<"192.168.1.57">>)]),
    ?assertMatch(<<"New device on the network: 192.168.1.57, 00:11:22:33:44:55\n", _/binary>>, T).

private_address_is_explained_test() ->
    %% 0x02 bit of the first octet set: locally administered, i.e. randomised.
    T = track_new:text([dev(<<"da:11:22:33:44:55">>, <<"pixel">>, <<"192.168.1.60">>)]),
    ?assertNotEqual(nomatch, binary:match(T, <<"a private address: probably a phone">>)).

several_are_one_message_test() ->
    T = track_new:text([dev(<<"00:11:22:33:44:55">>, <<"a">>, <<"192.168.1.2">>),
                        dev(<<"00:11:22:33:44:66">>, <<"b">>, undefined)]),
    ?assertMatch(<<"2 new devices on the network:\n- a (192.168.1.2, 00:11:22:33:44:55)\n"
                   "- b (00:11:22:33:44:66)\nName it with \"call 00:11:22:33:44:55", _/binary>>, T).

long_lists_are_cut_test() ->
    Ds = [dev(iolist_to_binary(io_lib:format("00:11:22:33:44:~2.16.0b", [N])), <<"d">>, undefined)
          || N <- lists:seq(1, 13)],
    T = track_new:text(Ds),
    ?assertMatch(<<"13 new devices on the network:\n", _/binary>>, T),
    ?assertEqual(10, length(binary:matches(T, <<"\n- ">>))),
    ?assertNotEqual(nomatch, binary:match(T, <<"and 3 more (/devices lists them all)">>)).
