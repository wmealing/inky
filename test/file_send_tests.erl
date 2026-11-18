-module(file_send_tests).

-include_lib("eunit/include/eunit.hrl").

candidates_test_() ->
    C = fun file_mentions:candidates/1,
    [?_assertEqual([<<"learning.md">>, <<"src/core/inky.erl">>],
                   C(<<"Saved to learning.md. See `src/core/inky.erl`, and learning.md again.">>)),
     ?_assertEqual([<<"~/inky-work/todo.md">>], C(<<"(in ~/inky-work/todo.md)">>)),
     ?_assertEqual([<<"notes/plan">>], C(<<"look in notes/plan\n">>)),
     ?_assertEqual([], C(<<"1/2 cup, version 3.5, https://example.com/a.html and www.x.com">>)),
     ?_assertEqual([], C(<<"no files here.">>))].

request_test_() ->
    R = fun file_mentions:request/1,
    [?_assertEqual({ok, <<"learning.md">>}, R(<<"send me learning.md">>)),
     ?_assertEqual({ok, <<"notes/plan.txt">>}, R(<<"Can you download notes/plan.txt?">>)),
     ?_assertEqual({ok, <<"todo.md">>}, R(<<"please get me the file todo.md please">>)),
     ?_assertEqual({ok, <<"Learning.md">>}, R(<<"Send me the Learning.md">>)),
     ?_assertEqual({ok, <<"learning.md">>}, R(<<"/get learning.md">>)),
     ?_assertEqual({ok, <<"learning.md">>}, R(<<"/get@inky_bot `learning.md`">>)),
     ?_assertEqual({error, nil}, R(<<"/get">>)),
     ?_assertEqual({error, nil}, R(<<"send me the weather">>)),
     ?_assertEqual({error, nil}, R(<<"send me weather">>)),
     ?_assertEqual({error, nil}, R(<<"send me a.md and b.md">>)),
     ?_assertEqual({error, nil}, R(<<"what's in learning.md">>))].

%% A read root of our own, seen only by the tests' process.
files_test_() ->
    {setup, local,
     fun() ->
             %% pwd -P: on macOS the temp dir is under a symlink (/var).
             Dir = string:trim(os:cmd("cd \"$(mktemp -d)\" && pwd -P")),
             ok = file:write_file(filename:join(Dir, "learning.md"), <<"hi">>),
             ok = file:make_dir(filename:join(Dir, "sub")),
             ok = file:write_file(filename:join(Dir, "bot.config"), <<"token">>),
             inky_env:set_local(#{files => [{read, [Dir]}]}),
             Dir
     end,
     fun(Dir) -> inky_env:unset_local(), os:cmd("rm -rf " ++ Dir) end,
     fun(Dir) ->
             Full = filename:join(Dir, "learning.md"),
             [?_assertEqual({ok, Full}, file_send:check(<<"learning.md">>)),
              ?_assertMatch({error, <<"There's no ", _/binary>>}, file_send:check(<<"nope.md">>)),
              ?_assertMatch({error, _}, file_send:check(<<"sub">>)),
              ?_assertMatch({error, <<"Refused: ", _/binary>>}, file_send:check(<<"bot.config">>)),
              ?_assertMatch({error, <<"Refused: ", _/binary>>}, file_send:check(<<"/etc/hosts">>)),
              ?_assertEqual({reply_document, Full}, file_send:handle(<<"send me learning.md">>, #{})),
              ?_assertMatch({reply, <<"There's no ", _/binary>>},
                            file_send:handle(<<"/get nope.md">>, #{})),
              ?_assertEqual(pass, file_send:handle(<<"send me the weather">>, #{})),
              ?_assertMatch([[{<<"📎 learning.md"/utf8>>, <<"f:", _/binary>>}]],
                            file_send:buttons(<<"Saved to learning.md. bot.config, nope.md, sub/">>)),
              ?_assertEqual([], file_send:buttons(<<"nothing">>)),
              %% A press is checked again, as if typed.
              ?_assertEqual({answer, iolist_to_binary(["There's no ", Dir, "/nope.md."])},
                            file_send:callback(<<"f:nope.md">>, #{chat => 1})),
              ?_assertEqual(pass, file_send:callback(<<"tv:power">>, #{chat => 1}))]
     end}.
