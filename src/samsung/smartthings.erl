-module(smartthings).

%% SmartThings cloud REST client (https://api.smartthings.com/v1), for
%% Samsung appliances. The access token comes from smartthings_auth, which
%% supports either an OAuth grant (long-lived, auto-refreshing — the way to
%% run this) or a 24h personal access token (see that module and
%% config/sys.config.example). This module just spends the token and parses
%% the JSON; on a 401 it asks smartthings_auth for a fresh one and retries.
%%
%% Used by samsung_sensor (status) and samsung_controller (commands). The
%% parse_* functions are pure, so the API's JSON shapes are unit-tested.

-export([configured/0, devices/0, status/1, command/4]).
-export([parse_devices/1, parse_status/1, laundry_kind/1]).

-define(BASE, "https://api.smartthings.com/v1").
%% {pool, false}: a fresh connection per call. These are infrequent (a
%% poll a minute, the odd command), and hackney's default shared pool
%% returns checkout_timeout here rather than dialing out.
-define(HTTP_OPTS, [{connect_timeout, 5000}, {recv_timeout, 8000}, {pool, false}, with_body]).

-type device() :: #{id := binary(), label := binary(), kind := dryer | washer | other,
                    capabilities := [binary()]}.
-export_type([device/0]).

configured() ->
    smartthings_auth:mode() =/= none.

-spec devices() -> {ok, [device()]} | {error, term()}.
devices() ->
    case api_get("/devices") of
        {ok, Json} -> {ok, parse_devices(Json)};
        Err -> Err
    end.

%% The main component's status, flattened (see parse_status/1).
-spec status(binary()) -> {ok, map()} | {error, term()}.
status(DeviceId) ->
    case api_get(["/devices/", DeviceId, "/status"]) of
        {ok, Json} -> {ok, parse_status(Json)};
        Err -> Err
    end.

%% One command on the main component, e.g.
%% command(Id, <<"dryerOperatingState">>, <<"setMachineState">>, [<<"run">>]).
-spec command(binary(), binary(), binary(), list()) -> ok | {error, term()}.
command(DeviceId, Capability, Command, Args) ->
    Body = json:encode(#{<<"commands">> =>
                             [#{<<"component">> => <<"main">>,
                                <<"capability">> => Capability,
                                <<"command">> => Command,
                                <<"arguments">> => Args}]}),
    case request(post, ["/devices/", DeviceId, "/commands"], Body) of
        {ok, _} -> ok;
        Err -> Err
    end.

api_get(Path) ->
    request(get, Path, <<>>).

request(Method, Path, Body) ->
    request(Method, Path, Body, true).

%% Retry once: a 401 in OAuth mode usually means the access token expired
%% between refreshes, so we invalidate it and let smartthings_auth mint a new
%% one. A second 401 is a real rejection (bad scopes, revoked grant).
request(Method, Path, Body, Retry) ->
    case smartthings_auth:bearer() of
        {error, _} = Err ->
            Err;
        {ok, Token} ->
            Url = iolist_to_binary([?BASE, Path]),
            Headers = [{<<"Authorization">>, <<"Bearer ", Token/binary>>},
                       {<<"Accept">>, <<"application/json">>},
                       {<<"Content-Type">>, <<"application/json">>}],
            case hackney:request(Method, Url, Headers, Body, ?HTTP_OPTS) of
                {ok, 200, _, Resp} -> {ok, json:decode(Resp)};
                {ok, 401, _, _} when Retry ->
                    smartthings_auth:invalidate(),
                    request(Method, Path, Body, false);
                {ok, 401, _, _} -> {error, token_rejected};
                {ok, Status, _, Resp} -> {error, {http, Status, api_message(Resp)}};
                {error, Reason} -> {error, Reason}
            end
    end.

%% SmartThings errors look like {"error":{"code":..,"message":..,"details":[..]}}.
api_message(Resp) ->
    try json:decode(Resp) of
        #{<<"error">> := #{<<"message">> := M} = E} ->
            Details = [D || #{<<"message">> := D} <- maps:get(<<"details">>, E, [])],
            iolist_to_binary(lists:join(<<": ">>, [M | Details]));
        _ -> truncate(Resp)
    catch _:_ -> truncate(Resp)
    end.

truncate(B) when byte_size(B) > 200 -> binary:part(B, 0, 200);
truncate(B) -> B.

%%--------------------------------------------------------------------
%% JSON shapes

%% GET /devices: {"items": [{"deviceId", "label", "name",
%%                           "components": [{"id", "capabilities": [{"id"}]}]}]}
parse_devices(#{<<"items">> := Items}) ->
    [device(I) || I <- Items];
parse_devices(_) ->
    [].

device(Item) ->
    Caps = lists:usort([C || #{<<"capabilities">> := Cs} <- maps:get(<<"components">>, Item, []),
                             #{<<"id">> := C} <- Cs]),
    Label = case maps:get(<<"label">>, Item, null) of
                L when is_binary(L), L =/= <<>> -> L;
                _ -> maps:get(<<"name">>, Item, maps:get(<<"deviceId">>, Item))
            end,
    #{id => maps:get(<<"deviceId">>, Item), label => Label,
      kind => laundry_kind(Caps), capabilities => Caps}.

laundry_kind(Caps) ->
    Has = fun(C) -> lists:member(C, Caps) end,
    case {Has(<<"dryerOperatingState">>) orelse Has(<<"samsungce.dryerOperatingState">>),
          Has(<<"washerOperatingState">>) orelse Has(<<"samsungce.washerOperatingState">>)} of
        {true, _} -> dryer;
        {_, true} -> washer;
        _ -> other
    end.

%% GET /devices/{id}/status: {"components": {"main": {Capability:
%% {Attribute: {"value": V}}}}}. Only what the sensor and controller use,
%% each undefined when the device doesn't report it.
parse_status(#{<<"components">> := #{<<"main">> := Main}}) ->
    Op = case maps:find(<<"dryerOperatingState">>, Main) of
             {ok, D} -> D;
             error -> maps:get(<<"washerOperatingState">>, Main, #{})
         end,
    #{machine_state => value(Op, <<"machineState">>),
      job_state => first([value(Op, <<"dryerJobState">>), value(Op, <<"washerJobState">>)]),
      completion_time => value(Op, <<"completionTime">>),
      remote_control => value(maps:get(<<"remoteControlStatus">>, Main, #{}),
                              <<"remoteControlEnabled">>),
      switch => value(maps:get(<<"switch">>, Main, #{}), <<"switch">>)};
parse_status(_) ->
    #{}.

value(Capability, Attribute) ->
    case maps:get(Attribute, Capability, undefined) of
        #{<<"value">> := V} when V =/= null -> V;
        _ -> undefined
    end.

first(Values) ->
    case [V || V <- Values, V =/= undefined] of
        [V | _] -> V;
        [] -> undefined
    end.
