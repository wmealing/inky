-module(telega@flow@builder).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new/4, new_with_default_converters/3, add_step/3, add_step_with_middleware/4, add_step_with_hooks/5, add_step_with_hooks_and_middleware/6, add_global_middleware/2, add_conditional/5, add_multi_conditional/4, declare_next/3, declare_choice/3, declare_complete/2, declare_cancel/2, declaration_errors/1, parallel/4, add_subflow/6, build/2, with_inline_subflow/6, with_inline_subflow_mapped/8, inline_next/3, on_complete/2, on_error/2, set_on_flow_enter/2, set_on_flow_leave/2, with_ttl/2, on_timeout/2, set_on_flow_exit/2]).
-export_type([flow_builder/4]).
-moduledoc(~" FlowBuilder and all builder functions for constructing flows.").

-opaque flow_builder(BDOC, BDOD, BDOE, BDOF) :: {flow_builder, binary(), gleam@dict:dict(binary(), telega@flow@types:step_config(BDOC, BDOD, BDOE, BDOF)), fun((BDOC) -> binary()), fun((binary()) -> {ok, BDOC} | {error, nil}), telega@flow@types:flow_storage(BDOE), gleam@option:option(fun((telega@context:context(BDOD, BDOE, BDOF), telega@flow@types:flow_instance()) -> {ok, telega@context:context(BDOD, BDOE, BDOF)} | {error, BDOE})), gleam@option:option(fun((telega@context:context(BDOD, BDOE, BDOF), telega@flow@types:flow_instance(), gleam@option:option(BDOE)) -> {ok, telega@context:context(BDOD, BDOE, BDOF)} | {error, BDOE})), list(fun((telega@context:context(BDOD, BDOE, BDOF), telega@flow@types:flow_instance(), fun(() -> {ok, {telega@context:context(BDOD, BDOE, BDOF), telega@flow@types:flow_action(BDOC), telega@flow@types:flow_instance()}} | {error, BDOE})) -> {ok, {telega@context:context(BDOD, BDOE, BDOF), telega@flow@types:flow_action(BDOC), telega@flow@types:flow_instance()}} | {error, BDOE})), list(telega@flow@types:conditional_transition(BDOC)), list(telega@flow@types:parallel_config(BDOC)), list(telega@flow@types:subflow_config(BDOC, BDOD, BDOE, BDOF)), list(telega@flow@types:declared_transition()), gleam@option:option(fun((telega@context:context(BDOD, BDOE, BDOF), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BDOD, BDOE, BDOF), telega@flow@types:flow_instance()}} | {error, BDOE})), gleam@option:option(fun((telega@context:context(BDOD, BDOE, BDOF), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BDOD, BDOE, BDOF), telega@flow@types:flow_instance()}} | {error, BDOE})), gleam@option:option(fun((telega@context:context(BDOD, BDOE, BDOF), telega@flow@types:flow_instance()) -> {ok, telega@context:context(BDOD, BDOE, BDOF)} | {error, BDOE})), gleam@option:option(integer()), gleam@option:option(fun((telega@context:context(BDOD, BDOE, BDOF), telega@flow@types:flow_instance()) -> {ok, telega@context:context(BDOD, BDOE, BDOF)} | {error, BDOE}))}.

-spec new(binary(), telega@flow@types:flow_storage(BDOG), fun((BDOI) -> binary()), fun((binary()) -> {ok, BDOI} | {error, nil})) -> flow_builder(BDOI, any(), BDOG, any()).
-doc(~" Create a new flow builder").
new(Flow_name, Storage, Step_to_string, String_to_step) ->
    {flow_builder, Flow_name, maps:new(), Step_to_string, String_to_step, Storage, none, none, [], [], [], [], [], none, none, none, none, none}.

-spec create_string_to_step(list({binary(), BEFB})) -> fun((binary()) -> {ok, BEFB} | {error, nil}).
-doc(~" Helper to create a string_to_step function for a list of steps").
create_string_to_step(Steps) ->
    Step_dict = maps:from_list(Steps),
    fun(Name) ->
        gleam_stdlib:map_get(Step_dict, Name)
    end.

