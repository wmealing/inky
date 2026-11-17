-module(home_remote_pages).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([is_command/1, parse/1, home/0, hub/0, plugs/1, laundry/1, action_name/1, confirm/3]).
-export_type([page/0, machine_action/0, action/0]).
-moduledoc(~" /remote's pages and buttons: what home_remote draws, and what a press of
 one of its buttons asks for. Only the pure part; home_remote does the
 switching and the talking to Telegram.

 Callback data, under Telegram's 64-byte cap:
   r:p:home | tv | plugs | hub | laundry     show a page
   r:pl:<N>:on | off | s        plug N: switch the outlet, or its status
   r:pu:<N>:on | off            plug N's USB ports
   r:h:up | down | mute | unmute | stop | s | say     the Nest Hub
   r:l:<N>:pause                pause machine N at once
   r:l:<N>:start | stop         ask first: a page with yes and cancel
   r:ly:<N>:start | stop        the yes
 Plugs and machines go by position (names can run long); home_remote
 fetches the list again on the press.

 Written in Gleam, compiled to src/gleam/home_remote_pages.erl. From
 Erlang a page is [[{Label, Data}]] (both binaries), and parse/1 returns
 {ok, Action} or {error, nil}, Action one of {show_page, Page} (home, tv,
 plugs, hub or laundry), {plug_status, N}, {plug, N, On}, {usb, N, On},
 {hub_key, Args} (Args for /hub, e.g. <<\"volume up\">>), hub_say,
 {machine, N, Do} or {machine_ask, N, Do}, Do one of start, pause or stop.").

-type page() :: home | tv | plugs | hub | laundry.

-type machine_action() :: start | pause | stop.

-type action() :: {show_page, page()} | {plug_status, integer()} | {plug, integer(), boolean()} | {usb, integer(), boolean()} | {hub_key, binary()} | hub_say | {machine, integer(), machine_action()} | {machine_ask, integer(), machine_action()}.

-spec is_name(binary()) -> boolean().
is_name(Name) ->
    (Name =:= ~"/remote") orelse (Name =:= ~"/remotes").

-spec has_space(binary()) -> boolean().
has_space(Text) ->
    gleam@list:any([~" ", ~"\t", ~"\n", ~"\r"], fun(_capture) ->
        gleam_stdlib:contains_string(Text, _capture)
    end).

-spec is_command(binary()) -> boolean().
-doc(~" \"/remote\" (or \"/remotes\"), in any case, maybe addressed to the bot by
 name (\"/remote@inky_bot\") as Telegram does in groups. Nothing after it.").
is_command(Text) ->
    Text@1 = string:lowercase(gleam@string:trim(Text)),
    case gleam@string:split_once(Text@1, ~"@") of
        {ok, {Name, Bot}} ->
            (is_name(Name) andalso (Bot /= ~"")) andalso not has_space(Bot);

        {error, nil} ->
            is_name(Text@1)
    end.

-spec index(binary()) -> {ok, integer()} | {error, nil}.
index(N) ->
    case gleam_stdlib:parse_int(N) of
        {ok, I} when I >= 0 ->
            {ok, I};

        _ ->
            {error, nil}
    end.

-spec start_stop(binary(), binary(), fun((integer(), machine_action()) -> action())) -> {ok, action()} | {error, nil}.
start_stop(N, Do, F) ->
    case Do of
        ~"start" ->
            _pipe = index(N),
            gleam@result:map(_pipe, fun(_capture) ->
                F(_capture, start)
            end);

        ~"stop" ->
            _pipe@1 = index(N),
            gleam@result:map(_pipe@1, fun(_capture) ->
                F(_capture, stop)
            end);

        _ ->
            {error, nil}
    end.

-spec hub_key(binary()) -> {ok, action()} | {error, nil}.
hub_key(Key) ->
    case Key of
        ~"up" ->
            {ok, {hub_key, ~"volume up"}};

        ~"down" ->
            {ok, {hub_key, ~"volume down"}};

        ~"mute" ->
            {ok, {hub_key, ~"mute"}};

        ~"unmute" ->
            {ok, {hub_key, ~"unmute"}};

        ~"stop" ->
            {ok, {hub_key, ~"stop"}};

        ~"s" ->
            {ok, {hub_key, ~"status"}};

        ~"say" ->
            {ok, hub_say};

        _ ->
            {error, nil}
    end.

-spec on_off(binary(), binary(), fun((integer(), boolean()) -> action())) -> {ok, action()} | {error, nil}.
on_off(N, On, F) ->
    case On of
        ~"on" ->
            _pipe = index(N),
            gleam@result:map(_pipe, fun(_capture) ->
                F(_capture, true)
            end);

        ~"off" ->
            _pipe@1 = index(N),
            gleam@result:map(_pipe@1, fun(_capture) ->
                F(_capture, false)
            end);

        _ ->
            {error, nil}
    end.

-spec page_named(binary()) -> {ok, page()} | {error, nil}.
page_named(Name) ->
    case Name of
        ~"home" ->
            {ok, home};

        ~"tv" ->
            {ok, tv};

        ~"plugs" ->
            {ok, plugs};

        ~"hub" ->
            {ok, hub};

        ~"laundry" ->
            {ok, laundry};

        _ ->
            {error, nil}
    end.

-spec parse(binary()) -> {ok, action()} | {error, nil}.
parse(Data) ->
    case gleam@string:split(Data, ~":") of
        [~"r", ~"p", Page] ->
            _pipe = page_named(Page),
            gleam@result:map(_pipe, fun(_value) ->
                {show_page, _value}
            end);

        [~"r", ~"pl", N, ~"s"] ->
            _pipe@1 = index(N),
            gleam@result:map(_pipe@1, fun(_value@1) ->
                {plug_status, _value@1}
            end);

        [~"r", ~"pl", N@1, On] ->
            on_off(N@1, On, fun(_value@2, _value@3) ->
                {plug, _value@2, _value@3}
            end);

        [~"r", ~"pu", N@2, On@1] ->
            on_off(N@2, On@1, fun(_value@4, _value@5) ->
                {usb, _value@4, _value@5}
            end);

        [~"r", ~"h", Key] ->
            hub_key(Key);

        [~"r", ~"l", N@3, ~"pause"] ->
            _pipe@2 = index(N@3),
            gleam@result:map(_pipe@2, fun(_capture) ->
                {machine, _capture, pause}
            end);

        [~"r", ~"l", N@4, Do] ->
            start_stop(N@4, Do, fun(_value@6, _value@7) ->
                {machine_ask, _value@6, _value@7}
            end);

        [~"r", ~"ly", N@5, Do@1] ->
            start_stop(N@5, Do@1, fun(_value@8, _value@9) ->
                {machine, _value@8, _value@9}
            end);

        _ ->
            {error, nil}
    end.

-spec home() -> list(list({binary(), binary()})).
home() ->
    [[{~"📺 TV", ~"r:p:tv"}, {~"🔊 Nest Hub", ~"r:p:hub"}], [{~"🔌 Plugs", ~"r:p:plugs"}, {~"🧺 Laundry", ~"r:p:laundry"}]].

-spec back() -> list({binary(), binary()}).
back() ->
    [{~"« All remotes", ~"r:p:home"}].

-spec hub() -> list(list({binary(), binary()})).
hub() ->
    [[{~"🔉 Vol −", ~"r:h:down"}, {~"🔇 Mute", ~"r:h:mute"}, {~"🔊 Vol +", ~"r:h:up"}], [{~"🔈 Unmute", ~"r:h:unmute"}, {~"⏹ Stop", ~"r:h:stop"}, {~"ℹ️ Status", ~"r:h:s"}], [{~"🗣 Say…", ~"r:h:say"}], back()].

-spec data(binary(), integer(), binary()) -> binary().
data(Prefix, I, Suffix) ->
    <<<<<<Prefix/binary, (erlang:integer_to_binary(I))/binary>>/binary, ":"/utf8>>/binary, Suffix/binary>>.

-spec listed(list(binary()), fun((integer(), binary()) -> list(list({binary(), binary()})))) -> list(list({binary(), binary()})).
listed(Items, Rows) ->
    _pipe = Items,
    _pipe@1 = gleam@list:take(_pipe, 15),
    _pipe@2 = gleam@list:index_map(_pipe@1, fun(Item, I) ->
        Rows(I, Item)
    end),
    _pipe@3 = lists:append(_pipe@2),
    lists:append(_pipe@3, [back()]).

-spec plugs(list(binary())) -> list(list({binary(), binary()})).
-doc(~" A row per plug: its name (pressed, its status), on, off; then a row for
 its USB ports (only some plugs have them: the others say so).").
plugs(Names) ->
    listed(Names, fun(I, Name) ->
        [[{Name, data(~"r:pl:", I, ~"s")}, {~"On", data(~"r:pl:", I, ~"on")}, {~"Off", data(~"r:pl:", I, ~"off")}], [{~"USB on", data(~"r:pu:", I, ~"on")}, {~"USB off", data(~"r:pu:", I, ~"off")}]]
    end).

-spec laundry(list(binary())) -> list(list({binary(), binary()})).
-doc(~" A row per machine: its name, then start, pause, stop.").
laundry(Labels) ->
    listed(Labels, fun(I, Label) ->
        [[{Label, ~"r:p:laundry"}], [{~"▶️ Start", data(~"r:l:", I, ~"start")}, {~"⏸ Pause", data(~"r:l:", I, ~"pause")}, {~"⏹ Stop", data(~"r:l:", I, ~"stop")}]]
    end).

-spec action_name(machine_action()) -> binary().
-doc(~" What samsung_controller calls the action.").
action_name(Do) ->
    case Do of
        start ->
            ~"start";

        pause ->
            ~"pause";

        stop ->
            ~"stop"
    end.

-spec confirm(integer(), machine_action(), binary()) -> list(list({binary(), binary()})).
-doc(~" Starting or stopping a machine from afar: yes or cancel.").
confirm(I, Do, Label) ->
    Word = action_name(Do),
    [[{<<<<<<"Yes, "/utf8, Word/binary>>/binary, " "/utf8>>/binary, Label/binary>>, data(~"r:ly:", I, Word)}], [{~"Cancel", ~"r:p:laundry"}]].

