-module(telega@dialog@widget).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([action_codec/0, current_page/1, pager/3, select/4, radio_value/1, radio/3, multiselect_values/1, multiselect/5, paged_select/5, list_group/4, store_data_key/2, stash_stores/2, clear_stash/1, widget_store/3, seed_store/4, reset_stores/1, counter_value/2, counter/5, calendar/4]).
-export_type([select_item/0, item_action/0]).
-moduledoc(~" Built-in managed keyboard widgets for dialogs.

 A widget renders extra button rows for a window and handles their events
 itself (see `KeyboardWidget` in `telega/dialog/types`): the dialog engine
 appends widget rows after the window's own buttons and routes widget
 button presses (`w:<widget_id>:<cmd>` action ids) to the widget, bypassing
 the window's `on_action`. Widget state lives in a per-widget `WidgetStore`
 persisted with the dialog instance, so selections and page positions
 survive restarts.

 Built-ins:

 - `pager` — page navigation row (`‹ 2/5 ›`); read the page with
   `current_page` to slice content in the window's render.
 - `select` — one-shot choice: a press calls `on_selected` (usually a
   `Goto`).
 - `radio` — single choice kept in the store, marked with
   `labels.checked`; read with `radio_value`.
 - `multiselect` — a set of choices with checkboxes and a `done` button
   shown only while the selection count is within `min`/`max`; read with
   `multiselect_values`.
 - `paged_select` — `select` and `pager` combined: items are sliced by the
   widget itself.
 - `counter` — a number nudged with −/+ within `min`…`max`; read with
   `counter_value`.
 - `calendar` — a month grid bounded by a date range, with month paging.
 - `list_group` — a row of buttons per item (\"Edit / Delete\" per row).

 Reading widget state from window handlers (`on_action`, `on_text`,
 `on_done`) and renders goes through `dialog.widget_store`:

 ```gleam
 let zone =
   dialog.widget_store(ctx, window_id: \"prefs\", widget_id: \"zone\")
   |> widget.radio_value
   |> option.unwrap(\"hall\")
 ```

 All user-facing symbols (`‹`, `›`, `●`, `☑`, \"done\") come from the
 dialog's `Labels` — override them with `dialog.with_labels` for i18n.").

-type select_item() :: {select_item, binary(), binary()}.

-type item_action() :: {item_action, binary(), fun((select_item()) -> binary())}.

-spec action_codec() -> telega@keyboard:keyboard_callback_data({binary(), binary(), gleam@option:option(binary())}).
-doc(~" The `keyboard` codec a widget's buttons are packed with, inside a dialog
 action id: `w:<widget_id>:<cmd>[:<arg>]`. Extra segments belong to the arg.").
action_codec() ->
    telega@keyboard:new_callback_data(~"w", fun(Value) ->
        {Widget_id, Cmd, Arg} = Value,
        case Arg of
            {some, Arg@1} ->
                <<<<<<<<Widget_id/binary, ":"/utf8>>/binary, Cmd/binary>>/binary, ":"/utf8>>/binary, Arg@1/binary>>;

            none ->
                <<<<Widget_id/binary, ":"/utf8>>/binary, Cmd/binary>>
        end
    end, fun(Rest) ->
        case gleam@string:split(Rest, ~":") of
            [Widget_id, Cmd] ->
                {ok, {Widget_id, Cmd, none}};

            [Widget_id@1, Cmd@1 | Arg_parts] ->
                {ok, {Widget_id@1, Cmd@1, {some, gleam@string:join(Arg_parts, ~":")}}};

            _ ->
                {error, nil}
        end
    end).

-spec action(binary(), binary()) -> binary().
action(Widget_id, Cmd) ->
    erlang:element(4, telega@keyboard:pack_callback(action_codec(), {Widget_id, Cmd, none})).

-spec clamp_page(integer(), integer()) -> integer().
clamp_page(Page, Pages) ->
    gleam@int:clamp(Page, 0, gleam@int:max(Pages - 1, 0)).

-spec current_page(telega@dialog@types:widget_store()) -> integer().
-doc(~" The current 0-based page kept by a `pager`/`paged_select` store.").
current_page(Store) ->
    _pipe = telega@dialog@types:store_get(Store, ~"page"),
    _pipe@1 = gleam@option:map(_pipe, fun gleam_stdlib:parse_int/1),
    _pipe@2 = gleam@option:map(_pipe@1, fun gleam@option:from_result/1),
    _pipe@3 = gleam@option:flatten(_pipe@2),
    gleam@option:unwrap(_pipe@3, 0).

-spec turn_page(telega@dialog@types:widget_store(), binary(), integer()) -> telega@dialog@types:widget_store().
turn_page(Store, Cmd, Pages) ->
    Page = current_page(Store),
    Page@1 = case Cmd of
        ~"prev" ->
            Page - 1;

        ~"next" ->
            Page + 1;

        _ ->
            Page
    end,
    telega@dialog@types:store_set(Store, ~"page", erlang:integer_to_binary(clamp_page(Page@1, Pages))).

-spec page_count(integer(), integer()) -> integer().
page_count(Total, Page_size) ->
    case (Total =< 0) orelse (Page_size =< 0) of
        true ->
            1;

        false ->
            case Page_size of
                0 ->
                    0;

                _value ->
                    ((Total + Page_size) - 1) div _value
            end
    end.

-spec pager_row(binary(), integer(), integer(), telega@dialog@types:labels()) -> list(list(telega@dialog@types:dialog_button())).
pager_row(Widget_id, Page, Pages, Labels) ->
    case Pages > 1 of
        false ->
            [];

        true ->
            Info = begin
                _pipe = erlang:element(4, Labels),
                _pipe@1 = gleam@string:replace(_pipe, ~"{current}", erlang:integer_to_binary(Page + 1)),
                gleam@string:replace(_pipe@1, ~"{total}", erlang:integer_to_binary(Pages))
            end,
            [[{action_button, erlang:element(2, Labels), action(Widget_id, ~"prev")}, {noop_button, Info}, {action_button, erlang:element(3, Labels), action(Widget_id, ~"next")}]]
    end.

-spec pager(binary(), integer(), fun((BBEK, telega@context:context(BBEL, BBEM, BBEN)) -> integer())) -> telega@dialog@types:keyboard_widget(BBEK, BBEL, BBEM, BBEN).
-doc(~" Page navigation: the store keeps the current page, the row renders as
 `‹  2/5  ›` (the counter is a no-op button). `total` returns the number of
 items; the row disappears when everything fits on one page. Slice your
 content in the window's render with `current_page`.").
pager(Id, Page_size, Total) ->
    {keyboard_widget, Id, fun(Wctx) ->
        Pages = page_count(Total(erlang:element(2, Wctx), erlang:element(5, Wctx)), Page_size),
        pager_row(Id, clamp_page(current_page(erlang:element(3, Wctx)), Pages), Pages, erlang:element(4, Wctx))
    end, fun(Wctx, Cmd, _) ->
        Pages = page_count(Total(erlang:element(2, Wctx), erlang:element(5, Wctx)), Page_size),
        {ok, {store_updated, turn_page(erlang:element(3, Wctx), Cmd, Pages)}}
    end, [], [action(Id, ~"prev"), action(Id, ~"next")]}.

-spec offers(fun((BBJA, telega@context:context(BBJB, BBJC, BBJD)) -> list(select_item())), telega@dialog@types:widget_ctx(BBJA, BBJB, BBJC, BBJD), binary()) -> boolean().
offers(Items, Wctx, Item_id) ->
    gleam@list:any(Items(erlang:element(2, Wctx), erlang:element(5, Wctx)), fun(Item) ->
        erlang:element(2, Item) =:= Item_id
    end).

-spec pick_or_ignore(telega@dialog@types:widget_ctx(BBIE, BBIF, BBIG, BBIH), binary(), gleam@option:option(binary()), fun((BBIE, telega@context:context(BBIF, BBIG, BBIH)) -> list(select_item())), fun((BBIE, binary(), telega@context:context(BBIF, BBIG, BBIH)) -> {ok, telega@dialog@types:dialog_action(BBIE)} | {error, BBIG})) -> {ok, telega@dialog@types:widget_result(BBIE)} | {error, BBIG}.
-doc(~" A picked id is only trusted if the widget currently offers it — callback
 data arrives from the client and can be forged or outdated, so an unknown
 id is ignored (re-render) instead of reaching `on_selected`.").
pick_or_ignore(Wctx, Cmd, Arg, Items, On_selected) ->
    case {Cmd, Arg} of
        {~"pick", {some, Item_id}} ->
            case offers(Items, Wctx, Item_id) of
                true ->
                    _pipe = On_selected(erlang:element(2, Wctx), Item_id, erlang:element(5, Wctx)),
                    gleam@result:map(_pipe, fun(_value) ->
                        {emit, _value}
                    end);

                false ->
                    {ok, {store_updated, erlang:element(3, Wctx)}}
            end;

        {_, _} ->
            {ok, {store_updated, erlang:element(3, Wctx)}}
    end.

-spec item_grid(list(select_item()), binary(), integer()) -> list(list(telega@dialog@types:dialog_button())).
item_grid(Items, Widget_id, Columns) ->
    _pipe = Items,
    _pipe@1 = gleam@list:map(_pipe, fun(Item) ->
        {action_arg_button, erlang:element(3, Item), action(Widget_id, ~"pick"), erlang:element(2, Item)}
    end),
    gleam@list:sized_chunk(_pipe@1, gleam@int:max(Columns, 1)).

-spec select(binary(), fun((BBEV, telega@context:context(BBEW, BBEX, BBEY)) -> list(select_item())), integer(), fun((BBEV, binary(), telega@context:context(BBEW, BBEX, BBEY)) -> {ok, telega@dialog@types:dialog_action(BBEV)} | {error, BBEX})) -> telega@dialog@types:keyboard_widget(BBEV, BBEW, BBEX, BBEY).
-doc(~" One-shot choice: each item is a button, a press calls `on_selected` with
 the item id and the resulting `DialogAction` is applied (usually a
 `Goto`). Nothing is stored. `columns` lays the buttons out in a grid
 (`1` = one item per row).").
select(Id, Items, Columns, On_selected) ->
    {keyboard_widget, Id, fun(Wctx) ->
        _pipe = Items(erlang:element(2, Wctx), erlang:element(5, Wctx)),
        item_grid(_pipe, Id, Columns)
    end, fun(Wctx, Cmd, Arg) ->
        pick_or_ignore(Wctx, Cmd, Arg, Items, On_selected)
    end, [], [action(Id, ~"pick")]}.

-spec radio_value(telega@dialog@types:widget_store()) -> gleam@option:option(binary()).
-doc(~" The item id picked in a `radio` store, `None` until the first press.").
radio_value(Store) ->
    telega@dialog@types:store_get(Store, ~"value").

-spec radio(binary(), fun((BBFN, telega@context:context(BBFO, BBFP, BBFQ)) -> list(select_item())), gleam@option:option(binary())) -> telega@dialog@types:keyboard_widget(BBFN, BBFO, BBFP, BBFQ).
-doc(~" Single choice kept in the widget store: the selected item is marked with
 `labels.checked`, the rest with `labels.unchecked`. `default` is only a
 visual pre-selection — `radio_value` stays `None` until the user actually
 picks, so apply the same default when reading.").
radio(Id, Items, Default) ->
    {keyboard_widget, Id, fun(Wctx) ->
        Selected = begin
            _pipe = radio_value(erlang:element(3, Wctx)),
            gleam@option:'or'(_pipe, Default)
        end,
        _pipe@1 = Items(erlang:element(2, Wctx), erlang:element(5, Wctx)),
        gleam@list:map(_pipe@1, fun(Item) ->
            Mark = case Selected =:= {some, erlang:element(2, Item)} of
                true ->
                    erlang:element(5, erlang:element(4, Wctx));

                false ->
                    erlang:element(6, erlang:element(4, Wctx))
            end,
            [{action_arg_button, <<Mark/binary, (erlang:element(3, Item))/binary>>, action(Id, ~"pick"), erlang:element(2, Item)}]
        end)
    end, fun(Wctx, Cmd, Arg) ->
        case {Cmd, Arg} of
            {~"pick", {some, Item_id}} ->
                case offers(Items, Wctx, Item_id) of
                    true ->
                        {ok, {store_updated, telega@dialog@types:store_set(erlang:element(3, Wctx), ~"value", Item_id)}};

                    false ->
                        {ok, {store_updated, erlang:element(3, Wctx)}}
                end;

            {_, _} ->
                {ok, {store_updated, erlang:element(3, Wctx)}}
        end
    end, [], [action(Id, ~"pick")]}.

-spec multiselect_values(telega@dialog@types:widget_store()) -> list(binary()).
-doc(~" The item ids currently selected in a `multiselect` store, in pick order.").
multiselect_values(Store) ->
    _pipe = telega@dialog@types:store_get(Store, ~"values"),
    _pipe@1 = gleam@option:map(_pipe, fun(Raw) ->
        _pipe@2 = gleam@json:parse(Raw, gleam@dynamic@decode:list({decoder, fun gleam@dynamic@decode:decode_string/1})),
        gleam@result:unwrap(_pipe@2, [])
    end),
    gleam@option:unwrap(_pipe@1, []).

-spec within(integer(), integer(), integer()) -> boolean().
within(Count, Min, Max) ->
    (Min =< Count) andalso (Count =< Max).

-spec toggle(telega@dialog@types:widget_store(), binary(), integer()) -> telega@dialog@types:widget_store().
toggle(Store, Item_id, Max) ->
    Values = multiselect_values(Store),
    Values@1 = case gleam@list:contains(Values, Item_id) of
        true ->
            gleam@list:filter(Values, fun(Value) ->
                Value /= Item_id
            end);

        false ->
            case erlang:length(Values) >= Max of
                true ->
                    Values;

                false ->
                    lists:append(Values, [Item_id])
            end
    end,
    telega@dialog@types:store_set(Store, ~"values", gleam@json:to_string(gleam@json:array(Values@1, fun gleam@json:string/1))).

-spec multiselect(binary(), fun((BBGB, telega@context:context(BBGC, BBGD, BBGE)) -> list(select_item())), integer(), integer(), binary()) -> telega@dialog@types:keyboard_widget(BBGB, BBGC, BBGD, BBGE).
-doc(~" A set of choices with checkbox marks. Toggling above `max` is ignored;
 the `labels.done` button renders only while the count is within
 `min`/`max` and emits `Goto(done, state)` when pressed. `done` must be an
 existing window id — validated by `dialog.build()`.").
multiselect(Id, Items, Min, Max, Done) ->
    {keyboard_widget, Id, fun(Wctx) ->
        Selected = multiselect_values(erlang:element(3, Wctx)),
        Rows = begin
            _pipe = Items(erlang:element(2, Wctx), erlang:element(5, Wctx)),
            gleam@list:map(_pipe, fun(Item) ->
                Mark = case gleam@list:contains(Selected, erlang:element(2, Item)) of
                    true ->
                        erlang:element(7, erlang:element(4, Wctx));

                    false ->
                        erlang:element(8, erlang:element(4, Wctx))
                end,
                [{action_arg_button, <<Mark/binary, (erlang:element(3, Item))/binary>>, action(Id, ~"tgl"), erlang:element(2, Item)}]
            end)
        end,
        case within(erlang:length(Selected), Min, Max) of
            true ->
                lists:append(Rows, [[{action_button, erlang:element(9, erlang:element(4, Wctx)), action(Id, ~"done")}]]);

            false ->
                Rows
        end
    end, fun(Wctx, Cmd, Arg) ->
        case {Cmd, Arg} of
            {~"tgl", {some, Item_id}} ->
                case offers(Items, Wctx, Item_id) of
                    true ->
                        {ok, {store_updated, toggle(erlang:element(3, Wctx), Item_id, Max)}};

                    false ->
                        {ok, {store_updated, erlang:element(3, Wctx)}}
                end;

            {~"done", _} ->
                case within(erlang:length(multiselect_values(erlang:element(3, Wctx))), Min, Max) of
                    true ->
                        {ok, {emit, {goto, Done, erlang:element(2, Wctx)}}};

                    false ->
                        {ok, {store_updated, erlang:element(3, Wctx)}}
                end;

            {_, _} ->
                {ok, {store_updated, erlang:element(3, Wctx)}}
        end
    end, [Done], [action(Id, ~"tgl"), action(Id, ~"done")]}.

-spec paged_select(binary(), fun((BBGO, telega@context:context(BBGP, BBGQ, BBGR)) -> list(select_item())), integer(), integer(), fun((BBGO, binary(), telega@context:context(BBGP, BBGQ, BBGR)) -> {ok, telega@dialog@types:dialog_action(BBGO)} | {error, BBGQ})) -> telega@dialog@types:keyboard_widget(BBGO, BBGP, BBGQ, BBGR).
-doc(~" `select` and `pager` in one widget: items are sliced to the current page
 by the widget itself (`page_size` counts items, not rows), the pager row
 appears only when there is more than one page.").
paged_select(Id, Items, Page_size, Columns, On_selected) ->
    {keyboard_widget, Id, fun(Wctx) ->
        All = Items(erlang:element(2, Wctx), erlang:element(5, Wctx)),
        Pages = page_count(erlang:length(All), Page_size),
        Page = clamp_page(current_page(erlang:element(3, Wctx)), Pages),
        Rows = begin
            _pipe = All,
            _pipe@1 = gleam@list:drop(_pipe, Page * Page_size),
            _pipe@2 = gleam@list:take(_pipe@1, Page_size),
            item_grid(_pipe@2, Id, Columns)
        end,
        lists:append(Rows, pager_row(Id, Page, Pages, erlang:element(4, Wctx)))
    end, fun(Wctx, Cmd, Arg) ->
        case Cmd of
            ~"pick" ->
                pick_or_ignore(Wctx, Cmd, Arg, Items, On_selected);

            _ ->
                Pages = page_count(erlang:length(Items(erlang:element(2, Wctx), erlang:element(5, Wctx))), Page_size),
                {ok, {store_updated, turn_page(erlang:element(3, Wctx), Cmd, Pages)}}
        end
    end, [], [action(Id, ~"pick"), action(Id, ~"prev"), action(Id, ~"next")]}.

-spec list_group(binary(), fun((BBHG, telega@context:context(BBHH, BBHI, BBHJ)) -> list(select_item())), list(item_action()), fun((BBHG, binary(), binary(), telega@context:context(BBHH, BBHI, BBHJ)) -> {ok, telega@dialog@types:dialog_action(BBHG)} | {error, BBHI})) -> telega@dialog@types:keyboard_widget(BBHG, BBHH, BBHI, BBHJ).
-doc(~" A row of buttons **per item** — the shape `select` cannot express, where
 every row acts on one thing: \"Edit / Delete\", \"▲ / ▼\", \"Book / Details\".

 A press calls `on_action` with the pressed action id and the item id.
 Callback data is `w:<widget_id>:<action_id>` carrying the item id as its
 argument, so keep both short (the 64-byte limit is checked on every
 render). Item ids the widget does not currently offer are ignored —
 callback data can be forged or come from an outdated message.

 ```gleam
 widget.list_group(
   id: \"bk\",
   items: fn(state: State, _ctx) {
     list.map(state.bookings, fn(b) { SelectItem(id: b.id, label: b.date) })
   },
   actions: [
     widget.ItemAction(\"open\", fn(item: SelectItem) { item.label }),
     widget.ItemAction(\"drop\", fn(_item) { \"🗑\" }),
   ],
   on_action: fn(state, action, item_id, _ctx) {
     case action {
       \"open\" -> Ok(types.Goto(\"details\", select_booking(state, item_id)))
       _ -> Ok(types.Stay(remove_booking(state, item_id)))
     }
   },
 )
 ```").
list_group(Id, Items, Actions, On_action) ->
    {keyboard_widget, Id, fun(Wctx) ->
        _pipe = Items(erlang:element(2, Wctx), erlang:element(5, Wctx)),
        gleam@list:map(_pipe, fun(Item) ->
            gleam@list:map(Actions, fun(Item_action) ->
                {action_arg_button, (erlang:element(3, Item_action))(Item), action(Id, erlang:element(2, Item_action)), erlang:element(2, Item)}
            end)
        end)
    end, fun(Wctx, Cmd, Arg) ->
        Known = gleam@list:any(Actions, fun(A) ->
            erlang:element(2, A) =:= Cmd
        end),
        case {Known, Arg} of
            {true, {some, Item_id}} ->
                case offers(Items, Wctx, Item_id) of
                    true ->
                        _pipe = On_action(erlang:element(2, Wctx), Cmd, Item_id, erlang:element(5, Wctx)),
                        gleam@result:map(_pipe, fun(_value) ->
                            {emit, _value}
                        end);

                    false ->
                        {ok, {store_updated, erlang:element(3, Wctx)}}
                end;

            {_, _} ->
                {ok, {store_updated, erlang:element(3, Wctx)}}
        end
    end, [], gleam@list:map(Actions, fun(A) ->
        action(Id, erlang:element(2, A))
    end)}.

-spec store_data_key(binary(), binary()) -> binary().
-doc(false).
store_data_key(Window_id, Widget_id) ->
    <<<<<<"__dialog_widget:"/utf8, Window_id/binary>>/binary, ":"/utf8>>/binary, Widget_id/binary>>.

-spec stash_stores(telega@scope:scope(), gleam@dict:dict(binary(), binary())) -> nil.
-doc(false).
stash_stores(Update_scope, Data) ->
    telega@scope:put(Update_scope, {key, ~"dialog/widget_stores"}, Data).

-spec clear_stash(telega@scope:scope()) -> nil.
-doc(false).
clear_stash(Update_scope) ->
    telega@scope:erase(Update_scope, {key, ~"dialog/widget_stores"}).

-spec stashed_stores(telega@scope:scope()) -> gleam@dict:dict(binary(), binary()).
stashed_stores(Update_scope) ->
    _pipe = telega@scope:get(Update_scope, {key, ~"dialog/widget_stores"}),
    gleam@result:unwrap(_pipe, maps:new()).

-spec widget_store(telega@context:context(any(), any(), any()), binary(), binary()) -> telega@dialog@types:widget_store().
-doc(~" Read a widget's store from inside a window render or handler. Returns an
 empty store when the widget has no state yet. Prefer the typed readers on
 top: `radio_value`, `multiselect_values`, `current_page`.").
widget_store(Ctx, Window_id, Widget_id) ->
    _pipe = stashed_stores(erlang:element(9, Ctx)),
    _pipe@1 = gleam_stdlib:map_get(_pipe, store_data_key(Window_id, Widget_id)),
    _pipe@2 = gleam@result:'try'(_pipe@1, fun(Raw) ->
        telega@dialog@types:decode_store(Raw)
    end),
    gleam@result:unwrap(_pipe@2, telega@dialog@types:new_store()).

-spec seed_store(telega@context:context(any(), any(), any()), binary(), binary(), telega@dialog@types:widget_store()) -> nil.
-doc(~" Seed a widget store for pure render tests — the runtime equivalent is the
 engine's automatic stash before user code. Seeds live in the context's
 scope, so pass the very `ctx` the render is about to receive.

 **Merges** into that scope's stash, so several widgets can be seeded for
 one render. A context built afresh starts empty; `reset_stores` clears one
 you keep reusing.").
seed_store(Ctx, Window_id, Widget_id, Store) ->
    Stores = gleam@dict:insert(stashed_stores(erlang:element(9, Ctx)), store_data_key(Window_id, Widget_id), telega@dialog@types:encode_store(Store)),
    telega@scope:put(erlang:element(9, Ctx), {key, ~"dialog/widget_stores"}, Stores).

-spec reset_stores(telega@context:context(any(), any(), any())) -> nil.
-doc(~" Drop everything `seed_store` put in this context's scope.").
reset_stores(Ctx) ->
    clear_stash(erlang:element(9, Ctx)).

-spec counter_value(telega@dialog@types:widget_store(), integer()) -> integer().
-doc(~" The number in a `counter` store, or `default` before the first press.").
counter_value(Store, Default) ->
    _pipe = telega@dialog@types:store_get(Store, ~"count"),
    _pipe@1 = gleam@option:then(_pipe, fun(Raw) ->
        gleam@option:from_result(gleam_stdlib:parse_int(Raw))
    end),
    gleam@option:unwrap(_pipe@1, Default).

-spec counter(binary(), integer(), integer(), integer(), integer()) -> telega@dialog@types:keyboard_widget(any(), any(), any(), any()).
-doc(~" A number the user nudges with `labels.decrement` / `labels.increment`,
 clamped to `min`…`max`. The value lives in the widget store; read it with
 `counter_value`, passing the same `initial`.

 ```gleam
 |> dialog.window_with_widgets(id: \"guests\", render:, on_action:, widgets: [
   widget.counter(id: \"n\", min: 1, max: 12, step: 1, initial: 2),
 ])

 // in the render or a handler:
 let guests =
   dialog.widget_store(ctx, window_id: \"guests\", widget_id: \"n\")
   |> widget.counter_value(default: 2)
 ```").
counter(Id, Min, Max, Step, Initial) ->
    {keyboard_widget, Id, fun(Wctx) ->
        Value = counter_value(erlang:element(3, Wctx), Initial),
        [[{action_button, erlang:element(10, erlang:element(4, Wctx)), action(Id, ~"dec")}, {action_button, erlang:integer_to_binary(Value), action(Id, ~"noop")}, {action_button, erlang:element(11, erlang:element(4, Wctx)), action(Id, ~"inc")}]]
    end, fun(Wctx, Cmd, _) ->
        Value = counter_value(erlang:element(3, Wctx), Initial),
        Next = case Cmd of
            ~"dec" ->
                Value - Step;

            ~"inc" ->
                Value + Step;

            _ ->
                Value
        end,
        Clamped = gleam@int:clamp(Next, Min, Max),
        {ok, {store_updated, telega@dialog@types:store_set(erlang:element(3, Wctx), ~"count", erlang:integer_to_binary(Clamped))}}
    end, [], [action(Id, ~"dec"), action(Id, ~"inc"), action(Id, ~"noop")]}.

-spec pad2(integer()) -> binary().
pad2(Value) ->
    _pipe = erlang:integer_to_binary(Value),
    gleam@string:pad_start(_pipe, 2, ~"0").

-spec date_within(gleam@time@calendar:date(), gleam@time@calendar:date(), gleam@time@calendar:date()) -> boolean().
date_within(Date, From, To) ->
    (gleam@time@calendar:naive_date_compare(Date, From) /= lt) andalso (gleam@time@calendar:naive_date_compare(Date, To) /= gt).

-spec parse_date(binary()) -> {ok, gleam@time@calendar:date()} | {error, nil}.
parse_date(Raw) ->
    case gleam@string:split(Raw, ~"-") of
        [Year, Month, Day] ->
            gleam@result:'try'(gleam_stdlib:parse_int(Year), fun(Year@1) ->
                gleam@result:'try'(gleam_stdlib:parse_int(Month), fun(Month@1) ->
                    gleam@result:'try'(gleam_stdlib:parse_int(Day), fun(Day@1) ->
                        gleam@result:'try'(gleam@time@calendar:month_from_int(Month@1), fun(Month@2) ->
                            Date = {date, Year@1, Month@2, Day@1},
                            case gleam@time@calendar:is_valid_date(Date) of
                                true ->
                                    {ok, Date};

                                false ->
                                    {error, nil}
                            end
                        end)
                    end)
                end)
            end);

        _ ->
            {error, nil}
    end.

-spec shift_month(telega@dialog@types:widget_store(), integer(), gleam@time@calendar:month(), integer(), gleam@time@calendar:date(), gleam@time@calendar:date()) -> telega@dialog@types:widget_result(any()).
shift_month(Store, Year, Month, By, From, To) ->
    Index = (((Year * 12) + gleam@time@calendar:month_to_int(Month)) - 1) + By,
    First = ((erlang:element(2, From) * 12) + gleam@time@calendar:month_to_int(erlang:element(3, From))) - 1,
    Last = ((erlang:element(2, To) * 12) + gleam@time@calendar:month_to_int(erlang:element(3, To))) - 1,
    Index@1 = gleam@int:clamp(Index, First, Last),
    {store_updated, telega@dialog@types:store_set(Store, ~"view", <<<<(erlang:integer_to_binary(Index@1 div 12))/binary, "-"/utf8>>/binary, (erlang:integer_to_binary((Index@1 rem 12) + 1))/binary>>)}.

-spec viewed_month(telega@dialog@types:widget_store(), gleam@time@calendar:date()) -> {integer(), gleam@time@calendar:month()}.
-doc(~" The month currently on screen: what the store remembers, or the month
 `from` falls in.").
viewed_month(Store, From) ->
    case telega@dialog@types:store_get(Store, ~"view") of
        {some, Raw} ->
            case gleam@string:split(Raw, ~"-") of
                [Year, Month] ->
                    case {gleam_stdlib:parse_int(Year), gleam_stdlib:parse_int(Month)} of
                        {{ok, Year@1}, {ok, Month@1}} ->
                            case gleam@time@calendar:month_from_int(Month@1) of
                                {ok, Month@2} ->
                                    {Year@1, Month@2};

                                {error, nil} ->
                                    {erlang:element(2, From), erlang:element(3, From)}
                            end;

                        {_, _} ->
                            {erlang:element(2, From), erlang:element(3, From)}
                    end;

                _ ->
                    {erlang:element(2, From), erlang:element(3, From)}
            end;

        none ->
            {erlang:element(2, From), erlang:element(3, From)}
    end.

-spec format_date(gleam@time@calendar:date()) -> binary().
format_date(Date) ->
    <<<<<<<<(erlang:integer_to_binary(erlang:element(2, Date)))/binary, "-"/utf8>>/binary, (pad2(gleam@time@calendar:month_to_int(erlang:element(3, Date))))/binary>>/binary, "-"/utf8>>/binary, (pad2(erlang:element(4, Date)))/binary>>.

-spec days_in_month(integer(), gleam@time@calendar:month()) -> integer().
days_in_month(Year, Month) ->
    case Month of
        january ->
            31;

        march ->
            31;

        may ->
            31;

        july ->
            31;

        august ->
            31;

        october ->
            31;

        december ->
            31;

        april ->
            30;

        june ->
            30;

        september ->
            30;

        november ->
            30;

        february ->
            case gleam@time@calendar:is_leap_year(Year) of
                true ->
                    29;

                false ->
                    28
            end
    end.

-spec weekday_index(integer(), gleam@time@calendar:month(), integer()) -> integer().
-doc(~" Zeller's congruence, shifted so Monday is 0 — the column a date sits in.").
weekday_index(Year, Month, Day) ->
    Month_number = gleam@time@calendar:month_to_int(Month),
    {Y, M} = case Month_number < 3 of
        true ->
            {Year - 1, Month_number + 12};

        false ->
            {Year, Month_number}
    end,
    K = Y rem 100,
    J = Y div 100,
    H = (((((Day + ((13 * (M + 1)) div 5)) + K) + (K div 4)) + (J div 4)) + (5 * J)) rem 7,
    (H + 5) rem 7.

-spec day_rows(binary(), integer(), gleam@time@calendar:month(), gleam@time@calendar:date(), gleam@time@calendar:date()) -> list(list(telega@dialog@types:dialog_button())).
-doc(~" Weeks of the month as button rows, Monday first, padded so the 1st sits
 under its weekday. Days outside `from`…`to` render as blanks.").
day_rows(Widget_id, Year, Month, From, To) ->
    Blank = {action_button, ~" ", action(Widget_id, ~"noop")},
    Leading = gleam@list:repeat(Blank, weekday_index(Year, Month, 1)),
    Days = begin
        _pipe = gleam@int:range(days_in_month(Year, Month), 0, [], fun(Acc, Day) ->
            [Day | Acc]
        end),
        gleam@list:map(_pipe, fun(Day) ->
            Date = {date, Year, Month, Day},
            case date_within(Date, From, To) of
                true ->
                    {action_arg_button, erlang:integer_to_binary(Day), action(Widget_id, ~"day"), format_date(Date)};

                false ->
                    Blank
            end
        end)
    end,
    _pipe@1 = lists:append(Leading, Days),
    gleam@list:sized_chunk(_pipe@1, 7).

-spec calendar(binary(), gleam@time@calendar:date(), gleam@time@calendar:date(), fun((BBKS, gleam@time@calendar:date(), telega@context:context(BBKT, BBKU, BBKV)) -> {ok, telega@dialog@types:dialog_action(BBKS)} | {error, BBKU})) -> telega@dialog@types:keyboard_widget(BBKS, BBKT, BBKU, BBKV).
-doc(~" A month grid of days with `‹`/`›` month navigation, bounded by `from`…`to`.

 Pressing a day calls `on_picked` with that date and emits whatever action
 it returns — usually a `Goto` or a `Stay` that stores the date in your own
 state. The displayed month lives in the widget store, so paging around does
 not touch the dialog state.

 ```gleam
 widget.calendar(
   id: \"date\",
   from: calendar.Date(2026, calendar.September, 1),
   to: calendar.Date(2026, calendar.December, 31),
   on_picked: fn(state, date, _ctx) { Ok(types.Goto(\"time\", with_date(state, date))) },
 )
 ```").
calendar(Id, From, To, On_picked) ->
    {keyboard_widget, Id, fun(Wctx) ->
        {Year, Month} = viewed_month(erlang:element(3, Wctx), From),
        Header = [{action_button, erlang:element(2, erlang:element(4, Wctx)), action(Id, ~"prev")}, {action_button, <<<<(gleam@time@calendar:month_to_string(Month))/binary, " "/utf8>>/binary, (erlang:integer_to_binary(Year))/binary>>, action(Id, ~"noop")}, {action_button, erlang:element(3, erlang:element(4, Wctx)), action(Id, ~"next")}],
        Weekdays = gleam@list:map(erlang:element(12, erlang:element(4, Wctx)), fun(_capture) ->
            {action_button, _capture, action(Id, ~"noop")}
        end),
        [Header, Weekdays | day_rows(Id, Year, Month, From, To)]
    end, fun(Wctx, Cmd, Arg) ->
        {Year, Month} = viewed_month(erlang:element(3, Wctx), From),
        case {Cmd, Arg} of
            {~"prev", _} ->
                {ok, shift_month(erlang:element(3, Wctx), Year, Month, -1, From, To)};

            {~"next", _} ->
                {ok, shift_month(erlang:element(3, Wctx), Year, Month, 1, From, To)};

            {~"day", {some, Raw}} ->
                case parse_date(Raw) of
                    {ok, Date} ->
                        case date_within(Date, From, To) of
                            true ->
                                _pipe = On_picked(erlang:element(2, Wctx), Date, erlang:element(5, Wctx)),
                                gleam@result:map(_pipe, fun(_value) ->
                                    {emit, _value}
                                end);

                            false ->
                                {ok, {store_updated, erlang:element(3, Wctx)}}
                        end;

                    {error, nil} ->
                        {ok, {store_updated, erlang:element(3, Wctx)}}
                end;

            {_, _} ->
                {ok, {store_updated, erlang:element(3, Wctx)}}
        end
    end, [], [action(Id, ~"prev"), action(Id, ~"next"), action(Id, ~"noop"), action(Id, ~"day")]}.