-spec new_with_default_converters(binary(), telega@flow@types:flow_storage(BDOR), list({binary(), BDOT})) -> flow_builder(BDOT, any(), BDOR, any()).
-doc(~" Create a flow builder with default string conversion (uses string.inspect)").
new_with_default_converters(Flow_name, Storage, Steps) ->
    {flow_builder, Flow_name, maps:new(), fun gleam@string:inspect/1, create_string_to_step(Steps), Storage, none, none, [], [], [], [], [], none, none, none, none, none}.

-spec add_step(flow_builder(BDPB, BDPC, BDPD, BDPE), BDPB, fun((telega@context:context(BDPC, BDPD, BDPE), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BDPC, BDPD, BDPE), telega@flow@types:flow_action(BDPB), telega@flow@types:flow_instance()}} | {error, BDPD})) -> flow_builder(BDPB, BDPC, BDPD, BDPE).
-doc(~" Add a step to the flow").
add_step(Builder, Step, Handler) ->
    Step_name = (erlang:element(4, Builder))(Step),
    Config = {step_config, Handler, [], none, none},
    {flow_builder, erlang:element(2, Builder), gleam@dict:insert(erlang:element(3, Builder), Step_name, Config), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder)}.

-spec add_step_with_middleware(flow_builder(BDPR, BDPS, BDPT, BDPU), BDPR, list(fun((telega@context:context(BDPS, BDPT, BDPU), telega@flow@types:flow_instance(), fun(() -> {ok, {telega@context:context(BDPS, BDPT, BDPU), telega@flow@types:flow_action(BDPR), telega@flow@types:flow_instance()}} | {error, BDPT})) -> {ok, {telega@context:context(BDPS, BDPT, BDPU), telega@flow@types:flow_action(BDPR), telega@flow@types:flow_instance()}} | {error, BDPT})), fun((telega@context:context(BDPS, BDPT, BDPU), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BDPS, BDPT, BDPU), telega@flow@types:flow_action(BDPR), telega@flow@types:flow_instance()}} | {error, BDPT})) -> flow_builder(BDPR, BDPS, BDPT, BDPU).
-doc(~" Add a step with middleware").
add_step_with_middleware(Builder, Step, Middlewares, Handler) ->
    Step_name = (erlang:element(4, Builder))(Step),
    Config = {step_config, Handler, Middlewares, none, none},
    {flow_builder, erlang:element(2, Builder), gleam@dict:insert(erlang:element(3, Builder), Step_name, Config), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder)}.

-spec add_step_with_hooks(flow_builder(BDQM, BDQN, BDQO, BDQP), BDQM, fun((telega@context:context(BDQN, BDQO, BDQP), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BDQN, BDQO, BDQP), telega@flow@types:flow_action(BDQM), telega@flow@types:flow_instance()}} | {error, BDQO}), gleam@option:option(fun((telega@context:context(BDQN, BDQO, BDQP), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BDQN, BDQO, BDQP), telega@flow@types:flow_instance()}} | {error, BDQO})), gleam@option:option(fun((telega@context:context(BDQN, BDQO, BDQP), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BDQN, BDQO, BDQP), telega@flow@types:flow_instance()}} | {error, BDQO}))) -> flow_builder(BDQM, BDQN, BDQO, BDQP).
-doc(~" Add a step with lifecycle hooks").
add_step_with_hooks(Builder, Step, Handler, On_enter, On_leave) ->
    Step_name = (erlang:element(4, Builder))(Step),
    Config = {step_config, Handler, [], On_enter, On_leave},
    {flow_builder, erlang:element(2, Builder), gleam@dict:insert(erlang:element(3, Builder), Step_name, Config), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder)}.

