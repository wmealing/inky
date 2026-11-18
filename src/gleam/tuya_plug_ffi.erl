-module(tuya_plug_ffi).

%% tuya_plug.gleam's view of inky: the plugs in the settings, as
%% tuya_plug's Configured, and what the tracker calls each; and a fresh
%% reading for tuya_command after a switch, and tuya_sensor's last one.

-export([configured/0, tracked/1, poll_sensor/0, last_reading/0]).

%% Entries without a mac, id and key are skipped.
configured() ->
    [{configured, string:lowercase(bin(Mac)), opt(C, name), opt(C, ip), bin(Id), bin(Key), opt(C, version)}
     || #{mac := Mac, id := Id, key := Key} = C <- inky_env:get([tuya, devices], [])].

%% By position: track.hrl isn't in reach of gleam build, and its records
%% only grow by appending, so name (5) and meta (10) stay put.
tracked(Mac) ->
    try track_store:device({mac, Mac}) of
        D when is_tuple(D), element(1, D) =:= track_device, is_binary(element(5, D)) ->
            N = element(5, D),
            Meta = element(10, D),
            Ip = case maps:get(ip, Meta, undefined) of
                     undefined -> none;
                     A -> {some, bin(A)}
                 end,
            {some, {N, Ip}};
        _ ->
            none
    catch
        _:_ -> none
    end.

opt(C, K) ->
    case maps:get(K, C, undefined) of
        V when V =:= undefined; V =:= ""; V =:= <<>> -> none;
        V -> {some, bin(V)}
    end.

bin(V) -> unicode:characters_to_binary(V).

poll_sensor() ->
    try inky_sensor_server:poll_now(tuya_sensor) catch exit:_ -> ok end,
    nil.

last_reading() ->
    try maps:get(reading, inky_sensor_server:info(tuya_sensor), []) of
        Reading when is_list(Reading) -> Reading;
        _ -> []
    catch
        exit:_ -> []
    end.
