-module(inky_controllers_tests).

%% Running controllers: discovery, the functions offered to the model,
%% when a yes is needed, and the audit log.

-include_lib("eunit/include/eunit.hrl").

setup() ->
    _ = application:load(inky),
    Base = string:trim(os:cmd("mktemp -d")),
    Work = filename:join(Base, "work"),
    ok = filelib:ensure_dir(filename:join(Work, "x")),
    ok = file:write_file(filename:join(Work, "old.txt"), <<"old\n">>),
    application:set_env(inky, files, [{read, [Work]}, {write, [Work]}, {execute, [Work]}]),
    application:set_env(inky, controller_log, filename:join(Base, "controllers.log")),
    Base.

cleanup(Base) ->
    application:unset_env(inky, files),
    application:unset_env(inky, controller_log),
    os:cmd("rm -rf " ++ Base).

controllers_test_() ->
    {setup, fun setup/0, fun cleanup/1,
     fun(Base) ->
             Log = filename:join(Base, "controllers.log"),
             Work = filename:join(Base, "work"),
             [%% Found by behaviour; one action keeps the controller's own name.
              ?_assertEqual([execute_tool, samsung_controller, write_file_tool], lists:sort(inky_controllers:all())),
              ?_assertEqual({ok, execute_tool, <<"run">>}, inky_controllers:lookup(<<"execute_file">>)),
              ?_assertEqual(error, inky_controllers:lookup(<<"execute_file_run">>)),
              ?_assertMatch([#{<<"function">> := #{<<"name">> := <<"write_file">>}}],
                            inky_controllers:schemas(<<"save this to a file">>)),
              ?_assertEqual([], inky_controllers:schemas(<<"what's the weather">>)),

              %% A plain command runs; one that changes things waits.
              ?_assertMatch({preformatted, <<"Exit status: 0", _/binary>>},
                            inky_controllers:request(<<"execute_file">>, #{<<"path">> => <<"uptime">>})),
              ?_assertMatch({confirm, <<"I'd like to run `rm -rf x`.", _/binary>>,
                             {execute_tool, <<"run">>, _}},
                            inky_controllers:request(<<"execute_file">>,
                                                     #{<<"path">> => <<"rm">>, <<"args">> => [<<"-rf">>, <<"x">>]})),
              %% Shell syntax from a reply always waits, and runs under sh once confirmed.
              ?_assertMatch({confirm, _, _},
                            inky_controllers:request(<<"execute_file">>,
                                                     execute_tool:script_args(<<"echo a | wc -c">>))),
              ?_assertMatch({preformatted, <<"Exit status: 0\n", _/binary>>},
                            inky_controllers:perform({execute_tool, <<"run">>,
                                                      execute_tool:script_args(<<"echo a | wc -c">>)})),

              %% A new file is written at once; replacing one waits.
              ?_assertMatch(<<"Wrote ", _/binary>>,
                            inky_controllers:request(<<"write_file">>,
                                                     #{<<"path">> => <<"new.txt">>, <<"content">> => <<"x">>})),
              ?_assertMatch({confirm, <<"I'd like to overwrite old.txt.", _/binary>>, _},
                            inky_controllers:request(<<"write_file">>,
                                                     #{<<"path">> => <<"old.txt">>, <<"content">> => <<"x">>})),
              ?_assertEqual({ok, <<"old\n">>}, file:read_file(filename:join(Work, "old.txt"))),

              ?_assertEqual(unknown, inky_controllers:request(<<"no_such">>, #{})),

              %% Everything carried out is logged, described as it was before acting.
              ?_test(begin
                         {ok, Text} = file:read_file(Log),
                         ?assertMatch({_, _}, binary:match(Text, <<"run `uptime` -> Exit status: 0">>)),
                         ?assertMatch({_, _}, binary:match(Text, <<" write new.txt -> Wrote ">>)),
                         ?assertEqual(nomatch, binary:match(Text, <<"rm -rf">>))
                     end)]
     end}.

audit_line_test() ->
    ?assertEqual(<<"T run `x` -> first\n">>,
                 inky_controllers:audit_line("T", <<"run `x`">>, {preformatted, <<"first\nsecond">>})).
