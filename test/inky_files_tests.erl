-module(inky_files_tests).

%% Path confinement for the file tools, against a real temporary tree.

-include_lib("eunit/include/eunit.hrl").

setup() ->
    Base = filename:join(string:trim(os:cmd("mktemp -d")), "t"),
    Work = filename:join(Base, "work"),
    Src = filename:join(Base, "src"),
    ok = filelib:ensure_dir(filename:join(Work, "x")),
    ok = filelib:ensure_dir(filename:join(Src, "config/x")),
    ok = file:write_file(filename:join(Src, "a.erl"), <<"-module(a).">>),
    ok = file:write_file(filename:join(Work, "notes.md"), <<"saved">>),
    ok = file:write_file(filename:join(Src, "config/sys.config"), <<"secret">>),
    ok = file:make_symlink("/etc", filename:join(Work, "escape")),
    inky_env:set_local(#{files => [{read, [Src, Work]}, {write, [Work]}, {execute, [Work]}]}),
    {Base, Work, Src}.

cleanup({Base, _, _}) ->
    inky_env:unset_local(),
    os:cmd("rm -rf " ++ filename:dirname(Base)).

files_test_() ->
    {setup, local, fun setup/0, fun cleanup/1,
     fun({_Base, Work, Src}) ->
             %% macOS: /var/folders is a symlink to /private/var/folders, so
             %% compare against what the checker resolves the roots to.
             {ok, RSrc} = inky_files:resolve(Src, read),
             [?_assertEqual({ok, filename:join(RSrc, "a.erl")}, inky_files:resolve("a.erl", read)),
              ?_assertMatch({ok, _}, inky_files:resolve(filename:join(Work, "new/file.txt"), write)),
              %% Relative: the root that has it, else the first root.
              ?_assertEqual({ok, filename:join(element(2, inky_files:resolve(Work, read)), "notes.md")},
                            inky_files:resolve("notes.md", read)),
              ?_assertEqual({ok, filename:join(RSrc, "new.md")}, inky_files:resolve("new.md", read)),
              ?_assertMatch({error, _}, inky_files:resolve("../../../../etc/passwd", read)),
              ?_assertMatch({error, _}, inky_files:resolve("/etc/passwd", read)),
              %% A symlink inside a root that points outside it.
              ?_assertMatch({error, _}, inky_files:resolve(filename:join(Work, "escape/passwd"), read)),
              %% Secrets, even inside a root.
              ?_assertMatch({error, _}, inky_files:resolve("config/sys.config", read)),
              %% Source is readable but not writable with this config.
              ?_assertMatch({error, _}, inky_files:resolve(filename:join(Src, "a.erl"), write)),
              %% A sibling whose name starts with the root's name isn't inside it.
              ?_assertMatch({error, _}, inky_files:resolve(Work ++ "-evil/x", write))]
     end}.

normalize_test() ->
    ?assertEqual("/a/c", inky_files:normalize("/a/b/../c/.")),
    ?assertEqual("/", inky_files:normalize("/../..")).

secret_test() ->
    ?assert(inky_files:secret("/home/bot/inky/config/sys.config")),
    ?assert(inky_files:secret("/home/bot/inky/config/bot.config.example")),
    ?assert(inky_files:secret("/home/bot/.ssh/authorized_keys")),
    ?assert(inky_files:secret("/home/bot/inky-release/releases/0.1.0/vm.args")),
    ?assertNot(inky_files:secret("/home/bot/inky/config/sys.config.example")),
    ?assertNot(inky_files:secret("/home/bot/inky/src/track.erl")).

%% "~" against a given home, so nothing has to change HOME.
expand_test_() ->
    [?_assertEqual("/h", inky_files:expand("~", "/h")),
     ?_assertEqual("/h/convos", inky_files:expand("~/convos", "/h")),
     ?_assertEqual("/abs", inky_files:expand("/abs", "/h")),
     ?_assertEqual("~other", inky_files:expand("~other", "/h"))].
