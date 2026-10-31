-module(track_away).

%% "Wade has left" / "Wade is back": tells the user when a person's phone
%% leaves home and when it returns.
%%
%% Watched: every device of kind `phone' owned by a subject of kind
%% `person' ("Graviton is my phone" over chat sets both).
%%
%% Each tick, for a phone that is home: if nothing has seen it for
%% `after_s' (default 300), probe it -- ping its IP every 2s for up to
%% `probe_s' (default 60). Any reply means it's still here (a dozing Android
%% misses the LAN sweep's single ping about a quarter of the time, but not a
%% minute of them); the reply is fed back as {lan, up} so the tracker agrees.
%% No reply: say it has left. Once it is seen again, say it is back, with
%% how long it was gone. "Back" only ever follows a "left", so they pair up.
%%
%% Before judging, each probe also pings the router. If that fails too, the
%% NUC itself is off the network (its Wi-Fi dongle does this), so every
%% device looks gone: nothing is said, and the probe is retried next tick.
%%
%% Phones already unseen when this starts are `gone' and silent: only a
%% phone seen at home here can leave. Not persisted, so a phone that left
%% before a restart returns without a "back".
%%
%% Settings: the `away' section of the `track' app env, e.g.
%%   {away, [{after_s, 300}, {probe_s, 60}]}

-behaviour(gen_server).

-include("track.hrl").

-export([start_link/0, status/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2]).
%% Pure, for tests.
-export([step/4, probed/4]).

-define(TICK_MS, 30000).
-define(PING_EVERY_MS, 2000).

