-module(bravia).

%% A thin client for Sony BRAVIA TVs' REST API ("IP control"): JSON-RPC
%% over HTTP, POST http://<tv>/sony/<service>.
%%
%% Each method has an auth level. `none' needs nothing -- power state,
%% volume, which inputs are connected -- so the sensor works before a key is
%% set. `private' (what's playing) and `generic' (every control: power,
%% volume, inputs) need the pre-shared key set on the TV under
%% Network > Home network > IP control, sent as the X-Auth-PSK header.
%%
%% Settings (inky app env):
%%   {bravia, [{host, "192.168.1.170"},   %% or {mac, "48:5f:99:88:1c:7f"}:
%%             {psk, "..."}]}              %% the tracker finds its IP
%%
%% The parse_* functions are pure and unit-tested against the API's shapes.

-include("track.hrl").

-export([configured/0, has_key/0, call/3, call/4, find/0]).
-export([power/0, volume/0, playing/0, inputs/0, all_inputs/0, model/0, apps/0]).
%% Controls: all need the key (auth level `generic').
-export([set_power/1, set_volume/1, set_mute/1, play/1, open_app/1]).
%% Pure, for tests.
-export([parse_power/1, parse_volume/1, parse_playing/1, parse_inputs/1, error_reason/1]).

-define(HTTP_OPTS, [with_body, {pool, false}, {connect_timeout, 3000}, {recv_timeout, 5000}]).

-type error() :: {error, not_configured | needs_key | display_off | app_open
                         | {api, integer(), binary()} | term()}.
-export_type([error/0]).

-spec configured() -> boolean().
configured() ->
    host() =/= undefined.

-spec has_key() -> boolean().
has_key() ->
    psk() =/= undefined.

%%--------------------------------------------------------------------
%% Readings
%%--------------------------------------------------------------------

%% active | standby
-spec power() -> {ok, active | standby | binary()} | error().
power() ->
    then(call(<<"system">>, <<"getPowerStatus">>, []), fun parse_power/1).

%% #{volume, mute, max} for the speakers.
-spec volume() -> {ok, map()} | error().
volume() ->
    then(call(<<"audio">>, <<"getVolumeInformation">>, []), fun parse_volume/1).

%% What's on: #{kind => input | broadcast | other, title, ...}. Needs the
%% key. An app (Netflix, YouTube...) in front comes back as app_open.
-spec playing() -> {ok, map()} | error().
playing() ->
    then(call(<<"avContent">>, <<"getPlayingContentInfo">>, []), fun parse_playing/1).

%% The inputs with something plugged in: [<<"HDMI 2">>, ...].
-spec inputs() -> {ok, [binary()]} | error().
inputs() ->
    then(call(<<"avContent">>, <<"getCurrentExternalInputsStatus">>, []), fun parse_inputs/1).

%% Every input, plugged in or not: [#{title, uri, connected}].
-spec all_inputs() -> {ok, [map()]} | error().
all_inputs() ->
    then(call(<<"avContent">>, <<"getCurrentExternalInputsStatus">>, []),
         fun([Is | _]) when is_list(Is) ->
                 {ok, [#{title => case maps:get(<<"label">>, I, <<>>) of
                                      <<>> -> maps:get(<<"title">>, I, <<"?">>);
                                      L -> L
                                  end,
                         uri => maps:get(<<"uri">>, I, <<>>),
                         connected => maps:get(<<"connection">>, I, false) =:= true} || I <- Is]};
            (Other) -> {error, {unexpected, Other}}
         end).

