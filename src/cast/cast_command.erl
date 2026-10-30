-module(cast_command).

%% /hub: the living-room Nest Hub from chat, answered in inky:routes/0
%% before the model.
%%
%%   /hub                  status, what's set up (and how to set up the
%%                         rest), and the commands
%%   /hub say <text>       speak it (speech)
%%   /hub volume 40 | up | down    /hub mute | unmute    /hub stop
%%   /hub play <url>       play an audio/video link
%%
%% Typed explicitly, so they act at once.

-export([handle/2]).
%% Pure, for tests.
-export([parse/1]).

-define(STEP, 10).

handle(Text, _Ctx) ->
    case re:run(string:trim(Text), "^/hub(?:@\\S+)?(?:\\s+(.*))?$",
                [caseless, unicode, dotall, {capture, all_but_first, binary}]) of
        {match, []} -> {reply, overview()};
        {match, [Args]} -> {reply, unicode:characters_to_binary(run(parse(Args)))};
        nomatch -> pass
    end.

%%--------------------------------------------------------------------
%% Parsing (pure)
%%--------------------------------------------------------------------

-spec parse(binary()) -> term().
parse(Args) ->
    Trimmed = string:trim(Args),
    case re:run(Trimmed, "^(say|speak|announce|play)\\s+(.+)$",
                [caseless, unicode, dotall, {capture, all_but_first, binary}]) of
        {match, [Verb, Rest]} ->
            case string:lowercase(Verb) of
                <<"play">> -> {play, string:trim(Rest)};
                _ -> {say, string:trim(Rest)}
            end;
        nomatch ->
            case string:lexemes(string:lowercase(Trimmed), " ") of
                [] -> help;
                [W] when W =:= <<"help">>; W =:= <<"setup">> -> help;
                [<<"status">>] -> status;
                [<<"stop">>] -> stop;
                [<<"mute">>] -> {mute, true};
                [<<"unmute">>] -> {mute, false};
                [V | Rest] when V =:= <<"volume">>; V =:= <<"vol">> -> volume(Rest);
                _ -> {unknown, Trimmed}
            end
    end.

volume([]) -> volume_status;
volume([<<"up">>]) -> {volume_step, ?STEP};
volume([<<"down">>]) -> {volume_step, -?STEP};
volume([Dir, N]) when Dir =:= <<"up">>; Dir =:= <<"down">> ->
    case percent(N) of
        {ok, P} -> {volume_step, case Dir of <<"up">> -> P; _ -> -P end};
        error -> {unknown, <<"volume ", Dir/binary, " ", N/binary>>}
    end;
volume([N]) ->
    case percent(N) of
        {ok, P} -> {volume, P};
        error -> {unknown, <<"volume ", N/binary>>}
    end;
volume(Rest) ->
    {unknown, iolist_to_binary(["volume " | lists:join(" ", Rest)])}.

percent(N) ->
    try binary_to_integer(string:trim(N, trailing, "%")) of
        P when P >= 0, P =< 100 -> {ok, P};
        _ -> error
    catch _:_ -> error
    end.

%%--------------------------------------------------------------------
%% Running
%%--------------------------------------------------------------------

run(help) -> overview();
run({unknown, Args}) -> ["I don't know \"/hub ", Args, "\".\n\n", commands()];
run(Cmd) ->
    case track:address(google_cast) of
        undefined -> overview();
        Host -> act(Cmd, Host)
    end.

act(status, _Host) ->
    status_line();
act(volume_status, Host) ->
    status_volume(cast:status(Host));
act({volume, P}, Host) ->
    status_volume(cast:set_volume(Host, P / 100));
