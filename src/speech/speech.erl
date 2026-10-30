-module(speech).
-behaviour(gen_server).

%% Speaks on the Nest Hub: text to a WAV with a local engine, served from
%% here over HTTP, played through Cast (cast:load/4), and the Hub put back to
%% its photo frame when the clip ends.
%%
%%   say(Text)               speak now (/hub say); {ok, Seconds} | {error, _}
%%   announce(Kind, Text)    speak if wanted: Kind is in `announce', it isn't
%%                           quiet hours, and the Hub isn't busy with
%%                           something else. Never fails the caller -- the
%%                           Telegram message has gone out regardless.
%%
%% Engines (local; nothing leaves the network), first found wins unless
%% `engine' says: piper (natural; needs `piper_model'), espeak-ng, flite,
%% say (macOS). The text goes through a file, never onto a command line.
%%
%% Settings: {speech, [{engine, auto}, {piper_model, "/path/voice.onnx"},
%%                     {voice, "en-gb"},          %% espeak-ng only
%%                     {port, 8099},              %% where the Hub fetches from
%%                     {announce, [reminder, alert]},   %% also: presence
%%                     {quiet_hours, {22, 7}},    %% or none
%%                     {interrupt, false}]}       %% true: speak over playing media

-export([start_link/0, say/1, announce/2, engine/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2]).
%% Pure, for tests.
-export([wav_seconds/1, quiet/2, wanted/3]).

-define(DIR, "data/speech").
-define(DEFAULT_PORT, 8099).
-define(TTS_TIMEOUT, 30000).
-define(KEEP_FILES, 50).
%% After the clip, before stopping the player.
-define(TAIL_MS, 1500).

-record(state, {http, port}).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

-spec say(unicode:chardata()) -> {ok, float()} | {error, term()}.
say(Text) ->
    gen_server:call(?MODULE, {say, unicode:characters_to_binary(Text)}, 60000).

-spec announce(atom(), unicode:chardata()) -> ok.
announce(Kind, Text) ->
    case whereis(?MODULE) of
        undefined -> ok;
        Pid -> gen_server:cast(Pid, {announce, Kind, unicode:characters_to_binary(Text)})
    end.

%% The engine say/1 would use, or undefined.
-spec engine() -> {atom(), string()} | undefined.
engine() ->
    Wanted = inky_env:get([speech, engine], auto),
    Model = inky_env:get([speech, piper_model], undefined),
    Candidates = [{piper, "piper"} || Model =/= undefined]
                 ++ [{espeak, "espeak-ng"}, {flite, "flite"}, {say, "say"}],
    case [{E, P} || {E, Exe} <- Candidates, Wanted =:= auto orelse Wanted =:= E,
                    P <- [os:find_executable(Exe)], P =/= false] of
        [Found | _] -> Found;
        [] -> undefined
    end.

%%--------------------------------------------------------------------

