-module(telega@testing@graph).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([default_texts/0, of_dialog_probing/4, of_dialog/2, of_flow/1, to_dot/1, to_mermaid/1]).
-export_type([graph/0, node_/0, node_kind/0, edge/0, edge_kind/0, transition/0, flow_desc/0]).
-moduledoc(~" Graph export for dialogs and flows — see the whole navigation map before
 running the bot.

 ```gleam
 import telega/testing/context
 import telega/testing/graph

 graph.of_dialog(dialog: booking_dialog(), ctx: context.context(session: Nil))
 |> graph.to_dot
 |> io.println
 ```

 Dialog graphs are **probed**, not guessed. A window's `render` is pure and
 its handlers are pure functions of the state, so the exporter renders every
 window, presses every button it finds (widget buttons included, routed the
 way the engine routes them) and records where the returned `DialogAction`
 points. Sub-dialogs are entered through the very `init`/`result` functions
 the engine uses, so their windows are probed with real sub state.

 Probing sees one state at a time: a `Goto` that only happens once the state
 says so is invisible until you probe that state. The same goes for text
 windows that validate their input — a rejected sample only ever draws the
 re-render. Pass sample states and texts your handlers accept to
 `of_dialog_probing` to widen the sweep.

 Probing **runs your handlers**. Windows are pure by contract, but a handler
 that writes to a database or calls the API on its way to a `Done` will do
 exactly that while the graph is built — so hand it a test context (mock
 client, test database), never a production one.

 Flow graphs are **declarative**. A flow's transitions are returned by its
 handlers (`Next`, `GoTo`, …), which are effectful and cannot be probed, so
 only what the builder knows is drawn: steps, conditionals, parallel
 fan-out/join, subflows, and the transitions the author declared with
 `flow/builder.declare_next` / `declare_choice` / `declare_complete` /
 `declare_cancel`. Steps left without any declared edge are marked
 `OpaqueNode` (dashed) — the honest signal that their navigation is only
 visible in the handler.

 Both graphs are deterministic strings, so they snapshot well:

 ```gleam
 graph.of_dialog(dialog:, ctx:) |> graph.to_mermaid |> birdie.snap(title: \"booking:graph\")
 ```").

-type graph() :: {graph, binary(), list(node_()), list(edge())}.

-type node_() :: {node, binary(), binary(), node_kind(), gleam@option:option(binary())}.

-type node_kind() :: entry_node | step_node | input_node | opaque_node | terminal_node | external_node.

-type edge() :: {edge, binary(), binary(), binary(), edge_kind()}.

-type edge_kind() :: declared | probed | unknown.

-type transition() :: {to_window, binary(), binary(), binary()} | {self_loop, binary(), binary()} | {to_done, binary(), binary()} | {to_back, binary(), binary()} | {to_sub, binary(), binary(), binary(), gleam@dict:dict(binary(), binary()), binary()} | {to_external, binary(), binary(), binary()}.

-type flow_desc() :: {flow_desc, binary(), list(binary()), binary(), list({binary(), list(binary()), binary()}), list({binary(), list(binary()), binary()}), list({binary(), flow_desc(), binary()}), list(telega@flow@types:declared_transition())}.

-spec default_texts() -> list(binary()).
-doc(~" Default sample text fed to `on_text` windows while probing.").
default_texts() ->
    [~"sample"].

-spec group_key(node_()) -> binary().
group_key(Node) ->
    gleam@option:unwrap(erlang:element(5, Node), ~"").

-spec compare_group_then_id(node_(), node_()) -> gleam@order:order().
compare_group_then_id(Left, Right) ->
    case gleam@string:compare(group_key(Left), group_key(Right)) of
        eq ->
            gleam@string:compare(erlang:element(2, Left), erlang:element(2, Right));

        Order ->
            Order
    end.

-spec node_rank(node_()) -> integer().
node_rank(Node) ->
    case erlang:element(4, Node) of
        entry_node ->
            0;

        step_node ->
            1;

        input_node ->
            1;

        opaque_node ->
            1;

        terminal_node ->
            2;

        external_node ->
            3
    end.

-spec sort_nodes(list(node_())) -> list(node_()).
sort_nodes(Nodes) ->
    gleam@list:sort(Nodes, fun(Left, Right) ->
        case gleam@int:compare(node_rank(Left), node_rank(Right)) of
            Order when Order =:= eq ->
                compare_group_then_id(Left, Right);

            Order@1 ->
                Order@1
        end
    end).

-spec dedupe_nodes(list(node_())) -> list(node_()).
dedupe_nodes(Nodes) ->
    _pipe = erlang:element(2, gleam@list:fold(Nodes, {maps:new(), []}, fun(Acc, Node) ->
        {Seen, Kept} = Acc,
        case gleam@dict:has_key(Seen, erlang:element(2, Node)) of
            true ->
                Acc;

            false ->
                {gleam@dict:insert(Seen, erlang:element(2, Node), nil), [Node | Kept]}
        end
    end)),
    lists:reverse(_pipe).

-spec synthetic_nodes(list(edge())) -> list(node_()).
synthetic_nodes(Edges) ->
    gleam@list:flat_map(Edges, fun(Edge) ->
        case erlang:element(3, Edge) of
            To when To =:= ~"__done" ->
                [{node, ~"__done", ~"done", terminal_node, none}];

            To@1 when To@1 =:= ~"__back" ->
                [{node, ~"__back", ~"back", terminal_node, none}];

            To@2 when To@2 =:= ~"__complete" ->
                [{node, ~"__complete", ~"complete", terminal_node, none}];

            To@3 when To@3 =:= ~"__cancel" ->
                [{node, ~"__cancel", ~"cancel", terminal_node, none}];

            To@4 ->
                case gleam_stdlib:string_starts_with(To@4, ~"__url:") of
                    true ->
                        [{node, To@4, gleam@string:drop_start(To@4, 6), external_node, none}];

                    false ->
                        []
                end
        end
    end).

-spec drop_covered_declarations(list(edge())) -> list(edge()).
-doc(~" A widget's declared `goto_targets` duplicate the edge its own event probe
 already found (a `multiselect` \"done\" button is both). Keep the probed one:
 it carries the button that triggers it. The declaration survives whenever
 probing missed the target — e.g. a \"done\" button hidden until enough items
 are selected.").
drop_covered_declarations(Edges) ->
    Probed = begin
        _pipe = Edges,
        _pipe@1 = gleam@list:filter(_pipe, fun(Edge) ->
            erlang:element(5, Edge) =:= probed
        end),
        gleam@list:map(_pipe@1, fun(Edge) ->
            <<<<(erlang:element(2, Edge))/binary, "\x{0}"/utf8>>/binary, (erlang:element(3, Edge))/binary>>
        end)
    end,
    gleam@list:filter(Edges, fun(Edge) ->
        case erlang:element(5, Edge) of
            declared ->
                not gleam@list:contains(Probed, <<<<(erlang:element(2, Edge))/binary, "\x{0}"/utf8>>/binary, (erlang:element(3, Edge))/binary>>);

            _ ->
                true
        end
    end).

-spec join_labels(list(binary())) -> binary().
join_labels(Labels) ->
    Unique = begin
        _pipe = Labels,
        _pipe@1 = gleam@list:filter(_pipe, fun(Label) ->
            Label /= ~""
        end),
        _pipe@2 = gleam@list:unique(_pipe@1),
        gleam@list:sort(_pipe@2, fun gleam@string:compare/2)
    end,
    case erlang:length(Unique) > 4 of
        true ->
            _pipe@3 = Unique,
            _pipe@4 = gleam@list:take(_pipe@3, 4),
            _pipe@5 = gleam@string:join(_pipe@4, ~", "),
            gleam@string:append(_pipe@5, ~"…");

        false ->
            gleam@string:join(Unique, ~", ")
    end.

-spec kind_key(edge_kind()) -> binary().
kind_key(Kind) ->
    case Kind of
        declared ->
            ~"declared";

        probed ->
            ~"probed";

        unknown ->
            ~"unknown"
    end.

-spec merge_edges(list(edge())) -> list(edge()).
merge_edges(Edges) ->
    _pipe = Edges,
    _pipe@1 = gleam@list:fold(_pipe, maps:new(), fun(Acc, Edge) ->
        Key = <<<<<<<<(erlang:element(2, Edge))/binary, "\x{0}"/utf8>>/binary, (erlang:element(3, Edge))/binary>>/binary, "\x{0}"/utf8>>/binary, (kind_key(erlang:element(5, Edge)))/binary>>,
        gleam@dict:upsert(Acc, Key, fun(Existing) ->
            case Existing of
                {some, {Kept, Labels}} ->
                    {Kept, [erlang:element(4, Edge) | Labels]};

                none ->
                    {Edge, [erlang:element(4, Edge)]}
            end
        end)
    end),
    _pipe@2 = maps:values(_pipe@1),
    _pipe@3 = gleam@list:map(_pipe@2, fun(Entry) ->
        {Edge, Labels} = Entry,
        {edge, erlang:element(2, Edge), erlang:element(3, Edge), join_labels(Labels), erlang:element(5, Edge)}
    end),
    gleam@list:sort(_pipe@3, fun(Left, Right) ->
        case gleam@string:compare(erlang:element(2, Left), erlang:element(2, Right)) of
            eq ->
                case gleam@string:compare(erlang:element(3, Left), erlang:element(3, Right)) of
                    eq ->
                        gleam@string:compare(erlang:element(4, Left), erlang:element(4, Right));

                    Order ->
                        Order
                end;

            Order@1 ->
                Order@1
        end
    end).

-spec finish(graph()) -> graph().
-doc(~" Add the synthetic nodes the edges reference, drop duplicates, merge parallel
 edges into one labelled edge and sort everything for stable output.").
finish(Graph) ->
    Edges = begin
        _pipe = merge_edges(erlang:element(4, Graph)),
        drop_covered_declarations(_pipe)
    end,
    Nodes = begin
        _pipe@1 = erlang:element(3, Graph),
        _pipe@2 = lists:append(_pipe@1, synthetic_nodes(Edges)),
        _pipe@3 = dedupe_nodes(_pipe@2),
        sort_nodes(_pipe@3)
    end,
    {graph, erlang:element(2, Graph), Nodes, Edges}.

-spec split_namespace(binary()) -> {gleam@option:option(binary()), binary()}.
split_namespace(Id) ->
    case gleam@string:split_once(Id, ~".") of
        {ok, {Prefix, Rest}} ->
            {{some, Prefix}, Rest};

        {error, nil} ->
            {none, Id}
    end.

-spec window_node(telega@dialog@types:window(binary(), any(), any(), any())) -> node_().
window_node(Window) ->
    {Group, Label} = split_namespace(erlang:element(2, Window)),
    Kind = case erlang:element(5, Window) of
        {some, _} ->
            input_node;

        none ->
            step_node
    end,
    {node, erlang:element(2, Window), Label, Kind, Group}.

-spec result_unwrap_list({ok, list(BYYC)} | {error, nil}) -> list(BYYC).
result_unwrap_list(Result) ->
    case Result of
        {ok, Value} ->
            Value;

        {error, nil} ->
            []
    end.

-spec done_edges(binary(), binary(), gleam@dict:dict(binary(), list(binary()))) -> list(edge()).
-doc(~" A `Done` inside a sub-dialog is not the end of the dialog — it hands the
 result back to the window that started the sub.").
done_edges(From, Label, Starters) ->
    Returns = case split_namespace(From) of
        {{some, Sub_id}, _} ->
            _pipe = gleam_stdlib:map_get(Starters, Sub_id),
            result_unwrap_list(_pipe);

        {none, _} ->
            []
    end,
    case Returns of
        [] ->
            [{edge, From, ~"__done", Label, probed}];

        Parents ->
            gleam@list:map(Parents, fun(Parent) ->
                {edge, From, Parent, <<Label/binary, " ▸ return"/utf8>>, probed}
            end)
    end.

-spec external_id(binary()) -> binary().
external_id(Url) ->
    <<"__url:"/utf8, Url/binary>>.

-spec edge_of_transition(transition(), telega@dialog@engine:compiled_dialog(any(), any(), any()), gleam@dict:dict(binary(), list(binary()))) -> list(edge()).
edge_of_transition(Transition, Compiled, Starters) ->
    case Transition of
        {to_window, From, To, Label} ->
            [{edge, From, To, Label, probed}];

        {self_loop, From@1, Label@1} ->
            [{edge, From@1, From@1, Label@1, probed}];

        {to_back, From@2, Label@2} ->
            [{edge, From@2, ~"__back", Label@2, unknown}];

        {to_external, From@3, Url, Label@3} ->
            [{edge, From@3, external_id(Url), Label@3, declared}];

        {to_sub, From@4, Sub_id, Label@4, _, _} ->
            case gleam_stdlib:map_get(erlang:element(7, Compiled), Sub_id) of
                {ok, Sub} ->
                    [{edge, From@4, erlang:element(3, Sub), <<<<Label@4/binary, " ▸ "/utf8>>/binary, Sub_id/binary>>, declared}];

                {error, nil} ->
                    []
            end;

        {to_done, From@5, Label@5} ->
            done_edges(From@5, Label@5, Starters)
    end.

-spec sub_starters(list(transition())) -> gleam@dict:dict(binary(), list(binary())).
-doc(~" Which windows start which sub-dialog — a sub's `Done` returns to them.").
sub_starters(Transitions) ->
    gleam@list:fold(Transitions, maps:new(), fun(Acc, Transition) ->
        case Transition of
            {to_sub, From, Sub_id, _, _, _} ->
                gleam@dict:upsert(Acc, Sub_id, fun(Existing) ->
                    case Existing of
                        {some, Starters} ->
                            [From | Starters];

                        none ->
                            [From]
                    end
                end);

            _ ->
                Acc
        end
    end).

-spec transitions_of(binary(), binary(), telega@dialog@types:dialog_action(binary())) -> list(transition()).
transitions_of(From, Label, Action) ->
    case Action of
        {stay, _} ->
            [{self_loop, From, Label}];

        {goto, Window_id, _} ->
            [{to_window, From, Window_id, Label}];

        {back, _} ->
            [{to_back, From, Label}];

        {done, _} ->
            [{to_done, From, Label}];

        {start_sub, Sub_id, Args, State} ->
            [{to_sub, From, Sub_id, Label, Args, State}];

        {shown, _, Action@1} ->
            transitions_of(From, Label, Action@1)
    end.

-spec probe_sub_results(telega@dialog@engine:compiled_dialog(BYWU, BYWV, BYWW), telega@context:context(BYWU, BYWV, BYWW), list({binary(), telega@dialog@types:window(binary(), BYWU, BYWV, BYWW)}), list(transition())) -> list(transition()).
-doc(~" Feed each `StartSub` back into the starting window's `on_sub_result`, so
 the return path shows up in the graph too. A sub's *final* state is
 whatever its own windows made of it, which no probe can know: the sub's
 starting state stands in for it.").
probe_sub_results(Compiled, Ctx, Windows, Transitions) ->
    gleam@list:flat_map(Transitions, fun(Transition) ->
        case Transition of
            {to_sub, From, Sub_id, _, Args, State} ->
                case {gleam_stdlib:map_get(erlang:element(7, Compiled), Sub_id), gleam@list:key_find(Windows, From)} of
                    {{ok, Sub}, {ok, Window}} ->
                        case gleam_stdlib:map_get(erlang:element(8, Window), Sub_id) of
                            {error, nil} ->
                                [];

                            {ok, Handler} ->
                                case Handler(State, (erlang:element(4, Sub))(Ctx, State, Args), Ctx) of
                                    {ok, Action} ->
                                        transitions_of(From, <<Sub_id/binary, " result"/utf8>>, Action);

                                    {error, _} ->
                                        []
                                end
                        end;

                    {_, _} ->
                        []
                end;

            _ ->
                []
        end
    end).

-spec parse_widget_action(binary()) -> {ok, {binary(), binary()}} | {error, nil}.
-doc(~" `w:<widget_id>:<cmd>` — the action-id namespace reserved for widgets.").
parse_widget_action(Action_id) ->
    case gleam@string:split(Action_id, ~":") of
        [~"w", Widget_id, Cmd] ->
            {ok, {Widget_id, Cmd}};

        _ ->
            {error, nil}
    end.

-spec press(telega@context:context(BYVE, BYVF, BYVG), telega@dialog@types:labels(), telega@dialog@types:window(binary(), BYVE, BYVF, BYVG), binary(), binary(), gleam@option:option(binary())) -> list(transition()).
-doc(~" Press one button the way the engine does: widget action ids go to the
 widget's `on_event`, everything else to the window's `on_action`.").
press(Ctx, Labels, Window, State, Action_id, Arg) ->
    case parse_widget_action(Action_id) of
        {ok, {Widget_id, Cmd}} ->
            case gleam@list:find(erlang:element(7, Window), fun(Item) ->
                erlang:element(2, Item) =:= Widget_id
            end) of
                {error, nil} ->
                    [];

                {ok, Item} ->
                    Wctx = {widget_ctx, State, telega@dialog@types:new_store(), Labels, Ctx},
                    case (erlang:element(4, Item))(Wctx, Cmd, Arg) of
                        {ok, {store_updated, _}} ->
                            [{self_loop, erlang:element(2, Window), <<"widget:"/utf8, Widget_id/binary>>}];

                        {ok, {emit, Action}} ->
                            transitions_of(erlang:element(2, Window), <<<<Widget_id/binary, ":"/utf8>>/binary, Cmd/binary>>, Action);

                        {error, _} ->
                            []
                    end
            end;

        {error, nil} ->
            case (erlang:element(4, Window))(State, {action_event, Action_id, Arg}, Ctx) of
                {ok, Action@1} ->
                    transitions_of(erlang:element(2, Window), Action_id, Action@1);

                {error, _} ->
                    []
            end
    end.

-spec probe_button(telega@context:context(BYUT, BYUU, BYUV), telega@dialog@types:labels(), telega@dialog@types:window(binary(), BYUT, BYUU, BYUV), binary(), telega@dialog@types:dialog_button()) -> list(transition()).
probe_button(Ctx, Labels, Window, State, Button) ->
    case Button of
        {action_button, _, Action_id} ->
            press(Ctx, Labels, Window, State, Action_id, none);

        {action_arg_button, _, Action_id@1, Arg} ->
            press(Ctx, Labels, Window, State, Action_id@1, {some, Arg});

        {url_button, Text, Url} ->
            [{to_external, erlang:element(2, Window), Url, Text}];

        {web_app_button, Text@1, Url@1} ->
            [{to_external, erlang:element(2, Window), Url@1, Text@1}];

        {noop_button, _} ->
            []
    end.

-spec probe_window(telega@context:context(BYUG, BYUH, BYUI), telega@dialog@types:labels(), telega@dialog@types:window(binary(), BYUG, BYUH, BYUI), list(binary()), list(binary())) -> list(transition()).
probe_window(Ctx, Labels, Window, States, Texts) ->
    gleam@list:flat_map(States, fun(State) ->
        telega@dialog@widget:stash_stores(erlang:element(9, Ctx), maps:new()),
        Rendered = (erlang:element(3, Window))(State, Ctx),
        Widget_rows = gleam@list:flat_map(erlang:element(7, Window), fun(Item) ->
            (erlang:element(3, Item))({widget_ctx, State, telega@dialog@types:new_store(), Labels, Ctx})
        end),
        Buttons = lists:append(lists:append(erlang:element(3, Rendered), Widget_rows)),
        From_buttons = gleam@list:flat_map(Buttons, fun(_capture) ->
            probe_button(Ctx, Labels, Window, State, _capture)
        end),
        From_text = case erlang:element(5, Window) of
            none ->
                [];

            {some, On_text} ->
                gleam@list:flat_map(Texts, fun(Text) ->
                    case On_text(State, Text, Ctx) of
                        {ok, Action} ->
                            transitions_of(erlang:element(2, Window), ~"text", Action);

                        {error, _} ->
                            []
                    end
                end)
        end,
        lists:append(From_buttons, From_text)
    end).

-spec fallback_states(list(binary()), telega@dialog@engine:compiled_sub(BYWH, BYWI, BYWJ), telega@dialog@engine:compiled_dialog(BYWH, BYWI, BYWJ), telega@context:context(BYWH, BYWI, BYWJ)) -> list(binary()).
fallback_states(States, Sub, Compiled, Ctx) ->
    case States of
        [] ->
            [(erlang:element(4, Sub))(Ctx, (erlang:element(5, Compiled))(Ctx), maps:new())];

        States@1 ->
            States@1
    end.

-spec sub_states(telega@dialog@engine:compiled_dialog(BYVU, BYVV, BYVW), telega@context:context(BYVU, BYVV, BYVW), gleam@option:option(binary()), list(transition())) -> list(binary()).
-doc(~" The states a sub-dialog's windows are probed with: the sub's own `init`
 applied to every `StartSub` found in the parent.").
sub_states(Compiled, Ctx, Sub_id, Transitions) ->
    case Sub_id of
        none ->
            [];

        {some, Sub_id@1} ->
            case gleam_stdlib:map_get(erlang:element(7, Compiled), Sub_id@1) of
                {error, nil} ->
                    [];

                {ok, Sub} ->
                    _pipe = Transitions,
                    _pipe@1 = gleam@list:filter_map(_pipe, fun(Transition) ->
                        case Transition of
                            {to_sub, _, Found, _, Args, State} when Found =:= Sub_id@1 ->
                                {ok, (erlang:element(4, Sub))(Ctx, State, Args)};

                            _ ->
                                {error, nil}
                        end
                    end),
                    _pipe@2 = fallback_states(_pipe@1, Sub, Compiled, Ctx),
                    gleam@list:unique(_pipe@2)
            end
    end.

-spec of_dialog_probing(telega@dialog:dialog(BYTM, BYTN, BYTO, BYTP), telega@context:context(BYTN, BYTO, BYTP), list(BYTM), list(binary())) -> graph().
-doc(~" Build the navigation graph of a dialog, probing every window with the
 initial state plus `states`, and every text window with `texts`.

 Extra states uncover state-dependent navigation: a window that renders a
 \"continue\" button only once a choice is made contributes its edge only when
 probed with a state that has one.").
of_dialog_probing(Dialog, Ctx, States, Texts) ->
    Compiled = telega@dialog:compiled(Dialog),
    Encode = telega@dialog:state_encoder(Dialog),
    Labels = (erlang:element(10, Compiled))(Ctx),
    Parent_states = begin
        _pipe = [(erlang:element(5, Compiled))(Ctx) | gleam@list:map(States, Encode)],
        gleam@list:unique(_pipe)
    end,
    Windows = begin
        _pipe@1 = erlang:element(3, Compiled),
        _pipe@2 = maps:to_list(_pipe@1),
        gleam@list:sort(_pipe@2, fun(Left, Right) ->
            gleam@string:compare(erlang:element(1, Left), erlang:element(1, Right))
        end)
    end,
    {Own_windows, Sub_windows} = gleam@list:partition(Windows, fun(Entry) ->
        case split_namespace(erlang:element(1, Entry)) of
            {none, _} ->
                true;

            {{some, _}, _} ->
                false
        end
    end),
    Own_transitions = gleam@list:flat_map(Own_windows, fun(Entry) ->
        probe_window(Ctx, Labels, erlang:element(2, Entry), Parent_states, Texts)
    end),
    Sub_transitions = gleam@list:flat_map(Sub_windows, fun(Entry) ->
        States@1 = sub_states(Compiled, Ctx, erlang:element(1, split_namespace(erlang:element(1, Entry))), Own_transitions),
        probe_window(Ctx, Labels, erlang:element(2, Entry), States@1, Texts)
    end),
    Result_transitions = probe_sub_results(Compiled, Ctx, Own_windows, Own_transitions),
    telega@dialog@widget:clear_stash(erlang:element(9, Ctx)),
    Transitions = begin
        _pipe@3 = Own_transitions,
        _pipe@4 = lists:append(_pipe@3, Sub_transitions),
        lists:append(_pipe@4, Result_transitions)
    end,
    Starters = sub_starters(Transitions),
    Widget_edges = gleam@list:flat_map(Windows, fun(Entry) ->
        Window = erlang:element(2, Entry),
        gleam@list:flat_map(erlang:element(7, Window), fun(Item) ->
            gleam@list:map(erlang:element(5, Item), fun(Target) ->
                {edge, erlang:element(2, Window), Target, <<"widget:"/utf8, (erlang:element(2, Item))/binary>>, declared}
            end)
        end)
    end),
    Edges = begin
        _pipe@5 = [{edge, ~"__entry", erlang:element(4, Compiled), ~"start", declared}],
        _pipe@6 = lists:append(_pipe@5, gleam@list:flat_map(Transitions, fun(_capture) ->
            edge_of_transition(_capture, Compiled, Starters)
        end)),
        lists:append(_pipe@6, Widget_edges)
    end,
    Nodes = begin
        _pipe@7 = [{node, ~"__entry", erlang:element(2, Compiled), entry_node, none}],
        lists:append(_pipe@7, gleam@list:map(Windows, fun(Entry) ->
            window_node(erlang:element(2, Entry))
        end))
    end,
    finish({graph, erlang:element(2, Compiled), Nodes, Edges}).

-spec of_dialog(telega@dialog:dialog(any(), BYTC, BYTD, BYTE), telega@context:context(BYTC, BYTD, BYTE)) -> graph().
-doc(~" Build the navigation graph of a dialog, probing every window with its
 initial state.").
of_dialog(Dialog, Ctx) ->
    of_dialog_probing(Dialog, Ctx, [], default_texts()).

-spec mark_opaque(list(node_()), list(edge())) -> list(node_()).
-doc(~" A step with no declared outgoing edge navigates from inside its handler.").
mark_opaque(Nodes, Edges) ->
    gleam@list:map(Nodes, fun(Node) ->
        case erlang:element(4, Node) of
            step_node ->
                case gleam@list:any(Edges, fun(Edge) ->
                    erlang:element(2, Edge) =:= erlang:element(2, Node)
                end) of
                    true ->
                        Node;

                    false ->
                        {node, erlang:element(2, Node), erlang:element(3, Node), opaque_node, erlang:element(5, Node)}
                end;

            _ ->
                Node
        end
    end).

-spec desc_graph(flow_desc(), binary()) -> {list(node_()), list(edge())}.
desc_graph(Desc, Prefix) ->
    Group = case Prefix of
        ~"" ->
            none;

        _ ->
            {some, erlang:element(2, Desc)}
    end,
    Qualify = fun(Step) ->
        <<Prefix/binary, Step/binary>>
    end,
    Step_nodes = gleam@list:map(erlang:element(3, Desc), fun(Step) ->
        {node, Qualify(Step), Step, step_node, Group}
    end),
    Conditional_edges = gleam@list:flat_map(erlang:element(5, Desc), fun(Conditional) ->
        {From, Targets, Fallback} = Conditional,
        Branches = gleam@list:index_map(Targets, fun(Target, Index) ->
            {edge, Qualify(From), Qualify(Target), <<"if #"/utf8, (erlang:integer_to_binary(Index + 1))/binary>>, declared}
        end),
        [{edge, Qualify(From), Qualify(Fallback), ~"else", declared} | Branches]
    end),
    Parallel_edges = gleam@list:flat_map(erlang:element(6, Desc), fun(Config) ->
        {Trigger, Steps, Join} = Config,
        gleam@list:flat_map(Steps, fun(Step) ->
            [{edge, Qualify(Trigger), Qualify(Step), ~"parallel", declared}, {edge, Qualify(Step), Qualify(Join), ~"join", declared}]
        end)
    end),
    {Sub_nodes, Sub_edges} = gleam@list:fold(erlang:element(7, Desc), {[], []}, fun(Acc, Subflow) ->
        {Trigger, Sub, Return_step} = Subflow,
        Sub_prefix = <<(erlang:element(2, Sub))/binary, "."/utf8>>,
        {Nodes, Edges} = desc_graph(Sub, Sub_prefix),
        Return_node = {node, <<Sub_prefix/binary, "__return"/utf8>>, ~"return", terminal_node, {some, erlang:element(2, Sub)}},
        Wiring = [{edge, Qualify(Trigger), <<Sub_prefix/binary, (erlang:element(4, Sub))/binary>>, <<"subflow "/utf8, (erlang:element(2, Sub))/binary>>, declared}, {edge, <<Sub_prefix/binary, "__return"/utf8>>, Qualify(Return_step), ~"return", declared}],
        {lists:append(erlang:element(1, Acc), [Return_node | Nodes]), lists:append(erlang:element(2, Acc), lists:append(Edges, Wiring))}
    end),
    Declared_edges = gleam@list:flat_map(erlang:element(8, Desc), fun(Declared) ->
        gleam@list:map(erlang:element(3, Declared), fun(Target) ->
            case Target of
                {to_step, Step} ->
                    {edge, Qualify(erlang:element(2, Declared)), Qualify(Step), ~"next", declared};

                to_complete ->
                    {edge, Qualify(erlang:element(2, Declared)), ~"__complete", ~"complete", declared};

                to_cancel ->
                    {edge, Qualify(erlang:element(2, Declared)), ~"__cancel", ~"cancel", declared}
            end
        end)
    end),
    Edges = begin
        _pipe = Conditional_edges,
        _pipe@1 = lists:append(_pipe, Parallel_edges),
        _pipe@2 = lists:append(_pipe@1, Declared_edges),
        lists:append(_pipe@2, Sub_edges)
    end,
    Nodes = lists:append(Step_nodes, Sub_nodes),
    {mark_opaque(Nodes, Edges), Edges}.

-spec describe_dynamic(telega@flow@types:flow(gleam@dynamic:dynamic_(), any(), any(), any()), integer()) -> flow_desc().
-doc(~" The same description for an already type-erased subflow. Kept separate from
 `describe` because a single function cannot recurse at two different step
 types.").
describe_dynamic(Flow, Depth) ->
    {flow_desc, erlang:element(2, Flow), maps:keys(erlang:element(3, Flow)), (erlang:element(5, Flow))(erlang:element(4, Flow)), gleam@list:map(erlang:element(11, Flow), fun(Conditional) ->
        {erlang:element(2, Conditional), gleam@list:map(erlang:element(3, Conditional), fun(Condition) ->
            (erlang:element(5, Flow))(erlang:element(2, Condition))
        end), (erlang:element(5, Flow))(erlang:element(4, Conditional))}
    end), gleam@list:map(erlang:element(12, Flow), fun(Config) ->
        {erlang:element(2, Config), gleam@list:map(erlang:element(3, Config), erlang:element(5, Flow)), (erlang:element(5, Flow))(erlang:element(4, Config))}
    end), case Depth =< 0 of
        true ->
            [];

        false ->
            gleam@list:map(erlang:element(13, Flow), fun(Subflow) ->
                {erlang:element(2, Subflow), describe_dynamic(erlang:element(3, Subflow), Depth - 1), (erlang:element(5, Flow))(erlang:element(4, Subflow))}
            end)
    end, erlang:element(14, Flow)}.

-spec describe(telega@flow@types:flow(any(), any(), any(), any())) -> flow_desc().
describe(Flow) ->
    {flow_desc, erlang:element(2, Flow), maps:keys(erlang:element(3, Flow)), (erlang:element(5, Flow))(erlang:element(4, Flow)), gleam@list:map(erlang:element(11, Flow), fun(Conditional) ->
        {erlang:element(2, Conditional), gleam@list:map(erlang:element(3, Conditional), fun(Condition) ->
            (erlang:element(5, Flow))(erlang:element(2, Condition))
        end), (erlang:element(5, Flow))(erlang:element(4, Conditional))}
    end), gleam@list:map(erlang:element(12, Flow), fun(Config) ->
        {erlang:element(2, Config), gleam@list:map(erlang:element(3, Config), erlang:element(5, Flow)), (erlang:element(5, Flow))(erlang:element(4, Config))}
    end), gleam@list:map(erlang:element(13, Flow), fun(Subflow) ->
        {erlang:element(2, Subflow), describe_dynamic(erlang:element(3, Subflow), 3), (erlang:element(5, Flow))(erlang:element(4, Subflow))}
    end), erlang:element(14, Flow)}.

-spec of_flow(telega@flow@types:flow(any(), any(), any(), any())) -> graph().
-doc(~" Build the declarative skeleton of a flow: steps, conditional branches,
 parallel fan-out/join and subflows.

 Transitions returned by step handlers (`Next`, `GoTo`, `Complete`) are not
 visible here — handlers are effectful and are never called. Steps with no
 declared outgoing edge are marked `OpaqueNode`.").
of_flow(Flow) ->
    Desc = describe(Flow),
    {Nodes, Edges} = desc_graph(Desc, ~""),
    finish({graph, erlang:element(2, Desc), [{node, ~"__entry", erlang:element(2, Desc), entry_node, none} | Nodes], [{edge, ~"__entry", erlang:element(4, Desc), ~"start", declared} | Edges]}).

-spec dot_edge_style(edge_kind()) -> binary().
dot_edge_style(Kind) ->
    case Kind of
        declared ->
            ~"";

        probed ->
            ~", color=\"#555555\"";

        unknown ->
            ~", style=dashed, color=\"#999999\""
    end.

-spec dot_escape(binary()) -> binary().
dot_escape(Value) ->
    _pipe = Value,
    _pipe@1 = gleam@string:replace(_pipe, ~"\\", ~"\\\\"),
    _pipe@2 = gleam@string:replace(_pipe@1, ~"\"", ~"\\\""),
    gleam@string:replace(_pipe@2, ~"\n", ~"\\n").

-spec dot_node_style(node_kind()) -> binary().
dot_node_style(Kind) ->
    case Kind of
        entry_node ->
            ~", shape=circle, style=filled, fillcolor=\"#d9e8ff\"";

        step_node ->
            ~"";

        input_node ->
            ~", style=\"rounded,filled\", fillcolor=\"#eef6ec\"";

        opaque_node ->
            ~", style=\"rounded,dashed\", color=\"#999999\"";

        terminal_node ->
            ~", shape=doublecircle, style=filled, fillcolor=\"#f2f2f2\"";

        external_node ->
            ~", shape=note, color=\"#999999\""
    end.

-spec dot_node(node_()) -> binary().
dot_node(Node) ->
    <<<<<<<<<<<<"\""/utf8, (dot_escape(erlang:element(2, Node)))/binary>>/binary, "\" [label=\""/utf8>>/binary, (dot_escape(erlang:element(3, Node)))/binary>>/binary, "\""/utf8>>/binary, (dot_node_style(erlang:element(4, Node)))/binary>>/binary, "];"/utf8>>.

-spec group_by_name(list(node_())) -> list({binary(), list(node_())}).
group_by_name(Nodes) ->
    _pipe = Nodes,
    _pipe@1 = gleam@list:fold(_pipe, maps:new(), fun(Acc, Node) ->
        Name = group_key(Node),
        gleam@dict:upsert(Acc, Name, fun(Existing) ->
            case Existing of
                {some, Kept} ->
                    [Node | Kept];

                none ->
                    [Node]
            end
        end)
    end),
    _pipe@2 = maps:to_list(_pipe@1),
    _pipe@3 = gleam@list:map(_pipe@2, fun(Entry) ->
        {erlang:element(1, Entry), lists:reverse(erlang:element(2, Entry))}
    end),
    gleam@list:sort(_pipe@3, fun(Left, Right) ->
        gleam@string:compare(erlang:element(1, Left), erlang:element(1, Right))
    end).

-spec to_dot(graph()) -> binary().
-doc(~" Render the graph as Graphviz DOT. Pipe it to `dot -Tsvg`.").
to_dot(Graph) ->
    Header = <<<<<<<<<<"digraph \""/utf8, (dot_escape(erlang:element(2, Graph)))/binary>>/binary, "\" {\n"/utf8>>/binary, "  rankdir=LR;\n"/utf8>>/binary, "  node [shape=box, style=rounded, fontname=\"Helvetica\"];\n"/utf8>>/binary, "  edge [fontname=\"Helvetica\", fontsize=10];\n"/utf8>>,
    {Grouped, Plain} = gleam@list:partition(erlang:element(3, Graph), fun(Node) ->
        erlang:element(5, Node) /= none
    end),
    Plain_lines = begin
        _pipe = Plain,
        _pipe@1 = gleam@list:map(_pipe, fun(Node) ->
            <<"  "/utf8, (dot_node(Node))/binary>>
        end),
        gleam@string:join(_pipe@1, ~"\n")
    end,
    Cluster_lines = begin
        _pipe@2 = Grouped,
        _pipe@3 = group_by_name(_pipe@2),
        _pipe@4 = gleam@list:map(_pipe@3, fun(Entry) ->
            {Name, Nodes} = Entry,
            <<<<<<<<<<<<"  subgraph \"cluster_"/utf8, (dot_escape(Name))/binary>>/binary, "\" {\n    label=\""/utf8>>/binary, (dot_escape(Name))/binary>>/binary, "\";\n    style=dashed;\n    color=\"#999999\";\n"/utf8>>/binary, (begin
                _pipe@5 = Nodes,
                _pipe@6 = gleam@list:map(_pipe@5, fun(Node) ->
                    <<"    "/utf8, (dot_node(Node))/binary>>
                end),
                gleam@string:join(_pipe@6, ~"\n")
            end)/binary>>/binary, "\n  }"/utf8>>
        end),
        gleam@string:join(_pipe@4, ~"\n")
    end,
    Edge_lines = begin
        _pipe@5 = erlang:element(4, Graph),
        _pipe@6 = gleam@list:map(_pipe@5, fun(Edge) ->
            <<<<<<<<<<<<<<<<"  \""/utf8, (dot_escape(erlang:element(2, Edge)))/binary>>/binary, "\" -> \""/utf8>>/binary, (dot_escape(erlang:element(3, Edge)))/binary>>/binary, "\" [label=\""/utf8>>/binary, (dot_escape(erlang:element(4, Edge)))/binary>>/binary, "\""/utf8>>/binary, (dot_edge_style(erlang:element(5, Edge)))/binary>>/binary, "];"/utf8>>
        end),
        gleam@string:join(_pipe@6, ~"\n")
    end,
    _pipe@7 = [Header, Plain_lines, Cluster_lines, ~"", Edge_lines, ~"}\n"],
    _pipe@8 = gleam@list:filter(_pipe@7, fun(Part) ->
        Part /= ~""
    end),
    gleam@string:join(_pipe@8, ~"\n").

-spec mermaid_escape(binary()) -> binary().
mermaid_escape(Value) ->
    _pipe = Value,
    _pipe@1 = gleam@string:replace(_pipe, ~"\"", ~"#quot;"),
    gleam@string:replace(_pipe@1, ~"\n", ~" ").

-spec mermaid_node(node_(), binary()) -> binary().
mermaid_node(Node, Id) ->
    Label = <<<<"\""/utf8, (mermaid_escape(erlang:element(3, Node)))/binary>>/binary, "\""/utf8>>,
    case erlang:element(4, Node) of
        entry_node ->
            <<<<<<Id/binary, "(["/utf8>>/binary, Label/binary>>/binary, "])"/utf8>>;

        terminal_node ->
            <<<<<<Id/binary, "(["/utf8>>/binary, Label/binary>>/binary, "])"/utf8>>;

        input_node ->
            <<<<<<Id/binary, "[/"/utf8>>/binary, Label/binary>>/binary, "/]"/utf8>>;

        opaque_node ->
            <<<<<<Id/binary, "["/utf8>>/binary, Label/binary>>/binary, "]"/utf8>>;

        external_node ->
            <<<<<<Id/binary, ">"/utf8>>/binary, Label/binary>>/binary, "]"/utf8>>;

        step_node ->
            <<<<<<Id/binary, "["/utf8>>/binary, Label/binary>>/binary, "]"/utf8>>
    end.

-spec unwrap_or({ok, binary()} | {error, nil}, binary()) -> binary().
unwrap_or(Result, Fallback) ->
    case Result of
        {ok, Value} ->
            Value;

        {error, nil} ->
            Fallback
    end.

-spec to_mermaid(graph()) -> binary().
-doc(~" Render the graph as a Mermaid `flowchart`. Renders inline in GitHub and in
 the docs without a local Graphviz.").
to_mermaid(Graph) ->
    Ids = begin
        _pipe = erlang:element(3, Graph),
        _pipe@1 = gleam@list:index_map(_pipe, fun(Node, Index) ->
            {erlang:element(2, Node), <<"n"/utf8, (erlang:integer_to_binary(Index))/binary>>}
        end),
        maps:from_list(_pipe@1)
    end,
    Short = fun(Id) ->
        _pipe@2 = gleam_stdlib:map_get(Ids, Id),
        unwrap_or(_pipe@2, Id)
    end,
    {Grouped, Plain} = gleam@list:partition(erlang:element(3, Graph), fun(Node) ->
        erlang:element(5, Node) /= none
    end),
    Plain_lines = begin
        _pipe@2 = Plain,
        _pipe@3 = gleam@list:map(_pipe@2, fun(Node) ->
            <<"  "/utf8, (mermaid_node(Node, Short(erlang:element(2, Node))))/binary>>
        end),
        gleam@string:join(_pipe@3, ~"\n")
    end,
    Cluster_lines = begin
        _pipe@4 = Grouped,
        _pipe@5 = group_by_name(_pipe@4),
        _pipe@6 = gleam@list:index_map(_pipe@5, fun(Entry, Index) ->
            {Name, Nodes} = Entry,
            <<<<<<<<<<<<"  subgraph g"/utf8, (erlang:integer_to_binary(Index))/binary>>/binary, "[\""/utf8>>/binary, (mermaid_escape(Name))/binary>>/binary, "\"]\n"/utf8>>/binary, (begin
                _pipe@7 = Nodes,
                _pipe@8 = gleam@list:map(_pipe@7, fun(Node) ->
                    <<"    "/utf8, (mermaid_node(Node, Short(erlang:element(2, Node))))/binary>>
                end),
                gleam@string:join(_pipe@8, ~"\n")
            end)/binary>>/binary, "\n  end"/utf8>>
        end),
        gleam@string:join(_pipe@6, ~"\n")
    end,
    Edge_lines = begin
        _pipe@7 = erlang:element(4, Graph),
        _pipe@8 = gleam@list:map(_pipe@7, fun(Edge) ->
            Arrow = case erlang:element(5, Edge) of
                unknown ->
                    ~" -.->";

                _ ->
                    ~" -->"
            end,
            <<<<<<<<"  "/utf8, (Short(erlang:element(2, Edge)))/binary>>/binary, Arrow/binary>>/binary, (case erlang:element(4, Edge) of
                ~"" ->
                    ~" ";

                Label ->
                    <<<<"|\""/utf8, (mermaid_escape(Label))/binary>>/binary, "\"| "/utf8>>
            end)/binary>>/binary, (Short(erlang:element(3, Edge)))/binary>>
        end),
        gleam@string:join(_pipe@8, ~"\n")
    end,
    <<(begin
        _pipe@9 = [~"flowchart LR", Plain_lines, Cluster_lines, Edge_lines],
        _pipe@10 = gleam@list:filter(_pipe@9, fun(Part) ->
            Part /= ~""
        end),
        gleam@string:join(_pipe@10, ~"\n")
    end)/binary, "\n"/utf8>>.

