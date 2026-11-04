-module(igrill).

%% A Weber iGrill (mini, 2, 3, Kamado) Bluetooth thermometer, over GATT.
%%
%% inky has no Bluetooth stack of its own, so this drives BlueZ over D-Bus
%% with systemd's busctl, one call per step, run as a port (no shell):
%% Device1 Connect, then the GattCharacteristic1 objects under the device,
%% each ReadValue/WriteValue. `busctl --json=short' gives each reply as one
%% JSON object, except GetManagedObjects, which busctl 259 can't render
%% ("Failed to dump DBus message to JSON"); so the characteristics are found
%% with `busctl tree --list' and asked their UUID one by one.
%%
%% The iGrill only answers once the app has authenticated each connection:
%% write a 16-byte challenge to APP_CHALLENGE, read the device's encrypted
%% challenge from DEVICE_CHALLENGE, write the encrypted response to
%% DEVICE_RESPONSE. With an all-zero app challenge, the device's reply can
%% be written back unchanged, so no per-model AES key is needed (as the
%% igrill Python library and ESPHome's component do).
%%
%% Values (from ESPHome's esphome-igrill):
%%   temperature   2 bytes little-endian, in the device's unit; 63536 =
%%                 no probe plugged in
%%   threshold     4 bytes: low alarm (the app always disables it, 63536)
%%                 then high alarm, the target; 63536 = no target
%%   unit          1 byte: 0 = Fahrenheit, anything else Celsius
%%   battery       1 byte, percent (the standard 2a19 characteristic)
%%
%% A device BlueZ hasn't cached has no object to connect to: BlueZ drops
%% unpaired devices 30s after a scan (track_bt scans each minute). The first
%% time the device is seen it is marked Trusted, which keeps it for good.
%%
%% The connection is held between reads (the sensor never disconnects unless
%% a read fails), so the Weber app can't connect meanwhile: the iGrill takes
%% one connection at a time.

-export([configured/0, mac/0, read/0, set_target/2, disconnect/0]).
%% Pure, for tests.
-export([device_path/2, char_paths/2, decode_temp/1, decode_threshold/1,
         encode_threshold/1, decode_unit/1, decode_json/1, target_value/3, error_kind/1]).

-define(APP_CHALLENGE, <<"64ac0002-4a4b-4b58-9f37-94d3c52ffdf7">>).
-define(DEVICE_CHALLENGE, <<"64ac0003-4a4b-4b58-9f37-94d3c52ffdf7">>).
-define(DEVICE_RESPONSE, <<"64ac0004-4a4b-4b58-9f37-94d3c52ffdf7">>).
-define(UNIT, <<"06ef0001-2e06-4b79-9e33-fce2c42805ec">>).
-define(BATTERY, <<"00002a19-0000-1000-8000-00805f9b34fb">>).
%% {Probe, Temperature, Threshold}; a model has as many as it has probes.
-define(PROBES, [{1, <<"06ef0002-2e06-4b79-9e33-fce2c42805ec">>, <<"06ef0003-2e06-4b79-9e33-fce2c42805ec">>},
                 {2, <<"06ef0004-2e06-4b79-9e33-fce2c42805ec">>, <<"06ef0005-2e06-4b79-9e33-fce2c42805ec">>},
                 {3, <<"06ef0006-2e06-4b79-9e33-fce2c42805ec">>, <<"06ef0007-2e06-4b79-9e33-fce2c42805ec">>},
                 {4, <<"06ef0008-2e06-4b79-9e33-fce2c42805ec">>, <<"06ef0009-2e06-4b79-9e33-fce2c42805ec">>}]).
-define(NONE, 63536).

%% Per busctl call; Connect gets ?CONNECT_S of its own.
-define(CALL_MS, 15000).
-define(CONNECT_S, 20).
%% After Connect, how long BlueZ may take to discover the GATT services.
-define(RESOLVE_MS, 10000).

configured() ->
    mac() =/= undefined.

%% The configured MAC, lowercase, or undefined if unset or malformed.
mac() ->
    case inky_env:get([igrill, mac], undefined) of
        undefined -> undefined;
        M0 ->
            M = string:lowercase(unicode:characters_to_binary(M0)),
            case re:run(M, "^([0-9a-f]{2}:){5}[0-9a-f]{2}$") of
                nomatch -> undefined;
                _ -> M
            end
    end.

adapter() ->
    unicode:characters_to_binary(inky_env:get([igrill, adapter], "hci0")).

%% Connect if need be, then read everything:
%% {ok, #{name, unit => c | f, battery, probes => [#{probe, temp, target}]}}
%% with temp/target an integer or undefined (unplugged / none set), or
%% {error, not_seen | unreachable | not_configured | no_busctl | _}.
%% A read that fails on a live connection disconnects, so the next one
%% starts over with a fresh handshake.
-spec read() -> {ok, map()} | {error, term()}.
read() ->
    session(connect, fun(Dev, Chars) ->
                             case values(Dev, Chars) of
                                 {ok, _} = Ok -> Ok;
                                 {error, _} = E -> disconnect(Dev), E
                             end
                     end).

%% Set (Target = {Value, c | f | undefined}) or clear (off) a probe's
%% target, on a connection the sensor already holds: from a chat command,
%% so never waits on a connect. {ok, #{target, unit}} | {error, _}.
set_target(Probe, Target) ->
    session(existing,
            fun(_Dev, Chars) ->
                    case lists:keyfind(Probe, 1, ?PROBES) of
                        {Probe, T, Th} when is_map_key(T, Chars) ->
                            write_target(maps:get(Th, Chars), Target, unit(Chars));
                        _ ->
                            {error, no_probe}
                    end
            end).

write_target(Path, off, Unit) ->
    case write(Path, encode_threshold(undefined)) of
        ok -> {ok, #{target => undefined, unit => Unit}};
        E -> E
    end;
write_target(Path, {Value, Given}, Unit) ->
    case target_value(Value, Given, Unit) of
        {ok, V} ->
            case write(Path, encode_threshold(V)) of
                ok -> {ok, #{target => V, unit => Unit}};
                E -> E
            end;
        E -> E
    end.

disconnect() ->
    case mac() of
        undefined -> {error, not_configured};
        Mac -> disconnect(device_path(adapter(), Mac))
    end.

disconnect(Dev) ->
    case busctl(["call", "org.bluez", Dev, "org.bluez.Device1", "Disconnect"], ?CALL_MS) of
        {ok, _} -> ok;
        E -> E
    end.

%%--------------------------------------------------------------------
%% Sessions
%%--------------------------------------------------------------------

%% Mode: connect (connect and authenticate if not connected) or existing
%% (only use a connection already up). Fun(Dev, #{Uuid => CharPath}).
session(Mode, Fun) ->
    case {mac(), os:find_executable("busctl")} of
        {undefined, _} -> {error, not_configured};
        {_, false} -> {error, no_busctl};
        {Mac, _} ->
            Dev = device_path(adapter(), Mac),
            case {device(Dev), Mode} of
                {{ok, #{connected := true, resolved := true}}, _} ->
                    with_chars(Dev, Fun);
                {{ok, #{connected := true}}, connect} ->
                    %% Another connect (the sensor's) is still resolving.
                    case resolved(Dev, erlang:monotonic_time(millisecond) + ?RESOLVE_MS) of
                        ok -> with_chars(Dev, Fun);
                        E -> E
                    end;
                {{ok, D}, connect} ->
                    case advertising(Mac) andalso connect(Dev, D) of
                        false -> {error, not_seen};
                        ok -> with_chars(Dev, fun(_, Chars) ->
                                                      case authenticate(Chars) of
                                                          ok -> Fun(Dev, Chars);
                                                          E -> disconnect(Dev), E
                                                      end
                                              end);
                        E -> E
                    end;
                {{ok, _}, existing} -> {error, not_connected};
                {{error, not_seen}, existing} -> {error, not_connected};
                {E, _} -> E
            end
    end.

%% Heard by track_bt's last scan: an iGrill that's off still has a BlueZ
%% object once trusted, and a Connect to it would hold the radio for
%% ?CONNECT_S every poll. With no scan to go by (track_bt off), try anyway.
advertising(Mac) ->
    case track_bt:last_scan() of
        {ok, _At, Rows} -> lists:any(fun(#{mac := M}) -> M =:= Mac end, Rows);
        {error, _} -> true
    end.

with_chars(Dev, Fun) ->
    case chars(Dev) of
        {ok, Chars} when is_map_key(?APP_CHALLENGE, Chars) -> Fun(Dev, Chars);
        {ok, _} -> {error, not_an_igrill};
        E -> E
    end.

%% #{connected, resolved, trusted, name}
device(Dev) ->
    case busctl(["--json=short", "get-property", "org.bluez", Dev, "org.bluez.Device1",
                 "Connected", "ServicesResolved", "Trusted", "Alias"], ?CALL_MS) of
        {ok, Out} ->
            case decode_json(Out) of
                [C, R, T, A] -> {ok, #{connected => C, resolved => R, trusted => T, name => A}};
                _ -> {error, {bad_reply, Out}}
            end;
        {error, {busctl, Text}} = E ->
            case error_kind(Text) of
                not_seen -> {error, not_seen};
                _ -> E
            end;
        E -> E
    end.

connect(Dev, #{trusted := Trusted}) ->
    Trusted orelse busctl(["set-property", "org.bluez", Dev, "org.bluez.Device1",
                           "Trusted", "b", "true"], ?CALL_MS),
    Deadline = erlang:monotonic_time(millisecond) + ?RESOLVE_MS + ?CONNECT_S * 1000,
    case busctl(["--timeout=" ++ integer_to_list(?CONNECT_S), "call", "org.bluez", Dev,
                 "org.bluez.Device1", "Connect"], ?CONNECT_S * 1000 + 5000) of
        {ok, _} -> resolved(Dev, Deadline);
        {error, {busctl, Text}} ->
            case error_kind(Text) of
                already -> resolved(Dev, Deadline);
                not_seen -> {error, not_seen};
                _ -> {error, unreachable}
            end;
        E -> E
    end.

resolved(Dev, Deadline) ->
    case busctl(["--json=short", "get-property", "org.bluez", Dev, "org.bluez.Device1",
                 "ServicesResolved"], ?CALL_MS) of
        {ok, Out} ->
            case {decode_json(Out), erlang:monotonic_time(millisecond) < Deadline} of
                {[true], _} -> ok;
                {_, true} -> timer:sleep(250), resolved(Dev, Deadline);
                {_, false} -> {error, unreachable}
            end;
        E -> E
    end.

authenticate(Chars) ->
    #{?APP_CHALLENGE := App, ?DEVICE_CHALLENGE := Dev, ?DEVICE_RESPONSE := Resp} = Chars,
    maybe
        ok ?= write(App, binary:copy(<<0>>, 16)),
        {ok, Challenge} ?= read_char(Dev),
        ok ?= write(Resp, Challenge)
    end.

values(Dev, Chars) ->
    maybe
        {ok, #{name := Name}} ?= device(Dev),
        {ok, Probes} ?= probes(Chars),
        {ok, Battery} ?= case maps:find(?BATTERY, Chars) of
                             {ok, B} -> read_char(B);
                             error -> {ok, <<>>}
                         end,
        {ok, #{name => Name,
               unit => unit(Chars),
               battery => case Battery of <<P, _/binary>> -> P; _ -> undefined end,
               probes => Probes}}
    end.

probes(Chars) ->
    Read = [{N, read_char(T), case maps:find(Th, Chars) of
                                  {ok, P} -> read_char(P);
                                  error -> {ok, <<>>}
                              end}
            || {N, T0, Th} <- ?PROBES, {ok, T} <- [maps:find(T0, Chars)]],
    case [E || {_, {error, _} = E, _} <- Read] ++ [E || {_, _, {error, _} = E} <- Read] of
        [E | _] -> E;
        [] -> {ok, [#{probe => N, temp => decode_temp(T), target => decode_threshold(Th)}
                    || {N, {ok, T}, {ok, Th}} <- Read]}
    end.

%% Read where it's asked for, not cached: it can be changed in the app.
unit(Chars) ->
    case maps:find(?UNIT, Chars) of
        {ok, P} ->
            case read_char(P) of
                {ok, B} -> decode_unit(B);
                _ -> c
            end;
        error -> c
    end.

%%--------------------------------------------------------------------
%% busctl
%%--------------------------------------------------------------------

%% #{Uuid => CharPath} for every characteristic under the device.
chars(Dev) ->
    case busctl(["tree", "--list", "org.bluez"], ?CALL_MS) of
        {ok, Out} ->
            Uuids = [{P, busctl(["--json=short", "get-property", "org.bluez", P,
                                 "org.bluez.GattCharacteristic1", "UUID"], ?CALL_MS)}
                     || P <- char_paths(Out, Dev)],
            {ok, maps:from_list([{string:lowercase(U), P}
                                 || {P, {ok, J}} <- Uuids, [U] <- [decode_json(J)], is_binary(U)])};
        E -> E
    end.

read_char(Path) ->
    case busctl(["--json=short", "call", "org.bluez", Path, "org.bluez.GattCharacteristic1",
                 "ReadValue", "a{sv}", "0"], ?CALL_MS) of
        {ok, Out} ->
            case decode_json(Out) of
                [#{<<"data">> := [Bytes]}] when is_list(Bytes) -> {ok, list_to_binary(Bytes)};
                _ -> {error, {bad_reply, Out}}
            end;
        E -> E
    end.

%% WriteValue aya{sv}: the array's length, its bytes, then an empty dict.
write(Path, Bytes) ->
    Args = ["call", "org.bluez", Path, "org.bluez.GattCharacteristic1", "WriteValue", "aya{sv}",
            integer_to_list(byte_size(Bytes))]
        ++ [integer_to_list(B) || <<B>> <= Bytes] ++ ["0"],
    case busctl(Args, ?CALL_MS) of
        {ok, _} -> ok;
        E -> E
    end.

%% {ok, Output} | {error, {busctl, FirstLine}} | {error, timeout | no_busctl}.
%% Nothing from the network reaches the arguments: paths are built from the
%% validated MAC or come from busctl's own tree.
busctl(Args, Timeout) ->
    case os:find_executable("busctl") of
        false -> {error, no_busctl};
        Exe ->
            Port = open_port({spawn_executable, Exe},
                             [{args, ["--system" | Args]}, binary, exit_status, stderr_to_stdout,
                              use_stdio]),
            collect(Port, erlang:monotonic_time(millisecond) + Timeout, <<>>)
    end.

collect(Port, Deadline, Acc) ->
    receive
        {Port, {data, D}} -> collect(Port, Deadline, <<Acc/binary, D/binary>>);
        {Port, {exit_status, 0}} -> {ok, Acc};
        {Port, {exit_status, _}} ->
            {error, {busctl, string:trim(hd(binary:split(Acc, <<"\n">>)))}}
    after max(0, Deadline - erlang:monotonic_time(millisecond)) ->
        try port_close(Port) catch error:badarg -> ok end,
        {error, timeout}
    end.

%%--------------------------------------------------------------------
%% Pure
%%--------------------------------------------------------------------

%% "/org/bluez/hci0/dev_70_91_8F_01_02_03"
device_path(Adapter, Mac) ->
    Dev = binary:replace(string:uppercase(Mac), <<":">>, <<"_">>, [global]),
    binary_to_list(iolist_to_binary(["/org/bluez/", Adapter, "/dev_", Dev])).

%% `busctl tree --list' -> the device's characteristic paths (not its
%% services or descriptors).
char_paths(Out, Dev) ->
    Re = "^" ++ Dev ++ "/service[0-9a-f]{4}/char[0-9a-f]{4}$",
    [binary_to_list(L) || L0 <- binary:split(Out, <<"\n">>, [global]),
                          L <- [string:trim(L0)], re:run(L, Re) =/= nomatch].

%% One JSON object per line ({"type":"b","data":true}); each line's data.
%% A call's reply is the object itself (its data is the list of returns).
decode_json(Out) ->
    [case json:decode(L) of
         #{<<"type">> := T, <<"data">> := D} when T =:= <<"b">>; T =:= <<"s">>; T =:= <<"y">> -> D;
         Other -> Other
     end || L0 <- binary:split(Out, <<"\n">>, [global]), L <- [string:trim(L0)], L =/= <<>>].

decode_temp(<<?NONE:16/little, _/binary>>) -> undefined;
decode_temp(<<T:16/little, _/binary>>) -> T;
decode_temp(_) -> undefined.

decode_threshold(<<_Low:16/little, ?NONE:16/little, _/binary>>) -> undefined;
decode_threshold(<<_Low:16/little, High:16/little, _/binary>>) -> High;
decode_threshold(_) -> undefined.

%% As the Weber app writes it: the low alarm always off.
encode_threshold(undefined) -> <<?NONE:16/little, ?NONE:16/little>>;
encode_threshold(T) -> <<?NONE:16/little, T:16/little>>.

decode_unit(<<0, _/binary>>) -> f;
decode_unit(_) -> c.

%% A target as given (Unit undefined = the device's own) in the device's
%% unit, within what the probes take (300°C).
target_value(V, Given, Device) ->
    T = case {Given, Device} of
            {c, f} -> round(V * 9 / 5 + 32);
            {f, c} -> round((V - 32) * 5 / 9);
            _ -> V
        end,
    Max = case Device of c -> 300; f -> 572 end,
    case T > 0 andalso T =< Max of
        true -> {ok, T};
        false -> {error, {out_of_range, Max, Device}}
    end.

%% What a failed busctl call means, from its message.
error_kind(Text) ->
    Lower = string:lowercase(Text),
    case [K || {K, Pat} <- [{not_seen, <<"doesn't exist">>}, {not_seen, <<"unknown object">>},
                            {already, <<"already connected">>}, {already, <<"in progress">>},
                            {permission, <<"not permitted">>}, {permission, <<"not authorized">>}],
               string:find(Lower, Pat) =/= nomatch] of
        [K | _] -> K;
        [] -> other
    end.
