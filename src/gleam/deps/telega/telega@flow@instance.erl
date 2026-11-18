-module(telega@flow@instance).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new_instance/5, new_instance_with_data/6, instance_id/1, instance_flow_name/1, instance_user_id/1, instance_chat_id/1, instance_current_step/1, instance_wait_token/1, instance_created_at/1, instance_updated_at/1, store_step_data/3, get_step_data/2, clear_step_data/1, clear_step_data_key/2, store_data/3, get_data/2, get_wait_result/1, clear_wait_result/1, to_json/1, instance_decoder/0, to_json_string/1, from_json_string/1, is_expired/2, next_with_data/5, get_current_step/2, encode_text_wait_result/1, encode_callback_wait_result/1, parse_wait_result_for_test/1]).
-moduledoc(~" Instance CRUD, accessors, factories, WaitResult, and serialization.").

-spec new_instance(binary(), binary(), integer(), integer(), binary()) -> telega@flow@types:flow_instance().
-doc(~" Create a new FlowInstance with minimal required fields").
new_instance(Id, Flow_name, User_id, Chat_id, Current_step) ->
    {flow_instance, Id, Flow_name, User_id, Chat_id, {flow_state, Current_step, maps:new(), [Current_step], [], none}, maps:new(), none, none, telega@internal@utils:current_time_ms(), telega@internal@utils:current_time_ms()}.

-spec new_instance_with_data(binary(), binary(), integer(), integer(), binary(), gleam@dict:dict(binary(), binary())) -> telega@flow@types:flow_instance().
-doc(~" Create a new FlowInstance with initial data").
new_instance_with_data(Id, Flow_name, User_id, Chat_id, Current_step, Data) ->
    {flow_instance, Id, Flow_name, User_id, Chat_id, {flow_state, Current_step, Data, [Current_step], [], none}, maps:new(), none, none, telega@internal@utils:current_time_ms(), telega@internal@utils:current_time_ms()}.

-spec instance_id(telega@flow@types:flow_instance()) -> binary().
-doc(~" Get the instance ID").
instance_id(Instance) ->
    erlang:element(2, Instance).

-spec instance_flow_name(telega@flow@types:flow_instance()) -> binary().
-doc(~" Get the flow name").
instance_flow_name(Instance) ->
    erlang:element(3, Instance).

-spec instance_user_id(telega@flow@types:flow_instance()) -> integer().
-doc(~" Get the user ID").
instance_user_id(Instance) ->
    erlang:element(4, Instance).

-spec instance_chat_id(telega@flow@types:flow_instance()) -> integer().
-doc(~" Get the chat ID").
instance_chat_id(Instance) ->
    erlang:element(5, Instance).

-spec instance_current_step(telega@flow@types:flow_instance()) -> binary().
-doc(~" Get the current step name").
instance_current_step(Instance) ->
    erlang:element(2, erlang:element(6, Instance)).

-spec instance_wait_token(telega@flow@types:flow_instance()) -> gleam@option:option(binary()).
-doc(~" Get the wait token").
instance_wait_token(Instance) ->
    erlang:element(8, Instance).

-spec instance_created_at(telega@flow@types:flow_instance()) -> integer().
-doc(~" Get the created_at timestamp").
instance_created_at(Instance) ->
    erlang:element(10, Instance).

-spec instance_updated_at(telega@flow@types:flow_instance()) -> integer().
-doc(~" Get the updated_at timestamp").
instance_updated_at(Instance) ->
    erlang:element(11, Instance).

-spec store_step_data(telega@flow@types:flow_instance(), binary(), binary()) -> telega@flow@types:flow_instance().
-doc(~" Store step data").
store_step_data(Instance, Key, Value) ->
    {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), erlang:element(6, Instance), gleam@dict:insert(erlang:element(7, Instance), Key, Value), erlang:element(8, Instance), erlang:element(9, Instance), erlang:element(10, Instance), erlang:element(11, Instance)}.

-spec get_step_data(telega@flow@types:flow_instance(), binary()) -> gleam@option:option(binary()).
-doc(~" Get step data").
get_step_data(Instance, Key) ->
    _pipe = gleam_stdlib:map_get(erlang:element(7, Instance), Key),
    gleam@option:from_result(_pipe).

