-module(memory_tests).

-include_lib("eunit/include/eunit.hrl").

command_test_() ->
    C = fun memory:command/1,
    [?_assertEqual({remember, <<"the pump was serviced in March">>},
                   C(<<"remember that the pump was serviced in March.">>)),
     ?_assertEqual({remember, <<"gate code is 4412">>}, C(<<"Remember: gate code is 4412">>)),
     ?_assertEqual({remember, <<"the spare key is in the shed">>},
                   C(<<"/remember the spare key is in the shed">>)),
     ?_assertEqual({remember, <<"to feed the fish">>}, C(<<"please remember to feed the fish">>)),
     %% A question is a search, not something to keep.
     ?_assertEqual({recall, <<"the pump">>}, C(<<"remember the pump?">>)),
     ?_assertEqual({recall, <<"we fixed the fence">>}, C(<<"remember when we fixed the fence?">>)),
     ?_assertEqual({recall, <<"the pump">>}, C(<<"what do you remember about the pump?">>)),
     ?_assertEqual({recall, <<"gate">>}, C(<<"/recall gate">>)),
     ?_assertEqual({recall, <<"the boat">>}, C(<<"do you remember the boat">>)),
     ?_assertEqual(list, C(<<"memories">>)),
     ?_assertEqual(list, C(<<"/memories">>)),
     ?_assertEqual(list, C(<<"What do you remember?">>)),
     ?_assertEqual(list, C(<<"show my memories">>)),
     ?_assertEqual({forget, 3}, C(<<"forget memory 3">>)),
     ?_assertEqual({forget, 3}, C(<<"delete memory #3">>)),
     ?_assertEqual({forget, <<"the pump">>}, C(<<"forget the memory about the pump">>)),
     %% Not ours: reminders, devices, ordinary chat.
     ?_assertEqual(pass, C(<<"remind me to call mum at 7pm">>)),
     ?_assertEqual(pass, C(<<"forget device graviton">>)),
     ?_assertEqual(pass, C(<<"I can't remember where I put it">>)),
     ?_assertEqual(pass, C(<<"remember">>)),
     ?_assertEqual({remember_private, <<"the alarm is 1234">>},
                   C(<<"remember privately that the alarm is 1234">>)),
     ?_assertEqual({remember_private, <<"the safe is behind the painting">>},
                   C(<<"remember secretly: the safe is behind the painting">>))].

