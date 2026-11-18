-module(telega@flow@action).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([next/3, unsafe_next/3, goto/3, reset_to/3, back/2, complete/2, cancel/2, wait/2, wait_callback/2, wait_with_timeout/3, wait_callback_with_timeout/3, exit/3, enter_subflow/4, return_from_subflow/3, 'try'/4, try_with_message/5]).
-moduledoc(~" Pure control functions that construct `FlowAction` values.").

-spec next(telega@context:context(BSKQ, BSKR, BSKS), telega@flow@types:flow_instance(), BSKW) -> {ok, {telega@context:context(BSKQ, BSKR, BSKS), telega@flow@types:flow_action(BSKW), telega@flow@types:flow_instance()}} | {error, BSKR}.
-doc(~" Next navigation").
next(Ctx, Instance, Step) ->
    {ok, {Ctx, {next, Step}, Instance}}.

-spec unsafe_next(telega@context:context(BSLB, BSLC, BSLD), telega@flow@types:flow_instance(), binary()) -> {ok, {telega@context:context(BSLB, BSLC, BSLD), telega@flow@types:flow_action(any()), telega@flow@types:flow_instance()}} | {error, BSLC}.
-doc(~" Next navigation with string step (for dynamic navigation)").
unsafe_next(Ctx, Instance, Step) ->
    {ok, {Ctx, {next_string, Step}, Instance}}.

-spec goto(telega@context:context(BSLM, BSLN, BSLO), telega@flow@types:flow_instance(), BSLS) -> {ok, {telega@context:context(BSLM, BSLN, BSLO), telega@flow@types:flow_action(BSLS), telega@flow@types:flow_instance()}} | {error, BSLN}.
-doc(~" Hard reset to `step`: clears step data **and erases history and the flow
 stack**, so `back` has nothing to return to afterwards.

 This is rarely what a \"go to this step\" reads like — `reset_to` is the same
 function under a name that says so. To move between steps while keeping the
 history, return `Jump` instead.").
goto(Ctx, Instance, Step) ->
    {ok, {Ctx, {go_to, Step}, Instance}}.

-spec reset_to(telega@context:context(BSLX, BSLY, BSLZ), telega@flow@types:flow_instance(), BSMD) -> {ok, {telega@context:context(BSLX, BSLY, BSLZ), telega@flow@types:flow_action(BSMD), telega@flow@types:flow_instance()}} | {error, BSLY}.
-doc(~" Hard reset to `step` — the explicit spelling of `goto`.

 Step data, history and the flow stack are all cleared.").
reset_to(Ctx, Instance, Step) ->
    goto(Ctx, Instance, Step).

-spec back(telega@context:context(BSMI, BSMJ, BSMK), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BSMI, BSMJ, BSMK), telega@flow@types:flow_action(any()), telega@flow@types:flow_instance()}} | {error, BSMJ}.
-doc(~" Go back to the previous step the user actually visited.

 Routing steps — the ones a conditional transition starts from — are skipped:
 stopping on one would immediately route forward again.").
back(Ctx, Instance) ->
    {ok, {Ctx, back, Instance}}.

-spec complete(telega@context:context(BSMT, BSMU, BSMV), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BSMT, BSMU, BSMV), telega@flow@types:flow_action(any()), telega@flow@types:flow_instance()}} | {error, BSMU}.
-doc(~" Complete the flow").
complete(Ctx, Instance) ->
    {ok, {Ctx, {complete, erlang:element(3, erlang:element(6, Instance))}, Instance}}.

-spec cancel(telega@context:context(BSNE, BSNF, BSNG), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BSNE, BSNF, BSNG), telega@flow@types:flow_action(any()), telega@flow@types:flow_instance()}} | {error, BSNF}.
-doc(~" Cancel the flow").
cancel(Ctx, Instance) ->
    {ok, {Ctx, cancel, Instance}}.

-spec wait(telega@context:context(BSNP, BSNQ, BSNR), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BSNP, BSNQ, BSNR), telega@flow@types:flow_action(any()), telega@flow@types:flow_instance()}} | {error, BSNQ}.
-doc(~" Wait for user input").
wait(Ctx, Instance) ->
    {ok, {Ctx, wait, Instance}}.

-spec wait_callback(telega@context:context(BSOA, BSOB, BSOC), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BSOA, BSOB, BSOC), telega@flow@types:flow_action(any()), telega@flow@types:flow_instance()}} | {error, BSOB}.
-doc(~" Wait for callback").
wait_callback(Ctx, Instance) ->
    {ok, {Ctx, wait_callback, Instance}}.

-spec wait_with_timeout(telega@context:context(BSOL, BSOM, BSON), telega@flow@types:flow_instance(), integer()) -> {ok, {telega@context:context(BSOL, BSOM, BSON), telega@flow@types:flow_action(any()), telega@flow@types:flow_instance()}} | {error, BSOM}.
-doc(~" Wait for user input with timeout").
wait_with_timeout(Ctx, Instance, Timeout_ms) ->
    {ok, {Ctx, {wait_with_timeout, Timeout_ms}, Instance}}.

