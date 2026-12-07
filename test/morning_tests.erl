-module(morning_tests).

%% morning_brief: what counts as asking for the brief, when it is due, and
%% its wording. morning (the process) only gathers the parts.

-include_lib("eunit/include/eunit.hrl").

-define(H, 3600).
-define(WINDOW, {window, 5 * ?H, 11 * ?H, 14 * ?H}).

is_request_test_() ->
    [?_assert(morning_brief:is_request(T))
     || T <- [<<"good morning">>, <<"Good Morning!">>, <<"morning">>, <<"  morning. ">>,
              <<"good morning, inky">>, <<"gm">>, <<"/morning">>, <<"/morning@inky_bot">>]]
    ++ [?_assertNot(morning_brief:is_request(T))
        || T <- [<<"good morning, what's the weather">>, <<"remind me in the morning">>,
                 <<"/morning now">>, <<"/morningx">>, <<"">>]].

clock_test_() ->
    [?_assertEqual({ok, 11 * ?H}, morning_brief:clock(<<"11:00">>)),
     ?_assertEqual({ok, 5 * ?H + 30 * 60}, morning_brief:clock(<<" 5:30 ">>)),
     ?_assertEqual({error, nil}, morning_brief:clock(<<"24:00">>)),
     ?_assertEqual({error, nil}, morning_brief:clock(<<"11">>)),
     ?_assertEqual({error, nil}, morning_brief:clock(<<"eleven:00">>))].

%% Your first message from 05:00 on sends it, or 11:00 if there was none; not
%% twice in a day, and not from 14:00.
due_test_() ->
    Due = fun(Trigger, Now, Sent) -> morning_brief:due(Trigger, Now, Sent, ?WINDOW) end,
    [?_assertNot(Due(message, 3 * ?H, false)),
     ?_assert(Due(message, 5 * ?H, false)),
     ?_assert(Due(message, 9 * ?H, false)),
     ?_assertNot(Due(message, 9 * ?H, true)),
     ?_assertNot(Due(timer, 9 * ?H, false)),
     ?_assert(Due(timer, 11 * ?H, false)),
     ?_assertNot(Due(timer, 11 * ?H, true)),
     ?_assert(Due(timer, 13 * ?H, false)),
     ?_assertNot(Due(timer, 14 * ?H, false)),
     ?_assertNot(Due(message, 20 * ?H, false))].

wait_test_() ->
    [?_assertEqual(2 * ?H, morning_brief:wait(9 * ?H, 11 * ?H)),
     ?_assertEqual(24 * ?H, morning_brief:wait(11 * ?H, 11 * ?H)),
     ?_assertEqual(12 * ?H, morning_brief:wait(23 * ?H, 11 * ?H))].

brief_test() ->
    ?assertEqual(<<"Good morning!\n\n"
                   "Brisbane: Now 24°C, sunny. Today 18-29°C.\n\n"/utf8,
                   "Today's reminders:\n"
                   "  14:30 pick up the parcel\n\n"
                   "While you were away:\n"
                   "  02:14 [appliances] Dryer has finished.">>,
                 morning_brief:brief({ok, <<"Brisbane: Now 24°C, sunny. Today 18-29°C."/utf8>>},
                                     [{<<"14:30">>, <<"pick up the parcel">>}],
                                     [{<<"02:14">>, <<"[appliances] Dryer has finished.">>}])).

brief_empty_test() ->
    ?assertEqual(<<"Good morning!\n\n"
                   "Weather: unavailable (it took too long).\n\n"
                   "No reminders today.\n\n"
                   "Nothing new while you were away.">>,
                 morning_brief:brief({error, <<"it took too long">>}, [], [])).

%% Only the first line of each, and the first ten.
brief_long_away_test() ->
    Away = [{<<"03:00">>, <<"line one\nline two">>} | [{<<"04:00">>, <<"x">>} || _ <- lists:seq(1, 11)]],
    B = morning_brief:brief({ok, <<"w">>}, [], Away),
    ?assertMatch({match, _}, re:run(B, <<"\n  03:00 line one\n">>)),
    ?assertEqual(nomatch, re:run(B, <<"line two">>)),
    ?assertMatch({match, _}, re:run(B, <<"\n  and 2 more$">>)).

%% Anything else goes on to the next route, without asking the process.
handle_pass_test() ->
    ?assertEqual(pass, morning:handle(<<"what's the weather">>, #{chat => 1})).
