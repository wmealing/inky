-module(telega@flow@engine).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([emit_flow_event/3, handle_error/4, generate_wait_token/1, generate_callback_wait_token/1, apply_middlewares/4, finish_instance/3, execute_subflow_step/5, execute_step/3, start_or_resume/5, resume_with_instance/4, resume_with_token/4, extract_ids_from_context/1, wait_token_accepts_message/1]).
-moduledoc(~" Core execution engine, hooks, middleware application, and conditionals.").

-spec emit_flow_event(list(binary()), telega@flow@types:flow_instance(), list({binary(), integer()})) -> nil.
-doc(false).
emit_flow_event(Event, Instance, Measurements) ->
    telega@telemetry:execute(Event, Measurements, [{~"flow_name", {string_value, erlang:element(3, Instance)}}, {~"step", {string_value, erlang:element(2, erlang:element(6, Instance))}}]).

-spec handle_error(telega@flow@types:flow(any(), BJEN, BJEO, BJEP), telega@context:context(BJEN, BJEO, BJEP), telega@flow@types:flow_instance(), gleam@option:option(BJEO)) -> {ok, telega@context:context(BJEN, BJEO, BJEP)} | {error, BJEO}.
-doc(false).
handle_error(Flow, Ctx, Instance, Error) ->
    Reason = case Error of
        {some, Err} ->
            gleam@string:inspect(Err);

        none ->
            <<<<"unknown step '"/utf8, (erlang:element(2, erlang:element(6, Instance)))/binary>>/binary, "'"/utf8>>
    end,
    telega@internal@log:error(<<<<<<<<<<"[flow:"/utf8, (erlang:element(2, Flow))/binary>>/binary, "] step '"/utf8>>/binary, (erlang:element(2, erlang:element(6, Instance)))/binary>>/binary, "' failed: "/utf8>>/binary, Reason/binary>>),
    telega@telemetry:execute([~"telega", ~"flow", ~"error"], [{~"count", 1}], [{~"flow_name", {string_value, erlang:element(3, Instance)}}, {~"step", {string_value, erlang:element(2, erlang:element(6, Instance))}}, {~"reason", {string_value, Reason}}]),
    case erlang:element(9, Flow) of
        {some, Handler} ->
            Handler(Ctx, Instance, Error);

        none ->
            case Error of
                {some, Err@1} ->
                    {error, Err@1};

                none ->
                    {ok, Ctx}
            end
    end.

-spec handle_subflow_error(telega@flow@types:flow(gleam@dynamic:dynamic_(), BJSA, BJSB, BJSC), telega@context:context(BJSA, BJSB, BJSC), telega@flow@types:flow_instance(), gleam@option:option(BJSB), telega@flow@types:subflow_config(any(), BJSA, BJSB, BJSC)) -> {ok, telega@context:context(BJSA, BJSB, BJSC)} | {error, BJSB}.
handle_subflow_error(Flow, Ctx, Instance, Error, _) ->
    case erlang:element(9, Flow) of
        {some, Handler} ->
            case Handler(Ctx, Instance, Error) of
                {ok, New_ctx} ->
                    {ok, New_ctx};

                {error, _} ->
                    {ok, Ctx}
            end;

        none ->
            {ok, Ctx}
    end.

-spec generate_wait_token(telega@flow@types:flow_instance()) -> binary().
-doc(false).
generate_wait_token(Instance) ->
    <<<<(erlang:element(2, Instance))/binary, ":"/utf8>>/binary, (erlang:integer_to_binary(telega@internal@utils:current_time_ms()))/binary>>.

-spec generate_callback_wait_token(telega@flow@types:flow_instance()) -> binary().
-doc(false).
generate_callback_wait_token(Instance) ->
    <<"cb:"/utf8, (generate_wait_token(Instance))/binary>>.

-spec is_routing_step(telega@flow@types:flow(any(), any(), any(), any()), binary()) -> boolean().
-doc(~" A step that only routes: a conditional transition starts from it, so
 `execute_step` never reaches its handler.").
is_routing_step(Flow, Step) ->
    gleam@list:any(erlang:element(11, Flow), fun(Conditional) ->
        erlang:element(2, Conditional) =:= Step
    end).

-spec back_target(telega@flow@types:flow(any(), any(), any(), any()), list(binary())) -> gleam@option:option({binary(), list(binary())}).
-doc(~" Where `Back` lands: the most recent step in `history` that is not a routing
 step, together with the history left behind it.

 Older instances (written before routing steps stopped being recorded) can
 still carry them, and skipping keeps `Back` from bouncing forward again.").
back_target(Flow, History) ->
    case History of
        [] ->
            none;

        [Step | Rest] ->
            case is_routing_step(Flow, Step) of
                true ->
                    back_target(Flow, Rest);

                false ->
                    {some, {Step, Rest}}
            end
    end.

-spec delete_instance(telega@flow@types:flow(any(), any(), any(), any()), binary()) -> nil.
-doc(~" Delete an instance, reporting a storage failure instead of dropping it.").
delete_instance(Flow, Id) ->
    case (erlang:element(4, erlang:element(7, Flow)))(Id) of
        {ok, _} ->
            nil;

        {error, Err} ->
            telega@internal@log:error(<<<<<<<<<<"[flow:"/utf8, (erlang:element(2, Flow))/binary>>/binary, "] failed to delete instance '"/utf8>>/binary, Id/binary>>/binary, "': "/utf8>>/binary, (gleam@string:inspect(Err))/binary>>)
    end.

-spec apply_middlewares(telega@context:context(BJGH, BJGI, BJGJ), telega@flow@types:flow_instance(), fun(() -> {ok, {telega@context:context(BJGH, BJGI, BJGJ), telega@flow@types:flow_action(BJGN), telega@flow@types:flow_instance()}} | {error, BJGI}), list(fun((telega@context:context(BJGH, BJGI, BJGJ), telega@flow@types:flow_instance(), fun(() -> {ok, {telega@context:context(BJGH, BJGI, BJGJ), telega@flow@types:flow_action(BJGN), telega@flow@types:flow_instance()}} | {error, BJGI})) -> {ok, {telega@context:context(BJGH, BJGI, BJGJ), telega@flow@types:flow_action(BJGN), telega@flow@types:flow_instance()}} | {error, BJGI}))) -> {ok, {telega@context:context(BJGH, BJGI, BJGJ), telega@flow@types:flow_action(BJGN), telega@flow@types:flow_instance()}} | {error, BJGI}.
-doc(false).
apply_middlewares(Ctx, Instance, Handler, Middlewares) ->
    case Middlewares of
        [] ->
            Handler();

        [Middleware | Rest] ->
            Middleware(Ctx, Instance, fun() ->
                apply_middlewares(Ctx, Instance, Handler, Rest)
            end)
    end.

-spec run_flow_exit_hook(gleam@option:option(fun((telega@context:context(BJKV, BJKW, BJKX), telega@flow@types:flow_instance()) -> {ok, telega@context:context(BJKV, BJKW, BJKX)} | {error, BJKW})), telega@context:context(BJKV, BJKW, BJKX), telega@flow@types:flow_instance()) -> {ok, telega@context:context(BJKV, BJKW, BJKX)} | {error, BJKW}.
run_flow_exit_hook(Hook, Ctx, Instance) ->
    case Hook of
        {some, Exit_fn} ->
            Exit_fn(Ctx, Instance);

        none ->
            {ok, Ctx}
    end.

-spec finish_instance(telega@flow@types:flow(any(), BJFM, BJFN, BJFO), telega@context:context(BJFM, BJFN, BJFO), telega@flow@types:flow_instance()) -> {ok, telega@context:context(BJFM, BJFN, BJFO)} | {error, BJFN}.
-doc(false).
finish_instance(Flow, Ctx, Instance) ->
    delete_instance(Flow, erlang:element(2, Instance)),
    run_flow_exit_hook(erlang:element(17, Flow), Ctx, Instance).

-spec merge_parallel_results(gleam@dict:dict(binary(), binary()), gleam@dict:dict(binary(), gleam@dict:dict(binary(), binary()))) -> gleam@dict:dict(binary(), binary()).
merge_parallel_results(Base_data, Parallel_results) ->
    gleam@dict:fold(Parallel_results, Base_data, fun(Acc, Step_name, Step_results) ->
        gleam@dict:fold(Step_results, Acc, fun(Inner_acc, Key, Value) ->
            gleam@dict:insert(Inner_acc, <<<<Step_name/binary, "."/utf8>>/binary, Key/binary>>, Value)
        end)
    end).

-spec run_leave_hook(gleam@option:option(fun((telega@context:context(BJJC, BJJD, BJJE), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BJJC, BJJD, BJJE), telega@flow@types:flow_instance()}} | {error, BJJD})), telega@context:context(BJJC, BJJD, BJJE), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BJJC, BJJD, BJJE), telega@flow@types:flow_instance()}} | {error, BJJD}.
run_leave_hook(Hook, Ctx, Instance) ->
    case Hook of
        {some, Leave_fn} ->
            Leave_fn(Ctx, Instance);

        none ->
            {ok, {Ctx, Instance}}
    end.