-spec wait_callback_with_timeout(telega@context:context(BSOW, BSOX, BSOY), telega@flow@types:flow_instance(), integer()) -> {ok, {telega@context:context(BSOW, BSOX, BSOY), telega@flow@types:flow_action(any()), telega@flow@types:flow_instance()}} | {error, BSOX}.
-doc(~" Wait for callback with timeout").
wait_callback_with_timeout(Ctx, Instance, Timeout_ms) ->
    {ok, {Ctx, {wait_callback_with_timeout, Timeout_ms}, Instance}}.

-spec exit(telega@context:context(BSPH, BSPI, BSPJ), telega@flow@types:flow_instance(), gleam@option:option(gleam@dict:dict(binary(), binary()))) -> {ok, {telega@context:context(BSPH, BSPI, BSPJ), telega@flow@types:flow_action(any()), telega@flow@types:flow_instance()}} | {error, BSPI}.
-doc(~" Exit with result").
exit(Ctx, Instance, Result) ->
    {ok, {Ctx, {exit, Result}, Instance}}.

-spec enter_subflow(telega@context:context(BSPV, BSPW, BSPX), telega@flow@types:flow_instance(), binary(), gleam@dict:dict(binary(), binary())) -> {ok, {telega@context:context(BSPV, BSPW, BSPX), telega@flow@types:flow_action(any()), telega@flow@types:flow_instance()}} | {error, BSPW}.
-doc(~" Enter a subflow by name

 This pushes the current flow state onto the stack and starts the subflow.
 When the subflow completes with `return_from_subflow`, execution returns
 to the parent flow at the step specified in `add_subflow`.").
enter_subflow(Ctx, Instance, Subflow_name, Data) ->
    {ok, {Ctx, {enter_subflow, Subflow_name, Data}, Instance}}.

-spec return_from_subflow(telega@context:context(BSQI, BSQJ, BSQK), telega@flow@types:flow_instance(), gleam@dict:dict(binary(), binary())) -> {ok, {telega@context:context(BSQI, BSQJ, BSQK), telega@flow@types:flow_action(any()), telega@flow@types:flow_instance()}} | {error, BSQJ}.
-doc(~" Return from a subflow with result data

 This pops the parent flow from the stack and merges the result data
 into the parent's state, then continues at the return step.").
return_from_subflow(Ctx, Instance, Result) ->
    {ok, {Ctx, {return_from_subflow, Result}, Instance}}.

-spec 'try'(telega@context:context(BSQV, BSQW, BSQX), telega@flow@types:flow_instance(), {ok, BSRB} | {error, any()}, fun((BSRB) -> {ok, {telega@context:context(BSQV, BSQW, BSQX), telega@flow@types:flow_action(BSRF), telega@flow@types:flow_instance()}} | {error, BSQW})) -> {ok, {telega@context:context(BSQV, BSQW, BSQX), telega@flow@types:flow_action(BSRF), telega@flow@types:flow_instance()}} | {error, BSQW}.
-doc(~" Try a result, cancelling the flow on error.

 Designed for `use` syntax to flatten nested error handling in flow steps:

 ```gleam
 use _ <- action.try(ctx, instance, reply.with_text(ctx, \"Hello!\"))
 use data <- action.try(ctx, instance, fetch_data())
 action.complete(ctx, instance)
 ```").
'try'(Ctx, Instance, Result, Continue) ->
    case Result of
        {ok, Value} ->
            Continue(Value);

        {error, _} ->
            cancel(Ctx, Instance)
    end.

-spec try_with_message(telega@context:context(BSRO, BSRP, BSRQ), telega@flow@types:flow_instance(), {ok, BSRU} | {error, BSRV}, fun((BSRV) -> binary()), fun((BSRU) -> {ok, {telega@context:context(BSRO, BSRP, BSRQ), telega@flow@types:flow_action(BSRY), telega@flow@types:flow_instance()}} | {error, BSRP})) -> {ok, {telega@context:context(BSRO, BSRP, BSRQ), telega@flow@types:flow_action(BSRY), telega@flow@types:flow_instance()}} | {error, BSRP}.
-doc(~" Try a result, sending an error message and cancelling the flow on error.

 The `to_message` function converts the error into a user-facing message
 that is sent via `reply.with_text` before cancelling.

 ```gleam
 use data <- action.try_with_message(ctx, instance,
   extract_data(instance),
   fn(err) { \"❌ Error: \" <> err },
 )
 action.complete(ctx, instance)
 ```").
try_with_message(Ctx, Instance, Result, To_message, Continue) ->
    case Result of
        {ok, Value} ->
            Continue(Value);

        {error, Err} ->
            _ = telega@reply:with_text(Ctx, To_message(Err)),
            cancel(Ctx, Instance)
    end.

