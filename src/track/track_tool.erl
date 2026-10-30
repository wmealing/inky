-module(track_tool).

%% `where_is': answers "who's home?", "where's the dog's tag?".
%%
%% With no name it summarises by owner: each person, pet or vehicle is placed
%% by its devices (track:subject_status/1), always listing the devices behind
%% the answer -- a phone on the charger is not its owner, and the reader
%% should be able to see that's what "home" rests on. Places (the house)
%% just count devices online. With a name it lists the matching devices in
%% detail. Ownership is set over chat; see track_chat.
%%
%% Access: an admin subject sees every device, anyone else only their own.
%% inky_tool:dispatch/1 isn't told who is asking yet, so dispatch/1 uses the
%% admin view. That is correct today because validate:for/1 lets only the
%% admin talk to the bot at all; when a second user is allowed in, the asker
%% must be plumbed through to visible/1 before they are. See tracking-plan.md.

-behaviour(inky_tool).

-include("track.hrl").

-export([name/0, schema/0, matches/1, interpret/0, dispatch/1]).
-export([render/2]).

name() -> <<"where_is">>.

interpret() -> true.

matches(Content) ->
    Phrases = [<<"where is">>, <<"where's">>, <<"wheres">>, <<"where are">>,
               <<"who's home">>, <<"who is home">>, <<"whos home">>,
               <<"what's home">>, <<"what is home">>, <<"anyone home">>,
               <<"anybody home">>, <<"is home">>, <<"at home">>, <<"home?">>,
               <<"which room">>, <<"what room">>, <<"left home">>,
               <<"get home">>, <<"got home">>, <<"not home">>, <<"not at home">>,
               <<"who's out">>, <<"who is out">>, <<"who's away">>, <<"who is away">>,
               <<"who's here">>, <<"who is here">>, <<"anyone here">>, <<"everyone home">>],
    lists:any(fun(P) -> binary:match(Content, P) =/= nomatch end, Phrases ++ names())
        %% "home ?", "home ." -- people type a space before the mark.
        orelse re:run(Content, "\\bhome\\s*[?.!]") =/= nomatch.

%% Subject and device names, and room names, so "is the dog's tag in the
%% lounge" offers the tool without any of the phrases above.
names() ->
    Subjects = lists:flatmap(fun(#track_subject{id = Id, name = N}) -> [low(Id), low(N)] end,
                             track_store:subjects()),
    Devices = lists:flatmap(fun(#track_device{id = Id, name = N}) -> [low(Id), low(N)] end,
                            track_store:devices()),
    Rooms = lists:flatmap(fun({R, N}) -> [low(R), low(N)] end,
                          maps:to_list(track_store:rooms())),
    [N || N <- lists:usort(Subjects ++ Devices ++ Rooms), byte_size(N) >= 3].

schema() ->
    #{<<"type">> => <<"function">>,
      <<"function">> =>
          #{<<"name">> => name(),
            <<"description">> =>
                <<"Where tracked devices are right now: home or away, and which "
                  "room when known. Devices are grouped by who owns them "
                  "(people, pets, vehicles). This reports where the DEVICE is, "
                  "which is not necessarily where its owner is.">>,
            <<"parameters">> =>
                #{<<"type">> => <<"object">>,
                  <<"properties">> =>
                      #{<<"name">> =>
                            #{<<"type">> => <<"string">>,
                              <<"description">> =>
                                  <<"The name of one specific person, pet, vehicle "
                                    "or device. Leave this out for general questions "
                                    "like \"who's home?\" or \"what devices are "
                                    "there?\".">>}}}}}.

%% Already laid out as a list, with MACs and IPs a small model would
%% mangle or drop when paraphrasing, so it goes to the chat as written.
dispatch(Args) ->
    Wanted = first_value(Args, [<<"name">>, <<"subject">>, <<"device">>, <<"who">>]),
    {formatted, render(all, Wanted)}.

%% Asker: `all' (admin view) or a #track_subject{}. Wanted: undefined or a
%% name/id to narrow to.
render(Asker, Wanted) ->
    case track_store:available() of
        false ->
            <<"Device tracking is not available right now.">>;
        true ->
            Now = erlang:system_time(second),
            Rooms = track_store:rooms(),
            Subjects = track_store:subjects(),
            Visible = visible(Asker, track_store:devices()),
            %% Small models fill the optional name with words like "people"
            %% or "everyone" for "who's home?". A name that matches nothing
            %% is therefore answered with everything, saying so, rather than
            %% with a bare "nothing called that" the model reads as "no
            %% devices at all".
            {Note, Devices} = case narrow(Visible, Subjects, Wanted) of
                                  [] when Wanted =/= undefined ->
                                      {["Nothing tracked is called \"", Wanted,
                                        "\", so here is everything.\n"], Visible};
                                  Found ->
                                      {"", Found}
                              end,
            case Devices of
                [] ->
                    <<"No devices are being tracked yet.">>;
                _ when Wanted =:= undefined, Subjects =/= [] ->
                    iolist_to_binary(summary(Subjects, Devices, Now));
                _ ->
                    Groups = group(Devices, Subjects),
                    Hint = case Subjects of
                               [] -> "\nNo owners set up yet: say \"Wade is a person\", "
                                     "then \"<device> belongs to Wade\".";
                               _ -> ""
                           end,
                    iolist_to_binary(
                      [Note,
                       "Device locations (where each device is - not necessarily "
                       "where its owner is):\n",
                       lists:join("\n", [group_text(S, Ds, Rooms, Now) || {S, Ds} <- Groups]),
                       Hint])
            end
    end.

