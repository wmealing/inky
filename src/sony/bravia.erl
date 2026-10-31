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
%% Remote-control keys (Play, Pause, Return...) go another way: the TV lists
%% its keys and their IRCC codes (getRemoteControllerInfo, no key needed),
%% and a press is a SOAP request to /sony/IRCC carrying the code, with the
%% key.
%%
%% Settings (inky app env):
%%   {bravia, [{host, "192.168.1.170"},   %% or {mac, "48:5f:99:88:1c:7f"}:
%%             {psk, "..."}]}              %% the tracker finds its IP
%%
%% The parse_* functions are pure and unit-tested against the API's shapes.

-export([configured/0, has_key/0, call/3, call/4, find/0]).
-export([power/0, volume/0, playing/0, inputs/0, all_inputs/0, model/0, apps/0]).
%% Controls: all need the key (auth level `generic').
-export([set_power/1, set_volume/1, set_mute/1, play/1, open_app/1]).
-export([remote_keys/0, press/1, set_text/1]).
%% Pure, for tests.
-export([parse_power/1, parse_volume/1, parse_playing/1, parse_inputs/1, parse_remote_keys/1,
         error_reason/1]).

-define(HTTP_OPTS, [with_body, {pool, false}, {connect_timeout, 3000}, {recv_timeout, 5000}]).

-type error() :: {error, not_configured | needs_key | display_off | app_open | no_text_field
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

%% Type into the text box open on the TV (a search box, a login), replacing
%% what's there. With none open the TV says "Illegal State" (7).
-spec set_text(binary()) -> ok | error().
set_text(Text) ->
    case call(<<"appControl">>, <<"setTextForm">>, [Text]) of
        {ok, _} -> ok;
        {error, app_open} -> {error, no_text_field};
        Error -> Error
    end.

%% The remote's keys as this TV names them: [{<<"Play">>, Code}, ...].
-spec remote_keys() -> {ok, [{binary(), binary()}]} | error().
remote_keys() ->
    then(call(<<"system">>, <<"getRemoteControllerInfo">>, []), fun parse_remote_keys/1).

%% Press one remote key, by its IRCC code (from remote_keys/0).
-spec press(binary()) -> ok | error().
press(Code) ->
    case address() of
        undefined -> {error, not_configured};
        Host -> ircc(Host, Code)
    end.

ircc(Host, Code) ->
    Url = iolist_to_binary(["http://", Host, "/sony/IRCC"]),
    Body = iolist_to_binary(
             ["<?xml version=\"1.0\"?>"
              "<s:Envelope xmlns:s=\"http://schemas.xmlsoap.org/soap/envelope/\" "
              "s:encodingStyle=\"http://schemas.xmlsoap.org/soap/encoding/\"><s:Body>"
              "<u:X_SendIRCC xmlns:u=\"urn:schemas-sony-com:service:IRCC:1\">"
              "<IRCCCode>", Code, "</IRCCCode></u:X_SendIRCC></s:Body></s:Envelope>"]),
    Headers = [{<<"Content-Type">>, <<"text/xml; charset=UTF-8">>},
               {<<"SOAPACTION">>, <<"\"urn:schemas-sony-com:service:IRCC:1#X_SendIRCC\"">>}
               | [{<<"X-Auth-PSK">>, Key} || Key <- [psk()], Key =/= undefined]],
    try hackney:request(post, Url, Headers, Body, ?HTTP_OPTS) of
        {ok, 200, _, _} -> ok;
        {ok, Status, _, _} when Status =:= 401; Status =:= 403 -> {error, needs_key};
        {ok, Status, _, Resp} -> {error, {api, Status, soap_fault(Resp)}};
        {error, Reason} -> {error, Reason}
    catch
        Class:Reason -> {error, {Class, Reason}}
    end.

%% A refused press answers HTTP 500 with a SOAP fault; its description, if any.
soap_fault(Resp) ->
    case re:run(Resp, "<errorDescription>([^<]*)<", [{capture, all_but_first, binary}]) of
        {match, [Text]} -> Text;
        nomatch -> <<"remote key refused">>
    end.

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
    track:probe_online(
      fun(Mac, Ip) ->
              %% Never with the key: these are other people's devices.
              case call_at(Ip, <<"system">>, <<"getInterfaceInformation">>, [], <<"1.0">>, undefined) of
                  {ok, [#{<<"productCategory">> := <<"tv">>, <<"modelName">> := Model} | _]} ->
                      {ok, #{mac => Mac, ip => Ip, model => Model}};
                  _ -> no
              end
      end, 1500).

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

%% [#{bundled, type}, [#{name, value}]]: the keys, in the TV's order.
parse_remote_keys([_Info, Keys | _]) when is_list(Keys) ->
    {ok, [{N, V} || #{<<"name">> := N, <<"value">> := V} <- Keys]};
parse_remote_keys(Other) ->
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

address() ->
    track:address(bravia).

setting(Key) ->
    case inky_env:get([bravia, Key], undefined) of
        undefined -> undefined;
        "" -> undefined;
        <<>> -> undefined;
        V -> unicode:characters_to_binary(V)
    end.
