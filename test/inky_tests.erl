-module(inky_tests).

-include_lib("eunit/include/eunit.hrl").

polling(Ref) -> #{method => longpoll, active => true, ref => Ref}.

first_sight_starts_the_clock_test() ->
    ?assertEqual({ok, {{polling, r1}, 1000}}, inky:poll_check(polling(r1), undefined, 1000)).

same_request_within_limit_is_fine_test() ->
    ?assertEqual({ok, {{polling, r1}, 0}},
                 inky:poll_check(polling(r1), {{polling, r1}, 0}, 90000)).

same_request_past_limit_is_stalled_test() ->
    ?assertEqual({stalled, 90001},
                 inky:poll_check(polling(r1), {{polling, r1}, 0}, 90001)).

new_request_resets_the_clock_test() ->
    ?assertEqual({ok, {{polling, r2}, 500000}},
                 inky:poll_check(polling(r2), {{polling, r1}, 0}, 500000)).

not_polling_for_too_long_is_stalled_test() ->
    Idle = #{method => longpoll, active => false, ref => undefined},
    ?assertEqual({ok, {idle, 0}}, inky:poll_check(Idle, {idle, 0}, 30000)),
    ?assertMatch({stalled, _}, inky:poll_check(Idle, {idle, 0}, 120000)),
    ?assertMatch({stalled, _},
                 inky:poll_check(#{method => undefined, active => false, ref => undefined},
                                 {idle, 0}, 120000)).

stopping_after_polling_restarts_the_clock_test() ->
    Idle = #{method => longpoll, active => false, ref => undefined},
    ?assertEqual({ok, {idle, 100000}}, inky:poll_check(Idle, {{polling, r1}, 0}, 100000)).

%% Updates that aren't text messages are skipped, not crashed on.

msg(Fields) -> #{<<"update_id">> => 1, <<"message">> => Fields}.

text_message_test() ->
    U = msg(#{<<"chat">> => #{<<"id">> => 42}, <<"text">> => <<"hello">>,
              <<"from">> => #{<<"username">> => <<"wmealing">>}}),
    ?assertMatch({ok, 42, <<"hello">>, <<"wmealing">>, _}, inky:text_message(U)).

no_username_is_a_stranger_test() ->
    U = msg(#{<<"chat">> => #{<<"id">> => 42}, <<"text">> => <<"/start">>,
              <<"from">> => #{<<"first_name">> => <<"x">>}}),
    ?assertMatch({ok, 42, <<"/start">>, <<>>, _}, inky:text_message(U)).

my_chat_member_is_ignored_test() ->
    ?assertEqual(ignore, inky:text_message(#{<<"update_id">> => 1,
                                             <<"my_chat_member">> => #{}})).

photo_without_text_is_ignored_test() ->
    ?assertEqual(ignore, inky:text_message(msg(#{<<"chat">> => #{<<"id">> => 42},
                                                 <<"photo">> => []}))).

edited_message_is_ignored_test() ->
    ?assertEqual(ignore, inky:text_message(#{<<"update_id">> => 1,
                                             <<"edited_message">> => #{}})).

callback_query_test() ->
    U = #{<<"update_id">> => 7,
          <<"callback_query">> => #{<<"id">> => <<"99">>, <<"data">> => <<"tv:k:Play">>,
                                    <<"from">> => #{<<"username">> => <<"wmealing">>},
                                    <<"message">> => #{<<"message_id">> => 5,
                                                       <<"chat">> => #{<<"id">> => 42}}}},
    ?assertEqual({ok, <<"99">>, <<"tv:k:Play">>, <<"wmealing">>, {42, 5}}, inky:callback_query(U)),
    ?assertEqual(ignore, inky:callback_query(#{<<"message">> => #{}})).

clear_command_test_() ->
    Yes = [<<"/clear">>, <<"/new">>, <<"/reset">>, <<"/clear@inkybot">>, <<"/NEW">>,
           <<"clear the context">>, <<"clear context">>, <<"reset our conversation">>,
           <<"new conversation">>, <<"start over">>, <<"start fresh!">>],
    No = [<<"/clearly">>, <<"clear the dryer">>, <<"start the dryer">>,
          <<"what's new?">>, <<"/newsfeed">>, <<"clear">>],
    [?_assert(inky:is_clear_command(T)) || T <- Yes] ++
        [?_assertNot(inky:is_clear_command(T)) || T <- No].
