-module(track_engine).

%% Turns observations into device presence.
%%
%% Every source -- LAN scan, Erlang messages, later MQTT and Home Assistant --
%% calls observe/3 with an already-validated, normalised observation. The
%% engine does not know or care which transport it came through. For each one
%% it:
%%
%%   1. appends it to the raw log (disk_log wrap log), *before* anything else,
%%      unknown identifiers included -- the log is for retuning and replay;
%%   2. resolves the identifier to a device (track_ident) -- creating one if
%%      nobody configured it and its source is allowed to discover (see
%%      track:discovery/0) -- and keeps it as the newest evidence for that
%%      {device, slot} in ETS;
%%   3. re-runs track_infer for that device and, on a macro/room change,
%%      closes and opens a stay (track_store:transition/3) and publishes a pg
%%      event to group track_events in scope `track'. A device created in
%%      step 2 is published there too, as {discovered, Source} (track_new).
%%
%% A timer re-infers every device every ?TICK_MS, because some changes are
%% caused by nothing arriving: a BLE report going stale, away_grace expiring.
%%
%% Every ?PRUNE_MS it forgets the unnamed discovered devices nobody owns that
%% haven't been seen for forget_unnamed_after_d (track:stale_unnamed/4), with
%% their evidence, so /devices doesn't fill with Bluetooth addresses that
%% passed by once. One heard again is discovered again.
%%
%% observe/3 is a cast. Sources must never block on inference or disk.

-behaviour(gen_server).

-include("track.hrl").

-export([start_link/0, observe/3, evidence/1, stats/0, rekey/2]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2]).

-define(EVIDENCE, track_evidence).
-define(RAW_LOG, track_raw).
-define(TICK_MS, 15000).
-define(PRUNE_MS, 3600000).
%% last_seen alone changes on every report; persist it at most this often.
-define(LAST_SEEN_PERSIST_S, 60).
%% Distinct unknown identifiers remembered for the sensor, so a busy BLE
%% neighbourhood can't grow this map without bound.
-define(MAX_UNKNOWN, 200).

-record(state, {raw_log = false,       %% true once the disk_log is open
                observed = 0,
                unknown = 0,
                transitions = 0,
                discovered = 0,        %% devices created since start
                limit_hits = 0,        %% discoveries refused by max_devices
                unknown_idents = #{},  %% Ident => {Count, LastSeen}
                by_source = #{}}).     %% SourceKind => {Count, LastSeen}

%%--------------------------------------------------------------------
%% API
%%--------------------------------------------------------------------

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

%% Meta: source (term, e.g. lan | {erl, Node}), observed_at (epoch seconds;
%% defaults to now), hint (map of what the source knows about the device,
%% e.g. ip and hostname; kept on discovered devices).
-spec observe(term(), tuple(), map()) -> ok.
observe(Ident, Obs, Meta) ->
    gen_server:cast(?MODULE, {observe, Ident, Obs, Meta}).

%% Current evidence for a device, newest first. Reads ETS directly.
evidence(Device) ->
    try ets:match_object(?EVIDENCE, {{Device, '_'}, '_', '_'}) of
        Rows -> lists:reverse(lists:keysort(2, [{K, Ts, O} || {{_, K}, Ts, O} <- Rows]))
    catch error:badarg -> []   %% table not there yet
    end.

stats() ->
    gen_server:call(?MODULE, stats, 5000).

%% A discovered device was claimed by a configured one (track_store:seed/0):
%% move its evidence over and re-infer the new owner.
rekey(From, To) ->
    gen_server:cast(?MODULE, {rekey, From, To}).

%%--------------------------------------------------------------------
%% gen_server
%%--------------------------------------------------------------------

init([]) ->
    ets:new(?EVIDENCE, [named_table, protected, set, {read_concurrency, true}]),
    seed_prior(),
    RawLog = open_raw_log(),
    erlang:send_after(?TICK_MS, self(), tick),
    %% Not at once: evidence is still arriving after a restart.
    erlang:send_after(?TICK_MS * 4, self(), prune),
    {ok, #state{raw_log = RawLog}}.

handle_call(stats, _From, S) ->
    Unknown = lists:sublist(
                lists:reverse(lists:keysort(2, [{I, C, T} || {I, {C, T}} <- maps:to_list(S#state.unknown_idents)])),
                10),
    {reply, #{observed => S#state.observed,
              unknown => S#state.unknown,
              transitions => S#state.transitions,
              discovered => S#state.discovered,
              limit_hits => S#state.limit_hits,
              by_source => S#state.by_source,
              top_unknown => Unknown,
              evidence_rows => ets:info(?EVIDENCE, size),
              raw_log => S#state.raw_log}, S};
handle_call(_Req, _From, S) ->
    {reply, {error, unknown_request}, S}.

handle_cast({observe, Ident, Obs, Meta}, S) ->
    Now = erlang:system_time(second),
    At = min(maps:get(observed_at, Meta, Now), Now),
    Source = maps:get(source, Meta, unknown),
    log_raw(S, {At, Source, Ident, Obs}),
    S1 = bump_source(source_kind(Source), Now, S#state{observed = S#state.observed + 1}),
    case resolve(Ident, source_kind(Source), maps:get(hint, Meta, #{}), S1) of
        {ok, Dev, S2} ->
            put_evidence(Dev, Obs, At),
            {noreply, reinfer(Dev, {obs, Obs}, Now, S2)};
        {error, S2} ->
            {noreply, unknown_ident(Ident, Now, S2)}
    end;
handle_cast({rekey, From, To}, S) ->
    [begin
         ets:delete(?EVIDENCE, {From, K}),
         put_evidence(To, Obs, Ts)
     end || {K, Ts, Obs} <- evidence(From), K =/= prior],
    {noreply, reinfer(To, tick, erlang:system_time(second), S)};
handle_cast(_Msg, S) ->
    {noreply, S}.

handle_info(tick, S) ->
    erlang:send_after(?TICK_MS, self(), tick),
    Now = erlang:system_time(second),
    S1 = lists:foldl(fun(#track_device{id = Dev}, Acc) -> reinfer(Dev, tick, Now, Acc) end,
                     S, track_store:devices()),
    {noreply, S1};
handle_info(prune, S) ->
    erlang:send_after(?PRUNE_MS, self(), prune),
    prune(erlang:system_time(second)),
    {noreply, S};
handle_info(_Info, S) ->
    {noreply, S}.

terminate(_Reason, #state{raw_log = true}) ->
    try disk_log:close(?RAW_LOG) catch _:_ -> ok end,
    ok;
terminate(_Reason, _S) ->
    ok.

%%--------------------------------------------------------------------
%% Resolving identifiers
%%--------------------------------------------------------------------

resolve(Ident, Kind, Hint, S) ->
    case track_store:device_for(Ident) of
        {ok, Dev} ->
            map_size(Hint) > 0 andalso track_store:touch(track_store:device(Dev), Hint),
            {ok, Dev, S};
        error ->
            #{sources := Sources, max_devices := Max} = track:discovery(),
            case lists:member(Kind, Sources) of
                false ->
                    {error, S};
                true ->
                    case track_store:discover(Ident, Hint, Max) of
                        {ok, Dev} ->
                            io:format("TRACK: discovered ~s ~p~n", [track:label(Dev), Hint]),
                            publish_discovered(Dev, Kind),
                            {ok, Dev, S#state{discovered = S#state.discovered + 1}};
                        {error, limit} ->
                            S#state.limit_hits =:= 0 andalso
                                io:format("TRACK: max_devices (~p) reached, not discovering ~s~n",
                                          [Max, track:label(Ident)]),
                            {error, S#state{limit_hits = S#state.limit_hits + 1}};
                        {error, R} ->
                            io:format("TRACK: discovering ~p failed: ~p~n", [Ident, R]),
                            {error, S}
                    end
            end
    end.

%%--------------------------------------------------------------------
%% Inference
%%--------------------------------------------------------------------

reinfer(Dev, Event, Now, S) ->
    case track_store:device(Dev) of
        undefined ->
            S;
        Device ->
            Prev = track_store:presence(Dev),
            New = track_infer:infer(Device, evidence(Dev), Prev, Event, Now, track:timing()),
            case {Prev, New#track_presence.macro} of
                {undefined, unknown} ->
                    %% Configured but never seen: no history to start yet.
                    S;
                _ ->
                    case track_infer:changed(Prev, New) of
                        true -> commit_transition(Prev, New, Now, S);
                        false -> maybe_persist(Prev, New), S
                    end
            end
    end.

commit_transition(Prev, New, Now, S) ->
    case track_store:transition(Prev, New, Now) of
        {ok, Written} ->
            publish(Prev, Written),
            S#state{transitions = S#state.transitions + 1};
        {error, Reason} ->
            io:format("TRACK_ENGINE: transition for ~p failed: ~p~n",
                      [New#track_presence.device, Reason]),
            S
    end.

%% Same macro and room: only write if something worth keeping moved, so a
%% phone reporting every two seconds doesn't mean a disc write every two
%% seconds.
maybe_persist(Prev, New) ->
    Bookkeeping = fun(#track_presence{confidence = C, pending = P, evidence = E}) -> {C, P, E} end,
    SeenMoved = case {Prev#track_presence.last_seen, New#track_presence.last_seen} of
                    {undefined, undefined} -> false;
                    {undefined, _} -> true;
                    {A, B} when is_integer(B) -> B - A >= ?LAST_SEEN_PERSIST_S;
                    _ -> false
                end,
    case Bookkeeping(Prev) =/= Bookkeeping(New) orelse SeenMoved of
        true -> track_store:put_presence(New);
        false -> ok
    end.

%% Device-tagged so subject-level events can join the same group later.
publish(Prev, #track_presence{device = Dev, macro = M, room = R}) ->
    {OldM, OldR} = case Prev of
                       undefined -> {undefined, undefined};
                       #track_presence{macro = PM, room = PR} -> {PM, PR}
                   end,
    Events = [{macro, OldM, M} || OldM =/= M] ++ [{room, OldR, R} || OldR =/= R],
    Members = try pg:get_members(track, track_events) catch _:_ -> [] end,
    io:format("TRACK: ~p ~p~n", [Dev, Events]),
    [Pid ! {track, {device, Dev}, E} || Pid <- Members, E <- Events],
    ok.

%% A device created just now for an identifier nobody knew (track_new tells
%% the user). Kind is the source that saw it.
publish_discovered(Dev, Kind) ->
    Members = try pg:get_members(track, track_events) catch _:_ -> [] end,
    [Pid ! {track, {device, Dev}, {discovered, Kind}} || Pid <- Members],
    ok.

%%--------------------------------------------------------------------
%% Forgetting unnamed devices
%%--------------------------------------------------------------------

prune(Now) ->
    case track:discovery() of
        #{forget_unnamed_after_s := After} when is_integer(After) ->
            [forget_stale(D, Seen, Now)
             || #track_device{id = Id} = D <- track_store:devices(),
                Seen <- [seen(Id)],
                track:stale_unnamed(D, Seen, Now, After)],
            ok;
        _ ->
            ok
    end.

seen(Dev) ->
    case track_store:presence(Dev) of
        #track_presence{} = P -> track:last_seen(P);
        undefined -> undefined
    end.

forget_stale(#track_device{id = Dev}, Seen, Now) ->
    case track_store:forget(Dev) of
        ok ->
            ets:match_delete(?EVIDENCE, {{Dev, '_'}, '_', '_'}),
            io:format("TRACK: forgot unnamed ~s, last seen ~s~n",
                      [track:label(Dev), case Seen of
                                             undefined -> "never";
                                             T -> [inky_fmt:duration(Now - T), " ago"]
                                         end]);
        Err ->
            io:format("TRACK: forgetting ~s failed: ~p~n", [track:label(Dev), Err])
    end.

%%--------------------------------------------------------------------
%% Evidence
%%--------------------------------------------------------------------

%% Keep only the newest observation per slot. Older-than-held observations
%% (a delayed message, a replayed batch) are ignored rather than rewinding.
put_evidence(Dev, Obs, At) ->
    Key = {Dev, track_infer:evidence_key(Obs)},
    case ets:lookup(?EVIDENCE, Key) of
        [{_, Held, _}] when Held > At -> ok;
        _ -> ets:insert(?EVIDENCE, {Key, At, Obs})
    end.

%% After a restart ETS is empty. Without this, the first tick would see no
%% evidence and mark every device unknown -- a spurious transition for
%% everything. Seeding each device's last known whereabouts as `prior'
%% evidence keeps its macro (at low confidence) until real evidence arrives or
%% unknown_after_s passes.
seed_prior() ->
    [ets:insert(?EVIDENCE, {{Dev, prior}, Seen, {prior, M}})
     || #track_presence{device = Dev, macro = M, last_seen = Seen} <- track_store:presences(),
        is_integer(Seen)],
    ok.