-spec add_step_with_hooks_and_middleware(flow_builder(BDRK, BDRL, BDRM, BDRN), BDRK, fun((telega@context:context(BDRL, BDRM, BDRN), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BDRL, BDRM, BDRN), telega@flow@types:flow_action(BDRK), telega@flow@types:flow_instance()}} | {error, BDRM}), list(fun((telega@context:context(BDRL, BDRM, BDRN), telega@flow@types:flow_instance(), fun(() -> {ok, {telega@context:context(BDRL, BDRM, BDRN), telega@flow@types:flow_action(BDRK), telega@flow@types:flow_instance()}} | {error, BDRM})) -> {ok, {telega@context:context(BDRL, BDRM, BDRN), telega@flow@types:flow_action(BDRK), telega@flow@types:flow_instance()}} | {error, BDRM})), gleam@option:option(fun((telega@context:context(BDRL, BDRM, BDRN), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BDRL, BDRM, BDRN), telega@flow@types:flow_instance()}} | {error, BDRM})), gleam@option:option(fun((telega@context:context(BDRL, BDRM, BDRN), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BDRL, BDRM, BDRN), telega@flow@types:flow_instance()}} | {error, BDRM}))) -> flow_builder(BDRK, BDRL, BDRM, BDRN).
-doc(~" Add a step with hooks and middleware").
add_step_with_hooks_and_middleware(Builder, Step, Handler, Middlewares, On_enter, On_leave) ->
    Step_name = (erlang:element(4, Builder))(Step),
    Config = {step_config, Handler, Middlewares, On_enter, On_leave},
    {flow_builder, erlang:element(2, Builder), gleam@dict:insert(erlang:element(3, Builder), Step_name, Config), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder)}.

-spec add_global_middleware(flow_builder(BDSN, BDSO, BDSP, BDSQ), fun((telega@context:context(BDSO, BDSP, BDSQ), telega@flow@types:flow_instance(), fun(() -> {ok, {telega@context:context(BDSO, BDSP, BDSQ), telega@flow@types:flow_action(BDSN), telega@flow@types:flow_instance()}} | {error, BDSP})) -> {ok, {telega@context:context(BDSO, BDSP, BDSQ), telega@flow@types:flow_action(BDSN), telega@flow@types:flow_instance()}} | {error, BDSP})) -> flow_builder(BDSN, BDSO, BDSP, BDSQ).
-doc(~" Add global middleware that applies to all steps").
add_global_middleware(Builder, Middleware) ->
    {flow_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), lists:append(erlang:element(9, Builder), [Middleware]), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder)}.

-spec add_conditional(flow_builder(BDTD, BDTE, BDTF, BDTG), BDTD, fun((telega@flow@types:flow_instance()) -> boolean()), BDTD, BDTD) -> flow_builder(BDTD, BDTE, BDTF, BDTG).
-doc(~" Add conditional transition").
add_conditional(Builder, From, Condition, On_true, On_false) ->
    From_str = (erlang:element(4, Builder))(From),
    Conditional = {conditional_transition, From_str, [{Condition, On_true}], On_false},
    {flow_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), lists:append(erlang:element(10, Builder), [Conditional]), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder)}.

-spec add_multi_conditional(flow_builder(BDTP, BDTQ, BDTR, BDTS), BDTP, list({fun((telega@flow@types:flow_instance()) -> boolean()), BDTP}), BDTP) -> flow_builder(BDTP, BDTQ, BDTR, BDTS).
-doc(~" Add multi-way conditional").
add_multi_conditional(Builder, From, Conditions, Default) ->
    From_str = (erlang:element(4, Builder))(From),
    Conditional = {conditional_transition, From_str, Conditions, Default},
    {flow_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), lists:append(erlang:element(10, Builder), [Conditional]), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder)}.

-spec declare(flow_builder(BDVZ, BDWA, BDWB, BDWC), BDVZ, list(telega@flow@types:declared_target())) -> flow_builder(BDVZ, BDWA, BDWB, BDWC).
declare(Builder, From, Targets) ->
    From_step = (erlang:element(4, Builder))(From),
    {flow_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), lists:append(erlang:element(13, Builder), [{declared_transition, From_step, Targets}]), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder)}.

-spec declare_next(flow_builder(BDUC, BDUD, BDUE, BDUF), BDUC, BDUC) -> flow_builder(BDUC, BDUD, BDUE, BDUF).
-doc(~" Declare the step a handler moves to next. **Documentation only** — the
 engine never reads declarations, and a handler stays free to go elsewhere.

 A flow's real transitions are returned by its step handlers (`action.next`,
 `action.complete`, …), and handlers are effectful, so they can never be
 inspected the way a dialog's pure windows can. Declaring the transition
 fills that gap: `telega/testing/graph` draws declared edges, and the
 declaration documents the step right where it is registered.

 ```gleam
 |> builder.add_step(AskName, ask_name)
 |> builder.declare_next(from: AskName, to: AskEmail)
 ```

 `build` logs a warning for a declaration pointing at a step that was never
 added; `declaration_errors` returns the same list for a test to assert on.").
