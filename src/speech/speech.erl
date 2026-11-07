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
%%                     {speed, 0.85},             %% 1.0 = the engine's own pace
%%                     {port, 8099},              %% where the Hub fetches from
%%                     {announce, [reminder, alert]},   %% also: presence
%%                     {quiet_hours, {22, 7}},    %% or none
%%                     {interrupt, false},        %% true: speak over playing media
%%                     {lead_in_ms, 1500}]}       %% silence before each clip
%%
%% The lead-in is there because the Hub swallows the start of a clip while
%% the media receiver launches and its audio wakes: "all your base are
%% belong to us" came out as "long to us".

-export([start_link/0, say/1, announce/2, engine/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2]).
%% Pure, for tests.
-export([wav_seconds/1, pad_wav/2, quiet/2, wanted/3]).

-define(DIR, "data/speech").
-define(DEFAULT_PORT, 8099).
-define(TTS_TIMEOUT, 30000).
-define(KEEP_FILES, 50).
%% After the clip, before stopping the player.
-define(TAIL_MS, 1500).
-define(LEAD_IN_MS, 1500).
%% Engines' own pace is brisk for a speaker across the room.
-define(SPEED, 0.85).
%% espeak-ng's and say's default words per minute.
-define(WPM, 175).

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
                    P <- [find_executable(Exe)], P =/= false] of
        [Found | _] -> Found;
        [] -> undefined
    end.

%% On PATH, or in ~/.local/bin: piper isn't packaged, so it's installed
%% there, and the systemd user unit's PATH is only /usr/local/bin:/usr/bin.
find_executable(Exe) ->
    case os:find_executable(Exe) of
        false -> os:find_executable(Exe, inky_files:expand("~/.local/bin"));
        P -> P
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
    Lead = inky_env:get([speech, lead_in_ms], ?LEAD_IN_MS),
    Name = binary:encode_hex(crypto:hash(sha256, term_to_binary({Engine, voice(), speed(), Lead, Text}))),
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
                {ok, Size} when Size > 44 -> lead_in(File, Lead);
                {ok, _} -> {error, {no_audio, Engine}};
                Err -> Err
            end
    end.

%% Arguments only -- no shell, except piper, which reads stdin: there the
%% shell gets every value as a positional parameter, never as code.
args(piper, Exe, Out, In) ->
    {"/bin/sh", ["-c", "exec \"$0\" --model \"$1\" --output_file \"$2\" --length_scale \"$4\" < \"$3\"",
                 Exe, inky_env:get([speech, piper_model], ""), Out, In, stretch()]};
args(espeak, Exe, Out, In) ->
    {Exe, case voice() of undefined -> []; V -> ["-v", V] end
          ++ ["-s", wpm(), "-w", Out, "-f", In]};
args(flite, Exe, Out, In) ->
    {Exe, ["--setf", "duration_stretch=" ++ stretch(), "-f", In, "-o", Out]};
args(say, Exe, Out, In) ->
    {Exe, ["-r", wpm(), "-o", Out, "--file-format=WAVE", "--data-format=LEI16@22050", "-f", In]}.

%% How fast to talk, as a multiple of the engine's own pace: espeak-ng and
%% say take words per minute, piper and flite a duration stretch (its inverse).
speed() ->
    case inky_env:get([speech, speed], ?SPEED) of
        N when is_number(N), N >= 0.3, N =< 3 -> N;
        _ -> ?SPEED
    end.

wpm() -> integer_to_list(round(?WPM * speed())).

stretch() -> float_to_list(1 / speed(), [{decimals, 2}]).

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

%% Put Ms of silence before the audio. A file that isn't a WAV we can read
%% is left as the engine wrote it.
lead_in(File, Ms) ->
    {ok, Bin} = file:read_file(File),
    case pad_wav(Bin, Ms) of
        {ok, Padded} ->
            ok = file:write_file(File, Padded),
            {ok, File};
        error ->
            io:format("SPEECH: can't add a lead-in to ~s: not a PCM WAV~n", [File]),
            {ok, File}
    end.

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

%% The WAV with Ms of silence before its audio, its RIFF and data sizes
%% updated. (pure)
-spec pad_wav(binary(), non_neg_integer()) -> {ok, binary()} | error.
pad_wav(Bin, Ms) when Ms =< 0 ->
    {ok, Bin};
pad_wav(<<"RIFF", _:32, "WAVE", Chunks/binary>>, Ms) ->
    pad_chunks(Chunks, undefined, Ms, []);
pad_wav(_, _Ms) ->
    error.

pad_chunks(<<"fmt ", Len:32/little, Fmt:Len/binary, Rest/binary>>, _Fmt, Ms, Acc) ->
    pad_chunks(Rest, Fmt, Ms, [Acc, <<"fmt ", Len:32/little>>, Fmt]);
pad_chunks(<<"data", Len:32/little, Rest/binary>>,
           <<1:16/little, _Ch:16, _:32, ByteRate:32/little, Align:16/little, Bits:16/little, _/binary>>,
           Ms, Acc) when Align > 0 ->
    %% Streaming writers leave the size as 0 or ~0: the data runs to the end.
    DataLen = case Len of 0 -> byte_size(Rest); 16#FFFFFFFF -> byte_size(Rest); _ -> min(Len, byte_size(Rest)) end,
    <<Data:DataLen/binary, After/binary>> = Rest,
    %% Whole frames, and an even count so the chunks after keep their alignment.
    Step = Align * 2,
    PadLen = ByteRate * Ms div 1000 div Step * Step,
    Silence = binary:copy(<<(case Bits of 8 -> 128; _ -> 0 end)>>, PadLen),
    Body = iolist_to_binary([Acc, <<"data", (DataLen + PadLen):32/little>>, Silence, Data, After]),
    {ok, <<"RIFF", (4 + byte_size(Body)):32/little, "WAVE", Body/binary>>};
pad_chunks(<<"data", _/binary>>, _Fmt, _Ms, _Acc) ->
    error;
pad_chunks(<<Id:4/binary, Len:32/little, Rest/binary>>, Fmt, Ms, Acc) when byte_size(Rest) >= Len ->
    <<Chunk:Len/binary, Rest2/binary>> = Rest,
    pad_chunks(Rest2, Fmt, Ms, [Acc, <<Id/binary, Len:32/little>>, Chunk]);
pad_chunks(_, _Fmt, _Ms, _Acc) ->
    error.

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
