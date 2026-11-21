-module(bravia_command).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([match_key/2, match_app/2, match_input/2, run/1, parse/1, handle/2, problem/1]).
-export_type([answer/0, command/0, tv_input/0, tv_app/0, found_tv/0, problem/0, match/1]).
-moduledoc(~" /tv: the Sony TV from chat, answered in inky:routes/0 before the model.

   /tv                    status, what's set up and how to set up the rest,
                          and the commands
   /tv on | off           /tv volume 20 | up | down [N]   /tv mute | unmute
   /tv inputs             /tv input hdmi 2
   /tv apps               /tv app netflix
   /tv play | pause | stop | back | home | ok | up | down 3 | next ...
   /tv keys               /tv key <any key the TV lists>
   /tv type <text>        into the text box open on the TV
   /tv remote             all of it as buttons (bravia_remote)

 Typed explicitly, so they act at once (no confirmation). Everything but
 the status and the input list needs the TV's IP-control key; without it
 the reply says how to set one up.

 Written in Gleam, compiled to src/gleam/bravia_command.erl; the TV itself
 is bravia (Erlang), reached through bravia_command_ffi. From Erlang,
 handle/2 returns {reply, Text}, bravia_remote's keyboard, or pass. run/1
 and problem/1 are for bravia_remote and home_remote, so their buttons act
 and word things as typing does: run(help), run(status),
 run({power, true}), run({key, Name, Times}), run({volume_by, 2}),
 run({input, Title}), run({app, Title}), run({type, Text});
 problem({error, Reason}) for one of bravia's errors.").

-type answer() :: {reply, binary()} | {reply_keyboard, binary(), gleam@dynamic:dynamic_()} | pass.

-type command() :: help | status | {power, boolean()} | {mute, boolean()} | volume_status | {volume, integer()} | {volume_by, integer()} | inputs | {input, binary()} | apps | {app, binary()} | keys | {key, binary(), integer()} | {type, binary()} | remote | {unknown, binary()}.

-type tv_input() :: {tv_input, binary(), binary(), boolean()}.

-type tv_app() :: {tv_app, binary(), binary()}.

-type found_tv() :: {found_tv, binary(), binary(), binary()}.

-type problem() :: not_configured | needs_key | display_off | no_text_field | timeout | {api, integer(), binary()} | {other, binary()}.

-type match(EAW) :: {found, EAW} | not_found | {ambiguous, list(EAW)}.

-spec tick(boolean()) -> binary().
tick(Done) ->
    case Done of
        true ->
            ~"[x]";

        false ->
            ~"[ ]"
    end.

-spec address_steps() -> binary().
address_steps() ->
    case bravia_command_ffi:find() of
        [Tv | More] ->
            <<<<<<<<<<<<<<"Found a BRAVIA "/utf8, (erlang:element(4, Tv))/binary>>/binary, " at "/utf8>>/binary, (erlang:element(3, Tv))/binary>>/binary, (case More of
                [] ->
                    ~"";

                _ ->
                    <<<<" (and "/utf8, (erlang:integer_to_binary(erlang:length(More)))/binary>>/binary, " more)"/utf8>>
            end)/binary>>/binary, ". In config/sys.config, in the inky section, add\n  {bravia, [{mac, \""/utf8>>/binary, (erlang:element(2, Tv))/binary>>/binary, "\"}]}\n(the MAC rather than the IP keeps working when the router gives the TV a new address)."/utf8>>;

        [] ->
            ~"The TV's address: in config/sys.config, in the inky section, add
  {bravia, [{mac, \"<the TV's MAC>\"}]}
(or {host, \"192.168.1.x\"}). /devices shows the MAC; the mac form keeps working when the router gives the TV a new IP."
    end.

-spec explain(problem()) -> binary().
explain(Why) ->
    case Why of
        needs_key ->
            case bravia:has_key() of
                true ->
                    <<"The TV refused the key. Check that bravia psk matches the Pre-Shared Key set on the TV.\n\n"/utf8, "The key: on the TV, Settings > Network > Home network > IP control:
  Authentication: Normal and Pre-Shared Key
  Pre-Shared Key: choose one
then add {psk, \"<that key>\"} to the bravia settings in config/sys.config."/utf8>>;

                false ->
                    <<"That needs the TV's IP-control key.\n\n"/utf8, "The key: on the TV, Settings > Network > Home network > IP control:
  Authentication: Normal and Pre-Shared Key
  Pre-Shared Key: choose one
then add {psk, \"<that key>\"} to the bravia settings in config/sys.config."/utf8>>
            end;

        no_text_field ->
            ~"There's no text box open on the TV. Open one (a search box, say), then send it again.";

        display_off ->
            ~"The TV is in standby; turn it on first with /tv on.";

        not_configured ->
            address_steps();

        timeout ->
            ~"The TV didn't answer. Is it plugged in and on the network?";

        {api, Code, Text} ->
            <<<<<<<<"The TV said no: "/utf8, Text/binary>>/binary, " (error "/utf8>>/binary, (erlang:integer_to_binary(Code))/binary>>/binary, ")."/utf8>>;

        {other, What} ->
            <<"Couldn't reach the TV: "/utf8, What/binary>>
    end.

-spec status_line() -> binary().
-doc(~" A fresh reading, worded as the \"tv\" sensor words it.").
status_line() ->
    case bravia_command_ffi:reading() of
        {ok, Text} ->
            Text;

        {error, Why} ->
            explain(Why)
    end.

-spec overview() -> binary().
overview() ->
    Address = bravia:configured(),
    Key = bravia:has_key(),
    Status = case Address of
        true ->
            status_line();

        false ->
            ~"The TV isn't set up yet."
    end,
    Finish = case {Address, Key} of
        {true, true} ->
            ~"";

        {_, _} ->
            <<<<<<"\n\nTo finish setting up:\n"/utf8, (case Address of
                true ->
                    ~"";

                false ->
                    <<(address_steps())/binary, "\n"/utf8>>
            end)/binary>>/binary, (case Key of
                true ->
                    ~"";

                false ->
                    <<"The key: on the TV, Settings > Network > Home network > IP control:
  Authentication: Normal and Pre-Shared Key
  Pre-Shared Key: choose one
then add {psk, \"<that key>\"} to the bravia settings in config/sys.config."/utf8, "\n"/utf8>>
            end)/binary>>/binary, "Then deploy with make deploy-full (a plain deploy keeps the old settings)."/utf8>>
    end,
    <<<<<<<<<<<<<<<<<<<<<<<<Status/binary, "\n\nSetup:\n"/utf8>>/binary, (tick(Address))/binary>>/binary, " address"/utf8>>/binary, (case Address of
        true ->
            ~"";

        false ->
            ~" (needed for anything)"
    end)/binary>>/binary, "\n"/utf8>>/binary, (tick(Key))/binary>>/binary, " IP-control key"/utf8>>/binary, (case Key of
        true ->
            ~"";

        false ->
            ~" (needed for what's playing and every control)"
    end)/binary>>/binary, Finish/binary>>/binary, "\n\nTo turn the TV on from standby, also set Settings > Network > Remote start to On."/utf8>>/binary, "\n\n"/utf8>>/binary, "Commands:
/tv status
/tv on, /tv off
/tv volume 20, /tv volume up, /tv volume down 10
/tv mute, /tv unmute
/tv inputs, /tv input hdmi 2
/tv apps, /tv app netflix
/tv play, pause, stop, back, home, ok
/tv up, down, left, right (or down 3), next, prev, forward, rewind
/tv channel up, /tv keys, /tv key <name>
/tv type <text>: into the TV's open text box
/tv remote: all of it as buttons"/utf8>>.

-spec press(binary(), integer()) -> {ok, nil} | {error, problem()}.
-doc(~" Times presses, a moment apart so the TV sees each one; stops at the
 first that fails.").
press(Code, Times) ->
    case bravia_command_ffi:press(Code) of
        {ok, nil} when Times > 1 ->
            gleam_erlang_ffi:sleep(300),
            press(Code, Times - 1);

        Result ->
            Result
    end.

-spec said({ok, nil} | {error, problem()}, binary()) -> binary().
said(Result, Text) ->
    case Result of
        {ok, nil} ->
            Text;

        {error, Why} ->
            explain(Why)
    end.

-spec squash(binary()) -> binary().
squash(Text) ->
    _pipe = string:lowercase(Text),
    _pipe@1 = gleam@string:to_graphemes(_pipe),
    _pipe@2 = gleam@list:filter(_pipe@1, fun(_capture) ->
        gleam_stdlib:contains_string(~"abcdefghijklmnopqrstuvwxyz0123456789", _capture)
    end),
    erlang:list_to_binary(_pipe@2).

-spec match_key(binary(), list({binary(), binary()})) -> {ok, {binary(), binary()}} | {error, nil}.
-doc(~" A remote key by name (\"channelup\", \"Channel Up\", \"ChannelUp\"): exact only,
 since a key pressed by a partial match (\"power\" for \"PowerOff\") would be a
 surprise. The TV's name for it and its code.").
match_key(Name, Keys) ->
    Want = squash(Name),
    gleam@list:find(Keys, fun(Key) ->
        squash(erlang:element(1, Key)) =:= Want
    end).

-spec names(list(binary())) -> binary().
names(Titles) ->
    gleam@string:join(Titles, ~", ").

-spec best(binary(), list({binary(), EBR})) -> match(EBR).
best(Want, Named) ->
    case gleam@list:find(Named, fun(N) ->
        erlang:element(1, N) =:= Want
    end) of
        {ok, {_, X}} ->
            {found, X};

        {error, nil} ->
            case gleam@list:filter(Named, fun(N) ->
                gleam_stdlib:contains_string(erlang:element(1, N), Want)
            end) of
                [{_, X@1}] ->
                    {found, X@1};

                [] ->
                    not_found;

                Several ->
                    {ambiguous, gleam@list:map(Several, fun(N) ->
                        erlang:element(2, N)
                    end)}
            end
    end.

-spec match_app(binary(), list(tv_app())) -> match(tv_app()).
match_app(Name, Apps) ->
    best(squash(Name), gleam@list:map(Apps, fun(A) ->
        {squash(erlang:element(2, A)), A}
    end)).

-spec input_list(list(tv_input())) -> binary().
input_list(Inputs) ->
    <<<<"Inputs (* = something plugged in):\n"/utf8, (begin
        _pipe = gleam@list:map(Inputs, fun(I) ->
            <<(case erlang:element(4, I) of
                true ->
                    ~"* ";

                false ->
                    ~"  "
            end)/binary, (erlang:element(2, I))/binary>>
        end),
        gleam@string:join(_pipe, ~"\n")
    end)/binary>>/binary, "\nSwitch with /tv input <name>."/utf8>>.

-spec match_input(binary(), list(tv_input())) -> match(tv_input()).
-doc(~" The input meant by \"hdmi 2\", \"HDMI2\", \"hdmi3\", a label set on the TV
 (\"soundbar\"), or \"mirroring\": spaces and case don't matter, an exact
 title wins over a partial one.").
match_input(Name, Inputs) ->
    best(squash(Name), gleam@list:map(Inputs, fun(I) ->
        {squash(erlang:element(2, I)), I}
    end)).

-spec volume_set(binary()) -> binary().
volume_set(Level) ->
    case bravia_command_ffi:set_volume(Level) of
        {ok, nil} ->
            case bravia_command_ffi:volume() of
                {ok, {V, _}} ->
                    <<<<"Volume "/utf8, (erlang:integer_to_binary(V))/binary>>/binary, "."/utf8>>;

                {error, _} ->
                    ~"Volume changed."
            end;

        {error, Why} ->
            explain(Why)
    end.

-spec act(command()) -> binary().
act(Command) ->
    case Command of
        status ->
            status_line();

        volume_status ->
            case bravia_command_ffi:volume() of
                {ok, {V, Muted}} ->
                    <<<<<<"Volume "/utf8, (erlang:integer_to_binary(V))/binary>>/binary, (case Muted of
                        true ->
                            ~" (muted)";

                        false ->
                            ~""
                    end)/binary>>/binary, "."/utf8>>;

                {error, Why} ->
                    explain(Why)
            end;

        {power, true} ->
            said(bravia_command_ffi:set_power(true), ~"Turning the TV on.");

        {power, false} ->
            said(bravia_command_ffi:set_power(false), ~"Turning the TV off.");

        {mute, true} ->
            said(bravia_command_ffi:set_mute(true), ~"Muted.");

        {mute, false} ->
            said(bravia_command_ffi:set_mute(false), ~"Unmuted.");

        {volume, L} ->
            volume_set(erlang:integer_to_binary(L));

        {volume_by, N} when N < 0 ->
            volume_set(erlang:integer_to_binary(N));

        {volume_by, N@1} ->
            volume_set(<<"+"/utf8, (erlang:integer_to_binary(N@1))/binary>>);

        inputs ->
            case bravia_command_ffi:all_inputs() of
                {ok, Inputs} ->
                    input_list(Inputs);

                {error, Why@1} ->
                    explain(Why@1)
            end;

        {input, Name} ->
            case bravia_command_ffi:all_inputs() of
                {ok, Inputs@1} ->
                    case match_input(Name, Inputs@1) of
                        {found, I} ->
                            said(bravia_command_ffi:play(erlang:element(3, I)), <<<<"Switched to "/utf8, (erlang:element(2, I))/binary>>/binary, "."/utf8>>);

                        not_found ->
                            <<<<<<"No input called \""/utf8, Name/binary>>/binary, "\". "/utf8>>/binary, (input_list(Inputs@1))/binary>>;

                        {ambiguous, Several} ->
                            <<<<"Which one: "/utf8, (names(gleam@list:map(Several, fun(I@1) ->
                                erlang:element(2, I@1)
                            end)))/binary>>/binary, "?"/utf8>>
                    end;

                {error, Why@2} ->
                    explain(Why@2)
            end;

        apps ->
            case bravia_command_ffi:apps() of
                {ok, Apps} ->
                    <<<<"Apps: "/utf8, (names(gleam@list:map(Apps, fun(A) ->
                        erlang:element(2, A)
                    end)))/binary>>/binary, ".\nOpen one with /tv app <name>."/utf8>>;

                {error, Why@3} ->
                    explain(Why@3)
            end;

        {app, Name@1} ->
            case bravia_command_ffi:apps() of
                {ok, Apps@1} ->
                    case match_app(Name@1, Apps@1) of
                        {found, A} ->
                            said(bravia_command_ffi:open_app(erlang:element(3, A)), <<<<"Opening "/utf8, (erlang:element(2, A))/binary>>/binary, "."/utf8>>);

                        not_found ->
                            <<<<"No app called \""/utf8, Name@1/binary>>/binary, "\". /tv apps lists them."/utf8>>;

                        {ambiguous, Several@1} ->
                            <<<<"Which one: "/utf8, (names(gleam@list:map(Several@1, fun(A@1) ->
                                erlang:element(2, A@1)
                            end)))/binary>>/binary, "?"/utf8>>
                    end;

                {error, Why@4} ->
                    explain(Why@4)
            end;

        {type, Text} ->
            said(bravia_command_ffi:set_text(Text), <<<<"Typed \""/utf8, Text/binary>>/binary, "\" on the TV. Press OK or Enter to search."/utf8>>);

        keys ->
            case bravia_command_ffi:remote_keys() of
                {ok, Keys} ->
                    <<<<"The TV's remote keys: "/utf8, (names(gleam@list:map(Keys, fun(K) ->
                        erlang:element(1, K)
                    end)))/binary>>/binary, ".\nPress one with /tv key <name>."/utf8>>;

                {error, Why@5} ->
                    explain(Why@5)
            end;

        {key, Name@2, Times} ->
            case bravia_command_ffi:remote_keys() of
                {ok, Keys@1} ->
                    case match_key(Name@2, Keys@1) of
                        {ok, {Key, Code}} ->
                            said(press(Code, Times), <<<<<<"Pressed "/utf8, Key/binary>>/binary, (case Times of
                                1 ->
                                    ~"";

                                _ ->
                                    <<<<" "/utf8, (erlang:integer_to_binary(Times))/binary>>/binary, " times"/utf8>>
                            end)/binary>>/binary, "."/utf8>>);

                        {error, nil} ->
                            <<<<"The TV has no \""/utf8, Name@2/binary>>/binary, "\" key. /tv keys lists them."/utf8>>
                    end;

                {error, Why@6} ->
                    explain(Why@6)
            end;

        help ->
            overview();

        remote ->
            overview();

        {unknown, _} ->
            overview()
    end.

-spec run(command()) -> binary().
run(Command) ->
    case Command of
        help ->
            overview();

        remote ->
            overview();

        {unknown, Args} ->
            <<<<<<"I don't know \"/tv "/utf8, Args/binary>>/binary, "\".\n\n"/utf8>>/binary, "Commands:
/tv status
/tv on, /tv off
/tv volume 20, /tv volume up, /tv volume down 10
/tv mute, /tv unmute
/tv inputs, /tv input hdmi 2
/tv apps, /tv app netflix
/tv play, pause, stop, back, home, ok
/tv up, down, left, right (or down 3), next, prev, forward, rewind
/tv channel up, /tv keys, /tv key <name>
/tv type <text>: into the TV's open text box
/tv remote: all of it as buttons"/utf8>>;

        _ ->
            case bravia:configured() of
                false ->
                    overview();

                true ->
                    act(Command)
            end
    end.

-spec presses(binary()) -> {ok, integer()} | {error, nil}.
presses(N) ->
    case gleam_stdlib:parse_int(N) of
        {ok, Times} when (Times >= 1) andalso (Times =< 10) ->
            {ok, Times};

        _ ->
            {error, nil}
    end.

-spec remote(binary(), binary(), binary()) -> command().
remote(Word, N, Args) ->
    case {gleam@list:key_find([{~"play", ~"Play"}, {~"pause", ~"Pause"}, {~"stop", ~"Stop"}, {~"back", ~"Return"}, {~"return", ~"Return"}, {~"home", ~"Home"}, {~"exit", ~"Exit"}, {~"ok", ~"Confirm"}, {~"select", ~"Confirm"}, {~"enter", ~"Confirm"}, {~"up", ~"Up"}, {~"down", ~"Down"}, {~"left", ~"Left"}, {~"right", ~"Right"}, {~"next", ~"Next"}, {~"prev", ~"Prev"}, {~"previous", ~"Prev"}, {~"forward", ~"Forward"}, {~"ff", ~"Forward"}, {~"rewind", ~"Rewind"}, {~"rw", ~"Rewind"}, {~"options", ~"Options"}, {~"guide", ~"EPG"}, {~"subtitles", ~"SubTitle"}], Word), presses(N)} of
        {{ok, Key}, {ok, Times}} ->
            {key, Key, Times};

        {_, _} ->
            {unknown, Args}
    end.

-spec after_first_word(binary()) -> binary().
after_first_word(Text) ->
    {_, _, Rest} = begin
        _pipe = splitter:new([~" ", ~"\t", ~"\n"]),
        splitter_ffi:split(_pipe, Text)
    end,
    gleam@string:trim_start(Rest).

-spec level(binary()) -> {ok, integer()} | {error, nil}.
level(N) ->
    case gleam_stdlib:parse_int(N) of
        {ok, L} when (L >= 0) andalso (L =< 100) ->
            {ok, L};

        _ ->
            {error, nil}
    end.

-spec volume(list(binary())) -> command().
volume(Rest) ->
    case Rest of
        [] ->
            volume_status;

        [~"up"] ->
            {volume_by, 5};

        [~"down"] ->
            {volume_by, - 5};

        [Dir, N] when (Dir =:= ~"up") orelse (Dir =:= ~"down") ->
            case {level(N), Dir} of
                {{ok, L}, ~"up"} ->
                    {volume_by, L};

                {{ok, L@1}, _} ->
                    {volume_by, - L@1};

                {{error, nil}, _} ->
                    {unknown, <<<<<<"volume "/utf8, Dir/binary>>/binary, " "/utf8>>/binary, N/binary>>}
            end;

        [N@1] ->
            case level(N@1) of
                {ok, L@2} ->
                    {volume, L@2};

                {error, nil} ->
                    {unknown, <<"volume "/utf8, N@1/binary>>}
            end;

        _ ->
            {unknown, gleam@string:join([~"volume" | Rest], ~" ")}
    end.

-spec parse(binary()) -> command().
parse(Args) ->
    Args@1 = gleam@string:trim(Args),
    Words = begin
        _pipe = gleam@string:split(string:lowercase(Args@1), ~" "),
        gleam@list:filter(_pipe, fun(W) ->
            W /= ~""
        end)
    end,
    case Words of
        [] ->
            help;

        [~"help"] ->
            help;

        [~"setup"] ->
            help;

        [~"status"] ->
            status;

        [~"on"] ->
            {power, true};

        [~"power", ~"on"] ->
            {power, true};

        [~"turn", ~"on"] ->
            {power, true};

        [~"off"] ->
            {power, false};

        [~"power", ~"off"] ->
            {power, false};

        [~"turn", ~"off"] ->
            {power, false};

        [~"mute"] ->
            {mute, true};

        [~"unmute"] ->
            {mute, false};

        [~"volume" | Rest] ->
            volume(Rest);

        [~"vol" | Rest] ->
            volume(Rest);

        [~"inputs"] ->
            inputs;

        [~"input" | Name] when Name =/= [] ->
            {input, gleam@string:join(Name, ~" ")};

        [~"source" | Name] when Name =/= [] ->
            {input, gleam@string:join(Name, ~" ")};

        [~"apps"] ->
            apps;

        [~"app" | Name@1] when Name@1 =/= [] ->
            {app, gleam@string:join(Name@1, ~" ")};

        [~"open" | Name@1] when Name@1 =/= [] ->
            {app, gleam@string:join(Name@1, ~" ")};

        [~"keys"] ->
            keys;

        [~"remote"] ->
            remote;

        [~"type", _ | _] ->
            {type, after_first_word(Args@1)};

        [~"key" | Name@2] when Name@2 =/= [] ->
            {key, erlang:list_to_binary(Name@2), 1};

        [~"press" | Name@2] when Name@2 =/= [] ->
            {key, erlang:list_to_binary(Name@2), 1};

        [~"channel", ~"up"] ->
            {key, ~"ChannelUp", 1};

        [~"channel", ~"down"] ->
            {key, ~"ChannelDown", 1};

        [Word] ->
            remote(Word, ~"1", Args@1);

        [Word@1, N] ->
            remote(Word@1, N, Args@1);

        _ ->
            {unknown, Args@1}
    end.

-spec handle(binary(), gleam@dynamic:dynamic_()) -> answer().
handle(Text, _) ->
    case slash_command:parse(Text, [~"/tv"]) of
        {ok, bare} ->
            {reply, overview()};

        {ok, {args, Args}} ->
            case parse(Args) of
                remote ->
                    bravia_remote:message();

                Command ->
                    {reply, run(Command)}
            end;

        {error, nil} ->
            pass
    end.

-spec problem(gleam@dynamic:dynamic_()) -> binary().
-doc(~" What went wrong with one of bravia's {error, Reason}, and what to do
 about it.").
problem(Error) ->
    explain(bravia_command_ffi:reason(Error)).