declare_next(Builder, From, To) ->
    declare(Builder, From, [{to_step, (erlang:element(4, Builder))(To)}]).

-spec declare_choice(flow_builder(BDUO, BDUP, BDUQ, BDUR), BDUO, list(BDUO)) -> flow_builder(BDUO, BDUP, BDUQ, BDUR).
-doc(~" Declare the steps a handler chooses between — documentation only, see
 `declare_next`.

 ```gleam
 |> builder.declare_choice(from: Review, to: [Publish, Edit])
 ```").
declare_choice(Builder, From, To) ->
    declare(Builder, From, gleam@list:map(To, fun(Step) ->
        {to_step, (erlang:element(4, Builder))(Step)}
    end)).

-spec declare_complete(flow_builder(BDVB, BDVC, BDVD, BDVE), BDVB) -> flow_builder(BDVB, BDVC, BDVD, BDVE).
-doc(~" Declare that a step finishes the flow — documentation only, see
 `declare_next`.").
declare_complete(Builder, From) ->
    declare(Builder, From, [to_complete]).

-spec declare_cancel(flow_builder(BDVN, BDVO, BDVP, BDVQ), BDVN) -> flow_builder(BDVN, BDVO, BDVP, BDVQ).
-doc(~" Declare that a step cancels the flow — documentation only, see
 `declare_next`.").
declare_cancel(Builder, From) ->
    declare(Builder, From, [to_cancel]).

-spec declaration_errors(telega@flow@types:flow(any(), any(), any(), any())) -> list(binary()).
-doc(~" Declarations pointing at a step the flow doesn't have — one message per
 dangling reference, empty for a consistent flow. Assert on it in a test to
 keep declarations honest across renames:

 ```gleam
 builder.declaration_errors(my_flow()) |> should.equal([])
 ```").
declaration_errors(Flow) ->
    gleam@list:flat_map(erlang:element(14, Flow), fun(Declared) ->
        Missing_source = case gleam@dict:has_key(erlang:element(3, Flow), erlang:element(2, Declared)) of
            true ->
                [];

            false ->
                [<<<<"declared transition from unknown step '"/utf8, (erlang:element(2, Declared))/binary>>/binary, "'"/utf8>>]
        end,
        Missing_targets = gleam@list:filter_map(erlang:element(3, Declared), fun(Target) ->
            case Target of
                {to_step, Step} ->
                    case gleam@dict:has_key(erlang:element(3, Flow), Step) of
                        true ->
                            {error, nil};

                        false ->
                            {ok, <<<<<<<<"declared transition '"/utf8, (erlang:element(2, Declared))/binary>>/binary, "' -> unknown step '"/utf8>>/binary, Step/binary>>/binary, "'"/utf8>>}
                    end;

                to_complete ->
                    {error, nil};

                to_cancel ->
                    {error, nil}
            end
        end),
        lists:append(Missing_source, Missing_targets)
    end).

-spec parallel(flow_builder(BDWV, BDWW, BDWX, BDWY), BDWV, list(BDWV), BDWV) -> flow_builder(BDWV, BDWW, BDWX, BDWY).
-doc(~" Run several steps in parallel, joining at `join` once all of them finish.").
parallel(Builder, From, Steps, Join) ->
    Config = {parallel_config, (erlang:element(4, Builder))(From), Steps, Join},
    {flow_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), lists:append(erlang:element(11, Builder), [Config]), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder)}.

-spec add_subflow(flow_builder(BDXI, BDXJ, BDXK, BDXL), BDXI, telega@flow@types:flow(gleam@dynamic:dynamic_(), BDXJ, BDXK, BDXL), BDXI, fun((telega@flow@types:flow_instance()) -> gleam@dict:dict(binary(), binary())), fun((gleam@dict:dict(binary(), binary()), telega@flow@types:flow_instance()) -> telega@flow@types:flow_instance())) -> flow_builder(BDXI, BDXJ, BDXK, BDXL).
-doc(~" Add sub-flow").
add_subflow(Builder, Trigger_step, Subflow, Return_to, Map_args, Map_result) ->
    Trigger_str = (erlang:element(4, Builder))(Trigger_step),
    Config = {subflow_config, Trigger_str, Subflow, Return_to, Map_args, Map_result},
    {flow_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), lists:append(erlang:element(12, Builder), [Config]), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder)}.

