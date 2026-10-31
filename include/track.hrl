%% Records for the tracking subsystem. See tracking-plan.md.
%%
%% Each record is also a Mnesia table of the same name (track_store creates
%% them), so adding a field means migrating the table -- mnesia:transform_table/3
%% -- not just recompiling.
%%
%% Timestamps are epoch seconds throughout, matching fact.hrl.

%% An owner of devices. Where a subject is, is read off its devices (see
%% track:subject_status/2); subjects also decide who may see what.
-record(track_subject, {
    id,                 %% config: atom(); added over chat: lowercased binary name
    kind,               %% person | pet | vehicle | place
    name,               %% binary(), for display
    telegram,           %% undefined | binary() Telegram username
    admin = false,      %% true: may see every device
    %% Appended after T1 (migrated automatically). Only ever append.
    origin = config     %% config | chat -- a reseed rewrites only config rows
}).

%% What chat has said about one device: its owner ("graviton belongs to
%% athene") and/or its kind ("graviton is a laptop"). Kept apart from
%% track_device because config devices are rewritten on every reseed; seed()
%% re-applies these afterwards, so chat beats config.
-record(track_owner, {
    device,             %% track_device id
    subject = keep,     %% track_subject id; undefined = deliberately unowned;
                        %% keep = chat never set an owner
    by,                 %% binary() Telegram username that last changed it
    at,                 %% epoch seconds
    %% Appended (migrated automatically). Only ever append.
    kind = keep,        %% device kind atom from chat, or keep
    name = keep         %% display name from chat ("call X Sony TV"), or keep
}).

%% "I am Wade": which subject a Telegram user is, for "graviton is mine".
%% Separate from track_subject.telegram so it also works for config subjects
%% (whose rows a reseed rewrites).
-record(track_link, {
    telegram,           %% lowercased binary username
    subject,            %% track_subject id
    at
}).

-record(track_device, {
    id,                 %% config: atom(); discovered: its identifier, e.g. {mac, B}
                        %% (never an atom -- the network mustn't grow the atom table)
    subject,            %% owning track_subject id; undefined = no owner yet
    kind,               %% phone | tile | tag | car | computer | ... (free-form atom)
    name,               %% binary(), for display; defaults to the kind
    presence = beacon,  %% beacon | sighting -- see track_infer
    notify = [],        %% subset of [arrive, leave]; used from phase T3
    capabilities = [],  %% reserved for device control
    %% Fields below were added after T1; track_store migrates older tables by
    %% appending these defaults. Only ever append.
    origin = config,    %% config | discovered
    meta = #{}          %% discovered only: ip, hostname, bt_name, first_seen
}).

%% Identifier -> device. One row per identifier, so a raw observation is
%% resolved with a single key lookup.
-record(track_ident, {
    key,                %% {mac, B} | {ip, B} | {ble, B} | {bt, B} | {owntracks, U, D} | {ha, B}
    device
}).

-record(track_place, {
    id,                 %% zone: atom(); room: {room, ESPresenseRoomId}
    kind,               %% zone | room
    name,               %% binary()
    lat, lon,           %% zone only
    radius_m            %% zone only
}).

%% Current inferred location of one device.
-record(track_presence, {
    device,
    macro = unknown,    %% home | away | {zone, binary()} | unknown
    room,               %% undefined | binary() ESPresense room id
    confidence = none,  %% high | low | none
    since,              %% when `macro' last changed
    room_since,         %% when `room' last changed
    last_seen,          %% newest evidence that says where the device is
    pending,            %% undefined | {Room, Count} -- room hysteresis
    evidence = [],      %% [atom()] the kinds of evidence behind `macro'
    stay_start          %% start time of the open stay, i.e. its key
}).

%% One interval in a device's history. `stop' is undefined while open.
-record(track_stay, {
    key,                %% {DeviceId, Start}
    device,
    place,              %% the `macro' value for this interval
    room,
    start,
    stop,
    activity,           %% reserved for activity inference
    evidence = []
}).
