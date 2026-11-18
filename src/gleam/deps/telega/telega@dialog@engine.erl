-module(telega@dialog@engine).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([stashed_caller/1, sub_depth/1, active_sub/1, parse_widget_event/1, parse_callback_data/1, compile/1]).
-export_type([sub_frame/0, compiled_dialog/3, compiled_sub/3]).
-moduledoc(~" Compiles a `Dialog` into a `Flow(String, ...)` and dispatches events.

 Each window becomes a flow step (step type = the window id). The step
 handler runs the render → wait → dispatch cycle:

 - `Pending` — render the window (edit-or-send) and park on `Wait`
 - `DataCallback` — parse the `dlg:` scheme, guard against stale/foreign
   messages, run `window.on_action`, auto-answer the callback query
 - `TextInput` — run `window.on_text` if set, otherwise re-render

 The engine is **type-erased**: `telega/dialog.build()` wraps every
 user-typed window into a `Window(String, ...)` whose closures carry the
 dialog's own state codec, so the engine only ever moves the encoded state
 string around. This is what lets a sub-dialog with a different state type
 live inside its parent's flow.

 ## Sub-dialogs

 Sub-dialogs deliberately do NOT use the flow engine's
 `EnterSubflow`/`FlowStackFrame` machinery: that path never re-executes
 the parent step after the sub-flow returns (and sets no wait token, so
 auto-resume cannot wake it), resumes sub-flow steps against the parent's
 step registry, and loses the parent's history. Instead the sub-dialog's
 windows are compiled into the parent flow as `<sub_id>.<window_id>` steps
 and the engine keeps its own return bookkeeping in instance data:

 | key | content |
 |---|---|
 | `__dialog_sub` | active sub-dialog id (absent at top level) |
 | `__dialog_return_window` | parent window that emitted `StartSub` |
 | `__dialog_sub_saved` | parent's encoded state while the sub runs |

 The live message, its kind, waits, TTL and persistence are shared with
 the parent for free (same instance). A `Back` that would cross the sub
 boundary cancels the sub and returns to the parent window without calling
 `on_sub_result`.

 Navigation deliberately never uses the flow `GoTo` action — it erases
 history, which would break `Back`. Only `Next`/`NextString`/`Back` are
 emitted, plus the history-preserving `Jump` for sub-dialog enter/return
 (which must not push sub steps onto the parent history).").

-type sub_frame() :: {sub_frame, binary(), binary(), binary()}.

-type compiled_dialog(BHCM, BHCN, BHCO) :: {compiled_dialog, binary(), gleam@dict:dict(binary(), telega@dialog@types:window(binary(), BHCM, BHCN, BHCO)), binary(), fun((telega@context:context(BHCM, BHCN, BHCO)) -> binary()), gleam@option:option(fun((binary(), telega@context:context(BHCM, BHCN, BHCO)) -> {ok, telega@context:context(BHCM, BHCN, BHCO)} | {error, BHCN})), gleam@dict:dict(binary(), compiled_sub(BHCM, BHCN, BHCO)), telega@flow@types:flow_storage(BHCN), gleam@option:option(integer()), fun((telega@context:context(BHCM, BHCN, BHCO)) -> telega@dialog@types:labels()), telega@dialog@types:show_mode()}.

-type compiled_sub(BHCP, BHCQ, BHCR) :: {compiled_sub, binary(), binary(), fun((telega@context:context(BHCP, BHCQ, BHCR), binary(), gleam@dict:dict(binary(), binary())) -> binary())}.

-spec stash_caller(telega@context:context(any(), any(), any()), telega@flow@types:flow_instance()) -> nil.
-doc(~" Make the instance's caller readable through `dialog.caller` for the rest
 of this update. Called wherever user code is about to run.").
stash_caller(Ctx, Inst) ->
    case telega@flow@instance:get_data(Inst, ~"__dialog_caller") of
        {some, Caller} ->
            telega@scope:put(erlang:element(9, Ctx), {key, ~"dialog/caller"}, Caller);

        none ->
            nil
    end.

-spec stashed_caller(telega@context:context(any(), any(), any())) -> gleam@option:option(binary()).
-doc(false).
stashed_caller(Ctx) ->
    _pipe = telega@scope:get(erlang:element(9, Ctx), {key, ~"dialog/caller"}),
    gleam@option:from_result(_pipe).

-spec sub_frame_decoder() -> gleam@dynamic@decode:decoder(sub_frame()).
sub_frame_decoder() ->
    gleam@dynamic@decode:field(~"s", {decoder, fun gleam@dynamic@decode:decode_string/1}, fun(Sub_id) ->
        gleam@dynamic@decode:field(~"r", {decoder, fun gleam@dynamic@decode:decode_string/1}, fun(Return_window) ->
            gleam@dynamic@decode:field(~"v", {decoder, fun gleam@dynamic@decode:decode_string/1}, fun(Saved_state) ->
                gleam@dynamic@decode:success({sub_frame, Sub_id, Return_window, Saved_state})
            end)
        end)
    end).

-spec sub_stack(telega@flow@types:flow_instance()) -> list(sub_frame()).
sub_stack(Inst) ->
    case telega@flow@instance:get_data(Inst, ~"__dialog_sub_stack") of
        {some, Raw} ->
            _pipe = gleam@json:parse(Raw, gleam@dynamic@decode:list(sub_frame_decoder())),
            gleam@result:unwrap(_pipe, []);

        none ->
            case {telega@flow@instance:get_data(Inst, ~"__dialog_sub"), telega@flow@instance:get_data(Inst, ~"__dialog_return_window")} of
                {{some, Sub_id}, {some, Return_window}} ->
                    [{sub_frame, Sub_id, Return_window, begin
                        _pipe@1 = telega@flow@instance:get_data(Inst, ~"__dialog_sub_saved"),
                        gleam@option:unwrap(_pipe@1, ~"")
                    end}];

                {_, _} ->
                    []
            end
    end.

-spec sub_depth(telega@flow@types:flow_instance()) -> integer().
-doc(false).
sub_depth(Inst) ->
    erlang:length(sub_stack(Inst)).

-spec set_data(telega@flow@types:flow_instance(), gleam@dict:dict(binary(), binary())) -> telega@flow@types:flow_instance().
set_data(Inst, Data) ->
    {flow_instance, erlang:element(2, Inst), erlang:element(3, Inst), erlang:element(4, Inst), erlang:element(5, Inst), begin
        _record = erlang:element(6, Inst),
        {flow_state, erlang:element(2, _record), Data, erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record)}
    end, erlang:element(7, Inst), erlang:element(8, Inst), erlang:element(9, Inst), erlang:element(10, Inst), erlang:element(11, Inst)}.

-spec remove_data(telega@flow@types:flow_instance(), binary()) -> telega@flow@types:flow_instance().
remove_data(Inst, Key) ->
    set_data(Inst, gleam@dict:delete(erlang:element(3, erlang:element(6, Inst)), Key)).

-spec store_sub_stack(telega@flow@types:flow_instance(), list(sub_frame())) -> telega@flow@types:flow_instance().
store_sub_stack(Inst, Frames) ->
    Inst@1 = begin
        _pipe = Inst,
        _pipe@1 = remove_data(_pipe, ~"__dialog_sub"),
        _pipe@2 = remove_data(_pipe@1, ~"__dialog_return_window"),
        remove_data(_pipe@2, ~"__dialog_sub_saved")
    end,
    case Frames of
        [] ->
            remove_data(Inst@1, ~"__dialog_sub_stack");

        Frames@1 ->
            telega@flow@instance:store_data(Inst@1, ~"__dialog_sub_stack", gleam@json:to_string(gleam@json:array(Frames@1, fun(Frame) ->
                gleam@json:object([{~"s", gleam@json:string(erlang:element(2, Frame))}, {~"r", gleam@json:string(erlang:element(3, Frame))}, {~"v", gleam@json:string(erlang:element(4, Frame))}])
            end)))
    end.

-spec active_sub(telega@flow@types:flow_instance()) -> gleam@option:option(binary()).
-doc(false).
active_sub(Inst) ->
    case sub_stack(Inst) of
        [Frame | _] ->
            {some, erlang:element(2, Frame)};

        [] ->
            none
    end.

-spec load_state(compiled_dialog(BHQL, BHQM, BHQN), telega@context:context(BHQL, BHQM, BHQN), telega@flow@types:flow_instance()) -> binary().
-doc(~" The encoded state string. Decoding (and the fallback to the initial
 state on codec mismatch) happens inside the erased window closures built
 by `dialog.build()`.").
load_state(Dialog, Ctx, Inst) ->
    case telega@flow@instance:get_data(Inst, ~"__dialog_state") of
        {some, Raw} ->
            Raw;

        none ->
            (erlang:element(5, Dialog))(Ctx)
    end.

-spec kind_to_string(telega@dialog@render:message_kind()) -> binary().
kind_to_string(Kind) ->
    case Kind of
        text_message ->
            ~"text";

        media_message ->
            ~"media"
    end.

-spec emit_dialog_event(compiled_dialog(any(), any(), any()), list(binary()), binary(), list({binary(), integer()})) -> nil.
emit_dialog_event(Dialog, Event, Window_id, Measurements) ->
    telega@telemetry:execute(Event, Measurements, [{~"dialog_id", {string_value, erlang:element(2, Dialog)}}, {~"window_id", {string_value, Window_id}}]).

-spec should_resend(compiled_dialog(BHOO, BHOP, BHOQ), telega@dialog@types:window(binary(), BHOO, BHOP, BHOQ), telega@context:context(BHOO, BHOP, BHOQ)) -> boolean().
-doc(~" Whether this render should replace the live message rather than edit it.

 An edit after the user typed something leaves the window scrolled above
 their message; a press leaves it exactly where they are looking.

 Most specific wins: what the action asked for (`Shown`, recorded in the
 update's scope), else what the window asks for, else the dialog's mode.").
should_resend(Dialog, Window, Ctx) ->
    Mode = begin
        _pipe = telega@scope:get(erlang:element(9, Ctx), {key, ~"dialog/show_mode"}),
        gleam@result:lazy_unwrap(_pipe, fun() ->
            gleam@option:unwrap(erlang:element(9, Window), erlang:element(11, Dialog))
        end)
    end,
    case Mode of
        edit_live ->
            false;

        always_resend ->
            true;

        resend_on_user_message ->
            case erlang:element(3, Ctx) of
                {callback_query_update, _, _, _, _} ->
                    false;

                {unknown_update, _, _, _} ->
                    false;

                _ ->
                    true
            end
    end.

-spec message_id(telega@flow@types:flow_instance()) -> gleam@option:option(integer()).
message_id(Inst) ->
    case telega@flow@instance:get_data(Inst, ~"__dialog_message_id") of
        {some, Raw} ->
            gleam@option:from_result(gleam_stdlib:parse_int(Raw));

        none ->
            none
    end.

-spec live_message(telega@flow@types:flow_instance()) -> gleam@option:option({integer(), telega@dialog@render:message_kind()}).
-doc(~" The live message with its kind — what the edit-or-send matrix in
 `dialog/render` branches on. A missing/unknown kind means `text`: dialogs
 persisted before media support only ever sent text messages.").
live_message(Inst) ->
    gleam@option:map(message_id(Inst), fun(Message_id) ->
        Kind = case telega@flow@instance:get_data(Inst, ~"__dialog_message_kind") of
            {some, ~"media"} ->
                media_message;

            _ ->
                text_message
        end,
        {Message_id, Kind}
    end).

-spec load_widget_store(telega@flow@types:flow_instance(), binary(), binary()) -> telega@dialog@types:widget_store().
load_widget_store(Inst, Window_id, Widget_id) ->
    _pipe = telega@flow@instance:get_data(Inst, telega@dialog@widget:store_data_key(Window_id, Widget_id)),
    _pipe@1 = gleam@option:map(_pipe, fun telega@dialog@types:decode_store/1),
    _pipe@2 = gleam@option:map(_pipe@1, fun gleam@option:from_result/1),
    _pipe@3 = gleam@option:flatten(_pipe@2),
    gleam@option:unwrap(_pipe@3, telega@dialog@types:new_store()).

-spec append_widget_rows(compiled_dialog(BHPB, BHPC, BHPD), telega@dialog@types:window(binary(), BHPB, BHPC, BHPD), telega@context:context(BHPB, BHPC, BHPD), telega@flow@types:flow_instance(), binary(), telega@dialog@types:rendered_window()) -> telega@dialog@types:rendered_window().
-doc(~" Widget rows come after the window's own buttons, widgets in declaration
 order.").
append_widget_rows(Dialog, Window, Ctx, Inst, State, Rendered) ->
    case erlang:element(7, Window) of
        [] ->
            Rendered;

        Widgets ->
            Labels = (erlang:element(10, Dialog))(Ctx),
            Rows = gleam@list:flat_map(Widgets, fun(Item) ->
                Store = load_widget_store(Inst, erlang:element(2, Window), erlang:element(2, Item)),
                (erlang:element(3, Item))({widget_ctx, State, Store, Labels, Ctx})
            end),
            {rendered_window, erlang:element(2, Rendered), lists:append(erlang:element(3, Rendered), Rows), erlang:element(4, Rendered)}
    end.

-spec render_window(compiled_dialog(BHNZ, BHOA, BHOB), telega@dialog@types:window(binary(), BHNZ, BHOA, BHOB), telega@context:context(BHNZ, BHOA, BHOB), telega@flow@types:flow_instance(), binary()) -> {ok, telega@flow@types:flow_instance()} | {error, telega@dialog@render:render_error()}.
render_window(Dialog, Window, Ctx, Inst, State) ->
    telega@dialog@widget:stash_stores(erlang:element(9, Ctx), erlang:element(3, erlang:element(6, Inst))),
    Rendered = (erlang:element(3, Window))(State, Ctx),
    Rendered@1 = append_widget_rows(Dialog, Window, Ctx, Inst, State, Rendered),
    Started_at = erlang:monotonic_time(),
    case telega@dialog@render:render_window(Ctx, erlang:element(3, erlang:element(3, Ctx)), live_message(Inst), erlang:element(2, Dialog), erlang:element(2, Window), Rendered@1, should_resend(Dialog, Window, Ctx)) of
        {ok, {Message_id, Kind}} ->
            emit_dialog_event(Dialog, [~"telega", ~"dialog", ~"render"], erlang:element(2, Window), [{~"duration", erlang:monotonic_time() - Started_at}]),
            _pipe = Inst,
            _pipe@1 = telega@flow@instance:store_data(_pipe, ~"__dialog_message_id", erlang:integer_to_binary(Message_id)),
            _pipe@2 = telega@flow@instance:store_data(_pipe@1, ~"__dialog_message_kind", kind_to_string(Kind)),
            {ok, _pipe@2};

        {error, Render_error} ->
            {error, Render_error}
    end.

-spec current_window(compiled_dialog(BHPZ, BHQA, BHQB), telega@flow@types:flow_instance()) -> {ok, telega@dialog@types:window(binary(), BHPZ, BHQA, BHQB)} | {error, nil}.
current_window(Dialog, Inst) ->
    gleam_stdlib:map_get(erlang:element(3, Dialog), erlang:element(2, erlang:element(6, Inst))).

-spec try_render_current(compiled_dialog(BHPO, BHPP, BHPQ), telega@context:context(BHPO, BHPP, BHPQ), telega@flow@types:flow_instance()) -> {ok, nil} | {error, nil}.
-doc(~" Best-effort re-render for the `on_error` hook. Skipped entirely when the
 instance is no longer stored (e.g. the error came from `on_done` after
 completion): a finished dialog must not be re-rendered or resurrected.
 A successful render is persisted — the edit may have fallen back to a
 fresh send, and losing its message id would strand the old message with a
 live keyboard. The stored wait token is kept as-is: the in-memory
 instance's token was already consumed by this update.").
try_render_current(Dialog, Ctx, Inst) ->
    case (erlang:element(3, erlang:element(8, Dialog)))(erlang:element(2, Inst)) of
        {ok, {some, Stored}} ->
            case current_window(Dialog, Inst) of
                {ok, Window} ->
                    case render_window(Dialog, Window, Ctx, Inst, load_state(Dialog, Ctx, Inst)) of
                        {ok, Updated} ->
                            _ = (erlang:element(2, erlang:element(8, Dialog)))({flow_instance, erlang:element(2, Updated), erlang:element(3, Updated), erlang:element(4, Updated), erlang:element(5, Updated), erlang:element(6, Updated), erlang:element(7, Updated), erlang:element(8, Stored), erlang:element(9, Stored), erlang:element(10, Updated), erlang:element(11, Updated)}),
                            {ok, nil};

                        {error, _} ->
                            {error, nil}
                    end;

                {error, nil} ->
                    {error, nil}
            end;

        _ ->
            {error, nil}
    end.

-spec log_dialog_error(compiled_dialog(any(), BHSP, any()), telega@flow@types:flow_instance(), gleam@option:option(BHSP)) -> nil.
log_dialog_error(Dialog, Inst, Maybe_error) ->
    emit_dialog_event(Dialog, [~"telega", ~"dialog", ~"error"], erlang:element(2, erlang:element(6, Inst)), [{~"count", 1}]),
    Details = case Maybe_error of
        {some, Error} ->
            gleam@string:inspect(Error);

        none ->
            <<<<"unknown step '"/utf8, (erlang:element(2, erlang:element(6, Inst)))/binary>>/binary, "'"/utf8>>
    end,
    logging:log(error, <<<<<<<<<<"[dialog:"/utf8, (erlang:element(2, Dialog))/binary>>/binary, "] handler error in window '"/utf8>>/binary, (erlang:element(2, erlang:element(6, Inst)))/binary>>/binary, "': "/utf8>>/binary, Details/binary>>).

-spec wait(telega@context:context(BHQZ, BHRA, BHRB), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BHQZ, BHRA, BHRB), telega@flow@types:flow_action(binary()), telega@flow@types:flow_instance()}} | {error, BHRA}.
-doc(~" Park the step waiting for the next event. The flow engine drops the
 consumed wait result when it persists the wait, so a later direct
 `execute_step` (a repeated start command) re-renders rather than
 re-processing the event this window already handled.").
wait(Ctx, Inst) ->
    {ok, {Ctx, wait, Inst}}.

-spec log_unknown_window(compiled_dialog(any(), any(), any()), binary(), binary()) -> nil.
log_unknown_window(Dialog, From, To) ->
    logging:log(error, <<<<<<<<<<<<"[dialog:"/utf8, (erlang:element(2, Dialog))/binary>>/binary, "] Goto to unknown window '"/utf8>>/binary, To/binary>>/binary, "' from '"/utf8>>/binary, From/binary>>/binary, "'"/utf8>>).

-spec jump_and_render(compiled_dialog(BHMV, BHMW, BHMX), telega@context:context(BHMV, BHMW, BHMX), telega@flow@types:flow_instance(), binary()) -> {ok, {telega@context:context(BHMV, BHMW, BHMX), telega@flow@types:flow_action(binary()), telega@flow@types:flow_instance()}} | {error, BHMW}.
-doc(~" Switch to `target` without touching the history — the navigation
 primitive for sub-dialog enter/return. Emits the flow `Jump` action, so
 the transition goes through the flow engine (persistence, telemetry) and
 the target step renders via its own `Pending` handling.").
jump_and_render(Dialog, Ctx, Inst, Target) ->
    case gleam@dict:has_key(erlang:element(3, Dialog), Target) of
        true ->
            {ok, {Ctx, {jump, Target}, Inst}};

        false ->
            log_unknown_window(Dialog, erlang:element(2, erlang:element(6, Inst)), Target),
            wait(Ctx, Inst)
    end.

-spec save_state(telega@flow@types:flow_instance(), binary()) -> telega@flow@types:flow_instance().
save_state(Inst, State) ->
    telega@flow@instance:store_data(Inst, ~"__dialog_state", State).

-spec reset_sub_widget_stores(telega@flow@types:flow_instance(), binary()) -> telega@flow@types:flow_instance().
-doc(~" A re-entered sub-dialog must not see widget selections from a previous
 run: drop all of its windows' widget stores.").
reset_sub_widget_stores(Inst, Sub_id) ->
    Prefix = <<<<"__dialog_widget:"/utf8, Sub_id/binary>>/binary, "."/utf8>>,
    Data = gleam@dict:filter(erlang:element(3, erlang:element(6, Inst)), fun(Key, _) ->
        not gleam_stdlib:string_starts_with(Key, Prefix)
    end),
    set_data(Inst, Data).

-spec start_sub(compiled_dialog(BHJZ, BHKA, BHKB), telega@context:context(BHJZ, BHKA, BHKB), telega@flow@types:flow_instance(), binary(), gleam@dict:dict(binary(), binary()), binary(), fun(() -> {ok, {telega@context:context(BHJZ, BHKA, BHKB), telega@flow@types:flow_action(binary()), telega@flow@types:flow_instance()}} | {error, BHKA})) -> {ok, {telega@context:context(BHJZ, BHKA, BHKB), telega@flow@types:flow_action(binary()), telega@flow@types:flow_instance()}} | {error, BHKA}.
-doc(~" Enter a sub-dialog: park the parent state, swap in the sub's initial
 state, reset the sub's widget stores (a re-entered sub starts clean), and
 jump-render its initial window. The jump must not push the sub step onto
 the parent history — `Back` boundary detection relies on it (see the
 module doc).").
start_sub(Dialog, Ctx, Inst, Sub_id, Args, Parent_state, When_unknown) ->
    case gleam_stdlib:map_get(erlang:element(7, Dialog), Sub_id) of
        {error, nil} ->
            logging:log(error, <<<<<<<<<<<<"[dialog:"/utf8, (erlang:element(2, Dialog))/binary>>/binary, "] StartSub to unknown sub-dialog '"/utf8>>/binary, Sub_id/binary>>/binary, "' from '"/utf8>>/binary, (erlang:element(2, erlang:element(6, Inst)))/binary>>/binary, "'"/utf8>>),
            When_unknown();

        {ok, Sub} ->
            emit_dialog_event(Dialog, [~"telega", ~"dialog", ~"sub_start"], erlang:element(2, erlang:element(6, Inst)), [{~"count", 1}]),
            Frame = {sub_frame, Sub_id, erlang:element(2, erlang:element(6, Inst)), Parent_state},
            Inst@1 = begin
                _pipe = Inst,
                _pipe@1 = reset_sub_widget_stores(_pipe, Sub_id),
                _pipe@2 = store_sub_stack(_pipe@1, [Frame | sub_stack(Inst)]),
                save_state(_pipe@2, (erlang:element(4, Sub))(Ctx, Parent_state, Args))
            end,
            jump_and_render(Dialog, Ctx, Inst@1, erlang:element(3, Sub))
    end.

-spec finish_dialog(compiled_dialog(BHJM, BHJN, BHJO), telega@context:context(BHJM, BHJN, BHJO), telega@flow@types:flow_instance(), binary()) -> {ok, {telega@context:context(BHJM, BHJN, BHJO), telega@flow@types:flow_action(binary()), telega@flow@types:flow_instance()}} | {error, BHJN}.
finish_dialog(_, Ctx, Inst, State) ->
    Inst@1 = save_state(Inst, State),
    {ok, {Ctx, {complete, erlang:element(3, erlang:element(6, Inst@1))}, Inst@1}}.

-spec set_current_step(telega@flow@types:flow_instance(), binary()) -> telega@flow@types:flow_instance().
set_current_step(Inst, Step) ->
    {flow_instance, erlang:element(2, Inst), erlang:element(3, Inst), erlang:element(4, Inst), erlang:element(5, Inst), begin
        _record = erlang:element(6, Inst),
        {flow_state, Step, erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record)}
    end, erlang:element(7, Inst), erlang:element(8, Inst), erlang:element(9, Inst), erlang:element(10, Inst), erlang:element(11, Inst)}.

-spec set_history(telega@flow@types:flow_instance(), list(binary())) -> telega@flow@types:flow_instance().
set_history(Inst, History) ->
    {flow_instance, erlang:element(2, Inst), erlang:element(3, Inst), erlang:element(4, Inst), erlang:element(5, Inst), begin
        _record = erlang:element(6, Inst),
        {flow_state, erlang:element(2, _record), erlang:element(3, _record), History, erlang:element(5, _record), erlang:element(6, _record)}
    end, erlang:element(7, Inst), erlang:element(8, Inst), erlang:element(9, Inst), erlang:element(10, Inst), erlang:element(11, Inst)}.

-spec push_history(telega@flow@types:flow_instance(), binary()) -> telega@flow@types:flow_instance().
push_history(Inst, Step) ->
    set_history(Inst, [Step | erlang:element(4, erlang:element(6, Inst))]).

-spec apply_sub_return_action(compiled_dialog(BHLF, BHLG, BHLH), telega@context:context(BHLF, BHLG, BHLH), telega@flow@types:flow_instance(), binary(), telega@dialog@types:dialog_action(binary())) -> {ok, {telega@context:context(BHLF, BHLG, BHLH), telega@flow@types:flow_action(binary()), telega@flow@types:flow_instance()}} | {error, BHLG}.
-doc(~" Map the action returned by `on_sub_result`. The current step is still the
 sub's last window, so plain `apply_action` semantics (\"re-render the
 current window\") would render the wrong window — every branch navigates
 relative to the return window instead.").
apply_sub_return_action(Dialog, Ctx, Inst, Return_window, Action) ->
    case Action of
        {stay, State} ->
            jump_and_render(Dialog, Ctx, save_state(Inst, State), Return_window);

        {goto, Window_id, State@1} ->
            Inst@1 = save_state(Inst, State@1),
            case gleam@dict:has_key(erlang:element(3, Dialog), Window_id) of
                true ->
                    Inst@2 = push_history(Inst@1, Return_window),
                    jump_and_render(Dialog, Ctx, Inst@2, Window_id);

                false ->
                    log_unknown_window(Dialog, Return_window, Window_id),
                    jump_and_render(Dialog, Ctx, Inst@1, Return_window)
            end;

        {back, State@2} ->
            Inst@3 = save_state(Inst, State@2),
            case erlang:element(4, erlang:element(6, Inst@3)) of
                [Previous | Rest] ->
                    jump_and_render(Dialog, Ctx, set_history(Inst@3, Rest), Previous);

                [] ->
                    jump_and_render(Dialog, Ctx, Inst@3, Return_window)
            end;

        {done, State@3} ->
            finish_dialog(Dialog, Ctx, Inst, State@3);

        {start_sub, Sub_id, Args, State@4} ->
            Inst@4 = set_current_step(Inst, Return_window),
            start_sub(Dialog, Ctx, Inst@4, Sub_id, Args, State@4, fun() ->
                jump_and_render(Dialog, Ctx, save_state(Inst@4, State@4), Return_window)
            end);

        {shown, Mode, Action@1} ->
            telega@scope:put(erlang:element(9, Ctx), {key, ~"dialog/show_mode"}, Mode),
            apply_sub_return_action(Dialog, Ctx, Inst, Return_window, Action@1)
    end.

-spec leave_sub(compiled_dialog(BHMG, BHMH, BHMI), telega@context:context(BHMG, BHMH, BHMI), telega@flow@types:flow_instance(), binary()) -> telega@flow@types:flow_instance().
-doc(~" Restore the parent context: parent state back into `__dialog_state`, sub
 bookkeeping keys cleared, sub steps stripped from the history top.").
leave_sub(Dialog, Ctx, Inst, Sub_id) ->
    {Parent_state, Rest} = case sub_stack(Inst) of
        [Frame | Rest@1] ->
            {erlang:element(4, Frame), Rest@1};

        [] ->
            {(erlang:element(5, Dialog))(Ctx), []}
    end,
    Prefix = <<Sub_id/binary, "."/utf8>>,
    History = gleam@list:drop_while(erlang:element(4, erlang:element(6, Inst)), fun(_capture) ->
        gleam_stdlib:string_starts_with(_capture, Prefix)
    end),
    _pipe = Inst,
    _pipe@1 = save_state(_pipe, Parent_state),
    _pipe@2 = store_sub_stack(_pipe@1, Rest),
    set_history(_pipe@2, History).

-spec return_window_of(compiled_dialog(any(), any(), any()), telega@flow@types:flow_instance()) -> binary().
return_window_of(Dialog, Inst) ->
    case sub_stack(Inst) of
        [Frame | _] ->
            erlang:element(3, Frame);

        [] ->
            erlang:element(4, Dialog)
    end.

-spec finish_sub(compiled_dialog(BHKS, BHKT, BHKU), telega@context:context(BHKS, BHKT, BHKU), telega@flow@types:flow_instance(), binary(), binary()) -> {ok, {telega@context:context(BHKS, BHKT, BHKU), telega@flow@types:flow_action(binary()), telega@flow@types:flow_instance()}} | {error, BHKT}.
-doc(~" The sub-dialog finished with `Done`: export its result, restore the
 parent state and history, and hand the result to the return window's
 `on_sub_result` (default: just re-render the return window).").
finish_sub(Dialog, Ctx, Inst, Sub_id, Sub_state) ->
    emit_dialog_event(Dialog, [~"telega", ~"dialog", ~"sub_done"], erlang:element(2, erlang:element(6, Inst)), [{~"count", 1}]),
    Return_window = return_window_of(Dialog, Inst),
    Inst@1 = leave_sub(Dialog, Ctx, Inst, Sub_id),
    Parent_state = load_state(Dialog, Ctx, Inst@1),
    On_sub_result = begin
        _pipe = gleam_stdlib:map_get(erlang:element(3, Dialog), Return_window),
        gleam@result:'try'(_pipe, fun(Window) ->
            gleam_stdlib:map_get(erlang:element(8, Window), Sub_id)
        end)
    end,
    case On_sub_result of
        {error, nil} ->
            jump_and_render(Dialog, Ctx, Inst@1, Return_window);

        {ok, Handler} ->
            telega@dialog@widget:stash_stores(erlang:element(9, Ctx), erlang:element(3, erlang:element(6, Inst@1))),
            case Handler(Parent_state, Sub_state, Ctx) of
                {error, Error} ->
                    {error, Error};

                {ok, Action} ->
                    apply_sub_return_action(Dialog, Ctx, Inst@1, Return_window, Action)
            end
    end.

-spec cancel_sub(compiled_dialog(BHLT, BHLU, BHLV), telega@context:context(BHLT, BHLU, BHLV), telega@flow@types:flow_instance(), binary()) -> {ok, {telega@context:context(BHLT, BHLU, BHLV), telega@flow@types:flow_action(binary()), telega@flow@types:flow_instance()}} | {error, BHLU}.
-doc(~" Back crossed the sub boundary: drop the sub without a result.").
cancel_sub(Dialog, Ctx, Inst, Sub_id) ->
    emit_dialog_event(Dialog, [~"telega", ~"dialog", ~"sub_cancel"], erlang:element(2, erlang:element(6, Inst)), [{~"count", 1}]),
    Return_window = return_window_of(Dialog, Inst),
    Inst@1 = leave_sub(Dialog, Ctx, Inst, Sub_id),
    jump_and_render(Dialog, Ctx, Inst@1, Return_window).

-spec log_render_error(compiled_dialog(any(), any(), any()), binary(), telega@dialog@render:render_error()) -> nil.
log_render_error(Dialog, Window_id, Render_error) ->
    emit_dialog_event(Dialog, [~"telega", ~"dialog", ~"render_error"], Window_id, [{~"count", 1}]),
    logging:log(error, <<<<<<<<<<"[dialog:"/utf8, (erlang:element(2, Dialog))/binary>>/binary, "] failed to render window '"/utf8>>/binary, Window_id/binary>>/binary, "': "/utf8>>/binary, (telega@dialog@render:describe_error(Render_error))/binary>>).

-spec render_and_park(compiled_dialog(BHNI, BHNJ, BHNK), telega@dialog@types:window(binary(), BHNI, BHNJ, BHNK), telega@context:context(BHNI, BHNJ, BHNK), telega@flow@types:flow_instance(), binary()) -> {ok, {telega@context:context(BHNI, BHNJ, BHNK), telega@flow@types:flow_action(binary()), telega@flow@types:flow_instance()}} | {error, BHNJ}.
-doc(~" Render a window and park on `Wait`, keeping the dialog alive if the
 render fails.").
render_and_park(Dialog, Window, Ctx, Inst, State) ->
    case render_window(Dialog, Window, Ctx, Inst, State) of
        {ok, Inst@1} ->
            wait(Ctx, Inst@1);

        {error, Render_error} ->
            log_render_error(Dialog, erlang:element(2, Window), Render_error),
            wait(Ctx, Inst)
    end.

-spec apply_action(compiled_dialog(BHIY, BHIZ, BHJA), telega@context:context(BHIY, BHIZ, BHJA), telega@flow@types:flow_instance(), telega@dialog@types:dialog_action(binary())) -> {ok, {telega@context:context(BHIY, BHIZ, BHJA), telega@flow@types:flow_action(binary()), telega@flow@types:flow_instance()}} | {error, BHIZ}.
apply_action(Dialog, Ctx, Inst, Action) ->
    case Action of
        {stay, State} ->
            Inst@1 = save_state(Inst, State),
            case current_window(Dialog, Inst@1) of
                {ok, Window} ->
                    render_and_park(Dialog, Window, Ctx, Inst@1, State);

                {error, nil} ->
                    wait(Ctx, Inst@1)
            end;

        {goto, Window_id, State@1} ->
            Inst@2 = save_state(Inst, State@1),
            case gleam@dict:has_key(erlang:element(3, Dialog), Window_id) of
                true ->
                    {ok, {Ctx, {next_string, Window_id}, Inst@2}};

                false ->
                    log_unknown_window(Dialog, erlang:element(2, erlang:element(6, Inst@2)), Window_id),
                    wait(Ctx, Inst@2)
            end;

        {back, State@2} ->
            Inst@3 = save_state(Inst, State@2),
            case active_sub(Inst@3) of
                none ->
                    case erlang:element(4, erlang:element(6, Inst@3)) of
                        [] ->
                            apply_action(Dialog, Ctx, Inst@3, {stay, State@2});

                        _ ->
                            {ok, {Ctx, back, Inst@3}}
                    end;

                {some, Sub_id} ->
                    Prefix = <<Sub_id/binary, "."/utf8>>,
                    case erlang:element(4, erlang:element(6, Inst@3)) of
                        [Head | _] ->
                            case gleam_stdlib:string_starts_with(Head, Prefix) of
                                true ->
                                    {ok, {Ctx, back, Inst@3}};

                                false ->
                                    cancel_sub(Dialog, Ctx, Inst@3, Sub_id)
                            end;

                        [] ->
                            cancel_sub(Dialog, Ctx, Inst@3, Sub_id)
                    end
            end;

        {done, State@3} ->
            case active_sub(Inst) of
                {some, Sub_id@1} ->
                    finish_sub(Dialog, Ctx, Inst, Sub_id@1, State@3);

                none ->
                    finish_dialog(Dialog, Ctx, Inst, State@3)
            end;

        {start_sub, Sub_id@2, Args, State@4} ->
            start_sub(Dialog, Ctx, Inst, Sub_id@2, Args, State@4, fun() ->
                apply_action(Dialog, Ctx, Inst, {stay, State@4})
            end);

        {shown, Mode, Action@1} ->
            telega@scope:put(erlang:element(9, Ctx), {key, ~"dialog/show_mode"}, Mode),
            apply_action(Dialog, Ctx, Inst, Action@1)
    end.

-spec message_input(telega@flow@types:wait_result()) -> gleam@option:option(telega@dialog@types:message_input()).
-doc(~" Classify what the flow's auto-resume delivered. `Pending`, text and
 callbacks are handled before this and never reach it; a command is not a
 dialog event.").
message_input(Result) ->
    case Result of
        {photo_input, File_ids} ->
            {some, {photo_message, File_ids}};

        {video_input, File_id} ->
            {some, {video_message, File_id}};

        {voice_input, File_id@1} ->
            {some, {voice_message, File_id@1}};

        {audio_input, File_id@2} ->
            {some, {audio_message, File_id@2}};

        {location_input, Latitude, Longitude} ->
            {some, {location_message, Latitude, Longitude}};

        {command_input, _, _} ->
            none;

        {text_input, _} ->
            none;

        {data_callback, _} ->
            none;

        {bool_callback, _, _} ->
            none;

        pending ->
            none
    end.

-spec handle_message(compiled_dialog(BHFX, BHFY, BHFZ), telega@dialog@types:window(binary(), BHFX, BHFY, BHFZ), telega@context:context(BHFX, BHFY, BHFZ), telega@flow@types:flow_instance(), telega@flow@types:wait_result()) -> {ok, {telega@context:context(BHFX, BHFY, BHFZ), telega@flow@types:flow_action(binary()), telega@flow@types:flow_instance()}} | {error, BHFY}.
-doc(~" Route a non-text message to the window's `on_message`, if it has one.").
handle_message(Dialog, Window, Ctx, Inst, Result) ->
    case {erlang:element(6, Window), message_input(Result)} of
        {{some, On_message}, {some, Input}} ->
            State = load_state(Dialog, Ctx, Inst),
            case On_message(State, Input, Ctx) of
                {ok, Action} ->
                    apply_action(Dialog, Ctx, Inst, Action);

                {error, Error} ->
                    {error, Error}
            end;

        {_, _} ->
            wait(Ctx, Inst)
    end.

-spec render_and_wait(compiled_dialog(BHEP, BHEQ, BHER), telega@dialog@types:window(binary(), BHEP, BHEQ, BHER), telega@context:context(BHEP, BHEQ, BHER), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BHEP, BHEQ, BHER), telega@flow@types:flow_action(binary()), telega@flow@types:flow_instance()}} | {error, BHEQ}.
render_and_wait(Dialog, Window, Ctx, Inst) ->
    render_and_park(Dialog, Window, Ctx, Inst, load_state(Dialog, Ctx, Inst)).

-spec handle_text(compiled_dialog(BHIH, BHII, BHIJ), telega@dialog@types:window(binary(), BHIH, BHII, BHIJ), telega@context:context(BHIH, BHII, BHIJ), telega@flow@types:flow_instance(), binary()) -> {ok, {telega@context:context(BHIH, BHII, BHIJ), telega@flow@types:flow_action(binary()), telega@flow@types:flow_instance()}} | {error, BHII}.
handle_text(Dialog, Window, Ctx, Inst, Text) ->
    case erlang:element(5, Window) of
        {some, On_text} ->
            State = load_state(Dialog, Ctx, Inst),
            case On_text(State, Text, Ctx) of
                {ok, Action} ->
                    apply_action(Dialog, Ctx, Inst, Action);

                {error, Error} ->
                    {error, Error}
            end;

        none ->
            render_and_wait(Dialog, Window, Ctx, Inst)
    end.

-spec save_widget_store(telega@flow@types:flow_instance(), binary(), binary(), telega@dialog@types:widget_store()) -> telega@flow@types:flow_instance().
save_widget_store(Inst, Window_id, Widget_id, Store) ->
    telega@flow@instance:store_data(Inst, telega@dialog@widget:store_data_key(Window_id, Widget_id), telega@dialog@types:encode_store(Store)).

-spec handle_widget_event(compiled_dialog(BHHP, BHHQ, BHHR), telega@dialog@types:window(binary(), BHHP, BHHQ, BHHR), telega@context:context(BHHP, BHHQ, BHHR), telega@flow@types:flow_instance(), binary(), binary(), binary(), gleam@option:option(binary())) -> {ok, {telega@context:context(BHHP, BHHQ, BHHR), telega@flow@types:flow_action(binary()), telega@flow@types:flow_instance()}} | {error, BHHQ}.
handle_widget_event(Dialog, Window, Ctx, Inst, State, Widget_id, Cmd, Arg) ->
    case gleam@list:find(erlang:element(7, Window), fun(Candidate) ->
        erlang:element(2, Candidate) =:= Widget_id
    end) of
        {error, nil} ->
            wait(Ctx, Inst);

        {ok, Found} ->
            Store = load_widget_store(Inst, erlang:element(2, Window), Widget_id),
            Widget_ctx = {widget_ctx, State, Store, (erlang:element(10, Dialog))(Ctx), Ctx},
            case (erlang:element(4, Found))(Widget_ctx, Cmd, Arg) of
                {ok, {store_updated, Store@1}} ->
                    Inst@1 = save_widget_store(Inst, erlang:element(2, Window), Widget_id, Store@1),
                    apply_action(Dialog, Ctx, Inst@1, {stay, State});

                {ok, {emit, Action}} ->
                    apply_action(Dialog, Ctx, Inst, Action);

                {error, Error} ->
                    {error, Error}
            end
    end.

-spec parse_widget_event(telega@dialog@types:action_event()) -> {ok, {binary(), binary(), gleam@option:option(binary())}} | {error, nil}.
-doc(false).
parse_widget_event(Event) ->
    Codec = telega@dialog@widget:action_codec(),
    case {erlang:element(2, Event) =:= telega@keyboard:callback_data_id(Codec), erlang:element(3, Event)} of
        {true, {some, Rest}} ->
            _pipe = telega@keyboard:unpack_callback(<<(telega@keyboard:callback_data_prefix(Codec))/binary, Rest/binary>>, Codec),
            gleam@result:map(_pipe, fun(Callback) ->
                erlang:element(2, Callback)
            end);

        {_, _} ->
            {error, nil}
    end.

-spec emit_action_event(compiled_dialog(any(), any(), any()), binary(), telega@dialog@types:action_event()) -> nil.
emit_action_event(Dialog, Window_id, Event) ->
    telega@telemetry:execute([~"telega", ~"dialog", ~"action"], [{~"count", 1}], [{~"dialog_id", {string_value, erlang:element(2, Dialog)}}, {~"window_id", {string_value, Window_id}}, {~"action_id", {string_value, erlang:element(2, Event)}}]).

-spec answer_stale(compiled_dialog(BHGP, BHGQ, BHGR), telega@context:context(BHGP, BHGQ, BHGR), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BHGP, BHGQ, BHGR), telega@flow@types:flow_action(binary()), telega@flow@types:flow_instance()}} | {error, BHGQ}.
answer_stale(Dialog, Ctx, Inst) ->
    Labels = (erlang:element(10, Dialog))(Ctx),
    _ = telega@reply:answer_toast(Ctx, erlang:element(13, Labels)),
    wait(Ctx, Inst).

-spec pressed_message_id(telega@context:context(any(), any(), any())) -> gleam@option:option(integer()).
pressed_message_id(Ctx) ->
    case erlang:element(3, Ctx) of
        {callback_query_update, _, _, Query, _} ->
            case erlang:element(4, Query) of
                {some, {message_maybe_inaccessible_message, Message}} ->
                    {some, erlang:element(2, Message)};

                {some, {inaccessible_message_maybe_inaccessible_message, Message@1}} ->
                    {some, erlang:element(3, Message@1)};

                none ->
                    none
            end;

        _ ->
            none
    end.

-spec pressed_outdated_message(telega@context:context(any(), any(), any()), telega@flow@types:flow_instance()) -> boolean().
-doc(~" Whether the pressed message is not the tracked live dialog message.
 `False` when either id is unknown — an unverifiable press is processed
 normally.").
pressed_outdated_message(Ctx, Inst) ->
    case {pressed_message_id(Ctx), message_id(Inst)} of
        {{some, Pressed}, {some, Live}} ->
            Pressed /= Live;

        {_, _} ->
            false
    end.

-spec parse_callback_data(binary()) -> {ok, {binary(), binary(), telega@dialog@types:action_event()}} | {error, nil}.
-doc(~" Parse `dlg:<dialog_id>:<window_id>:<action_id>[:<arg>]` with the codec the
 buttons were packed with (`render.callback_codec`).").
parse_callback_data(Data) ->
    _pipe = telega@keyboard:unpack_callback(Data, telega@dialog@render:callback_codec()),
    gleam@result:map(_pipe, fun(Callback) ->
        erlang:element(2, Callback)
    end).

-spec handle_callback(compiled_dialog(BHFG, BHFH, BHFI), telega@dialog@types:window(binary(), BHFG, BHFH, BHFI), telega@context:context(BHFG, BHFH, BHFI), telega@flow@types:flow_instance(), binary()) -> {ok, {telega@context:context(BHFG, BHFH, BHFI), telega@flow@types:flow_action(binary()), telega@flow@types:flow_instance()}} | {error, BHFH}.
handle_callback(Dialog, Window, Ctx, Inst, Data) ->
    case parse_callback_data(Data) of
        {error, nil} ->
            wait(Ctx, Inst);

        {ok, {Dialog_id, Window_id, Event}} ->
            case {Dialog_id =:= erlang:element(2, Dialog), Window_id =:= erlang:element(2, Window)} of
                {false, _} ->
                    wait(Ctx, Inst);

                {true, false} ->
                    answer_stale(Dialog, Ctx, Inst);

                {true, true} ->
                    case pressed_outdated_message(Ctx, Inst) of
                        true ->
                            answer_stale(Dialog, Ctx, Inst);

                        false ->
                            State = load_state(Dialog, Ctx, Inst),
                            emit_action_event(Dialog, erlang:element(2, Window), Event),
                            case parse_widget_event(Event) of
                                {ok, {Widget_id, Cmd, Arg}} ->
                                    handle_widget_event(Dialog, Window, Ctx, Inst, State, Widget_id, Cmd, Arg);

                                {error, nil} ->
                                    case (erlang:element(4, Window))(State, Event, Ctx) of
                                        {ok, Action} ->
                                            apply_action(Dialog, Ctx, Inst, Action);

                                        {error, Error} ->
                                            {error, Error}
                                    end
                            end
                    end
            end
    end.

-spec answering_callback(telega@context:context(any(), any(), any()), fun(() -> BHDZ)) -> BHDZ.
-doc(~" Run `body`, then answer the callback query it was handling unless
 something already did (`dialog.alert` / `dialog.toast`, or a `reply.answer_*`).").
answering_callback(Ctx, Body) ->
    Result = Body(),
    telega@reply:answer_callback_once(Ctx),
    Result.

-spec clearing_widget_stash(telega@scope:scope(), fun(() -> BHEA)) -> BHEA.
-doc(~" Run `body`, then drop the widget stash whatever it returned.").
clearing_widget_stash(Update_scope, Body) ->
    Result = Body(),
    telega@dialog@widget:clear_stash(Update_scope),
    Result.

-spec window_step(compiled_dialog(BHEB, BHEC, BHED), telega@dialog@types:window(binary(), BHEB, BHEC, BHED)) -> fun((telega@context:context(BHEB, BHEC, BHED), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BHEB, BHEC, BHED), telega@flow@types:flow_action(binary()), telega@flow@types:flow_instance()}} | {error, BHEC}).
window_step(Dialog, Window) ->
    fun(Ctx, Inst) ->
        telega@dialog@widget:stash_stores(erlang:element(9, Ctx), erlang:element(3, erlang:element(6, Inst))),
        stash_caller(Ctx, Inst),
        clearing_widget_stash(erlang:element(9, Ctx), fun() ->
            answering_callback(Ctx, fun() ->
                case telega@flow@instance:get_wait_result(Inst) of
                    pending ->
                        render_and_wait(Dialog, Window, Ctx, Inst);

                    {data_callback, Value} ->
                        handle_callback(Dialog, Window, Ctx, Inst, Value);

                    {text_input, Value@1} ->
                        handle_text(Dialog, Window, Ctx, Inst, Value@1);

                    {bool_callback, _, _} ->
                        wait(Ctx, Inst);

                    Other ->
                        handle_message(Dialog, Window, Ctx, Inst, Other)
                end
            end)
        end)
    end.

-spec compile(compiled_dialog(BHDJ, BHDK, BHDL)) -> telega@flow@types:flow(binary(), BHDJ, BHDK, BHDL).
-doc(~" Compile a dialog into a flow. Window id = step name (identity
 converters), `on_error` is always set (the flow engine silently swallows
 errors otherwise): it logs, emits telemetry, and re-renders the current
 window best-effort.").
compile(Dialog) ->
    Flow_name = <<"__dialog:"/utf8, (erlang:element(2, Dialog))/binary>>,
    Builder = telega@flow@builder:new(Flow_name, erlang:element(8, Dialog), fun(Step) ->
        Step
    end, fun(Step) ->
        {ok, Step}
    end),
    Builder@1 = gleam@dict:fold(erlang:element(3, Dialog), Builder, fun(Builder@2, Window_id, Window) ->
        telega@flow@builder:add_step(Builder@2, Window_id, window_step(Dialog, Window))
    end),
    Builder@2 = telega@flow@builder:on_complete(Builder@1, fun(Ctx, Inst) ->
        telega@dialog@widget:stash_stores(erlang:element(9, Ctx), erlang:element(3, erlang:element(6, Inst))),
        stash_caller(Ctx, Inst),
        Result = case erlang:element(6, Dialog) of
            {some, On_done} ->
                On_done(load_state(Dialog, Ctx, Inst), Ctx);

            none ->
                {ok, Ctx}
        end,
        telega@dialog@widget:clear_stash(erlang:element(9, Ctx)),
        Result
    end),
    Builder@3 = telega@flow@builder:set_on_flow_exit(Builder@2, fun(Ctx, Inst) ->
        case message_id(Inst) of
            {some, Message_id} ->
                _ = telega@dialog@render:remove_keyboard(Ctx, erlang:element(3, erlang:element(3, Ctx)), Message_id),
                nil;

            none ->
                nil
        end,
        {ok, Ctx}
    end),
    Builder@4 = telega@flow@builder:on_error(Builder@3, fun(Ctx, Inst, Maybe_error) ->
        log_dialog_error(Dialog, Inst, Maybe_error),
        _ = try_render_current(Dialog, Ctx, Inst),
        {ok, Ctx}
    end),
    Builder@5 = case erlang:element(9, Dialog) of
        {some, Ms} ->
            telega@flow@builder:with_ttl(Builder@4, Ms);

        none ->
            Builder@4
    end,
    telega@flow@builder:build(Builder@5, erlang:element(4, Dialog)).

