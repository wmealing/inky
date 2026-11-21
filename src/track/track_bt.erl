-module(track_bt).

%% Bluetooth presence: what is advertising near the NUC? The Bluetooth
%% counterpart of track_lan.
%%
%% Each `interval':
%%
%%  1. Scan. `bluetoothctl --timeout ScanS scan on' runs one BlueZ discovery
%%     (LE and classic) and prints a line per device property that changes.
%%     Any device heard shows up after "Discovery started" as a [NEW] line
%%     (not in BlueZ's cache: it drops unpaired devices 30s after a scan) or
%%     a [CHG] RSSI/advertising-data line (cached; BlueZ clears every RSSI
%%     when discovery stops, so the first advert of a scan is a change).
%%     Cached devices that weren't heard print nothing, or [DEL].
%%  2. Shortly before the scan ends, while discovery is still on, ask
%%     `bluetoothctl info' about each MAC heard so far with no RSSI yet (a
%%     [NEW] line carries none) or not seen before: that gives its RSSI,
%%     address type (public | random) and name. Type and name are cached.
%%  3. Add the devices paired with this machine (`bluetoothctl devices
%%     Paired') that are connected now: a connected device needn't
%%     advertise, and is certainly here.
%%  4. Report {bt, up} for each MAC heard that is configured as a {bt, _}
%%     identifier or paired, plus -- if discovery is on for `bt'
%%     (track:discovery/0) -- each one with a *stable* address heard at or
%%     above `discover_rssi'.
%%
%% Stable means public, or static random (the top two bits 11). Phones,
%% watches and AirTags use resolvable private addresses that change every
%% 15 minutes or so; discovering those would make a new "device" for each
%% rotation. Pairing is the way to track a phone: the kernel then holds its
%% identity key and resolves each rotating address back to the phone's
%% identity address before BlueZ reports it, so it is heard under one
%% address. Paired devices skip the RSSI floor: someone chose them. A device not heard loud enough to discover is still
%% discovered on a later poll if it comes closer: the threshold keeps
%% passing cars and next door's TV out of the list.
%%
%% {bt, down} is sent only on the up->down edge, and track_infer ignores
%% it, as for {lan, down}.
%%
%% The scan runs in a throwaway process under a timeout, as in track_lan.
%% Nothing from the scan reaches a shell unchecked: MACs are matched against
%% a strict hex pattern before being passed to `bluetoothctl info'.

-behaviour(gen_server).
-behaviour(track_source).

-export([name/0, enabled/0, start_link/0, stats/0, last_scan/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2]).
%% Exported for tests and the shell.
-export([parse_scan/1, parse_info/1, parse_devices/1, stable/2, scan/2]).
%% For esp_link, which reports BLE the same way.
-export([configured/0]).

-define(DEFAULT_INTERVAL, 60000).
-define(DEFAULT_SCAN_S, 10).
-define(DEFAULT_DISCOVER_RSSI, -80).
%% How long before the scan ends to ask about what it has heard.
-define(INFO_LEAD_MS, 2500).
%% Past the scan's own timeout, for bluetoothctl to exit.
-define(EXIT_GRACE_MS, 5000).
%% Forget a cached MAC not heard for this long: rotating addresses would
%% otherwise grow the cache forever.
-define(CACHE_TTL_S, 3600).

-record(state, {interval,
                scan_s,
                up = [],               %% identifiers up at the last poll
                cache = #{},           %% Mac => {Type, Name | undefined, LastHeard}
                heard = 0,             %% MACs heard at the last poll
                polls = 0,
                failures = 0,          %% consecutive failed polls
                last_poll,             %% epoch seconds of last good poll
                last_error,
                last_scan}).           %% {At, [Row]}: everything the last scan heard

name() -> <<"bt">>.

%% On wherever BlueZ's bluetoothctl is installed, unless {bt, false}.
enabled() ->
    track:cfg(bt, []) =/= false andalso os:find_executable("bluetoothctl") =/= false.

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

%% Everything the last good scan heard, rotating addresses and all, for
%% bt_tool: {ok, At, [#{mac, name, rssi, type, maker, paired}]}.
-spec last_scan() -> {ok, integer(), [map()]} | {error, not_running | no_scan_yet}.
last_scan() ->
    try gen_server:call(?MODULE, last_scan, 5000) of
        undefined -> {error, no_scan_yet};
        {At, Rows} -> {ok, At, Rows}
    catch exit:_ -> {error, not_running}
    end.

stats() ->
    try gen_server:call(?MODULE, stats, 5000)
    catch exit:_ -> #{error => not_running}
    end.

init([]) ->
    Interval = proplists:get_value(interval, cfg(), ?DEFAULT_INTERVAL),
    ScanS = max(4, min(30, proplists:get_value(scan_s, cfg(), ?DEFAULT_SCAN_S))),
    self() ! poll,
    {ok, #state{interval = Interval, scan_s = ScanS}}.

handle_call(last_scan, _From, S) ->
    {reply, S#state.last_scan, S};
handle_call(stats, _From, S) ->
    {reply, #{polls => S#state.polls,
              failures => S#state.failures,
              last_poll => S#state.last_poll,
              last_error => S#state.last_error,
              up => length(S#state.up),
              heard => S#state.heard,
              known => map_size(S#state.cache),
              interval => S#state.interval}, S};
handle_call(_Req, _From, S) ->
    {reply, {error, unknown_request}, S}.

handle_cast(_Msg, S) ->
    {noreply, S}.

handle_info(poll, S) ->
    erlang:send_after(S#state.interval, self(), poll),
    {noreply, apply_poll(run_poll(S), S)};
handle_info(_Info, S) ->
    {noreply, S}.

terminate(_Reason, _S) ->
    ok.

cfg() ->
    case track:cfg(bt, []) of
        L when is_list(L) -> L;
        _ -> []
    end.

%%--------------------------------------------------------------------
%% Applying a poll
%%--------------------------------------------------------------------

%% Heard: #{Mac => #{rssi, name, type, paired}}, type only for MACs asked
%% about, paired only for paired ones.
apply_poll({ok, Heard}, S) ->
    Now = erlang:system_time(second),
    Cache = remember(S#state.cache, Heard, Now),
    Configured = configured(),
    Discover = lists:member(bt, maps:get(sources, track:discovery())),
    MinRssi = proplists:get_value(discover_rssi, cfg(), ?DEFAULT_DISCOVER_RSSI),
    Up = [{{bt, Mac}, hint(Name)}
          || {Mac, #{rssi := Rssi} = H} <- maps:to_list(Heard),
             {Type, Name, _} <- [maps:get(Mac, Cache)],
             lists:member({bt, Mac}, Configured) orelse maps:get(paired, H, false)
                 orelse (Discover andalso stable(Mac, Type)
                         andalso is_integer(Rssi) andalso Rssi >= MinRssi)],
    Idents = [I || {I, _} <- Up],
    [emit(I, up, Hint, Now) || {I, Hint} <- Up],
    [emit(I, down, #{}, Now) || I <- S#state.up, not lists:member(I, Idents)],
    Rows = [#{mac => Mac, name => Name, rssi => maps:get(rssi, H), type => Type,
              maker => maps:get(maker, H, undefined), paired => maps:get(paired, H, false)}
            || {Mac, H} <- maps:to_list(Heard), {Type, Name, _} <- [maps:get(Mac, Cache)]],
    S#state{up = Idents, cache = Cache, heard = map_size(Heard), last_scan = {Now, Rows},
            polls = S#state.polls + 1, failures = 0, last_poll = Now,
            last_error = undefined};
apply_poll({error, Reason}, S) ->
    N = S#state.failures + 1,
    N =:= 1 andalso io:format("TRACK_BT: poll failed: ~p~n", [Reason]),
    S#state{failures = N, last_error = Reason}.

%% Fold what was heard into the cache, stamped now; drop what hasn't been
%% heard in ?CACHE_TTL_S. A MAC never asked about (the info lookup missed
%% it) is taken as random: not stable, so not discovered until it is asked.
remember(Cache, Heard, Now) ->
    New = maps:fold(fun(Mac, H, Acc) ->
                            {T0, N0, _} = maps:get(Mac, Acc, {random, undefined, Now}),
                            T = maps:get(type, H, T0),
                            N = case maps:get(name, H) of
                                    undefined -> N0;
                                    Name -> Name
                                end,
                            Acc#{Mac => {T, N, Now}}
                    end, Cache, Heard),
    maps:filter(fun(_, {_, _, At}) -> Now - At =< ?CACHE_TTL_S end, New).

hint(Name) when is_binary(Name) -> #{bt_name => Name};
hint(_) -> #{}.

emit(Ident, State, Hint, Now) ->
    track_engine:observe(Ident, {bt, State},
                         #{source => bt, observed_at => Now, hint => Hint}).

run_poll(#state{interval = Interval, scan_s = ScanS, cache = Cache}) ->
    Timeout = min(Interval - 1000, ScanS * 1000 + 2 * ?EXIT_GRACE_MS),
    case inky_task:run(fun() -> scan(ScanS, Cache) end, Timeout) of
        {ok, Result} -> Result;
        {error, timeout} -> {error, {timeout, Timeout}};
        {error, {crashed, Reason}} -> {error, {poll_crashed, Reason}}
    end.

%% Configured identifiers this source can report.
configured() ->
    try [K || {track_ident, {bt, _} = K, _} <- mnesia:dirty_match_object(
                                                  track_ident, mnesia:table_info(track_ident, wild_pattern))]
    catch _:_ -> []
    end.

%%--------------------------------------------------------------------
%% The scan (runs in the throwaway process)
%%--------------------------------------------------------------------

%% {ok, #{Mac => #{rssi, name}, plus type if asked}} | {error, _}.
%% Cache is only consulted for which MACs are new.
scan(ScanS, Cache) ->
    Exe = os:find_executable("bluetoothctl"),
    Port = open_port({spawn_executable, Exe},
                     [{args, ["--timeout", integer_to_list(ScanS), "scan", "on"]},
                      binary, exit_status, stderr_to_stdout, use_stdio]),
    Start = erlang:monotonic_time(millisecond),
    Early = read_port(Port, Start + ScanS * 1000 - ?INFO_LEAD_MS, []),
    Asked = case parse_scan(Early) of
                {ok, SoFar} ->
                    maps:from_list([{Mac, parse_info(info(Mac))}
                                    || {Mac, #{rssi := R}} <- maps:to_list(SoFar),
                                       R =:= undefined orelse not maps:is_key(Mac, Cache)]);
                {error, _} ->
                    #{}
            end,
    Rest = read_port(Port, Start + ScanS * 1000 + ?EXIT_GRACE_MS, []),
    %% Already gone if bluetoothctl exited on its own.
    try port_close(Port) catch error:badarg -> ok end,
    case parse_scan([Early, Rest]) of
        {ok, Heard} -> {ok, paired(maps:fold(fun merge_info/3, Heard, Asked))};
        {error, _} = E -> E
    end.

%% Mark paired devices, and count connected ones as heard.
paired(Heard) ->
    Paired = parse_devices(os:cmd("bluetoothctl devices Paired 2>&1")),
    Connected = parse_devices(os:cmd("bluetoothctl devices Connected 2>&1")),
    WithConnected = lists:foldl(fun({Mac, Name}, Acc) -> heard(Mac, #{name => Name}, Acc) end,
                                Heard, [D || {M, _} = D <- Connected, lists:keymember(M, 1, Paired)]),
    lists:foldl(fun({Mac, _}, Acc) ->
                        case maps:find(Mac, Acc) of
                            {ok, H} -> Acc#{Mac => H#{paired => true}};
                            error -> Acc
                        end
                end, WithConnected, Paired).

%% The info lookup ran before the scan ended, so the scan may still have
%% news (a later RSSI, a name): it wins where it has a value.
merge_info(Mac, Info, Heard) ->
    case maps:find(Mac, Heard) of
        {ok, H} -> Heard#{Mac => maps:merge(Info, maps:filter(fun(_, V) -> V =/= undefined end, H))};
        error -> Heard
    end.

%% Output until Deadline or the program exits.
read_port(Port, Deadline, Acc) ->
    Left = max(0, Deadline - erlang:monotonic_time(millisecond)),
    receive
        {Port, {data, D}} -> read_port(Port, Deadline, [Acc, D]);
        {Port, {exit_status, _}} -> Acc
    after Left ->
        Acc
    end.

info(Mac) ->
    case re:run(Mac, "^([0-9a-f]{2}:){5}[0-9a-f]{2}$") of
        nomatch -> "";
        _ -> os:cmd("bluetoothctl info " ++ binary_to_list(Mac) ++ " 2>&1")
    end.

%%--------------------------------------------------------------------
%% Parsing (pure)
%%--------------------------------------------------------------------

%% bluetoothctl's scan output, colour codes and all ->
%% {ok, #{Mac => #{rssi => integer() | undefined, name => binary() | undefined}}}
%% | {error, {scan, FirstLine}} when discovery never started (no adapter,
%% bluetoothd down, adapter powered off).
%%
%%   [NEW] Device 4B:C1:1F:0E:8F:17 Seren's Bedroom
%%   [CHG] Device 7B:D3:60:CB:1E:23 RSSI: 0xffffffbc (-68)
%%   [CHG] Device 48:5F:99:88:1C:80 Name: TV
parse_scan(Out) ->
    Clean = clean(Out),
    case binary:split(Clean, <<"Discovery started">>) of
        [_, After] ->
            Lines = binary:split(After, <<"\n">>, [global]),
            {ok, lists:foldl(fun scan_line/2, #{}, Lines)};
        [_] ->
            First = case [L || L <- binary:split(Clean, <<"\n">>, [global]), string:trim(L) =/= <<>>] of
                        [L | _] -> string:trim(L);
                        [] -> <<>>
                    end,
            {error, {scan, First}}
    end.

scan_line(Line, Acc) ->
    case re:run(Line, "\\[(NEW|CHG)\\] Device ([0-9A-Fa-f:]{17}) ?(.*)$",
                [{capture, all_but_first, binary}, unicode]) of
        {match, [<<"NEW">>, Mac0, Alias]} ->
            Mac = string:lowercase(Mac0),
            heard(Mac, #{name => alias_name(Mac, Alias)}, Acc);
        {match, [<<"CHG">>, Mac0, Prop]} ->
            Mac = string:lowercase(Mac0),
            case re:run(Prop, "^(RSSI|TxPower|ManufacturerData|ServiceData|UUIDs|Name|Alias|AddressType)"
                              "[.:]\\s*(.*)$", [{capture, all_but_first, binary}, unicode]) of
                {match, [<<"RSSI">>, V]} -> heard(Mac, #{rssi => rssi(V)}, Acc);
                {match, [<<"Name">>, V]} -> heard(Mac, #{name => alias_name(Mac, V)}, Acc);
                {match, [<<"ManufacturerData">>, V]} -> heard(Mac, #{maker => maker_id(V)}, Acc);
                {match, _} -> heard(Mac, #{}, Acc);
                nomatch -> Acc
            end;
        nomatch ->
            Acc
    end.

%% Later news wins, but a missing value never erases a known one.
heard(Mac, New, Acc) ->
    Old = maps:get(Mac, Acc, #{rssi => undefined, name => undefined}),
    Acc#{Mac => maps:merge(Old, maps:filter(fun(_, V) -> V =/= undefined end, New))}.

%% "0xffffffbc (-68)" (BlueZ 5.5x+) or "-68" (older).
rssi(V) ->
    case re:run(V, "(-?[0-9]+)\\)?\\s*$", [{capture, all_but_first, list}]) of
        {match, [N]} -> list_to_integer(N);
        nomatch -> undefined
    end.

%% A nameless device's alias is its MAC with dashes: no name at all.
alias_name(Mac, Alias0) ->
    Alias = string:trim(Alias0),
    Dashed = binary:replace(Mac, <<":">>, <<"-">>, [global]),
    case Alias =:= <<>> orelse string:lowercase(Alias) =:= Dashed of
        true -> undefined;
        false -> Alias
    end.

%% `bluetoothctl devices [Filter]' -> [{Mac, Name | undefined}].
%%   Device 48:5F:99:88:1C:80 TV
parse_devices(Out) ->
    [{Mac, alias_name(Mac, Alias)}
     || Line <- binary:split(clean(Out), <<"\n">>, [global]),
        {match, [Mac0, Alias]} <- [re:run(Line, "^Device ([0-9A-Fa-f:]{17}) ?(.*)$",
                                          [{capture, all_but_first, binary}, unicode])],
        Mac <- [string:lowercase(Mac0)]].

%% `bluetoothctl info', during a scan -> #{type, name, rssi}. RSSI is only
%% there while discovery is on and the device has been heard.
%%   Device 48:5F:99:88:1C:80 (public)
%%   	Name: TV
%%   	RSSI: 0xffffffd5 (-43)
parse_info(Out) ->
    Clean = clean(Out),
    Type = case re:run(Clean, "Device [0-9A-Fa-f:]{17} \\(public\\)") of
               nomatch -> random;
               _ -> public
           end,
    #{type => Type,
      name => field(Clean, "Name", fun string:trim/1),
      rssi => field(Clean, "RSSI", fun rssi/1),
      maker => case field(Clean, "ManufacturerData.Key", fun maker_id/1) of
                   undefined -> service_maker(Clean);
                   Id -> Id
               end}.

%% "Key: 0x0075 (117)" or "0x0075 (117)" -> 16#75: the Bluetooth SIG
%% company id of whoever made the device.
maker_id(V) ->
    case re:run(V, "0x([0-9a-fA-F]{1,4})", [{capture, all_but_first, list}]) of
        {match, [H]} -> list_to_integer(H, 16);
        nomatch -> undefined
    end.

%% No manufacturer data: a 16-bit service UUID the SIG gave a company
%% (0000fdxx/0000fexx) still names it, and bluetoothctl prints the name:
%%   UUID: Google                    (0000fea0-0000-1000-8000-00805f9b34fb)
service_maker(Text) ->
    case re:run(Text, "UUID: ([^\\n(]+?)\\s*\\(0000f[de][0-9a-f]{2}-",
                [{capture, all_but_first, binary}, unicode]) of
        {match, [Name]} -> Name;
        nomatch -> undefined
    end.

field(Text, Key, Fun) ->
    case re:run(Text, "\n\\s*" ++ Key ++ ": ([^\n]+)", [{capture, all_but_first, binary}, unicode]) of
        {match, [V]} -> Fun(V);
        nomatch -> undefined
    end.

clean(Out) ->
    re:replace(Out, "\e\\[[0-9;]*m|\r", "", [global, {return, binary}, unicode]).

%% Public, or a static random address (top two bits 11, kept until the
%% device is power-cycled). Resolvable private (01) and non-resolvable
%% (00) addresses rotate.
stable(_Mac, public) -> true;
stable(<<A, _/binary>>, random) ->
    (list_to_integer([A], 16) band 16#C) =:= 16#C;
stable(_, _) -> false.