-spec unsafe_coerce(any()) -> any().
unsafe_coerce(Value) ->
    telega@internal@coerce:unsafe_coerce(Value).

-spec build(flow_builder(BEEN, BEEO, BEEP, BEEQ), BEEN) -> telega@flow@types:flow(BEEN, BEEO, BEEP, BEEQ).
-doc(~" Build the flow").
build(Builder, Initial_step) ->
    Flow = {flow, erlang:element(2, Builder), erlang:element(3, Builder), Initial_step, erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder)},
    gleam@list:each(declaration_errors(Flow), fun(Message) ->
        logging:log(warning, <<<<<<"[flow:"/utf8, (erlang:element(2, Flow))/binary>>/binary, "] "/utf8>>/binary, Message/binary>>)
    end),
    Flow.

-spec string_to_inline_step(binary()) -> {ok, telega@flow@types:inline_step()} | {error, nil}.
string_to_inline_step(S) ->
    {ok, {inline_step, S}}.

-spec inline_step_to_string(telega@flow@types:inline_step()) -> binary().
inline_step_to_string(Step) ->
    erlang:element(2, Step).

-spec with_inline_subflow(flow_builder(BDYC, BDYD, BDYE, BDYF), binary(), BDYC, BDYC, binary(), list({binary(), fun((telega@context:context(BDYD, BDYE, BDYF), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BDYD, BDYE, BDYF), telega@flow@types:flow_action(telega@flow@types:inline_step()), telega@flow@types:flow_instance()}} | {error, BDYE})})) -> flow_builder(BDYC, BDYD, BDYE, BDYF).
-doc(~" Add an inline subflow defined within the parent flow").
with_inline_subflow(Builder, Name, Trigger, Return_to, Initial, Steps) ->
    Inline_flow_name = <<<<(erlang:element(2, Builder))/binary, "::"/utf8>>/binary, Name/binary>>,
    Inline_storage = erlang:element(6, Builder),
    Inline_builder = new(Inline_flow_name, Inline_storage, fun inline_step_to_string/1, fun string_to_inline_step/1),
    Inline_builder@1 = gleam@list:fold(Steps, Inline_builder, fun(B, Step_tuple) ->
        {Step_name, Handler} = Step_tuple,
        add_step(B, {inline_step, Step_name}, Handler)
    end),
    Inline_flow = build(Inline_builder@1, {inline_step, Initial}),
    Coerced_flow = unsafe_coerce(Inline_flow),
    add_subflow(Builder, Trigger, Coerced_flow, Return_to, fun(Instance) ->
        erlang:element(3, erlang:element(6, Instance))
    end, fun(Result, Instance) ->
        {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), begin
            _record = erlang:element(6, Instance),
            {flow_state, erlang:element(2, _record), maps:merge(erlang:element(3, erlang:element(6, Instance)), Result), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record)}
        end, erlang:element(7, Instance), erlang:element(8, Instance), erlang:element(9, Instance), erlang:element(10, Instance), erlang:element(11, Instance)}
    end).

-spec with_inline_subflow_mapped(flow_builder(BDYW, BDYX, BDYY, BDYZ), binary(), BDYW, BDYW, binary(), list({binary(), fun((telega@context:context(BDYX, BDYY, BDYZ), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BDYX, BDYY, BDYZ), telega@flow@types:flow_action(telega@flow@types:inline_step()), telega@flow@types:flow_instance()}} | {error, BDYY})}), fun((telega@flow@types:flow_instance()) -> gleam@dict:dict(binary(), binary())), fun((gleam@dict:dict(binary(), binary()), telega@flow@types:flow_instance()) -> telega@flow@types:flow_instance())) -> flow_builder(BDYW, BDYX, BDYY, BDYZ).
-doc(~" Add an inline subflow with custom argument and result mapping").
with_inline_subflow_mapped(Builder, Name, Trigger, Return_to, Initial, Steps, Map_args, Map_result) ->
    Inline_flow_name = <<<<(erlang:element(2, Builder))/binary, "::"/utf8>>/binary, Name/binary>>,
    Inline_storage = erlang:element(6, Builder),
    Inline_builder = new(Inline_flow_name, Inline_storage, fun inline_step_to_string/1, fun string_to_inline_step/1),
    Inline_builder@1 = gleam@list:fold(Steps, Inline_builder, fun(B, Step_tuple) ->
        {Step_name, Handler} = Step_tuple,
        add_step(B, {inline_step, Step_name}, Handler)
    end),
    Inline_flow = build(Inline_builder@1, {inline_step, Initial}),
    Coerced_flow = unsafe_coerce(Inline_flow),
    add_subflow(Builder, Trigger, Coerced_flow, Return_to, Map_args, Map_result).