-spec run_enter_hook(gleam@option:option(fun((telega@context:context(BJIN, BJIO, BJIP), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BJIN, BJIO, BJIP), telega@flow@types:flow_instance()}} | {error, BJIO})), telega@context:context(BJIN, BJIO, BJIP), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BJIN, BJIO, BJIP), telega@flow@types:flow_instance()}} | {error, BJIO}.
run_enter_hook(Hook, Ctx, Instance) ->
    case Hook of
        {some, Enter_fn} ->
            Enter_fn(Ctx, Instance);

        none ->
            {ok, {Ctx, Instance}}
    end.

-spec run_flow_leave_hook(gleam@option:option(fun((telega@context:context(BJKG, BJKH, BJKI), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BJKG, BJKH, BJKI), telega@flow@types:flow_instance()}} | {error, BJKH})), telega@context:context(BJKG, BJKH, BJKI), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BJKG, BJKH, BJKI), telega@flow@types:flow_instance()}} | {error, BJKH}.
run_flow_leave_hook(Hook, Ctx, Instance) ->
    case Hook of
        {some, Leave_fn} ->
            Leave_fn(Ctx, Instance);

        none ->
            {ok, {Ctx, Instance}}
    end.

-spec check_subflow_trigger(telega@flow@types:flow(BJMW, BJMX, BJMY, BJMZ), telega@flow@types:flow_instance()) -> gleam@option:option(telega@flow@types:subflow_config(BJMW, BJMX, BJMY, BJMZ)).
check_subflow_trigger(Flow, Instance) ->
    _pipe = gleam@list:find(erlang:element(13, Flow), fun(Config) ->
        erlang:element(2, Config) =:= erlang:element(2, erlang:element(6, Instance))
    end),
    gleam@option:from_result(_pipe).

-spec check_parallel_trigger(telega@flow@types:flow(BJMM, any(), any(), any()), telega@flow@types:flow_instance()) -> gleam@option:option(telega@flow@types:parallel_config(BJMM)).
check_parallel_trigger(Flow, Instance) ->
    _pipe = gleam@list:find(erlang:element(12, Flow), fun(Config) ->
        erlang:element(2, Config) =:= erlang:element(2, erlang:element(6, Instance))
    end),
    gleam@option:from_result(_pipe).

-spec check_conditionals(telega@flow@types:flow(any(), any(), any(), any()), telega@flow@types:flow_instance()) -> gleam@option:option(binary()).
check_conditionals(Flow, Instance) ->
    gleam@list:fold(erlang:element(11, Flow), none, fun(Acc, Conditional) ->
        case Acc of
            {some, _} ->
                Acc;

            none ->
                case erlang:element(2, Conditional) =:= erlang:element(2, erlang:element(6, Instance)) of
                    true ->
                        _pipe = gleam@list:fold(erlang:element(3, Conditional), none, fun(Inner_acc, Cond) ->
                            case Inner_acc of
                                {some, _} ->
                                    Inner_acc;

                                none ->
                                    {Check_fn, Step} = Cond,
                                    case Check_fn(Instance) of
                                        true ->
                                            {some, (erlang:element(5, Flow))(Step)};

                                        false ->
                                            none
                                    end
                            end
                        end),
                        gleam@option:'or'(_pipe, {some, (erlang:element(5, Flow))(erlang:element(4, Conditional))});

                    false ->
                        none
                end
        end
    end).

-spec return_to_parent_flow(telega@context:context(BJRE, BJRF, BJRG), telega@flow@types:flow_instance(), gleam@dict:dict(binary(), binary()), telega@flow@types:subflow_config(BJRM, BJRE, BJRF, BJRG), telega@flow@types:flow(BJRM, BJRE, BJRF, BJRG)) -> {ok, telega@context:context(BJRE, BJRF, BJRG)} | {error, BJRF}.
return_to_parent_flow(Ctx, Instance, Result, Config, Parent_flow) ->
    case erlang:element(5, erlang:element(6, Instance)) of
        [Frame | Rest_stack] ->
            Temp_instance = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), begin
                _record = erlang:element(6, Instance),
                {flow_state, erlang:element(2, _record), erlang:element(4, Frame), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record)}
            end, erlang:element(7, Instance), erlang:element(8, Instance), erlang:element(9, Instance), erlang:element(10, Instance), erlang:element(11, Instance)},
            Mapped_instance = (erlang:element(6, Config))(Result, Temp_instance),
            Updated_instance = {flow_instance, erlang:element(2, Mapped_instance), erlang:element(2, Frame), erlang:element(4, Mapped_instance), erlang:element(5, Mapped_instance), begin
                _record@1 = erlang:element(6, Mapped_instance),
                {flow_state, erlang:element(3, Frame), erlang:element(3, _record@1), [erlang:element(3, Frame) | erlang:element(4, erlang:element(6, Mapped_instance))], Rest_stack, erlang:element(6, _record@1)}
            end, maps:new(), erlang:element(8, Mapped_instance), erlang:element(9, Mapped_instance), erlang:element(10, Mapped_instance), telega@internal@utils:current_time_ms()},
            case (erlang:element(2, erlang:element(7, erlang:element(3, Config))))(Updated_instance) of
                {ok, _} ->
                    execute_step(Parent_flow, Ctx, Updated_instance);

                {error, Err} ->
                    handle_error(Parent_flow, Ctx, Updated_instance, {some, Err})
            end;

        [] ->
            {ok, Ctx}
    end.

