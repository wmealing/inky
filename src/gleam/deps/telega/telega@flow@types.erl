-module(telega@flow@types).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export_type([flow_state/0, flow_stack_frame/0, parallel_state/0, flow_instance/0, wait_result/0, flow_storage/1, step_config/4, conditional_transition/1, parallel_config/1, subflow_config/4, flow_action/1, declared_target/0, declared_transition/0, flow/4, flow_trigger/0, inline_step/0, composed_step/0]).
-moduledoc(~" Shared type definitions for the flow system.

 This module contains all types used across flow submodules.").

-type flow_state() :: {flow_state, binary(), gleam@dict:dict(binary(), binary()), list(binary()), list(flow_stack_frame()), gleam@option:option(parallel_state())}.

-type flow_stack_frame() :: {flow_stack_frame, binary(), binary(), gleam@dict:dict(binary(), binary())}.

-type parallel_state() :: {parallel_state, list(binary()), list(binary()), gleam@dict:dict(binary(), gleam@dict:dict(binary(), binary())), binary()}.

-type flow_instance() :: {flow_instance, binary(), binary(), integer(), integer(), flow_state(), gleam@dict:dict(binary(), binary()), gleam@option:option(binary()), gleam@option:option(integer()), integer(), integer()}.

-type wait_result() :: {text_input, binary()} | {bool_callback, binary(), boolean()} | {data_callback, binary()} | {photo_input, list(binary())} | {video_input, binary()} | {voice_input, binary()} | {audio_input, binary()} | {location_input, float(), float()} | {command_input, binary(), binary()} | pending.

-type flow_storage(BDER) :: {flow_storage, fun((flow_instance()) -> {ok, nil} | {error, BDER}), fun((binary()) -> {ok, gleam@option:option(flow_instance())} | {error, BDER}), fun((binary()) -> {ok, nil} | {error, BDER}), fun((integer(), integer()) -> {ok, list(flow_instance())} | {error, BDER})}.

-type step_config(BDES, BDET, BDEU, BDEV) :: {step_config, fun((telega@context:context(BDET, BDEU, BDEV), flow_instance()) -> {ok, {telega@context:context(BDET, BDEU, BDEV), flow_action(BDES), flow_instance()}} | {error, BDEU}), list(fun((telega@context:context(BDET, BDEU, BDEV), flow_instance(), fun(() -> {ok, {telega@context:context(BDET, BDEU, BDEV), flow_action(BDES), flow_instance()}} | {error, BDEU})) -> {ok, {telega@context:context(BDET, BDEU, BDEV), flow_action(BDES), flow_instance()}} | {error, BDEU})), gleam@option:option(fun((telega@context:context(BDET, BDEU, BDEV), flow_instance()) -> {ok, {telega@context:context(BDET, BDEU, BDEV), flow_instance()}} | {error, BDEU})), gleam@option:option(fun((telega@context:context(BDET, BDEU, BDEV), flow_instance()) -> {ok, {telega@context:context(BDET, BDEU, BDEV), flow_instance()}} | {error, BDEU}))}.

-type conditional_transition(BDEW) :: {conditional_transition, binary(), list({fun((flow_instance()) -> boolean()), BDEW}), BDEW}.

-type parallel_config(BDEX) :: {parallel_config, binary(), list(BDEX), BDEX}.

-type subflow_config(BDEY, BDEZ, BDFA, BDFB) :: {subflow_config, binary(), flow(gleam@dynamic:dynamic_(), BDEZ, BDFA, BDFB), BDEY, fun((flow_instance()) -> gleam@dict:dict(binary(), binary())), fun((gleam@dict:dict(binary(), binary()), flow_instance()) -> flow_instance())}.

-type flow_action(BDFC) :: {next, BDFC} | {next_string, binary()} | back | {complete, gleam@dict:dict(binary(), binary())} | cancel | wait | wait_callback | {wait_with_timeout, integer()} | {wait_callback_with_timeout, integer()} | {go_to, BDFC} | {jump, BDFC} | {exit, gleam@option:option(gleam@dict:dict(binary(), binary()))} | {return_from_subflow, gleam@dict:dict(binary(), binary())} | {start_parallel, list(BDFC), BDFC} | {complete_parallel_step, BDFC, gleam@dict:dict(binary(), binary())} | {enter_subflow, binary(), gleam@dict:dict(binary(), binary())}.

-type declared_target() :: {to_step, binary()} | to_complete | to_cancel.

-type declared_transition() :: {declared_transition, binary(), list(declared_target())}.

-type flow(BDFD, BDFE, BDFF, BDFG) :: {flow, binary(), gleam@dict:dict(binary(), step_config(BDFD, BDFE, BDFF, BDFG)), BDFD, fun((BDFD) -> binary()), fun((binary()) -> {ok, BDFD} | {error, nil}), flow_storage(BDFF), gleam@option:option(fun((telega@context:context(BDFE, BDFF, BDFG), flow_instance()) -> {ok, telega@context:context(BDFE, BDFF, BDFG)} | {error, BDFF})), gleam@option:option(fun((telega@context:context(BDFE, BDFF, BDFG), flow_instance(), gleam@option:option(BDFF)) -> {ok, telega@context:context(BDFE, BDFF, BDFG)} | {error, BDFF})), list(fun((telega@context:context(BDFE, BDFF, BDFG), flow_instance(), fun(() -> {ok, {telega@context:context(BDFE, BDFF, BDFG), flow_action(BDFD), flow_instance()}} | {error, BDFF})) -> {ok, {telega@context:context(BDFE, BDFF, BDFG), flow_action(BDFD), flow_instance()}} | {error, BDFF})), list(conditional_transition(BDFD)), list(parallel_config(BDFD)), list(subflow_config(BDFD, BDFE, BDFF, BDFG)), list(declared_transition()), gleam@option:option(fun((telega@context:context(BDFE, BDFF, BDFG), flow_instance()) -> {ok, {telega@context:context(BDFE, BDFF, BDFG), flow_instance()}} | {error, BDFF})), gleam@option:option(fun((telega@context:context(BDFE, BDFF, BDFG), flow_instance()) -> {ok, {telega@context:context(BDFE, BDFF, BDFG), flow_instance()}} | {error, BDFF})), gleam@option:option(fun((telega@context:context(BDFE, BDFF, BDFG), flow_instance()) -> {ok, telega@context:context(BDFE, BDFF, BDFG)} | {error, BDFF})), gleam@option:option(integer()), gleam@option:option(fun((telega@context:context(BDFE, BDFF, BDFG), flow_instance()) -> {ok, telega@context:context(BDFE, BDFF, BDFG)} | {error, BDFF}))}.

-type flow_trigger() :: {on_command, binary()} | {on_text, telega@router:pattern()} | {on_callback, telega@router:pattern()} | {on_filtered, telega@router:filter()} | on_photo | on_video | on_audio | on_voice | on_any_text.

-type inline_step() :: {inline_step, binary()}.

-type composed_step() :: {composed_flow_step, integer()} | composed_select_flow.

