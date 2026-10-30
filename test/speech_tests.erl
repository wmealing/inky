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