-spec process_subflow_action(telega@flow@types:flow(gleam@dynamic:dynamic_(), BJQF, BJQG, BJQH), telega@context:context(BJQF, BJQG, BJQH), telega@flow@types:flow_action(gleam@dynamic:dynamic_()), telega@flow@types:flow_instance(), telega@flow@types:subflow_config(BJQQ, BJQF, BJQG, BJQH), telega@flow@types:flow(BJQQ, BJQF, BJQG, BJQH)) -> {ok, telega@context:context(BJQF, BJQG, BJQH)} | {error, BJQG}.
process_subflow_action(Flow, Ctx, Action, Instance, Config, Parent_flow) ->
    case Action of
        {complete, Data} ->
            return_to_parent_flow(Ctx, Instance, Data, Config, Parent_flow);

        {exit, {some, Data}} ->
            return_to_parent_flow(Ctx, Instance, Data, Config, Parent_flow);

        {exit, none} ->
            return_to_parent_flow(Ctx, Instance, erlang:element(3, erlang:element(6, Instance)), Config, Parent_flow);

        {return_from_subflow, Result} ->
            return_to_parent_flow(Ctx, Instance, Result, Config, Parent_flow);

        cancel ->
            emit_flow_event([~"telega", ~"flow", ~"cancel"], Instance, [{~"count", 1}]),
            delete_instance(Flow, erlang:element(2, Instance)),
            {ok, Ctx};

        {next, Step} ->
            Step_name = (erlang:element(5, Flow))(Step),
            Updated_instance = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), begin
                _record = erlang:element(6, Instance),
                {flow_state, Step_name, erlang:element(3, _record), [erlang:element(2, erlang:element(6, Instance)) | erlang:element(4, erlang:element(6, Instance))], erlang:element(5, _record), erlang:element(6, _record)}
            end, gleam@dict:delete(erlang:element(7, Instance), ~"__wait_result"), erlang:element(8, Instance), erlang:element(9, Instance), erlang:element(10, Instance), telega@internal@utils:current_time_ms()},
            case (erlang:element(2, erlang:element(7, Flow)))(Updated_instance) of
                {ok, _} ->
                    execute_subflow_step(Flow, Ctx, Updated_instance, Config, Parent_flow);

                {error, Err} ->
                    handle_subflow_error(Flow, Ctx, Instance, {some, Err}, Config)
            end;

        {next_string, Step_name@1} ->
            Updated_instance@1 = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), begin
                _record@1 = erlang:element(6, Instance),
                {flow_state, Step_name@1, erlang:element(3, _record@1), [erlang:element(2, erlang:element(6, Instance)) | erlang:element(4, erlang:element(6, Instance))], erlang:element(5, _record@1), erlang:element(6, _record@1)}
            end, gleam@dict:delete(erlang:element(7, Instance), ~"__wait_result"), erlang:element(8, Instance), erlang:element(9, Instance), erlang:element(10, Instance), telega@internal@utils:current_time_ms()},
            case (erlang:element(2, erlang:element(7, Flow)))(Updated_instance@1) of
                {ok, _} ->
                    execute_subflow_step(Flow, Ctx, Updated_instance@1, Config, Parent_flow);

                {error, Err@1} ->
                    handle_subflow_error(Flow, Ctx, Instance, {some, Err@1}, Config)
            end;

        {go_to, Step@1} ->
            Step_name@2 = (erlang:element(5, Flow))(Step@1),
            Updated_instance@2 = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), {flow_state, Step_name@2, erlang:element(3, erlang:element(6, Instance)), [Step_name@2], erlang:element(5, erlang:element(6, Instance)), none}, maps:new(), erlang:element(8, Instance), erlang:element(9, Instance), erlang:element(10, Instance), telega@internal@utils:current_time_ms()},
            case (erlang:element(2, erlang:element(7, Flow)))(Updated_instance@2) of
                {ok, _} ->
                    execute_subflow_step(Flow, Ctx, Updated_instance@2, Config, Parent_flow);

                {error, Err@2} ->
                    handle_subflow_error(Flow, Ctx, Instance, {some, Err@2}, Config)
            end;

        {jump, Step@2} ->
            Step_name@3 = (erlang:element(5, Flow))(Step@2),
            Updated_instance@3 = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), begin
                _record@2 = erlang:element(6, Instance),
                {flow_state, Step_name@3, erlang:element(3, _record@2), erlang:element(4, _record@2), erlang:element(5, _record@2), erlang:element(6, _record@2)}
            end, gleam@dict:delete(erlang:element(7, Instance), ~"__wait_result"), erlang:element(8, Instance), erlang:element(9, Instance), erlang:element(10, Instance), telega@internal@utils:current_time_ms()},
            case (erlang:element(2, erlang:element(7, Flow)))(Updated_instance@3) of
                {ok, _} ->
                    execute_subflow_step(Flow, Ctx, Updated_instance@3, Config, Parent_flow);

                {error, Err@3} ->
                    handle_subflow_error(Flow, Ctx, Instance, {some, Err@3}, Config)
            end;

        back ->
            case back_target(Flow, erlang:element(4, erlang:element(6, Instance))) of
                {some, {Previous_step, Rest}} ->
                    Updated_instance@4 = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), begin
                        _record@3 = erlang:element(6, Instance),
                        {flow_state, Previous_step, erlang:element(3, _record@3), Rest, erlang:element(5, _record@3), erlang:element(6, _record@3)}
                    end, gleam@dict:delete(erlang:element(7, Instance), ~"__wait_result"), erlang:element(8, Instance), erlang:element(9, Instance), erlang:element(10, Instance), telega@internal@utils:current_time_ms()},
                    case (erlang:element(2, erlang:element(7, Flow)))(Updated_instance@4) of
                        {ok, _} ->
                            execute_subflow_step(Flow, Ctx, Updated_instance@4, Config, Parent_flow);

                        {error, Err@4} ->
                            handle_subflow_error(Flow, Ctx, Instance, {some, Err@4}, Config)
                    end;

                none ->
                    {ok, Ctx}
            end;

        wait ->
            Token = case Action of
                wait_callback ->
                    generate_callback_wait_token(Instance);

                _ ->
                    generate_wait_token(Instance)
            end,
            Updated_instance@5 = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), erlang:element(6, Instance), gleam@dict:delete(erlang:element(7, Instance), ~"__wait_result"), {some, Token}, none, erlang:element(10, Instance), telega@internal@utils:current_time_ms()},
            case (erlang:element(2, erlang:element(7, Flow)))(Updated_instance@5) of
                {ok, _} ->
                    {ok, Ctx};

                {error, Err@5} ->
                    handle_subflow_error(Flow, Ctx, Instance, {some, Err@5}, Config)
            end;

        wait_callback ->
            Token = case Action of
                wait_callback ->
                    generate_callback_wait_token(Instance);

                _ ->
                    generate_wait_token(Instance)
            end,
            Updated_instance@5 = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), erlang:element(6, Instance), gleam@dict:delete(erlang:element(7, Instance), ~"__wait_result"), {some, Token}, none, erlang:element(10, Instance), telega@internal@utils:current_time_ms()},
            case (erlang:element(2, erlang:element(7, Flow)))(Updated_instance@5) of
                {ok, _} ->
                    {ok, Ctx};

                {error, Err@5} ->
                    handle_subflow_error(Flow, Ctx, Instance, {some, Err@5}, Config)
            end;

        {wait_with_timeout, Timeout_ms} ->
            Token@1 = case Action of
                {wait_callback_with_timeout, _} ->
                    generate_callback_wait_token(Instance);

                _ ->
                    generate_wait_token(Instance)
            end,
            Wait_timeout_at = telega@internal@utils:current_time_ms() + Timeout_ms,
            Updated_instance@6 = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), erlang:element(6, Instance), gleam@dict:delete(erlang:element(7, Instance), ~"__wait_result"), {some, Token@1}, {some, Wait_timeout_at}, erlang:element(10, Instance), telega@internal@utils:current_time_ms()},
            case (erlang:element(2, erlang:element(7, Flow)))(Updated_instance@6) of
                {ok, _} ->
                    {ok, Ctx};

                {error, Err@6} ->
                    handle_subflow_error(Flow, Ctx, Instance, {some, Err@6}, Config)
            end;

        {wait_callback_with_timeout, Timeout_ms} ->
            Token@1 = case Action of
                {wait_callback_with_timeout, _} ->
                    generate_callback_wait_token(Instance);

                _ ->
                    generate_wait_token(Instance)
            end,
            Wait_timeout_at = telega@internal@utils:current_time_ms() + Timeout_ms,
            Updated_instance@6 = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), erlang:element(6, Instance), gleam@dict:delete(erlang:element(7, Instance), ~"__wait_result"), {some, Token@1}, {some, Wait_timeout_at}, erlang:element(10, Instance), telega@internal@utils:current_time_ms()},
            case (erlang:element(2, erlang:element(7, Flow)))(Updated_instance@6) of
                {ok, _} ->
                    {ok, Ctx};

                {error, Err@6} ->
                    handle_subflow_error(Flow, Ctx, Instance, {some, Err@6}, Config)
            end;

        {start_parallel, _, _} ->
            {ok, Ctx};

        {complete_parallel_step, _, _} ->
            {ok, Ctx};

        {enter_subflow, _, _} ->
            {ok, Ctx}
    end.