-spec clear_step_data(telega@flow@types:flow_instance()) -> telega@flow@types:flow_instance().
-doc(~" Clear all step data").
clear_step_data(Instance) ->
    {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), erlang:element(6, Instance), maps:new(), erlang:element(8, Instance), erlang:element(9, Instance), erlang:element(10, Instance), erlang:element(11, Instance)}.

-spec clear_step_data_key(telega@flow@types:flow_instance(), binary()) -> telega@flow@types:flow_instance().
-doc(~" Clear specific step data key").
clear_step_data_key(Instance, Key) ->
    {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), erlang:element(6, Instance), gleam@dict:delete(erlang:element(7, Instance), Key), erlang:element(8, Instance), erlang:element(9, Instance), erlang:element(10, Instance), erlang:element(11, Instance)}.

-spec store_data(telega@flow@types:flow_instance(), binary(), binary()) -> telega@flow@types:flow_instance().
-doc(~" Store data in the flow instance").
store_data(Instance, Key, Value) ->
    {flow_instance, erlang:element(2, Instance), erlang:element(3, Instance), erlang:element(4, Instance), erlang:element(5, Instance), begin
        _record = erlang:element(6, Instance),
        {flow_state, erlang:element(2, _record), gleam@dict:insert(erlang:element(3, erlang:element(6, Instance)), Key, Value), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record)}
    end, erlang:element(7, Instance), erlang:element(8, Instance), erlang:element(9, Instance), erlang:element(10, Instance), erlang:element(11, Instance)}.

-spec get_data(telega@flow@types:flow_instance(), binary()) -> gleam@option:option(binary()).
-doc(~" Get data from the flow instance").
get_data(Instance, Key) ->
    _pipe = gleam_stdlib:map_get(erlang:element(3, erlang:element(6, Instance)), Key),
    _pipe@1 = gleam@result:map(_pipe, fun(_value) ->
        {some, _value}
    end),
    gleam@result:unwrap(_pipe@1, none).

-spec parse_command_result(binary()) -> telega@flow@types:wait_result().
parse_command_result(Raw) ->
    case gleam@string:split_once(Raw, ~":") of
        {ok, {Cmd, Payload}} ->
            {command_input, Cmd, Payload};

        {error, _} ->
            {command_input, Raw, ~""}
    end.

-spec parse_location_result(binary()) -> telega@flow@types:wait_result().
parse_location_result(Raw) ->
    case gleam@string:split(Raw, ~",") of
        [Lat_str, Lng_str] ->
            case {gleam_stdlib:parse_float(Lat_str), gleam_stdlib:parse_float(Lng_str)} of
                {{ok, Lat}, {ok, Lng}} ->
                    {location_input, Lat, Lng};

                {_, _} ->
                    {data_callback, <<"location:"/utf8, Raw/binary>>}
            end;

        _ ->
            {data_callback, <<"location:"/utf8, Raw/binary>>}
    end.

-spec parse_bool_result(binary()) -> telega@flow@types:wait_result().
parse_bool_result(Raw) ->
    case gleam@string:split_once(Raw, ~":") of
        {ok, {Id, ~"true"}} ->
            {bool_callback, Id, true};

        {ok, {Id@1, ~"false"}} ->
            {bool_callback, Id@1, false};

        {error, nil} when Raw =:= ~"true" ->
            {bool_callback, ~"", true};

        {error, nil} when Raw =:= ~"false" ->
            {bool_callback, ~"", false};

        _ ->
            {data_callback, <<"bool:"/utf8, Raw/binary>>}
    end.

-spec parse_wait_result(binary()) -> telega@flow@types:wait_result().
parse_wait_result(Raw) ->
    case Raw of
        <<"bool:"/utf8, Rest/binary>> ->
            parse_bool_result(Rest);

        <<"photo:"/utf8, Rest@1/binary>> ->
            {photo_input, gleam@string:split(Rest@1, ~",")};

        <<"video:"/utf8, Rest@2/binary>> ->
            {video_input, Rest@2};

        <<"voice:"/utf8, Rest@3/binary>> ->
            {voice_input, Rest@3};

        <<"audio:"/utf8, Rest@4/binary>> ->
            {audio_input, Rest@4};

        <<"location:"/utf8, Rest@5/binary>> ->
            parse_location_result(Rest@5);

        <<"command:"/utf8, Rest@6/binary>> ->
            parse_command_result(Rest@6);

        <<"text:"/utf8, Rest@7/binary>> ->
            {text_input, Rest@7};

        <<"data:"/utf8, Rest@8/binary>> ->
            {data_callback, Rest@8};

        Other ->
            {data_callback, Other}
    end.

