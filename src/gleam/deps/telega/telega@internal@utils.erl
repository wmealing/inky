-module(telega@internal@utils).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([normalize_url/1, normalize_webhook_path/1, random_string/1, seconds_to_milliseconds/1, current_time_ms/0, json_object_filter_nulls/1, constant_time_compare/2]).
-moduledoc(false).

-spec normalize_url(binary()) -> binary().
-doc(false).
normalize_url(Url) ->
    Url@1 = gleam@string:trim(Url),
    case gleam_stdlib:string_ends_with(Url@1, ~"/") of
        true ->
            gleam@string:drop_end(Url@1, 1);

        _ ->
            Url@1
    end.

-spec normalize_webhook_path(binary()) -> binary().
-doc(false).
normalize_webhook_path(Webhook_path) ->
    Webhook_path@1 = gleam@string:trim(Webhook_path),
    Webhook_path@2 = case gleam_stdlib:string_ends_with(Webhook_path@1, ~"/") of
        true ->
            gleam@string:drop_end(Webhook_path@1, 1);

        _ ->
            Webhook_path@1
    end,
    case gleam_stdlib:string_starts_with(Webhook_path@2, ~"/") of
        true ->
            gleam@string:drop_start(Webhook_path@2, 1);

        _ ->
            Webhook_path@2
    end.

-spec do_random_string(integer(), binary(), integer()) -> binary().
-doc(false).
do_random_string(N, Acc, Alphabet_length) ->
    case N of
        0 ->
            Acc;

        _ ->
            Index = gleam@int:random(Alphabet_length),
            Char = gleam@string:slice(~"useandom-26T198340PX75pxJACKVERYMINDBUSHWOLF_GQZbfghjklqvwyzrict", Index, 1),
            do_random_string(N - 1, <<Acc/binary, Char/binary>>, Alphabet_length)
    end.

-spec random_string(integer()) -> binary().
-doc(false).
random_string(Length) ->
    do_random_string(Length, ~"", string:length(~"useandom-26T198340PX75pxJACKVERYMINDBUSHWOLF_GQZbfghjklqvwyzrict")).

-spec seconds_to_milliseconds(float()) -> float().
-doc(false).
seconds_to_milliseconds(Time) ->
    Time * 1000.0.

-spec current_time_ms() -> integer().
-doc(false).
current_time_ms() ->
    erlang:system_time() div 1000000.

-spec json_object_filter_nulls(list({binary(), gleam@json:json()})) -> gleam@json:json().
-doc(false).
json_object_filter_nulls(Entries) ->
    Null = gleam@json:null(),
    _pipe = Entries,
    _pipe@1 = gleam@list:filter(_pipe, fun(Entry) ->
        {_, Value} = Entry,
        Value /= Null
    end),
    gleam@json:object(_pipe@1).

-spec accumulate_difference(bitstring(), bitstring(), integer()) -> integer().
-doc(false).
accumulate_difference(Left, Right, Acc) ->
    case {Left, Right} of
        {<<L:8, Left_rest/bitstring>>, <<R:8, Right_rest/bitstring>>} ->
            accumulate_difference(Left_rest, Right_rest, erlang:'bor'(Acc, erlang:'bxor'(L, R)));

        {_, _} ->
            Acc
    end.

-spec constant_time_compare(binary(), binary()) -> boolean().
-doc(false).
constant_time_compare(Left, Right) ->
    Left@1 = gleam_stdlib:identity(Left),
    Right@1 = gleam_stdlib:identity(Right),
    case erlang:byte_size(Left@1) =:= erlang:byte_size(Right@1) of
        false ->
            false;

        true ->
            accumulate_difference(Left@1, Right@1, 0) =:= 0
    end.