-spec execute_subflow_step(telega@flow@types:flow(gleam@dynamic:dynamic_(), BJPH, BJPI, BJPJ), telega@context:context(BJPH, BJPI, BJPJ), telega@flow@types:flow_instance(), telega@flow@types:subflow_config(BJPR, BJPH, BJPI, BJPJ), telega@flow@types:flow(BJPR, BJPH, BJPI, BJPJ)) -> {ok, telega@context:context(BJPH, BJPI, BJPJ)} | {error, BJPI}.
-doc(false).
execute_subflow_step(Flow, Ctx, Instance, Config, Parent_flow) ->
    case gleam_stdlib:map_get(erlang:element(3, Flow), erlang:element(2, erlang:element(6, Instance))) of
        {ok, Step_config} ->
            Handler_fn = fun() ->
                telega@bot:in_flow_step(Ctx, erlang:element(2, Flow), fun() ->
                    (erlang:element(2, Step_config))(Ctx, Instance)
                end)
            end,
            Started_at = erlang:monotonic_time(),
            Result = apply_middlewares(Ctx, Instance, Handler_fn, lists:append(erlang:element(10, Flow), erlang:element(3, Step_config))),
            emit_flow_event([~"telega", ~"flow", ~"step"], Instance, [{~"duration", erlang:monotonic_time() - Started_at}]),
            case Result of
                {ok, {New_ctx, Action, New_instance}} ->
                    process_subflow_action(Flow, New_ctx, Action, New_instance, Config, Parent_flow);

                {error, Err} ->
                    handle_subflow_error(Flow, Ctx, Instance, {some, Err}, Config)
            end;

        {error, _} ->
            handle_subflow_error(Flow, Ctx, Instance, none, Config)
    end.

