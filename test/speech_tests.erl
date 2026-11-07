-module(speech_tests).

-include_lib("eunit/include/eunit.hrl").

%% A 44-byte header for 16-bit mono at 22050 Hz (byte rate 44100), with
%% Bytes of audio.
wav(Bytes) ->
    {<<"RIFF", (36 + Bytes):32/little, "WAVE",
       "fmt ", 16:32/little, 1:16/little, 1:16/little, 22050:32/little, 44100:32/little,
       2:16/little, 16:16/little,
       "data", Bytes:32/little>>, 44 + Bytes}.

wav_seconds_test_() ->
    [?_assertEqual(2.0, speech:wav_seconds(wav(88200))),
     ?_assertEqual(0.5, speech:wav_seconds(wav(22050))),
     %% Streamed WAVs leave the size 0: the file's own size is used.
     ?_assertEqual(1.0, speech:wav_seconds({element(1, wav(0)), 44 + 44100})),
     ?_assertEqual(5.0, speech:wav_seconds({<<"not a wav">>, 9}))].

%% A whole WAV file: the header above and Bytes of audio, all 1s.
wav_file(Bytes) ->
    <<(element(1, wav(Bytes)))/binary, (binary:copy(<<1>>, Bytes))/binary>>.

pad_wav_test_() ->
    {ok, Padded} = speech:pad_wav(wav_file(100), 1000),
    <<"RIFF", RiffLen:32/little, _:28/binary, "data", DataLen:32/little, Data/binary>> = Padded,
    [%% A second at 44100 bytes/s, then the audio unchanged.
     ?_assertEqual(44100 + 100, DataLen),
     ?_assertEqual(byte_size(Padded) - 8, RiffLen),
     ?_assertEqual(binary:copy(<<0>>, 44100), binary:part(Data, 0, 44100)),
     ?_assertEqual(binary:copy(<<1>>, 100), binary:part(Data, 44100, 100)),
     ?_assertEqual(1.0 + 100 / 44100, speech:wav_seconds({Padded, byte_size(Padded)})),
     %% Streamed (size 0): the data runs to the end of the file.
     ?_assertMatch({ok, <<_:40/binary, 44200:32/little, _/binary>>},
                   speech:pad_wav(<<(element(1, wav(0)))/binary, (binary:copy(<<1>>, 100))/binary>>, 1000)),
     %% Whole frames only: 0.5s is 22050 bytes, rounded down to 22048.
     ?_assertMatch({ok, <<_:40/binary, 22148:32/little, _/binary>>}, speech:pad_wav(wav_file(100), 500)),
     ?_assertEqual({ok, wav_file(10)}, speech:pad_wav(wav_file(10), 0)),
     ?_assertEqual(error, speech:pad_wav(<<"not a wav">>, 500))].

quiet_test_() ->
    [?_assert(speech:quiet(23, {22, 7})),
     ?_assert(speech:quiet(3, {22, 7})),
     ?_assertNot(speech:quiet(7, {22, 7})),
     ?_assertNot(speech:quiet(12, {22, 7})),
     ?_assert(speech:quiet(13, {12, 14})),        %% not wrapping
     ?_assertNot(speech:quiet(3, none)),
     ?_assertNot(speech:quiet(3, {5, 5}))].

wanted_test_() ->
    S = #{announce => [reminder, alert], quiet_hours => {22, 7}},
    [?_assert(speech:wanted(reminder, 18, S)),
     ?_assertNot(speech:wanted(reminder, 23, S)),
     ?_assertNot(speech:wanted(presence, 18, S))].
