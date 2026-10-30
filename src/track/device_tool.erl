-module(device_tool).

%% `list_devices': every device the tracker knows, online or not, as a
%% table -- "what's on the network?", "list all devices".
%%
%% where_is answers "who's home?" by owner and folds devices nobody owns
%% into a count; this is the inventory: one row per device with its owner,
%% address and when it was last seen, online ones first. Sent as-is in a
%% monospace block (preformatted) so the columns line up.
%%
%% The plain requests for the list ("list all devices", "show networked
%% devices") are answered by handle/2 in inky:routes/0, before the model,
%% so they always work; the tool covers other wordings.

-behaviour(inky_tool).

-include("track.hrl").

-export([name/0, schema/0, matches/1, interpret/0, dispatch/1]).
-export([handle/2, is_list_request/1]).
%% Pure, for tests.
-export([table/2]).

name() -> <<"list_devices">>.

interpret() -> false.

matches(Content) ->
    inky_tool:mentions(Content, [<<"device">>, <<"online">>, <<"on the network">>,
                                 <<"on my network">>, <<"on the lan">>, <<"on the wifi">>,
                                 <<"connected">>, <<"nearby">>, <<"what's on">>,
                                 <<"whats on">>, <<"mac address">>, <<"ip address">>]).

schema() ->
    inky_tool:function(name(),
                       <<"List every device on the home network that the tracker knows "
                         "about, online now or not, with its owner, IP and MAC address "
                         "and when it was last seen.">>,
                       #{}).

dispatch(_Args) ->
    case track_store:available() of
        false ->
            <<"Device tracking is not available right now.">>;
        true ->
            Owners = maps:from_list([{Id, N} || #track_subject{id = Id, name = N}
                                                    <- track_store:subjects()]),
            Rows = [row(D, track_store:presence(D#track_device.id), Owners)
                    || D <- track_store:devices()],
            {preformatted, table(Rows, erlang:system_time(second))}
    end.

%% For inky:routes/0.
-spec handle(binary(), map()) -> {reply_pre, binary()} | {reply, binary()} | pass.
handle(Text, _Ctx) ->
    case is_list_request(Text) of
        true ->
            case dispatch(#{}) of
                {preformatted, Table} -> {reply_pre, Table};
                Plain -> {reply, Plain}
            end;
        false ->
            pass
    end.

%% "list all devices", "show networked devices", "what devices are on the
%% network?" -- a request for the whole list and nothing else.
-spec is_list_request(binary()) -> boolean().
is_list_request(Text) ->
    T = string:trim(string:lowercase(Text), both, " \t\n.!?"),
    re:run(T, "^/devices$|"
              "^(?:(?:please )?(?:list|show|show me|give me|get)|what are)"
              "(?: me)?(?: all)?(?: of)?(?: the)?(?: my)?"
              "(?: networked| network| known| nearby| connected| online)? devices"
              "(?: nearby| on the network| on my network| on the lan| on the wifi"
              "| online| connected| you know| you know about| you can see)?$|"
              "^what devices are (?:there|online|connected|on the network|on my network|nearby)$",
           [unicode]) =/= nomatch.

%% #{name, owner, ip, mac, online, seen}
row(#track_device{id = Id, name = Name, subject = Sub, meta = Meta}, P, Owners) ->
    Seen = case P of
               #track_presence{} -> track:last_seen(P);
               undefined -> undefined
           end,
    #{name => Name,
      owner => case Sub of undefined -> <<"-">>; _ -> maps:get(Sub, Owners, track:label(Sub)) end,
      ip => maps:get(ip, Meta, <<"-">>),
      mac => case Id of {mac, M} -> M; _ -> track:label(Id) end,
      online => case P of #track_presence{macro = home, confidence = high} -> true; _ -> false end,
      seen => Seen}.

%% The table text: a header line, online devices first, then by most
%% recently seen.
-spec table([map()], integer()) -> binary().
table([], _Now) ->
    <<"No devices are being tracked yet.">>;
table(Rows, Now) ->
    Sorted = lists:sort(fun(A, B) -> key(A) =< key(B) end, Rows),
    Cells = [[<<"Device">>, <<"Owner">>, <<"IP">>, <<"MAC">>, <<"Seen">>]
             | [[text(N), text(O), text(I), text(M), seen(R, Now)]
                || #{name := N, owner := O, ip := I, mac := M} = R <- Sorted]],
    Widths = [lists:max([string:length(C) || C <- Col]) || Col <- transpose(Cells)],
    Online = length([R || #{online := true} = R <- Rows]),
    iolist_to_binary(
      [integer_to_list(length(Rows)), " devices known, ", integer_to_list(Online), " online now.\n\n",
       lists:join("\n", [string:trim(lists:join("  ", [string:pad(C, W) || {C, W} <- lists:zip(Line, Widths)]),
                                     trailing)
                         || Line <- Cells])]).

%% Online first, then most recently seen, never-seen last.
key(#{online := true, name := N}) -> {0, 0, text(N)};
key(#{seen := undefined, name := N}) -> {2, 0, text(N)};
key(#{seen := S, name := N}) -> {1, -S, text(N)}.

seen(#{online := true}, _Now) -> <<"online now">>;
seen(#{seen := undefined}, _Now) -> <<"never">>;
seen(#{seen := S}, Now) -> iolist_to_binary([inky_fmt:duration(Now - S), " ago"]).

text(undefined) -> <<"-">>;
text(A) when is_atom(A) -> atom_to_binary(A);
text(B) when is_binary(B) -> B;
text(Other) -> unicode:characters_to_binary(io_lib:format("~p", [Other])).

transpose([[] | _]) -> [];
transpose(Rows) -> [[hd(R) || R <- Rows] | transpose([tl(R) || R <- Rows])].
