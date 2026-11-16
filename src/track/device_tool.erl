-module(device_tool).

%% `list_devices': every device the tracker knows, online or not, as a
%% table -- "what's on the network?", "list all devices".
%%
%% where_is answers "who's home?" by owner and folds devices nobody owns
%% into a count; this is the inventory: one row per device with its owner,
%% address and when it was last seen: the ones online now, then a gap and
%% the older ones, each group newest first. Sent as-is in a
%% monospace block (preformatted) so the columns line up.
%%
%% Telegram wraps a monospace line wider than about 52 characters (Telegram
%% Desktop's code-block width), which breaks the columns, so every line is
%% kept within ?MAX_WIDTH: the MAC is left out (unnamed devices are listed
%% by it anyway, and "where is <device>" shows it), times are short, and
%% device names are cut to fit.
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

-define(MAX_WIDTH, 50).
-define(GAP, "  ").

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
      ip => case Id of {bt, _} -> <<"bluetooth">>; _ -> maps:get(ip, Meta, <<"-">>) end,
      mac => case Id of {mac, M} -> M; _ -> track:label(Id) end,
      online => case P of #track_presence{macro = home, confidence = high} -> true; _ -> false end,
      seen => Seen}.

%% The table text: a header line, the devices online now, a blank line,
%% then the rest; each group most recently seen first, never-seen last.
-spec table([map()], integer()) -> binary().
table([], _Now) ->
    <<"No devices are being tracked yet.">>;
table(Rows, Now) ->
    {On, Off} = lists:partition(fun(#{online := O}) -> O end, Rows),
    Cells = fun(Group) ->
                    [[text(N), text(O), text(I), seen(R, Now)]
                     || #{name := N, owner := O, ip := I} = R
                            <- lists:sort(fun(A, B) -> key(A) =< key(B) end, Group)]
            end,
    Groups = [G || G <- [Cells(On), Cells(Off)], G =/= []],
    Body = lists:append(Groups),
    Header = [<<"Device">>, <<"Owner">>, <<"IP">>, <<"Seen">>],
    [NameW0 | Others] = [lists:max([string:length(C) || C <- Col])
                         || Col <- transpose([Header | Body])],
    %% The name column gets whatever the others leave, down to 10.
    NameW = max(10, min(NameW0, ?MAX_WIDTH - lists:sum(Others) - length(Others) * length(?GAP))),
    Widths = [NameW | Others],
    Online = length(On),
    Line = fun([Name | Rest]) -> line([fit(Name, NameW) | Rest], Widths) end,
    %% Character data, not an iolist: a cut name holds U+2026 as a code point.
    unicode:characters_to_binary(
      [integer_to_list(length(Rows)), " devices, ", integer_to_list(Online), " online now.\n\n",
       Line(Header), "\n",
       lists:join("\n\n", [lists:join("\n", [Line(R) || R <- G]) || G <- Groups])]).

line(Cells, Widths) ->
    string:trim(lists:join(?GAP, [string:pad(C, W) || {C, W} <- lists:zip(Cells, Widths)]),
                trailing).

%% Cut to Width characters, marking the cut.
fit(Text, Width) ->
    case string:length(Text) =< Width of
        true -> Text;
        false -> [string:slice(Text, 0, Width - 1), <<"\x{2026}"/utf8>>]
    end.

%% Within a group: most recently seen first, never-seen last.
key(#{seen := undefined, name := N}) -> {1, 0, text(N)};
key(#{seen := S, name := N}) -> {0, -S, text(N)}.

seen(#{online := true}, _Now) -> <<"now">>;
seen(#{seen := undefined}, _Now) -> <<"never">>;
seen(#{seen := S}, Now) -> ago(max(0, Now - S)).

%% The two largest units: "15m", "3h 5m", "2d 22h".
ago(S) when S < 60 -> <<"<1m">>;
ago(S) when S < 3600 -> iolist_to_binary([integer_to_list(S div 60), "m"]);
ago(S) when S < 86400 -> two(S div 3600, "h", S rem 3600 div 60, "m");
ago(S) -> two(S div 86400, "d", S rem 86400 div 3600, "h").

two(A, UA, 0, _UB) -> iolist_to_binary([integer_to_list(A), UA]);
two(A, UA, B, UB) -> iolist_to_binary([integer_to_list(A), UA, " ", integer_to_list(B), UB]).

text(undefined) -> <<"-">>;
text(A) when is_atom(A) -> atom_to_binary(A);
text(B) when is_binary(B) -> B;
text(Other) -> unicode:characters_to_binary(io_lib:format("~p", [Other])).

transpose([[] | _]) -> [];
transpose(Rows) -> [[hd(R) || R <- Rows] | transpose([tl(R) || R <- Rows])].