-spec process_action(telega@flow@types:flow(BJHW, BJHX, BJHY, BJHZ), telega@context:context(BJHX, BJHY, BJHZ), telega@flow@types:flow_action(BJHW), telega@flow@types:flow_instance()) -> {ok, telega@context:context(BJHX, BJHY, BJHZ)} | {error, BJHY}.
process_action(Flow, Ctx, Action, Instance) ->
    case Action of
        {next, Step} ->
            Step_name = (erlang:element(5, Flow))(Step),
            Updated_instance = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), begin
                _record = erlang:element(6, Instance),
                {flow_state, Step_name, erlang:element(3, _record), [erlang:element(2, erlang:element(6, Instance)) | erlang:element(4, erlang:element(6, Instance))], erlang:element(5, _record), erlang:element(6, _record)}
            end, gleam@dict:delete(erlang:element(7, Instance), ~"__wait_result"), erlang:element(8, Instance), erlang:element(9, Instance), erlang:element(10, Instance), telega@internal@utils:current_time_ms()},
            case (erlang:element(2, erlang:element(7, Flow)))(Updated_instance) of
                {ok, _} ->
                    execute_step(Flow, Ctx, Updated_instance);

                {error, Err} ->
                    handle_error(Flow, Ctx, Instance, {some, Err})
            end;

        {next_string, Step_name@1} ->
            Updated_instance@1 = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), begin
                _record@1 = erlang:element(6, Instance),
                {flow_state, Step_name@1, erlang:element(3, _record@1), [erlang:element(2, erlang:element(6, Instance)) | erlang:element(4, erlang:element(6, Instance))], erlang:element(5, _record@1), erlang:element(6, _record@1)}
            end, gleam@dict:delete(erlang:element(7, Instance), ~"__wait_result"), erlang:element(8, Instance), erlang:element(9, Instance), erlang:element(10, Instance), telega@internal@utils:current_time_ms()},
            case (erlang:element(2, erlang:element(7, Flow)))(Updated_instance@1) of
                {ok, _} ->
                    execute_step(Flow, Ctx, Updated_instance@1);

                {error, Err@1} ->
                    handle_error(Flow, Ctx, Instance, {some, Err@1})
            end;

        {return_from_subflow, Result} ->
            case erlang:element(5, erlang:element(6, Instance)) of
                [Frame | Rest_stack] ->
                    Updated_instance@2 = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), begin
                        _record@2 = erlang:element(6, Instance),
                        {flow_state, erlang:element(3, Frame), maps:merge(erlang:element(3, erlang:element(6, Instance)), Result), erlang:element(4, _record@2), Rest_stack, erlang:element(6, _record@2)}
                    end, erlang:element(7, Instance), erlang:element(8, Instance), erlang:element(9, Instance), erlang:element(10, Instance), telega@internal@utils:current_time_ms()},
                    case (erlang:element(2, erlang:element(7, Flow)))(Updated_instance@2) of
                        {ok, _} ->
                            execute_step(Flow, Ctx, Updated_instance@2);

                        {error, Err@2} ->
                            handle_error(Flow, Ctx, Instance, {some, Err@2})
                    end;

                [] ->
                    {ok, Ctx}
            end;

        {start_parallel, Steps, Join_at} ->
            Step_names = gleam@list:map(Steps, erlang:element(5, Flow)),
            Join_step_name = (erlang:element(5, Flow))(Join_at),
            Parallel_state = {parallel_state, Step_names, [], maps:new(), Join_step_name},
            Updated_instance@3 = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), begin
                _record@3 = erlang:element(6, Instance),
                {flow_state, erlang:element(2, _record@3), erlang:element(3, _record@3), erlang:element(4, _record@3), erlang:element(5, _record@3), {some, Parallel_state}}
            end, erlang:element(7, Instance), erlang:element(8, Instance), erlang:element(9, Instance), erlang:element(10, Instance), telega@internal@utils:current_time_ms()},
            case (erlang:element(2, erlang:element(7, Flow)))(Updated_instance@3) of
                {ok, _} ->
                    case Step_names of
                        [First | _] ->
                            Step_instance = {flow_instance, erlang:element(2, Updated_instance@3), erlang:element(3, Updated_instance@3), erlang:element(4, Updated_instance@3), erlang:element(5, Updated_instance@3), begin
                                _record@4 = erlang:element(6, Updated_instance@3),
                                {flow_state, First, erlang:element(3, _record@4), erlang:element(4, _record@4), erlang:element(5, _record@4), erlang:element(6, _record@4)}
                            end, erlang:element(7, Updated_instance@3), erlang:element(8, Updated_instance@3), erlang:element(9, Updated_instance@3), erlang:element(10, Updated_instance@3), erlang:element(11, Updated_instance@3)},
                            execute_step(Flow, Ctx, Step_instance);

                        [] ->
                            {ok, Ctx}
                    end;

                {error, Err@3} ->
                    handle_error(Flow, Ctx, Instance, {some, Err@3})
            end;

        {complete_parallel_step, Step@1, Result@1} ->
            case erlang:element(6, erlang:element(6, Instance)) of
                {some, Parallel_state@1} ->
                    Step_name@2 = (erlang:element(5, Flow))(Step@1),
                    Updated_parallel = {parallel_state, gleam@list:filter(erlang:element(2, Parallel_state@1), fun(S) ->
                        S /= Step_name@2
                    end), [Step_name@2 | erlang:element(3, Parallel_state@1)], gleam@dict:insert(erlang:element(4, Parallel_state@1), Step_name@2, Result@1), erlang:element(5, Parallel_state@1)},
                    case erlang:element(2, Updated_parallel) of
                        [] ->
                            Updated_instance@4 = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), begin
                                _record@5 = erlang:element(6, Instance),
                                {flow_state, erlang:element(5, Updated_parallel), merge_parallel_results(erlang:element(3, erlang:element(6, Instance)), erlang:element(4, Updated_parallel)), erlang:element(4, _record@5), erlang:element(5, _record@5), none}
                            end, erlang:element(7, Instance), erlang:element(8, Instance), erlang:element(9, Instance), erlang:element(10, Instance), telega@internal@utils:current_time_ms()},
                            case (erlang:element(2, erlang:element(7, Flow)))(Updated_instance@4) of
                                {ok, _} ->
                                    execute_step(Flow, Ctx, Updated_instance@4);

                                {error, Err@4} ->
                                    handle_error(Flow, Ctx, Instance, {some, Err@4})
                            end;

                        [Next | _] ->
                            Updated_instance@5 = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), begin
                                _record@6 = erlang:element(6, Instance),
                                {flow_state, Next, erlang:element(3, _record@6), erlang:element(4, _record@6), erlang:element(5, _record@6), {some, Updated_parallel}}
                            end, erlang:element(7, Instance), erlang:element(8, Instance), erlang:element(9, Instance), erlang:element(10, Instance), telega@internal@utils:current_time_ms()},
                            case (erlang:element(2, erlang:element(7, Flow)))(Updated_instance@5) of
                                {ok, _} ->
                                    execute_step(Flow, Ctx, Updated_instance@5);

                                {error, Err@5} ->
                                    handle_error(Flow, Ctx, Instance, {some, Err@5})
                            end
                    end;

                none ->
                    {ok, Ctx}
            end;

        {go_to, Step@2} ->
            Step_name@3 = (erlang:element(5, Flow))(Step@2),
            Updated_instance@6 = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), {flow_state, Step_name@3, erlang:element(3, erlang:element(6, Instance)), [Step_name@3], [], none}, maps:new(), erlang:element(8, Instance), erlang:element(9, Instance), erlang:element(10, Instance), telega@internal@utils:current_time_ms()},
            case (erlang:element(2, erlang:element(7, Flow)))(Updated_instance@6) of
                {ok, _} ->
                    execute_step(Flow, Ctx, Updated_instance@6);

                {error, Err@6} ->
                    handle_error(Flow, Ctx, Instance, {some, Err@6})
            end;

        {jump, Step@3} ->
            Step_name@4 = (erlang:element(5, Flow))(Step@3),
            Updated_instance@7 = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), begin
                _record@7 = erlang:element(6, Instance),
                {flow_state, Step_name@4, erlang:element(3, _record@7), erlang:element(4, _record@7), erlang:element(5, _record@7), erlang:element(6, _record@7)}
            end, gleam@dict:delete(erlang:element(7, Instance), ~"__wait_result"), erlang:element(8, Instance), erlang:element(9, Instance), erlang:element(10, Instance), telega@internal@utils:current_time_ms()},
            case (erlang:element(2, erlang:element(7, Flow)))(Updated_instance@7) of
                {ok, _} ->
                    execute_step(Flow, Ctx, Updated_instance@7);

                {error, Err@7} ->
                    handle_error(Flow, Ctx, Instance, {some, Err@7})
            end;

        back ->
            case back_target(Flow, erlang:element(4, erlang:element(6, Instance))) of
                {some, {Previous_step, Rest}} ->
                    Updated_instance@8 = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), begin
                        _record@8 = erlang:element(6, Instance),
                        {flow_state, Previous_step, erlang:element(3, _record@8), Rest, erlang:element(5, _record@8), erlang:element(6, _record@8)}
                    end, gleam@dict:delete(erlang:element(7, Instance), ~"__wait_result"), erlang:element(8, Instance), erlang:element(9, Instance), erlang:element(10, Instance), telega@internal@utils:current_time_ms()},
                    case (erlang:element(2, erlang:element(7, Flow)))(Updated_instance@8) of
                        {ok, _} ->
                            execute_step(Flow, Ctx, Updated_instance@8);

                        {error, Err@8} ->
                            handle_error(Flow, Ctx, Instance, {some, Err@8})
                    end;

                none ->
                    {ok, Ctx}
            end;

        {complete, Data} ->
            Completed_instance = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), begin
                _record@9 = erlang:element(6, Instance),
                {flow_state, erlang:element(2, _record@9), Data, erlang:element(4, _record@9), erlang:element(5, _record@9), erlang:element(6, _record@9)}
            end, erlang:element(7, Instance), erlang:element(8, Instance), erlang:element(9, Instance), erlang:element(10, Instance), erlang:element(11, Instance)},
            delete_instance(Flow, erlang:element(2, Instance)),
            case erlang:element(8, Flow) of
                {some, Handler} ->
                    case Handler(Ctx, Completed_instance) of
                        {ok, New_ctx} ->
                            case run_flow_exit_hook(erlang:element(17, Flow), New_ctx, Completed_instance) of
                                {ok, Final_ctx} ->
                                    {ok, Final_ctx};

                                {error, Err@9} ->
                                    handle_error(Flow, Ctx, Completed_instance, {some, Err@9})
                            end;

                        {error, Err@10} ->
                            handle_error(Flow, Ctx, Completed_instance, {some, Err@10})
                    end;

                none ->
                    case run_flow_exit_hook(erlang:element(17, Flow), Ctx, Completed_instance) of
                        {ok, Final_ctx@1} ->
                            {ok, Final_ctx@1};

                        {error, Err@11} ->
                            handle_error(Flow, Ctx, Completed_instance, {some, Err@11})
                    end
            end;

        cancel ->
            emit_flow_event([~"telega", ~"flow", ~"cancel"], Instance, [{~"count", 1}]),
            case finish_instance(Flow, Ctx, Instance) of
                {ok, Final_ctx@2} ->
                    {ok, Final_ctx@2};

                {error, Err@12} ->
                    handle_error(Flow, Ctx, Instance, {some, Err@12})
            end;

        wait ->
            Token = case Action of
                wait_callback ->
                    generate_callback_wait_token(Instance);

                _ ->
                    generate_wait_token(Instance)
            end,
            Updated_instance@9 = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), erlang:element(6, Instance), gleam@dict:delete(erlang:element(7, Instance), ~"__wait_result"), {some, Token}, none, erlang:element(10, Instance), telega@internal@utils:current_time_ms()},
            case (erlang:element(2, erlang:element(7, Flow)))(Updated_instance@9) of
                {ok, _} ->
                    {ok, Ctx};

                {error, Err@13} ->
                    handle_error(Flow, Ctx, Instance, {some, Err@13})
            end;

        wait_callback ->
            Token = case Action of
                wait_callback ->
                    generate_callback_wait_token(Instance);

                _ ->
                    generate_wait_token(Instance)
            end,
            Updated_instance@9 = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), erlang:element(6, Instance), gleam@dict:delete(erlang:element(7, Instance), ~"__wait_result"), {some, Token}, none, erlang:element(10, Instance), telega@internal@utils:current_time_ms()},
            case (erlang:element(2, erlang:element(7, Flow)))(Updated_instance@9) of
                {ok, _} ->
                    {ok, Ctx};

                {error, Err@13} ->
                    handle_error(Flow, Ctx, Instance, {some, Err@13})
            end;

        {wait_with_timeout, Timeout_ms} ->
            Token@1 = case Action of
                {wait_callback_with_timeout, _} ->
                    generate_callback_wait_token(Instance);

                _ ->
                    generate_wait_token(Instance)
            end,
            Wait_timeout_at = telega@internal@utils:current_time_ms() + Timeout_ms,
            Updated_instance@10 = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), erlang:element(6, Instance), gleam@dict:delete(erlang:element(7, Instance), ~"__wait_result"), {some, Token@1}, {some, Wait_timeout_at}, erlang:element(10, Instance), telega@internal@utils:current_time_ms()},
            case (erlang:element(2, erlang:element(7, Flow)))(Updated_instance@10) of
                {ok, _} ->
                    {ok, Ctx};

                {error, Err@14} ->
                    handle_error(Flow, Ctx, Instance, {some, Err@14})
            end;

        {wait_callback_with_timeout, Timeout_ms} ->
            Token@1 = case Action of
                {wait_callback_with_timeout, _} ->
                    generate_callback_wait_token(Instance);

                _ ->
                    generate_wait_token(Instance)
            end,
            Wait_timeout_at = telega@internal@utils:current_time_ms() + Timeout_ms,
            Updated_instance@10 = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), erlang:element(6, Instance), gleam@dict:delete(erlang:element(7, Instance), ~"__wait_result"), {some, Token@1}, {some, Wait_timeout_at}, erlang:element(10, Instance), telega@internal@utils:current_time_ms()},
            case (erlang:element(2, erlang:element(7, Flow)))(Updated_instance@10) of
                {ok, _} ->
                    {ok, Ctx};

                {error, Err@14} ->
                    handle_error(Flow, Ctx, Instance, {some, Err@14})
            end;

        {exit, _} ->
            emit_flow_event([~"telega", ~"flow", ~"exit"], Instance, [{~"count", 1}]),
            case finish_instance(Flow, Ctx, Instance) of
                {ok, Final_ctx@3} ->
                    {ok, Final_ctx@3};

                {error, Err@15} ->
                    handle_error(Flow, Ctx, Instance, {some, Err@15})
            end;

        {enter_subflow, Subflow_name, Data@1} ->
            Qualified = <<<<(erlang:element(2, Flow))/binary, "::"/utf8>>/binary, Subflow_name/binary>>,
            case gleam@list:find(erlang:element(13, Flow), fun(Config) ->
                (erlang:element(2, erlang:element(3, Config)) =:= Subflow_name) orelse (erlang:element(2, erlang:element(3, Config)) =:= Qualified)
            end) of
                {ok, Subflow_config} ->
                    Return_step = (erlang:element(5, Flow))(erlang:element(4, Subflow_config)),
                    Stack_frame = {flow_stack_frame, erlang:element(2, Flow), Return_step, erlang:element(3, erlang:element(6, Instance))},
                    Subflow_initial_step = (erlang:element(5, erlang:element(3, Subflow_config)))(erlang:element(4, erlang:element(3, Subflow_config))),
                    Updated_instance@11 = {flow_instance, erlang:element(2, Instance), erlang:element(2, erlang:element(3, Subflow_config)), erlang:element(4, Instance), erlang:element(5, Instance), {flow_state, Subflow_initial_step, maps:merge(erlang:element(3, erlang:element(6, Instance)), Data@1), [Subflow_initial_step], [Stack_frame | erlang:element(5, erlang:element(6, Instance))], none}, maps:new(), erlang:element(8, Instance), erlang:element(9, Instance), erlang:element(10, Instance), telega@internal@utils:current_time_ms()},
                    case (erlang:element(2, erlang:element(7, Flow)))(Updated_instance@11) of
                        {ok, _} ->
                            execute_subflow_step(erlang:element(3, Subflow_config), Ctx, Updated_instance@11, Subflow_config, Flow);

                        {error, Err@16} ->
                            handle_error(Flow, Ctx, Instance, {some, Err@16})
                    end;

                {error, _} ->
                    {ok, Ctx}
            end
    end.

