-module(telega@flow@registry).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new_registry/0, register_with_data/4, register/3, register_callable/2, with_callback_filter/3, with_orphan_callback_handler/3, register_cancel_command_with/3, register_cancel_command/2, cancel_user_flows/3, cancel_user_flows_for/4, cancel_flow_instance/2, cancel_flow_instance_for/3, call_flow/4, refresh_flow/3, apply_to_router/2, to_handler/1]).
-export_type([flow_registry/3]).
-moduledoc(~" FlowRegistry and router integration.").

-opaque flow_registry(BMOR, BMOS, BMOT) :: {flow_registry, list({telega@flow@types:flow_trigger(), telega@flow@types:flow(gleam@dynamic:dynamic_(), BMOR, BMOS, BMOT), gleam@dict:dict(binary(), binary())}), gleam@dict:dict(binary(), telega@flow@types:flow(gleam@dynamic:dynamic_(), BMOR, BMOS, BMOT)), gleam@dict:dict(binary(), fun((binary()) -> boolean())), list({fun((binary()) -> boolean()), fun((telega@context:context(BMOR, BMOS, BMOT), binary()) -> {ok, telega@context:context(BMOR, BMOS, BMOT)} | {error, BMOS})}), list({binary(), fun((telega@context:context(BMOR, BMOS, BMOT), list(binary())) -> {ok, telega@context:context(BMOR, BMOS, BMOT)} | {error, BMOS})})}.

-spec new_registry() -> flow_registry(any(), any(), any()).
-doc(~" Create a new empty flow registry").
new_registry() ->
    {flow_registry, [], maps:new(), maps:new(), [], []}.

-spec unsafe_coerce(any()) -> any().
unsafe_coerce(Value) ->
    telega@internal@coerce:unsafe_coerce(Value).

-spec register_with_data(flow_registry(BMPO, BMPP, BMPQ), telega@flow@types:flow_trigger(), telega@flow@types:flow(any(), BMPO, BMPP, BMPQ), gleam@dict:dict(binary(), binary())) -> flow_registry(BMPO, BMPP, BMPQ).
-doc(~" Add a flow to the registry with a trigger and initial data").
register_with_data(Registry, Trigger, Flow, Initial_data) ->
    Coerced_flow = unsafe_coerce(Flow),
    {flow_registry, lists:append(erlang:element(2, Registry), [{Trigger, Coerced_flow, Initial_data}]), gleam@dict:insert(erlang:element(3, Registry), erlang:element(2, Flow), Coerced_flow), erlang:element(4, Registry), erlang:element(5, Registry), erlang:element(6, Registry)}.

-spec register(flow_registry(BMPA, BMPB, BMPC), telega@flow@types:flow_trigger(), telega@flow@types:flow(any(), BMPA, BMPB, BMPC)) -> flow_registry(BMPA, BMPB, BMPC).
-doc(~" Add a flow to the registry with a trigger").
register(Registry, Trigger, Flow) ->
    register_with_data(Registry, Trigger, Flow, maps:new()).

-spec register_callable(flow_registry(BMQE, BMQF, BMQG), telega@flow@types:flow(any(), BMQE, BMQF, BMQG)) -> flow_registry(BMQE, BMQF, BMQG).
-doc(~" Register a flow without a trigger (for calling from handlers)").
register_callable(Registry, Flow) ->
    Coerced_flow = unsafe_coerce(Flow),
    {flow_registry, erlang:element(2, Registry), gleam@dict:insert(erlang:element(3, Registry), erlang:element(2, Flow), Coerced_flow), erlang:element(4, Registry), erlang:element(5, Registry), erlang:element(6, Registry)}.