init([]) ->
    ok = filelib:ensure_dir(filename:join(?DIR, "x")),
    Port = inky_env:get([speech, port], ?DEFAULT_PORT),
    Dir = filename:absname(?DIR),
    %% Only the generated clips are served: document_root is their folder.
    Http = case inets:start(httpd, [{port, Port}, {server_name, "inky"}, {bind_address, any},
                                    {server_root, Dir}, {document_root, Dir},
                                    {modules, [mod_get, mod_head]},
                                    {mime_types, [{"wav", "audio/wav"}]}]) of
               {ok, Pid} -> Pid;
               {error, Reason} ->
                   io:format("SPEECH: can't serve clips on port ~p: ~p~n", [Port, Reason]),
                   undefined
           end,
    {ok, #state{http = Http, port = Port}}.

handle_call({say, Text}, _From, S) ->
    {reply, speak(Text, S), S}.

handle_cast({announce, Kind, Text}, S) ->
    Hour = element(1, element(2, calendar:local_time())),
    case wanted(Kind, Hour, settings()) of
        true ->
            case busy() of
                false -> log(Kind, speak(Text, S));
                true -> io:format("SPEECH: not announcing (~p): the Hub is busy~n", [Kind])
            end;
        false ->
            ok
    end,
    {noreply, S}.

handle_info({stop, Host, Session}, S) ->
    cast:stop_session(Host, Session),
    {noreply, S};
handle_info(_Info, S) ->
    {noreply, S}.

terminate(_Reason, #state{http = Http}) ->
    Http =:= undefined orelse inets:stop(httpd, Http),
    ok.

log(_Kind, {ok, _}) -> ok;
log(Kind, {error, R}) -> io:format("SPEECH: announcing (~p) failed: ~p~n", [Kind, R]).

settings() ->
    #{announce => inky_env:get([speech, announce], [reminder, alert]),
      quiet_hours => inky_env:get([speech, quiet_hours], {22, 7})}.

%% Should Kind be spoken at this hour? (pure)
-spec wanted(atom(), 0..23, map()) -> boolean().
wanted(Kind, Hour, #{announce := Kinds, quiet_hours := Quiet}) ->
    lists:member(Kind, Kinds) andalso not quiet(Hour, Quiet).

%% Is Hour inside the quiet hours {From, To}? They may wrap past midnight.
-spec quiet(0..23, {0..23, 0..23} | none) -> boolean().
quiet(_Hour, none) -> false;
quiet(_Hour, {Same, Same}) -> false;
quiet(Hour, {From, To}) when From < To -> Hour >= From andalso Hour < To;
quiet(Hour, {From, To}) -> Hour >= From orelse Hour < To.

%% Something other than the photo frame (or our own last clip) is up.
busy() ->
    case inky_env:get([speech, interrupt], false) of
        true -> false;
        false ->
            case track:address(google_cast) of
                undefined -> false;
                Host ->
                    case cast:status(Host) of
                        {ok, #{app := #{idle := false, name := Name}}} -> Name =/= <<"Default Media Receiver">>;
                        _ -> false
                    end
            end
    end.

%%--------------------------------------------------------------------
%% Speaking
%%--------------------------------------------------------------------

speak(_Text, #state{http = undefined}) ->
    {error, no_http_server};
speak(Text, #state{port = Port}) ->
    case {track:address(google_cast), engine()} of
        {undefined, _} -> {error, not_configured};
        {_, undefined} -> {error, no_engine};
        {Host, Engine} ->
            case clip(Text, Engine) of
                {ok, File} ->
                    Url = iolist_to_binary(["http://", local_ip(Host), ":", integer_to_list(Port),
                                            "/", filename:basename(File)]),
                    Seconds = wav_seconds(read_head(File)),
                    case cast:load(Host, Url, <<"audio/wav">>, <<"inky">>) of
                        {ok, Session} ->
                            erlang:send_after(round(Seconds * 1000) + ?TAIL_MS, self(),
                                              {stop, Host, Session}),
                            {ok, Seconds};
                        Err -> Err
                    end;
                Err -> Err
            end
    end.

%% The clip for Text, made once: named by a hash of engine and text, so
%% saying the same thing again reuses it.
clip(Text, {Engine, Exe}) ->
    Name = binary:encode_hex(crypto:hash(sha256, term_to_binary({Engine, voice(), Text}))),
    File = filename:join(?DIR, [string:lowercase(binary_to_list(binary:part(Name, 0, 24))), ".wav"]),
    case filelib:is_regular(File) of
        true -> {ok, File};
        false ->
            TextFile = File ++ ".txt",
            ok = file:write_file(TextFile, Text),
            Result = run(Exe, args(Engine, Exe, File, TextFile)),
            file:delete(TextFile),
            prune(),
            case {Result, filelib:file_size(File)} of
                {ok, Size} when Size > 44 -> {ok, File};
                {ok, _} -> {error, {no_audio, Engine}};
                Err -> Err
            end
    end.

%% Arguments only -- no shell, except piper, which reads stdin: there the
%% shell gets every value as a positional parameter, never as code.
args(piper, Exe, Out, In) ->
    {"/bin/sh", ["-c", "exec \"$0\" --model \"$1\" --output_file \"$2\" < \"$3\"",
                 Exe, inky_env:get([speech, piper_model], ""), Out, In]};
args(espeak, Exe, Out, In) ->
    {Exe, case voice() of undefined -> []; V -> ["-v", V] end ++ ["-w", Out, "-f", In]};
args(flite, Exe, Out, In) ->
    {Exe, ["-f", In, "-o", Out]};
args(say, Exe, Out, In) ->
    {Exe, ["-o", Out, "--file-format=WAVE", "--data-format=LEI16@22050", "-f", In]}.

voice() ->
    case inky_env:get([speech, voice], undefined) of
        undefined -> undefined;
        V -> unicode:characters_to_list(V)
    end.

run(_Exe, {Prog, Args}) ->
    case inky_task:run(fun() -> port_run(Prog, Args) end, ?TTS_TIMEOUT) of
        {ok, ok} -> ok;
        {ok, {exit, N, Out}} -> {error, {tts_failed, N, Out}};
        {error, R} -> {error, {tts, R}}
    end.

port_run(Prog, Args) ->
    Port = open_port({spawn_executable, Prog}, [{args, Args}, exit_status, binary,
                                                stderr_to_stdout, use_stdio]),
    port_wait(Port, <<>>).

port_wait(Port, Out) ->
    receive
        {Port, {data, D}} -> port_wait(Port, <<Out/binary, D/binary>>);
        {Port, {exit_status, 0}} -> ok;
        {Port, {exit_status, N}} -> {exit, N, Out}
    end.

%% Keep the newest ?KEEP_FILES clips.
prune() ->
    Files = filelib:wildcard(filename:join(?DIR, "*.wav")),
    Old = lists:nthtail(min(?KEEP_FILES, length(Files)),
                        lists:sort(fun(A, B) -> filelib:last_modified(A) >= filelib:last_modified(B) end,
                                   Files)),
    [file:delete(F) || F <- Old],
    ok.

read_head(File) ->
    {ok, F} = file:open(File, [read, binary, raw]),
    try file:read(F, 4096) of {ok, B} -> {B, filelib:file_size(File)}; _ -> {<<>>, 0}
    after file:close(F)
    end.

%% A WAV's length in seconds from its header: the data chunk's size over
%% the byte rate. (pure)
-spec wav_seconds({binary(), non_neg_integer()}) -> float().
wav_seconds({<<"RIFF", _:32, "WAVE", Chunks/binary>>, FileSize}) ->
    chunks(Chunks, undefined, FileSize);
wav_seconds(_) ->
    5.0.

chunks(<<"fmt ", Len:32/little, Fmt:Len/binary, Rest/binary>>, _Rate, Size) ->
    <<_:16, _:16, _:32, ByteRate:32/little, _/binary>> = Fmt,
    chunks(Rest, ByteRate, Size);
chunks(<<"data", Len:32/little, _/binary>>, Rate, Size) when is_integer(Rate), Rate > 0 ->
    %% Streaming writers leave the size as 0 or ~0: use the file's.
    DataLen = case Len of 0 -> Size - 44; 16#FFFFFFFF -> Size - 44; _ -> Len end,
    DataLen / Rate;
chunks(<<_Id:4/binary, Len:32/little, Rest/binary>>, Rate, Size) when byte_size(Rest) >= Len ->
    <<_:Len/binary, Rest2/binary>> = Rest,
    chunks(Rest2, Rate, Size);
chunks(_, _Rate, _Size) ->
    5.0.

%% This machine's address as the Hub sees it: the source of a route to it.
local_ip(Host) ->
    case inky_env:get([speech, url_host], undefined) of
        undefined ->
            {ok, Ip} = inet:parse_address(binary_to_list(Host)),
            {ok, S} = gen_udp:open(0),
            try
                ok = gen_udp:connect(S, Ip, 9),
                {ok, {Local, _}} = inet:sockname(S),
                inet:ntoa(Local)
            after
                gen_udp:close(S)
            end;
        Configured ->
            Configured
    end.
