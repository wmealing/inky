-module(fact_tests).

%% The fact pipeline's pure parts: splitting text, resolving times, and the
%% rule-based extraction of who/what/when/where/how/why.

-include_lib("eunit/include/eunit.hrl").
-include("fact.hrl").

%% Saturday 31 Oct 2026, 00:00 UTC (10:00 in Brisbane).
-define(NOW, 1793404800).

sentences_test() ->
    ?assertEqual([<<"I fixed the pump on Tuesday.">>, <<"Then I went to Brisbane!">>,
                  <<"Did it rain?">>],
                 fact_text:sentences(<<"I fixed the pump on Tuesday. Then I went to Brisbane! Did it rain?">>)).

time_test_() ->
    At = fun(T) -> fact_time:format(fact_time:resolve(T, ?NOW)) end,
    [?_assertEqual(<<"2026-11-01 12:00">>, At(<<"tomorrow">>)),
     ?_assertEqual(<<"2026-10-30 12:00">>, At(<<"yesterday">>)),
     ?_assertEqual(<<"2026-11-03 12:00">>, At(<<"next tuesday">>)),
     ?_assertEqual(undefined, fact_time:resolve(<<"blah">>, ?NOW))].

extract_test_() ->
    {setup, fun() -> ok = fact_dict:load() end,
     fun(_) ->
         Ctx = #{speaker => user, username => <<"wmealing">>, chat_id => 1, said_at => ?NOW},
         Pump = fact_rules:extract(<<"I fixed the pump on Tuesday in the shed because it leaked.">>, Ctx),
         Trip = fact_rules:extract(<<"Athene is going to Sydney next week by train.">>, Ctx),
         [?_assertEqual(<<"wmealing">>, Pump#fact.who),     %% "I" is the speaker
          ?_assertEqual(<<"fixed the pump">>, Pump#fact.what),
          ?_assertEqual(<<"tuesday">>, Pump#fact.when_text),
          ?_assertEqual(<<"the shed">>, Pump#fact.where),
          ?_assertEqual(<<"it leaked">>, Pump#fact.why),
          ?_assertEqual(rule, Pump#fact.source),
          ?_assertEqual(<<"Athene">>, Trip#fact.who),
          ?_assertEqual(<<"Sydney">>, Trip#fact.where),
          ?_assertEqual(<<"train">>, Trip#fact.how),
          ?_assertEqual(<<"next week">>, Trip#fact.when_text),
          %% The sentence is kept verbatim, and its keywords indexed.
          ?_assertEqual(<<"Athene is going to Sydney next week by train.">>, Trip#fact.text),
          ?_assert(lists:member(<<"sydney">>, Trip#fact.keywords))]
     end}.
