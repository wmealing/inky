-module(tuya_plug).

%% The Tuya smart plugs (Arlec Grid Connect PC191HA, PC192HA), by name,
%% through their local protocol (tuya). tuya_sensor reads them all,
%% tuya_controller and /plug (tuya_command) switch them. Settings:
%%   {tuya, [{devices, [#{name => "bedroom light", mac => "e4:ae:e4:52:4c:63",
%%                        ip => "192.168.1.19", id => "...", key => "...",
%%                        version => "3.5"}, ...]}]}
%% id, key and version come from `tinytuya wizard' (sys.config.example).
%%
%% A plug's name is its name in /devices: the tracker knows each by its MAC,
%% so "call bedroom light bedside lamp" renames it for switching too. The
%% configured name is only for a plug the tracker hasn't seen. Its address
%% is the tracker's too, so a new DHCP lease doesn't lose it; ip is the
%% fallback.
%%
%% What a plug reports: dp 1 the outlet; on a PC192HA dp 2 the USB ports;
%% on a PC191HA dp 18 current (mA), 19 power (0.1 W), 20 voltage (0.1 V).
%% The plug refreshes the energy figures only every so often, so watts just
%% after switching are the old ones.

-include("track.hrl").

-export([all/0, find/1, status/1, statuses/0, set/3]).
%% Pure, for tests.
-export([parse/1, pick/2]).

-type plug() :: #{name := binary(), mac := binary(), host := binary() | undefined,
                  id := binary(), key := binary(), version => binary()}.
-type status() :: #{on := boolean(), usb => boolean(), watts => float(),
                    volts => float(), milliamps => integer()}.
-export_type([plug/0, status/0]).

-spec all() -> [plug()].
all() ->
    [P || C <- inky_env:get([tuya, devices], []), P <- [plug(C)], P =/= undefined].

plug(#{mac := Mac0, id := Id, key := Key} = C) ->
    Mac = string:lowercase(bin(Mac0)),
    Tracked = try track_store:device({mac, Mac}) catch _:_ -> undefined end,
    {Name, Ip} = case Tracked of
                     #track_device{name = N, meta = Meta} when is_binary(N) ->
                         {N, maps:get(ip, Meta, undefined)};
                     _ ->
                         {undefined, undefined}
                 end,
    P = #{name => first([Name, opt(C, name), Mac]),
          mac => Mac,
          host => first([Ip, opt(C, ip)]),
          id => bin(Id), key => bin(Key)},
    case opt(C, version) of
        undefined -> P;
        V -> P#{version => V}
    end;
plug(_) ->
    undefined.

%% The plug a name typed in chat means: the best match (track:name_match/2)
%% if one plug has it.
-spec find(binary()) -> {ok, plug()} | {error, {unknown, binary()} | {ambiguous, [binary()]}}.
find(Query) ->
    pick(Query, all()).

-spec pick(binary(), [plug()]) -> {ok, plug()} | {error, term()}.
pick(Query, Plugs) ->
    Ranked = [{track:name_match(Query, [N]), P} || #{name := N} = P <- Plugs],
    case [Ps || R <- [exact, part, words],
                Ps <- [[P || {R1, P} <- Ranked, R1 =:= R]], Ps =/= []] of
        [[P] | _] -> {ok, P};
        [Ps | _] -> {error, {ambiguous, [N || #{name := N} <- Ps]}};
        [] -> {error, {unknown, Query}}
    end.

-spec status(plug()) -> {ok, status()} | {error, term()}.
status(#{host := undefined}) ->
    {error, no_address};
status(Plug) ->
    case tuya:query(device(Plug)) of
        {ok, Dps} -> parse(Dps);
        {error, _} = Err -> Err
    end.

%% Every plug's status, read at once so one that's unplugged costs its
%% timeout once: [{Name, {ok, Status} | {error, Why}}].
-spec statuses() -> [{binary(), {ok, status()} | {error, term()}}].
statuses() ->
    Self = self(),
    Refs = [begin
                R = make_ref(),
                spawn_link(fun() -> Self ! {R, inky_task:run(fun() -> status(P) end, 8000)} end),
                {R, N}
            end || #{name := N} = P <- all()],
    [receive
         {R, {ok, Result}} -> {N, Result};
         {R, {error, Why}} -> {N, {error, Why}}
     end || {R, N} <- Refs].

%% Switch the outlet (main) or the USB ports, then read it back.
-spec set(plug(), main | usb, boolean()) -> {ok, status()} | {error, term()}.
set(#{host := undefined}, _Outlet, _On) ->
    {error, no_address};
set(Plug, Outlet, On) ->
    Dp = case Outlet of main -> <<"1">>; usb -> <<"2">> end,
    case tuya:set(device(Plug), #{Dp => On}) of
        {ok, _} -> status(Plug);
        {error, _} = Err -> Err
    end.

device(#{host := Host, id := Id, key := Key} = Plug) ->
    maps:merge(#{host => Host, id => Id, key => Key}, maps:with([version], Plug)).

-spec parse(tuya:dps()) -> {ok, status()} | {error, term()}.
parse(#{<<"1">> := On} = D) when is_boolean(On) ->
    Usb = case maps:get(<<"2">>, D, undefined) of
              U when is_boolean(U) -> #{usb => U};
              _ -> #{}
          end,
    Energy = case D of
                 #{<<"19">> := W, <<"20">> := V} when is_integer(W), is_integer(V) ->
                     #{watts => W / 10, volts => V / 10,
                       milliamps => maps:get(<<"18">>, D, 0)};
                 _ -> #{}
             end,
    {ok, maps:merge(#{on => On}, maps:merge(Usb, Energy))};
parse(Dps) ->
    {error, {unexpected_dps, Dps}}.

opt(C, K) ->
    case maps:get(K, C, undefined) of
        V when V =:= undefined; V =:= ""; V =:= <<>> -> undefined;
        V -> bin(V)
    end.

first(Vs) ->
    case [V || V <- Vs, V =/= undefined] of
        [V | _] -> V;
        [] -> undefined
    end.

bin(V) -> unicode:characters_to_binary(V).
