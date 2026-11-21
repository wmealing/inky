-module(tuya_plug).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([all/0, names/0, usb_ports/0, pick/2, find/1, parse/1, status/1, statuses/0, set/3]).
-export_type([plug/0, status/0, energy/0, outlet/0, problem/0, configured/0, match/0]).
-moduledoc(~" The Tuya smart plugs (Arlec Grid Connect PC191HA, PC192HA), by name,
 through their local protocol (tuya). tuya_sensor reads them all,
 tuya_controller and /plug (tuya_command) switch them. Settings:
   {tuya, [{devices, [#{name => \"bedroom light\", mac => \"e4:ae:e4:52:4c:63\",
                        ip => \"192.168.1.19\", id => \"...\", key => \"...\",
                        version => \"3.5\"}, ...]}]}
 id, key and version come from `tinytuya wizard' (sys.config.example).

 A plug's name is its name in /devices: the tracker knows each by its MAC,
 so \"call bedroom light bedside lamp\" renames it for switching too. The
 configured name is only for a plug the tracker hasn't seen. Its address
 is the tracker's too, so a new DHCP lease doesn't lose it; ip is the
 fallback.

 What a plug reports: dp 1 the outlet; on a PC192HA dp 2 the USB ports;
 on a PC191HA dp 18 current (mA), 19 power (0.1 W), 20 voltage (0.1 V).
 The plug refreshes the energy figures only every so often, so watts just
 after switching are the old ones.

 Written in Gleam, compiled to src/gleam/tuya_plug.erl; the settings and
 the tracker are read by tuya_plug_ffi.erl. From Erlang, names/0 is every
 plug's name, statuses/0 [{Name, {ok, Status} | {error, Problem}}].").

-type plug() :: {plug, binary(), binary(), gleam@option:option(binary()), binary(), binary(), gleam@option:option(tuya:version())}.

-type status() :: {status, boolean(), gleam@option:option(boolean()), gleam@option:option(energy())}.

-type energy() :: {energy, integer(), integer(), integer()}.

-type outlet() :: main | usb.

-type problem() :: no_address | no_usb | {unknown, binary()} | {ambiguous, list(binary())} | {unexpected_dps, binary()} | {not_answered, binary()} | {device, tuya:error()}.

-type configured() :: {configured, binary(), gleam@option:option(binary()), gleam@option:option(binary()), binary(), binary(), gleam@option:option(binary())}.

-type match() :: exact | part | words | nomatch.

-spec all() -> list(plug()).
all() ->
    gleam@list:map(tuya_plug_ffi:configured(), fun(C) ->
        {Name, Ip} = case tuya_plug_ffi:tracked(erlang:element(2, C)) of
            {some, {Name@1, Ip@1}} ->
                {{some, Name@1}, Ip@1};

            none ->
                {none, none}
        end,
        {plug, begin
            _pipe = Name,
            _pipe@1 = gleam@option:'or'(_pipe, erlang:element(3, C)),
            gleam@option:unwrap(_pipe@1, erlang:element(2, C))
        end, erlang:element(2, C), gleam@option:'or'(Ip, erlang:element(4, C)), erlang:element(5, C), erlang:element(6, C), gleam@option:then(erlang:element(7, C), fun tuya:parse_version/1)}
    end).

-spec names() -> list(binary()).
names() ->
    gleam@list:map(all(), fun(Plug) ->
        erlang:element(2, Plug)
    end).

-spec usb_ports() -> list({binary(), boolean()}).
-doc(~" Each plug's name and whether it has USB ports, as tuya_sensor last read
 them: one it hasn't read yet counts as having none.").
usb_ports() ->
    Read = tuya_plug_ffi:last_reading(),
    gleam@list:map(names(), fun(Name) ->
        case gleam@list:key_find(Read, Name) of
            {ok, {ok, {status, _, {some, _}, _}}} ->
                {Name, true};

            _ ->
                {Name, false}
        end
    end).

-spec pick(binary(), list(plug())) -> {ok, plug()} | {error, problem()}.
pick(Query, Plugs) ->
    Ranked = gleam@list:map(Plugs, fun(Plug) ->
        {track:name_match(Query, [erlang:element(2, Plug)]), Plug}
    end),
    Best = gleam@list:find_map([exact, part, words], fun(Rank) ->
        case gleam@list:filter(Ranked, fun(R) ->
            erlang:element(1, R) =:= Rank
        end) of
            [] ->
                {error, nil};

            Found ->
                {ok, gleam@list:map(Found, fun(R) ->
                    erlang:element(2, R)
                end)}
        end
    end),
    case Best of
        {ok, [Plug]} ->
            {ok, Plug};

        {ok, Found} ->
            {error, {ambiguous, gleam@list:map(Found, fun(Plug@1) ->
                erlang:element(2, Plug@1)
            end)}};

        {error, nil} ->
            {error, {unknown, Query}}
    end.

-spec find(binary()) -> {ok, plug()} | {error, problem()}.
-doc(~" The plug a name typed in chat means: the best match (track:name_match/2)
 if one plug has it.").
find(Query) ->
    pick(Query, all()).

-spec point(gleam@dict:dict(GHD, gleam@dynamic:dynamic_()), GHD, gleam@dynamic@decode:decoder(GKP)) -> gleam@option:option(GKP).
point(Dps, Dp, Decoder) ->
    _pipe = gleam_stdlib:map_get(Dps, Dp),
    _pipe@1 = gleam@result:'try'(_pipe, fun(V) ->
        _pipe@2 = gleam@dynamic@decode:run(V, Decoder),
        gleam@result:replace_error(_pipe@2, nil)
    end),
    gleam@option:from_result(_pipe@1).

-spec parse(gleam@dict:dict(binary(), gleam@dynamic:dynamic_())) -> {ok, status()} | {error, problem()}.
parse(Dps) ->
    case point(Dps, ~"1", {decoder, fun gleam@dynamic@decode:decode_bool/1}) of
        none ->
            {error, {unexpected_dps, gleam@string:inspect(Dps)}};

        {some, On} ->
            Energy = case {point(Dps, ~"19", {decoder, fun gleam@dynamic@decode:decode_int/1}), point(Dps, ~"20", {decoder, fun gleam@dynamic@decode:decode_int/1})} of
                {{some, Watts}, {some, Volts}} ->
                    {some, {energy, Watts, Volts, begin
                        _pipe = point(Dps, ~"18", {decoder, fun gleam@dynamic@decode:decode_int/1}),
                        gleam@option:unwrap(_pipe, 0)
                    end}};

                {_, _} ->
                    none
            end,
            {ok, {status, On, point(Dps, ~"2", {decoder, fun gleam@dynamic@decode:decode_bool/1}), Energy}}
    end.

-spec device(plug()) -> {ok, tuya:device()} | {error, problem()}.
device(Plug) ->
    case erlang:element(4, Plug) of
        none ->
            {error, no_address};

        {some, Host} ->
            {ok, {device, Host, 6668, erlang:element(5, Plug), gleam_stdlib:identity(erlang:element(6, Plug)), erlang:element(7, Plug)}}
    end.

-spec status(plug()) -> {ok, status()} | {error, problem()}.
status(Plug) ->
    gleam@result:'try'(device(Plug), fun(Device) ->
        _pipe = tuya:'query'(Device),
        _pipe@1 = gleam@result:map_error(_pipe, fun(_value) ->
            {device, _value}
        end),
        gleam@result:'try'(_pipe@1, fun parse/1)
    end).

-spec statuses() -> list({binary(), {ok, status()} | {error, problem()}}).
-doc(~" Every plug's status, read at once so one that's unplugged costs its
 timeout once.").
statuses() ->
    _pipe = all(),
    _pipe@1 = gleam@list:map(_pipe, fun(Plug) ->
        Reply = gleam@erlang@process:new_subject(),
        proc_lib:spawn_link(fun() ->
            gleam@erlang@process:send(Reply, inky_task:run(fun() ->
                status(Plug)
            end, 8000))
        end),
        {erlang:element(2, Plug), Reply}
    end),
    gleam@list:map(_pipe@1, fun(Waiting) ->
        {Name, Reply} = Waiting,
        Result = case gleam_erlang_ffi:'receive'(Reply) of
            {ok, Result@1} ->
                Result@1;

            {error, Why} ->
                {error, {not_answered, gleam@string:inspect(Why)}}
        end,
        {Name, Result}
    end).

-spec set(plug(), outlet(), boolean()) -> {ok, status()} | {error, problem()}.
-doc(~" Switch the outlet or the USB ports, then read it back. USB is asked
 about first, as only some plugs have it, and dp 2 may be something else
 on the others.").
set(Plug, Outlet, On) ->
    gleam@result:'try'(device(Plug), fun(Device) ->
        gleam@result:'try'(case Outlet of
            main ->
                {ok, ~"1"};

            usb ->
                case status(Plug) of
                    {ok, {status, _, {some, _}, _}} ->
                        {ok, ~"2"};

                    {ok, _} ->
                        {error, no_usb};

                    {error, Why} ->
                        {error, Why}
                end
        end, fun(Dp) ->
            gleam@result:'try'(begin
                _pipe = tuya:set(Device, [{Dp, gleam@json:bool(On)}]),
                gleam@result:map_error(_pipe, fun(_value) ->
                    {device, _value}
                end)
            end, fun(_) ->
                status(Plug)
            end)
        end)
    end).

