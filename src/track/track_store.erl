-module(track_store).

%% Mnesia setup and query API for tracking.
%%
%% Unlike memory_store, this process does not own its tables: Mnesia does. It
%% exists to do the one-time setup before anything else in track_sup runs --
%% start Mnesia, make the schema persistent, create missing tables, wait for
%% them, re-seed config -- and to redo that if it's ever restarted. Reads and
%% writes run in the caller's process; Mnesia is node-global.
%%
%% Mnesia is started from here rather than listed in inky.app.src, so the
%% directory can default to one per node name: data/mnesia/<node>. A schema
%% belongs to the node that created it, and `rebar3 shell' (nonode@nohost)
%% and the release (inky@host) are different nodes; with one shared
%% directory, whichever ran second would refuse to start. Set the `mnesia'
%% app env `dir' explicitly to override.

-behaviour(gen_server).

-include("track.hrl").

-export([start_link/0, reseed/0, available/0,
         device_for/1, device/1, devices/0, subject/1, subjects/0,
         subject_by_telegram/1, rooms/0,
         discover/3, touch/2, forget/1, discovered_count/0, auto_name/2,
         add_subject/3, remove_subject/2, set_owner/3, set_kind/3, set_name/3, owners/0,
         link_telegram/3,
         presence/1, presences/0, put_presence/1, transition/3,
         stays/2, stats/0]).

-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2]).

-define(WAIT_MS, 30000).

%% {Table, Storage, Fields, SecondaryIndexes, DefaultRecord}. The default
%% record is what migrate/3 takes new fields' values from.
-define(TABLES,
        [{track_subject,  disc_copies,      record_info(fields, track_subject),  [], #track_subject{}},
         {track_device,   disc_copies,      record_info(fields, track_device),   [], #track_device{}},
         {track_ident,    disc_copies,      record_info(fields, track_ident),    [], #track_ident{}},
         {track_place,    disc_copies,      record_info(fields, track_place),    [], #track_place{}},
         {track_presence, disc_copies,      record_info(fields, track_presence), [], #track_presence{}},
         {track_owner,    disc_copies,      record_info(fields, track_owner),    [], #track_owner{}},
         {track_link,     disc_copies,      record_info(fields, track_link),     [], #track_link{}},
         %% History grows forever (decided in tracking-plan.md), so it lives on
         %% disc only rather than in RAM. DETS underneath: 2GB ceiling, which
         %% track_sensor watches.
         {track_stay,     disc_only_copies, record_info(fields, track_stay),     [device, place],
          #track_stay{}}]).

%%--------------------------------------------------------------------
%% API
%%--------------------------------------------------------------------

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

%% Rewrite subjects/devices/identifiers/places from sys.config. Called at
%% boot; call it again after application:set_env/3 or a config reload.
reseed() ->
    gen_server:call(?MODULE, reseed, ?WAIT_MS).

available() ->
    is_pid(whereis(?MODULE)) andalso
        is_integer(safe(fun() -> mnesia:table_info(track_presence, size) end)).

device_for(Ident) ->
    case safe(fun() -> mnesia:dirty_read(track_ident, Ident) end) of
        [#track_ident{device = D}] -> {ok, D};
        _ -> error
    end.

device(Id) -> one(track_device, Id).
devices() -> all(track_device).
subject(Id) -> one(track_subject, Id).
subjects() -> all(track_subject).
presence(Device) -> one(track_presence, Device).
%% Presence of devices that still exist. Removing a device from config keeps
%% its rows (history), but nothing should report it as a current device.
presences() ->
    Live = [Id || #track_device{id = Id} <- devices()],
    lists:keysort(#track_presence.device,
                  [P || #track_presence{device = D} = P <- all(track_presence),
                        lists:member(D, Live)]).

subject_by_telegram(undefined) -> undefined;
%% Config's `telegram' first, then a chat link ("I am Wade").
subject_by_telegram(Username) ->
    Want = string:lowercase(Username),
    case [S || #track_subject{telegram = T} = S <- subjects(),
               is_binary(T), string:lowercase(T) =:= Want] of
        [S | _] -> S;
        [] ->
            case one(track_link, Want) of
                #track_link{subject = Id} -> subject(Id);
                undefined -> undefined
            end
    end.

