-module(bravia_remote_tests).

-include_lib("eunit/include/eunit.hrl").

parse_test_() ->
    P = fun bravia_remote:parse/1,
    [?_assertEqual({key, <<"Play">>}, P(<<"tv:k:Play">>)),
     ?_assertEqual({volume, <<"+2">>}, P(<<"tv:v:up">>)),
     ?_assertEqual({volume, <<"-2">>}, P(<<"tv:v:down">>)),
     ?_assertEqual({power, false}, P(<<"tv:off">>)),
     ?_assertEqual(status, P(<<"tv:s">>)),
     ?_assertEqual(type, P(<<"tv:t">>)),
     ?_assertEqual({input, 2}, P(<<"tv:i:2">>)),
     ?_assertEqual({app, 0}, P(<<"tv:a:0">>)),
     ?_assertEqual({page, apps}, P(<<"tv:p:apps">>)),
     ?_assertEqual({more, 1}, P(<<"tv:p:more:1">>)),
     ?_assertEqual(pass, P(<<"tv:a:x">>)),
     ?_assertEqual(pass, P(<<"tv:a:-1">>)),
     ?_assertEqual(pass, P(<<"tv:k:">>)),
     ?_assertEqual(pass, P(<<"hub:k:Play">>))].

buttons(Rows) -> lists:append(Rows).

%% Every button parses back, and fits Telegram's limits.
main_test() ->
    Bs = buttons(bravia_remote:main()),
    ?assert(length(Bs) =< 100),
    [begin
         ?assert(byte_size(D) =< 64),
         %% (the way back to /remote is home_remote's)
         ?assert(bravia_remote:parse(D) =/= pass orelse home_remote_pages:parse(D) =/= {error, nil})
     end || {_, D} <- Bs].

keys() ->
    [{<<"Num1">>, <<"c">>}, {<<"Play">>, <<"c">>}, {<<"PartnerApp3">>, <<"c">>}]
        ++ [{<<"Key", (integer_to_binary(N))/binary>>, <<"c">>} || N <- lists:seq(1, 30)].

more_test() ->
    Page0 = bravia_remote:more(keys(), 0),
    Names0 = [D || {_, <<"tv:k:", D/binary>>} <- buttons(Page0)],
    ?assertEqual(24, length(Names0)),
    ?assertNot(lists:member(<<"Play">>, Names0)),            %% on the main page
    ?assertNot(lists:member(<<"Num1">>, Names0)),            %% hidden
    ?assertEqual([{"« Remote", <<"tv:p:main">>}, {"›", <<"tv:p:more:1">>}], lists:last(Page0)),
    Page1 = bravia_remote:more(keys(), 1),
    ?assertEqual(6, length([x || {_, <<"tv:k:", _/binary>>} <- buttons(Page1)])),
    ?assertEqual([{"‹", <<"tv:p:more:0">>}, {"« Remote", <<"tv:p:main">>}], lists:last(Page1)),
    %% A page past the end (the TV's list shrank) shows the last one.
    ?assertEqual(Page1, bravia_remote:more(keys(), 7)).

list_page_test() ->
    Is = [#{title => <<"HDMI 1">>, connected => false}, #{title => <<"HDMI 2">>, connected => true},
          #{title => <<"Video">>, connected => false}],
    ?assertEqual([[{["", <<"HDMI 1">>], <<"tv:i:0">>}, {["● ", <<"HDMI 2">>], <<"tv:i:1">>}],
                  [{["", <<"Video">>], <<"tv:i:2">>}],
                  [{"« Remote", <<"tv:p:main">>}]],
                 bravia_remote:list_page(Is, <<"tv:i:">>, 2)).

reply_test() ->
    ?assert(bravia_remote:is_reply(#{reply_to => bravia_remote:prompt()})),
    ?assertNot(bravia_remote:is_reply(#{reply_to => <<"Volume 15.">>})),
    ?assertNot(bravia_remote:is_reply(#{reply_to => undefined})),
    ?assertNot(bravia_remote:is_reply(#{})),
    ?assertEqual(pass, bravia_remote:reply(<<"hello">>, #{reply_to => undefined})).

type_button_test() ->
    ?assertEqual({ask, <<>>, bravia_remote:prompt()}, bravia_remote:callback(<<"tv:t">>, #{})).
