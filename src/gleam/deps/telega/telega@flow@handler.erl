-module(telega@flow@handler).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([text_step/3, text_step_with/3, message_step/2, message_step_with/2, create_text_handler/1]).
-moduledoc(~" Built-in step handlers and the text resume handler.").

-spec text_step(binary(), binary(), BTBF) -> fun((telega@context:context(BTBG, BTBH, BTBI), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BTBG, BTBH, BTBI), telega@flow@types:flow_action(BTBF), telega@flow@types:flow_instance()}} | {error, BTBH}).
-doc(~" Create a text input step").
text_step(Prompt, Data_key, Next_step) ->
    fun(Ctx, Instance_val) ->
        case telega@flow@instance:get_wait_result(Instance_val) of
            {text_input, Value} ->
                Instance_val@1 = telega@flow@instance:store_data(Instance_val, Data_key, Value),
                {ok, {Ctx, {next, Next_step}, Instance_val@1}};

            pending ->
                case telega@reply:with_text(Ctx, Prompt) of
                    {ok, _} ->
                        {ok, {Ctx, wait, Instance_val}};

                    {error, _} ->
                        {ok, {Ctx, cancel, Instance_val}}
                end;

            _ ->
                case telega@reply:with_text(Ctx, Prompt) of
                    {ok, _} ->
                        {ok, {Ctx, wait, Instance_val}};

                    {error, _} ->
                        {ok, {Ctx, cancel, Instance_val}}
                end
        end
    end.

-spec text_step_with(fun((telega@context:context(BTBN, BTBO, BTBP), telega@flow@types:flow_instance()) -> binary()), binary(), BTBT) -> fun((telega@context:context(BTBN, BTBO, BTBP), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BTBN, BTBO, BTBP), telega@flow@types:flow_action(BTBT), telega@flow@types:flow_instance()}} | {error, BTBO}).
-doc(~" Like `text_step`, but the prompt is computed per update from the `Context`
 and the flow instance instead of being fixed when the flow is built.

 Use this when the prompt depends on something only known at update time —
 most commonly the active locale for internationalization. `text_step` bakes
 its prompt in at flow-construction time (startup), which is too early to know
 the user's language; `text_step_with` resolves it on every prompt instead.

 ```gleam
 builder.add_step(
   Date,
   handler.text_step_with(
     fn(ctx, _instance) { i18n.t(ctx, \"book.ask_date\", []) },
     \"booking_date\",
     Time,
   ),
 )
 ```").
text_step_with(Prompt, Data_key, Next_step) ->
    fun(Ctx, Instance_val) ->
        case telega@flow@instance:get_wait_result(Instance_val) of
            {text_input, Value} ->
                Instance_val@1 = telega@flow@instance:store_data(Instance_val, Data_key, Value),
                {ok, {Ctx, {next, Next_step}, Instance_val@1}};

            _ ->
                case telega@reply:with_text(Ctx, Prompt(Ctx, Instance_val)) of
                    {ok, _} ->
                        {ok, {Ctx, wait, Instance_val}};

                    {error, _} ->
                        {ok, {Ctx, cancel, Instance_val}}
                end
        end
    end.

-spec message_step(fun((telega@flow@types:flow_instance()) -> binary()), gleam@option:option(BTBY)) -> fun((telega@context:context(BTCA, BTCB, BTCC), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BTCA, BTCB, BTCC), telega@flow@types:flow_action(BTBY), telega@flow@types:flow_instance()}} | {error, BTCB}).
-doc(~" Create a message display step").
message_step(Message_fn, Next_step) ->
    fun(Ctx, Instance_val) ->
        Message = Message_fn(Instance_val),
        case telega@reply:with_text(Ctx, Message) of
            {ok, _} ->
                case Next_step of
                    {some, Step} ->
                        {ok, {Ctx, {next, Step}, Instance_val}};

                    none ->
                        {ok, {Ctx, {complete, erlang:element(3, erlang:element(6, Instance_val))}, Instance_val}}
                end;

            {error, _} ->
                {ok, {Ctx, cancel, Instance_val}}
        end
    end.

-spec message_step_with(fun((telega@context:context(BTCH, BTCI, BTCJ), telega@flow@types:flow_instance()) -> binary()), gleam@option:option(BTCN)) -> fun((telega@context:context(BTCH, BTCI, BTCJ), telega@flow@types:flow_instance()) -> {ok, {telega@context:context(BTCH, BTCI, BTCJ), telega@flow@types:flow_action(BTCN), telega@flow@types:flow_instance()}} | {error, BTCI}).
-doc(~" Like `message_step`, but the message is computed from the `Context` (in
 addition to the flow instance), enabling localization.

 ```gleam
 builder.add_step(
   Welcome,
   handler.message_step_with(
     fn(ctx, _instance) { i18n.t(ctx, \"book.welcome\", []) },
     option.Some(Date),
   ),
 )
 ```").
message_step_with(Message_fn, Next_step) ->
    fun(Ctx, Instance_val) ->
        Message = Message_fn(Ctx, Instance_val),
        case telega@reply:with_text(Ctx, Message) of
            {ok, _} ->
                case Next_step of
                    {some, Step} ->
                        {ok, {Ctx, {next, Step}, Instance_val}};

                    none ->
                        {ok, {Ctx, {complete, erlang:element(3, erlang:element(6, Instance_val))}, Instance_val}}
                end;

            {error, _} ->
                {ok, {Ctx, cancel, Instance_val}}
        end
    end.

-spec create_text_handler(telega@flow@types:flow(any(), BTCU, BTCV, BTCW)) -> fun((telega@context:context(BTCU, BTCV, BTCW), telega@update:update()) -> {ok, telega@context:context(BTCU, BTCV, BTCW)} | {error, BTCV}).
-doc(~" Create a text handler for resuming flows").
create_text_handler(Flow) ->
    fun(Ctx, Upd) ->
        case Upd of
            {text_update, From_id, Chat_id, Text, _, _} ->
                Waiting = begin
                    _pipe = (erlang:element(5, erlang:element(7, Flow)))(From_id, Chat_id),
                    _pipe@1 = gleam@result:unwrap(_pipe, []),
                    gleam@list:find(_pipe@1, fun(Inst) ->
                        (erlang:element(3, Inst) =:= erlang:element(2, Flow)) andalso (erlang:element(8, Inst) /= none)
                    end)
                end,
                case Waiting of
                    {ok, Inst} ->
                        Data = maps:from_list([{~"user_input", Text}]),
                        telega@flow@engine:resume_with_token(Flow, Ctx, gleam@option:unwrap(erlang:element(8, Inst), ~""), {some, Data});

                    {error, nil} ->
                        {ok, Ctx}
                end;

            _ ->
                {ok, Ctx}
        end
    end.

