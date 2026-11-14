-module(obd).

%% OBD-II service 01 (current data), 03 (stored fault codes) and 07 (pending
%% ones): building requests and decoding what elm327:parse/1 hands back.
%% Pure; car does the talking.
%%
%% The PIDs read, by number:
%%   01 MIL (check-engine light) and fault count   04 engine load
%%   05 coolant      0C rpm      0D speed      1F time since start
%%   21 km with the MIL on       2F fuel      31 km since codes were cleared
%%   42 12V system ("module") voltage          46 outside temperature
%%   5B hybrid battery charge   A6 odometer
%% Not every car has every one: supported/2 reads which it has, from the
%% bitmaps at 00, 20, 40, ... each of whose last bit says the next exists.

-export([request/1, supported/2, value/2, decode/2, dtc/1, dtcs/2, wanted/0]).

-define(ENGINE, <<"7E8">>).

-spec wanted() -> [byte()].
wanted() ->
    [16#01, 16#04, 16#05, 16#0C, 16#0D, 16#1F, 16#21, 16#2F, 16#31, 16#42, 16#46,
     16#5B, 16#A6].

%% "010C".
-spec request(byte()) -> binary().
request(Pid) ->
    <<"01", (binary:encode_hex(<<Pid>>))/binary>>.

%% The PIDs from a support bitmap reply (to 01 Base), and whether the next
%% bitmap (Base + 32) exists. Any ECU's answer counts.
-spec supported(#{binary() => binary()}, byte()) -> {[byte()], boolean()}.
supported(Parsed, Base) ->
    Bits = [Bitmap || <<16#41, B, Bitmap:32>> <- maps:values(Parsed), B =:= Base],
    Set = lists:usort([Base + I + 1 || Bitmap <- Bits, I <- lists:seq(0, 31),
                                       Bitmap band (1 bsl (31 - I)) =/= 0]),
    {[P || P <- Set, P =/= Base + 32], lists:member(Base + 32, Set)}.

%% A PID's data bytes, from the engine's reply if it gave one, else from
%% whichever ECU did.
-spec value(#{binary() => binary()}, byte()) -> {ok, binary()} | error.
value(Parsed, Pid) ->
    Engine = maps:get(?ENGINE, Parsed, undefined),
    Others = [V || {H, V} <- lists:sort(maps:to_list(Parsed)), H =/= ?ENGINE],
    case [D || <<16#41, P, D/binary>> <- [Engine | Others], P =:= Pid] of
        [D | _] -> {ok, D};
        [] -> error
    end.

-spec decode(byte(), binary()) -> [{atom(), term()}].
decode(16#01, <<A, _, _, _>>) -> [{mil, A band 128 =/= 0}, {dtc_count, A band 127}];
decode(16#04, <<A>>) -> [{load, round(A * 100 / 255)}];
decode(16#05, <<A>>) -> [{coolant, A - 40}];
decode(16#0C, <<N:16>>) -> [{rpm, N div 4}];
decode(16#0D, <<A>>) -> [{speed, A}];
decode(16#1F, <<N:16>>) -> [{runtime, N}];
decode(16#21, <<N:16>>) -> [{mil_distance, N}];
decode(16#2F, <<A>>) -> [{fuel, round(A * 100 / 255)}];
decode(16#31, <<N:16>>) -> [{cleared_distance, N}];
decode(16#42, <<N:16>>) -> [{module_voltage, N / 1000}];
decode(16#46, <<A>>) -> [{ambient, A - 40}];
decode(16#5B, <<A>>) -> [{hybrid_battery, round(A * 100 / 255)}];
decode(16#A6, <<N:32>>) -> [{odometer, N div 10}];
decode(_, _) -> [].

%% Two bytes to "P0420": the top two bits the system (Powertrain, Chassis,
%% Body, network/U), then four hex digits.
-spec dtc(<<_:16>>) -> binary().
dtc(<<Sys:2, D1:2, D2:4, D3:4, D4:4>>) ->
    <<(element(Sys + 1, {$P, $C, $B, $U})), (hexit(D1)), (hexit(D2)), (hexit(D3)), (hexit(D4))>>.

hexit(N) when N < 10 -> $0 + N;
hexit(N) -> $A + N - 10.

%% The fault codes in a reply to service 03 or 07, from every ECU, sorted.
-spec dtcs(#{binary() => binary()}, 3 | 7) -> [binary()].
dtcs(Parsed, Service) ->
    Reply = 16#40 + Service,
    lists:usort([dtc(C) || <<R, _Count, Codes/binary>> <- maps:values(Parsed), R =:= Reply,
                           <<C:2/binary>> <= Codes, C =/= <<0, 0>>]).