%%--------------------------------------------------------------------
%% Summary by owner
%%--------------------------------------------------------------------

summary(Subjects, Devices, Now) ->
    Order = fun(#track_subject{kind = K}) ->
                    case K of person -> 1; pet -> 2; vehicle -> 3; place -> 4; _ -> 5 end
            end,
    Sorted = lists:sort(fun(A, B) -> {Order(A), A#track_subject.name} =< {Order(B), B#track_subject.name} end,
                        Subjects),
    Lines = [subject_line(S, [{D, track_store:presence(D#track_device.id)}
                              || #track_device{subject = Sid} = D <- Devices,
                                 Sid =:= S#track_subject.id], Now)
             || S <- Sorted],
    ["Who's home (worked out from the devices each owner has):\n",
     lists:join("\n", Lines),
     unowned_line([{D, track_store:presence(D#track_device.id)}
                   || #track_device{subject = undefined} = D <- Devices])].

subject_line(#track_subject{name = N, kind = place}, DevPs, _Now) ->
    Online = [D || {D, P} <- DevPs, present(P)],
    ["- ", N, " (place): ",
     case DevPs of
         [] -> "no devices assigned";
         _ -> [integer_to_list(length(Online)), " of ", integer_to_list(length(DevPs)),
               " devices online", names(Online, " - ")]
     end];
subject_line(#track_subject{name = N, kind = K}, DevPs, Now) ->
    Label = case K of person -> [N]; _ -> [N, " (", atom_to_list(K), ")"] end,
    ["- ", Label, ": " | status_text(DevPs, Now)].

status_text([], _Now) ->
    ["no devices assigned"];
status_text(DevPs, Now) ->
    case track:subject_status(DevPs) of
        {home, Ds, _} -> ["home", names(Ds, " - ")];
        {probably_home, Ds, Last} ->
            ["probably home", names(Ds, " - "), ", no fresh sighting since ", ago(Now, Last)];
        {{zone, Z}, Ds, _} -> ["at ", Z, names(Ds, " - ")];
        {away, Ds, _} -> ["away", names(Ds, " - ")];
        {unknown, _, Last} ->
            ["not seen for ", inky_fmt:duration(Now - Last), names([D || {D, _} <- DevPs], " - ")];
        {unseen, _, _} ->
            ["none of their devices seen yet", names([D || {D, _} <- DevPs], " - ")]
    end.

unowned_line([]) ->
    "";
unowned_line(DevPs) ->
    Online = [D || {D, P} <- DevPs, present(P)],
    Rest = length(DevPs) - length(Online),
    ["\nNo owner yet, online now:", names(Online, " "),
     case Rest of 0 -> ""; _ -> io_lib:format(" (+~p not seen now)", [Rest]) end,
     "\nAssign one with \"<device> belongs to <owner>\"."].

names([], _Sep) -> "";
names(Ds, Sep) -> [Sep, lists:join(", ", [[Name, kind_text(D)] || #track_device{name = Name} = D <- Ds])].

%% " (laptop)", unless the kind is unknown or the name already says it.
kind_text(#track_device{kind = K, name = N}) when is_atom(K), K =/= unknown, K =/= device,
                                                  K =/= undefined ->
    case string:lowercase(N) =:= atom_to_binary(K) of
        true -> "";
        false -> [" (", atom_to_list(K), ")"]
    end;
kind_text(_) -> "".

visible(all, Devices) ->
    Devices;
visible(#track_subject{admin = true}, Devices) ->
    Devices;
visible(#track_subject{id = Id}, Devices) ->
    [D || #track_device{subject = S} = D <- Devices, S =:= Id];
visible(_, _Devices) ->
    [].

narrow(Devices, _Subjects, undefined) ->
    Devices;
narrow(Devices, Subjects, Wanted) ->
    W = low(Wanted),
    Owners = [Id || #track_subject{id = Id, name = N} <- Subjects,
                    hit(W, Id) orelse hit(W, N)],
    [D || #track_device{id = Id, name = N, subject = S} = D <- Devices,
          lists:member(S, Owners) orelse hit(W, Id) orelse hit(W, N)].

%% "dog" finds "the dog"; "wade phone" finds wade_phone.
hit(W, Name) when is_tuple(Name) ->
    hit(W, track:label(Name));
hit(W, Name) ->
    L = binary:replace(low(Name), <<"_">>, <<" ">>, [global]),
    L =:= W orelse binary:match(L, W) =/= nomatch orelse binary:match(W, L) =/= nomatch.

%% Owned groups first, devices with no owner (found on the network, never
%% claimed in config) last.
group(Devices, Subjects) ->
    Owners = lists:usort([S || #track_device{subject = S} <- Devices, S =/= undefined]),
    Owned = [{lists:keyfind(O, #track_subject.id, Subjects),
              [D || #track_device{subject = S} = D <- Devices, S =:= O]}
             || O <- Owners],
    case [D || #track_device{subject = undefined} = D <- Devices] of
        [] -> Owned;
        Unowned -> Owned ++ [{unowned, Unowned}]
    end.

%% Unowned devices can number in the dozens (TVs, plugs, the neighbours'
%% printer on a shared network...). List the ones present now; count the rest.
group_text(unowned, Devices, Rooms, Now) ->
    WithP = [{D, track_store:presence(D#track_device.id)} || D <- Devices],
    {Here, Gone} = lists:partition(fun({_, P}) -> present(P) end, WithP),
    ["Found on the network, no owner yet:",
     [["\n- ", device_text(D, P, Rooms, Now)] || {D, P} <- Here],
     case length(Gone) of
         0 -> "";
         N -> io_lib:format("\n- (~p more not currently seen)", [N])
     end];
group_text(Subject, Devices, Rooms, Now) ->
    Header = case Subject of
                 #track_subject{name = N, kind = K} -> [N, " (", atom_to_list(K), "):"];
                 false -> "(unknown owner):"
             end,
    [Header, [["\n- ", device_text(D, track_store:presence(D#track_device.id), Rooms, Now)]
              || D <- Devices]].

present(#track_presence{macro = home}) -> true;
present(_) -> false.

%% "phone (wade_phone)", "pixel-7 (0a:41:15:3d:ae:54, 192.168.1.20)".
device_text(#track_device{id = Id, name = Name, meta = Meta} = D, P, Rooms, Now) ->
    Extra = [X || X <- [track:label(Id), maps:get(ip, Meta, undefined)],
                  X =/= undefined, X =/= Name],
    Ids = case Extra of
              [] -> "";
              _ -> [" (", lists:join(", ", Extra), ")"]
          end,
    Private = case track:private_mac(Id) of
                  true -> " [private MAC: likely a phone, tablet or laptop]";
                  false -> ""
              end,
    %% A known kind makes the private-MAC guess unnecessary.
    Private1 = case kind_text(D) of "" -> Private; _ -> "" end,
    [Name, kind_text(D), Ids, Private1, ": ", where_text(D, P, Rooms, Now)].

where_text(_D, undefined, _Rooms, _Now) ->
    "not seen yet";
where_text(_D, #track_presence{macro = unknown, last_seen = undefined}, _Rooms, _Now) ->
    "not seen yet";
where_text(_D, #track_presence{macro = unknown} = P, _Rooms, Now) ->
    ["unknown - last seen ", ago(Now, track:last_seen(P))];
where_text(#track_device{presence = sighting},
           #track_presence{macro = home, confidence = low} = P, Rooms, Now) ->
    ["last seen at home", room_text(P, Rooms), " ", ago(Now, track:last_seen(P)),
     " (an intermittent tag: not seeing it doesn't mean it has gone)"];
where_text(_D, #track_presence{confidence = low} = P, Rooms, Now) ->
    ["probably ", macro_text(P#track_presence.macro), room_text(P, Rooms),
     " - no fresh evidence since ", ago(Now, track:last_seen(P))];
where_text(_D, #track_presence{} = P, Rooms, Now) ->
    [macro_text(P#track_presence.macro), room_text(P, Rooms),
     " for ", inky_fmt:duration(Now - P#track_presence.since),
     evidence_text(P#track_presence.evidence)].

macro_text(home) -> "home";
macro_text(away) -> "away from home";
macro_text({zone, Z}) -> ["at ", Z];
macro_text(Other) -> io_lib:format("~p", [Other]).

room_text(#track_presence{room = undefined}, _Rooms) -> "";
room_text(#track_presence{room = R}, Rooms) -> [", in the ", maps:get(R, Rooms, R)].

evidence_text([]) -> "";
evidence_text(Why) -> [" (seen by ", lists:join(", ", [atom_to_list(W) || W <- Why]), ")"].

ago(_Now, undefined) -> "never";
ago(Now, T) -> [inky_fmt:duration(Now - T), " ago"].

first_value(_Args, []) -> undefined;
first_value(Args, [K | Rest]) ->
    case maps:get(K, Args, undefined) of
        V when is_binary(V), V =/= <<>>, V =/= <<"all">> -> V;
        _ -> first_value(Args, Rest)
    end.

low(A) when is_atom(A) -> low(atom_to_binary(A));
low(T) when is_tuple(T) -> low(track:label(T));
low(B) when is_binary(B) -> string:lowercase(B);
low(L) when is_list(L) -> low(unicode:characters_to_binary(L)).