%% #{RoomId => DisplayName}
rooms() ->
    maps:from_list([{R, N} || #track_place{id = {room, R}, name = N} <- all(track_place)]).

%% Bookkeeping-only updates (confidence, last_seen, hysteresis). Not a
%% transaction: one row, one writer (track_engine).
put_presence(#track_presence{} = P) ->
    mnesia:dirty_write(P).

%% A macro or room change: close the open stay, open the next, and update the
%% presence row, atomically. Returns the presence as written (with its new
%% stay_start).
transition(Prev, #track_presence{device = Dev} = New, Now) ->
    F = fun() ->
                close_stay(Prev, Now),
                mnesia:write(#track_stay{key = {Dev, Now}, device = Dev,
                                         place = New#track_presence.macro,
                                         room = New#track_presence.room,
                                         start = Now,
                                         evidence = New#track_presence.evidence}),
                P = New#track_presence{stay_start = Now},
                mnesia:write(P),
                P
        end,
    case mnesia:transaction(F) of
        {atomic, P} -> {ok, P};
        {aborted, Reason} -> {error, Reason}
    end.

%% Most recent first. Opts: limit (default 20), since (epoch s, by stop time,
%% so a stay that started before `since' but was still going counts).
stays(Device, Opts) ->
    Since = maps:get(since, Opts, 0),
    Rows = [S || #track_stay{stop = Stop} = S
                     <- catch_list(fun() -> mnesia:dirty_index_read(track_stay, Device,
                                                                    #track_stay.device) end),
                 Stop =:= undefined orelse Stop >= Since],
    Sorted = lists:reverse(lists:keysort(#track_stay.start, Rows)),
    lists:sublist(Sorted, maps:get(limit, Opts, 20)).

stats() ->
    Sizes = maps:from_list([{T, safe(fun() -> mnesia:table_info(T, size) end)}
                            || {T, _, _, _, _} <- ?TABLES]),
    #{sizes => Sizes,
      stay_file_bytes => stay_file_bytes(),
      dir => safe(fun() -> mnesia:system_info(directory) end)}.

%%--------------------------------------------------------------------
%% gen_server
%%--------------------------------------------------------------------

init([]) ->
    case setup() of
        ok ->
            Summary = seed(),
            io:format("TRACK_STORE: mnesia at ~s; ~p~n",
                      [mnesia:system_info(directory), Summary]),
            {ok, #{}};
        {error, Reason} ->
            {stop, {track_store_setup_failed, Reason}}
    end.

handle_call(reseed, _From, State) ->
    {reply, seed(), State};
handle_call(Request, _From, State) ->
    {reply, {error, {unknown_request, Request}}, State}.

handle_cast(_Msg, State) -> {noreply, State}.
handle_info(_Info, State) -> {noreply, State}.
terminate(_Reason, _State) -> ok.

%%--------------------------------------------------------------------
%% Setup
%%--------------------------------------------------------------------

setup() ->
    try
        ok = start_mnesia(),
        ok = disc_schema(),
        ok = lists:foreach(fun create_table/1, ?TABLES),
        ok = mnesia:wait_for_tables([T || {T, _, _, _, _} <- ?TABLES], ?WAIT_MS)
    catch
        error:{badmatch, Err} -> {error, Err};
        throw:Err -> {error, Err}
    end.

start_mnesia() ->
    case application:load(mnesia) of
        ok -> ok;
        {error, {already_loaded, mnesia}} -> ok
    end,
    case mnesia:system_info(is_running) of
        yes ->
            ok;
        _ ->
            Dir = case application:get_env(mnesia, dir) of
                      {ok, D} -> D;
                      undefined ->
                          D = filename:join([track:data_dir(), "mnesia",
                                             atom_to_list(node())]),
                          application:set_env(mnesia, dir, D),
                          D
                  end,
            ok = filelib:ensure_dir(filename:join(Dir, "x")),
            case application:ensure_all_started(mnesia) of
                {ok, _} -> ok;
                {error, R} -> throw({mnesia_start_failed, R})
            end
    end.

%% A fresh Mnesia starts with its schema in RAM. Converting it in place
%% writes it to disk, which avoids having to stop Mnesia, create_schema/1,
%% and start it again.
disc_schema() ->
    case mnesia:table_info(schema, storage_type) of
        disc_copies -> ok;
        _ ->
            case mnesia:change_table_copy_type(schema, node(), disc_copies) of
                {atomic, ok} -> ok;
                {aborted, R} -> throw({disc_schema_failed, R})
            end
    end.

create_table({Name, Storage, Fields, Index, Default}) ->
    Opts = [{attributes, Fields}, {Storage, [node()]}, {type, set}, {index, Index}],
    case mnesia:create_table(Name, Opts) of
        {atomic, ok} ->
            ok;
        {aborted, {already_exists, Name}} ->
            ok = mnesia:wait_for_tables([Name], ?WAIT_MS),
            case mnesia:table_info(Name, attributes) of
                Fields -> ok;
                Old -> migrate(Name, Old, Fields, Default)
            end;
        {aborted, R} ->
            throw({create_table_failed, Name, R})
    end.

%% Fields appended to the end of a record are migrated automatically, each
%% existing row gaining the new fields' default values. Anything else
%% (renamed, removed, reordered fields) needs a hand-written transform, so
%% refuse to start rather than read old rows into the new definition.
migrate(Name, Old, New, Default) ->
    case lists:prefix(Old, New) of
        true ->
            Extra = lists:nthtail(length(Old) + 1, tuple_to_list(Default)),
            Grow = fun(Row) -> list_to_tuple(tuple_to_list(Row) ++ Extra) end,
            case mnesia:transform_table(Name, Grow, New) of
                {atomic, ok} ->
                    io:format("TRACK_STORE: migrated ~p, added ~p~n",
                              [Name, lists:nthtail(length(Old), New)]);
                {aborted, R} ->
                    throw({migration_failed, Name, R})
            end;
        false ->
            throw({table_layout_changed, Name, Old, New})
    end.

%%--------------------------------------------------------------------
%% Seeding from config
%%--------------------------------------------------------------------

%% Config is the source of truth for who and what exists, so configured
%% subjects, devices, identifiers and places are rewritten wholesale.
%% Discovered devices survive a reseed -- unless config now claims one of
%% their identifiers, in which case the configured device takes it over.
%% Presence and stays are history and are never touched: removing a device
%% hides it, it doesn't erase where it has been.
seed() ->
    Subjects = [S || {ok, S} <- [subject_rec(M) || M <- track:cfg(subjects, [])]],
    {Devices, Idents} = devices_and_idents(track:cfg(devices, [])),
    Places = [zone_rec(Z) || Z <- track:cfg(zones, []), is_map(Z)]
          ++ [#track_place{id = {room, to_bin(R)}, kind = room, name = to_bin(N)}
              || {R, N} <- maps:to_list(track:cfg(rooms, #{}))],
    [warn("device ~p belongs to unknown subject ~p", [D#track_device.id, D#track_device.subject])
     || D <- Devices, not lists:keymember(D#track_device.subject, #track_subject.id, Subjects)],
    Claimed = [K || #track_ident{key = K} <- Idents],
    F = fun() ->
                Found = [D || #track_device{origin = discovered} = D
                                  <- mnesia:match_object(mnesia:table_info(track_device, wild_pattern))],
                {Lost, Kept} = lists:partition(
                                 fun(#track_device{id = Id}) -> lists:member(Id, Claimed) end, Found),
                KeptIds = [Id || #track_device{id = Id} <- Kept],
                clear(track_place),
                %% Subjects added over chat survive, unless config now
                %% defines the same id, in which case config's row wins.
                [mnesia:delete({track_subject, Id})
                 || #track_subject{id = Id, origin = O}
                        <- mnesia:match_object(mnesia:table_info(track_subject, wild_pattern)),
                    O =/= chat],
                [mnesia:delete({track_device, Id})
                 || Id <- mnesia:all_keys(track_device), not lists:member(Id, KeptIds)],
                [mnesia:delete({track_ident, K})
                 || #track_ident{key = K, device = D}
                        <- mnesia:match_object(mnesia:table_info(track_ident, wild_pattern)),
                    not lists:member(D, KeptIds)],
                [mnesia:write(R) || R <- Subjects ++ Devices ++ Idents ++ Places],
                apply_owners(),
                {length(Kept), [Id || #track_device{id = Id} <- Lost]}
        end,
    case mnesia:transaction(F) of
        {atomic, {KeptN, Lost}} ->
            Owner = maps:from_list([{K, D} || #track_ident{key = K, device = D} <- Idents]),
            [begin
                 warn("discovered device ~s is now claimed by config as ~p",
                      [track:label(Id), maps:get(Id, Owner)]),
                 %% Carry the evidence across so the claiming device doesn't
                 %% sit at "unknown" until the source next reports.
                 is_pid(whereis(track_engine)) andalso track_engine:rekey(Id, maps:get(Id, Owner))
             end || Id <- Lost],
            #{subjects => length(Subjects), devices => length(Devices),
              identifiers => length(Idents), places => length(Places),
              discovered => KeptN};
        {aborted, R} ->
            warn("seeding failed: ~p", [R]),
            {error, R}
    end.

clear(Table) ->
    [mnesia:delete({Table, K}) || K <- mnesia:all_keys(Table)].

%% Inside a transaction: chat-set owners onto whatever devices now exist.
apply_owners() ->
    [case mnesia:read(track_device, Dev) of
         [D] -> mnesia:write(overridden(D, O));
         [] -> ok
     end || #track_owner{device = Dev} = O
                <- mnesia:match_object(mnesia:table_info(track_owner, wild_pattern))].

overridden(D, #track_owner{subject = S, kind = K, name = N}) ->
    D1 = case S of keep -> D; _ -> D#track_device{subject = S} end,
    D2 = case K of keep -> D1; _ -> D1#track_device{kind = K} end,
    case N of keep -> D2; _ -> D2#track_device{name = N} end.

%% Inside a transaction: merge Change into the device's chat override and
%% apply it to the device now.
override(D, By, Change) ->
    Old = case mnesia:read(track_owner, D#track_device.id) of
              [O] -> O;
              [] -> #track_owner{device = D#track_device.id}
          end,
    New = (Change(Old))#track_owner{by = By, at = erlang:system_time(second)},
    mnesia:write(New),
    mnesia:write(overridden(D, New)).

subject_rec(#{id := Id} = M) when is_atom(Id) ->
    {ok, #track_subject{id = Id,
                        kind = subject_kind(maps:get(kind, M, person)),
                        name = to_bin(maps:get(name, M, Id)),
                        telegram = opt_bin(maps:get(telegram, M, undefined)),
                        admin = maps:get(admin, M, false) =:= true}};
subject_rec(Bad) ->
    warn("ignoring subject without an atom id: ~p", [Bad]),
    error.

%% An identifier may only point at one device. The first device to claim it
%% wins and later claims are logged, since a silently shared MAC would merge
%% two devices' evidence.
devices_and_idents(Configs) ->
    {Devs, Ids, _Seen} =
        lists:foldl(
          fun(#{id := Id, subject := Subj} = M, {Ds, Is, Seen}) when is_atom(Id) ->
                  Kind = maps:get(kind, M, device),
                  D = #track_device{id = Id, subject = Subj, kind = Kind,
                                    name = to_bin(maps:get(name, M, Kind)),
                                    presence = presence_kind(maps:get(presence, M, beacon)),
                                    notify = maps:get(notify, M, []),
                                    capabilities = maps:get(capabilities, M, [])},
                  {NewIs, NewSeen} = lists:foldl(fun(Raw, Acc) -> ident(Id, Raw, Acc) end,
                                                 {Is, Seen}, maps:get(ids, M, [])),
                  {[D | Ds], NewIs, NewSeen};
             (Bad, Acc) ->
                  warn("ignoring device without atom id and subject: ~p", [Bad]),
                  Acc
          end, {[], [], #{}}, Configs),
    {lists:reverse(Devs), lists:reverse(Ids)}.

ident(Dev, Raw, {Is, Seen}) ->
    case track:validate_ident(Raw) of
        {ok, Key} ->
            case maps:find(Key, Seen) of
                {ok, Other} ->
                    warn("identifier ~p already belongs to ~p; ignored for ~p",
                         [Key, Other, Dev]),
                    {Is, Seen};
                error ->
                    {[#track_ident{key = Key, device = Dev} | Is], Seen#{Key => Dev}}
            end;
        {error, Why} ->
            warn("device ~p: bad identifier ~p (~p)", [Dev, Raw, Why]),
            {Is, Seen}
    end.

subject_kind(K) when K =:= person; K =:= pet; K =:= vehicle; K =:= place -> K;
subject_kind(K) ->
    warn("unknown subject kind ~p, treating as person", [K]),
    person.

presence_kind(sighting) -> sighting;
presence_kind(_) -> beacon.

zone_rec(#{id := Id} = Z) ->
    #track_place{id = Id, kind = zone, name = to_bin(maps:get(name, Z, Id)),
                 lat = maps:get(lat, Z, undefined), lon = maps:get(lon, Z, undefined),
                 radius_m = maps:get(radius_m, Z, 150)}.

%%--------------------------------------------------------------------
%% Discovery
%%--------------------------------------------------------------------

%% Create a device for an identifier nobody configured. The device's id is
%% the identifier itself, so it's stable across restarts and never an atom.
%% Hint carries what the source knows (ip, hostname). Returns {ok, DeviceId},
%% or {error, limit} once Max discovered devices exist.
discover(Ident, Hint, Max) ->
    Now = erlang:system_time(second),
    F = fun() ->
                case mnesia:read(track_ident, Ident) of
                    [#track_ident{device = D}] ->
                        {ok, D};
                    [] ->
                        case count_discovered() >= Max of
                            true ->
                                {error, limit};
                            false ->
                                Meta = Hint#{first_seen => Now},
                                mnesia:write(#track_device{id = Ident, subject = undefined,
                                                           kind = unknown,
                                                           name = auto_name(Ident, Meta),
                                                           origin = discovered, meta = Meta}),
                                mnesia:write(#track_ident{key = Ident, device = Ident}),
                                {ok, Ident}
                        end
                end
        end,
    case mnesia:transaction(F) of
        {atomic, Result} -> Result;
        {aborted, R} -> {error, R}
    end.

%% Refresh a discovered device's hints (its IP moved, a hostname appeared).
%% The name follows the hostname only while it is still the automatic one.
touch(#track_device{origin = discovered, id = Id, meta = Meta, name = Name} = D, Hint)
  when map_size(Hint) > 0 ->
    New = maps:merge(Meta, Hint),
    case New =:= Meta of
        true -> ok;
        false ->
            NewName = case Name =:= auto_name(Id, Meta) of
                          true -> auto_name(Id, New);
                          false -> Name
                      end,
            mnesia:dirty_write(D#track_device{meta = New, name = NewName})
    end;
touch(_, _) ->
    ok.

%% Remove a discovered device (a guest's phone, a mistake), with its owner,
%% name and current presence. Its history (stays) is kept. If the source still sees it, it will be discovered again -- turn
%% discovery off for that source, or claim it in config, to stop that.
forget(Id) ->
    F = fun() ->
                case mnesia:read(track_device, Id) of
                    [#track_device{origin = discovered}] ->
                        mnesia:delete({track_device, Id}),
                        mnesia:delete({track_owner, Id}),
                        mnesia:delete({track_presence, Id}),
                        [mnesia:delete({track_ident, K})
                         || #track_ident{key = K} <- mnesia:match_object(
                                                        #track_ident{key = '_', device = Id})],
                        ok;
                    [_] -> {error, configured_device};
                    [] -> {error, not_found}
                end
        end,
    %% Synced like the other chat writes: "forget X" is one now.
    durable(mnesia:transaction(F)).

discovered_count() ->
    length([x || #track_device{origin = discovered} <- devices()]).

count_discovered() ->
    mnesia:foldl(fun(#track_device{origin = discovered}, N) -> N + 1;
                    (_, N) -> N
                 end, 0, track_device).

%% Hostname's first label ("pixel-7" from "pixel-7.lan") if known, else the
%% identifier itself.
auto_name(Ident, Meta) ->
    case {maps:get(hostname, Meta, undefined), maps:get(bt_name, Meta, undefined)} of
        {H, _} when is_binary(H), H =/= <<>> -> hd(binary:split(H, <<".">>));
        {_, B} when is_binary(B), B =/= <<>> -> B;
        _ -> track:label(Ident)
    end.

%%--------------------------------------------------------------------
%% Ownership (set over chat; see track_chat)
%%--------------------------------------------------------------------

%% A new owner. Id is the lowercased name, a binary: chat input never makes
%% atoms. Returns {ok, Subject} | {error, {exists, Subject}}.
add_subject(Name, Kind, By) when is_binary(Name) ->
    Id = string:lowercase(Name),
    F = fun() ->
                case [S || #track_subject{id = I, name = N} = S
                               <- mnesia:match_object(mnesia:table_info(track_subject, wild_pattern)),
                           string:lowercase(track:label(I)) =:= Id
                               orelse string:lowercase(N) =:= Id] of
                    [S | _] ->
                        {error, {exists, S}};
                    [] ->
                        S = #track_subject{id = Id, kind = Kind, name = Name, origin = chat},
                        mnesia:write(S),
                        io:format("TRACK_STORE: ~s added ~p ~s~n", [By, Kind, Name]),
                        {ok, S}
                end
        end,
    durable(mnesia:transaction(F)).

%% Subject undefined: deliberately no owner. Stored as an override so a
%% reseed doesn't undo it, and written onto the device now.
set_owner(Device, Subject, By) ->
    F = fun() ->
                case mnesia:read(track_device, Device) of
                    [D] ->
                        Known = Subject =:= undefined
                            orelse mnesia:read(track_subject, Subject) =/= [],
                        case Known of
                            true ->
                                override(D, By, fun(O) -> O#track_owner{subject = Subject} end),
                                ok;
                            false ->
                                {error, unknown_subject}
                        end;
                    [] ->
                        {error, unknown_device}
                end
        end,
    durable(mnesia:transaction(F)).

%% Chat-added subjects only (config ones would come back on reseed). Their
%% devices are left with no owner. Returns {ok, DevicesUnowned}.
remove_subject(Id, By) ->
    F = fun() ->
                case mnesia:read(track_subject, Id) of
                    [#track_subject{origin = chat}] ->
                        mnesia:delete({track_subject, Id}),
                        %% Their devices' overrides lose the owner but keep
                        %% any kind chat gave them.
                        [mnesia:write(O#track_owner{subject = keep})
                         || O <- mnesia:match_object(#track_owner{subject = Id, _ = '_'})],
                        [mnesia:delete_object(L)
                         || L <- mnesia:match_object(#track_link{subject = Id, _ = '_'})],
                        Owned = mnesia:match_object(#track_device{subject = Id, _ = '_'}),
                        [mnesia:write(D#track_device{subject = undefined}) || D <- Owned],
                        io:format("TRACK_STORE: ~s removed subject ~p~n", [By, Id]),
                        {ok, length(Owned)};
                    [_] -> {error, configured_subject};
                    [] -> {error, not_found}
                end
        end,
    durable(mnesia:transaction(F)).

%% Kind: an atom from track_chat's fixed list (never built from input).
set_kind(Device, Kind, By) when is_atom(Kind) ->
    F = fun() ->
                case mnesia:read(track_device, Device) of
                    [D] -> override(D, By, fun(O) -> O#track_owner{kind = Kind} end), ok;
                    [] -> {error, unknown_device}
                end
        end,
    durable(mnesia:transaction(F)).

%% A display name from chat. It sticks: touch/2 only renames a device while
%% its name is still the automatic one (from the hostname).
set_name(Device, Name, By) when is_binary(Name) ->
    F = fun() ->
                case mnesia:read(track_device, Device) of
                    [D] -> override(D, By, fun(O) -> O#track_owner{name = Name} end), ok;
                    [] -> {error, unknown_device}
                end
        end,
    durable(mnesia:transaction(F)).

link_telegram(Username, Subject, _By) ->
    F = fun() ->
                case mnesia:read(track_subject, Subject) of
                    [_] ->
                        mnesia:write(#track_link{telegram = string:lowercase(Username),
                                                 subject = Subject,
                                                 at = erlang:system_time(second)});
                    [] ->
                        {error, unknown_subject}
                end
        end,
    durable(mnesia:transaction(F)).

owners() -> all(track_owner).

%% Chat edits are rare and typed by hand, so make them survive a power cut
%% or a killed VM: Mnesia otherwise leaves its log unsynced until it next
%% dumps it, and an abrupt exit loses everything since.
durable({atomic, R}) ->
    _ = mnesia:sync_log(),
    R;
durable({aborted, R}) ->
    {error, R}.

%%--------------------------------------------------------------------
%% Helpers
%%--------------------------------------------------------------------

one(Table, Key) ->
    case safe(fun() -> mnesia:dirty_read(Table, Key) end) of
        [R] -> R;
        _ -> undefined
    end.

all(Table) ->
    catch_list(fun() -> mnesia:dirty_match_object(Table, mnesia:table_info(Table, wild_pattern)) end).

catch_list(F) ->
    try F() of
        L when is_list(L) -> L;
        _ -> []
    catch
        _:_ -> []
    end.

stay_file_bytes() ->
    case safe(fun() -> mnesia:system_info(directory) end) of
        Dir when is_list(Dir) -> filelib:file_size(filename:join(Dir, "track_stay.DAT"));
        _ -> undefined
    end.

%% Mnesia may not be up (or a table not created) yet: a failure comes back
%% as {error, Reason}, which every caller treats as "not available".
safe(F) ->
    try F() catch _:Reason -> {error, Reason} end.

warn(Fmt, Args) ->
    io:format("TRACK_STORE: " ++ Fmt ++ "~n", Args).

opt_bin(undefined) -> undefined;
opt_bin(V) -> to_bin(V).

to_bin(B) when is_binary(B) -> B;
to_bin(A) when is_atom(A) -> atom_to_binary(A);
to_bin(L) when is_list(L) -> unicode:characters_to_binary(L).

close_stay(#track_presence{device = Dev, stay_start = S}, Now) when S =/= undefined ->
    case mnesia:read(track_stay, {Dev, S}, write) of
        [St] -> mnesia:write(St#track_stay{stop = Now});
        [] -> ok
    end;
close_stay(_, _Now) ->
    ok.