private_test_() ->
    P = fun(T) -> memory_store:private(#{text => T}) end,
    [?_assert(P(<<"the door code is 674567">>)),
     ?_assert(P(<<"the router password is Skyring44">>)),
     ?_assert(P(<<"bank PIN 1234">>)),
     ?_assert(P(<<"Passwords are in the safe">>)),
     ?_assertNot(P(<<"the bins go out Tuesday night">>)),
     ?_assert(memory_store:private(#{text => <<"the alarm is 1234">>, private => true}))].

words_test_() ->
    [?_assertEqual([<<"pump">>, <<"serviced">>], memory_store:words(<<"The pumps were serviced!">>)),
     ?_assertEqual([<<"4412">>, <<"code">>, <<"gate">>], memory_store:words(<<"Gate code: 4412">>)),
     ?_assertEqual([], memory_store:words(<<"what was it?">>))].

rank_test_() ->
    M = fun(Id, T) -> #{id => Id, text => T, by => <<"w">>, at => 0} end,
    All = [M(1, <<"the pump was serviced in March">>), M(2, <<"gate code is 4412">>),
           M(3, <<"new pump filter ordered">>)],
    Ids = fun(Ms) -> [Id || #{id := Id} <- Ms] end,
    [?_assertEqual([3, 1], Ids(memory_store:rank(<<"pumps">>, All))),        %% newest first on a tie
     ?_assertEqual([1, 3], Ids(memory_store:rank(<<"pump serviced">>, All))), %% more words first
     ?_assertEqual([2], Ids(memory_store:rank(<<"what's the gate code?">>, All))),
     ?_assertEqual([], Ids(memory_store:rank(<<"boat">>, All))),
     ?_assertEqual([], Ids(memory_store:rank(<<"the">>, All)))].

%% The real store, in a file of its own.
store_test_() ->
    {setup,
     fun() ->
         File = filename:join(string:trim(os:cmd("mktemp -d")), "memory.dets"),
         {ok, Pid} = memory_store:start_link(#{file => File}),
         unlink(Pid),
         {Pid, File}
     end,
     fun({Pid, File}) ->
         gen_server:stop(Pid),
         os:cmd("rm -rf " ++ filename:dirname(File))
     end,
     fun(_) ->
         {ok, #{id := 1}} = memory_store:add(<<"wmealing">>, <<"the pump was serviced in March">>),
         {ok, #{id := 2}} = memory_store:add(<<"wmealing">>, <<"gate code is 4412">>),
         {ok, #{id := 3}} = memory_store:add(<<"wmealing">>, <<"pump filter ordered">>),
         Ambiguous = memory_store:forget(<<"pump">>),
         Forgot = memory_store:forget(<<"gate code">>),
         Missing = memory_store:forget(9),
         {ok, #{id := 4}} = memory_store:add(<<"wmealing">>, <<"boat is at the marina">>),
         Ctx = #{user => <<"wmealing">>, chat => 1},
         [?_assertMatch({ambiguous, [_, _]}, Ambiguous),
          ?_assertMatch({ok, #{id := 2}}, Forgot),
          ?_assertEqual(not_found, Missing),
          ?_assertEqual([1, 3, 4], [Id || #{id := Id} <- memory_store:list()]),
          ?_assertMatch({reply, <<"Remembered:\n#1 (", _/binary>>}, memory:handle(<<"memories">>, Ctx)),
          ?_assertMatch({reply, <<"I don't remember anything about the moon.">>},
                        memory:handle(<<"what do you remember about the moon?">>, Ctx)),
          ?_assertMatch(<<"pump filter ordered (saved ", _/binary>>,
                        hd(binary:split(memory_tool:dispatch(#{<<"query">> => <<"filter">>}), <<"\n">>))),
          ?_assertEqual(pass, memory:handle(<<"what's the weather?">>, Ctx))]
     end}.

%% The same words again aren't kept twice, and notes/1 finds what may answer a
%% question that doesn't say "remember".
dedupe_and_notes_test_() ->
    {setup,
     fun() ->
         File = filename:join(string:trim(os:cmd("mktemp -d")), "memory.dets"),
         {ok, Pid} = memory_store:start_link(#{file => File}),
         unlink(Pid),
         {Pid, File}
     end,
     fun({Pid, File}) ->
         gen_server:stop(Pid),
         os:cmd("rm -rf " ++ filename:dirname(File))
     end,
     fun(_) ->
         {ok, #{id := 1}} = memory_store:add(<<"w">>, <<"the door code is 674567">>),
         Again = memory_store:add(<<"w">>, <<"The door  code is 674567">>),
         [?_assertMatch({already, #{id := 1}}, Again),
          ?_assertEqual(1, length(memory_store:list())),
          ?_assertEqual([], memory:notes(<<"how's the weather?">>)),
          ?_assertNot(memory_tool:matches(<<"how's the weather?">>))]
     end}.

%% Private memories never reach the model, but a question that names one is
%% answered from the store.
private_store_test_() ->
    {setup,
     fun() ->
         File = filename:join(string:trim(os:cmd("mktemp -d")), "memory.dets"),
         {ok, Pid} = memory_store:start_link(#{file => File}),
         unlink(Pid),
         {Pid, File}
     end,
     fun({Pid, File}) ->
         gen_server:stop(Pid),
         os:cmd("rm -rf " ++ filename:dirname(File))
     end,
     fun(_) ->
         Ctx = #{user => <<"w">>, chat => 1},
         Saved = memory:handle(<<"remember that the router password is Skyring44">>, Ctx),
         {reply_private, _} = memory:handle(<<"remember privately that the alarm is 1234">>, Ctx),
         {ok, _} = memory_store:add(<<"w">>, <<"the router is in the hall cupboard">>),
         Tool = memory_tool:dispatch(#{<<"query">> => <<"router">>}),
         [?_assertMatch({reply_private, <<"Remembered (#1, private): the router password is Skyring44\nPrivate:", _/binary>>},
                        Saved),
          %% The model gets the open one, never the password.
          ?_assertMatch([<<"the router is in the hall cupboard (saved ", _/binary>>],
                        memory:notes(<<"where is the router?">>)),
          ?_assertEqual(nomatch, binary:match(Tool, <<"Skyring44">>)),
          ?_assertNotEqual(nomatch, binary:match(Tool, <<"1 private memory also matches">>)),
          ?_assertEqual([], memory:notes(<<"what is the alarm?">>)),
          %% A question naming a private one is answered here, not by the model.
          ?_assertMatch({reply_private, <<"From memory:\n#1 (", _/binary>>},
                        memory:handle(<<"what is the router password?">>, Ctx)),
          ?_assertMatch({reply_private, <<"From memory:\n#2 (", _/binary>>},
                        memory:handle(<<"what's the alarm?">>, Ctx)),
          %% Not all its words: the model's, with no private notes.
          ?_assertEqual(pass, memory:handle(<<"what's the router doing?">>, Ctx)),
          ?_assertEqual(pass, memory:handle(<<"the router password is weird">>, Ctx)),
          ?_assertMatch({reply_private, <<"Remembered:\n#1 (", _/binary>>}, memory:handle(<<"memories">>, Ctx)),
          %% Only the open one: logged as usual.
          ?_assertMatch({reply, _}, memory:handle(<<"what do you remember about the hall?">>, Ctx))]
     end}.
