-module(telega@flow@compose).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([compose_sequential/3, compose_conditional/4, validation_middleware/1]).
-moduledoc(~" Composition API for combining flows.").

-spec create_composed_handler(telega@flow@types:flow(gleam@dynamic:dynamic_(), BSWH, BSWI, BSWJ), list(telega@flow@types:flow(gleam@dynamic:dynamic_(), BSWH, BSWI, BSWJ)), integer()) -> fun((telega@context:context(BSWH, BSWI, BSWJ), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BSWH, BSWI, BSWJ), telega@flow@types:flow_action(telega@flow@types:composed_step()), telega@flow@types:flow_instance()}} | {error, BSWI}).
create_composed_handler(Flow, All_flows, Index) ->
    fun(Ctx, Instance) ->
        {User_id, Chat_id} = telega@flow@engine:extract_ids_from_context(Ctx),
        _pipe = telega@flow@engine:start_or_resume(Flow, Ctx, User_id, Chat_id, erlang:element(3, erlang:element(6, Instance))),
        gleam@result:map(_pipe, fun(New_ctx) ->
            case gleam@list:drop(All_flows, Index + 1) of
                [_ | _] ->
                    {New_ctx, {next, {composed_flow_step, Index + 1}}, Instance};

                [] ->
                    {New_ctx, {complete, erlang:element(3, erlang:element(6, Instance))}, Instance}
            end
        end)
    end.

-spec string_to_composed_step(binary()) -> {ok, telega@flow@types:composed_step()} | {error, nil}.
string_to_composed_step(S) ->
    case S of
        ~"select_flow" ->
            {ok, composed_select_flow};

        _ ->
            case gleam_stdlib:string_starts_with(S, ~"flow_") of
                true ->
                    _pipe = gleam@string:drop_start(S, 5),
                    _pipe@1 = gleam_stdlib:parse_int(_pipe),
                    _pipe@2 = gleam@result:map(_pipe@1, fun(_value) ->
                        {composed_flow_step, _value}
                    end),
                    gleam@result:replace_error(_pipe@2, nil);

                false ->
                    {error, nil}
            end
    end.

-spec composed_step_to_string(telega@flow@types:composed_step()) -> binary().
composed_step_to_string(Step) ->
    case Step of
        {composed_flow_step, N} ->
            <<"flow_"/utf8, (erlang:integer_to_binary(N))/binary>>;

        composed_select_flow ->
            ~"select_flow"
    end.

-spec compose_sequential(binary(), list(telega@flow@types:flow(gleam@dynamic:dynamic_(), BSUU, BSUV, BSUW)), telega@flow@types:flow_storage(BSUV)) -> telega@flow@types:flow(telega@flow@types:composed_step(), BSUU, BSUV, BSUW).
-doc(~" Compose flows sequentially").
compose_sequential(Name, Flows, Storage) ->
    Flow_builder = telega@flow@builder:new(Name, Storage, fun composed_step_to_string/1, fun string_to_composed_step/1),
    Flow_builder@1 = gleam@list:index_fold(Flows, Flow_builder, fun(B, Flow, Index) ->
        Step = {composed_flow_step, Index},
        telega@flow@builder:add_step(B, Step, create_composed_handler(Flow, Flows, Index))
    end),
    telega@flow@builder:build(Flow_builder@1, {composed_flow_step, 0}).

-spec compose_conditional(binary(), fun((telega@flow@types:flow_instance()) -> binary()), gleam@dict:dict(binary(), telega@flow@types:flow(gleam@dynamic:dynamic_(), BSVH, BSVI, BSVJ)), telega@flow@types:flow_storage(BSVI)) -> telega@flow@types:flow(telega@flow@types:composed_step(), BSVH, BSVI, BSVJ).
-doc(~" Compose flows with conditional selection").
compose_conditional(Name, Condition, Flows, Storage) ->
    Flow_builder = telega@flow@builder:new(Name, Storage, fun composed_step_to_string/1, fun string_to_composed_step/1),
    Flow_builder@1 = telega@flow@builder:add_step(Flow_builder, composed_select_flow, fun(Ctx, Instance) ->
        Flow_name = Condition(Instance),
        case gleam_stdlib:map_get(Flows, Flow_name) of
            {ok, Flow} ->
                {User_id, Chat_id} = telega@flow@engine:extract_ids_from_context(Ctx),
                _pipe = telega@flow@engine:start_or_resume(Flow, Ctx, User_id, Chat_id, erlang:element(3, erlang:element(6, Instance))),
                gleam@result:map(_pipe, fun(New_ctx) ->
                    {New_ctx, {complete, erlang:element(3, erlang:element(6, Instance))}, Instance}
                end);

            {error, _} ->
                {ok, {Ctx, cancel, Instance}}
        end
    end),
    telega@flow@builder:build(Flow_builder@1, composed_select_flow).

-spec validation_middleware(fun((telega@flow@types:flow_instance()) -> {ok, nil} | {error, binary()})) -> fun((telega@context:context(BSVY, BSVZ, BSWA), telega@flow@types:flow_instance(), fun(() -> {ok, {telega@context:context(BSVY, BSVZ, BSWA), telega@flow@types:flow_action(BSVX), telega@flow@types:flow_instance()}} | {error, BSVZ})) -> {ok, {telega@context:context(BSVY, BSVZ, BSWA), telega@flow@types:flow_action(BSVX), telega@flow@types:flow_instance()}} | {error, BSVZ}).
-doc(~" Validation middleware").
validation_middleware(Validator) ->
    fun(Ctx, Instance, Next) ->
        case Validator(Instance) of
            {ok, _} ->
                Next();

            {error, Msg} ->
                case telega@reply:with_text(Ctx, <<"Validation failed: "/utf8, Msg/binary>>) of
                    {ok, _} ->
                        {ok, {Ctx, back, Instance}};

                    {error, _} ->
                        {ok, {Ctx, cancel, Instance}}
                end
        end
    end.

