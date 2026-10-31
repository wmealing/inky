-module(bravia_command).

%% /tv: the Sony TV from chat, answered in inky:routes/0 before the model.
%%
%%   /tv                    status, what's set up and how to set up the rest,
%%                          and the commands
%%   /tv on | off           /tv volume 20 | up | down [N]   /tv mute | unmute
%%   /tv inputs             /tv input hdmi 2
%%   /tv apps               /tv app netflix
%%   /tv play | pause | stop | back | home | ok | up | down 3 | next ...
%%   /tv keys               /tv key <any key the TV lists>
%%   /tv type <text>        into the text box open on the TV
%%   /tv remote             all of it as buttons (bravia_remote)
%%
%% Typed explicitly, so they act at once (no confirmation). Everything but
%% the status and the input list needs the TV's IP-control key; without it
%% the reply says how to set one up.

-export([handle/2]).
%% For bravia_remote, so its buttons act and word things as typing does.
-export([run/1, problem/1]).
%% Pure, for tests.
-export([parse/1, typed/1, match_input/2, match_app/2, match_key/2]).

-define(STEP, 5).
-define(MAX_PRESSES, 10).
-define(PRESS_GAP, 300).

%% Words for the remote's keys, to the TV's own names for them. Anything
%% else the TV lists is reachable with /tv key <name>.
-define(KEYS, [{<<"play">>, <<"Play">>}, {<<"pause">>, <<"Pause">>}, {<<"stop">>, <<"Stop">>},
               {<<"back">>, <<"Return">>}, {<<"return">>, <<"Return">>},
               {<<"home">>, <<"Home">>}, {<<"exit">>, <<"Exit">>},
               {<<"ok">>, <<"Confirm">>}, {<<"select">>, <<"Confirm">>}, {<<"enter">>, <<"Confirm">>},
               {<<"up">>, <<"Up">>}, {<<"down">>, <<"Down">>},
               {<<"left">>, <<"Left">>}, {<<"right">>, <<"Right">>},
               {<<"next">>, <<"Next">>}, {<<"prev">>, <<"Prev">>}, {<<"previous">>, <<"Prev">>},
               {<<"forward">>, <<"Forward">>}, {<<"ff">>, <<"Forward">>},
               {<<"rewind">>, <<"Rewind">>}, {<<"rw">>, <<"Rewind">>},
               {<<"options">>, <<"Options">>}, {<<"guide">>, <<"EPG">>},
               {<<"subtitles">>, <<"SubTitle">>}]).

handle(Text, _Ctx) ->
    case re:run(string:trim(Text), "^/tv(?:@\\S+)?(?:\\s+(.*))?$",
                [caseless, unicode, {capture, all_but_first, binary}]) of
        {match, []} -> {reply, overview()};
        {match, [Args]} ->
            case parse(Args) of
                {type, _} -> {reply, run({type, typed(Args)})};
                remote -> bravia_remote:message();
                Cmd -> {reply, run(Cmd)}
            end;
        nomatch -> pass
    end.

%%--------------------------------------------------------------------
%% Parsing (pure)
%%--------------------------------------------------------------------

-spec parse(binary()) -> term().
parse(Args) ->
    case string:lexemes(string:lowercase(string:trim(Args)), " ") of
        [] -> help;
        [W] when W =:= <<"help">>; W =:= <<"setup">> -> help;
        [<<"status">>] -> status;
        [<<"on">>] -> {power, true};
        [<<"off">>] -> {power, false};
        [P, <<"on">>] when P =:= <<"power">>; P =:= <<"turn">> -> {power, true};
        [P, <<"off">>] when P =:= <<"power">>; P =:= <<"turn">> -> {power, false};
        [<<"mute">>] -> {mute, true};
        [<<"unmute">>] -> {mute, false};
        [<<"volume">> | Rest] -> volume(Rest);
        [<<"vol">> | Rest] -> volume(Rest);
        [<<"inputs">>] -> inputs;
        [<<"input">> | Name] when Name =/= [] -> {input, iolist_to_binary(lists:join(" ", Name))};
        [<<"source">> | Name] when Name =/= [] -> {input, iolist_to_binary(lists:join(" ", Name))};
        [<<"apps">>] -> apps;
        [<<"app">> | Name] when Name =/= [] -> {app, iolist_to_binary(lists:join(" ", Name))};
        [<<"open">> | Name] when Name =/= [] -> {app, iolist_to_binary(lists:join(" ", Name))};
        [<<"keys">>] -> keys;
        [<<"remote">>] -> remote;
        [<<"type">> | Words] when Words =/= [] -> {type, iolist_to_binary(lists:join(" ", Words))};
        [<<"key">> | Name] when Name =/= [] -> {key, iolist_to_binary(Name), 1};
        [<<"press">> | Name] when Name =/= [] -> {key, iolist_to_binary(Name), 1};
        [<<"channel">>, <<"up">>] -> {key, <<"ChannelUp">>, 1};
        [<<"channel">>, <<"down">>] -> {key, <<"ChannelDown">>, 1};
        Words -> remote(Words, Args)
    end.