-spec get_wait_result(telega@flow@types:flow_instance()) -> telega@flow@types:wait_result().
-doc(~" Get the result of waiting for user input or callback").
get_wait_result(Instance) ->
    case get_step_data(Instance, ~"__wait_result") of
        none ->
            pending;

        {some, Raw} ->
            parse_wait_result(Raw)
    end.

-spec clear_wait_result(telega@flow@types:flow_instance()) -> telega@flow@types:flow_instance().
-doc(false).
clear_wait_result(Instance) ->
    clear_step_data_key(Instance, ~"__wait_result").

-spec encode_string_dict(gleam@dict:dict(binary(), binary())) -> gleam@json:json().
encode_string_dict(D) ->
    gleam@json:object(gleam@list:map(maps:to_list(D), fun(Kv) ->
        {erlang:element(1, Kv), gleam@json:string(erlang:element(2, Kv))}
    end)).

-spec string_dict_decoder() -> gleam@dynamic@decode:decoder(gleam@dict:dict(binary(), binary())).
string_dict_decoder() ->
    gleam@dynamic@decode:dict({decoder, fun gleam@dynamic@decode:decode_string/1}, {decoder, fun gleam@dynamic@decode:decode_string/1}).

-spec encode_nested_dict(gleam@dict:dict(binary(), gleam@dict:dict(binary(), binary()))) -> gleam@json:json().
encode_nested_dict(D) ->
    gleam@json:object(gleam@list:map(maps:to_list(D), fun(Kv) ->
        {erlang:element(1, Kv), encode_string_dict(erlang:element(2, Kv))}
    end)).

-spec nested_dict_decoder() -> gleam@dynamic@decode:decoder(gleam@dict:dict(binary(), gleam@dict:dict(binary(), binary()))).
nested_dict_decoder() ->
    gleam@dynamic@decode:dict({decoder, fun gleam@dynamic@decode:decode_string/1}, string_dict_decoder()).

-spec encode_parallel_state(telega@flow@types:parallel_state()) -> gleam@json:json().
encode_parallel_state(Ps) ->
    gleam@json:object([{~"pending_steps", gleam@json:array(erlang:element(2, Ps), fun gleam@json:string/1)}, {~"completed_steps", gleam@json:array(erlang:element(3, Ps), fun gleam@json:string/1)}, {~"results", encode_nested_dict(erlang:element(4, Ps))}, {~"join_step", gleam@json:string(erlang:element(5, Ps))}]).

-spec parallel_state_decoder() -> gleam@dynamic@decode:decoder(telega@flow@types:parallel_state()).
parallel_state_decoder() ->
    gleam@dynamic@decode:field(~"pending_steps", gleam@dynamic@decode:list({decoder, fun gleam@dynamic@decode:decode_string/1}), fun(Pending_steps) ->
        gleam@dynamic@decode:field(~"completed_steps", gleam@dynamic@decode:list({decoder, fun gleam@dynamic@decode:decode_string/1}), fun(Completed_steps) ->
            gleam@dynamic@decode:field(~"results", nested_dict_decoder(), fun(Results) ->
                gleam@dynamic@decode:field(~"join_step", {decoder, fun gleam@dynamic@decode:decode_string/1}, fun(Join_step) ->
                    gleam@dynamic@decode:success({parallel_state, Pending_steps, Completed_steps, Results, Join_step})
                end)
            end)
        end)
    end).

-spec encode_stack_frame(telega@flow@types:flow_stack_frame()) -> gleam@json:json().
encode_stack_frame(Frame) ->
    gleam@json:object([{~"flow_name", gleam@json:string(erlang:element(2, Frame))}, {~"return_step", gleam@json:string(erlang:element(3, Frame))}, {~"saved_data", encode_string_dict(erlang:element(4, Frame))}]).

-spec stack_frame_decoder() -> gleam@dynamic@decode:decoder(telega@flow@types:flow_stack_frame()).
stack_frame_decoder() ->
    gleam@dynamic@decode:field(~"flow_name", {decoder, fun gleam@dynamic@decode:decode_string/1}, fun(Flow_name) ->
        gleam@dynamic@decode:field(~"return_step", {decoder, fun gleam@dynamic@decode:decode_string/1}, fun(Return_step) ->
            gleam@dynamic@decode:field(~"saved_data", string_dict_decoder(), fun(Saved_data) ->
                gleam@dynamic@decode:success({flow_stack_frame, Flow_name, Return_step, Saved_data})
            end)
        end)
    end).

