-module(execute_tool_tests).

%% Finding what to run: commands on PATH, scripts in the execute root, and
%% arguments that name secrets.

-include_lib("eunit/include/eunit.hrl").

setup() ->
    Base = string:trim(os:cmd("mktemp -d")),
    Work = filename:join(Base, "work"),
    ok = filelib:ensure_dir(filename:join(Work, "x")),
    Script = filename:join(Work, "date"),
    ok = file:write_file(Script, <<"#!/bin/sh\necho mine\n">>),
    ok = file:change_mode(Script, 8#755),
    ok = file:write_file(filename:join(Work, "plain.sh"), <<"echo hi\n">>),
    inky_env:set_local(#{files => [{execute, [Work]}]}),
    Base.

cleanup(Base) ->
    inky_env:unset_local(),
    os:cmd("rm -rf " ++ Base).

locate_test_() ->
    {setup, local, fun setup/0, fun cleanup/1,
     fun(_) ->
             Uptime = os:find_executable("uptime"),
             [%% A bare name on PATH, with the rest of `path' as arguments.
              ?_assertEqual({ok, Uptime, ["-x", "y"]}, execute_tool:locate("uptime -x", ["y"])),
              %% A script in the execute root shadows the PATH command.
              ?_assertMatch({ok, "/" ++ _, []}, execute_tool:locate("date", [])),
              ?_assertEqual(nomatch, string:find(element(2, execute_tool:locate("date", [])), "/bin/")),
              %% Paths stay confined to the root.
              %% A command on PATH by its full path.
              ?_assertMatch({ok, _, []}, execute_tool:locate(Uptime, [])),
              ?_assertMatch({error, _}, execute_tool:locate("/etc/passwd", [])),
              ?_assertMatch({error, _}, execute_tool:locate("plain.sh", [])),
              ?_assertMatch({error, _}, execute_tool:locate("no-such-command-xyz", [])),
              ?_assertMatch({error, _}, execute_tool:locate("  ", [])),
              %% Typed in the chat: run directly, or left for the model.
              ?_assertMatch({reply, <<"Exit status: 0", _/binary>>}, execute_tool:chat(<<"run  uptime">>)),
              ?_assertMatch({reply, <<"Exit status: 0\nmine", _/binary>>}, execute_tool:chat(<<"Execute: date">>)),
              ?_assertMatch({reply, <<"Refused", _/binary>>}, execute_tool:chat(<<"run /etc/passwd">>)),
              ?_assertEqual(pass, execute_tool:chat(<<"run the tests please">>)),
              ?_assertEqual(pass, execute_tool:chat(<<"runner uptime">>)),
              ?_assertEqual(pass, execute_tool:chat(<<"what's the time">>))]
     end}.

secret_arg_test_() ->
    [?_assert(execute_tool:secret_arg("../inky/config/sys.config", "/home/bot/inky-work")),
     ?_assert(execute_tool:secret_arg("--conf=vm.args", "/w")),
     ?_assert(execute_tool:secret_arg("/home/bot/.ssh/authorized_keys", "/w")),
     ?_assertNot(execute_tool:secret_arg("-u", "/w")),
     ?_assertNot(execute_tool:secret_arg("notes.txt", "/w"))].

matches_test_() ->
    [?_assert(execute_tool:matches(<<"run date">>)),
     ?_assert(execute_tool:matches(<<"can you run the date command">>)),
     ?_assert(execute_tool:matches(<<"execute the file date.sh">>)),
     ?_assertNot(execute_tool:matches(<<"what's the weather">>))].

%% A command the model wrote in a reply instead of calling the tool.
fenced_test_() ->
    Reply = <<"I'll proceed with a network scan. This may take a moment.\n\n\n"
              "```bash\nnmap -sn 192.168.1.0/24\n```">>,
    [?_assertEqual({ok, <<"nmap -sn 192.168.1.0/24">>}, execute_tool:fenced(Reply)),
     ?_assertEqual({ok, <<"df -h">>}, execute_tool:fenced(<<"```sh\n# disk\n$ df -h\n\n```">>)),
     ?_assertEqual({ok, <<"a\nb">>}, execute_tool:fenced(<<"```shell\na\nb\n```\n```bash\nc\n```">>)),
     %% Untagged or another language: sample output or code, not a command.
     ?_assertEqual(none, execute_tool:fenced(<<"```\nnmap -sn x\n```">>)),
     ?_assertEqual(none, execute_tool:fenced(<<"```erlang\nio:format(\"x\").\n```">>)),
     ?_assertEqual(none, execute_tool:fenced(<<"```bash\n# only a comment\n```">>)),
     ?_assertEqual(none, execute_tool:fenced(<<"no code here">>))].

classify_test_() ->
    [?_assertEqual(auto, execute_tool:classify(<<"nmap -sn 192.168.1.0/24">>)),
     ?_assertEqual(auto, execute_tool:classify(<<"df -h">>)),
     ?_assertEqual(confirm, execute_tool:classify(<<"rm -rf _build">>)),
     ?_assertEqual(confirm, execute_tool:classify(<<"/usr/bin/rm x">>)),
     ?_assertEqual(confirm, execute_tool:classify(<<"sudo dnf install nmap">>)),
     ?_assertEqual(confirm, execute_tool:classify(<<"mkfs.ext4 /dev/sda1">>)),
     ?_assertEqual(confirm, execute_tool:classify(<<"ps aux | grep beam">>)),
     ?_assertEqual(confirm, execute_tool:classify(<<"echo \"hi\"">>)),
     ?_assertEqual(confirm, execute_tool:classify(<<"date\nuptime">>))].

run_script_test_() ->
    {setup, local, fun setup/0, fun cleanup/1,
     fun(_) ->
             [?_assertMatch(<<"Exit status: 0", _/binary>>, execute_tool:run_script(<<"uptime">>)),
              ?_assertEqual(<<"Exit status: 0\n2\n">>, execute_tool:run_script(<<"echo a b | wc -w | tr -d ' '">>)),
              ?_assertMatch(<<"No command nmapxyz", _/binary>>, execute_tool:run_script(<<"nmapxyz -sn x">>)),
              ?_assertMatch(<<"Refused", _/binary>>, execute_tool:run_script(<<"cat ../config/sys.config | head">>))]
     end}.
