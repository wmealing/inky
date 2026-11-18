-module(home_remote_tests).

-include_lib("eunit/include/eunit.hrl").

parse_test_() ->
    P = fun home_remote_pages:parse/1,
    [?_assertEqual({ok, {show_page, home}}, P(<<"r:p:home">>)),
     ?_assertEqual({ok, {show_page, laundry}}, P(<<"r:p:laundry">>)),
     ?_assertEqual({ok, {plug, 2, true}}, P(<<"r:pl:2:on">>)),
     ?_assertEqual({ok, {plug, 0, false}}, P(<<"r:pl:0:off">>)),
     ?_assertEqual({ok, {plug_status, 1}}, P(<<"r:pl:1:s">>)),
     ?_assertEqual({ok, {usb, 0, true}}, P(<<"r:pu:0:on">>)),
     ?_assertEqual({ok, {hub_key, <<"volume up">>}}, P(<<"r:h:up">>)),
     ?_assertEqual({ok, hub_say}, P(<<"r:h:say">>)),
     ?_assertEqual({ok, {machine, 0, pause}}, P(<<"r:l:0:pause">>)),
     ?_assertEqual({ok, {machine_ask, 1, start}}, P(<<"r:l:1:start">>)),
     ?_assertEqual({ok, {machine, 1, stop}}, P(<<"r:ly:1:stop">>)),
     ?_assertEqual({error, nil}, P(<<"r:ly:1:pause">>)),
     ?_assertEqual({error, nil}, P(<<"r:p:nowhere">>)),
     ?_assertEqual({error, nil}, P(<<"r:pl:x:on">>)),
     ?_assertEqual({error, nil}, P(<<"r:pl:-1:on">>)),
     ?_assertEqual({error, nil}, P(<<"r:pu:0:maybe">>)),
     ?_assertEqual({error, nil}, P(<<"tv:k:Play">>))].

%% The yes button carries the action, and the label says it.
confirm_test() ->
    [[{Yes, Data}], [{<<"Cancel">>, <<"r:p:laundry">>}]] =
        home_remote_pages:confirm(1, stop, <<"Washer">>),
    ?assertEqual(<<"Yes, stop Washer">>, Yes),
    ?assertEqual({ok, {machine, 1, stop}}, home_remote_pages:parse(Data)).

%% The USB row only for a plug that has USB ports; indexes stay each
%% plug's place in the list.
plugs_usb_test() ->
    ?assertEqual([[{<<"lamp">>, <<"r:pl:0:s">>}, {<<"On">>, <<"r:pl:0:on">>}, {<<"Off">>, <<"r:pl:0:off">>}],
                  [{<<"desk">>, <<"r:pl:1:s">>}, {<<"On">>, <<"r:pl:1:on">>}, {<<"Off">>, <<"r:pl:1:off">>}],
                  [{<<"USB on">>, <<"r:pu:1:on">>}, {<<"USB off">>, <<"r:pu:1:off">>}]],
                 lists:droplast(home_remote_pages:plugs([{<<"lamp">>, false}, {<<"desk">>, true}]))).

%% Every button parses back (here, or as the TV's), and fits Telegram's limits.
pages_test() ->
    Plugs = [{<<"plug ", (integer_to_binary(N))/binary>>, N rem 2 =:= 0} || N <- lists:seq(1, 40)],
    Pages = [home_remote_pages:home(), home_remote_pages:hub(), home_remote_pages:plugs(Plugs),
             home_remote_pages:laundry([<<"Dryer">>, <<"Washer">>]),
             home_remote_pages:confirm(1, start, <<"Washer">>)],
    [begin
         Bs = lists:append(Page),
         ?assert(length(Bs) =< 100),
         [begin
              ?assert(byte_size(D) =< 64),
              ?assertMatch({ok, _}, home_remote_pages:parse(D))
          end || {_, D} <- Bs]
     end || Page <- Pages].

%% How the name itself is matched is slash_command's (slash_command_tests).
handle_test_() ->
    [?_assertMatch({reply_keyboard, _, _}, home_remote:handle(<<"/remote">>, #{})),
     ?_assertMatch({reply_keyboard, _, _}, home_remote:handle(<<" /Remote@inky_bot ">>, #{})),
     ?_assertEqual(pass, home_remote:handle(<<"/remote tv">>, #{})),
     ?_assertEqual(pass, home_remote:handle(<<"/tv remote">>, #{}))].

reply_test() ->
    ?assertEqual(pass, home_remote:reply(<<"hi">>, #{reply_to => undefined})),
    ?assertEqual(pass, home_remote:reply(<<"hi">>, #{reply_to => bravia_remote:prompt()})).