-spec encode_state(telega@flow@types:flow_state()) -> gleam@json:json().
encode_state(State) ->
    gleam@json:object([{~"current_step", gleam@json:string(erlang:element(2, State))}, {~"data", encode_string_dict(erlang:element(3, State))}, {~"history", gleam@json:array(erlang:element(4, State), fun gleam@json:string/1)}, {~"flow_stack", gleam@json:array(erlang:element(5, State), fun encode_stack_frame/1)}, {~"parallel_state", gleam@json:nullable(erlang:element(6, State), fun encode_parallel_state/1)}]).

-spec state_decoder() -> gleam@dynamic@decode:decoder(telega@flow@types:flow_state()).
state_decoder() ->
    gleam@dynamic@decode:field(~"current_step", {decoder, fun gleam@dynamic@decode:decode_string/1}, fun(Current_step) ->
        gleam@dynamic@decode:field(~"data", string_dict_decoder(), fun(Data) ->
            gleam@dynamic@decode:field(~"history", gleam@dynamic@decode:list({decoder, fun gleam@dynamic@decode:decode_string/1}), fun(History) ->
                gleam@dynamic@decode:field(~"flow_stack", gleam@dynamic@decode:list(stack_frame_decoder()), fun(Flow_stack) ->
                    gleam@dynamic@decode:field(~"parallel_state", gleam@dynamic@decode:optional(parallel_state_decoder()), fun(Parallel_state) ->
                        gleam@dynamic@decode:success({flow_state, Current_step, Data, History, Flow_stack, Parallel_state})
                    end)
                end)
            end)
        end)
    end).

-spec to_json(telega@flow@types:flow_instance()) -> gleam@json:json().
-doc(~" Encode a complete `FlowInstance` to JSON.").
to_json(Instance) ->
    gleam@json:object([{~"schema_version", gleam@json:int(1)}, {~"id", gleam@json:string(erlang:element(2, Instance))}, {~"flow_name", gleam@json:string(erlang:element(3, Instance))}, {~"user_id", gleam@json:int(erlang:element(4, Instance))}, {~"chat_id", gleam@json:int(erlang:element(5, Instance))}, {~"state", encode_state(erlang:element(6, Instance))}, {~"step_data", encode_string_dict(erlang:element(7, Instance))}, {~"wait_token", gleam@json:nullable(erlang:element(8, Instance), fun gleam@json:string/1)}, {~"wait_timeout_at", gleam@json:nullable(erlang:element(9, Instance), fun gleam@json:int/1)}, {~"created_at", gleam@json:int(erlang:element(10, Instance))}, {~"updated_at", gleam@json:int(erlang:element(11, Instance))}]).