-record(state, {watch = #{},    %% DeviceId => entry()
                probes = #{}}). %% MonitorRef => DeviceId

%% home | gone | {probing, Since} | {away, LeftAt}
-type entry() :: home | gone | {probing, integer()} | {away, integer()}.

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

%% What it thinks of each watched phone, for the shell.
status() ->
    gen_server:call(?MODULE, status).

init([]) ->
    erlang:send_after(?TICK_MS, self(), tick),
    {ok, #state{}}.

handle_call(status, _From, S) ->
    {reply, [{track:label(D), E} || {D, E} <- maps:to_list(S#state.watch)], S}.

handle_cast(_Msg, S) ->
    {noreply, S}.

handle_info(tick, S) ->
    erlang:send_after(?TICK_MS, self(), tick),
    {noreply, tick(S)};
handle_info({probe_result, Ref, Result}, S) ->
    erlang:demonitor(Ref, [flush]),
    {noreply, probe_done(Ref, Result, S)};
handle_info({'DOWN', Ref, process, _, Reason}, S) ->
    {noreply, probe_done(Ref, {error, Reason}, S)};
handle_info(_Info, S) ->
    {noreply, S}.

terminate(_Reason, _S) ->
    ok.

%%--------------------------------------------------------------------
%% The decisions (pure)
%%--------------------------------------------------------------------

%% What one tick does to one phone, from when it was last seen.
-spec step(entry() | undefined, integer() | undefined, integer(), map()) ->
          {entry(), none | probe | {back, non_neg_integer()}}.
step(Entry, undefined, Now, Cfg) ->
    step(Entry, Now - maps:get(after_s, Cfg) - 1, Now, Cfg);   %% never seen: long gone
step(undefined, Seen, Now, #{after_s := After}) ->
    case Now - Seen < After of
        true -> {home, none};
        false -> {gone, none}
    end;
step(home, Seen, Now, #{after_s := After}) when Now - Seen >= After ->
    {{probing, Now}, probe};
step(home, _Seen, _Now, _Cfg) ->
    {home, none};
step({probing, _} = P, _Seen, _Now, _Cfg) ->
    {P, none};                                 %% the probe reports back itself
step({away, LeftAt}, Seen, Now, _Cfg) when Seen > LeftAt ->
    {home, {back, Now - LeftAt}};
step({away, _} = A, _Seen, _Now, _Cfg) ->
    {A, none};
step(gone, Seen, Now, #{after_s := After}) when Now - Seen < After ->
    {home, none};                              %% arrived, but we never said it left
step(gone, _Seen, _Now, _Cfg) ->
    {gone, none}.

%% What a finished probe means.
-spec probed(entry() | undefined, here | not_here | blind | {error, term()},
             integer(), map()) -> {entry(), none | left}.
probed({probing, _}, not_here, Now, _Cfg) -> {{away, Now}, left};
probed({probing, _}, _Here, _Now, _Cfg) -> {home, none};  %% here, blind, or failed
probed(Entry, _Result, _Now, _Cfg) -> {Entry, none}.      %% watch list changed meanwhile

%%--------------------------------------------------------------------
%% Ticks and probes
%%--------------------------------------------------------------------

tick(S) ->
    Now = erlang:system_time(second),
    Cfg = cfg(),
    Phones = watched(),
    Watch0 = maps:with([Id || #track_device{id = Id} <- Phones], S#state.watch),
    lists:foldl(
      fun(#track_device{id = Id} = Dev, Acc) ->
              {Entry, Action} = step(maps:get(Id, Watch0, undefined), seen(Id), Now, Cfg),
              Acc1 = Acc#state{watch = (Acc#state.watch)#{Id => Entry}},
              act(Action, Dev, Cfg, Acc1)
      end, S#state{watch = Watch0}, Phones).

act(none, _Dev, _Cfg, S) ->
    S;
act(probe, #track_device{id = Id} = Dev, Cfg, S) ->
    Self = self(),
    Ip = ip_of(Dev),
    ProbeMs = maps:get(probe_s, Cfg) * 1000,
    %% The probe needs its own monitor ref to report under, so it waits for it.
    {Pid, Ref} = spawn_monitor(fun() ->
                                   receive {go, R} -> Self ! {probe_result, R, probe(Ip, ProbeMs)} end
                               end),
    Pid ! {go, Ref},
    io:format("TRACK_AWAY: ~s unseen ~s, probing ~s~n",
              [track:label(Id), inky_fmt:duration(maps:get(after_s, Cfg)),
               case Ip of undefined -> "(no IP known)"; _ -> Ip end]),
    S#state{probes = (S#state.probes)#{Ref => Id}};
act({back, GoneS}, Dev, _Cfg, S) ->
    message_user:send([who(Dev), " is back: ", name(Dev), " returned after ",
                       inky_fmt:duration(GoneS), "."], <<"presence">>),
    speech:announce(presence, [who(Dev), " is home."]),
    S.

probe_done(Ref, Result, S) ->
    case maps:take(Ref, S#state.probes) of
        error ->
            S;
        {Id, Probes} ->
            Cfg = cfg(),
            Now = erlang:system_time(second),
            io:format("TRACK_AWAY: probe of ~s: ~p~n", [track:label(Id), Result]),
            {Entry, Action} = probed(maps:get(Id, S#state.watch, undefined), Result, Now, Cfg),
            %% It answered, so it's home: tell the tracker too, or its
            %% last_seen stays old and the next tick probes again.
            Result =:= here andalso
                [track:observe(I, {lan, up}) || {mac, _} = I <- idents(Id)],
            case {Action, track_store:device(Id)} of
                {left, #track_device{} = Dev} ->
                    message_user:send([who(Dev), " has left: ", name(Dev),
                                       " hasn't been seen for ",
                                       inky_fmt:duration(maps:get(after_s, Cfg)),
                                       " and didn't answer a minute of pings."],
                                      <<"presence">>),
                    speech:announce(presence, [who(Dev), " has left."]);
                _ ->
                    ok
            end,
            S#state{watch = (S#state.watch)#{Id => Entry}, probes = Probes}
    end.

%% here: the phone answered. not_here: the router answered but the phone
%% didn't, for the whole window. blind: the router didn't either.
probe(Ip, ProbeMs) ->
    Deadline = erlang:monotonic_time(millisecond) + ProbeMs,
    case Ip of
        undefined -> wait_out(Deadline);   %% nothing to ping: the window is the test
        _ -> ping_until(Ip, Deadline)
    end.

ping_until(Ip, Deadline) ->
    case track_lan:ping(Ip) of
        true ->
            here;
        false ->
            Left = Deadline - erlang:monotonic_time(millisecond),
            case Left > 0 of
                true -> timer:sleep(min(?PING_EVERY_MS, Left)), ping_until(Ip, Deadline);
                false -> router_check()
            end
    end.

wait_out(Deadline) ->
    timer:sleep(max(0, Deadline - erlang:monotonic_time(millisecond))),
    router_check().

router_check() ->
    case gateway() of
        undefined -> not_here;   %% can't tell; don't block alerts on it
        Gw ->
            case lists:any(fun(_) -> track_lan:ping(Gw) end, [1, 2, 3]) of
                true -> not_here;
                false -> blind
            end
    end.

%% The default route's gateway, e.g. <<"192.168.1.1">>.
gateway() ->
    Out = case os:type() of
              {unix, darwin} -> os:cmd("route -n get default 2>/dev/null");
              _ -> os:cmd("ip -4 route show default 2>/dev/null")
          end,
    case re:run(Out, "(?:via|gateway:)\\s+([0-9.]+)", [{capture, all_but_first, binary}]) of
        {match, [Gw]} -> Gw;
        nomatch -> undefined
    end.

%%--------------------------------------------------------------------
%% Devices
%%--------------------------------------------------------------------

watched() ->
    Kinds = maps:get(kinds, cfg()),
    [D || #track_device{subject = Sub, kind = Kind} = D <- track_store:devices(),
          Sub =/= undefined, lists:member(Kind, Kinds),
          case track_store:subject(Sub) of
              #track_subject{kind = person} -> true;
              _ -> false
          end].

seen(Id) ->
    case track_store:presence(Id) of
        undefined -> undefined;
        P -> track:last_seen(P)
    end.

%% Where to ping it: what the LAN scan last saw (discovered devices keep
%% it), else the ARP table for one of its MACs, else a configured IP.
ip_of(#track_device{id = Id, meta = Meta}) ->
    Idents = idents(Id),
    case Meta of
        #{ip := Ip} when is_binary(Ip) -> Ip;
        _ ->
            Macs = [M || {mac, M} <- Idents],
            case [Ip || {Ip, Mac, _} <- arp(), lists:member(Mac, Macs)] of
                [Ip | _] -> Ip;
                [] ->
                    case [Ip || {ip, Ip} <- Idents] of
                        [Ip | _] -> Ip;
                        [] -> undefined
                    end
            end
    end.

idents({mac, _} = Ident) -> [Ident];   %% discovered: the id is the identifier
idents({ip, _} = Ident) -> [Ident];
idents(Id) -> [K || #track_ident{key = K} <- catch_list(fun() ->
                    mnesia:dirty_match_object(#track_ident{key = '_', device = Id}) end)].

arp() ->
    case os:type() of
        {unix, darwin} -> catch_list(fun() -> track_lan:parse_arp(darwin, os:cmd("arp -an")) end);
        _ -> catch_list(fun() -> track_lan:parse_arp(linux, os:cmd("ip -4 neigh show")) end)
    end.

catch_list(F) ->
    try F() of
        L when is_list(L) -> L;
        _ -> []
    catch _:_ -> []
    end.

%% "Wade", from the owner.
who(#track_device{subject = Sub}) ->
    case track_store:subject(Sub) of
        #track_subject{name = N} when is_binary(N) -> N;
        _ -> track:label(Sub)
    end.

name(#track_device{id = Id, name = N}) when is_binary(N) -> [N, " (", track:label(Id), ")"];
name(#track_device{id = Id}) -> track:label(Id).

cfg() ->
    Get = fun(Key, Default) -> inky_env:get([track, away, Key], Default) end,
    #{after_s => Get(after_s, 300), probe_s => Get(probe_s, 60), kinds => Get(kinds, [phone])}.