%% Installed apps: [#{title, uri}]. Needs the key.
-spec apps() -> {ok, [map()]} | error().
apps() ->
    then(call(<<"appControl">>, <<"getApplicationList">>, []),
         fun([As | _]) when is_list(As) ->
                 {ok, [#{title => maps:get(<<"title">>, A, <<"?">>), uri => maps:get(<<"uri">>, A, <<>>)}
                       || A <- As]};
            (Other) -> {error, {unexpected, Other}}
         end).

%% Waking it from standby needs "Remote start" on (Settings > Network).
-spec set_power(boolean()) -> ok | error().
set_power(On) ->
    done(call(<<"system">>, <<"setPowerStatus">>, [#{<<"status">> => On}])).

%% An absolute level (20) or a step ("+5", "-5").
-spec set_volume(integer() | binary()) -> ok | error().
set_volume(Level) when is_integer(Level) ->
    set_volume(integer_to_binary(Level));
set_volume(Level) when is_binary(Level) ->
    done(call(<<"audio">>, <<"setAudioVolume">>,
              [#{<<"target">> => <<"speaker">>, <<"volume">> => Level}])).

-spec set_mute(boolean()) -> ok | error().
set_mute(Mute) ->
    done(call(<<"audio">>, <<"setAudioMute">>, [#{<<"status">> => Mute}])).

%% Switch to an input (or channel) by URI, e.g. <<"extInput:hdmi?port=2">>.
-spec play(binary()) -> ok | error().
play(Uri) ->
    done(call(<<"avContent">>, <<"setPlayContent">>, [#{<<"uri">> => Uri}])).

-spec open_app(binary()) -> ok | error().
open_app(Uri) ->
    done(call(<<"appControl">>, <<"setActiveApp">>, [#{<<"uri">> => Uri, <<"data">> => <<>>}])).

done({ok, _}) -> ok;
done(Error) -> Error.

-spec model() -> {ok, binary()} | error().
model() ->
    then(call(<<"system">>, <<"getInterfaceInformation">>, []),
         fun([#{<<"modelName">> := M} | _]) -> {ok, M};
            (Other) -> {error, {unexpected, Other}}
         end).

then({ok, Result}, Parse) -> Parse(Result);
then(Error, _Parse) -> Error.

%%--------------------------------------------------------------------
%% The call
%%--------------------------------------------------------------------

-spec call(binary(), binary(), list()) -> {ok, term()} | error().
call(Service, Method, Params) ->
    call(Service, Method, Params, <<"1.0">>).

-spec call(binary(), binary(), list(), binary()) -> {ok, term()} | error().
call(Service, Method, Params, Version) ->
    case address() of
        undefined -> {error, not_configured};
        Host -> call_at(Host, Service, Method, Params, Version, psk())
    end.

%% BRAVIA TVs on the network, for setting one up: every device the tracker
%% sees online is asked (in parallel, ~1.5s) whether it is one.
%% Returns [#{mac, ip, model}].
-spec find() -> [map()].
find() ->
    Online = try [{M, Ip} || #track_device{id = {mac, M}, meta = #{ip := Ip}} = D <- track_store:devices(),
                              case track_store:presence(D#track_device.id) of
                                  #track_presence{macro = home} -> true;
                                  _ -> false
                              end]
             catch _:_ -> []
             end,
    Self = self(),
    Refs = [begin
                {_, R} = spawn_monitor(fun() ->
                                           %% Never with the key: these are
                                           %% other people's devices.
                                           Self ! {?MODULE, self(), Mac, Ip,
                                                   call_at(Ip, <<"system">>, <<"getInterfaceInformation">>,
                                                           [], <<"1.0">>, undefined)}
                                       end),
                R
            end || {Mac, Ip} <- Online],
    Deadline = erlang:monotonic_time(millisecond) + 1500,
    Found = collect(length(Refs), Deadline, []),
    [erlang:demonitor(R, [flush]) || R <- Refs],
    Found.

collect(0, _Deadline, Acc) -> lists:reverse(Acc);
collect(N, Deadline, Acc) ->
    Left = max(0, Deadline - erlang:monotonic_time(millisecond)),
    receive
        {?MODULE, _Pid, Mac, Ip, {ok, [#{<<"productCategory">> := <<"tv">>, <<"modelName">> := Model} | _]}} ->
            collect(N - 1, Deadline, [#{mac => Mac, ip => Ip, model => Model} | Acc]);
        {?MODULE, _Pid, _Mac, _Ip, _NotATv} ->
            collect(N - 1, Deadline, Acc)
    after Left ->
        lists:reverse(Acc)
    end.

%% Key: the PSK to send, or undefined. Only ever the configured TV's address
%% gets it.
call_at(Host, Service, Method, Params, Version, Key) ->
    Url = iolist_to_binary(["http://", Host, "/sony/", Service]),
    Body = json:encode(#{<<"method">> => Method, <<"id">> => 1,
                         <<"params">> => Params, <<"version">> => Version}),
    Headers = [{<<"Content-Type">>, <<"application/json">>}
               | [{<<"X-Auth-PSK">>, Key} || Key =/= undefined]],
    try hackney:request(post, Url, Headers, Body, ?HTTP_OPTS) of
        {ok, _Status, _, Resp} -> reply(Resp);
        {error, Reason} -> {error, Reason}
    catch
        Class:Reason -> {error, {Class, Reason}}
    end.

%% The API answers HTTP 200 with either "result" or "error": [Code, Text]
%% (403 when the key is missing or wrong).
reply(Resp) ->
    try json:decode(Resp) of
        #{<<"result">> := Result} -> {ok, Result};
        #{<<"error">> := [Code, Text | _]} -> {error, error_reason({Code, Text})};
        Other -> {error, {unexpected, Other}}
    catch
        _:_ -> {error, {bad_json, Resp}}
    end.

%% The error codes worth naming.
error_reason({403, _}) -> needs_key;
error_reason({401, _}) -> needs_key;
error_reason({40005, _}) -> display_off;   %% volume etc. while in standby
error_reason({7, _}) -> app_open;          %% getPlayingContentInfo with an app in front
error_reason({Code, Text}) -> {api, Code, Text}.

%%--------------------------------------------------------------------
%% Parsing (pure)
%%--------------------------------------------------------------------

parse_power([#{<<"status">> := <<"active">>} | _]) -> {ok, active};
parse_power([#{<<"status">> := <<"standby">>} | _]) -> {ok, standby};
parse_power([#{<<"status">> := Other} | _]) -> {ok, Other};
parse_power(Other) -> {error, {unexpected, Other}}.

%% [[#{target, volume, mute, maxVolume}...]]: the speakers' entry, else the first.
parse_volume([Targets | _]) when is_list(Targets), Targets =/= [] ->
    T = case [X || #{<<"target">> := <<"speaker">>} = X <- Targets] of
            [S | _] -> S;
            [] -> hd(Targets)
        end,
    {ok, #{volume => maps:get(<<"volume">>, T, undefined),
           mute => maps:get(<<"mute">>, T, false) =:= true,
           max => maps:get(<<"maxVolume">>, T, undefined)}};
parse_volume(Other) ->
    {error, {unexpected, Other}}.

%% An external input ("extInput:hdmi?port=2", title "HDMI 2"), or a
%% broadcast channel ("tv:dvbt?...", title the channel, programTitle the
%% show, dispNum the channel number).
parse_playing([#{} = P | _]) ->
    Uri = maps:get(<<"uri">>, P, <<>>),
    Kind = case Uri of
               <<"extInput:", _/binary>> -> input;
               <<"tv:", _/binary>> -> broadcast;
               _ -> other
           end,
    {ok, maps:filter(fun(_, V) -> V =/= undefined andalso V =/= <<>> end,
                     #{kind => Kind,
                       title => maps:get(<<"title">>, P, undefined),
                       channel => maps:get(<<"dispNum">>, P, undefined),
                       programme => maps:get(<<"programTitle">>, P, undefined),
                       uri => Uri})};
parse_playing(Other) ->
    {error, {unexpected, Other}}.

%% Inputs with something plugged in, by their label if set, else title.
%% Screen mirroring (extInput:widi) is built in and always "connected", so
%% it says nothing and is left out.
parse_inputs([Inputs | _]) when is_list(Inputs) ->
    {ok, [case maps:get(<<"label">>, I, <<>>) of
              <<>> -> maps:get(<<"title">>, I, <<"?">>);
              Label -> Label
          end || #{<<"connection">> := true} = I <- Inputs,
                 not lists:prefix("extInput:widi", binary_to_list(maps:get(<<"uri">>, I, <<>>)))]};
parse_inputs(Other) ->
    {error, {unexpected, Other}}.

%%--------------------------------------------------------------------
%% Settings
%%--------------------------------------------------------------------

host() ->
    case setting(host) of
        undefined -> setting(mac);
        H -> H
    end.

psk() ->
    setting(psk).

%% The TV's address: the configured host, or the IP the tracker last saw for
%% the configured MAC (so a new DHCP lease doesn't break it).
address() ->
    case {setting(host), setting(mac)} of
        {undefined, undefined} -> undefined;
        {undefined, Mac} -> ip_for_mac(string:lowercase(Mac));
        {Host, _} -> Host
    end.

ip_for_mac(Mac) ->
    try track_store:device({mac, Mac}) of
        #track_device{meta = Meta} -> maps:get(ip, Meta, undefined);
        _ -> undefined
    catch _:_ -> undefined
    end.

setting(Key) ->
    case inky_env:get([bravia, Key], undefined) of
        undefined -> undefined;
        "" -> undefined;
        <<>> -> undefined;
        V -> unicode:characters_to_binary(V)
    end.