act({volume_step, D}, Host) ->
    case cast:status(Host) of
        {ok, #{volume := V}} -> status_volume(cast:set_volume(Host, clamp(V + D / 100)));
        Err -> problem(Err)
    end;
act({mute, M}, Host) ->
    status_volume(cast:set_mute(Host, M));
act(stop, Host) ->
    case cast:stop(Host) of
        {ok, _} -> "Stopped; back to the photo frame.";
        Err -> problem(Err)
    end;
act({say, Text}, _Host) ->
    case speech:say(Text) of
        {ok, Seconds} -> io_lib:format("Saying it (~.1fs).", [Seconds]);
        Err -> problem(Err)
    end;
act({play, Url}, Host) ->
    case uri_string:parse(Url) of
        #{scheme := S} when S =:= <<"http">>; S =:= <<"https">> ->
            case cast:load(Host, Url, content_type(Url), <<"inky">>) of
                {ok, _} -> ["Playing ", Url, " on the Hub."];
                Err -> problem(Err)
            end;
        _ ->
            "That needs an http(s) link, e.g. /hub play https://example.com/stream.mp3"
    end.

clamp(V) -> max(0.0, min(1.0, V)).

status_volume({ok, #{volume := V, muted := M}}) ->
    ["Volume ", integer_to_list(round(V * 100)), "%", case M of true -> " (muted)"; false -> "" end, "."];
status_volume(Err) ->
    problem(Err).

%% A guess the Default Media Receiver accepts; it mostly sniffs anyway.
content_type(Url) ->
    Path = string:lowercase(maps:get(path, uri_string:parse(Url), <<>>)),
    Types = [{<<".mp3">>, <<"audio/mpeg">>}, {<<".m4a">>, <<"audio/mp4">>}, {<<".aac">>, <<"audio/aac">>},
             {<<".ogg">>, <<"audio/ogg">>}, {<<".wav">>, <<"audio/wav">>}, {<<".flac">>, <<"audio/flac">>},
             {<<".mp4">>, <<"video/mp4">>}, {<<".webm">>, <<"video/webm">>},
             {<<".jpg">>, <<"image/jpeg">>}, {<<".jpeg">>, <<"image/jpeg">>}, {<<".png">>, <<"image/png">>},
             {<<".m3u8">>, <<"application/x-mpegURL">>}],
    case [T || {Ext, T} <- Types, lists:suffix(binary_to_list(Ext), binary_to_list(Path))] of
        [T | _] -> T;
        [] -> <<"audio/mpeg">>
    end.

problem({error, not_configured}) -> address_steps();
problem({error, no_engine}) -> engine_steps();
problem({error, no_http_server}) ->
    "The speech server couldn't open its port (speech port, default 8099); see the log.";
problem({error, timeout}) -> "The Hub didn't answer. Is it on the network?";
problem({error, {<<"LOAD_FAILED">>, _}}) -> "The Hub couldn't play that link.";
problem({error, {Type, Reason}}) when is_binary(Type) ->
    io_lib:format("The Hub said ~ts~s.", [Type, case Reason of undefined -> ""; R -> io_lib:format(" (~ts)", [R]) end]);
problem({error, Reason}) -> io_lib:format("That didn't work: ~p", [Reason]).

%%--------------------------------------------------------------------
%% /hub on its own
%%--------------------------------------------------------------------

overview() ->
    Address = track:address(google_cast) =/= undefined,
    Engine = speech:engine(),
    unicode:characters_to_binary(
      [case Address of
           true -> status_line();
           false -> "The Nest Hub isn't set up yet."
       end,
       "\n\nSetup:\n",
       tick(Address), " address", case Address of true -> ""; false -> " (needed for anything)" end, "\n",
       tick(Engine =/= undefined), " speech engine",
       case Engine of
           {piper, _} -> " (piper)";
           {E, _} -> [" (", atom_to_list(E), case E of say -> ""; _ -> "; piper sounds more natural" end, ")"];
           undefined -> " (needed for /hub say and spoken reminders)"
       end,
       "\nSpoken announcements: ", announce_text(),
       case Address of
           true -> "";
           false -> ["\n\nTo set it up:\n", address_steps(),
                     "\nThen deploy with make deploy-full (a plain deploy keeps the old settings)."]
       end,
       case Engine of
           undefined -> ["\n\n", engine_steps()];
           _ -> ""
       end,
       "\n\n", commands()]).

announce_text() ->
    Kinds = inky_env:get([speech, announce], [reminder, alert]),
    Quiet = case inky_env:get([speech, quiet_hours], {22, 7}) of
                none -> "no quiet hours";
                {F, T} -> io_lib:format("quiet ~b:00-~b:00", [F, T])
            end,
    case Kinds of
        [] -> "off (speech announce)";
        _ -> [lists:join(", ", [atom_to_list(K) || K <- Kinds]), " (", Quiet,
              "; never over something playing)"]
    end.

status_line() ->
    case cast_sensor:read(#{name => undefined}) of
        {ok, R, _} -> cast_sensor:format(R);
        Err -> problem(Err)
    end.

tick(true) -> "[x]";
tick(false) -> "[ ]".

address_steps() ->
    case cast:find() of
        [] ->
            "The Hub's address: in config/sys.config, in the inky section, add\n"
            "  {google_cast, [{mac, \"<its MAC>\"}]}\n"
            "/devices shows the MAC; the mac form keeps working when its IP changes.";
        Found ->
            ["Found on the network: ",
             lists:join(", ", [[N, " (", Ip, ")"] || #{name := N, ip := Ip} <- Found]),
             ". In config/sys.config, in the inky section, add\n  {google_cast, [{mac, \"",
             maps:get(mac, hd(Found)), "\"}]}\nfor ", maps:get(name, hd(Found)),
             " (the MAC keeps working when its IP changes)."]
    end.

engine_steps() ->
    "No speech engine found. On the NUC, either install espeak-ng (sudo dnf install espeak-ng), "
    "or for a natural voice put piper and a voice in ~/.local and add "
    "{speech, [{piper_model, \"/home/bot/.local/share/piper/en_GB-alan-medium.onnx\"}]}.".

commands() ->
    "Commands:\n"
    "/hub status\n"
    "/hub say dinner is ready\n"
    "/hub volume 40, /hub volume up, /hub volume down 20\n"
    "/hub mute, /hub unmute, /hub stop\n"
    "/hub play https://example.com/stream.mp3".
