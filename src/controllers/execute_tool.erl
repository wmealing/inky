-module(execute_tool).
-behaviour(inky_controller).

-include_lib("kernel/include/file.hrl").

-export([name/0, description/0, actions/0, matches/1, needs_confirm/2, act/2,
         describe/2]).
-export([chat/1, fenced/1, script_args/1, classify/1, run_script/1]).
-ifdef(TEST).
-export([locate/2, secret_arg/2]).
-endif.

%% What can run:
%%   a path ("scripts/x.sh", "~/inky-work/x")  only inside inky_files'
%%                       execute roots (default ~/inky-work), as before.
%%   a bare name ("date")  an executable of that name in the first execute
%%                       root, else the command found on PATH.
%% Everything runs with the first execute root as its working directory,
%% directly (no shell), so pipes, redirects and globs don't work. Arguments
%% naming a secret file (sys.config, .ssh, ...) are refused, though a
%% command like `sh -c' could still get round that.

%% Hard cap on how long a run may take before it's killed.
-define(TIMEOUT_MS, 10000).

%% Cap how much combined stdout/stderr we send back -- Telegram messages
%% have a hard 4096-character limit and tool results are sent as a single
%% message.
-define(MAX_OUTPUT_BYTES, 3000).

name() -> <<"execute_file">>.

%% Match on intent (a run-ish verb plus "file"/"script"/"command") rather
%% than fixed phrases -- real messages don't stick to one word order, e.g.
%% "can you run the script at ..." vs "execute this file for me". A message
%% that starts with the verb ("run date") counts too.
matches(Content) ->
    Verbs = [<<"run">>, <<"execute">>, <<"launch">>],
    Nouns = [<<"file">>, <<"script">>, <<"program">>, <<"command">>],
    (has_any(Content, Verbs) andalso has_any(Content, Nouns))
        orelse re:run(Content, "^\\s*(run|execute|launch)\\s+\\S") =/= nomatch.

has_any(Content, Words) ->
    lists:any(fun(W) -> binary:match(Content, W) =/= nomatch end, Words).

description() -> <<"Runs commands on this machine.">>.

actions() ->
    [#{name => <<"run">>,
       description =>
            iolist_to_binary(["Run a command found on PATH (e.g. date, uptime, df) or an "
                              "executable file in: ",
                              lists:join(", ", inky_files:roots(execute)),
                              ". There is no shell: pipes, redirects and globs don't work."]),
       parameters => #{
            <<"type">> => <<"object">>,
            <<"properties">> => #{
                <<"path">> => #{<<"type">> => <<"string">>,
                                 <<"description">> => <<"Command name (e.g. date) or path of "
                                                        "the file to execute">>},
                <<"args">> => #{<<"type">> => <<"array">>,
                                 <<"items">> => #{<<"type">> => <<"string">>},
                                 <<"description">> => <<"Optional arguments, one per item">>}
            },
            <<"required">> => [<<"path">>]
        }}].

%% A command that changes things, or needs a shell (`shell' is set only by
%% script_args/1, for a command the model wrote in its reply), waits for a
%% yes. See classify/1.
needs_confirm(<<"run">>, #{<<"shell">> := true}) -> true;
needs_confirm(<<"run">>, Args) -> classify(command_line(Args)) =:= confirm.

%% Output goes out as-is in monospace, like a terminal.
act(<<"run">>, #{<<"shell">> := true, <<"path">> := Script}) ->
    {preformatted, run_script(Script)};
act(<<"run">>, Args) ->
    {preformatted, run(Args)}.

describe(<<"run">>, Args) ->
    <<"run `", (command_line(Args))/binary, "`">>.

command_line(#{<<"path">> := Path} = Args) ->
    iolist_to_binary(lists:join(<<" ">>, [Path | maps:get(<<"args">>, Args, [])])).

run(#{<<"path">> := Path} = Args) ->
    ArgList = [unicode:characters_to_list(A) || A <- maps:get(<<"args">>, Args, [])],
    case locate(unicode:characters_to_list(Path), ArgList) of
        {error, Why} ->
            iolist_to_binary(Why);
        {ok, Exe, Argv} ->
            Cwd = work_dir(),
            case [A || A <- Argv, secret_arg(A, Cwd)] of
                [] -> execute(Exe, Argv, Cwd);
                [A | _] -> iolist_to_binary(["Refused: argument ", A,
                                             " names a file holding secrets."])
            end
    end.

%% "run date -u", "execute: x.sh", typed in the chat, run here before the
%% model sees the message. qwen otherwise sometimes skips the tool call and
%% writes a plausible "Exit status: 0 ..." of its own, copied from earlier
%% replies in the history. Only taken when the command is recognisable (a
%% path, or a name that locate/2 finds), so "run the tests" still reaches
%% the model.
-spec chat(binary()) -> {reply, binary()} | pass.
chat(Text) ->
    case re:run(Text, "^\\s*(?:run|execute|launch)(?:\\s*:\\s*|\\s+)(\\S.*?)\\s*$",
                [caseless, unicode, dotall, {capture, all_but_first, binary}]) of
        {match, [Cmd]} ->
            [First | _] = string:lexemes(unicode:characters_to_list(Cmd), " \t\n"),
            case lists:member($/, First) orelse element(1, locate(First, [])) =:= ok of
                true ->
                    {preformatted, Out} =
                        inky_controllers:perform({?MODULE, <<"run">>, #{<<"path">> => Cmd}}),
                    {reply, Out};
                false -> pass
            end;
        nomatch ->
            pass
    end.

%% A command the model wrote in its reply instead of calling the tool:
%% "I'll run a scan ... ```bash\nnmap -sn 192.168.1.0/24\n```". That
%% happens when the message didn't match matches/1, so execute_file was
%% never offered. Only shell-tagged blocks count (an untagged one is as
%% likely to be sample output), and only the first. Comment lines and a
%% leading "$ " prompt are dropped.
-spec fenced(binary()) -> {ok, binary()} | none.
fenced(Text) ->
    case re:run(Text, "```(?:bash|sh|shell|zsh|console|terminal)[ \\t]*\\n(.*?)```",
                [caseless, unicode, dotall, {capture, all_but_first, binary}]) of
        {match, [Body]} ->
            Lines = [strip_prompt(string:trim(L)) || L <- binary:split(Body, <<"\n">>, [global])],
            case [L || L <- Lines, L =/= <<>>, binary:first(L) =/= $#] of
                [] -> none;
                Cmds -> {ok, iolist_to_binary(lists:join(<<"\n">>, Cmds))}
            end;
        nomatch ->
            none
    end.

strip_prompt(<<"$ ", Rest/binary>>) -> string:trim(Rest);
strip_prompt(Line) -> Line.

%% The run arguments for a script from fenced/1.
-spec script_args(binary()) -> map().
script_args(Script) ->
    #{<<"path">> => Script, <<"shell">> => classify_shape(Script) =:= shell}.

%% Commands that change things, or run arbitrary code, if run unasked.
-define(NEEDS_YES,
        ["rm", "rmdir", "mv", "cp", "dd", "shred", "truncate", "ln", "tee", "sed",
         "chmod", "chown", "chgrp", "kill", "killall", "pkill", "shutdown", "reboot",
         "poweroff", "halt", "systemctl", "loginctl", "nmcli", "sudo", "su", "doas",
         "sh", "bash", "zsh", "python", "python3", "perl", "ruby", "node", "erl",
         "escript", "xargs", "find", "git", "dnf", "rpm", "pip", "pip3", "npm",
         "make", "rebar3", "curl", "wget", "crontab", "ssh", "scp", "rsync"]).

%% auto: one plain command, run without asking. confirm: anything else --
%% a command on the list above (or mkfs.*), shell syntax (which needs
%% sh -c), or several lines -- waits for the user to say yes.
-spec classify(binary()) -> auto | confirm.
classify(Script) ->
    Plain = classify_shape(Script) =:= plain,
    case Plain andalso string:lexemes(unicode:characters_to_list(Script), " \t") of
        [Cmd | _] ->
            Base = filename:basename(Cmd),
            case lists:member(Base, ?NEEDS_YES) orelse lists:prefix("mkfs", Base) of
                true -> confirm;
                false -> auto
            end;
        _ ->
            confirm
    end.

%% A plain command goes through run/1, like the tool. Anything with shell
%% syntax or several lines runs under sh -c (only after a yes, see
%% classify/1), still refusing words that name a secret.
-spec run_script(binary()) -> binary().
run_script(Script) ->
    case classify_shape(Script) of
        plain ->
            run(#{<<"path">> => Script});
        shell ->
            Cwd = work_dir(),
            Words = string:lexemes(unicode:characters_to_list(Script), " \t\n|&;<>()'\""),
            case [W || W <- Words, secret_arg(W, Cwd)] of
                [] -> execute(os:find_executable("sh"), ["-c", unicode:characters_to_list(Script)], Cwd);
                [W | _] -> iolist_to_binary(["Refused: ", W, " names a file holding secrets."])
            end
    end.

%% plain: one line, nothing a shell would interpret (quotes included).
classify_shape(Script) ->
    case binary:match(Script, <<"\n">>) =:= nomatch andalso
        re:run(Script, "[|&;<>`$(){}*?\\\\'\"]") =:= nomatch of
        true -> plain;
        false -> shell
    end.

%% {ok, Executable, Args} | {error, Why}. The model often puts the whole
%% command line in `path' ("date -u"), so extra words become arguments.
locate(Path, Args) ->
    case string:lexemes(Path, " \t\n") of
        [] ->
            {error, "Refused: no command given."};
        [Cmd | More] ->
            Argv = More ++ Args,
            case lists:member($/, Cmd) of
                true -> path(Cmd, Argv);
                false -> bare(Cmd, Argv)
            end
    end.

%% Inside the execute roots, or the full path of a command on PATH
%% ("/bin/date"): a bare name could run it anyway. Same file means same
%% inode, so /bin -> /usr/bin symlinks don't matter.
path(Path, Argv) ->
    case in_roots(Path, Argv) of
        {ok, _, _} = Found ->
            Found;
        {error, _} = Err ->
            Exe = os:find_executable(filename:basename(Path)),
            case is_list(Exe) andalso same_file(Path, Exe) of
                true -> {ok, Exe, Argv};
                false -> Err
            end
    end.

same_file(A, B) ->
    case {file:read_file_info(A), file:read_file_info(B)} of
        {{ok, #file_info{inode = I, major_device = D}}, {ok, #file_info{inode = I, major_device = D}}} ->
            true;
        _ ->
            false
    end.

%% A file of that name in the execute root wins, so ~/inky-work/date.sh
%% isn't shadowed; otherwise PATH.
bare(Cmd, Argv) ->
    case in_roots(Cmd, Argv) of
        {ok, _, _} = Found -> Found;
        {error, Why} ->
            case os:find_executable(Cmd) of
                false -> {error, ["No command ", Cmd, " on PATH. ", Why]};
                Exe -> {ok, Exe, Argv}
            end
    end.

in_roots(Path, Argv) ->
    case inky_files:resolve(Path, execute) of
        {error, _} = Err ->
            Err;
        {ok, Full} ->
            case {filelib:is_regular(Full), is_executable(Full)} of
                {false, _} -> {error, io_lib:format("~s doesn't exist.", [Full])};
                {true, false} -> {error, io_lib:format("Refused: ~s is not executable.", [Full])};
                {true, true} -> {ok, Full, Argv}
            end
    end.

is_executable(FullPath) ->
    case file:read_file_info(FullPath) of
        {ok, #file_info{mode = Mode}} -> (Mode band 8#100) =/= 0;
        {error, _} -> false
    end.

%% "cat ../inky/config/sys.config" from ~/inky-work, or "--conf=vm.args".
secret_arg(Arg, Cwd) ->
    Value = lists:last(string:split(Arg, "=", trailing)),
    lists:any(fun(A) ->
                      A =/= "" andalso
                          (inky_files:secret(A) orelse
                           inky_files:secret(inky_files:normalize(filename:join(Cwd, A))))
              end, lists:usort([Arg, Value])).

execute(Exe, ArgList, Cwd) ->
    Port = erlang:open_port({spawn_executable, Exe},
                             [{args, ArgList}, binary, stderr_to_stdout,
                              exit_status, {cd, Cwd}]),
    collect(Port, <<>>).

collect(Port, Acc) ->
    receive
        {Port, {data, Data}} ->
            collect(Port, <<Acc/binary, Data/binary>>);
        {Port, {exit_status, Status}} ->
            format_result(Status, Acc)
    after ?TIMEOUT_MS ->
        erlang:port_close(Port),
        format_timeout(Acc)
    end.

format_result(Status, Output) ->
    iolist_to_binary(io_lib:format("Exit status: ~p~n~s", [Status, maybe_truncate(Output)])).

format_timeout(Output) ->
    iolist_to_binary(io_lib:format(
        "Timed out after ~ps, process killed.~n~s",
        [?TIMEOUT_MS div 1000, maybe_truncate(Output)])).

maybe_truncate(Bin) when byte_size(Bin) > ?MAX_OUTPUT_BYTES ->
    <<(binary:part(Bin, 0, ?MAX_OUTPUT_BYTES))/binary, "\n... (truncated)">>;
maybe_truncate(Bin) ->
    Bin.

%% The first execute root, created if missing (open_port fails on a
%% missing directory).
work_dir() ->
    case inky_files:roots(execute) of
        [R | _] ->
            ok = filelib:ensure_path(R),
            R;
        [] ->
            {ok, Cwd} = file:get_cwd(),
            Cwd
    end.
