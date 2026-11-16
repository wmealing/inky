-module(obd).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([wanted/0, request/1, supported/2, value/2, decode/2, dtc/1, dtcs/2]).
-export_type([reading/0]).
-moduledoc(~" OBD-II service 01 (current data), 03 (stored fault codes) and 07 (pending
 ones): building requests and decoding what elm327_reply:parse/1 hands back.
 Pure; car does the talking.

 The PIDs read, by number:
   01 MIL (check-engine light) and fault count   04 engine load
   05 coolant      0C rpm      0D speed      1F time since start
   21 km with the MIL on       2F fuel      31 km since codes were cleared
   42 12V system (\"module\") voltage          46 outside temperature
   5B hybrid battery charge   A6 odometer
 Not every car has every one: supported/2 reads which it has, from the
 bitmaps at 00, 20, 40, ... each of whose last bit says the next exists.

 Written in Gleam, compiled to src/gleam/obd.erl by scripts/gleam-gen.sh.
 From Erlang a parsed reply is a map of ECU header to bytes, a Reading is
 a tagged tuple ({rpm, 1726}, {mil, true}), and value/2's miss is
 {error, nil}.").

-type reading() :: {mil, boolean()} | {dtc_count, integer()} | {load, integer()} | {coolant, integer()} | {rpm, integer()} | {speed, integer()} | {runtime, integer()} | {mil_distance, integer()} | {fuel, integer()} | {cleared_distance, integer()} | {module_voltage, float()} | {ambient, integer()} | {hybrid_battery, integer()} | {odometer, integer()}.

-spec wanted() -> list(integer()).
wanted() ->
    [1, 4, 5, 12, 13, 31, 33, 47, 49, 66, 70, 91, 166].

-spec request(integer()) -> binary().
-doc(~" \"010C\".").
request(Pid) ->
    <<"01"/utf8, (gleam_stdlib:base16_encode(<<Pid>>))/binary>>.

-spec set_bits(bitstring(), integer()) -> list(integer()).
-doc(~" The PID each set bit stands for, the first bit being Pid.").
set_bits(Bits, Pid) ->
    case Bits of
        <<1:1, Rest/bitstring>> ->
            [Pid | set_bits(Rest, Pid + 1)];

        <<0:1, Rest@1/bitstring>> ->
            set_bits(Rest@1, Pid + 1);

        _ ->
            []
    end.

-spec supported(gleam@dict:dict(binary(), bitstring()), integer()) -> {list(integer()), boolean()}.
-doc(~" The PIDs from a support bitmap reply (to 01 Base), and whether the next
 bitmap (Base + 32) exists. Any ECU's answer counts.").
supported(Parsed, Base) ->
    Set = begin
        _pipe = maps:values(Parsed),
        _pipe@1 = gleam@list:flat_map(_pipe, fun(Reply) ->
            case Reply of
                <<65, B, Bitmap:32/bitstring>> when B =:= Base ->
                    set_bits(Bitmap, Base + 1);

                _ ->
                    []
            end
        end),
        _pipe@2 = gleam@list:unique(_pipe@1),
        gleam@list:sort(_pipe@2, fun gleam@int:compare/2)
    end,
    {gleam@list:filter(Set, fun(P) ->
        P /= (Base + 32)
    end), gleam@list:contains(Set, Base + 32)}.

-spec value(gleam@dict:dict(binary(), bitstring()), integer()) -> {ok, bitstring()} | {error, nil}.
-doc(~" A PID's data bytes, from the engine's reply if it gave one, else from
 whichever ECU did.").
value(Parsed, Pid) ->
    Others = begin
        _pipe = gleam@dict:delete(Parsed, ~"7E8"),
        _pipe@1 = maps:to_list(_pipe),
        _pipe@2 = gleam@list:sort(_pipe@1, fun(A, B) ->
            gleam@string:compare(erlang:element(1, A), erlang:element(1, B))
        end),
        gleam@list:map(_pipe@2, fun gleam@pair:second/1)
    end,
    Replies = case gleam_stdlib:map_get(Parsed, ~"7E8") of
        {ok, Reply} ->
            [Reply | Others];

        {error, nil} ->
            Others
    end,
    gleam@list:find_map(Replies, fun(Reply@1) ->
        case Reply@1 of
            <<65, P, Data/binary>> when P =:= Pid ->
                {ok, Data};

            _ ->
                {error, nil}
        end
    end).

-spec percent(integer()) -> integer().
-doc(~" A byte as 0-100.").
percent(A) ->
    erlang:round(erlang:float(A * 100) / 255.0).

-spec decode(integer(), bitstring()) -> list(reading()).
decode(Pid, Data) ->
    case {Pid, Data} of
        {1, <<A, _, _, _>>} ->
            [{mil, erlang:'band'(A, 128) /= 0}, {dtc_count, erlang:'band'(A, 127)}];

        {4, <<A@1>>} ->
            [{load, percent(A@1)}];

        {5, <<A@2>>} ->
            [{coolant, A@2 - 40}];

        {12, <<N:16>>} ->
            [{rpm, N div 4}];

        {13, <<A@3>>} ->
            [{speed, A@3}];

        {31, <<N@1:16>>} ->
            [{runtime, N@1}];

        {33, <<N@2:16>>} ->
            [{mil_distance, N@2}];

        {47, <<A@4>>} ->
            [{fuel, percent(A@4)}];

        {49, <<N@3:16>>} ->
            [{cleared_distance, N@3}];

        {66, <<N@4:16>>} ->
            [{module_voltage, erlang:float(N@4) / 1000.0}];

        {70, <<A@5>>} ->
            [{ambient, A@5 - 40}];

        {91, <<A@6>>} ->
            [{hybrid_battery, percent(A@6)}];

        {166, <<N@5:32>>} ->
            [{odometer, N@5 div 10}];

        {_, _} ->
            []
    end.

-spec dtc(bitstring()) -> binary().
-doc(~" Two bytes to \"P0420\": the top two bits the system (Powertrain, Chassis,
 Body, network/U), then four hex digits. Anything but two bytes crashes,
 as the Erlang version's function_clause did.").
dtc(Code) ->
    case Code of
        <<Sys:2, D1:2, D2:4, D3:4, D4:4>> ->
            System = case Sys of
                0 ->
                    ~"P";

                1 ->
                    ~"C";

                2 ->
                    ~"B";

                _ ->
                    ~"U"
            end,
            <<<<<<<<System/binary, (gleam@int:to_base16(D1))/binary>>/binary, (gleam@int:to_base16(D2))/binary>>/binary, (gleam@int:to_base16(D3))/binary>>/binary, (gleam@int:to_base16(D4))/binary>>;

        _value ->
            erlang:error(#{
                gleam_error => let_assert,
                message => ~"Pattern match failed, no pattern matched the value.",
                file => ~"src/obd.gleam",
                module => ~"obd",
                function => ~"dtc",
                line => 139,
                value => _value,
                start => 4134,
                'end' => 4185,
                pattern_start => 4145,
                pattern_end => 4178
            })
    end.

-spec codes_in(bitstring()) -> list(binary()).
-doc(~" Each two-byte code, skipping the 0000 padding.").
codes_in(Codes) ->
    case Codes of
        <<0, 0, Rest/binary>> ->
            codes_in(Rest);

        <<C:2/binary, Rest@1/binary>> ->
            [dtc(C) | codes_in(Rest@1)];

        _ ->
            []
    end.

-spec dtcs(gleam@dict:dict(binary(), bitstring()), integer()) -> list(binary()).
-doc(~" The fault codes in a reply to service 03 or 07, from every ECU, sorted.").
dtcs(Parsed, Service) ->
    Reply = 64 + Service,
    _pipe = maps:values(Parsed),
    _pipe@1 = gleam@list:flat_map(_pipe, fun(R) ->
        case R of
            <<Code, _, Codes/binary>> when Code =:= Reply ->
                codes_in(Codes);

            _ ->
                []
        end
    end),
    _pipe@2 = gleam@list:unique(_pipe@1),
    gleam@list:sort(_pipe@2, fun gleam@string:compare/2).