-spec instance_decoder() -> gleam@dynamic@decode:decoder(telega@flow@types:flow_instance()).
-doc(~" Decoder for a complete `FlowInstance`.

 A blob without `schema_version` predates the field and is schema 1. A blob
 from a newer build fails: reading it with this build's decoder would yield a
 half-populated instance that the next save would write back over the user's
 real state.").
instance_decoder() ->
    gleam@dynamic@decode:optional_field(~"schema_version", 1, {decoder, fun gleam@dynamic@decode:decode_int/1}, fun(Version) ->
        gleam@bool:lazy_guard(Version > 1, fun() ->
            gleam@dynamic@decode:failure(new_instance(~"", ~"", 0, 0, ~""), <<<<"FlowInstance schema v"/utf8, (erlang:integer_to_binary(1))/binary>>/binary, " or older"/utf8>>)
        end, fun() ->
            gleam@dynamic@decode:field(~"id", {decoder, fun gleam@dynamic@decode:decode_string/1}, fun(Id) ->
                gleam@dynamic@decode:field(~"flow_name", {decoder, fun gleam@dynamic@decode:decode_string/1}, fun(Flow_name) ->
                    gleam@dynamic@decode:field(~"user_id", {decoder, fun gleam@dynamic@decode:decode_int/1}, fun(User_id) ->
                        gleam@dynamic@decode:field(~"chat_id", {decoder, fun gleam@dynamic@decode:decode_int/1}, fun(Chat_id) ->
                            gleam@dynamic@decode:field(~"state", state_decoder(), fun(State) ->
                                gleam@dynamic@decode:field(~"step_data", string_dict_decoder(), fun(Step_data) ->
                                    gleam@dynamic@decode:field(~"wait_token", gleam@dynamic@decode:optional({decoder, fun gleam@dynamic@decode:decode_string/1}), fun(Wait_token) ->
                                        gleam@dynamic@decode:field(~"wait_timeout_at", gleam@dynamic@decode:optional({decoder, fun gleam@dynamic@decode:decode_int/1}), fun(Wait_timeout_at) ->
                                            gleam@dynamic@decode:field(~"created_at", {decoder, fun gleam@dynamic@decode:decode_int/1}, fun(Created_at) ->
                                                gleam@dynamic@decode:field(~"updated_at", {decoder, fun gleam@dynamic@decode:decode_int/1}, fun(Updated_at) ->
                                                    gleam@dynamic@decode:success({flow_instance, Id, Flow_name, User_id, Chat_id, State, Step_data, Wait_token, Wait_timeout_at, Created_at, Updated_at})
                                                end)
                                            end)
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

-spec to_json_string(telega@flow@types:flow_instance()) -> binary().
-doc(~" Serialize a `FlowInstance` to a JSON string (for string-based storage).").
to_json_string(Instance) ->
    _pipe = Instance,
    _pipe@1 = to_json(_pipe),
    gleam@json:to_string(_pipe@1).

-spec from_json_string(binary()) -> {ok, telega@flow@types:flow_instance()} | {error, gleam@json:decode_error()}.
-doc(~" Deserialize a `FlowInstance` from a JSON string.").
from_json_string(Raw) ->
    gleam@json:parse(Raw, instance_decoder()).

-spec is_expired(telega@flow@types:flow_instance(), gleam@option:option(integer())) -> boolean().
-doc(~" Check if an instance is expired based on TTL or wait timeout").
is_expired(Instance, Ttl_ms) ->
    Now = telega@internal@utils:current_time_ms(),
    Ttl_expired = case Ttl_ms of
        {some, Ttl} ->
            (Now - erlang:element(10, Instance)) > Ttl;

        none ->
            false
    end,
    Wait_expired = case erlang:element(9, Instance) of
        {some, Timeout_at} ->
            Now > Timeout_at;

        none ->
            false
    end,
    Ttl_expired orelse Wait_expired.

-spec next_with_data(telega@context:context(BGTG, BGTH, BGTI), telega@flow@types:flow_instance(), BGTM, binary(), binary()) -> {ok, {telega@context:context(BGTG, BGTH, BGTI), telega@flow@types:flow_action(BGTM), telega@flow@types:flow_instance()}} | {error, BGTH}.
-doc(~" Update instance data and continue to next step").
next_with_data(Ctx, Instance, Step, Key, Value) ->
    Updated_instance = store_data(Instance, Key, Value),
    {ok, {Ctx, {next, Step}, Updated_instance}}.

-spec get_current_step(telega@flow@types:flow(BGTR, any(), any(), any()), telega@flow@types:flow_instance()) -> {ok, BGTR} | {error, nil}.
-doc(~" Get current step as typed value").
get_current_step(Flow, Instance) ->
    (erlang:element(6, Flow))(erlang:element(2, erlang:element(6, Instance))).

-spec encode_text_wait_result(binary()) -> binary().
-doc(false).
encode_text_wait_result(Text) ->
    <<"text:"/utf8, Text/binary>>.

-spec encode_callback_wait_result(binary()) -> binary().
-doc(false).
encode_callback_wait_result(Data) ->
    As_bool = begin
        gleam@result:'try'(gleam@string:split_once(Data, ~":"), fun(_use0) ->
            {Id, _} = _use0,
            telega@keyboard:unpack_callback(Data, telega@keyboard:bool_callback_data(Id))
        end)
    end,
    case As_bool of
        {ok, Callback} ->
            <<"bool:"/utf8, (erlang:element(4, Callback))/binary>>;

        {error, nil} ->
            <<"data:"/utf8, Data/binary>>
    end.

-spec parse_wait_result_for_test(binary()) -> telega@flow@types:wait_result().
-doc(false).
parse_wait_result_for_test(Raw) ->
    parse_wait_result(Raw).