%%--------------------------------------------------------------------
%% Raw log
%%--------------------------------------------------------------------

%% A wrap log of `raw_log_mb' total across ten files: once full, the oldest
%% file is overwritten. Terms are {ObservedAt, Source, Ident, Obs}; read back
%% with disk_log:chunk/2.
open_raw_log() ->
    MaxBytes = proplists:get_value(raw_log_mb, track:cfg(retention, []), 100) * 1024 * 1024,
    File = filename:join(track:data_dir(), "track_raw.LOG"),
    ok = filelib:ensure_dir(File),
    Base = [{name, ?RAW_LOG}, {file, File}, {type, wrap}, {repair, true}],
    Size = {max(MaxBytes div 10, 65536), 10},
    case disk_log:open([{size, Size} | Base]) of
        {ok, _} -> true;
        {repaired, _, _, _} -> true;
        {error, {size_mismatch, _, _}} ->
            %% Configured size changed since the log was created.
            case disk_log:open(Base) of
                {ok, _} ->
                    try disk_log:change_size(?RAW_LOG, Size) catch _:_ -> ok end,
                    true;
                Err -> raw_log_failed(Err)
            end;
        Err ->
            raw_log_failed(Err)
    end.

raw_log_failed(Err) ->
    io:format("TRACK_ENGINE: raw log unavailable, continuing without: ~p~n", [Err]),
    false.

log_raw(#state{raw_log = true}, Term) -> disk_log:alog(?RAW_LOG, Term);
log_raw(_, _Term) -> ok.

%%--------------------------------------------------------------------
%% Counters
%%--------------------------------------------------------------------

source_kind({Kind, _}) -> Kind;
source_kind(Kind) -> Kind.

bump_source(Kind, Now, S) ->
    By = maps:update_with(Kind, fun({C, _}) -> {C + 1, Now} end, {1, Now}, S#state.by_source),
    S#state{by_source = By}.

unknown_ident(Ident, Now, S) ->
    Map = S#state.unknown_idents,
    Map1 = case maps:is_key(Ident, Map) orelse map_size(Map) < ?MAX_UNKNOWN of
               true -> maps:update_with(Ident, fun({C, _}) -> {C + 1, Now} end, {1, Now}, Map);
               false -> Map
           end,
    S#state{unknown = S#state.unknown + 1, unknown_idents = Map1}.