-spec process_action_with_leave_hook(telega@flow@types:flow(BJHB, BJHC, BJHD, BJHE), telega@context:context(BJHC, BJHD, BJHE), telega@flow@types:flow_action(BJHB), telega@flow@types:flow_instance(), gleam@option:option(fun((telega@context:context(BJHC, BJHD, BJHE), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BJHC, BJHD, BJHE), telega@flow@types:flow_instance()}} | {error, BJHD}))) -> {ok, telega@context:context(BJHC, BJHD, BJHE)} | {error, BJHD}.
-doc(~" Process action with leave hook support").
process_action_with_leave_hook(Flow, Ctx, Action, Instance, Leave_hook) ->
    case Action of
        wait ->
            process_action(Flow, Ctx, Action, Instance);

        wait_callback ->
            process_action(Flow, Ctx, Action, Instance);

        {wait_with_timeout, _} ->
            process_action(Flow, Ctx, Action, Instance);

        {wait_callback_with_timeout, _} ->
            process_action(Flow, Ctx, Action, Instance);

        _ ->
            case run_leave_hook(Leave_hook, Ctx, Instance) of
                {ok, {Ctx_after_leave, Instance_after_leave}} ->
                    process_action(Flow, Ctx_after_leave, Action, Instance_after_leave);

                {error, Err} ->
                    handle_error(Flow, Ctx, Instance, {some, Err})
            end
    end.

