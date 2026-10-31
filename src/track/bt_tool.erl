-module(bt_tool).

%% `list_bluetooth': everything the last Bluetooth scan heard, as a table --
%% "what bluetooth devices can you see?", /bluetooth.
%%
%% Unlike list_devices, this isn't the tracker's inventory: it is the raw
%% scan (track_bt:last_scan/0), so it includes the phones, watches and
%% earbuds whose rotating addresses the tracker won't keep. Strongest
%% signal first, each with its maker (from the advertised company id) and
%% whether its address is paired, fixed or rotating. A rotating device can
%% show twice when its address changed mid-scan.
%%
%% Lines are kept within ?MAX_WIDTH for Telegram's code blocks, as in
%% device_tool. Requests mentioning Bluetooth are answered by handle/2 in
%% inky:routes/0, before the model, so they always get the list.

-behaviour(inky_tool).

-include("track.hrl").

-export([name/0, schema/0, matches/1, interpret/0, dispatch/1]).
-export([handle/2, is_request/1]).
%% Pure, for tests.
-export([table/2, maker/1]).

-define(MAX_WIDTH, 50).
-define(MAKER_WIDTH, 9).
-define(GAP, "  ").

name() -> <<"list_bluetooth">>.

interpret() -> false.

matches(Content) ->
    inky_tool:mentions(Content, [<<"bluetooth">>, <<"ble">>]).

schema() ->
    inky_tool:function(name(),
                       <<"List every Bluetooth device the last scan heard nearby, including "
                         "phones and watches, with its maker and signal strength.">>,
                       #{}).

dispatch(_Args) ->
    case track_bt:last_scan() of
        {ok, At, Rows} ->
            {preformatted, table([tracked_name(R) || R <- Rows], erlang:system_time(second) - At)};
        {error, no_scan_yet} ->
            <<"No Bluetooth scan has finished yet; ask again in a minute.">>;
        {error, not_running} ->
            <<"Bluetooth scanning isn't running here (it needs BlueZ's bluetoothctl, "
              "and is off with {bt, false}).">>
    end.

%% For inky:routes/0.
-spec handle(binary(), map()) -> {reply_pre, binary()} | {reply, binary()} | pass.
handle(Text, _Ctx) ->
    case is_request(Text) of
        true ->
            case dispatch(#{}) of
                {preformatted, Table} -> {reply_pre, Table};
                Plain -> {reply, Plain}
            end;
        false ->
            pass
    end.

%% /bluetooth, /devices bluetooth, or any message about Bluetooth devices:
%% "what bluetooth devices can you see", "show bluetooth", "list ble devices".
-spec is_request(binary()) -> boolean().
is_request(Text) ->
    T = string:trim(string:lowercase(Text), both, " \t\n.!?"),
    re:run(T, "^/(?:bluetooth|bt|devices bluetooth|devices bt)$|"
              "\\b(?:bluetooth|ble)\\b.*\\b(?:devices?|things|gadgets|nearby|around|scan)\\b|"
              "\\b(?:list|show|see|hear|scan|what|which|any)\\b.*\\b(?:bluetooth|ble)\\b",
           [unicode]) =/= nomatch.

%% The tracker's name for it, if it is a device there ("call X Blood
%% pressure monitor"): that beats what the device calls itself.
tracked_name(#{mac := Mac} = R) ->
    try track_store:device_for({bt, Mac}) of
        {ok, Id} ->
            case track_store:device(Id) of
                #track_device{name = Name} when is_binary(Name) ->
                    R#{tracked_name => Name};
                _ -> R
            end;
        error -> R
    catch _:_ -> R
    end.

%%--------------------------------------------------------------------
%% The table (pure)
%%--------------------------------------------------------------------

%% Rows: [#{mac, name, rssi, type, maker, paired}], plus tracked_name for
%% devices the tracker knows; Age: seconds since the scan.
-spec table([map()], integer()) -> binary().
table([], Age) ->
    iolist_to_binary(["The last Bluetooth scan (", ago(Age), ") heard nothing."]);
table(Rows, Age) ->
    Sorted = lists:sort(fun(A, B) -> key(A) =< key(B) end, Rows),
    Body = [[label(R), text(maker(maps:get(maker, R, undefined))), signal(R), kind(R)]
            || R <- Sorted],
    Header = [<<"Device">>, <<"Maker">>, <<"dBm">>, <<"Address">>],
    [NameW0 | Others] = [lists:max([string:length(C) || C <- Col])
                         || Col <- transpose([Header | Body])],
    NameW = max(10, min(NameW0, ?MAX_WIDTH - lists:sum(Others) - length(Others) * length(?GAP))),
    Widths = [NameW | Others],
    Rotating = length([R || R <- Rows, kind(R) =:= <<"rotating">>]),
    unicode:characters_to_binary(
      [integer_to_list(length(Rows)), " Bluetooth devices heard ", ago(Age), ", strongest first.",
       case Rotating of
           0 -> "";
           _ -> " Rotating addresses (phones, watches) change every ~15 minutes, "
                "so one device can appear twice."
       end,
       "\n\n",
       lists:join("\n", [line([fit(N, NameW) | Rest], Widths) || [N | Rest] <- [Header | Body]])]).

%% Strongest first; no reading (connected, silent) last.
key(#{rssi := R} = Row) when is_integer(R) -> {0, -R, label(Row)};
key(Row) -> {1, 0, label(Row)}.

label(#{tracked_name := N}) -> N;
label(#{name := N}) when is_binary(N), N =/= <<>> -> N;
label(#{mac := M}) -> M.

signal(#{rssi := R}) when is_integer(R) -> integer_to_binary(R);
signal(_) -> <<"-">>.

kind(#{paired := true}) -> <<"paired">>;
kind(#{mac := M, type := T}) ->
    case track_bt:stable(M, T) of
        true -> <<"fixed">>;
        false -> <<"rotating">>
    end.

%% A Bluetooth SIG company id -> a short maker name. Only the common ones;
%% anything else shows its id. A binary is a name bluetoothctl already
%% gave (from a service UUID).
-spec maker(integer() | binary() | undefined) -> binary().
maker(undefined) -> <<"-">>;
maker(B) when is_binary(B) -> hd(binary:split(B, [<<" ">>, <<",">>]));
maker(16#0002) -> <<"Intel">>;
maker(16#0006) -> <<"Microsoft">>;
maker(16#000f) -> <<"Broadcom">>;
maker(16#004c) -> <<"Apple">>;
maker(16#0059) -> <<"Nordic">>;
maker(16#0075) -> <<"Samsung">>;
maker(16#0087) -> <<"Garmin">>;
maker(16#009e) -> <<"Bose">>;
maker(16#00e0) -> <<"Google">>;
maker(16#012d) -> <<"Sony">>;
maker(16#0157) -> <<"Huami">>;
maker(16#0171) -> <<"Amazon">>;
maker(16#020e) -> <<"Omron">>;
maker(16#02e5) -> <<"Espressif">>;
maker(16#038f) -> <<"Xiaomi">>;
maker(Id) when is_integer(Id) -> iolist_to_binary(io_lib:format("0x~4.16.0b", [Id])).

ago(S) when S < 60 -> [integer_to_list(max(0, S)), "s ago"];
ago(S) -> [inky_fmt:duration(S), " ago"].

line(Cells, Widths) ->
    string:trim(lists:join(?GAP, [string:pad(C, W) || {C, W} <- lists:zip(Cells, Widths)]),
                trailing).

fit(Text, Width) ->
    case string:length(Text) =< Width of
        true -> Text;
        false -> [string:slice(Text, 0, Width - 1), <<"\x{2026}"/utf8>>]
    end.

text(B) -> string:slice(B, 0, ?MAKER_WIDTH).

transpose([[] | _]) -> [];
transpose(Rows) -> [[hd(R) || R <- Rows] | transpose([tl(R) || R <- Rows])].