-spec with_callback_filter(flow_registry(BMQS, BMQT, BMQU), binary(), fun((binary()) -> boolean())) -> flow_registry(BMQS, BMQT, BMQU).
-doc(~" Restrict a registered flow's callback auto-resume to payloads accepted by
 `filter`. Auto-resume normally delivers a callback to the first waiting
 flow regardless of payload; with a filter, a press that belongs to another
 flow's keyboard skips this one and reaches its real target. Used by the
 dialog engine, whose payloads are self-identifying (`dlg:<dialog_id>:...`).").
with_callback_filter(Registry, Flow_name, Filter) ->
    {flow_registry, erlang:element(2, Registry), erlang:element(3, Registry), gleam@dict:insert(erlang:element(4, Registry), Flow_name, Filter), erlang:element(5, Registry), erlang:element(6, Registry)}.

-spec with_orphan_callback_handler(flow_registry(BMRB, BMRC, BMRD), fun((binary()) -> boolean()), fun((telega@context:context(BMRB, BMRC, BMRD), binary()) -> {ok, telega@context:context(BMRB, BMRC, BMRD)} | {error, BMRC})) -> flow_registry(BMRB, BMRC, BMRD).
-doc(~" Handle callback payloads that no waiting flow consumed. Handlers are
 tried in registration order; the first whose `matches` accepts the raw
 payload runs. Used by dialogs to answer presses on messages of already
 finished dialogs (otherwise the spinner hangs and the press is silently
 swallowed by the registry's catch-all route).").
with_orphan_callback_handler(Registry, Matches, Handler) ->
    {flow_registry, erlang:element(2, Registry), erlang:element(3, Registry), erlang:element(4, Registry), lists:append(erlang:element(5, Registry), [{Matches, Handler}]), erlang:element(6, Registry)}.

-spec register_cancel_command_with(flow_registry(BMSB, BMSC, BMSD), binary(), fun((telega@context:context(BMSB, BMSC, BMSD), list(binary())) -> {ok, telega@context:context(BMSB, BMSC, BMSD)} | {error, BMSC})) -> flow_registry(BMSB, BMSC, BMSD).
-doc(~" Register a cancel command with a custom callback").
register_cancel_command_with(Registry, Command, On_cancel) ->
    {flow_registry, erlang:element(2, Registry), erlang:element(3, Registry), erlang:element(4, Registry), erlang:element(5, Registry), lists:append(erlang:element(6, Registry), [{Command, On_cancel}])}.

-spec register_cancel_command(flow_registry(BMRS, BMRT, BMRU), binary()) -> flow_registry(BMRS, BMRT, BMRU).
-doc(~" Register a cancel command that cancels all active flows for the user").
register_cancel_command(Registry, Command) ->
    register_cancel_command_with(Registry, Command, fun(Ctx, _) ->
        {ok, Ctx}
    end).

-spec cancel_user_flows(flow_registry(any(), BMSU, any()), integer(), integer()) -> {ok, list(binary())} | {error, BMSU}.
-doc(~" Cancel all flows for a user in a chat, **without** running their
 `on_flow_exit` hooks — those take a `Context` this variant has none of.

 Use it from admin tooling, cron jobs and shutdown paths. From a handler
 prefer `cancel_user_flows_for`, which does run the hooks.").
cancel_user_flows(Registry, User_id, Chat_id) ->
    Flows = maps:values(erlang:element(3, Registry)),
    gleam@list:try_fold(Flows, [], fun(Acc, Flow) ->
        Flow_id = telega@flow@storage:generate_id(User_id, Chat_id, erlang:element(2, Flow)),
        case (erlang:element(3, erlang:element(7, Flow)))(Flow_id) of
            {ok, {some, _}} ->
                case (erlang:element(4, erlang:element(7, Flow)))(Flow_id) of
                    {ok, _} ->
                        {ok, [Flow_id | Acc]};

                    {error, Err} ->
                        {error, Err}
                end;

            {ok, none} ->
                {ok, Acc};

            {error, Err@1} ->
                {error, Err@1}
        end
    end).

-spec cancel_user_flows_for(flow_registry(BMTC, BMTD, BMTE), telega@context:context(BMTC, BMTD, BMTE), integer(), integer()) -> {ok, {telega@context:context(BMTC, BMTD, BMTE), list(binary())}} | {error, BMTD}.
-doc(~" Cancel every flow the context's user has running in this chat, running
 each flow's `on_flow_exit` hook — this is what `/cancel` uses, and what a
 dialog relies on to take its live keyboard down.

 Returns the cancelled instance ids. A hook that fails is reported through
 the flow's own error handling; the instance is deleted either way.").
cancel_user_flows_for(Registry, Ctx, User_id, Chat_id) ->
    Flows = maps:values(erlang:element(3, Registry)),
    gleam@list:try_fold(Flows, {Ctx, []}, fun(Acc, Flow) ->
        {Ctx@1, Cancelled} = Acc,
        Flow_id = telega@flow@storage:generate_id(User_id, Chat_id, erlang:element(2, Flow)),
        case (erlang:element(3, erlang:element(7, Flow)))(Flow_id) of
            {ok, {some, Inst}} ->
                case telega@flow@engine:finish_instance(Flow, Ctx@1, Inst) of
                    {ok, Ctx@2} ->
                        {ok, {Ctx@2, [Flow_id | Cancelled]}};

                    {error, _} ->
                        {ok, {Ctx@1, [Flow_id | Cancelled]}}
                end;

            {ok, none} ->
                {ok, Acc};

            {error, Err} ->
                {error, Err}
        end
    end).

-spec cancel_flow_instance(flow_registry(any(), BMTS, any()), binary()) -> {ok, boolean()} | {error, BMTS}.
-doc(~" Cancel a specific flow instance by ID, **without** running its
 `on_flow_exit` hook. See `cancel_flow_instance_for` for the hook-running
 variant.").
cancel_flow_instance(Registry, Flow_id) ->
    Flows = maps:values(erlang:element(3, Registry)),
    Found = gleam@list:fold(Flows, false, fun(Acc, Flow) ->
        case Acc of
            true ->
                true;

            false ->
                case (erlang:element(3, erlang:element(7, Flow)))(Flow_id) of
                    {ok, {some, _}} ->
                        _ = (erlang:element(4, erlang:element(7, Flow)))(Flow_id),
                        true;

                    _ ->
                        false
                end
        end
    end),
    {ok, Found}.

-spec cancel_flow_instance_for(flow_registry(BMTZ, BMUA, BMUB), telega@context:context(BMTZ, BMUA, BMUB), binary()) -> {ok, {telega@context:context(BMTZ, BMUA, BMUB), boolean()}} | {error, BMUA}.
-doc(~" Cancel a specific flow instance by ID, running its `on_flow_exit` hook.").
cancel_flow_instance_for(Registry, Ctx, Flow_id) ->
    Flows = maps:values(erlang:element(3, Registry)),
    {ok, gleam@list:fold(Flows, {Ctx, false}, fun(Acc, Flow) ->
        case Acc of
            {_, true} ->
                Acc;

            {Ctx@1, false} ->
                case (erlang:element(3, erlang:element(7, Flow)))(Flow_id) of
                    {ok, {some, Inst}} ->
                        case telega@flow@engine:finish_instance(Flow, Ctx@1, Inst) of
                            {ok, Ctx@2} ->
                                {Ctx@2, true};

                            {error, _} ->
                                {Ctx@1, true}
                        end;

                    _ ->
                        Acc
                end
        end
    end)}.

-spec start(telega@flow@types:flow(any(), BMWU, BMWV, BMWW), gleam@dict:dict(binary(), binary()), telega@context:context(BMWU, BMWV, BMWW)) -> {ok, telega@context:context(BMWU, BMWV, BMWW)} | {error, BMWV}.
start(Flow, Initial_data, Ctx) ->
    {From_id, Chat_id} = telega@flow@engine:extract_ids_from_context(Ctx),
    telega@flow@engine:start_or_resume(Flow, Ctx, From_id, Chat_id, Initial_data).

-spec call_flow(telega@context:context(BMUN, BMUO, BMUP), flow_registry(BMUN, BMUO, BMUP), binary(), gleam@dict:dict(binary(), binary())) -> {ok, telega@context:context(BMUN, BMUO, BMUP)} | {error, BMUO}.
-doc(~" Call a registered flow from any handler").
call_flow(Ctx, Registry, Flow_name, Initial_data) ->
    case gleam_stdlib:map_get(erlang:element(3, Registry), Flow_name) of
        {ok, Found_flow} ->
            start(Found_flow, Initial_data, Ctx);

        {error, _} ->
            {ok, Ctx}
    end.

-spec refresh_flow(telega@context:context(BMVD, BMVE, BMVF), flow_registry(BMVD, BMVE, BMVF), binary()) -> {ok, {telega@context:context(BMVD, BMVE, BMVF), boolean()}} | {error, BMVE}.
-doc(~" Re-execute the current step of a user's running flow — the render side of
 a flow, without advancing it.

 Unlike `call_flow` this never *starts* anything: a user with no running
 instance of `name` is left alone and `False` comes back. Pair it with
 `telega.background_context` to refresh what a user is looking at from a
 job that finished elsewhere.").
refresh_flow(Ctx, Registry, Flow_name) ->
    {User_id, Chat_id} = telega@flow@engine:extract_ids_from_context(Ctx),
    case gleam_stdlib:map_get(erlang:element(3, Registry), Flow_name) of
        {error, nil} ->
            {ok, {Ctx, false}};

        {ok, Flow} ->
            Flow_id = telega@flow@storage:generate_id(User_id, Chat_id, erlang:element(2, Flow)),
            case (erlang:element(3, erlang:element(7, Flow)))(Flow_id) of
                {ok, {some, Inst}} ->
                    gleam@result:map(telega@flow@engine:resume_with_instance(Flow, Ctx, Inst, none), fun(Ctx@1) ->
                        {Ctx@1, true}
                    end);

                _ ->
                    {ok, {Ctx, false}}
            end
    end.

-spec accepts_message(telega@flow@types:flow(gleam@dynamic:dynamic_(), any(), any(), any()), telega@flow@types:flow_instance()) -> boolean().
-doc(~" A step that asked for a button press is not satisfied by a message.").
accepts_message(_, Inst) ->
    case erlang:element(8, Inst) of
        {some, Token} ->
            telega@flow@engine:wait_token_accepts_message(Token);

        none ->
            false
    end.

-spec waiting_instances(flow_registry(BMZH, BMZI, BMZJ), telega@context:context(BMZH, BMZI, BMZJ)) -> list({telega@flow@types:flow(gleam@dynamic:dynamic_(), BMZH, BMZI, BMZJ), telega@flow@types:flow_instance()}).
-doc(~" Every waiting instance this user has, newest first.

 `dict.values` yields hash order, which would make the winner between two
 waiting flows depend on their names. Ordering by `updated_at` instead means
 the flow the user interacted with last gets the update, with the flow name
 as a deterministic tie-break.").
waiting_instances(Registry, Ctx) ->
    {User_id, Chat_id} = telega@flow@engine:extract_ids_from_context(Ctx),
    _pipe = erlang:element(3, Registry),
    _pipe@1 = maps:to_list(_pipe),
    _pipe@2 = gleam@list:sort(_pipe@1, fun(A, B) ->
        gleam@string:compare(erlang:element(1, A), erlang:element(1, B))
    end),
    _pipe@3 = gleam@list:filter_map(_pipe@2, fun(Entry) ->
        Flow = erlang:element(2, Entry),
        Flow_id = telega@flow@storage:generate_id(User_id, Chat_id, erlang:element(2, Flow)),
        case (erlang:element(3, erlang:element(7, Flow)))(Flow_id) of
            {ok, {some, Inst}} when erlang:element(8, Inst) =/= none ->
                {ok, {Flow, Inst}};

            _ ->
                {error, nil}
        end
    end),
    gleam@list:sort(_pipe@3, fun(A, B) ->
        gleam@int:compare(erlang:element(11, erlang:element(2, B)), erlang:element(11, erlang:element(2, A)))
    end).

-spec run_timeout_and_cleanup(telega@flow@types:flow(gleam@dynamic:dynamic_(), BMYS, BMYT, BMYU), telega@context:context(BMYS, BMYT, BMYU), telega@flow@types:flow_instance()) -> {boolean(), {ok, telega@context:context(BMYS, BMYT, BMYU)} | {error, BMYT}}.
-doc(~" Check if instance is expired, run timeout/exit hooks if so, delete and return True.
 Returns False if not expired.").
run_timeout_and_cleanup(Flow, Ctx, Inst) ->
    case telega@flow@instance:is_expired(Inst, erlang:element(18, Flow)) of
        true ->
            telega@flow@engine:emit_flow_event([~"telega", ~"flow", ~"timeout"], Inst, [{~"count", 1}]),
            Ctx_result = case erlang:element(19, Flow) of
                {some, Timeout_fn} ->
                    case Timeout_fn(Ctx, Inst) of
                        {ok, New_ctx} ->
                            case erlang:element(17, Flow) of
                                {some, Exit_fn} ->
                                    Exit_fn(New_ctx, Inst);

                                none ->
                                    {ok, New_ctx}
                            end;

                        {error, Err} ->
                            {error, Err}
                    end;

                none ->
                    case erlang:element(17, Flow) of
                        {some, Exit_fn@1} ->
                            Exit_fn@1(Ctx, Inst);

                        none ->
                            {ok, Ctx}
                    end
            end,
            _ = (erlang:element(4, erlang:element(7, Flow)))(erlang:element(2, Inst)),
            {true, Ctx_result};

        false ->
            {false, {ok, Ctx}}
    end.

-spec do_resume_waiting(list({telega@flow@types:flow(gleam@dynamic:dynamic_(), BNAP, BNAQ, BNAR), telega@flow@types:flow_instance()}), telega@context:context(BNAP, BNAQ, BNAR), fun((telega@flow@types:flow(gleam@dynamic:dynamic_(), BNAP, BNAQ, BNAR), telega@flow@types:flow_instance()) -> boolean()), fun(() -> gleam@dict:dict(binary(), binary()))) -> gleam@option:option({ok, telega@context:context(BNAP, BNAQ, BNAR)} | {error, BNAQ}).
do_resume_waiting(Candidates, Ctx, Accepts, Data) ->
    case Candidates of
        [] ->
            none;

        [{Flow, Inst} | Rest] ->
            case Accepts(Flow, Inst) of
                false ->
                    do_resume_waiting(Rest, Ctx, Accepts, Data);

                true ->
                    case run_timeout_and_cleanup(Flow, Ctx, Inst) of
                        {true, {ok, Ctx@1}} ->
                            do_resume_waiting(Rest, Ctx@1, Accepts, Data);

                        {true, {error, Err}} ->
                            {some, {error, Err}};

                        {false, _} ->
                            {some, telega@flow@engine:resume_with_instance(Flow, Ctx, Inst, {some, Data()})}
                    end
            end
    end.

-spec resume_waiting(flow_registry(BMZV, BMZW, BMZX), telega@context:context(BMZV, BMZW, BMZX), fun((telega@flow@types:flow(gleam@dynamic:dynamic_(), BMZV, BMZW, BMZX), telega@flow@types:flow_instance()) -> boolean()), fun(() -> gleam@dict:dict(binary(), binary()))) -> {ok, telega@context:context(BMZV, BMZW, BMZX)} | {error, BMZW}.
-doc(~" Hand the incoming update to the first waiting flow that accepts it.

 A flow whose wait has already expired is cleaned up and skipped rather than
 swallowing the update, so a second waiting flow still gets its turn.").
resume_waiting(Registry, Ctx, Accepts, Data) ->
    case do_resume_waiting(waiting_instances(Registry, Ctx), Ctx, Accepts, Data) of
        {some, Result} ->
            Result;

        none ->
            {ok, Ctx}
    end.

-spec auto_resume_command_handler(flow_registry(BNFO, BNFP, BNFQ)) -> fun((telega@context:context(BNFO, BNFP, BNFQ), telega@update:update()) -> {ok, telega@context:context(BNFO, BNFP, BNFQ)} | {error, BNFP}).
auto_resume_command_handler(Registry) ->
    fun(Ctx, Upd) ->
        case Upd of
            {command_update, _, _, Command, _, _} ->
                Payload = gleam@option:unwrap(erlang:element(4, Command), ~""),
                resume_waiting(Registry, Ctx, fun accepts_message/2, fun() ->
                    maps:from_list([{~"__wait_result", <<<<<<"command:"/utf8, (erlang:element(3, Command))/binary>>/binary, ":"/utf8>>/binary, Payload/binary>>}, {~"command", erlang:element(3, Command)}, {~"command_payload", Payload}])
                end);

            _ ->
                {ok, Ctx}
        end
    end.

-spec auto_resume_location_handler(flow_registry(BNFA, BNFB, BNFC)) -> fun((telega@context:context(BNFA, BNFB, BNFC), telega@update:update()) -> {ok, telega@context:context(BNFA, BNFB, BNFC)} | {error, BNFB}).
auto_resume_location_handler(Registry) ->
    fun(Ctx, Upd) ->
        case Upd of
            {message_update, _, _, Message, _} ->
                case erlang:element(62, Message) of
                    {some, Location} ->
                        Lat_str = gleam_stdlib:float_to_string(erlang:element(2, Location)),
                        Lng_str = gleam_stdlib:float_to_string(erlang:element(3, Location)),
                        resume_waiting(Registry, Ctx, fun accepts_message/2, fun() ->
                            maps:from_list([{~"__wait_result", <<<<<<"location:"/utf8, Lat_str/binary>>/binary, ","/utf8>>/binary, Lng_str/binary>>}, {~"__location_lat", Lat_str}, {~"__location_lng", Lng_str}])
                        end);

                    none ->
                        {ok, Ctx}
                end;

            _ ->
                {ok, Ctx}
        end
    end.

-spec auto_resume_audio_handler(flow_registry(BNEM, BNEN, BNEO)) -> fun((telega@context:context(BNEM, BNEN, BNEO), telega@model@types:audio()) -> {ok, telega@context:context(BNEM, BNEN, BNEO)} | {error, BNEN}).
auto_resume_audio_handler(Registry) ->
    fun(Ctx, Audio) ->
        resume_waiting(Registry, Ctx, fun accepts_message/2, fun() ->
            maps:from_list([{~"__wait_result", <<"audio:"/utf8, (erlang:element(2, Audio))/binary>>}, {~"__audio_file_id", erlang:element(2, Audio)}])
        end)
    end.

-spec auto_resume_voice_handler(flow_registry(BNDY, BNDZ, BNEA)) -> fun((telega@context:context(BNDY, BNDZ, BNEA), telega@model@types:voice()) -> {ok, telega@context:context(BNDY, BNDZ, BNEA)} | {error, BNDZ}).
auto_resume_voice_handler(Registry) ->
    fun(Ctx, Voice) ->
        resume_waiting(Registry, Ctx, fun accepts_message/2, fun() ->
            maps:from_list([{~"__wait_result", <<"voice:"/utf8, (erlang:element(2, Voice))/binary>>}, {~"__voice_file_id", erlang:element(2, Voice)}])
        end)
    end.

-spec auto_resume_video_handler(flow_registry(BNDK, BNDL, BNDM)) -> fun((telega@context:context(BNDK, BNDL, BNDM), telega@model@types:video()) -> {ok, telega@context:context(BNDK, BNDL, BNDM)} | {error, BNDL}).
auto_resume_video_handler(Registry) ->
    fun(Ctx, Video) ->
        resume_waiting(Registry, Ctx, fun accepts_message/2, fun() ->
            maps:from_list([{~"__wait_result", <<"video:"/utf8, (erlang:element(2, Video))/binary>>}, {~"__video_file_id", erlang:element(2, Video)}])
        end)
    end.

-spec auto_resume_photo_handler(flow_registry(BNCV, BNCW, BNCX)) -> fun((telega@context:context(BNCV, BNCW, BNCX), list(telega@model@types:photo_size())) -> {ok, telega@context:context(BNCV, BNCW, BNCX)} | {error, BNCW}).
auto_resume_photo_handler(Registry) ->
    fun(Ctx, Photos) ->
        File_ids_str = begin
            _pipe = Photos,
            _pipe@1 = gleam@list:map(_pipe, fun(P) ->
                erlang:element(2, P)
            end),
            gleam@string:join(_pipe@1, ~",")
        end,
        resume_waiting(Registry, Ctx, fun accepts_message/2, fun() ->
            maps:from_list([{~"__wait_result", <<"photo:"/utf8, File_ids_str/binary>>}, {~"__photo_file_ids", File_ids_str}])
        end)
    end.

-spec auto_resume_callback_handler(flow_registry(BNCH, BNCI, BNCJ)) -> fun((telega@context:context(BNCH, BNCI, BNCJ), binary(), binary()) -> {ok, telega@context:context(BNCH, BNCI, BNCJ)} | {error, BNCI}).
auto_resume_callback_handler(Registry) ->
    fun(Ctx, _, Data) ->
        Accepts = fun(Flow, _) ->
            case gleam_stdlib:map_get(erlang:element(4, Registry), erlang:element(2, Flow)) of
                {ok, Filter} ->
                    Filter(Data);

                {error, _} ->
                    true
            end
        end,
        Resumed = do_resume_waiting(waiting_instances(Registry, Ctx), Ctx, Accepts, fun() ->
            maps:from_list([{~"callback_data", Data}, {~"__wait_result", telega@flow@instance:encode_callback_wait_result(Data)}])
        end),
        Result = case Resumed of
            {some, Res} ->
                Res;

            none ->
                case gleam@list:find(erlang:element(5, Registry), fun(Entry) ->
                    (erlang:element(1, Entry))(Data)
                end) of
                    {ok, {_, Handler}} ->
                        Handler(Ctx, Data);

                    {error, _} ->
                        {ok, Ctx}
                end
        end,
        telega@reply:answer_callback_once(Ctx),
        Result
    end.

-spec auto_resume_handler(flow_registry(BNBT, BNBU, BNBV)) -> fun((telega@context:context(BNBT, BNBU, BNBV), binary()) -> {ok, telega@context:context(BNBT, BNBU, BNBV)} | {error, BNBU}).
auto_resume_handler(Registry) ->
    fun(Ctx, Text) ->
        resume_waiting(Registry, Ctx, fun accepts_message/2, fun() ->
            maps:from_list([{~"user_input", Text}, {~"__wait_result", telega@flow@instance:encode_text_wait_result(Text)}])
        end)
    end.

-spec to_handler_with_data(telega@flow@types:flow(any(), BMXM, BMXN, BMXO), gleam@dict:dict(binary(), binary())) -> fun((telega@context:context(BMXM, BMXN, BMXO), telega@update:command()) -> {ok, telega@context:context(BMXM, BMXN, BMXO)} | {error, BMXN}).
to_handler_with_data(Flow, Initial_data) ->
    fun(Ctx, _) ->
        start(Flow, Initial_data, Ctx)
    end.

-spec add_flow_route(telega@router:router(BMYD, BMYE, BMYF), telega@flow@types:flow_trigger(), telega@flow@types:flow(gleam@dynamic:dynamic_(), BMYD, BMYE, BMYF), gleam@dict:dict(binary(), binary())) -> telega@router:router(BMYD, BMYE, BMYF).
add_flow_route(Router, Trigger, Flow, Initial_data) ->
    case Trigger of
        {on_command, Command} ->
            telega@router:on_command(Router, Command, to_handler_with_data(Flow, Initial_data));

        {on_text, Pattern} ->
            telega@router:on_text(Router, Pattern, fun(Ctx, _) ->
                start(Flow, Initial_data, Ctx)
            end);

        {on_callback, Pattern@1} ->
            telega@router:on_callback(Router, Pattern@1, fun(Ctx, _, _) ->
                start(Flow, Initial_data, Ctx)
            end);

        {on_filtered, Filter} ->
            telega@router:on_filtered(Router, Filter, fun(Ctx, _) ->
                start(Flow, Initial_data, Ctx)
            end);

        on_photo ->
            telega@router:on_photo(Router, fun(Ctx, _) ->
                start(Flow, Initial_data, Ctx)
            end);

        on_video ->
            telega@router:on_video(Router, fun(Ctx, _) ->
                start(Flow, Initial_data, Ctx)
            end);

        on_audio ->
            telega@router:on_audio(Router, fun(Ctx, _) ->
                start(Flow, Initial_data, Ctx)
            end);

        on_voice ->
            telega@router:on_voice(Router, fun(Ctx, _) ->
                start(Flow, Initial_data, Ctx)
            end);

        on_any_text ->
            telega@router:on_any_text(Router, fun(Ctx, _) ->
                start(Flow, Initial_data, Ctx)
            end)
    end.

-spec apply_to_router(telega@router:router(BMVR, BMVS, BMVT), flow_registry(BMVR, BMVS, BMVT)) -> telega@router:router(BMVR, BMVS, BMVT).
-doc(~" Apply all registered flows to a router.

 Besides each flow's own trigger route this installs the auto-resume
 catch-alls: any text, any callback payload, and photo, video, voice, audio,
 location and command updates. Two things follow, and both matter for a bot
 that has routes of its own — apply the registry LAST, after those routes.

   * **Patterns are ranked, so the catch-alls lose.** `on_text(Prefix(\"x\"))`
     and `on_callback(Prefix(\"x:\"))` are more specific than the `Prefix(\"\")`
     the registry adds, and the router picks the most specific match — the
     bot's route still runs.
   * **Typed input routes are TAKEN OVER.** A photo, video, voice, audio,
     location or plain command carries no pattern to rank, so the registry's
     handler wins over one the bot registered for the same input type, and
     when no flow is waiting the update is dropped rather than passed on.
     A bot that needs its own `on_photo` alongside flows should start those
     flows from a command or callback trigger and handle the media itself.

 Commands registered with `on_command` are exempt: they dispatch by exact
 name, so only an UNREGISTERED command reaches the flow's command resume.").
apply_to_router(Router, Registry) ->
    Router_with_flows = gleam@list:fold(erlang:element(2, Registry), Router, fun(Router@1, Flow_entry) ->
        {Trigger, Flow, Initial_data} = Flow_entry,
        add_flow_route(Router@1, Trigger, Flow, Initial_data)
    end),
    Router_with_cancel = gleam@list:fold(erlang:element(6, Registry), Router_with_flows, fun(R, Cancel_entry) ->
        {Command, On_cancel} = Cancel_entry,
        telega@router:on_command(R, Command, fun(Ctx, _) ->
            case cancel_user_flows_for(Registry, Ctx, erlang:element(2, erlang:element(3, Ctx)), erlang:element(3, erlang:element(3, Ctx))) of
                {ok, {Ctx@1, Cancelled}} ->
                    On_cancel(Ctx@1, Cancelled);

                {error, _} ->
                    {ok, Ctx}
            end
        end)
    end),
    case maps:size(erlang:element(3, Registry)) of
        0 ->
            Router_with_cancel;

        _ ->
            _pipe = Router_with_cancel,
            _pipe@1 = telega@router:on_any_text(_pipe, auto_resume_handler(Registry)),
            _pipe@2 = telega@router:on_callback(_pipe@1, {prefix, ~""}, auto_resume_callback_handler(Registry)),
            _pipe@3 = telega@router:on_photo(_pipe@2, auto_resume_photo_handler(Registry)),
            _pipe@4 = telega@router:on_video(_pipe@3, auto_resume_video_handler(Registry)),
            _pipe@5 = telega@router:on_voice(_pipe@4, auto_resume_voice_handler(Registry)),
            _pipe@6 = telega@router:on_audio(_pipe@5, auto_resume_audio_handler(Registry)),
            _pipe@7 = telega@router:on_filtered(_pipe@6, telega@router:filter(~"has_location", fun(Upd) ->
                case Upd of
                    {message_update, _, _, Message, _} ->
                        gleam@option:is_some(erlang:element(62, Message));

                    _ ->
                        false
                end
            end), auto_resume_location_handler(Registry)),
            telega@router:on_filtered(_pipe@7, telega@router:filter(~"is_command", fun(Upd) ->
                case Upd of
                    {command_update, _, _, _, _, _} ->
                        true;

                    _ ->
                        false
                end
            end), auto_resume_command_handler(Registry))
    end.

-spec to_handler(telega@flow@types:flow(any(), BMWE, BMWF, BMWG)) -> fun((telega@context:context(BMWE, BMWF, BMWG), telega@update:command()) -> {ok, telega@context:context(BMWE, BMWF, BMWG)} | {error, BMWF}).
-doc(~" Create a router handler that starts a flow").
to_handler(Flow) ->
    fun(Ctx, _) ->
        start(Flow, maps:new(), Ctx)
    end.