-spec start_subflow_execution(telega@flow@types:flow(BJNJ, BJNK, BJNL, BJNM), telega@context:context(BJNK, BJNL, BJNM), telega@flow@types:flow_instance(), telega@flow@types:subflow_config(BJNJ, BJNK, BJNL, BJNM)) -> {ok, telega@context:context(BJNK, BJNL, BJNM)} | {error, BJNL}.
start_subflow_execution(Parent_flow, Ctx, Instance, Config) ->
    case run_flow_leave_hook(erlang:element(16, Parent_flow), Ctx, Instance) of
        {ok, {Ctx_after_leave, Instance_after_leave}} ->
            Return_step = (erlang:element(5, Parent_flow))(erlang:element(4, Config)),
            Stack_frame = {flow_stack_frame, erlang:element(2, Parent_flow), Return_step, erlang:element(3, erlang:element(6, Instance_after_leave))},
            Subflow_data = (erlang:element(5, Config))(Instance_after_leave),
            Subflow_initial_step = (erlang:element(5, erlang:element(3, Config)))(erlang:element(4, erlang:element(3, Config))),
            Updated_instance = {flow_instance, erlang:element(2, Instance_after_leave), erlang:element(2, erlang:element(3, Config)), erlang:element(4, Instance_after_leave), erlang:element(5, Instance_after_leave), {flow_state, Subflow_initial_step, Subflow_data, [Subflow_initial_step], [Stack_frame | erlang:element(5, erlang:element(6, Instance_after_leave))], none}, maps:new(), erlang:element(8, Instance_after_leave), erlang:element(9, Instance_after_leave), erlang:element(10, Instance_after_leave), telega@internal@utils:current_time_ms()},
            case (erlang:element(2, erlang:element(7, Parent_flow)))(Updated_instance) of
                {ok, _} ->
                    execute_subflow_step(erlang:element(3, Config), Ctx_after_leave, Updated_instance, Config, Parent_flow);

                {error, Err} ->
                    handle_error(Parent_flow, Ctx, Instance, {some, Err})
            end;

        {error, Err@1} ->
            handle_error(Parent_flow, Ctx, Instance, {some, Err@1})
    end.

-spec start_parallel_execution(telega@flow@types:flow(BJOD, BJOE, BJOF, BJOG), telega@context:context(BJOE, BJOF, BJOG), telega@flow@types:flow_instance(), telega@flow@types:parallel_config(BJOD)) -> {ok, telega@context:context(BJOE, BJOF, BJOG)} | {error, BJOF}.
start_parallel_execution(Flow, Ctx, Instance, Config) ->
    Pending_steps = gleam@list:map(erlang:element(3, Config), erlang:element(5, Flow)),
    Join_step = (erlang:element(5, Flow))(erlang:element(4, Config)),
    Parallel_state = {parallel_state, Pending_steps, [], maps:new(), Join_step},
    Updated_instance = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), begin
        _record = erlang:element(6, Instance),
        {flow_state, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), {some, Parallel_state}}
    end, erlang:element(7, Instance), erlang:element(8, Instance), erlang:element(9, Instance), erlang:element(10, Instance), telega@internal@utils:current_time_ms()},
    case (erlang:element(2, erlang:element(7, Flow)))(Updated_instance) of
        {ok, _} ->
            case Pending_steps of
                [Current_step | _] ->
                    Step_instance = {flow_instance, erlang:element(2, Updated_instance), erlang:element(3, Updated_instance), erlang:element(4, Updated_instance), erlang:element(5, Updated_instance), begin
                        _record@1 = erlang:element(6, Updated_instance),
                        {flow_state, Current_step, erlang:element(3, _record@1), erlang:element(4, _record@1), erlang:element(5, _record@1), erlang:element(6, _record@1)}
                    end, erlang:element(7, Updated_instance), erlang:element(8, Updated_instance), erlang:element(9, Updated_instance), erlang:element(10, Updated_instance), erlang:element(11, Updated_instance)},
                    execute_step(Flow, Ctx, Step_instance);

                [] ->
                    {ok, Ctx}
            end;

        {error, Err} ->
            handle_error(Flow, Ctx, Instance, {some, Err})
    end.

-spec execute_step(telega@flow@types:flow(any(), BJDX, BJDY, BJDZ), telega@context:context(BJDX, BJDY, BJDZ), telega@flow@types:flow_instance()) -> {ok, telega@context:context(BJDX, BJDY, BJDZ)} | {error, BJDY}.
-doc(false).
execute_step(Flow, Ctx, Instance) ->
    case check_conditionals(Flow, Instance) of
        {some, Next_step} ->
            Updated_instance = {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), begin
                _record = erlang:element(6, Instance),
                {flow_state, Next_step, erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record)}
            end, erlang:element(7, Instance), erlang:element(8, Instance), erlang:element(9, Instance), erlang:element(10, Instance), telega@internal@utils:current_time_ms()},
            case (erlang:element(2, erlang:element(7, Flow)))(Updated_instance) of
                {ok, _} ->
                    execute_step(Flow, Ctx, Updated_instance);

                {error, Err} ->
                    handle_error(Flow, Ctx, Instance, {some, Err})
            end;

        none ->
            case check_parallel_trigger(Flow, Instance) of
                {some, Config} ->
                    start_parallel_execution(Flow, Ctx, Instance, Config);

                none ->
                    case check_subflow_trigger(Flow, Instance) of
                        {some, Subflow_config} ->
                            start_subflow_execution(Flow, Ctx, Instance, Subflow_config);

                        none ->
                            case gleam_stdlib:map_get(erlang:element(3, Flow), erlang:element(2, erlang:element(6, Instance))) of
                                {ok, Config@1} ->
                                    case run_enter_hook(erlang:element(4, Config@1), Ctx, Instance) of
                                        {ok, {Ctx_after_enter, Instance_after_enter}} ->
                                            Handler_fn = fun() ->
                                                telega@bot:in_flow_step(Ctx_after_enter, erlang:element(2, Flow), fun() ->
                                                    (erlang:element(2, Config@1))(Ctx_after_enter, Instance_after_enter)
                                                end)
                                            end,
                                            Started_at = erlang:monotonic_time(),
                                            Result = apply_middlewares(Ctx_after_enter, Instance_after_enter, Handler_fn, lists:append(erlang:element(10, Flow), erlang:element(3, Config@1))),
                                            emit_flow_event([~"telega", ~"flow", ~"step"], Instance, [{~"duration", erlang:monotonic_time() - Started_at}]),
                                            case Result of
                                                {ok, {New_ctx, Action, New_instance}} ->
                                                    process_action_with_leave_hook(Flow, New_ctx, Action, New_instance, erlang:element(5, Config@1));

                                                {error, Err@1} ->
                                                    handle_error(Flow, Ctx, Instance, {some, Err@1})
                                            end;

                                        {error, Err@2} ->
                                            handle_error(Flow, Ctx, Instance, {some, Err@2})
                                    end;

                                {error, _} ->
                                    handle_error(Flow, Ctx, Instance, none)
                            end
                    end
            end
    end.

