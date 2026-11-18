-module(telega@dialog).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new/5, string_codec/0, json_codec/2, window/4, window_with_input/5, window_with_widgets/5, with_data/2, window_with_data/5, subdialog/3, on_sub_result/4, on_message/3, with_show_mode/2, with_window_show_mode/3, initial/2, on_done/2, with_ttl/2, with_labels/2, build/1, state_encoder/1, compiled/1, attach/2, attach_on_command/3, start/3, caller/1, refresh/3, return_to_caller/2, restart/3, widget_store/3, alert/2, toast/2]).
-export_type([dialog/4, sub_attachment/3, dialog_builder/4]).
-moduledoc(~" # Declarative dialogs

 A dialog is a set of windows; a window is a pure render function plus
 event handlers. The engine renders everything into **one live message**
 (edit-or-send, including text ↔ media transitions — see
 `telega/dialog/render`), parses button callback data itself, keeps a
 navigation stack with `Back`, and persists all state in a `FlowStorage` —
 the dialog survives restarts with any persistent backend
 (Postgres/SQLite/Redis).

 Dialogs compile to `telega/flow` state machines: a window is a step,
 navigation is a flow action, delivery of callbacks/text into the active
 window is the flow registry's wait-token auto-resume. Nothing here needs
 a dedicated router route.

 Full guide (positioning vs conversations/flows/menu builder, widgets,
 sub-dialogs, i18n, testing):
 [docs/dialogs.md](https://hexdocs.pm/telega/docs/dialogs.html).

 ## Quick start

 ```gleam
 import telega/dialog
 import telega/dialog/types.{ActionButton, RenderedWindow}
 import telega/flow/registry as flow_registry
 import telega/flow/storage as flow_storage
 import telega/format

 fn render_menu(state: MyState, _ctx) -> RenderedWindow {
   RenderedWindow(
     text: format.build() |> format.bold_text(\"Settings\") |> format.to_formatted(),
     buttons: [[ActionButton(\"Name\", \"name\")], [ActionButton(\"Done\", \"done\")]],
     media: None,
   )
 }

 fn handle_menu(state, event: types.ActionEvent, _ctx) {
   case event.action_id {
     \"name\" -> Ok(types.Goto(\"name\", state))
     \"done\" -> Ok(types.Done(state))
     _ -> Ok(types.Stay(state))
   }
 }

 let assert Ok(settings) =
   dialog.new(
     id: \"settings\",
     storage: flow_storage,
     initial_state: fn(_ctx) { MyState(name: \"\") },
     encode_state: encode_my_state,
     decode_state: decode_my_state,
   )
   |> dialog.window(id: \"menu\", render: render_menu, on_action: handle_menu)
   |> dialog.window_with_input(id: \"name\", render:, on_action:, on_text:)
   |> dialog.initial(\"menu\")
   |> dialog.on_done(save_settings)
   |> dialog.build()

 let registry =
   flow_registry.new_registry()
   |> dialog.attach_on_command(\"settings\", settings)
   |> flow_registry.register_cancel_command(\"cancel\")

 let router = flow_registry.apply_to_router(router, registry)
 ```

 ## Behavior notes

 - **One live instance** per `(dialog, chat, user)`: a repeated start
   command resumes (re-renders) the current dialog instead of opening a
   second one. Use `restart` for a hard reset.
 - **The dialog is modal**: while it waits for a callback, plain text
   messages are swallowed (the window is re-rendered). Commands still
   reach the router — register a `/cancel` via
   `flow_registry.register_cancel_command`.
 - **Widgets**: `window_with_widgets` attaches managed keyboards from
   `telega/dialog/widget` (pager, select, radio, multiselect,
   paged_select) — the engine renders their rows, handles their callbacks
   and persists their state; read selections with `widget_store`.
 - **Sub-dialogs**: `subdialog` attaches another built dialog (its state
   type may differ); any window starts it with `StartSub(sub_id, args,
   state)` and receives its exported result in `on_sub_result`. The sub
   shares the live message and the parent's storage/TTL/labels; `Back` on
   its first window cancels it; nesting is one level deep.
 - **Stale buttons**: a press on an outdated dialog message (an old
   window, or an old copy of the live message) answers with `labels.stale`
   and does nothing. Presses on messages of an already **finished** dialog
   are answered the same way by a fallback that `attach` registers
   automatically.
 - **Errors**: user handler errors are logged, emit
   `telemetry.dialog_error` telemetry and re-render the current
   window; failed renders (API errors, over-64-byte callback data) are
   logged loudly and keep the dialog alive.").

-opaque dialog(BOMV, BOMW, BOMX, BOMY) :: {dialog, telega@dialog@engine:compiled_dialog(BOMW, BOMX, BOMY), fun((BOMV) -> binary()), fun((telega@context:context(BOMW, BOMX, BOMY), binary()) -> BOMV)}.

-type sub_attachment(BOMZ, BONA, BONB) :: {sub_attachment, binary(), list(telega@dialog@types:window(binary(), BOMZ, BONA, BONB)), binary(), fun((telega@context:context(BOMZ, BONA, BONB), binary(), gleam@dict:dict(binary(), binary())) -> binary()), list({binary(), telega@dialog@engine:compiled_sub(BOMZ, BONA, BONB)})}.

-opaque dialog_builder(BONC, BOND, BONE, BONF) :: {dialog_builder, binary(), list(telega@dialog@types:window(BONC, BOND, BONE, BONF)), gleam@option:option(binary()), fun((telega@context:context(BOND, BONE, BONF)) -> BONC), fun((BONC) -> binary()), fun((binary()) -> {ok, BONC} | {error, nil}), gleam@option:option(fun((BONC, telega@context:context(BOND, BONE, BONF)) -> {ok, telega@context:context(BOND, BONE, BONF)} | {error, BONE})), list(sub_attachment(BOND, BONE, BONF)), list({binary(), binary(), fun((BONC, binary(), telega@context:context(BOND, BONE, BONF)) -> {ok, telega@dialog@types:dialog_action(BONC)} | {error, BONE})}), list({binary(), fun((BONC, telega@dialog@types:message_input(), telega@context:context(BOND, BONE, BONF)) -> {ok, telega@dialog@types:dialog_action(BONC)} | {error, BONE})}), list({binary(), telega@dialog@types:show_mode()}), telega@flow@types:flow_storage(BONE), gleam@option:option(integer()), fun((telega@context:context(BOND, BONE, BONF)) -> telega@dialog@types:labels()), telega@dialog@types:show_mode()}.

-spec new(binary(), telega@flow@types:flow_storage(BONG), fun((telega@context:context(BONI, BONG, BONJ)) -> BONN), fun((BONN) -> binary()), fun((binary()) -> {ok, BONN} | {error, nil})) -> dialog_builder(BONN, BONI, BONG, BONJ).
-doc(~" Start building a dialog. `encode_state`/`decode_state` serialize the
 user state for persistence (precedent: session serialization); for simple
 states see `string_codec` and `json_codec`.

 `initial_state` receives the `Context`, so a dialog can open on state seeded
 from the session, the injected dependencies or the sender — a form
 pre-filled from the user's profile, say.").
new(Id, Storage, Initial_state, Encode_state, Decode_state) ->
    {dialog_builder, Id, [], none, Initial_state, Encode_state, Decode_state, none, [], [], [], [], Storage, none, fun(_) ->
        telega@dialog@types:default_labels()
    end, edit_live}.

-spec string_codec() -> {fun((binary()) -> binary()), fun((binary()) -> {ok, binary()} | {error, nil})}.
-doc(~" Codec pair for a plain `String` state:
 `let #(encode, decode) = dialog.string_codec()`.").
string_codec() ->
    {fun(State) ->
        State
    end, fun(Raw) ->
        {ok, Raw}
    end}.

-spec json_codec(fun((BONW) -> gleam@json:json()), gleam@dynamic@decode:decoder(BONW)) -> {fun((BONW) -> binary()), fun((binary()) -> {ok, BONW} | {error, nil})}.
-doc(~" Codec pair from a JSON encoder + decoder:
 `let #(encode, decode) = dialog.json_codec(encode_settings, settings_decoder())`.").
json_codec(Encoder, Decoder) ->
    {fun(State) ->
        gleam@json:to_string(Encoder(State))
    end, fun(Raw) ->
        _pipe = gleam@json:parse(Raw, Decoder),
        gleam@result:replace_error(_pipe, nil)
    end}.

-spec add_window(dialog_builder(BOSJ, BOSK, BOSL, BOSM), telega@dialog@types:window(BOSJ, BOSK, BOSL, BOSM)) -> dialog_builder(BOSJ, BOSK, BOSL, BOSM).
add_window(Builder, Window) ->
    {dialog_builder, erlang:element(2, Builder), [Window | erlang:element(3, Builder)], erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder)}.

-spec window(dialog_builder(BOOA, BOOB, BOOC, BOOD), binary(), fun((BOOA, telega@context:context(BOOB, BOOC, BOOD)) -> telega@dialog@types:rendered_window()), fun((BOOA, telega@dialog@types:action_event(), telega@context:context(BOOB, BOOC, BOOD)) -> {ok, telega@dialog@types:dialog_action(BOOA)} | {error, BOOC})) -> dialog_builder(BOOA, BOOB, BOOC, BOOD).
-doc(~" Add a window that only reacts to button presses. Text sent to it is
 swallowed with a re-render.").
window(Builder, Id, Render, On_action) ->
    add_window(Builder, {window, Id, Render, On_action, none, none, [], maps:new(), none}).

-spec window_with_input(dialog_builder(BOOV, BOOW, BOOX, BOOY), binary(), fun((BOOV, telega@context:context(BOOW, BOOX, BOOY)) -> telega@dialog@types:rendered_window()), fun((BOOV, telega@dialog@types:action_event(), telega@context:context(BOOW, BOOX, BOOY)) -> {ok, telega@dialog@types:dialog_action(BOOV)} | {error, BOOX}), fun((BOOV, binary(), telega@context:context(BOOW, BOOX, BOOY)) -> {ok, telega@dialog@types:dialog_action(BOOV)} | {error, BOOX})) -> dialog_builder(BOOV, BOOW, BOOX, BOOY).
-doc(~" Add a window that also accepts text input (e.g. \"enter your name\").").
window_with_input(Builder, Id, Render, On_action, On_text) ->
    add_window(Builder, {window, Id, Render, On_action, {some, On_text}, none, [], maps:new(), none}).

-spec window_with_widgets(dialog_builder(BOPW, BOPX, BOPY, BOPZ), binary(), fun((BOPW, telega@context:context(BOPX, BOPY, BOPZ)) -> telega@dialog@types:rendered_window()), fun((BOPW, telega@dialog@types:action_event(), telega@context:context(BOPX, BOPY, BOPZ)) -> {ok, telega@dialog@types:dialog_action(BOPW)} | {error, BOPY}), list(telega@dialog@types:keyboard_widget(BOPW, BOPX, BOPY, BOPZ))) -> dialog_builder(BOPW, BOPX, BOPY, BOPZ).
-doc(~" Add a window with managed keyboard widgets (see `telega/dialog/widget`).
 Widget button rows are appended after the window's own buttons and their
 events are handled by the widgets themselves, bypassing `on_action`.

 ```gleam
 |> dialog.window_with_widgets(id: \"fruits\", render:, on_action:, widgets: [
   widget.multiselect(id: \"f\", items: fruit_items, min: 1, max: 3,
     done: \"confirm\"),
 ])
 ```").
window_with_widgets(Builder, Id, Render, On_action, Widgets) ->
    add_window(Builder, {window, Id, Render, On_action, none, none, Widgets, maps:new(), none}).

-spec with_data(fun((BORV, telega@context:context(BORW, BORX, BORY)) -> BOSC), fun((BORV, BOSC, telega@context:context(BORW, BORX, BORY)) -> telega@dialog@types:rendered_window())) -> fun((BORV, telega@context:context(BORW, BORX, BORY)) -> telega@dialog@types:rendered_window()).
-doc(~" The getter pattern as a plain render function, for the window constructors
 that take other handlers too:

 ```gleam
 |> dialog.window_with_input(
   id: \"search\",
   render: dialog.with_data(load: recent_queries, render: search_window),
   on_action:,
   on_text:,
 )
 ```").
with_data(Load, Render) ->
    fun(State, Ctx) ->
        Render(State, Load(State, Ctx), Ctx)
    end.

-spec window_with_data(dialog_builder(BOQW, BOQX, BOQY, BOQZ), binary(), fun((BOQW, telega@context:context(BOQX, BOQY, BOQZ)) -> BORH), fun((BOQW, BORH, telega@context:context(BOQX, BOQY, BOQZ)) -> telega@dialog@types:rendered_window()), fun((BOQW, telega@dialog@types:action_event(), telega@context:context(BOQX, BOQY, BOQZ)) -> {ok, telega@dialog@types:dialog_action(BOQW)} | {error, BOQY})) -> dialog_builder(BOQW, BOQX, BOQY, BOQZ).
-doc(~" Add a window that renders from data it does not keep in state — the
 getter pattern.

 `load` is the half that reads the world (a booking row, the user's open
 orders, a price from an injected service); `render` stays a pure function
 of `(state, data)` and can be snapshot-tested by handing it data made up
 on the spot. Together they are exactly the `render` of
 [`window`](#window), so nothing else about the window changes.

 `load` runs on **every** render of the window — the first one and each
 re-render after a press — so keep it to one cheap read, and put anything
 expensive in `state` or `dependencies` instead.

 ```gleam
 |> dialog.window_with_data(
   id: \"orders\",
   load: fn(_state, ctx) { db.open_orders(ctx.dependencies.db, ctx.update.from_id) },
   render: fn(_state, orders, _ctx) { order_list(orders) },
   on_action:,
 )
 ```

 To give a window with text input or widgets the same treatment, pass
 [`with_data`](#with_data) as their `render`.").
window_with_data(Builder, Id, Load, Render, On_action) ->
    window(Builder, Id, with_data(Load, Render), On_action).

-spec decode_or_initial(dialog_builder(BOZA, BOZB, BOZC, BOZD)) -> fun((telega@context:context(BOZB, BOZC, BOZD), binary()) -> BOZA).
-doc(~" Decode with a logged fallback to the initial state — a codec mismatch
 (e.g. a state shape change after a deploy) must not kill the dialog.").
decode_or_initial(Builder) ->
    {dialog_builder, Id, _, _, Initial_state, _, Decode_state, _, _, _, _, _, _, _, _, _} = Builder,
    fun(Ctx, Raw) ->
        case Decode_state(Raw) of
            {ok, State} ->
                State;

            {error, nil} ->
                logging:log(warning, <<<<"[dialog:"/utf8, Id/binary>>/binary, "] failed to decode state, falling back to initial"/utf8>>),
                Initial_state(Ctx)
        end
    end.

-spec subdialog(dialog_builder(BOSZ, BOTA, BOTB, BOTC), dialog(BOTH, BOTA, BOTB, BOTC), fun((BOSZ, gleam@dict:dict(binary(), binary())) -> BOTH)) -> dialog_builder(BOSZ, BOTA, BOTB, BOTC).
-doc(~" Attach a built dialog as a **sub-dialog**, startable from any window via
 `StartSub(sub_id, args, state)` (the sub id is the attached dialog's id).
 The sub takes over the live dialog message; its `Done` hands control back
 to the window that started it (see `on_sub_result`).

 Nesting is **transitive**: a dialog that has sub-dialogs of its own can be
 attached, and its whole tree is flattened into this dialog's namespace
 (`<sub>.<inner>.<window>`). At runtime the entered dialogs form a stack —
 each `Done` or boundary `Back` pops one level.

 - `init` builds the sub's starting state from the parent state and the
   `StartSub` args.
 - `result` exports the sub's final state as the dict handed to the parent
   window's `on_sub_result`; prefix the keys with the sub id by convention
   (`\"address.city\"`) to keep them collision-free.

 The attached dialog's own `storage`, `ttl`, `labels` and `on_done` are
 ignored while it runs as a sub — the parent's apply. A `Back` on the
 sub's first window cancels the sub (returns without a result).").
subdialog(Builder, Sub, Init) ->
    Parent_decode = decode_or_initial(Builder),
    Attachment = {sub_attachment, erlang:element(2, erlang:element(2, Sub)), maps:values(erlang:element(3, erlang:element(2, Sub))), erlang:element(4, erlang:element(2, Sub)), fun(Ctx, Parent_raw, Args) ->
        (erlang:element(3, Sub))(Init(Parent_decode(Ctx, Parent_raw), Args))
    end, maps:to_list(erlang:element(7, erlang:element(2, Sub)))},
    {dialog_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), [Attachment | erlang:element(9, Builder)], erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder)}.

-spec on_sub_result(dialog_builder(BOTS, BOTT, BOTU, BOTV), binary(), dialog(BOUA, BOTT, BOTU, BOTV), fun((BOTS, BOUA, telega@context:context(BOTT, BOTU, BOTV)) -> {ok, telega@dialog@types:dialog_action(BOTS)} | {error, BOTU})) -> dialog_builder(BOTS, BOTT, BOTU, BOTV).
-doc(~" Handle what a sub-dialog started from `window` came back with.

 The handler receives the window's state and `sub`'s **final state, in
 `sub`'s own type** — passing the sub itself is what lets the decoding
 happen here rather than in a hand-written codec. It returns the next
 action, `Stay` re-rendering the window with whatever it learned:

 ```gleam
 |> dialog.on_sub_result(window: \"confirm\", sub: address_dialog, handler:
   fn(state, address: Address, _ctx) {
     Ok(types.Stay(State(..state, address: Some(address.line))))
   })
 ```

 Registered per `#(window, sub)`: one window can start several sub-dialogs
 and react to each in its own type. A sub with no handler for the window it
 returned to simply re-renders that window. `build()` rejects a handler for
 an unknown window or for a sub that is not attached — either way it could
 never run.").
on_sub_result(Builder, Window, Sub, Handler) ->
    Decode_sub = erlang:element(4, Sub),
    {dialog_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), [{Window, erlang:element(2, erlang:element(2, Sub)), fun(State, Sub_raw, Ctx) ->
        Handler(State, Decode_sub(Ctx, Sub_raw), Ctx)
    end} | erlang:element(10, Builder)], erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder)}.

-spec on_message(dialog_builder(BOUP, BOUQ, BOUR, BOUS), binary(), fun((BOUP, telega@dialog@types:message_input(), telega@context:context(BOUQ, BOUR, BOUS)) -> {ok, telega@dialog@types:dialog_action(BOUP)} | {error, BOUR})) -> dialog_builder(BOUP, BOUQ, BOUR, BOUS).
-doc(~" Accept non-text messages (a photo, a location, a voice note) on `window`.

 Without it the engine politely ignores them and re-renders. The classified
 input is in `MessageInput`; the raw update stays on `ctx.update`.

 ```gleam
 |> dialog.on_message(window: \"avatar\", handler: fn(state, input, _ctx) {
   case input {
     types.PhotoMessage(file_ids: [best, ..]) -> Ok(types.Goto(\"confirm\", best))
     _ -> Ok(types.Stay(state))
   }
 })
 ```").
on_message(Builder, Window, Handler) ->
    {dialog_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), [{Window, Handler} | erlang:element(11, Builder)], erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder)}.

-spec with_show_mode(dialog_builder(BOVH, BOVI, BOVJ, BOVK), telega@dialog@types:show_mode()) -> dialog_builder(BOVH, BOVI, BOVJ, BOVK).
-doc(~" Choose when the dialog replaces its live message instead of editing it.

 The default (`EditLive`) always edits, which is right for button presses.
 A dialog with text-input windows wants `ResendOnUserMessage`: after the
 user types, an edited window is scrolled *above* their message and easy to
 miss, so the window is resent below it instead.

 ```gleam
 |> dialog.with_show_mode(types.ResendOnUserMessage)
 ```").
with_show_mode(Builder, Mode) ->
    {dialog_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), Mode}.

-spec with_window_show_mode(dialog_builder(BOVT, BOVU, BOVV, BOVW), binary(), telega@dialog@types:show_mode()) -> dialog_builder(BOVT, BOVU, BOVV, BOVW).
-doc(~" Override the dialog's show mode for one window.

 A dialog that edits in place is usually right, but a single window that
 asks the user to type wants its answer resent below what they typed:

 ```gleam
 |> dialog.with_window_show_mode(
   window: \"name\",
   mode: types.ResendOnUserMessage,
 )
 ```

 `build()` rejects an unknown window id. For one render only, a handler can
 override both with `types.Shown(mode, action)`.").
with_window_show_mode(Builder, Window, Mode) ->
    {dialog_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), [{Window, Mode} | erlang:element(12, Builder)], erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder)}.

-spec initial(dialog_builder(BOWF, BOWG, BOWH, BOWI), binary()) -> dialog_builder(BOWF, BOWG, BOWH, BOWI).
-doc(~" Set the window the dialog opens with.").
initial(Builder, Window_id) ->
    {dialog_builder, erlang:element(2, Builder), erlang:element(3, Builder), {some, Window_id}, erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder)}.

-spec on_done(dialog_builder(BOWR, BOWS, BOWT, BOWU), fun((BOWR, telega@context:context(BOWS, BOWT, BOWU)) -> {ok, telega@context:context(BOWS, BOWT, BOWU)} | {error, BOWT})) -> dialog_builder(BOWR, BOWS, BOWT, BOWU).
-doc(~" Called when a window returns `Done`: receives the final state. The live
 message keeps its text but loses the keyboard.").
on_done(Builder, Handler) ->
    {dialog_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), {some, Handler}, erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder)}.

-spec with_ttl(dialog_builder(BOXL, BOXM, BOXN, BOXO), integer()) -> dialog_builder(BOXL, BOXM, BOXN, BOXO).
-doc(~" Expire the dialog after `ms` milliseconds (lazy check on next event).").
with_ttl(Builder, Ms) ->
    {dialog_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), {some, Ms}, erlang:element(15, Builder), erlang:element(16, Builder)}.

-spec with_labels(dialog_builder(BOXX, BOXY, BOXZ, BOYA), fun((telega@context:context(BOXY, BOXZ, BOYA)) -> telega@dialog@types:labels())) -> dialog_builder(BOXX, BOXY, BOXZ, BOYA).
-doc(~" Localize engine-generated texts (stale-button notice, widget labels).
 The factory receives the update's `Context`, so `telega_i18n.t` works:
 `dialog.with_labels(builder, fn(ctx) { labels_from_i18n(ctx) })`.").
with_labels(Builder, Labels) ->
    {dialog_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), Labels, erlang:element(16, Builder)}.

-spec namespaced_id(binary(), binary()) -> binary().
namespaced_id(Sub_id, Window_id) ->
    <<<<Sub_id/binary, "."/utf8>>/binary, Window_id/binary>>.

-spec namespaced_subs(sub_attachment(BPFP, BPFQ, BPFR)) -> list({binary(), telega@dialog@engine:compiled_sub(BPFP, BPFQ, BPFR)}).
-doc(~" One sub attachment contributes itself plus every sub it attaches, each
 re-keyed under this sub's namespace: `<sub>.<inner>`. Ids stay unique
 however deep the tree goes, and the engine keeps looking subs up by the
 same path `StartSub` carries.").
namespaced_subs(Sub) ->
    Own = {erlang:element(2, Sub), {compiled_sub, erlang:element(2, Sub), namespaced_id(erlang:element(2, Sub), erlang:element(4, Sub)), erlang:element(5, Sub)}},
    Inner = gleam@list:map(erlang:element(6, Sub), fun(Entry) ->
        {Key, Compiled} = Entry,
        Key@1 = namespaced_id(erlang:element(2, Sub), Key),
        {Key@1, {compiled_sub, Key@1, namespaced_id(erlang:element(2, Sub), erlang:element(3, Compiled)), erlang:element(4, Compiled)}}
    end),
    [Own | Inner].

-spec namespace_action(binary(), telega@dialog@types:dialog_action(binary())) -> telega@dialog@types:dialog_action(binary()).
-doc(~" Re-key an (already erased) sub-dialog window under the sub namespace and
 map its navigation targets into it.").
namespace_action(Namespace, Action) ->
    case Action of
        {goto, Window_id, State} ->
            {goto, namespaced_id(Namespace, Window_id), State};

        {start_sub, Sub_id, Args, State@1} ->
            {start_sub, namespaced_id(Namespace, Sub_id), Args, State@1};

        {shown, Mode, Action@1} ->
            {shown, Mode, namespace_action(Namespace, Action@1)};

        Other ->
            Other
    end.

-spec namespace_window(binary(), telega@dialog@types:window(binary(), BPGB, BPGC, BPGD)) -> telega@dialog@types:window(binary(), BPGB, BPGC, BPGD).
namespace_window(Namespace, Window) ->
    Map_action = fun(_capture) ->
        namespace_action(Namespace, _capture)
    end,
    {window, namespaced_id(Namespace, erlang:element(2, Window)), erlang:element(3, Window), fun(Raw, Event, Ctx) ->
        _pipe = (erlang:element(4, Window))(Raw, Event, Ctx),
        gleam@result:map(_pipe, Map_action)
    end, gleam@option:map(erlang:element(5, Window), fun(On_text) ->
        fun(Raw, Text, Ctx) ->
            _pipe = On_text(Raw, Text, Ctx),
            gleam@result:map(_pipe, Map_action)
        end
    end), gleam@option:map(erlang:element(6, Window), fun(On_message) ->
        fun(Raw, Input, Ctx) ->
            _pipe = On_message(Raw, Input, Ctx),
            gleam@result:map(_pipe, Map_action)
        end
    end), gleam@list:map(erlang:element(7, Window), fun(Widget_item) ->
        {keyboard_widget, erlang:element(2, Widget_item), erlang:element(3, Widget_item), fun(Wctx, Cmd, Arg) ->
            _pipe = (erlang:element(4, Widget_item))(Wctx, Cmd, Arg),
            gleam@result:map(_pipe, fun(Widget_result) ->
                case Widget_result of
                    {emit, Action} ->
                        {emit, Map_action(Action)};

                    Other ->
                        Other
                end
            end)
        end, gleam@list:map(erlang:element(5, Widget_item), fun(_capture) ->
            namespaced_id(Namespace, _capture)
        end), erlang:element(6, Widget_item)}
    end), begin
        _pipe = erlang:element(8, Window),
        _pipe@1 = maps:to_list(_pipe),
        _pipe@2 = gleam@list:map(_pipe@1, fun(Entry) ->
            {Sub_id, Handler} = Entry,
            {namespaced_id(Namespace, Sub_id), fun(Raw, Sub_raw, Ctx) ->
                _pipe@3 = Handler(Raw, Sub_raw, Ctx),
                gleam@result:map(_pipe@3, Map_action)
            end}
        end),
        maps:from_list(_pipe@2)
    end, erlang:element(9, Window)}.

-spec erase_action(telega@dialog@types:dialog_action(BPEI), fun((BPEI) -> binary())) -> telega@dialog@types:dialog_action(binary()).
erase_action(Action, Encode) ->
    case Action of
        {stay, State} ->
            {stay, Encode(State)};

        {goto, Window_id, State@1} ->
            {goto, Window_id, Encode(State@1)};

        {back, State@2} ->
            {back, Encode(State@2)};

        {done, State@3} ->
            {done, Encode(State@3)};

        {start_sub, Sub_id, Args, State@4} ->
            {start_sub, Sub_id, Args, Encode(State@4)};

        {shown, Mode, Action@1} ->
            {shown, Mode, erase_action(Action@1, Encode)}
    end.

-spec typed_widget_ctx(telega@dialog@types:widget_ctx(binary(), BPFA, BPFB, BPFC), fun((telega@context:context(BPFA, BPFB, BPFC), binary()) -> BPFK)) -> telega@dialog@types:widget_ctx(BPFK, BPFA, BPFB, BPFC).
typed_widget_ctx(Wctx, Decode) ->
    {widget_ctx, Decode(erlang:element(5, Wctx), erlang:element(2, Wctx)), erlang:element(3, Wctx), erlang:element(4, Wctx), erlang:element(5, Wctx)}.

-spec erase_widget(telega@dialog@types:keyboard_widget(BPEL, BPEM, BPEN, BPEO), fun((BPEL) -> binary()), fun((telega@context:context(BPEM, BPEN, BPEO), binary()) -> BPEL)) -> telega@dialog@types:keyboard_widget(binary(), BPEM, BPEN, BPEO).
erase_widget(Widget_item, Encode, Decode) ->
    {keyboard_widget, erlang:element(2, Widget_item), fun(Wctx) ->
        (erlang:element(3, Widget_item))(typed_widget_ctx(Wctx, Decode))
    end, fun(Wctx, Cmd, Arg) ->
        _pipe = (erlang:element(4, Widget_item))(typed_widget_ctx(Wctx, Decode), Cmd, Arg),
        gleam@result:map(_pipe, fun(Widget_result) ->
            case Widget_result of
                {store_updated, Store} ->
                    {store_updated, Store};

                {emit, Action} ->
                    {emit, erase_action(Action, Encode)}
            end
        end)
    end, erlang:element(5, Widget_item), erlang:element(6, Widget_item)}.

-spec erase_window(telega@dialog@types:window(BPDT, BPDU, BPDV, BPDW), fun((BPDT) -> binary()), fun((telega@context:context(BPDU, BPDV, BPDW), binary()) -> BPDT)) -> telega@dialog@types:window(binary(), BPDU, BPDV, BPDW).
erase_window(Window, Encode, Decode) ->
    {window, erlang:element(2, Window), fun(Raw, Ctx) ->
        (erlang:element(3, Window))(Decode(Ctx, Raw), Ctx)
    end, fun(Raw, Event, Ctx) ->
        _pipe = (erlang:element(4, Window))(Decode(Ctx, Raw), Event, Ctx),
        gleam@result:map(_pipe, fun(_capture) ->
            erase_action(_capture, Encode)
        end)
    end, gleam@option:map(erlang:element(5, Window), fun(On_text) ->
        fun(Raw, Text, Ctx) ->
            _pipe = On_text(Decode(Ctx, Raw), Text, Ctx),
            gleam@result:map(_pipe, fun(_capture) ->
                erase_action(_capture, Encode)
            end)
        end
    end), gleam@option:map(erlang:element(6, Window), fun(On_message) ->
        fun(Raw, Input, Ctx) ->
            _pipe = On_message(Decode(Ctx, Raw), Input, Ctx),
            gleam@result:map(_pipe, fun(_capture) ->
                erase_action(_capture, Encode)
            end)
        end
    end), gleam@list:map(erlang:element(7, Window), fun(_capture) ->
        erase_widget(_capture, Encode, Decode)
    end), gleam@dict:map_values(erlang:element(8, Window), fun(_, Handler) ->
        fun(Raw, Sub_raw, Ctx) ->
            _pipe = Handler(Decode(Ctx, Raw), Sub_raw, Ctx),
            gleam@result:map(_pipe, fun(_capture) ->
                erase_action(_capture, Encode)
            end)
        end
    end), erlang:element(9, Window)}.

-spec require(boolean(), telega@dialog@types:dialog_build_error(), fun(() -> {ok, BPDO} | {error, telega@dialog@types:dialog_build_error()})) -> {ok, BPDO} | {error, telega@dialog@types:dialog_build_error()}.
require(Condition, Build_error, Continue) ->
    gleam@bool:guard(not Condition, {error, Build_error}, Continue).

-spec validate_budget(binary(), binary(), binary()) -> {ok, nil} | {error, telega@dialog@types:dialog_build_error()}.
-doc(~" Measure the callback-data budget through the very function that packs it
 at render time (`render.callback_data`), so build-time validation and
 runtime packing can never diverge.").
validate_budget(Dialog_id, Window_id, Action_id) ->
    Bytes = erlang:byte_size(telega@dialog@render:callback_data(Dialog_id, Window_id, Action_id, none)),
    require(Bytes =< 64, {callback_data_too_long, Window_id, Action_id, Bytes}, fun() ->
        {ok, nil}
    end).

-spec validate_subs(binary(), list(sub_attachment(any(), any(), any()))) -> {ok, nil} | {error, telega@dialog@types:dialog_build_error()}.
-doc(~" Sub-dialog attachments: unique ids, one nesting level, and the re-checked
 64-byte budget — the sub was validated against its own dialog id, but at
 runtime its buttons carry the parent id plus the `<sub_id>.` prefix.").
validate_subs(Dialog_id, Subs) ->
    gleam@result:'try'(gleam@list:try_fold(Subs, gleam@set:new(), fun(Seen, Sub) ->
        require(not gleam@set:contains(Seen, erlang:element(2, Sub)), {duplicate_sub_dialog_id, erlang:element(2, Sub)}, fun() ->
            gleam@result:'try'(gleam@list:try_each(erlang:element(3, Sub), fun(Window) ->
                Namespaced = namespaced_id(erlang:element(2, Sub), erlang:element(2, Window)),
                gleam@result:'try'(validate_budget(Dialog_id, Namespaced, ~"x"), fun(_use0) ->
                    nil = _use0,
                    gleam@list:try_each(erlang:element(7, Window), fun(Widget) ->
                        gleam@list:try_each(erlang:element(6, Widget), fun(_capture) ->
                            validate_budget(Dialog_id, Namespaced, _capture)
                        end)
                    end)
                end)
            end), fun(_use0) ->
                nil = _use0,
                {ok, gleam@set:insert(Seen, erlang:element(2, Sub))}
            end)
        end)
    end), fun(_) ->
        {ok, nil}
    end).

-spec validate_widget_targets(list(telega@dialog@types:window(any(), any(), any(), any()))) -> {ok, nil} | {error, telega@dialog@types:dialog_build_error()}.
-doc(~" Widget `Goto` targets (e.g. a multiselect's `done` window) must reference
 existing windows; checked once all windows are known.").
validate_widget_targets(Windows) ->
    Window_ids = gleam@set:from_list(gleam@list:map(Windows, fun(Window) ->
        erlang:element(2, Window)
    end)),
    gleam@list:try_each(Windows, fun(Window) ->
        gleam@list:try_each(erlang:element(7, Window), fun(Widget) ->
            gleam@list:try_each(erlang:element(5, Widget), fun(Target) ->
                require(gleam@set:contains(Window_ids, Target), {unknown_window_reference, erlang:element(2, Window), Target}, fun() ->
                    {ok, nil}
                end)
            end)
        end)
    end).

-spec validate_widgets(binary(), binary(), telega@dialog@types:window(any(), any(), any(), any())) -> {ok, nil} | {error, telega@dialog@types:dialog_build_error()}.
validate_widgets(Dialog_id, Window_id, Window) ->
    gleam@result:'try'(gleam@list:try_fold(erlang:element(7, Window), gleam@set:new(), fun(Seen, Widget) ->
        require(not gleam_stdlib:contains_string(erlang:element(2, Widget), ~":"), {reserved_id_character, ~"widget", erlang:element(2, Widget)}, fun() ->
            require(not gleam@set:contains(Seen, erlang:element(2, Widget)), {duplicate_widget_id, erlang:element(2, Window), erlang:element(2, Widget)}, fun() ->
                gleam@result:'try'(gleam@list:try_each(erlang:element(6, Widget), fun(_capture) ->
                    validate_budget(Dialog_id, Window_id, _capture)
                end), fun(_use0) ->
                    nil = _use0,
                    {ok, gleam@set:insert(Seen, erlang:element(2, Widget))}
                end)
            end)
        end)
    end), fun(_) ->
        {ok, nil}
    end).

-spec validate_windows(binary(), list(telega@dialog@types:window(any(), any(), any(), any()))) -> {ok, nil} | {error, telega@dialog@types:dialog_build_error()}.
validate_windows(Dialog_id, Windows) ->
    gleam@result:'try'(gleam@list:try_fold(Windows, gleam@set:new(), fun(Seen, Window) ->
        require(not gleam_stdlib:contains_string(erlang:element(2, Window), ~":") andalso not gleam_stdlib:contains_string(erlang:element(2, Window), ~"."), {reserved_id_character, ~"window", erlang:element(2, Window)}, fun() ->
            require(not gleam@set:contains(Seen, erlang:element(2, Window)), {duplicate_window_id, erlang:element(2, Window)}, fun() ->
                gleam@result:'try'(validate_budget(Dialog_id, erlang:element(2, Window), ~"x"), fun(_use0) ->
                    nil = _use0,
                    gleam@result:'try'(validate_widgets(Dialog_id, erlang:element(2, Window), Window), fun(_use0@1) ->
                        nil = _use0@1,
                        {ok, gleam@set:insert(Seen, erlang:element(2, Window))}
                    end)
                end)
            end)
        end)
    end), fun(_) ->
        {ok, nil}
    end).

-spec attach_show_modes(list(telega@dialog@types:window(BPBG, BPBH, BPBI, BPBJ)), list({binary(), telega@dialog@types:show_mode()})) -> {ok, list(telega@dialog@types:window(BPBG, BPBH, BPBI, BPBJ))} | {error, telega@dialog@types:dialog_build_error()}.
attach_show_modes(Windows, Overrides) ->
    gleam@list:try_fold(Overrides, Windows, fun(Windows@1, Override) ->
        {Window_id, Mode} = Override,
        require(gleam@list:any(Windows@1, fun(Window) ->
            erlang:element(2, Window) =:= Window_id
        end), {unknown_window_reference, ~"with_window_show_mode", Window_id}, fun() ->
            {ok, gleam@list:map(Windows@1, fun(Window) ->
                case erlang:element(2, Window) =:= Window_id of
                    true ->
                        {window, erlang:element(2, Window), erlang:element(3, Window), erlang:element(4, Window), erlang:element(5, Window), erlang:element(6, Window), erlang:element(7, Window), erlang:element(8, Window), {some, Mode}};

                    false ->
                        Window
                end
            end)}
        end)
    end).

-spec attach_message_hooks(list(telega@dialog@types:window(BPAJ, BPAK, BPAL, BPAM)), list({binary(), fun((BPAJ, telega@dialog@types:message_input(), telega@context:context(BPAK, BPAL, BPAM)) -> {ok, telega@dialog@types:dialog_action(BPAJ)} | {error, BPAL})})) -> {ok, list(telega@dialog@types:window(BPAJ, BPAK, BPAL, BPAM))} | {error, telega@dialog@types:dialog_build_error()}.
attach_message_hooks(Windows, Hooks) ->
    gleam@list:try_fold(Hooks, Windows, fun(Windows@1, Hook) ->
        {Window_id, Handler} = Hook,
        require(gleam@list:any(Windows@1, fun(Window) ->
            erlang:element(2, Window) =:= Window_id
        end), {unknown_window_reference, ~"on_message", Window_id}, fun() ->
            {ok, gleam@list:map(Windows@1, fun(Window) ->
                case erlang:element(2, Window) =:= Window_id of
                    true ->
                        {window, erlang:element(2, Window), erlang:element(3, Window), erlang:element(4, Window), erlang:element(5, Window), {some, Handler}, erlang:element(7, Window), erlang:element(8, Window), erlang:element(9, Window)};

                    false ->
                        Window
                end
            end)}
        end)
    end).

-spec attach_sub_result_hooks(list(telega@dialog@types:window(BOZL, BOZM, BOZN, BOZO)), list({binary(), binary(), fun((BOZL, binary(), telega@context:context(BOZM, BOZN, BOZO)) -> {ok, telega@dialog@types:dialog_action(BOZL)} | {error, BOZN})}), list(binary())) -> {ok, list(telega@dialog@types:window(BOZL, BOZM, BOZN, BOZO))} | {error, telega@dialog@types:dialog_build_error()}.
attach_sub_result_hooks(Windows, Hooks, Attached_subs) ->
    gleam@list:try_fold(Hooks, Windows, fun(Windows@1, Hook) ->
        {Window_id, Sub_id, Handler} = Hook,
        require(gleam@list:any(Windows@1, fun(Window) ->
            erlang:element(2, Window) =:= Window_id
        end), {unknown_window_reference, ~"on_sub_result", Window_id}, fun() ->
            require(gleam@list:contains(Attached_subs, Sub_id), {unattached_sub_dialog, Window_id, Sub_id}, fun() ->
                {ok, gleam@list:map(Windows@1, fun(Window) ->
                    case erlang:element(2, Window) =:= Window_id of
                        true ->
                            {window, erlang:element(2, Window), erlang:element(3, Window), erlang:element(4, Window), erlang:element(5, Window), erlang:element(6, Window), erlang:element(7, Window), gleam@dict:insert(erlang:element(8, Window), Sub_id, Handler), erlang:element(9, Window)};

                        false ->
                            Window
                    end
                end)}
            end)
        end)
    end).

-spec build(dialog_builder(BOYM, BOYN, BOYO, BOYP)) -> {ok, dialog(BOYM, BOYN, BOYO, BOYP)} | {error, telega@dialog@types:dialog_build_error()}.
-doc(~" Validate and build the dialog. Checks window ids for duplicates and the
 reserved `:`/`.` characters, the initial window, `on_sub_result` and
 widget window references, sub-dialog attachments, and that all
 callback-data prefixes (including the `<sub_id>.` namespace of sub
 windows) leave room within Telegram's 64-byte limit.

 Building also **erases** the state type: every window is wrapped so its
 closures decode/encode the state with this dialog's codec, which is what
 lets sub-dialogs with different state types share one flow.").
build(Builder) ->
    Windows = lists:reverse(erlang:element(3, Builder)),
    Subs = lists:reverse(erlang:element(9, Builder)),
    require(Windows /= [], no_windows, fun() ->
        require(not gleam_stdlib:contains_string(erlang:element(2, Builder), ~":") andalso not gleam_stdlib:contains_string(erlang:element(2, Builder), ~"."), {reserved_id_character, ~"dialog", erlang:element(2, Builder)}, fun() ->
            gleam@result:'try'(attach_sub_result_hooks(Windows, lists:reverse(erlang:element(10, Builder)), gleam@list:map(Subs, fun(Sub) ->
                erlang:element(2, Sub)
            end)), fun(Windows@1) ->
                gleam@result:'try'(attach_message_hooks(Windows@1, lists:reverse(erlang:element(11, Builder))), fun(Windows@2) ->
                    gleam@result:'try'(attach_show_modes(Windows@2, lists:reverse(erlang:element(12, Builder))), fun(Windows@3) ->
                        gleam@result:'try'(validate_windows(erlang:element(2, Builder), Windows@3), fun(_use0) ->
                            nil = _use0,
                            gleam@result:'try'(validate_widget_targets(Windows@3), fun(_use0@1) ->
                                nil = _use0@1,
                                gleam@result:'try'(validate_subs(erlang:element(2, Builder), Subs), fun(_use0@2) ->
                                    nil = _use0@2,
                                    gleam@result:'try'(gleam@option:to_result(erlang:element(4, Builder), {unknown_initial_window, ~""}), fun(Initial) ->
                                        require(gleam@list:any(Windows@3, fun(Window) ->
                                            erlang:element(2, Window) =:= Initial
                                        end), {unknown_initial_window, Initial}, fun() ->
                                            Encode = erlang:element(6, Builder),
                                            Decode = decode_or_initial(Builder),
                                            Erased_own = gleam@list:map(Windows@3, fun(Window) ->
                                                {erlang:element(2, Window), erase_window(Window, Encode, Decode)}
                                            end),
                                            Erased_subs = gleam@list:flat_map(Subs, fun(Sub) ->
                                                gleam@list:map(erlang:element(3, Sub), fun(Window) ->
                                                    Namespaced = namespace_window(erlang:element(2, Sub), Window),
                                                    {erlang:element(2, Namespaced), Namespaced}
                                                end)
                                            end),
                                            {ok, {dialog, {compiled_dialog, erlang:element(2, Builder), maps:from_list(lists:append(Erased_own, Erased_subs)), Initial, fun(Ctx) ->
                                                Encode((erlang:element(5, Builder))(Ctx))
                                            end, gleam@option:map(erlang:element(8, Builder), fun(On_done) ->
                                                fun(Raw, Ctx) ->
                                                    On_done(Decode(Ctx, Raw), Ctx)
                                                end
                                            end), maps:from_list(gleam@list:flat_map(Subs, fun namespaced_subs/1)), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder)}, Encode, Decode}}
                                        end)
                                    end)
                                end)
                            end)
                        end)
                    end)
                end)
            end)
        end)
    end).

-spec state_encoder(dialog(BPGM, any(), any(), any())) -> fun((BPGM) -> binary()).
-doc(false).
state_encoder(Dialog) ->
    erlang:element(3, Dialog).

-spec compiled(dialog(any(), BPGV, BPGW, BPGX)) -> telega@dialog@engine:compiled_dialog(BPGV, BPGW, BPGX).
-doc(false).
compiled(Dialog) ->
    erlang:element(2, Dialog).

-spec with_dialog_routing(telega@flow@registry:flow_registry(BPIH, BPII, BPIJ), dialog(any(), BPIH, BPII, BPIJ)) -> telega@flow@registry:flow_registry(BPIH, BPII, BPIJ).
with_dialog_routing(Registry, Dialog) ->
    Flow_name = <<"__dialog:"/utf8, (erlang:element(2, erlang:element(2, Dialog)))/binary>>,
    Prefix = telega@dialog@render:callback_prefix(erlang:element(2, erlang:element(2, Dialog))),
    Labels = erlang:element(10, erlang:element(2, Dialog)),
    _pipe = Registry,
    _pipe@1 = telega@flow@registry:with_callback_filter(_pipe, Flow_name, fun(_capture) ->
        gleam_stdlib:string_starts_with(_capture, Prefix)
    end),
    telega@flow@registry:with_orphan_callback_handler(_pipe@1, fun(_capture) ->
        gleam_stdlib:string_starts_with(_capture, Prefix)
    end, fun(Ctx, _) ->
        _ = telega@reply:answer_toast(Ctx, erlang:element(13, Labels(Ctx))),
        {ok, Ctx}
    end).

-spec attach(telega@flow@registry:flow_registry(BPHF, BPHG, BPHH), dialog(any(), BPHF, BPHG, BPHH)) -> telega@flow@registry:flow_registry(BPHF, BPHG, BPHH).
-doc(~" Register the dialog in a flow registry without a trigger — start it
 programmatically with `start`. Event delivery into the active window is
 the registry's standard auto-resume, so remember to finish with
 `flow_registry.apply_to_router`.

 Attaching also wires two routing guards for free: the dialog only
 auto-resumes on its own `dlg:<id>:` callbacks (so several waiting
 flows/dialogs can coexist), and presses on messages of an already
 finished dialog are answered with `labels.stale` instead of hanging.").
attach(Registry, Dialog) ->
    _pipe = telega@flow@registry:register_callable(Registry, telega@dialog@engine:compile(erlang:element(2, Dialog))),
    with_dialog_routing(_pipe, Dialog).

-spec attach_on_command(telega@flow@registry:flow_registry(BPHT, BPHU, BPHV), binary(), dialog(any(), BPHT, BPHU, BPHV)) -> telega@flow@registry:flow_registry(BPHT, BPHU, BPHV).
-doc(~" Register the dialog and start it on a command (e.g. `\"settings\"` for
 `/settings`). A repeated command while the dialog is active resumes it.
 Wires the same routing guards as `attach`.").
attach_on_command(Registry, Command, Dialog) ->
    _pipe = telega@flow@registry:register(Registry, {on_command, Command}, telega@dialog@engine:compile(erlang:element(2, Dialog))),
    with_dialog_routing(_pipe, Dialog).

-spec calling_dialog(telega@context:context(any(), any(), any())) -> gleam@option:option(binary()).
-doc(~" The dialog whose handler is running right now, if any — the one that is
 about to become the caller of whatever `start` opens.").
calling_dialog(Ctx) ->
    gleam@option:then(telega@bot:current_flow_step(Ctx), fun(Flow_name) ->
        case gleam_stdlib:string_starts_with(Flow_name, ~"__dialog:") of
            true ->
                {some, gleam@string:drop_start(Flow_name, string:length(~"__dialog:"))};

            false ->
                none
        end
    end).

-spec start(telega@context:context(BPIV, BPIW, BPIX), telega@flow@registry:flow_registry(BPIV, BPIW, BPIX), binary()) -> {ok, telega@context:context(BPIV, BPIW, BPIX)} | {error, BPIW}.
-doc(~" Start (or resume) an attached dialog from any handler.

 Dialogs are independent: the one this is called from stays open on its own
 message, and the new one gets a message of its own. What the two share is
 a **way back** — when `start` is called from inside another dialog's
 handler, the new dialog remembers which dialog opened it, so its `on_done`
 can hand control back with [`return_to_caller`](#return_to_caller):

 ```gleam
 // in the menu dialog's on_action
 \"settings\" -> {
   let _ = dialog.start(ctx, registry, \"settings\")
   Ok(types.Stay(state))
 }

 // in the settings dialog
 |> dialog.on_done(fn(_state, ctx) {
   use #(ctx, _returned) <- result.map(dialog.return_to_caller(ctx, registry))
   ctx
 })
 ```

 The caller is recorded when the dialog is *started*; a `start` that only
 resumes an already-open dialog leaves the way back it already had.").
start(Ctx, Registry, Dialog_id) ->
    telega@flow@registry:call_flow(Ctx, Registry, <<"__dialog:"/utf8, Dialog_id/binary>>, case calling_dialog(Ctx) of
        {some, Caller} ->
            maps:from_list([{~"__dialog_caller", Caller}]);

        none ->
            maps:new()
    end).

-spec caller(telega@context:context(any(), any(), any())) -> gleam@option:option(binary()).
-doc(~" Which dialog opened the one being handled, if it was opened from another
 dialog rather than from a command or a plain handler.

 Readable from a window's handlers and from `on_done` — the answer belongs
 to the update, so it survives the instance being deleted on the way out.").
caller(Ctx) ->
    telega@dialog@engine:stashed_caller(Ctx).

-spec refresh(telega@context:context(BPKL, BPKM, BPKN), telega@flow@registry:flow_registry(BPKL, BPKM, BPKN), binary()) -> {ok, {telega@context:context(BPKL, BPKM, BPKN), boolean()}} | {error, BPKM}.
-doc(~" Re-render a user's **open** dialog without advancing it.

 Unlike `start`, a user who has no live instance of this dialog is left
 alone (`False` comes back) — a background refresh must not open a dialog
 nobody asked for. Pair it with `telega.background_context` to update what
 someone is looking at from a job that finished elsewhere:

 ```gleam
 let assert Ok(ctx) = telega.background_context(bot, chat_id:, user_id:)
 let _ = dialog.refresh(ctx, registry, dialog_id: \"export\")
 ```

 The window's `render` runs again with the current state, so whatever it
 reads — the session, an injected service, your own database — is re-read.").
refresh(Ctx, Registry, Dialog_id) ->
    telega@flow@registry:refresh_flow(Ctx, Registry, <<"__dialog:"/utf8, Dialog_id/binary>>).

-spec return_to_caller(telega@context:context(BPJX, BPJY, BPJZ), telega@flow@registry:flow_registry(BPJX, BPJY, BPJZ)) -> {ok, {telega@context:context(BPJX, BPJY, BPJZ), boolean()}} | {error, BPJY}.
-doc(~" Re-render the dialog that opened this one, if there is one and it is still
 open. `False` comes back when nothing opened this dialog, or the caller
 has since finished — either way nothing is started.

 Put it at the end of `on_done` to give the user back the screen they came
 from.").
return_to_caller(Ctx, Registry) ->
    case caller(Ctx) of
        none ->
            {ok, {Ctx, false}};

        {some, Caller} ->
            refresh(Ctx, Registry, Caller)
    end.

-spec restart(telega@context:context(BPKZ, BPLA, BPLB), telega@flow@registry:flow_registry(BPKZ, BPLA, BPLB), binary()) -> {ok, telega@context:context(BPKZ, BPLA, BPLB)} | {error, BPLA}.
-doc(~" Delete the current instance and start the dialog from scratch (a
 repeated start command only resumes — this is the hard reset).").
restart(Ctx, Registry, Dialog_id) ->
    {User_id, Chat_id} = telega@flow@engine:extract_ids_from_context(Ctx),
    Instance_id = telega@flow@storage:generate_id(User_id, Chat_id, <<"__dialog:"/utf8, Dialog_id/binary>>),
    Ctx@1 = case telega@flow@registry:cancel_flow_instance_for(Registry, Ctx, Instance_id) of
        {ok, {Ctx@2, _}} ->
            Ctx@2;

        {error, _} ->
            Ctx
    end,
    start(Ctx@1, Registry, Dialog_id).

-spec widget_store(telega@context:context(any(), any(), any()), binary(), binary()) -> telega@dialog@types:widget_store().
-doc(~" Read a widget's persistent store from inside a window render or handler
 (`on_action`, `on_text`, `on_done`). Combine with the typed readers from
 `telega/dialog/widget`:

 ```gleam
 let zone =
   dialog.widget_store(ctx, window_id: \"prefs\", widget_id: \"zone\")
   |> widget.radio_value
   |> option.unwrap(\"hall\")
 ```

 Returns an empty store when the widget has no state yet. In pure render
 tests seed the store first with `widget.seed_store`.").
widget_store(Ctx, Window_id, Widget_id) ->
    telega@dialog@widget:widget_store(Ctx, Window_id, Widget_id).

-spec alert(telega@context:context(any(), any(), any()), binary()) -> {ok, nil} | {error, telega@error:telega_error()}.
-doc(~" Show a modal alert to the user who pressed the button. Call inside
 `on_action` before returning an action; the engine will skip its
 automatic spinner-removing answer for this event. The same as
 `reply.answer_alert`.").
alert(Ctx, Text) ->
    _pipe = telega@reply:answer_alert(Ctx, Text),
    gleam@result:replace(_pipe, nil).

-spec toast(telega@context:context(any(), any(), any()), binary()) -> {ok, nil} | {error, telega@error:telega_error()}.
-doc(~" Show a toast notification at the top of the chat. Same contract as
 `alert`; the same as `reply.answer_toast`.").
toast(Ctx, Text) ->
    _pipe = telega@reply:answer_toast(Ctx, Text),
    gleam@result:replace(_pipe, nil).

