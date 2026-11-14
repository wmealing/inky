-module(track_chat).

%% Ownership over Telegram, without the LLM:
%%
%%   athene is a person            (or pet, vehicle/car, place/house)
%%   graviton belongs to athene    / ... is owned by athene / athene owns ...
%%   7a:49:f6:07:fe:1b belongs to athene
%%   192.168.1.15 belongs to the house
%%   nbn belongs to nobody
%%   who owns graviton             / who does graviton belong to
%%   I am Wade                     links your Telegram user to an owner, then:
%%   graviton is mine              / ... belongs to me / I own graviton
%%   graviton is a laptop          sets the device's kind (fixed list below)
%%   graviton is my laptop         both
%%   call 48:5f:99:88:1c:7f Sony TV    gives a device a name (also "rename X to Y",
%%   android is called Sony TV         "X is called/named Y"); it replaces the
%%                                     automatic one from the hostname for good
%%   remove owner athene           (only owners added over chat)
%%   forget device graviton        removes a discovered device (also "forget X",
%%   /forget X, /devices forget X)  "remove/delete device X"); refused for
%%                                 config devices, and while it is online
%%                                 (the next scan would find it again) unless
%%                                 "... anyway"
%%   /owners
%%
%% Pattern-matched rather than left to the model: these write state, and
%% qwen2.5:7b drops or garbles tool calls often enough that a bad write is
%% likely. inky calls handle/2 before ollama_worker; `pass' means "not
%% ownership talk", and the message goes to the model as usual.
%%
%% An assignment only acts when the device or the owner is recognised, so
%% "my heart belongs to daddy" reaches the model untouched. Owners are never
%% created by an assignment -- a typo must not mint a new person -- only by
%% "X is a <kind>".

-include("track.hrl").

-export([handle/2, parse/1]).
%% Pure, for tests.
-export([forget_check/2]).

%% Words chat may give as a device's kind, and the atom each stands for.
%% Fixed so chat never creates atoms.
-define(DEVICE_KINDS,
        [{<<"phone">>, phone}, {<<"mobile">>, phone}, {<<"iphone">>, phone},
         {<<"android">>, phone}, {<<"smartphone">>, phone},
         {<<"laptop">>, laptop}, {<<"notebook">>, laptop}, {<<"macbook">>, laptop},
         {<<"computer">>, computer}, {<<"pc">>, computer}, {<<"desktop">>, computer},
         {<<"server">>, server}, {<<"nas">>, nas},
         {<<"tablet">>, tablet}, {<<"ipad">>, tablet},
         {<<"watch">>, watch}, {<<"smartwatch">>, watch},
         {<<"tv">>, tv}, {<<"television">>, tv}, {<<"chromecast">>, tv},
         {<<"console">>, console}, {<<"xbox">>, console}, {<<"playstation">>, console},
         {<<"router">>, router}, {<<"modem">>, router}, {<<"switch">>, switch},
         {<<"printer">>, printer}, {<<"speaker">>, speaker}, {<<"camera">>, camera},
         {<<"doorbell">>, doorbell}, {<<"thermostat">>, thermostat},
         {<<"plug">>, plug}, {<<"light">>, light}, {<<"bulb">>, light}, {<<"hub">>, hub},
         {<<"tag">>, tag}, {<<"tile">>, tile}, {<<"tracker">>, tag}]).

%% Subject kinds: "X is a person" is never a device kind.
-define(SUBJECT_WORDS, [<<"person">>, <<"pet">>, <<"vehicle">>, <<"car">>, <<"place">>,
                        <<"house">>, <<"location">>]).

%% Never names: "what is a person?", "he is a person".
-define(NOT_NAMES, [<<"what">>, <<"who">>, <<"which">>, <<"he">>, <<"she">>, <<"it">>,
                    <<"this">>, <<"that">>, <<"there">>, <<"i">>, <<"you">>, <<"they">>,
                    <<"everyone">>, <<"someone">>, <<"nobody">>]).

-type parsed() :: {own, Device :: binary(), Owner :: binary()}
                | {disown, Device :: binary()}
                | {new_subject, Name :: binary(), track_subject_kind()}
                | {remove_subject, Name :: binary()}
                | {who_owns, Device :: binary()}
                | {mine, Device :: binary(), atom() | undefined}
                | {i_am, Name :: binary()}
                | {device_kind, Device :: binary(), atom()}
                | {unknown_kind, Device :: binary(), Word :: binary()}
                | {rename, Device :: binary(), Name :: binary(), #{explicit := boolean()}}
                | {forget, Device :: binary(), #{explicit := boolean(), anyway := boolean()}}
                | owners
                | none.
-type track_subject_kind() :: person | pet | vehicle | place.

-spec handle(binary(), binary()) -> {reply, binary()} | pass.
handle(Text, Username) ->
    case track_store:available() of
        false -> pass;
        true ->
            %% Runs inside inky's gen_server: a bug here must cost one
            %% message, not the bot.
            try act(parse(Text), Username)
            catch C:R:St ->
                    io:format("TRACK_CHAT: ~p:~p on ~p~n  ~p~n", [C, R, Text, St]),
                    pass
            end
    end.

%%--------------------------------------------------------------------
%% Parsing (pure)
%%--------------------------------------------------------------------

-spec parse(binary()) -> parsed().
parse(Text) ->
    T = string:trim(string:trim(Text), trailing, ".!?"),
    %% Questions before assignments: "who owns X" must not read as an
    %% owner called "who".
    %% Subject kinds ("is a person") before device kinds ("is a laptop").
    first_match(T, [fun owners/1, fun who_owns/1, fun remove_subject/1, fun forget/1, fun rename/1,
                    fun new_subject/1, fun is_mine/1, fun i_own/1, fun device_kind/1, fun i_am/1,
                    fun owned_by/1, fun belongs/1, fun owns/1]).

first_match(_T, []) -> none;
first_match(T, [F | Rest]) ->
    case F(T) of
        none -> first_match(T, Rest);
        Found -> Found
    end.

owners(T) ->
    case re(T, "^/owners(@\\S+)?$") of
        {match, _} -> owners;
        nomatch -> none
    end.

who_owns(T) ->
    case re(T, "^who\\s+owns\\s+(.+)$") of
        {match, [D]} -> {who_owns, name(D)};
        nomatch ->
            case re(T, "^(?:who|whose)\\s+(?:does|do|is)\\s+(.+?)\\s+belong\\s+to$") of
                {match, [D]} -> {who_owns, name(D)};
                nomatch -> none
            end
    end.

remove_subject(T) ->
    case re(T, "^(?:remove|forget|delete)\\s+owner\\s+(.+)$") of
        {match, [N]} -> {remove_subject, name(N)};
        nomatch -> none
    end.

%% "forget device X", "/forget X", "/devices forget X", "remove/delete device X"
%% say a device is meant (explicit: an unknown name gets an answer); bare
%% "forget X" / "remove X" act only on a device known by exactly that name,
%% so "forget it" or "delete learning.md" pass on. A trailing "anyway"
%% forgets one that is online.
forget(T) ->
    {T1, Anyway} = case re(T, "^(.+?)\\s+anyway$") of
                       {match, [Rest]} -> {Rest, true};
                       nomatch -> {T, false}
                   end,
    Explicit = ["^/forget(?:@\\S+)?\\s+(.+)$",
                "^/devices(?:@\\S+)?\\s+(?:forget|remove|delete)\\s+(.+)$",
                "^(?:forget|remove|delete)\\s+(?:the\\s+)?device\\s+(.+)$"],
    case [D || P <- Explicit, {match, [D]} <- [re(T1, P)]] of
        [D | _] -> {forget, name(D), #{explicit => true, anyway => Anyway}};
        [] ->
            case re(T1, "^(?:forget|remove|delete)\\s+(.+)$") of
                {match, [D]} -> {forget, name(D), #{explicit => false, anyway => Anyway}};
                nomatch -> none
            end
    end.

new_subject(T) ->
    case re(T, "^(.+?)\\s+is\\s+an?\\s+(person|pet|vehicle|car|place|house|location)$") of
        {match, [Name0, Kind]} ->
            Name = name(Name0),
            case lists:member(string:lowercase(Name), ?NOT_NAMES) of
                true -> none;
                false -> {new_subject, Name, kind(string:lowercase(Kind))}
            end;
        nomatch -> none
    end.

is_mine(T) ->
    case re(T, "^(.+?)\\s+(?:is|are)\\s+mine$") of
        {match, [D]} -> {mine, name(D), undefined};
        nomatch -> none
    end.

%% "graviton is a laptop", "graviton is my laptop". The word must be in
%% ?DEVICE_KINDS; anything else is reported only if the device is real.
device_kind(T) ->
    case re(T, "^(.+?)\\s+(?:is|are)\\s+(an?|my)\\s+([a-z-]+)$") of
        {match, [D, Article, Word]} ->
            Dev = name(D),
            Ignore = lists:member(string:lowercase(Dev), ?NOT_NAMES)
                orelse lists:member(string:lowercase(Word), ?SUBJECT_WORDS),
            case {device_kind_atom(string:lowercase(Word)), string:lowercase(Article)} of
                _ when Ignore -> none;
                {error, _} -> {unknown_kind, Dev, Word};
                {{ok, K}, <<"my">>} -> {mine, Dev, K};
                {{ok, K}, _} -> {device_kind, Dev, K}
            end;
        nomatch -> none
    end.

device_kind_atom(W) ->
    case lists:keyfind(W, 1, ?DEVICE_KINDS) of
        {_, K} -> {ok, K};
        false -> error
    end.

%% "rename X to Y", "X is called Y", "call X Y" (X one word: a MAC, IP or
%% single-word name) or "call X "Y"" (quoted). Acted on only if X is a known
%% device, so "my dog is called Rex" still reaches the model. "rename X to
%% Y" is explicit: X may be part of a name (one cut short in /devices); the
%% others need the whole name, so "call me later" doesn't rename "Home Hub".
rename(T) ->
    Patterns = [{"^rename\\s+(.+?)\\s+(?:to|as)\\s+(.+)$", true},
                {"^(.+?)\\s+is\\s+(?:now\\s+)?(?:called|named)\\s+(.+)$", false},
                {"^(?:call|name)\\s+(.+?)\\s+[\"\x{201C}](.+)[\"\x{201D}]$", false},
                {"^(?:call|name)\\s+(\\S+)\\s+(.+)$", false}],
    case [{M, E} || {P, E} <- Patterns, {match, M} <- [re(T, P)]] of
        [{[Dev, New], Explicit} | _] ->
            Name = string:trim(New, both, " \"\x{201C}\x{201D}'"),
            case Name =/= <<>> andalso string:length(Name) =< 40 of
                true -> {rename, name(Dev), Name, #{explicit => Explicit}};
                false -> none
            end;
        [] -> none
    end.

i_own(T) ->
    case re(T, "^i\\s+own\\s+(.+)$") of
        {match, [D]} -> {mine, name(D), undefined};
        nomatch -> none
    end.

i_am(T) ->
    case re(T, "^(?:i\\s+am|i'm|im)\\s+(.+)$") of
        {match, [N]} -> {i_am, name(N)};
        nomatch -> none
    end.

owned_by(T) -> assignment(re(T, "^(.+?)\\s+(?:is|are)\\s+owned\\s+by\\s+(.+)$"), device_first).
belongs(T) -> assignment(re(T, "^(.+?)\\s+belongs?\\s+to\\s+(.+)$"), device_first).
owns(T) -> assignment(re(T, "^(.+?)\\s+owns\\s+(.+)$"), owner_first).

assignment(nomatch, _) -> none;
assignment({match, [A, B]}, Order) ->
    {Dev, Owner} = case Order of
                       device_first -> {name(A), name(B)};
                       owner_first -> {name(B), name(A)}
                   end,
    case string:lowercase(Owner) of
        O when O =:= <<"nobody">>; O =:= <<"no one">>; O =:= <<"noone">>; O =:= <<"no-one">> ->
            {disown, Dev};
        O when O =:= <<"me">>; O =:= <<"myself">>; O =:= <<"i">> ->
            {mine, Dev, undefined};
        _ ->
            {own, Dev, Owner}
    end.

re(T, Pattern) ->
    re:run(T, Pattern, [caseless, unicode, {capture, all_but_first, binary}]).

%% "the house" -> "house". Case is kept: a new subject's name is displayed.
name(B) ->
    S = string:trim(B),
    case re:run(S, "^the\\s+(.+)$", [caseless, unicode, {capture, all_but_first, binary}]) of
        {match, [Rest]} -> Rest;
        nomatch -> S
    end.

kind(<<"person">>) -> person;
kind(<<"pet">>) -> pet;
kind(<<"vehicle">>) -> vehicle;
kind(<<"car">>) -> vehicle;
kind(<<"place">>) -> place;
kind(<<"house">>) -> place;
kind(<<"location">>) -> place.

%%--------------------------------------------------------------------
%% Acting
%%--------------------------------------------------------------------

act(none, _User) ->
    pass;
act(owners, _User) ->
    {reply, owners_text()};
act({who_owns, DevName}, _User) ->
    case find_device(DevName) of
        {ok, #track_device{subject = undefined} = D} ->
            reply([dev_text(D), " has no owner."]);
        {ok, #track_device{subject = Sid} = D} ->
            case track_store:subject(Sid) of
                undefined -> reply([dev_text(D), " belongs to ", track:label(Sid), "."]);
                S -> reply([dev_text(D), " belongs to ", subject_text(S), "."])
            end;
        not_found -> pass;
        Other -> device_problem(Other, DevName)
    end;
act({device_kind, DevName, Kind}, User) ->
    case find_device(DevName) of
        {ok, D} ->
            ok = track_store:set_kind(D#track_device.id, Kind, User),
            reply([dev_text(D), " is now marked as a ", atom_to_list(Kind), "."]);
        not_found -> pass;
        Other -> device_problem(Other, DevName)
    end;
act({forget, DevName, #{explicit := Explicit, anyway := Anyway}}, _User) ->
    case known_device(DevName, Explicit) of
        {ok, #track_device{id = Id} = D} ->
            case forget_check(D, track_store:presence(Id)) of
                configured ->
                    reply([dev_text(D), " comes from the config file, so it can only be removed there "
                           "(then restart the bot)."]);
                online when not Anyway ->
                    reply([dev_text(D), " is online right now, so the next scan would add it straight "
                           "back. Forget it once it's gone, or say \"forget ", DevName, " anyway\"."]);
                _ ->
                    ok = track_store:forget(Id),
                    reply(["Forgot ", dev_text(D), ". Its history is kept",
                           case Anyway of
                               true -> "; if it's still around, it will be found again.";
                               false -> "."
                           end])
            end;
        not_found when Explicit ->
            reply(["I don't know a device called \"", DevName, "\". /devices lists them."]);
        not_found -> pass;
        Other -> device_problem(Other, DevName)
    end;
act({rename, DevName, Name, #{explicit := Explicit}}, User) ->
    Found = case Explicit of
                true -> find_device(DevName);
                false -> exact_device(DevName)
            end,
    case Found of
        {ok, D} ->
            ok = track_store:set_name(D#track_device.id, Name, User),
            reply([dev_text(D), " is now called ", Name, "."]);
        not_found when Explicit -> device_problem(not_found, DevName);
        not_found -> pass;
        Other -> device_problem(Other, DevName)
    end;
act({unknown_kind, DevName, Word}, _User) ->
    case find_device(DevName) of
        {ok, D} ->
            reply(["I don't know the device kind \"", Word, "\" (for ", dev_text(D), "). Kinds: ",
                   lists:join(", ", lists:usort([atom_to_list(K) || {_, K} <- ?DEVICE_KINDS])),
                   "."]);
        _ -> pass
    end;
act({i_am, Name}, User) ->
    case find_subject(Name) of
        {ok, S} ->
            ok = track_store:link_telegram(User, S#track_subject.id, User),
            reply(["Got it: you (", User, ") are ", subject_text(S),
                   ". \"<device> is mine\" now assigns to ", S#track_subject.name, "."]);
        not_found ->
            pass
    end;
act({mine, DevName, Kind}, User) ->
    case {find_device(DevName), track_store:subject_by_telegram(User)} of
        {not_found, _} ->
            pass;
        {{ok, _}, undefined} ->
            reply(["I don't know which owner you are. Say \"I am <name>\" first",
                   case track_store:subjects() of
                       [] -> ", after adding yourself with \"<name> is a person\".";
                       _ -> ["." | known_owners()]
                   end]);
        {{ok, D}, S} ->
            case Kind of
                undefined -> ok;
                _ -> ok = track_store:set_kind(D#track_device.id, Kind, User)
            end,
            KindText = case Kind of
                           undefined -> "";
                           _ -> [" (a ", atom_to_list(Kind), ")"]
                       end,
            case D#track_device.subject =:= S#track_subject.id of
                true ->
                    reply([dev_text(D), KindText, " already belongs to ", subject_text(S), "."]);
                false ->
                    ok = track_store:set_owner(D#track_device.id, S#track_subject.id, User),
                    reply([dev_text(D), KindText, " now belongs to ", subject_text(S), "."])
            end;
        {Problem, _} ->
            device_problem(Problem, DevName)
    end;
act({remove_subject, Name}, User) ->
    case find_subject(Name) of
        {ok, #track_subject{origin = chat} = S} ->
            {ok, N} = track_store:remove_subject(S#track_subject.id, User),
            reply(["Removed ", subject_text(S),
                   case N of
                       0 -> ".";
                       _ -> io_lib:format("; its ~p device(s) now have no owner.", [N])
                   end]);
        {ok, S} ->
            reply([subject_text(S), " comes from the config file, so it can only be removed there."]);
        not_found ->
            reply(["I don't know an owner called \"", Name, "\".", known_owners()])
    end;
act({new_subject, Name, Kind}, User) ->
    case track_store:add_subject(Name, Kind, User) of
        {ok, _} ->
            reply(["Added ", Name, " (", atom_to_list(Kind), "). Now assign devices, e.g. \"",
                   example_device(), " belongs to ", Name, "\"."]);
        {error, {exists, #track_subject{name = N, kind = K}}} ->
            reply([N, " is already known (", atom_to_list(K), ")."]);
        {error, R} ->
            reply(io_lib:format("Couldn't add ~ts: ~p", [Name, R]))
    end;
act({disown, DevName}, User) ->
    case find_device(DevName) of
        {ok, D} ->
            ok = track_store:set_owner(D#track_device.id, undefined, User),
            reply([dev_text(D), " now has no owner."]);
        Other ->
            device_problem(Other, DevName)
    end;
act({own, DevName, OwnerName}, User) ->
    case {find_device(DevName), find_subject(OwnerName)} of
        {not_found, not_found} ->
            pass;
        {{ok, D}, {ok, S}} ->
            assign(D, S, User);
        {{ok, _}, not_found} ->
            reply(["I don't know an owner called \"", OwnerName, "\". Add one first, e.g. \"",
                   OwnerName, " is a person\" (or pet, vehicle, place).", known_owners()]);
        {Problem, _} ->
            device_problem(Problem, DevName)
    end.

assign(#track_device{subject = Id} = D, #track_subject{id = Id} = S, _User) ->
    reply([dev_text(D), " already belongs to ", subject_text(S), "."]);
assign(D, S, User) ->
    case track_store:set_owner(D#track_device.id, S#track_subject.id, User) of
        ok -> reply([dev_text(D), " now belongs to ", subject_text(S), "."]);
        {error, R} -> reply(io_lib:format("Couldn't change the owner: ~p", [R]))
    end.

device_problem({ambiguous, Ds}, Name) ->
    reply(["\"", Name, "\" matches more than one device:",
           [["\n- ", dev_text(D)] || D <- lists:sublist(Ds, 10)],
           "\nUse its MAC address or IP instead."]);
device_problem(not_found, Name) ->
    reply(["I can't find a device called \"", Name, "\". Use its MAC address, IP, or a name "
           "from \"who's home?\"."]).

reply(IoData) -> {reply, unicode:characters_to_binary(IoData)}.

%%--------------------------------------------------------------------
%% Finding devices and owners
%%--------------------------------------------------------------------

%% {ok, Device} | {ambiguous, [Device]} | not_found. A MAC nobody has seen
%% yet gets a device now, so a phone can be assigned before it next joins.
%% Only an exact match -- MAC, IP, or a device's whole name or hostname --
%% for renames: "call me later" must not rename a device whose name merely
%% contains "me".
exact_device(Name) ->
    case find_device(Name) of
        {ok, D} = Found ->
            Exact = mac(Name) =/= error
                orelse element(1, inet:parse_ipv4strict_address(binary_to_list(Name))) =:= ok
                orelse lists:member(string:lowercase(Name), device_names(D)),
            case Exact of
                true -> Found;
                false -> not_found
            end;
        Other ->
            Other
    end.

%% A device by MAC, IP or exact name, never discovering one: for forgetting,
%% where taking on a new device to remove it would be absurd.
%% Explicit ("forget device X") takes part of a name, as find_device does;
%% a bare "forget X" only a whole name.
known_device(Name, Explicit) ->
    case mac(Name) of
        {ok, Mac} ->
            case {track_store:device_for({mac, Mac}), track_store:device_for({bt, Mac})} of
                {{ok, Id}, _} -> {ok, track_store:device(Id)};
                {error, {ok, Id}} -> {ok, track_store:device(Id)};
                {error, error} -> not_found
            end;
        error ->
            case inet:parse_ipv4strict_address(binary_to_list(Name)) of
                {ok, _} -> by_ip(Name);
                {error, _} when Explicit ->
                    by_name(Name);
                {error, _} ->
                    W = string:lowercase(Name),
                    one([D || D <- track_store:devices(), lists:member(W, device_names(D))])
            end
    end.

%% Whether a device may be forgotten: configured | online | ok. Pure.
-spec forget_check(#track_device{}, #track_presence{} | undefined) -> configured | online | ok.
forget_check(#track_device{origin = Origin}, _P) when Origin =/= discovered -> configured;
forget_check(_D, #track_presence{macro = home, confidence = high}) -> online;
forget_check(_D, _P) -> ok.

%% A MAC is looked up as a Wi-Fi then a Bluetooth address. One nobody knows
%% yet is taken on as a device: a Bluetooth one if the last Bluetooth scan
%% heard it (anything /bluetooth lists can be named), else a Wi-Fi one.
find_device(Name) ->
    case mac(Name) of
        {ok, Mac} ->
            case {track_store:device_for({mac, Mac}), track_store:device_for({bt, Mac})} of
                {{ok, Id}, _} -> {ok, track_store:device(Id)};
                {error, {ok, Id}} -> {ok, track_store:device(Id)};
                {error, error} ->
                    Max = maps:get(max_devices, track:discovery()),
                    case track_store:discover(mac_ident(Mac), #{}, Max) of
                        {ok, Id} -> {ok, track_store:device(Id)};
                        {error, _} -> not_found
                    end
            end;
        error ->
            case inet:parse_ipv4strict_address(binary_to_list(Name)) of
                {ok, _} -> by_ip(Name);
                {error, _} -> by_name(Name)
            end
    end.

mac_ident(Mac) ->
    case track_bt:last_scan() of
        {ok, _At, Rows} ->
            case lists:any(fun(#{mac := M}) -> M =:= Mac end, Rows) of
                true -> {bt, Mac};
                false -> {mac, Mac}
            end;
        {error, _} ->
            {mac, Mac}
    end.

mac(Name) ->
    case re:run(Name, "^[0-9a-f]{1,2}([:-][0-9a-f]{1,2}){5}$", [caseless]) of
        {match, _} -> {ok, track_lan:norm_mac(binary_to_list(binary:replace(Name, <<"-">>, <<":">>, [global])))};
        nomatch -> error
    end.

by_ip(Ip) ->
    case track_store:device_for({ip, Ip}) of
        {ok, Id} -> {ok, track_store:device(Id)};
        error -> one([D || #track_device{meta = M} = D <- track_store:devices(),
                           maps:get(ip, M, undefined) =:= Ip])
    end.

%% The devices matching best (track:name_match/2) against the name,
%% hostname, hostname's first label or id: an exact name wins over part of
%% one, part of one over words in any order.
%% Only that best tier counts, so "tv" finds the device called TV even when
%% "Sony TV" exists too.
by_name(W) ->
    one(best_named(W, track_store:devices())).

best_named(W, Devices) ->
    Ranked = [{track:name_match(W, device_names(D)), D} || D <- Devices],
    case [R || R <- [exact, part, words], lists:keymember(R, 1, Ranked)] of
        [Best | _] -> [D || {R, D} <- Ranked, R =:= Best];
        [] -> []
    end.

device_names(#track_device{id = Id, name = N, meta = M}) ->
    Host = case maps:get(hostname, M, undefined) of
               H when is_binary(H) -> [H, hd(binary:split(H, <<".">>))];
               _ -> []
           end,
    [string:lowercase(X) || X <- [N, track:label(Id) | Host], is_binary(X)].

one([]) -> not_found;
one([D]) -> {ok, D};
one(Ds) -> {ambiguous, Ds}.

find_subject(Name) ->
    W = string:lowercase(Name),
    case [S || #track_subject{id = Id, name = N} = S <- track_store:subjects(),
               lists:member(W, [string:lowercase(track:label(Id)), string:lowercase(N),
                                binary:replace(string:lowercase(track:label(Id)),
                                               <<"_">>, <<" ">>, [global])])] of
        [S | _] -> {ok, S};
        [] -> not_found
    end.

%%--------------------------------------------------------------------
%% Text
%%--------------------------------------------------------------------

dev_text(#track_device{id = Id, name = N, meta = M}) ->
    Extra = [X || X <- [track:label(Id), maps:get(ip, M, undefined)], X =/= undefined, X =/= N],
    case Extra of
        [] -> N;
        _ -> [N, " (", lists:join(", ", Extra), ")"]
    end.

subject_text(#track_subject{name = N, kind = K}) -> [N, " (", atom_to_list(K), ")"].

known_owners() ->
    case track_store:subjects() of
        [] -> "";
        Ss -> ["\nKnown owners: ", lists:join(", ", [N || #track_subject{name = N} <- Ss]), "."]
    end.

example_device() ->
    case [N || #track_device{subject = undefined, name = N} <- track_store:devices()] of
        [N | _] -> N;
        [] -> "aa:bb:cc:dd:ee:ff"
    end.

owners_text() ->
    Devices = track_store:devices(),
    Lines = [[subject_text(S), ": ",
              case [N || #track_device{subject = Sid, name = N} <- Devices, Sid =:= Id] of
                  [] -> "no devices";
                  Ns -> lists:join(", ", Ns)
              end]
             || #track_subject{id = Id} = S <- track_store:subjects()],
    Unowned = length([x || #track_device{subject = undefined} <- Devices]),
    unicode:characters_to_binary(
      [case Lines of
           [] -> "No owners yet. Add one with \"Wade is a person\" (or pet, vehicle, place).";
           _ -> ["Owners:\n", lists:join("\n", [["- " | L] || L <- Lines])]
       end,
       io_lib:format("~n~p device(s) with no owner. Assign with \"<device> belongs to <owner>\".",
                     [Unowned])]).