%% "pause", "down 3".
remote([W], Args) -> remote([W, <<"1">>], Args);
remote([W, N], Args) ->
    case {lists:keyfind(W, 1, ?KEYS), presses(N)} of
        {{_, Key}, {ok, Times}} -> {key, Key, Times};
        _ -> {unknown, Args}
    end;
remote(_, Args) ->
    {unknown, Args}.

presses(N) ->
    try binary_to_integer(N) of
        T when T >= 1, T =< ?MAX_PRESSES -> {ok, T};
        _ -> error
    catch _:_ -> error
    end.

%% The text after "type", as written: parse/1 lowercases, and the TV
%% should get "Stranger Things", spacing and all.
-spec typed(binary()) -> binary().
typed(Args) ->
    [_Type, Text] = re:split(string:trim(Args), "\\s+", [{parts, 2}, unicode, {return, binary}]),
    Text.

volume([]) -> volume_status;
volume([<<"up">>]) -> {volume, <<"+", (integer_to_binary(?STEP))/binary>>};
volume([<<"down">>]) -> {volume, <<"-", (integer_to_binary(?STEP))/binary>>};
volume([Dir, N]) when Dir =:= <<"up">>; Dir =:= <<"down">> ->
    case level(N) of
        {ok, L} -> {volume, <<(sign(Dir))/binary, (integer_to_binary(L))/binary>>};
        error -> {unknown, <<"volume ", Dir/binary, " ", N/binary>>}
    end;
volume([N]) ->
    case level(N) of
        {ok, L} -> {volume, L};
        error -> {unknown, <<"volume ", N/binary>>}
    end;
volume(Rest) ->
    {unknown, iolist_to_binary(["volume " | lists:join(" ", Rest)])}.

sign(<<"up">>) -> <<"+">>;
sign(<<"down">>) -> <<"-">>.

level(N) ->
    try binary_to_integer(N) of
        L when L >= 0, L =< 100 -> {ok, L};
        _ -> error
    catch _:_ -> error
    end.

