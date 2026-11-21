-module(bravia_command_ffi).

%% bravia_command.gleam's view of the TV: bravia's calls, their answers as
%% bravia_command's types (TvInput, TvApp, FoundTv) and their errors as its
%% Problem, ok as {ok, nil}.

-export([reason/1, reading/0, find/0, volume/0, set_volume/1, set_power/1, set_mute/1,
         all_inputs/0, play/1, apps/0, open_app/1, set_text/1, remote_keys/0, press/1]).

%% One of bravia's {error, Reason}s (or anything else) as a Problem.
reason({error, not_configured}) -> not_configured;
reason({error, needs_key}) -> needs_key;
reason({error, display_off}) -> display_off;
reason({error, no_text_field}) -> no_text_field;
reason({error, timeout}) -> timeout;
reason({error, {api, Code, Text}}) when is_integer(Code), is_binary(Text) -> {api, Code, Text};
reason({error, Reason}) -> {other, describe(Reason)};
reason(Other) -> {other, describe(Other)}.

%% A fresh reading, worded by the "tv" sensor.
reading() ->
    case bravia_sensor:read(#{model => undefined}) of
        {ok, R, _} -> {ok, bravia_sensor:format(R)};
        Err -> {error, reason(Err)}
    end.

find() ->
    [{found_tv, text(Mac), text(Ip), text(Model)}
     || #{mac := Mac, ip := Ip, model := Model} <- bravia:find()].

volume() ->
    case bravia:volume() of
        {ok, #{volume := V, mute := M}} when is_integer(V) -> {ok, {V, M}};
        {ok, Other} -> {error, {other, describe({unexpected, Other})}};
        Err -> {error, reason(Err)}
    end.

set_volume(Level) -> done(bravia:set_volume(Level)).
set_power(On) -> done(bravia:set_power(On)).
set_mute(Mute) -> done(bravia:set_mute(Mute)).
play(Uri) -> done(bravia:play(Uri)).
open_app(Uri) -> done(bravia:open_app(Uri)).
set_text(Text) -> done(bravia:set_text(Text)).
press(Code) -> done(bravia:press(Code)).

all_inputs() ->
    listed(bravia:all_inputs(),
           fun(#{title := T, uri := U, connected := C}) -> {tv_input, T, U, C} end).

apps() ->
    listed(bravia:apps(), fun(#{title := T, uri := U}) -> {tv_app, T, U} end).

remote_keys() ->
    listed(bravia:remote_keys(), fun({N, C}) -> {N, C} end).

done(ok) -> {ok, nil};
done(Err) -> {error, reason(Err)}.

listed({ok, Xs}, F) -> {ok, [F(X) || X <- Xs]};
listed(Err, _F) -> {error, reason(Err)}.

text(B) when is_binary(B) -> B;
text(L) when is_list(L) -> unicode:characters_to_binary(L);
text(T) -> describe(T).

describe(Term) ->
    unicode:characters_to_binary(io_lib:format("~0p", [Term])).