-spec inline_next(telega@context:context(BDZU, BDZV, BDZW), telega@flow@types:flow_instance(), binary()) -> {ok, {telega@context:context(BDZU, BDZV, BDZW), telega@flow@types:flow_action(telega@flow@types:inline_step()), telega@flow@types:flow_instance()}} | {error, BDZV}.
-doc(~" Navigate to next inline step by name").
inline_next(Ctx, Instance, Step_name) ->
    {ok, {Ctx, {next, {inline_step, Step_name}}, Instance}}.

-spec on_complete(flow_builder(BEAE, BEAF, BEAG, BEAH), fun((telega@context:context(BEAF, BEAG, BEAH), telega@flow@types:flow_instance()) -> {ok, telega@context:context(BEAF, BEAG, BEAH)} | {error, BEAG})) -> flow_builder(BEAE, BEAF, BEAG, BEAH).
-doc(~" Set completion handler").
on_complete(Builder, Handler) ->
    {flow_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), {some, Handler}, erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder)}.

-spec on_error(flow_builder(BEAY, BEAZ, BEBA, BEBB), fun((telega@context:context(BEAZ, BEBA, BEBB), telega@flow@types:flow_instance(), gleam@option:option(BEBA)) -> {ok, telega@context:context(BEAZ, BEBA, BEBB)} | {error, BEBA})) -> flow_builder(BEAY, BEAZ, BEBA, BEBB).
-doc(~" Set error handler").
on_error(Builder, Handler) ->
    {flow_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), {some, Handler}, erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder)}.

-spec set_on_flow_enter(flow_builder(BEBT, BEBU, BEBV, BEBW), fun((telega@context:context(BEBU, BEBV, BEBW), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BEBU, BEBV, BEBW), telega@flow@types:flow_instance()}} | {error, BEBV})) -> flow_builder(BEBT, BEBU, BEBV, BEBW).
-doc(~" Set flow enter hook").
set_on_flow_enter(Builder, Hook) ->
    {flow_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), {some, Hook}, erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder)}.

-spec set_on_flow_leave(flow_builder(BECI, BECJ, BECK, BECL), fun((telega@context:context(BECJ, BECK, BECL), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BECJ, BECK, BECL), telega@flow@types:flow_instance()}} | {error, BECK})) -> flow_builder(BECI, BECJ, BECK, BECL).
-doc(~" Set flow leave hook").
set_on_flow_leave(Builder, Hook) ->
    {flow_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), {some, Hook}, erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder)}.

-spec with_ttl(flow_builder(BECX, BECY, BECZ, BEDA), integer()) -> flow_builder(BECX, BECY, BECZ, BEDA).
-doc(~" Set flow-level TTL (maximum lifetime in milliseconds)").
with_ttl(Builder, Ms) ->
    {flow_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), {some, Ms}, erlang:element(18, Builder)}.

-spec on_timeout(flow_builder(BEDJ, BEDK, BEDL, BEDM), fun((telega@context:context(BEDK, BEDL, BEDM), telega@flow@types:flow_instance()) -> {ok, telega@context:context(BEDK, BEDL, BEDM)} | {error, BEDL})) -> flow_builder(BEDJ, BEDK, BEDL, BEDM).
-doc(~" Set timeout hook (called when flow or wait expires via lazy check)").
on_timeout(Builder, Handler) ->
    {flow_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), {some, Handler}}.

-spec set_on_flow_exit(flow_builder(BEDY, BEDZ, BEEA, BEEB), fun((telega@context:context(BEDZ, BEEA, BEEB), telega@flow@types:flow_instance()) -> {ok, telega@context:context(BEDZ, BEEA, BEEB)} | {error, BEEA})) -> flow_builder(BEDY, BEDZ, BEEA, BEEB).
-doc(~" Set flow exit hook").
set_on_flow_exit(Builder, Hook) ->
    {flow_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), {some, Hook}, erlang:element(17, Builder), erlang:element(18, Builder)}.