-spec run_flow_enter_hook(gleam@option:option(fun((telega@context:context(BJJR, BJJS, BJJT), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BJJR, BJJS, BJJT), telega@flow@types:flow_instance()}} | {error, BJJS})), telega@context:context(BJJR, BJJS, BJJT), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BJJR, BJJS, BJJT), telega@flow@types:flow_instance()}} | {error, BJJS}.
run_flow_enter_hook(Hook, Ctx, Instance) ->
    case Hook of
        {some, Enter_fn} ->
            Enter_fn(Ctx, Instance);

        none ->
            {ok, {Ctx, Instance}}
    end.

-spec start_or_resume(telega@flow@types:flow(any(), BJBT, BJBU, BJBV), telega@context:context(BJBT, BJBU, BJBV), integer(), integer(), gleam@dict:dict(binary(), binary())) -> {ok, telega@context:context(BJBT, BJBU, BJBV)} | {error, BJBU}.
-doc(false).
start_or_resume(Flow, Ctx, User_id, Chat_id, Initial_data) ->
    Flow_id = <<<<<<<<(erlang:element(2, Flow))/binary, "_"/utf8>>/binary, (erlang:integer_to_binary(Chat_id))/binary>>/binary, "_"/utf8>>/binary, (erlang:integer_to_binary(User_id))/binary>>,
    case (erlang:element(3, erlang:element(7, Flow)))(Flow_id) of
        {ok, {some, Existing_instance}} ->
            case telega@flow@instance:is_expired(Existing_instance, erlang:element(18, Flow)) of
                true ->
                    delete_instance(Flow, erlang:element(2, Existing_instance)),
                    Initial_step_name = (erlang:element(5, Flow))(erlang:element(4, Flow)),
                    New_instance = telega@flow@instance:new_instance_with_data(Flow_id, erlang:element(2, Flow), User_id, Chat_id, Initial_step_name, Initial_data),
                    case (erlang:element(2, erlang:element(7, Flow)))(New_instance) of
                        {ok, _} ->
                            case run_flow_enter_hook(erlang:element(15, Flow), Ctx, New_instance) of
                                {ok, {Ctx_after_enter, Instance_after_enter}} ->
                                    execute_step(Flow, Ctx_after_enter, Instance_after_enter);

                                {error, Err} ->
                                    handle_error(Flow, Ctx, New_instance, {some, Err})
                            end;

                        {error, Err@1} ->
                            handle_error(Flow, Ctx, New_instance, {some, Err@1})
                    end;

                false ->
                    execute_step(Flow, Ctx, Existing_instance)
            end;

        {ok, none} ->
            Initial_step_name@1 = (erlang:element(5, Flow))(erlang:element(4, Flow)),
            New_instance@1 = telega@flow@instance:new_instance_with_data(Flow_id, erlang:element(2, Flow), User_id, Chat_id, Initial_step_name@1, Initial_data),
            case (erlang:element(2, erlang:element(7, Flow)))(New_instance@1) of
                {ok, _} ->
                    case run_flow_enter_hook(erlang:element(15, Flow), Ctx, New_instance@1) of
                        {ok, {Ctx_after_enter@1, Instance_after_enter@1}} ->
                            execute_step(Flow, Ctx_after_enter@1, Instance_after_enter@1);

                        {error, Err@2} ->
                            handle_error(Flow, Ctx, New_instance@1, {some, Err@2})
                    end;

                {error, Err@3} ->
                    handle_error(Flow, Ctx, New_instance@1, {some, Err@3})
            end;

        {error, Err@4} ->
            Dummy_instance = telega@flow@instance:new_instance(Flow_id, erlang:element(2, Flow), User_id, Chat_id, ~""),
            handle_error(Flow, Ctx, Dummy_instance, {some, Err@4})
    end.

-spec resume_with_instance(telega@flow@types:flow(any(), BJDE, BJDF, BJDG), telega@context:context(BJDE, BJDF, BJDG), telega@flow@types:flow_instance(), gleam@option:option(gleam@dict:dict(binary(), binary()))) -> {ok, telega@context:context(BJDE, BJDF, BJDG)} | {error, BJDF}.
-doc(false).
resume_with_instance(Flow, Ctx, Instance, Data) ->
    Updated_instance = case Data of
        {some, D} ->
            {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), erlang:element(6, Instance), maps:merge(erlang:element(7, Instance), D), none, none, erlang:element(10, Instance), erlang:element(11, Instance)};

        none ->
            {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), erlang:element(6, Instance), erlang:element(7, Instance), none, none, erlang:element(10, Instance), erlang:element(11, Instance)}
    end,
    case erlang:element(3, Updated_instance) =:= erlang:element(2, Flow) of
        true ->
            execute_step(Flow, Ctx, Updated_instance);

        false ->
            case gleam@list:find(erlang:element(13, Flow), fun(Config) ->
                erlang:element(2, erlang:element(3, Config)) =:= erlang:element(3, Updated_instance)
            end) of
                {ok, Config} ->
                    execute_subflow_step(erlang:element(3, Config), Ctx, Updated_instance, Config, Flow);

                {error, nil} ->
                    handle_error(Flow, Ctx, Updated_instance, none)
            end
    end.

-spec find_instance_by_token(telega@flow@types:flow_storage(BJPC), binary()) -> {ok, gleam@option:option(telega@flow@types:flow_instance())} | {error, BJPC}.
find_instance_by_token(Storage, Token) ->
    case gleam@string:split(Token, ~":") of
        [Instance_id | _] ->
            (erlang:element(3, Storage))(Instance_id);

        _ ->
            {ok, none}
    end.

-spec resume_with_token(telega@flow@types:flow(any(), BJCL, BJCM, BJCN), telega@context:context(BJCL, BJCM, BJCN), binary(), gleam@option:option(gleam@dict:dict(binary(), binary()))) -> {ok, telega@context:context(BJCL, BJCM, BJCN)} | {error, BJCM}.
-doc(false).
resume_with_token(Flow, Ctx, Token, Data) ->
    case find_instance_by_token(erlang:element(7, Flow), Token) of
        {ok, {some, Instance}} ->
            resume_with_instance(Flow, Ctx, Instance, Data);

        _ ->
            {ok, Ctx}
    end.

-spec extract_ids_from_context(telega@context:context(any(), any(), any())) -> {integer(), integer()}.
-doc(false).
extract_ids_from_context(Ctx) ->
    {erlang:element(2, erlang:element(3, Ctx)), erlang:element(3, erlang:element(3, Ctx))}.

-spec wait_token_accepts_message(binary()) -> boolean().
-doc(false).
wait_token_accepts_message(Token) ->
    not gleam_stdlib:string_starts_with(Token, ~"cb:").