%% The input meant by "hdmi 2", "HDMI2", "hdmi3", a label set on the TV
%% ("soundbar"), or "mirroring": spaces and case don't matter, an exact
%% title wins over a partial one.
-spec match_input(binary(), [map()]) -> {ok, map()} | not_found | {ambiguous, [map()]}.
match_input(Name, Inputs) ->
    best(squash(Name), [{squash(T), I} || #{title := T} = I <- Inputs]).

%% A remote key by name ("channelup", "Channel Up", "ChannelUp"): exact only,
%% since a key pressed by a partial match ("power" for "PowerOff") would be a
%% surprise.
-spec match_key(binary(), [{binary(), binary()}]) -> {ok, binary(), binary()} | not_found.
match_key(Name, Keys) ->
    Want = squash(Name),
    case [{N, C} || {N, C} <- Keys, squash(N) =:= Want] of
        [{N, C} | _] -> {ok, N, C};
        [] -> not_found
    end.

-spec match_app(binary(), [map()]) -> {ok, map()} | not_found | {ambiguous, [map()]}.
match_app(Name, Apps) ->
    best(squash(Name), [{squash(T), A} || #{title := T} = A <- Apps]).

best(Want, Named) ->
    case [X || {N, X} <- Named, N =:= Want] of
        [X | _] -> {ok, X};
        [] ->
            case [X || {N, X} <- Named, binary:match(N, Want) =/= nomatch] of
                [X] -> {ok, X};
                [] -> not_found;
                Several -> {ambiguous, Several}
            end
    end.

squash(T) ->
    re:replace(string:lowercase(T), "[^a-z0-9]", "", [global, {return, binary}]).

%%--------------------------------------------------------------------
%% Running
%%--------------------------------------------------------------------

run(help) -> overview();
run({unknown, Args}) -> iolist_to_binary(["I don't know \"/tv ", Args, "\".\n\n", commands()]);
run(Cmd) ->
    case bravia:configured() of
        false -> overview();
        true -> unicode:characters_to_binary(act(Cmd))
    end.

act(status) ->
    status_line();
act(volume_status) ->
    case bravia:volume() of
        {ok, #{volume := V, mute := M}} ->
            ["Volume ", integer_to_list(V), case M of true -> " (muted)"; false -> "" end, "."];
        Err -> problem(Err)
    end;
act({power, On}) ->
    said(bravia:set_power(On), case On of true -> "Turning the TV on."; false -> "Turning the TV off." end);
act({mute, M}) ->
    said(bravia:set_mute(M), case M of true -> "Muted."; false -> "Unmuted." end);
act({volume, Level}) ->
    case bravia:set_volume(Level) of
        ok ->
            case bravia:volume() of
                {ok, #{volume := V}} -> ["Volume ", integer_to_list(V), "."];
                _ -> "Volume changed."
            end;
        Err -> problem(Err)
    end;
act(inputs) ->
    case bravia:all_inputs() of
        {ok, Is} ->
            ["Inputs (* = something plugged in):\n",
             lists:join("\n", [[case C of true -> "* "; false -> "  " end, T]
                               || #{title := T, connected := C} <- Is]),
             "\nSwitch with /tv input <name>."];
        Err -> problem(Err)
    end;
act({input, Name}) ->
    case bravia:all_inputs() of
        {ok, Is} ->
            case match_input(Name, Is) of
                {ok, #{title := T, uri := U}} -> said(bravia:play(U), ["Switched to ", T, "."]);
                not_found -> ["No input called \"", Name, "\". ", act(inputs)];
                {ambiguous, Several} -> ["Which one: ", names(Several), "?"]
            end;
        Err -> problem(Err)
    end;
act(apps) ->
    case bravia:apps() of
        {ok, As} -> ["Apps: ", names(As), ".\nOpen one with /tv app <name>."];
        Err -> problem(Err)
    end;
act({app, Name}) ->
    case bravia:apps() of
        {ok, As} ->
            case match_app(Name, As) of
                {ok, #{title := T, uri := U}} -> said(bravia:open_app(U), ["Opening ", T, "."]);
                not_found -> ["No app called \"", Name, "\". /tv apps lists them."];
                {ambiguous, Several} -> ["Which one: ", names(Several), "?"]
            end;
        Err -> problem(Err)
    end;
act({type, Text}) ->
    said(bravia:set_text(Text), ["Typed \"", Text, "\" on the TV. Press OK or Enter to search."]);
act(keys) ->
    case bravia:remote_keys() of
        {ok, Ks} -> ["The TV's remote keys: ", lists:join(", ", [N || {N, _} <- Ks]),
                     ".\nPress one with /tv key <name>."];
        Err -> problem(Err)
    end;
act({key, Name, Times}) ->
    case bravia:remote_keys() of
        {ok, Ks} ->
            case match_key(Name, Ks) of
                {ok, N, Code} ->
                    said(press(Code, Times),
                         ["Pressed ", N, case Times of 1 -> ""; _ -> [" ", integer_to_list(Times), " times"] end, "."]);
                not_found -> ["The TV has no \"", Name, "\" key. /tv keys lists them."]
            end;
        Err -> problem(Err)
    end.

%% Times presses, a moment apart so the TV sees each one; stops at the
%% first that fails.
press(Code, 1) ->
    bravia:press(Code);
press(Code, Times) ->
    case bravia:press(Code) of
        ok -> timer:sleep(?PRESS_GAP), press(Code, Times - 1);
        Err -> Err
    end.

said(ok, Text) -> Text;
said(Err, _Text) -> problem(Err).

names(Xs) -> lists:join(", ", [T || #{title := T} <- Xs]).

%% What went wrong, and what to do about it.
-spec problem(term()) -> binary().
problem(Err) ->
    unicode:characters_to_binary(explain(Err)).

explain({error, needs_key}) ->
    case bravia:has_key() of
        true -> ["The TV refused the key. Check that bravia psk matches the Pre-Shared Key "
                 "set on the TV.\n\n", key_steps()];
        false -> ["That needs the TV's IP-control key.\n\n", key_steps()]
    end;
explain({error, no_text_field}) ->
    "There's no text box open on the TV. Open one (a search box, say), then send it again.";
explain({error, display_off}) ->
    "The TV is in standby; turn it on first with /tv on.";
explain({error, not_configured}) ->
    address_steps();
explain({error, timeout}) ->
    "The TV didn't answer. Is it plugged in and on the network?";
explain({error, {api, Code, Text}}) ->
    io_lib:format("The TV said no: ~ts (error ~p).", [Text, Code]);
explain({error, Reason}) ->
    io_lib:format("Couldn't reach the TV: ~p", [Reason]).

%%--------------------------------------------------------------------
%% /tv on its own: status, setup, commands
%%--------------------------------------------------------------------

overview() ->
    Status = case bravia:configured() of
                 true -> status_line();
                 false -> "The TV isn't set up yet."
             end,
    Address = bravia:configured(),
    Key = bravia:has_key(),
    unicode:characters_to_binary(
      [Status, "\n\nSetup:\n",
       tick(Address), " address", case Address of true -> ""; false -> " (needed for anything)" end, "\n",
       tick(Key), " IP-control key", case Key of true -> ""; false -> " (needed for what's playing and every control)" end,
       case {Address, Key} of
           {true, true} -> "";
           _ -> ["\n\nTo finish setting up:\n",
                 case Address of true -> ""; false -> [address_steps(), "\n"] end,
                 case Key of true -> ""; false -> [key_steps(), "\n"] end,
                 "Then deploy with make deploy-full (a plain deploy keeps the old settings)."]
       end,
       "\n\nTo turn the TV on from standby, also set Settings > Network > Remote start to On.",
       "\n\n", commands()]).

%% A fresh reading, worded as the "tv" sensor words it.
status_line() ->
    case bravia_sensor:read(#{model => undefined}) of
        {ok, R, _} -> bravia_sensor:format(R);
        Err -> problem(Err)
    end.

tick(true) -> "[x]";
tick(false) -> "[ ]".

address_steps() ->
    case bravia:find() of
        [#{mac := Mac, ip := Ip, model := Model} | More] ->
            ["Found a BRAVIA ", Model, " at ", Ip,
             case More of [] -> ""; _ -> [" (and ", integer_to_list(length(More)), " more)"] end,
             ". In config/sys.config, in the inky section, add\n"
             "  {bravia, [{mac, \"", Mac, "\"}]}\n"
             "(the MAC rather than the IP keeps working when the router gives the TV a new address)."];
        [] ->
            "The TV's address: in config/sys.config, in the inky section, add\n"
            "  {bravia, [{mac, \"<the TV's MAC>\"}]}\n"
            "(or {host, \"192.168.1.x\"}). /devices shows the MAC; the mac form keeps "
            "working when the router gives the TV a new IP."
    end.

key_steps() ->
    "The key: on the TV, Settings > Network > Home network > IP control:\n"
    "  Authentication: Normal and Pre-Shared Key\n"
    "  Pre-Shared Key: choose one\n"
    "then add {psk, \"<that key>\"} to the bravia settings in config/sys.config.".

commands() ->
    "Commands:\n"
    "/tv status\n"
    "/tv on, /tv off\n"
    "/tv volume 20, /tv volume up, /tv volume down 10\n"
    "/tv mute, /tv unmute\n"
    "/tv inputs, /tv input hdmi 2\n"
    "/tv apps, /tv app netflix\n"
    "/tv play, pause, stop, back, home, ok\n"
    "/tv up, down, left, right (or down 3), next, prev, forward, rewind\n"
    "/tv channel up, /tv keys, /tv key <name>\n"
    "/tv type <text>: into the TV's open text box\n"
    "/tv remote: all of it as buttons".
