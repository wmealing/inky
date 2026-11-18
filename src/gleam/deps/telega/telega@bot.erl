-module(telega@bot).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([default_session_key/1, default_chat_settings/0, proceed/0, start/12, cancel_conversation_for/2, cancel_conversation_in/1, drain/2, health/2, is_draining/1, start_chat_instance/1, next_session/2, chat_session_key/1, user_session_key/1, get_session/2, handle_update_within/3, handle_update/2, replay_update/2, dispatch_update/3, dispatch_update_with_envelope/4, in_flow_step/3, current_flow_step/1, wait_handler/4]).
-export_type([bot/3, instance_watch/0, chat_instance_args/3, chat_settings/0, session_load_error/0, session_persistence/0, pre_context/1, pre_router_result/0, bot_message/0, bot_health/0, chat_instance_message/3, continuation/3, pending_wait/3, chat_instance/3, media_group_buffer/0, session_settings/2, callback_query_filter/0, hears/0, handler/3]).
-moduledoc(~" Core bot actor and chat instance management.

 This module implements the actor-based architecture for handling Telegram updates.
 It contains the `Bot` actor (the central dispatcher) and `ChatInstance` actors
 (one per unique `{chat_id}:{from_id}` combination).

 ## Supervision tree

 Both the `Bot` actor and `ChatInstance` actors run inside a supervision tree
 created by `telega.start()` or `telega.start()`:

 ```text
 TelegaRootSupervisor (static_supervisor, OneForOne)
 ├── ChatInstances (factory_supervisor, Transient children)
 │   ├── ChatInstance {chat1:user1}
 │   ├── ChatInstance {chat2:user2}
 │   └── ...
 ├── Bot actor (worker, Permanent)
 └── Polling worker (worker, Permanent) — only for polling mode
 ```

 - The `Bot` actor is a `Permanent` worker — it always restarts on crash.
 - `ChatInstance` actors are `Transient` — they restart only on abnormal exit,
   not on normal shutdown. On restart a `ChatInstance` re-registers itself in
   the ETS registry, overwriting the stale subject.
 - The `Bot` creates new `ChatInstance` actors via `factory_supervisor.start_child`,
   which ensures they are supervised from the moment they start.

 ## Chat instance lifetime

 A `ChatInstance` is started on the first update of a `{chat_id}:{from_id}`
 pair and is evicted after half an hour of silence (`ChatSettings.idle_timeout`,
 set with `telega.with_chat_idle_timeout` and lifted with
 `telega.without_chat_idle_timeout`): an instance that has received nothing
 for that long asks the `Bot` actor to evict it. The bot — the only process
 that dispatches updates — deregisters the key first and only then tells the
 instance to stop, so an update can never be delivered to an instance on its
 way out. The next update simply starts a fresh instance that re-reads the
 session from storage; only an in-memory conversation continuation is lost.

 Long before that, an instance that has been quiet for `hibernate_after`
 compacts itself: one full garbage collection shrinks its heap back to
 roughly what a freshly started instance uses, so the memory a burst of
 traffic left behind is not held for the rest of the idle window.

 ## Handler pattern

 All handlers follow this signature:

 ```gleam
 fn handler(ctx: Context(session, error, dependencies), data: Type) -> Result(Context(session, error, dependencies), error)
 ```

 Always return the updated context — it carries the (potentially modified) session.

 ## Conversation API

 The `wait_handler` function and the `Handler` type enable multi-message
 conversations: the chat instance suspends its main handler and waits for a
 specific update type. See `telega.wait_text`, `telega.wait_command`, etc.").

-opaque bot(ACVL, ACVM, ACVN) :: {bot, gleam@erlang@process:subject(bot_message()), telega@internal@config:config(), telega@model@types:user(), fun((telega@context:context(ACVL, ACVM, ACVN), ACVM) -> {ok, nil} | {error, ACVM}), session_settings(ACVL, ACVM), ACVN, fun((telega@context:context(ACVL, ACVM, ACVN), telega@update:update()) -> {ok, telega@context:context(ACVL, ACVM, ACVN)} | {error, ACVM}), list(fun((pre_context(ACVN)) -> pre_router_result())), telega@internal@registry:registry(chat_instance_message(ACVL, ACVM, ACVN)), gleam@otp@factory_supervisor:supervisor(chat_instance_args(ACVL, ACVM, ACVN), gleam@erlang@process:subject(chat_instance_message(ACVL, ACVM, ACVN))), boolean(), integer(), boolean(), integer(), gleam@option:option(gleam@erlang@process:subject(integer())), gleam@dict:dict(gleam@erlang@process:pid_(), instance_watch()), chat_settings(), gleam@option:option(telega@dead_letter:dead_letters())}.

-type instance_watch() :: {instance_watch, binary(), gleam@erlang@process:monitor(), list({gleam@erlang@process:subject(boolean()), telega@update:update()})}.

-type chat_instance_args(ACVO, ACVP, ACVQ) :: {chat_instance_args, binary(), telega@internal@config:config(), session_settings(ACVO, ACVP), fun((telega@context:context(ACVO, ACVP, ACVQ), ACVP) -> {ok, nil} | {error, ACVP}), ACVQ, fun((telega@context:context(ACVO, ACVP, ACVQ), telega@update:update()) -> {ok, telega@context:context(ACVO, ACVP, ACVQ)} | {error, ACVP}), telega@model@types:user(), telega@internal@registry:registry(chat_instance_message(ACVO, ACVP, ACVQ)), gleam@erlang@process:subject(bot_message()), chat_settings()}.

-type chat_settings() :: {chat_settings, gleam@option:option(integer()), integer(), gleam@option:option(integer()), gleam@option:option(integer()), session_persistence(), fun((telega@update:update()) -> binary()), session_load_error()}.

-type session_load_error() :: fail_update | use_default | read_only.

-type session_persistence() :: persist_on_change | persist_always.

-type pre_context(ACVR) :: {pre_context, telega@update:update(), telega@internal@config:config(), ACVR, telega@model@types:user()}.

-type pre_router_result() :: {continue, fun((telega@scope:scope()) -> nil)} | stop.

-opaque bot_message() :: {cancel_conversation_bot_message, binary()} | {handle_update_bot_message, telega@update:update(), gleam@erlang@process:subject(boolean()), gleam@option:option(gleam@erlang@process:subject(telega@webhook_reply:envelope_message()))} | {replay_update_bot_message, telega@update:update(), gleam@erlang@process:subject(boolean())} | {update_handled_bot_message, gleam@erlang@process:pid_()} | {chat_instance_down_bot_message, gleam@erlang@process:down()} | {chat_instance_idle_bot_message, binary(), gleam@erlang@process:pid_()} | {start_drain_bot_message, gleam@erlang@process:subject(integer())} | {health_bot_message, gleam@erlang@process:subject(bot_health())}.

-type bot_health() :: {bot_health, boolean(), integer(), integer()}.

-opaque chat_instance_message(ACVS, ACVT, ACVU) :: {handle_new_chat_instance_message, telega@update:update(), gleam@erlang@process:subject(boolean()), gleam@option:option(gleam@erlang@process:subject(telega@webhook_reply:envelope_message())), fun((telega@scope:scope()) -> nil)} | cancel_continuation_chat_instance_message | idle_check_chat_instance_message | {flush_media_group_chat_instance_message, binary(), integer()} | shutdown_chat_instance_message | {gleam_phantom, ACVS, ACVT, ACVU}.

-type continuation(ACVV, ACVW, ACVX) :: {continuation, handler(ACVV, ACVW, ACVX), gleam@option:option(handler(ACVV, ACVW, ACVX)), gleam@option:option(gleam@time@timestamp:timestamp())}.

-type pending_wait(ACVY, ACVZ, ACWA) :: {arm_wait, continuation(ACVY, ACVZ, ACWA)} | clear_wait.

-type chat_instance(ACWB, ACWC, ACWD) :: {chat_instance, binary(), ACWB, ACWD, telega@internal@config:config(), session_settings(ACWB, ACWC), gleam@erlang@process:subject(chat_instance_message(ACWB, ACWC, ACWD)), gleam@option:option(continuation(ACWB, ACWC, ACWD)), fun((telega@context:context(ACWB, ACWC, ACWD), telega@update:update()) -> {ok, telega@context:context(ACWB, ACWC, ACWD)} | {error, ACWC}), fun((telega@context:context(ACWB, ACWC, ACWD), ACWC) -> {ok, nil} | {error, ACWC}), telega@model@types:user(), gleam@erlang@process:subject(bot_message()), telega@internal@registry:registry(chat_instance_message(ACWB, ACWC, ACWD)), chat_settings(), gleam@time@timestamp:timestamp(), boolean(), boolean(), gleam@dict:dict(binary(), media_group_buffer()), boolean(), boolean()}.

-type media_group_buffer() :: {media_group_buffer, integer(), integer(), list(telega@model@types:message()), telega@model@types:update(), integer()}.

-type session_settings(ACWE, ACWF) :: {session_settings, fun((binary(), ACWE) -> {ok, ACWE} | {error, ACWF}), fun((binary()) -> {ok, gleam@option:option(ACWE)} | {error, ACWF}), fun(() -> ACWE)}.

-type callback_query_filter() :: {callback_query_filter, gleam@regexp:regexp()}.

-type hears() :: {hear_text, binary()} | {hear_texts, list(binary())} | {hear_regex, gleam@regexp:regexp()} | {hear_regexes, list(gleam@regexp:regexp())}.

-type handler(ACWG, ACWH, ACWI) :: {handle_all, fun((telega@context:context(ACWG, ACWH, ACWI), telega@update:update()) -> {ok, telega@context:context(ACWG, ACWH, ACWI)} | {error, ACWH})} | {handle_command, binary(), fun((telega@context:context(ACWG, ACWH, ACWI), telega@update:command()) -> {ok, telega@context:context(ACWG, ACWH, ACWI)} | {error, ACWH})} | {handle_commands, list(binary()), fun((telega@context:context(ACWG, ACWH, ACWI), telega@update:command()) -> {ok, telega@context:context(ACWG, ACWH, ACWI)} | {error, ACWH})} | {handle_text, fun((telega@context:context(ACWG, ACWH, ACWI), binary()) -> {ok, telega@context:context(ACWG, ACWH, ACWI)} | {error, ACWH})} | {handle_hears, hears(), fun((telega@context:context(ACWG, ACWH, ACWI), binary()) -> {ok, telega@context:context(ACWG, ACWH, ACWI)} | {error, ACWH})} | {handle_message, fun((telega@context:context(ACWG, ACWH, ACWI), telega@model@types:message()) -> {ok, telega@context:context(ACWG, ACWH, ACWI)} | {error, ACWH})} | {handle_voice, fun((telega@context:context(ACWG, ACWH, ACWI), telega@model@types:voice()) -> {ok, telega@context:context(ACWG, ACWH, ACWI)} | {error, ACWH})} | {handle_audio, fun((telega@context:context(ACWG, ACWH, ACWI), telega@model@types:audio()) -> {ok, telega@context:context(ACWG, ACWH, ACWI)} | {error, ACWH})} | {handle_video, fun((telega@context:context(ACWG, ACWH, ACWI), telega@model@types:video()) -> {ok, telega@context:context(ACWG, ACWH, ACWI)} | {error, ACWH})} | {handle_photos, fun((telega@context:context(ACWG, ACWH, ACWI), list(telega@model@types:photo_size())) -> {ok, telega@context:context(ACWG, ACWH, ACWI)} | {error, ACWH})} | {handle_web_app_data, fun((telega@context:context(ACWG, ACWH, ACWI), telega@model@types:web_app_data()) -> {ok, telega@context:context(ACWG, ACWH, ACWI)} | {error, ACWH})} | {handle_callback_query, callback_query_filter(), fun((telega@context:context(ACWG, ACWH, ACWI), binary(), binary()) -> {ok, telega@context:context(ACWG, ACWH, ACWI)} | {error, ACWH})} | {handle_filtered, fun((telega@update:update()) -> boolean()), fun((telega@context:context(ACWG, ACWH, ACWI), telega@update:update()) -> {ok, telega@context:context(ACWG, ACWH, ACWI)} | {error, ACWH})} | {handle_chat_member, fun((telega@context:context(ACWG, ACWH, ACWI), telega@model@types:chat_member_updated()) -> {ok, telega@context:context(ACWG, ACWH, ACWI)} | {error, ACWH})}.

-spec default_session_key(telega@update:update()) -> binary().
-doc(~" The key an update maps to unless `with_session_key` says otherwise:
 `\"{chat_id}:{from_id}\"`, one session (and one chat instance) per user per
 chat.

 Alternatives ship beside it — [`chat_session_key`](#chat_session_key) for
 one shared session per chat, [`user_session_key`](#user_session_key) for
 one per user across chats. The caveats of each are in
 `docs/session-serialization.md`.").
default_session_key(Update) ->
    <<<<(erlang:integer_to_binary(erlang:element(3, Update)))/binary, ":"/utf8>>/binary, (erlang:integer_to_binary(erlang:element(2, Update)))/binary>>.

-spec default_chat_settings() -> chat_settings().
-doc(~" Evict a chat instance after half an hour of silence, compact its heap after
 a minute of it, and skip writing a session no handler changed.").
default_chat_settings() ->
    {chat_settings, {some, 1800000}, 10000, none, {some, 60000}, persist_on_change, fun default_session_key/1, fail_update}.

-spec proceed() -> pre_router_result().
-doc(~" Continue without annotating the update.").
proceed() ->
    {continue, fun(_) ->
        nil
    end}.

-spec handle_instance_idle(bot(ADBI, ADBJ, ADBK), binary(), gleam@erlang@process:pid_()) -> gleam@otp@actor:next(bot(ADBI, ADBJ, ADBK), bot_message()).
-doc(~" A chat instance reports it has been idle for the configured timeout.

 Only the bot dispatches updates, and it does so from this very actor, so
 deciding here is race-free: an update that was already sent to the instance
 is still listed in its `pending` set (its ack has not come back yet), and
 an update that arrives later can no longer reach the instance because the
 registry entry is gone by then — it spawns a fresh instance instead.").
handle_instance_idle(Bot, Key, Pid) ->
    Busy = case gleam_stdlib:map_get(erlang:element(17, Bot), Pid) of
        {ok, {instance_watch, _, _, [_ | _]}} ->
            true;

        _ ->
            false
    end,
    gleam@bool:guard(Busy, gleam@otp@actor:continue(Bot), fun() ->
        case telega@internal@registry:get(erlang:element(10, Bot), Key) of
            {some, Chat_subject} ->
                case gleam@erlang@process:subject_owner(Chat_subject) of
                    {ok, Owner} when Owner =:= Pid ->
                        telega@internal@registry:unregister_owned_by(erlang:element(10, Bot), Key, Pid),
                        gleam@otp@actor:send(Chat_subject, shutdown_chat_instance_message);

                    _ ->
                        nil
                end;

            none ->
                nil
        end,
        gleam@otp@actor:continue(Bot)
    end).

-spec settle_in_flight(bot(ADAG, ADAH, ADAI), integer()) -> gleam@otp@actor:next(bot(ADAG, ADAH, ADAI), bot_message()).
-doc(~" Account for `finished` updates leaving the in-flight set, completing a
 pending drain once nothing is left.").
settle_in_flight(Bot, Finished) ->
    In_flight = gleam@int:max(0, erlang:element(13, Bot) - Finished),
    case erlang:element(14, Bot) andalso (In_flight =:= 0) of
        true ->
            case erlang:element(16, Bot) of
                {some, Waiter} ->
                    gleam@erlang@process:send(Waiter, erlang:element(15, Bot));

                none ->
                    nil
            end,
            gleam@otp@actor:continue({bot, erlang:element(2, Bot), erlang:element(3, Bot), erlang:element(4, Bot), erlang:element(5, Bot), erlang:element(6, Bot), erlang:element(7, Bot), erlang:element(8, Bot), erlang:element(9, Bot), erlang:element(10, Bot), erlang:element(11, Bot), erlang:element(12, Bot), 0, erlang:element(14, Bot), erlang:element(15, Bot), none, erlang:element(17, Bot), erlang:element(18, Bot), erlang:element(19, Bot)});

        false ->
            gleam@otp@actor:continue({bot, erlang:element(2, Bot), erlang:element(3, Bot), erlang:element(4, Bot), erlang:element(5, Bot), erlang:element(6, Bot), erlang:element(7, Bot), erlang:element(8, Bot), erlang:element(9, Bot), erlang:element(10, Bot), erlang:element(11, Bot), erlang:element(12, Bot), In_flight, erlang:element(14, Bot), erlang:element(15, Bot), erlang:element(16, Bot), erlang:element(17, Bot), erlang:element(18, Bot), erlang:element(19, Bot)})
    end.

-spec down_reason(gleam@erlang@process:down()) -> binary().
down_reason(Down) ->
    case Down of
        {process_down, _, _, Reason} ->
            gleam@string:inspect(Reason);

        {port_down, _, _, Reason@1} ->
            gleam@string:inspect(Reason@1)
    end.

-spec dead_letter_all(bot(any(), any(), any()), instance_watch(), gleam@erlang@process:down()) -> nil.
-doc(~" Write the updates a crashed instance never finished to the dead-letter
 queue, if the bot has one.

 The write happens in a spawned process: the bot actor is the only
 dispatcher the bot has, and a storage backend that has stopped answering
 must not be able to stop it too.").
dead_letter_all(Bot, Watch, Down) ->
    gleam@bool:guard(erlang:element(4, Watch) =:= [], nil, fun() ->
        case erlang:element(19, Bot) of
            none ->
                nil;

            {some, Letters} ->
                Reason = down_reason(Down),
                Updates = gleam@list:map(erlang:element(4, Watch), fun(Entry) ->
                    telega@update:raw(erlang:element(2, Entry))
                end),
                proc_lib:spawn(fun() ->
                    gleam@list:each(Updates, fun(Raw) ->
                        case telega@dead_letter:record(Letters, Raw, Reason) of
                            {ok, nil} ->
                                telega@telemetry:execute([~"telega", ~"dead_letter", ~"recorded"], [{~"count", 1}], [{~"key", {string_value, erlang:element(2, Watch)}}, {~"update_id", {int_value, erlang:element(2, Raw)}}]);

                            {error, Error} ->
                                telega@internal@log:error_d(~"Failed to store dead letter: ", Error)
                        end
                    end)
                end),
                nil
        end
    end).

-spec handle_instance_down(bot(ADAR, ADAS, ADAT), gleam@erlang@process:down()) -> gleam@otp@actor:next(bot(ADAR, ADAS, ADAT), bot_message()).
-doc(~" A chat instance exited — through a crash, or through its own `actor.stop`.

 Whatever it was still handling will never be answered by anyone else, so the
 bot answers for it, and drops the instance from the registry unless a
 restarted one has already claimed the key.").
handle_instance_down(Bot, Down) ->
    case Down of
        {process_down, _, Pid, _} ->
            case gleam_stdlib:map_get(erlang:element(17, Bot), Pid) of
                {error, nil} ->
                    gleam@otp@actor:continue(Bot);

                {ok, Watch} ->
                    gleam@list:each(erlang:element(4, Watch), fun(Entry) ->
                        gleam@erlang@process:send(erlang:element(1, Entry), false)
                    end),
                    telega@internal@registry:unregister_owned_by(erlang:element(10, Bot), erlang:element(2, Watch), Pid),
                    telega@telemetry:execute([~"telega", ~"chat_instance", ~"down"], [{~"unanswered", erlang:length(erlang:element(4, Watch))}], [{~"key", {string_value, erlang:element(2, Watch)}}]),
                    dead_letter_all(Bot, Watch, Down),
                    _pipe = {bot, erlang:element(2, Bot), erlang:element(3, Bot), erlang:element(4, Bot), erlang:element(5, Bot), erlang:element(6, Bot), erlang:element(7, Bot), erlang:element(8, Bot), erlang:element(9, Bot), erlang:element(10, Bot), erlang:element(11, Bot), erlang:element(12, Bot), erlang:element(13, Bot), erlang:element(14, Bot), erlang:element(15, Bot), erlang:element(16, Bot), gleam@dict:delete(erlang:element(17, Bot), Pid), erlang:element(18, Bot), erlang:element(19, Bot)},
                    settle_in_flight(_pipe, erlang:length(erlang:element(4, Watch)))
            end;

        {port_down, _, _, _} ->
            gleam@otp@actor:continue(Bot)
    end.

-spec forget_answered(gleam@dict:dict(gleam@erlang@process:pid_(), instance_watch()), gleam@erlang@process:pid_()) -> gleam@dict:dict(gleam@erlang@process:pid_(), instance_watch()).
-doc(~" One update finished: forget the caller the instance has just answered.").
forget_answered(Instances, Pid) ->
    case gleam_stdlib:map_get(Instances, Pid) of
        {ok, {instance_watch, _, _, [_ | Rest]} = Watch} ->
            gleam@dict:insert(Instances, Pid, {instance_watch, erlang:element(2, Watch), erlang:element(3, Watch), Rest});

        _ ->
            Instances
    end.

-spec watch_instance(bot(ADBT, ADBU, ADBV), binary(), gleam@erlang@process:subject(chat_instance_message(ADBT, ADBU, ADBV)), gleam@erlang@process:subject(boolean()), telega@update:update()) -> bot(ADBT, ADBU, ADBV).
-doc(~" Start monitoring the instance (once) and remember the caller waiting on it.").
watch_instance(Bot, Key, Chat_subject, Reply_with, Update) ->
    case gleam@erlang@process:subject_owner(Chat_subject) of
        {error, nil} ->
            Bot;

        {ok, Pid} ->
            Entry = {Reply_with, Update},
            Watch = case gleam_stdlib:map_get(erlang:element(17, Bot), Pid) of
                {ok, Watch@1} ->
                    {instance_watch, erlang:element(2, Watch@1), erlang:element(3, Watch@1), lists:append(erlang:element(4, Watch@1), [Entry])};

                {error, nil} ->
                    {instance_watch, Key, gleam@erlang@process:monitor(Pid), [Entry]}
            end,
            {bot, erlang:element(2, Bot), erlang:element(3, Bot), erlang:element(4, Bot), erlang:element(5, Bot), erlang:element(6, Bot), erlang:element(7, Bot), erlang:element(8, Bot), erlang:element(9, Bot), erlang:element(10, Bot), erlang:element(11, Bot), erlang:element(12, Bot), erlang:element(13, Bot), erlang:element(14, Bot), erlang:element(15, Bot), erlang:element(16, Bot), gleam@dict:insert(erlang:element(17, Bot), Pid, Watch), erlang:element(18, Bot), erlang:element(19, Bot)}
    end.

-spec handle_update_bot_message(bot(ADCG, ADCH, ADCI), telega@update:update(), gleam@erlang@process:subject(boolean()), gleam@option:option(gleam@erlang@process:subject(telega@webhook_reply:envelope_message())), fun((telega@scope:scope()) -> nil)) -> {ok, bot(ADCG, ADCH, ADCI)} | {error, telega@error:telega_error()}.
handle_update_bot_message(Bot, Update, Reply_with, Envelope, Annotate) ->
    Key = (erlang:element(7, erlang:element(18, Bot)))(Update),
    gleam@result:'try'(case telega@internal@registry:get(erlang:element(10, Bot), Key) of
        {some, Chat_subject} ->
            {ok, Chat_subject};

        none ->
            telega@telemetry:execute([~"telega", ~"chat_instance", ~"spawn"], [{~"count", 1}], [{~"chat_id", {int_value, erlang:element(3, Update)}}, {~"from_id", {int_value, erlang:element(2, Update)}}]),
            Args = {chat_instance_args, Key, erlang:element(3, Bot), erlang:element(6, Bot), erlang:element(5, Bot), erlang:element(7, Bot), erlang:element(8, Bot), erlang:element(4, Bot), erlang:element(10, Bot), erlang:element(2, Bot), erlang:element(18, Bot)},
            _pipe = gleam@otp@factory_supervisor:start_child(erlang:element(11, Bot), Args),
            _pipe@1 = gleam@result:map(_pipe, fun(Started) ->
                erlang:element(3, Started)
            end),
            gleam@result:map_error(_pipe@1, fun(_value) ->
                {chat_instance_start_error, _value}
            end)
    end, fun(Chat_subject@1) ->
        gleam@otp@actor:send(Chat_subject@1, {handle_new_chat_instance_message, Update, Reply_with, Envelope, Annotate}),
        {ok, watch_instance(Bot, Key, Chat_subject@1, Reply_with, Update)}
    end).

-spec do_run_pre_handlers(list(fun((pre_context(ACZT)) -> pre_router_result())), bot(any(), any(), ACZT), telega@update:update(), list(fun((telega@scope:scope()) -> nil))) -> pre_router_result().
do_run_pre_handlers(Handlers, Bot, Update, Annotations) ->
    case Handlers of
        [] ->
            Annotations@1 = lists:reverse(Annotations),
            {continue, fun(Scope) ->
                gleam@list:each(Annotations@1, fun(F) ->
                    F(Scope)
                end)
            end};

        [Handler | Rest] ->
            Pre_ctx = {pre_context, Update, erlang:element(3, Bot), erlang:element(7, Bot), erlang:element(4, Bot)},
            case Handler(Pre_ctx) of
                stop ->
                    stop;

                {continue, Annotate} ->
                    do_run_pre_handlers(Rest, Bot, Update, [Annotate | Annotations])
            end
    end.

-spec run_pre_handlers(bot(any(), any(), any()), telega@update:update()) -> pre_router_result().
-doc(~" Run the global pre-router middleware chain. Returns `Stop` as soon as one
 of them stops the update, otherwise `Continue`.").
run_pre_handlers(Bot, Update) ->
    do_run_pre_handlers(erlang:element(9, Bot), Bot, Update, []).

-spec bot_loop(bot(ACZB, ACZC, ACZD), bot_message()) -> gleam@otp@actor:next(bot(ACZB, ACZC, ACZD), bot_message()).
bot_loop(Bot, Message) ->
    case Message of
        {handle_update_bot_message, Update, Reply_with, Envelope} ->
            case erlang:element(12, Bot) of
                false ->
                    gleam@erlang@process:send(Reply_with, false),
                    gleam@otp@actor:continue(Bot);

                true ->
                    case run_pre_handlers(Bot, Update) of
                        stop ->
                            gleam@erlang@process:send(Reply_with, true),
                            gleam@otp@actor:continue(Bot);

                        {continue, Annotate} ->
                            case handle_update_bot_message(Bot, Update, Reply_with, Envelope, Annotate) of
                                {ok, Bot@1} ->
                                    gleam@otp@actor:continue({bot, erlang:element(2, Bot@1), erlang:element(3, Bot@1), erlang:element(4, Bot@1), erlang:element(5, Bot@1), erlang:element(6, Bot@1), erlang:element(7, Bot@1), erlang:element(8, Bot@1), erlang:element(9, Bot@1), erlang:element(10, Bot@1), erlang:element(11, Bot@1), erlang:element(12, Bot@1), erlang:element(13, Bot@1) + 1, erlang:element(14, Bot@1), erlang:element(15, Bot@1), erlang:element(16, Bot@1), erlang:element(17, Bot@1), erlang:element(18, Bot@1), erlang:element(19, Bot@1)});

                                {error, Error} ->
                                    telega@internal@log:error_d(~"Failed to dispatch update: ", Error),
                                    gleam@erlang@process:send(Reply_with, false),
                                    gleam@otp@actor:continue(Bot)
                            end
                    end
            end;

        {replay_update_bot_message, Update@1, Reply_with@1} ->
            case erlang:element(12, Bot) of
                false ->
                    gleam@erlang@process:send(Reply_with@1, false),
                    gleam@otp@actor:continue(Bot);

                true ->
                    case handle_update_bot_message(Bot, Update@1, Reply_with@1, none, fun(_) ->
                        nil
                    end) of
                        {ok, Bot@2} ->
                            gleam@otp@actor:continue({bot, erlang:element(2, Bot@2), erlang:element(3, Bot@2), erlang:element(4, Bot@2), erlang:element(5, Bot@2), erlang:element(6, Bot@2), erlang:element(7, Bot@2), erlang:element(8, Bot@2), erlang:element(9, Bot@2), erlang:element(10, Bot@2), erlang:element(11, Bot@2), erlang:element(12, Bot@2), erlang:element(13, Bot@2) + 1, erlang:element(14, Bot@2), erlang:element(15, Bot@2), erlang:element(16, Bot@2), erlang:element(17, Bot@2), erlang:element(18, Bot@2), erlang:element(19, Bot@2)});

                        {error, Error@1} ->
                            telega@internal@log:error_d(~"Failed to dispatch replayed update: ", Error@1),
                            gleam@erlang@process:send(Reply_with@1, false),
                            gleam@otp@actor:continue(Bot)
                    end
            end;

        {update_handled_bot_message, Pid} ->
            _pipe = {bot, erlang:element(2, Bot), erlang:element(3, Bot), erlang:element(4, Bot), erlang:element(5, Bot), erlang:element(6, Bot), erlang:element(7, Bot), erlang:element(8, Bot), erlang:element(9, Bot), erlang:element(10, Bot), erlang:element(11, Bot), erlang:element(12, Bot), erlang:element(13, Bot), erlang:element(14, Bot), erlang:element(15, Bot), erlang:element(16, Bot), forget_answered(erlang:element(17, Bot), Pid), erlang:element(18, Bot), erlang:element(19, Bot)},
            settle_in_flight(_pipe, 1);

        {chat_instance_down_bot_message, Down} ->
            handle_instance_down(Bot, Down);

        {chat_instance_idle_bot_message, Key, Pid@1} ->
            handle_instance_idle(Bot, Key, Pid@1);

        {start_drain_bot_message, Reply_with@2} ->
            Bot@3 = {bot, erlang:element(2, Bot), erlang:element(3, Bot), erlang:element(4, Bot), erlang:element(5, Bot), erlang:element(6, Bot), erlang:element(7, Bot), erlang:element(8, Bot), erlang:element(9, Bot), erlang:element(10, Bot), erlang:element(11, Bot), false, erlang:element(13, Bot), true, erlang:element(13, Bot), erlang:element(16, Bot), erlang:element(17, Bot), erlang:element(18, Bot), erlang:element(19, Bot)},
            case erlang:element(13, Bot@3) of
                0 ->
                    gleam@erlang@process:send(Reply_with@2, 0),
                    gleam@otp@actor:continue(Bot@3);

                _ ->
                    gleam@otp@actor:continue({bot, erlang:element(2, Bot@3), erlang:element(3, Bot@3), erlang:element(4, Bot@3), erlang:element(5, Bot@3), erlang:element(6, Bot@3), erlang:element(7, Bot@3), erlang:element(8, Bot@3), erlang:element(9, Bot@3), erlang:element(10, Bot@3), erlang:element(11, Bot@3), erlang:element(12, Bot@3), erlang:element(13, Bot@3), erlang:element(14, Bot@3), erlang:element(15, Bot@3), {some, Reply_with@2}, erlang:element(17, Bot@3), erlang:element(18, Bot@3), erlang:element(19, Bot@3)})
            end;

        {health_bot_message, Reply_with@3} ->
            gleam@erlang@process:send(Reply_with@3, {bot_health, erlang:element(14, Bot), erlang:element(13, Bot), telega@internal@registry:size(erlang:element(10, Bot))}),
            gleam@otp@actor:continue(Bot);

        {cancel_conversation_bot_message, Key@1} ->
            case telega@internal@registry:get(erlang:element(10, Bot), Key@1) of
                {some, Chat_subject} ->
                    gleam@otp@actor:send(Chat_subject, cancel_continuation_chat_instance_message);

                none ->
                    nil
            end,
            gleam@otp@actor:continue(Bot)
    end.

-spec start(telega@internal@registry:registry(chat_instance_message(ACXS, ACXT, ACXU)), telega@internal@config:config(), telega@model@types:user(), fun((telega@context:context(ACXS, ACXT, ACXU), telega@update:update()) -> {ok, telega@context:context(ACXS, ACXT, ACXU)} | {error, ACXT}), list(fun((pre_context(ACXU)) -> pre_router_result())), session_settings(ACXS, ACXT), fun((telega@context:context(ACXS, ACXT, ACXU), ACXT) -> {ok, nil} | {error, ACXT}), ACXU, gleam@otp@factory_supervisor:supervisor(chat_instance_args(ACXS, ACXT, ACXU), gleam@erlang@process:subject(chat_instance_message(ACXS, ACXT, ACXU))), chat_settings(), gleam@option:option(telega@dead_letter:dead_letters()), gleam@option:option(gleam@erlang@process:name(bot_message()))) -> {ok, gleam@otp@actor:started(gleam@erlang@process:subject(bot_message()))} | {error, gleam@otp@actor:start_error()}.
start(Registry, Config, Bot_info, Router_handler, Pre_handlers, Session_settings, Catch_handler, Dependencies, Chat_factory, Chat_settings, Dead_letters, Name) ->
    Builder = begin
        _pipe = gleam@otp@actor:new_with_initialiser(1000, fun(Self) ->
            Selector = begin
                _pipe@1 = gleam_erlang_ffi:new_selector(),
                _pipe@2 = gleam@erlang@process:select(_pipe@1, Self),
                gleam@erlang@process:select_monitors(_pipe@2, fun(_value) ->
                    {chat_instance_down_bot_message, _value}
                end)
            end,
            _pipe@3 = {bot, Self, Config, Bot_info, Catch_handler, Session_settings, Dependencies, Router_handler, Pre_handlers, Registry, Chat_factory, true, 0, false, 0, none, maps:new(), Chat_settings, Dead_letters},
            _pipe@4 = gleam@otp@actor:initialised(_pipe@3),
            _pipe@5 = gleam@otp@actor:selecting(_pipe@4, Selector),
            _pipe@6 = gleam@otp@actor:returning(_pipe@5, Self),
            {ok, _pipe@6}
        end),
        gleam@otp@actor:on_message(_pipe, fun bot_loop/2)
    end,
    Builder@1 = case Name of
        {some, N} ->
            gleam@otp@actor:named(Builder, N);

        none ->
            Builder
    end,
    gleam@otp@actor:start(Builder@1).

-spec cancel_conversation_for(gleam@erlang@process:subject(bot_message()), binary()) -> nil.
-doc(~" Drop the pending conversation continuation of one chat instance.

 The instance itself keeps running (with its loaded session) — only the
 suspended `wait_*` handler is forgotten, so the next update is routed
 normally again. The registry is deliberately left alone: unregistering a
 *live* instance would orphan the process and leak it forever.").
cancel_conversation_for(Bot_subject, Key) ->
    gleam@otp@actor:send(Bot_subject, {cancel_conversation_bot_message, Key}).

-spec pending_wait_key() -> telega@scope:key(pending_wait(any(), any(), any())).
pending_wait_key() ->
    {key, ~"bot/pending_wait"}.

-spec cancel_conversation_in(telega@context:context(any(), any(), any())) -> nil.
-doc(~" Drop this chat's pending `wait_*` continuation from inside a handler.

 The companion to commands reaching the router while a conversation waits:
 this is how a `/cancel` route ends the conversation it interrupted. The
 chat instance and its session are untouched — only the suspended handler is
 forgotten, so the next update routes normally.").
cancel_conversation_in(Ctx) ->
    telega@scope:put(erlang:element(9, Ctx), pending_wait_key(), clear_wait).

-spec drain(gleam@erlang@process:subject(bot_message()), integer()) -> integer().
-doc(~" Begin a graceful drain of the bot.

 Stops accepting new updates and blocks until all in-flight updates finish or
 `timeout` milliseconds elapse. Returns the number of updates that were
 in-flight when the drain started, or `-1` if the timeout was reached before
 draining completed.").
drain(Bot_subject, Timeout) ->
    Reply = gleam@erlang@process:new_subject(),
    gleam@erlang@process:send(Bot_subject, {start_drain_bot_message, Reply}),
    case gleam@erlang@process:'receive'(Reply, Timeout) of
        {ok, Count} ->
            Count;

        {error, _} ->
            -1
    end.

-spec health(gleam@erlang@process:subject(bot_message()), integer()) -> gleam@option:option(bot_health()).
-doc(~" Ask the bot actor for its current state. `None` when it does not answer
 within `timeout` — it is dead, wedged, or too busy to reply, all of which
 a load balancer should read as \"do not send traffic here\".

 Unlike every other query in this module this one is answered from the bot
 actor's own mailbox, so a bot whose actor is blocked reports unhealthy
 instead of reporting stale numbers.").
health(Bot_subject, Timeout) ->
    case gleam@erlang@process:subject_owner(Bot_subject) of
        {error, nil} ->
            none;

        {ok, _} ->
            Reply = gleam@erlang@process:new_subject(),
            gleam@erlang@process:send(Bot_subject, {health_bot_message, Reply}),
            case gleam@erlang@process:'receive'(Reply, Timeout) of
                {ok, Health} ->
                    {some, Health};

                {error, nil} ->
                    none
            end
    end.

-spec is_draining(gleam@erlang@process:subject(bot_message())) -> boolean().
-doc(~" Whether the bot is currently draining (no longer accepting new updates).

 Webhook adapters use this to answer `503` so Telegram retries the update
 after the deploy instead of dropping it.").
is_draining(Bot_subject) ->
    case health(Bot_subject, 1000) of
        {some, {bot_health, Draining, _, _}} ->
            Draining;

        none ->
            false
    end.

-spec settle_continuation(chat_instance(ADDB, ADDC, ADDD), telega@context:context(ADDB, ADDC, ADDD), boolean()) -> chat_instance(ADDB, ADDC, ADDD).
-doc(~" The continuation to carry after this update, honouring what the handler
 asked for; `clear` is what happens when it asked for nothing.").
settle_continuation(Chat, Context, Clear) ->
    Continuation = case telega@scope:get(erlang:element(9, Context), pending_wait_key()) of
        {ok, {arm_wait, Continuation@1}} ->
            {some, Continuation@1};

        {ok, clear_wait} ->
            none;

        {error, nil} ->
            case Clear of
                true ->
                    none;

                false ->
                    erlang:element(8, Chat)
            end
    end,
    {chat_instance, erlang:element(2, Chat), erlang:element(3, Chat), erlang:element(4, Chat), erlang:element(5, Chat), erlang:element(6, Chat), erlang:element(7, Chat), Continuation, erlang:element(9, Chat), erlang:element(10, Chat), erlang:element(11, Chat), erlang:element(12, Chat), erlang:element(13, Chat), erlang:element(14, Chat), erlang:element(15, Chat), erlang:element(16, Chat), erlang:element(17, Chat), erlang:element(18, Chat), erlang:element(19, Chat), erlang:element(20, Chat)}.

-spec idle_for(chat_instance(any(), any(), any())) -> integer().
-doc(~" How long the instance has been doing nothing, in milliseconds.").
idle_for(Chat) ->
    _pipe = gleam@time@timestamp:difference(erlang:element(15, Chat), gleam@time@timestamp:system_time()),
    gleam@time@duration:to_milliseconds(_pipe).

-spec next_idle_check(chat_settings(), integer(), boolean()) -> gleam@option:option(integer()).
-doc(~" When the next idle tick should fire, given how long the instance has been
 quiet and whether it has already compacted.

 Compaction happens once per quiet spell, so once it has there is nothing
 left to wait for on that side. Eviction, on the other hand, has to be asked
 for again — the bot declines while an update is still in flight to the
 instance — but a whole timeout later rather than on every tick.

 `None` means there is nothing to wait for at all; the tick stops until the
 next update re-arms it (see `touch`).").
next_idle_check(Settings, Idle_for, Compacted) ->
    Deadlines = begin
        _pipe = [case erlang:element(5, Settings) of
            {some, After} when not Compacted andalso (After > Idle_for) ->
                {some, After - Idle_for};

            {some, After@1} when not Compacted ->
                {some, After@1};

            _ ->
                none
        end, case erlang:element(2, Settings) of
            {some, Timeout} when Timeout > Idle_for ->
                {some, Timeout - Idle_for};

            {some, Timeout@1} ->
                {some, Timeout@1};

            none ->
                none
        end],
        gleam@list:filter_map(_pipe, fun(_capture) ->
            gleam@option:to_result(_capture, nil)
        end)
    end,
    case Deadlines of
        [] ->
            none;

        [First | Rest] ->
            {some, gleam@list:fold(Rest, First, fun gleam@int:min/2)}
    end.

-spec arm_tick(chat_instance(ADEO, ADEP, ADEQ)) -> chat_instance(ADEO, ADEP, ADEQ).
-doc(~" Arm the next idle tick, unless one is already on its way or there is
 nothing left to wait for.").
arm_tick(Chat) ->
    gleam@bool:guard(erlang:element(17, Chat), Chat, fun() ->
        case next_idle_check(erlang:element(14, Chat), idle_for(Chat), erlang:element(16, Chat)) of
            none ->
                Chat;

            {some, Delay} ->
                _ = gleam@erlang@process:send_after(erlang:element(7, Chat), gleam@int:max(Delay, 1), idle_check_chat_instance_message),
                {chat_instance, erlang:element(2, Chat), erlang:element(3, Chat), erlang:element(4, Chat), erlang:element(5, Chat), erlang:element(6, Chat), erlang:element(7, Chat), erlang:element(8, Chat), erlang:element(9, Chat), erlang:element(10, Chat), erlang:element(11, Chat), erlang:element(12, Chat), erlang:element(13, Chat), erlang:element(14, Chat), erlang:element(15, Chat), erlang:element(16, Chat), true, erlang:element(18, Chat), erlang:element(19, Chat), erlang:element(20, Chat)}
        end
    end).

-spec hibernate(chat_instance(ADEY, ADEZ, ADFA)) -> chat_instance(ADEY, ADEZ, ADFA).
-doc(~" Give the heap back after a quiet spell.

 A chat instance that handled a burst keeps the heap that burst grew for as
 long as it lives. `erlang:garbage_collect/0` does a full sweep and shrinks
 it back to about what a freshly started instance uses. (BEAM's `hibernate`
 proper cannot be reached from inside a `gleam_otp` actor callback — it never
 returns to the loop — but the heap reclamation is the part that matters
 here, and this is the same collection hibernation would run.)").
hibernate(Chat) ->
    erlang:garbage_collect(),
    telega@telemetry:execute([~"telega", ~"chat_instance", ~"hibernate"], [{~"count", 1}], [{~"key", {string_value, erlang:element(2, Chat)}}]),
    {chat_instance, erlang:element(2, Chat), erlang:element(3, Chat), erlang:element(4, Chat), erlang:element(5, Chat), erlang:element(6, Chat), erlang:element(7, Chat), erlang:element(8, Chat), erlang:element(9, Chat), erlang:element(10, Chat), erlang:element(11, Chat), erlang:element(12, Chat), erlang:element(13, Chat), erlang:element(14, Chat), erlang:element(15, Chat), true, erlang:element(17, Chat), erlang:element(18, Chat), erlang:element(19, Chat), erlang:element(20, Chat)}.

-spec handle_idle_check(chat_instance(ADFN, ADFO, ADFP)) -> gleam@otp@actor:next(chat_instance(ADFN, ADFO, ADFP), any()).
-doc(~" The idle tick fired: either ask the bot to evict this instance, or re-arm
 the tick for the time that is still left.

 The instance never stops on its own — an update could already be on its way
 to it. It asks the bot, which owns both the registry and the dispatch, and
 stops only when the bot answers with `ShutdownChatInstanceMessage`.").
handle_idle_check(Chat) ->
    Chat@1 = {chat_instance, erlang:element(2, Chat), erlang:element(3, Chat), erlang:element(4, Chat), erlang:element(5, Chat), erlang:element(6, Chat), erlang:element(7, Chat), erlang:element(8, Chat), erlang:element(9, Chat), erlang:element(10, Chat), erlang:element(11, Chat), erlang:element(12, Chat), erlang:element(13, Chat), erlang:element(14, Chat), erlang:element(15, Chat), erlang:element(16, Chat), false, erlang:element(18, Chat), erlang:element(19, Chat), erlang:element(20, Chat)},
    Idle_for = idle_for(Chat@1),
    gleam@bool:guard(not gleam@dict:is_empty(erlang:element(18, Chat@1)), gleam@otp@actor:continue(arm_tick(Chat@1)), fun() ->
        Chat@2 = case erlang:element(5, erlang:element(14, Chat@1)) of
            {some, After} when not erlang:element(16, Chat@1) andalso (Idle_for >= After) ->
                hibernate(Chat@1);

            _ ->
                Chat@1
        end,
        case erlang:element(2, erlang:element(14, Chat@2)) of
            {some, Timeout} when Idle_for >= Timeout ->
                gleam@erlang@process:send(erlang:element(12, Chat@2), {chat_instance_idle_bot_message, erlang:element(2, Chat@2), erlang:self()});

            _ ->
                nil
        end,
        gleam@otp@actor:continue(arm_tick(Chat@2))
    end).

-spec touch(chat_instance(ADEF, ADEG, ADEH)) -> chat_instance(ADEF, ADEG, ADEH).
-doc(~" Remember that the instance is doing something right now, so both the idle
 clock and the heap-compaction clock start over — and the tick that watches
 them comes back if it had run out of things to wait for.").
touch(Chat) ->
    case {erlang:element(2, erlang:element(14, Chat)), erlang:element(5, erlang:element(14, Chat))} of
        {none, none} ->
            Chat;

        {_, _} ->
            _pipe = {chat_instance, erlang:element(2, Chat), erlang:element(3, Chat), erlang:element(4, Chat), erlang:element(5, Chat), erlang:element(6, Chat), erlang:element(7, Chat), erlang:element(8, Chat), erlang:element(9, Chat), erlang:element(10, Chat), erlang:element(11, Chat), erlang:element(12, Chat), erlang:element(13, Chat), erlang:element(14, Chat), gleam@time@timestamp:system_time(), false, erlang:element(17, Chat), erlang:element(18, Chat), erlang:element(19, Chat), erlang:element(20, Chat)},
            arm_tick(_pipe)
    end.

-spec new_context(chat_instance(ADMD, ADME, ADMF), telega@update:update(), fun((telega@scope:scope()) -> nil)) -> telega@context:context(ADMD, ADME, ADMF).
new_context(Chat, Update, Annotate) ->
    Ctx = telega@context:new(erlang:element(2, Chat), Update, erlang:element(5, Chat), erlang:element(3, Chat), erlang:element(4, Chat), erlang:element(11, Chat)),
    Annotate(erlang:element(9, Ctx)),
    Ctx.

-spec stop_chat_instance(chat_instance(any(), any(), any()), fun((boolean()) -> nil), binary()) -> gleam@otp@actor:next(any(), any()).
-doc(~" Give up on this chat instance.

 The update in flight is answered (`False`) before stopping: the caller is
 blocked on that reply and nothing else would ever send it. The registry
 entry goes too — the instance stops *normally*, so its `Transient`
 supervisor will not restart it, and a stale entry would silently swallow
 every later update for this chat.").
stop_chat_instance(Chat, Ack_with, Reason) ->
    Ack_with(false),
    telega@internal@registry:unregister(erlang:element(13, Chat), erlang:element(2, Chat)),
    telega@telemetry:execute([~"telega", ~"chat_instance", ~"terminate"], [{~"count", 1}], [{~"key", {string_value, erlang:element(2, Chat)}}, {~"reason", {string_value, Reason}}]),
    gleam@otp@actor:stop().

-spec handle_handler_error(chat_instance(ADLT, ADLU, ADLV), telega@context:context(ADLT, ADLU, ADLV), ADLU, fun((boolean()) -> nil)) -> gleam@otp@actor:next(chat_instance(ADLT, ADLU, ADLV), any()).
-doc(~" Give the bot's catch handler a chance; stop the instance if that fails too.").
handle_handler_error(Chat, Context, Error, Ack_with) ->
    case (erlang:element(10, Chat))(Context, Error) of
        {ok, _} ->
            Ack_with(false),
            _pipe = settle_continuation(Chat, Context, false),
            gleam@otp@actor:continue(_pipe);

        {error, E} ->
            telega@internal@log:error_d(~"Error in catch handler: ", E),
            stop_chat_instance(Chat, Ack_with, ~"catch_handler_failed")
    end.

-spec guard_read_only(chat_instance(ADJY, ADJZ, any()), ADJY, fun(() -> {ok, ADJY} | {error, ADJZ})) -> {ok, ADJY} | {error, ADJZ}.
guard_read_only(Chat, New_session, Write) ->
    case erlang:element(19, Chat) of
        false ->
            Write();

        true ->
            telega@internal@log:warning(<<<<"[session] skipping the write for key "/utf8, (erlang:element(2, Chat))/binary>>/binary, ": this instance is read-only because its session could not be read"/utf8>>),
            {ok, New_session}
    end.

-spec persist_session(chat_instance(ADJQ, ADJR, any()), ADJQ) -> {ok, ADJQ} | {error, ADJR}.
-doc(~" Store the session, unless it is the one the handler was given and the bot
 was not asked to write those back too.

 Most updates read the session without changing it, so under the default
 `PersistOnChange` most of them cost no storage write at all. Skipping is
 safe because the value is unchanged by definition — what is in storage is
 already what would be written.").
persist_session(Chat, New_session) ->
    guard_read_only(Chat, New_session, fun() ->
        case erlang:element(6, erlang:element(14, Chat)) of
            persist_always ->
                (erlang:element(2, erlang:element(6, Chat)))(erlang:element(2, Chat), New_session);

            persist_on_change ->
                case not erlang:element(20, Chat) andalso (New_session =:= erlang:element(3, Chat)) of
                    true ->
                        {ok, New_session};

                    false ->
                        (erlang:element(2, erlang:element(6, Chat)))(erlang:element(2, Chat), New_session)
                end
        end
    end).

-spec persist_and_continue(chat_instance(ADJG, ADJH, ADJI), telega@context:context(ADJG, ADJH, ADJI), ADJG, boolean(), fun((boolean()) -> nil), binary()) -> gleam@otp@actor:next(chat_instance(ADJG, ADJH, ADJI), any()).
-doc(~" Write the session back, answer the update, and carry on.

 The write is the one thing every handled-update path has in common, and the
 only one that can fail after the handler has already succeeded: a storage
 error goes to the bot's catch handler, and an instance whose catch handler
 fails too is given up on.").
persist_and_continue(Chat, Context, New_session, Clear_continuation, Ack_with, Failure_label) ->
    case persist_session(Chat, New_session) of
        {ok, Session} ->
            Ack_with(true),
            _pipe = {chat_instance, erlang:element(2, Chat), Session, erlang:element(4, Chat), erlang:element(5, Chat), erlang:element(6, Chat), erlang:element(7, Chat), erlang:element(8, Chat), erlang:element(9, Chat), erlang:element(10, Chat), erlang:element(11, Chat), erlang:element(12, Chat), erlang:element(13, Chat), erlang:element(14, Chat), erlang:element(15, Chat), erlang:element(16, Chat), erlang:element(17, Chat), erlang:element(18, Chat), erlang:element(19, Chat), false},
            _pipe@1 = settle_continuation(_pipe, Context, Clear_continuation),
            gleam@otp@actor:continue(_pipe@1);

        {error, E} ->
            case (erlang:element(10, Chat))(Context, E) of
                {ok, _} ->
                    Ack_with(false),
                    _pipe@2 = {chat_instance, erlang:element(2, Chat), New_session, erlang:element(4, Chat), erlang:element(5, Chat), erlang:element(6, Chat), erlang:element(7, Chat), erlang:element(8, Chat), erlang:element(9, Chat), erlang:element(10, Chat), erlang:element(11, Chat), erlang:element(12, Chat), erlang:element(13, Chat), erlang:element(14, Chat), erlang:element(15, Chat), erlang:element(16, Chat), erlang:element(17, Chat), erlang:element(18, Chat), erlang:element(19, Chat), true},
                    _pipe@3 = settle_continuation(_pipe@2, Context, Clear_continuation),
                    gleam@otp@actor:continue(_pipe@3);

                {error, E@1} ->
                    telega@internal@log:error_d(Failure_label, E@1),
                    stop_chat_instance(Chat, Ack_with, ~"session_persist_failed")
            end
    end.

-spec route_telemetry_metadata(telega@context:context(any(), any(), any())) -> list({binary(), telega@telemetry:value()}).
-doc(~" What the router recorded about this update while dispatching it: which
 route claimed it and which leaf router that route belonged to.

 Only known *after* the handler ran, which is why `stop`/`exception` carry
 richer metadata than `start` — a `start` handler that needs the route can
 correlate on `update_id`.").
route_telemetry_metadata(Ctx) ->
    Route = case telega@scope:get(erlang:element(9, Ctx), {key, ~"telega/route"}) of
        {ok, Route@1} ->
            [{~"route", {string_value, Route@1}}];

        {error, nil} ->
            []
    end,
    case telega@scope:get(erlang:element(9, Ctx), {key, ~"telega/router"}) of
        {ok, Name} ->
            [{~"router", {string_value, Name}} | Route];

        {error, nil} ->
            Route
    end.

-spec update_telemetry_metadata(telega@update:update()) -> list({binary(), telega@telemetry:value()}).
update_telemetry_metadata(Upd) ->
    [{~"update_type", {string_value, telega@update:type_to_string(Upd)}}, {~"chat_id", {int_value, erlang:element(3, Upd)}}, {~"from_id", {int_value, erlang:element(2, Upd)}}, {~"update_id", {int_value, erlang:element(2, telega@update:raw(Upd))}}].

-spec update_span(telega@context:context(any(), any(), any()), telega@update:update(), fun(() -> {ok, ADJA} | {error, ADJB})) -> {ok, ADJA} | {error, ADJB}.
-doc(~" The `telega.update` span around routing.

 Not `telemetry.span`: the `route` metadata does not exist until the router
 has picked a handler, so `stop` and `exception` are emitted with metadata
 gathered after the run rather than the metadata `start` was given.").
update_span(Context, Upd, Run) ->
    Metadata = update_telemetry_metadata(Upd),
    Started_at = erlang:monotonic_time(),
    telega@telemetry:execute([~"telega", ~"update", ~"start"], [{~"system_time", erlang:system_time()}], Metadata),
    Result = Run(),
    Duration = erlang:monotonic_time() - Started_at,
    Metadata@1 = lists:append(route_telemetry_metadata(Context), Metadata),
    case Result of
        {ok, _} ->
            telega@telemetry:execute([~"telega", ~"update", ~"stop"], [{~"duration", Duration}], Metadata@1);

        {error, Error} ->
            telega@telemetry:execute([~"telega", ~"update", ~"exception"], [{~"duration", Duration}], [{~"error", {string_value, gleam@string:inspect(Error)}} | Metadata@1])
    end,
    Result.

-spec falls_through_to_router(telega@update:update()) -> boolean().
-doc(~" Which updates a pending `wait_*` must not swallow.

 A **command**: swallowing it would leave `/cancel` (and every other
 registered command) dead for as long as a `wait_*` is armed, which is
 exactly how a user gets stuck in a conversation.

 A **pre-checkout or shipping query**: Telegram fails the payment if the bot
 does not answer within 10 seconds, and in a private chat these arrive on
 the same chat instance as the messages (`chat_id` is the user's own id).
 A conversation waiting for, say, the successful-payment message would
 otherwise eat the very query that has to be answered for that message to
 ever exist.

 This is the fallback only: a continuation that *does* want one of these
 (`wait_command`, a `wait_for` predicate that matches it) has already
 handled it before we get here.").
falls_through_to_router(Update) ->
    case Update of
        {command_update, _, _, _, _, _} ->
            true;

        {pre_checkout_query_update, _, _, _, _} ->
            true;

        {shipping_query_update, _, _, _, _} ->
            true;

        {text_update, _, _, _, _, _} ->
            false;

        {photo_update, _, _, _, _, _} ->
            false;

        {video_update, _, _, _, _, _} ->
            false;

        {audio_update, _, _, _, _, _} ->
            false;

        {voice_update, _, _, _, _, _} ->
            false;

        {media_group_update, _, _, _, _, _} ->
            false;

        {web_app_update, _, _, _, _, _} ->
            false;

        {message_update, _, _, _, _} ->
            false;

        {channel_post_update, _, _, _, _} ->
            false;

        {edited_message_update, _, _, _, _} ->
            false;

        {edited_channel_post_update, _, _, _, _} ->
            false;

        {business_connection_update, _, _, _, _} ->
            false;

        {business_message_update, _, _, _, _} ->
            false;

        {edited_business_message_update, _, _, _, _} ->
            false;

        {deleted_business_message_update, _, _, _, _} ->
            false;

        {message_reaction_update, _, _, _, _} ->
            false;

        {message_reaction_count_update, _, _, _, _} ->
            false;

        {inline_query_update, _, _, _, _} ->
            false;

        {chosen_inline_result_update, _, _, _, _} ->
            false;

        {callback_query_update, _, _, _, _} ->
            false;

        {paid_media_purchase_update, _, _, _, _} ->
            false;

        {poll_update, _, _, _, _} ->
            false;

        {poll_answer_update, _, _, _, _} ->
            false;

        {my_chat_member_update, _, _, _, _} ->
            false;

        {chat_member_update, _, _, _, _} ->
            false;

        {chat_join_request_update, _, _, _, _} ->
            false;

        {chat_boost_update, _, _, _, _} ->
            false;

        {removed_chat_boost, _, _, _, _} ->
            false;

        {managed_bot_update, _, _, _, _} ->
            false;

        {guest_message_update, _, _, _, _} ->
            false;

        {subscription_update, _, _, _, _} ->
            false;

        {message_generation_stopped_update, _, _, _, _} ->
            false;

        {unknown_update, _, _, _} ->
            false
    end.

-spec unmatched_while_waiting(telega@context:context(ADLJ, ADLK, ADLL), telega@update:update(), chat_instance(ADLJ, ADLK, ADLL), fun((boolean()) -> nil)) -> gleam@otp@actor:next(chat_instance(ADLJ, ADLK, ADLL), any()).
-doc(~" Nothing in the pending conversation wanted this update.

 Some updates belong to the router even so, and are handed to it with the
 continuation left armed (a handler that means to end it calls
 `cancel_conversation_in`). Everything else is the conversation's business
 and keeps waiting.").
unmatched_while_waiting(Context, Update, Chat, Ack_with) ->
    case falls_through_to_router(Update) of
        true ->
            case update_span(Context, Update, fun() ->
                (erlang:element(9, Chat))(Context, Update)
            end) of
                {ok, {context, _, _, _, New_session, _, _, _, _}} ->
                    persist_and_continue(Chat, Context, New_session, false, Ack_with, ~"Error in session persistence: ");

                {error, E} ->
                    handle_handler_error(Chat, Context, E, Ack_with)
            end;

        false ->
            Ack_with(false),
            gleam@otp@actor:continue(Chat)
    end.

-spec hears_matches(hears(), binary()) -> boolean().
-doc(~" Does the text satisfy a `Hears` pattern?").
hears_matches(Hears, Text) ->
    case Hears of
        {hear_text, Expected} ->
            Expected =:= Text;

        {hear_texts, Texts} ->
            gleam@list:contains(Texts, Text);

        {hear_regex, Regex} ->
            gleam@regexp:check(Regex, Text);

        {hear_regexes, Regexes} ->
            gleam@list:any(Regexes, fun(_capture) ->
                gleam@regexp:check(_capture, Text)
            end)
    end.

-spec do_handle(telega@context:context(AGNQ, AGNR, AGNS), telega@update:update(), handler(AGNQ, AGNR, AGNS)) -> gleam@option:option({ok, telega@context:context(AGNQ, AGNR, AGNS)} | {error, AGNR}).
-doc(~" Run `handler` against `update`, or return `None` when the handler does not
 apply — either the update is of the wrong kind, or it fails the handler's
 own filter (`wait_command`'s command name, `wait_hears`' patterns,
 `wait_callback_query`'s regexp). `None` is what routes the update to the
 conversation's `or:` handler instead.").
do_handle(Context, Update, Handler) ->
    case {Handler, Update} of
        {{handle_all, Handler@1}, _} ->
            _pipe = Context,
            _pipe@1 = Handler@1(_pipe, Update),
            {some, _pipe@1};

        {{handle_filtered, Filter, Handler@2}, _} ->
            case Filter(Update) of
                true ->
                    _pipe@2 = Context,
                    _pipe@3 = Handler@2(_pipe@2, Update),
                    {some, _pipe@3};

                false ->
                    none
            end;

        {{handle_text, Handler@3}, {text_update, _, _, Text, _, _}} ->
            _pipe@4 = Context,
            _pipe@5 = Handler@3(_pipe@4, Text),
            {some, _pipe@5};

        {{handle_hears, Hears, Handler@4}, {text_update, _, _, Text@1, _, _}} ->
            case hears_matches(Hears, Text@1) of
                true ->
                    _pipe@6 = Context,
                    _pipe@7 = Handler@4(_pipe@6, Text@1),
                    {some, _pipe@7};

                false ->
                    none
            end;

        {{handle_command, Command, Handler@5}, {command_update, _, _, Update_command, _, _}} ->
            case erlang:element(3, Update_command) =:= Command of
                true ->
                    _pipe@8 = Context,
                    _pipe@9 = Handler@5(_pipe@8, Update_command),
                    {some, _pipe@9};

                false ->
                    none
            end;

        {{handle_commands, Commands, Handler@6}, {command_update, _, _, Update_command@1, _, _}} ->
            case gleam@list:contains(Commands, erlang:element(3, Update_command@1)) of
                true ->
                    _pipe@10 = Context,
                    _pipe@11 = Handler@6(_pipe@10, Update_command@1),
                    {some, _pipe@11};

                false ->
                    none
            end;

        {{handle_callback_query, Filter@1, Handler@7}, {callback_query_update, _, _, Query, _}} ->
            gleam@option:then(erlang:element(7, Query), fun(Data) ->
                case gleam@regexp:check(erlang:element(2, Filter@1), Data) of
                    true ->
                        {some, Handler@7(Context, Data, erlang:element(2, Query))};

                    false ->
                        none
                end
            end);

        {{handle_message, Handler@8}, {message_update, _, _, Message, _}} ->
            _pipe@12 = Context,
            _pipe@13 = Handler@8(_pipe@12, Message),
            {some, _pipe@13};

        {{handle_chat_member, Handler@9}, {chat_member_update, _, _, Chat_member_updated, _}} ->
            _pipe@14 = Context,
            _pipe@15 = Handler@9(_pipe@14, Chat_member_updated),
            {some, _pipe@15};

        {{handle_voice, Handler@10}, {voice_update, _, _, Voice, _, _}} ->
            _pipe@16 = Context,
            _pipe@17 = Handler@10(_pipe@16, Voice),
            {some, _pipe@17};

        {{handle_audio, Handler@11}, {audio_update, _, _, Audio, _, _}} ->
            _pipe@18 = Context,
            _pipe@19 = Handler@11(_pipe@18, Audio),
            {some, _pipe@19};

        {{handle_video, Handler@12}, {video_update, _, _, Video, _, _}} ->
            _pipe@20 = Context,
            _pipe@21 = Handler@12(_pipe@20, Video),
            {some, _pipe@21};

        {{handle_web_app_data, Handler@13}, {web_app_update, _, _, Web_app_data, _, _}} ->
            _pipe@22 = Context,
            _pipe@23 = Handler@13(_pipe@22, Web_app_data),
            {some, _pipe@23};

        {_, _} ->
            none
    end.

-spec do_handle_with_telemetry(telega@context:context(ADPI, ADPJ, ADPK), telega@update:update(), handler(ADPI, ADPJ, ADPK)) -> gleam@option:option({ok, telega@context:context(ADPI, ADPJ, ADPK)} | {error, ADPJ}).
-doc(~" Same as `do_handle`, but wraps the handler invocation in a
 `telega.update` start/stop/exception telemetry span.
 A handler that did not match the update (`None`) emits `stop`.").
do_handle_with_telemetry(Context, Upd, Handler) ->
    Metadata = [{~"route", {string_value, ~"conversation"}} | update_telemetry_metadata(Upd)],
    Started_at = erlang:monotonic_time(),
    telega@telemetry:execute([~"telega", ~"update", ~"start"], [{~"system_time", erlang:system_time()}], Metadata),
    Result = do_handle(Context, Upd, Handler),
    Duration = erlang:monotonic_time() - Started_at,
    case Result of
        {some, {error, Error}} ->
            telega@telemetry:execute([~"telega", ~"update", ~"exception"], [{~"duration", Duration}], [{~"error", {string_value, gleam@string:inspect(Error)}} | Metadata]);

        _ ->
            telega@telemetry:execute([~"telega", ~"update", ~"stop"], [{~"duration", Duration}], Metadata)
    end,
    Result.

-spec do_handle_continuation(telega@context:context(ADKW, ADKX, ADKY), continuation(ADKW, ADKX, ADKY), telega@update:update(), fun((boolean()) -> nil), chat_instance(ADKW, ADKX, ADKY)) -> gleam@otp@actor:next(chat_instance(ADKW, ADKX, ADKY), any()).
do_handle_continuation(Context, Continuation, Update, Ack_with, Chat) ->
    case do_handle_with_telemetry(Context, Update, erlang:element(2, Continuation)) of
        {some, {ok, {context, _, _, _, New_session, _, _, _, _}}} ->
            persist_and_continue(Chat, Context, New_session, true, Ack_with, ~"Error in session persistence after continuation: ");

        {some, {error, E}} ->
            handle_handler_error(Chat, Context, E, Ack_with);

        none ->
            case erlang:element(3, Continuation) of
                {some, Handler} ->
                    case do_handle(Context, Update, Handler) of
                        {some, {ok, {context, _, _, _, New_session@1, _, _, _, _}}} ->
                            persist_and_continue(Chat, Context, New_session@1, false, Ack_with, ~"Error in session persistence after handle_else: ");

                        {some, {error, E@1}} ->
                            handle_handler_error(Chat, Context, E@1, Ack_with);

                        none ->
                            unmatched_while_waiting(Context, Update, Chat, Ack_with)
                    end;

                none ->
                    unmatched_while_waiting(Context, Update, Chat, Ack_with)
            end
    end.

-spec route_update(telega@context:context(ADIB, ADIC, ADID), chat_instance(ADIB, ADIC, ADID), telega@update:update(), fun((boolean()) -> nil)) -> gleam@otp@actor:next(chat_instance(ADIB, ADIC, ADID), any()).
route_update(Context, Chat, Update, Ack_with) ->
    case erlang:element(8, Chat) of
        {some, Continuation} ->
            case erlang:element(4, Continuation) of
                {some, Ttl} ->
                    case gleam@time@timestamp:compare(Ttl, gleam@time@timestamp:system_time()) of
                        lt ->
                            route_update(Context, {chat_instance, erlang:element(2, Chat), erlang:element(3, Chat), erlang:element(4, Chat), erlang:element(5, Chat), erlang:element(6, Chat), erlang:element(7, Chat), none, erlang:element(9, Chat), erlang:element(10, Chat), erlang:element(11, Chat), erlang:element(12, Chat), erlang:element(13, Chat), erlang:element(14, Chat), erlang:element(15, Chat), erlang:element(16, Chat), erlang:element(17, Chat), erlang:element(18, Chat), erlang:element(19, Chat), erlang:element(20, Chat)}, Update, Ack_with);

                        _ ->
                            do_handle_continuation(Context, Continuation, Update, Ack_with, Chat)
                    end;

                none ->
                    do_handle_continuation(Context, Continuation, Update, Ack_with, Chat)
            end;

        none ->
            case update_span(Context, Update, fun() ->
                (erlang:element(9, Chat))(Context, Update)
            end) of
                {ok, {context, _, _, _, New_session, _, _, _, _}} ->
                    persist_and_continue(Chat, Context, New_session, false, Ack_with, ~"Error in session persistence: ");

                {error, E} ->
                    handle_handler_error(Chat, Context, E, Ack_with)
            end
    end.

-spec do_handle_update(telega@context:context(ADHQ, ADHR, ADHS), chat_instance(ADHQ, ADHR, ADHS), telega@update:update(), fun((boolean()) -> nil)) -> gleam@otp@actor:next(chat_instance(ADHQ, ADHR, ADHS), any()).
-doc(~" The routing path, with the way this update is answered left to the caller:
 an album's messages are answered as they are buffered, so the aggregated
 update they turn into must not answer for them a second time.

 The update's [`Scope`](scope.html) is dropped on the way out — a chat
 instance outlives thousands of updates, so each one's scratch space has to
 go with it.").
do_handle_update(Context, Chat, Update, Ack_with) ->
    Next = route_update(Context, Chat, Update, Ack_with),
    telega@scope:clear(erlang:element(9, Context)),
    Next.

-spec flush_media_group(chat_instance(ADGQ, ADGR, ADGS), binary(), integer()) -> gleam@otp@actor:next(chat_instance(ADGQ, ADGR, ADGS), chat_instance_message(ADGQ, ADGR, ADGS)).
-doc(~" Route what was gathered as a single `MediaGroupUpdate`.

 Each buffered message was already answered when it arrived, so this path
 does not answer again — it only routes.").
flush_media_group(Chat, Media_group_id, Epoch) ->
    case gleam_stdlib:map_get(erlang:element(18, Chat), Media_group_id) of
        {error, nil} ->
            gleam@otp@actor:continue(Chat);

        {ok, Buffer} ->
            case erlang:element(6, Buffer) =:= Epoch of
                false ->
                    gleam@otp@actor:continue(Chat);

                true ->
                    Chat@1 = {chat_instance, erlang:element(2, Chat), erlang:element(3, Chat), erlang:element(4, Chat), erlang:element(5, Chat), erlang:element(6, Chat), erlang:element(7, Chat), erlang:element(8, Chat), erlang:element(9, Chat), erlang:element(10, Chat), erlang:element(11, Chat), erlang:element(12, Chat), erlang:element(13, Chat), erlang:element(14, Chat), erlang:element(15, Chat), erlang:element(16, Chat), erlang:element(17, Chat), gleam@dict:delete(erlang:element(18, Chat), Media_group_id), erlang:element(19, Chat), erlang:element(20, Chat)},
                    Update = {media_group_update, erlang:element(2, Buffer), erlang:element(3, Buffer), Media_group_id, lists:reverse(erlang:element(4, Buffer)), erlang:element(5, Buffer)},
                    do_handle_update(new_context(Chat@1, Update, fun(_) ->
                        nil
                    end), Chat@1, Update, fun(_) ->
                        nil
                    end)
            end
    end.

-spec new_context_with_envelope(chat_instance(ADMN, ADMO, ADMP), telega@update:update(), gleam@option:option(gleam@erlang@process:subject(telega@webhook_reply:envelope_message())), fun((telega@scope:scope()) -> nil)) -> telega@context:context(ADMN, ADMO, ADMP).
-doc(~" Build the update's context; when the update was dispatched with a
 webhook-reply envelope, wrap the API client in a per-update transformer so
 the handler's first eligible call can be claimed for the webhook response.").
new_context_with_envelope(Chat, Update, Envelope, Annotate) ->
    Context = new_context(Chat, Update, Annotate),
    case Envelope of
        none ->
            Context;

        {some, Envelope@1} ->
            Api_client = telega@client:use_transformer(erlang:element(5, erlang:element(4, Context)), telega@webhook_reply:transformer(Envelope@1, erlang:element(9, Context))),
            {context, erlang:element(2, Context), erlang:element(3, Context), begin
                _record = erlang:element(4, Context),
                {config, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), Api_client}
            end, erlang:element(5, Context), erlang:element(6, Context), erlang:element(7, Context), erlang:element(8, Context), erlang:element(9, Context)}
    end.

-spec ack(chat_instance(any(), any(), any()), gleam@erlang@process:subject(boolean()), boolean()) -> nil.
-doc(~" Reply to the update's caller and notify the owning bot that one in-flight
 update has finished, so the in-flight counter stays accurate for draining.").
ack(Chat, Reply_with, Value) ->
    gleam@erlang@process:send(Reply_with, Value),
    gleam@erlang@process:send(erlang:element(12, Chat), {update_handled_bot_message, erlang:self()}).

-spec do_handle_new_chat_instance_message(telega@context:context(ADHE, ADHF, ADHG), chat_instance(ADHE, ADHF, ADHG), telega@update:update(), gleam@erlang@process:subject(boolean())) -> gleam@otp@actor:next(chat_instance(ADHE, ADHF, ADHG), any()).
do_handle_new_chat_instance_message(Context, Chat, Update, Reply_with) ->
    do_handle_update(Context, Chat, Update, fun(_capture) ->
        ack(Chat, Reply_with, _capture)
    end).

-spec buffer_media_group(chat_instance(ADGB, ADGC, ADGD), binary(), telega@model@types:message(), telega@update:update(), gleam@erlang@process:subject(boolean())) -> gleam@otp@actor:next(chat_instance(ADGB, ADGC, ADGD), chat_instance_message(ADGB, ADGC, ADGD)).
-doc(~" Hold on to one message of an album and (re)arm its flush timer.

 The caller is answered right away: the update has been taken care of, and
 making a webhook request wait out the debounce would be worse than useless.").
buffer_media_group(Chat, Media_group_id, Message, Source, Reply_with) ->
    ack(Chat, Reply_with, true),
    Buffer = case gleam_stdlib:map_get(erlang:element(18, Chat), Media_group_id) of
        {ok, Existing} ->
            {media_group_buffer, erlang:element(2, Existing), erlang:element(3, Existing), [Message | erlang:element(4, Existing)], erlang:element(5, Existing), erlang:element(6, Existing) + 1};

        {error, nil} ->
            {media_group_buffer, erlang:element(2, Source), erlang:element(3, Source), [Message], telega@update:raw(Source), 0}
    end,
    case erlang:element(4, erlang:element(14, Chat)) of
        {some, Timeout} ->
            gleam@erlang@process:send_after(erlang:element(7, Chat), Timeout, {flush_media_group_chat_instance_message, Media_group_id, erlang:element(6, Buffer)}),
            nil;

        none ->
            nil
    end,
    _pipe = {chat_instance, erlang:element(2, Chat), erlang:element(3, Chat), erlang:element(4, Chat), erlang:element(5, Chat), erlang:element(6, Chat), erlang:element(7, Chat), erlang:element(8, Chat), erlang:element(9, Chat), erlang:element(10, Chat), erlang:element(11, Chat), erlang:element(12, Chat), erlang:element(13, Chat), erlang:element(14, Chat), erlang:element(15, Chat), erlang:element(16, Chat), erlang:element(17, Chat), gleam@dict:insert(erlang:element(18, Chat), Media_group_id, Buffer), erlang:element(19, Chat), erlang:element(20, Chat)},
    gleam@otp@actor:continue(_pipe).

-spec media_group_part(chat_instance(any(), any(), any()), telega@update:update()) -> gleam@option:option({binary(), telega@model@types:message()}).
-doc(~" The album this update belongs to, when albums are being gathered at all.

 Telegram sends an album as separate messages sharing one `media_group_id`;
 aggregation is opt-in (`telega.with_media_group_timeout`) because without it
 each message keeps arriving on its own `on_photo`/`on_video` route.").
media_group_part(Chat, Update) ->
    gleam@bool:guard(erlang:element(4, erlang:element(14, Chat)) =:= none, none, fun() ->
        gleam@bool:guard(erlang:element(8, Chat) /= none, none, fun() ->
            Message = case Update of
                {photo_update, _, _, _, Message@1, _} ->
                    {some, Message@1};

                {video_update, _, _, _, Message@1, _} ->
                    {some, Message@1};

                {audio_update, _, _, _, Message@1, _} ->
                    {some, Message@1};

                {voice_update, _, _, _, Message@1, _} ->
                    {some, Message@1};

                {message_update, _, _, Message@1, _} ->
                    {some, Message@1};

                {business_message_update, _, _, Message@1, _} ->
                    {some, Message@1};

                {text_update, _, _, _, _, _} ->
                    none;

                {command_update, _, _, _, _, _} ->
                    none;

                {media_group_update, _, _, _, _, _} ->
                    none;

                {web_app_update, _, _, _, _, _} ->
                    none;

                {channel_post_update, _, _, _, _} ->
                    none;

                {edited_message_update, _, _, _, _} ->
                    none;

                {edited_channel_post_update, _, _, _, _} ->
                    none;

                {business_connection_update, _, _, _, _} ->
                    none;

                {edited_business_message_update, _, _, _, _} ->
                    none;

                {deleted_business_message_update, _, _, _, _} ->
                    none;

                {message_reaction_update, _, _, _, _} ->
                    none;

                {message_reaction_count_update, _, _, _, _} ->
                    none;

                {inline_query_update, _, _, _, _} ->
                    none;

                {chosen_inline_result_update, _, _, _, _} ->
                    none;

                {callback_query_update, _, _, _, _} ->
                    none;

                {shipping_query_update, _, _, _, _} ->
                    none;

                {pre_checkout_query_update, _, _, _, _} ->
                    none;

                {paid_media_purchase_update, _, _, _, _} ->
                    none;

                {poll_update, _, _, _, _} ->
                    none;

                {poll_answer_update, _, _, _, _} ->
                    none;

                {my_chat_member_update, _, _, _, _} ->
                    none;

                {chat_member_update, _, _, _, _} ->
                    none;

                {chat_join_request_update, _, _, _, _} ->
                    none;

                {chat_boost_update, _, _, _, _} ->
                    none;

                {removed_chat_boost, _, _, _, _} ->
                    none;

                {managed_bot_update, _, _, _, _} ->
                    none;

                {guest_message_update, _, _, _, _} ->
                    none;

                {subscription_update, _, _, _, _} ->
                    none;

                {message_generation_stopped_update, _, _, _, _} ->
                    none;

                {unknown_update, _, _, _} ->
                    none
            end,
            case Message of
                {some, Message@2} ->
                    case erlang:element(32, Message@2) of
                        {some, Id} ->
                            {some, {Id, Message@2}};

                        none ->
                            none
                    end;

                none ->
                    none
            end
        end)
    end).

-spec loop_chat_instance(chat_instance(ADDX, ADDY, ADDZ), chat_instance_message(any(), any(), any())) -> gleam@otp@actor:next(chat_instance(ADDX, ADDY, ADDZ), chat_instance_message(ADDX, ADDY, ADDZ)).
loop_chat_instance(Chat, Message) ->
    case Message of
        {handle_new_chat_instance_message, Update, Reply_with, Envelope, Annotate} ->
            Chat@1 = touch(Chat),
            case media_group_part(Chat@1, Update) of
                {some, {Media_group_id, Message@1}} ->
                    buffer_media_group(Chat@1, Media_group_id, Message@1, Update, Reply_with);

                none ->
                    do_handle_new_chat_instance_message(new_context_with_envelope(Chat@1, Update, Envelope, Annotate), Chat@1, Update, Reply_with)
            end;

        {flush_media_group_chat_instance_message, Media_group_id@1, Epoch} ->
            flush_media_group(Chat, Media_group_id@1, Epoch);

        cancel_continuation_chat_instance_message ->
            _pipe = begin
                _record = touch(Chat),
                {chat_instance, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), none, erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record), erlang:element(12, _record), erlang:element(13, _record), erlang:element(14, _record), erlang:element(15, _record), erlang:element(16, _record), erlang:element(17, _record), erlang:element(18, _record), erlang:element(19, _record), erlang:element(20, _record)}
            end,
            gleam@otp@actor:continue(_pipe);

        idle_check_chat_instance_message ->
            handle_idle_check(Chat);

        shutdown_chat_instance_message ->
            telega@telemetry:execute([~"telega", ~"chat_instance", ~"terminate"], [{~"count", 1}], [{~"key", {string_value, erlang:element(2, Chat)}}, {~"reason", {string_value, ~"idle_timeout"}}]),
            gleam@otp@actor:stop()
    end.

-spec report_load_error(binary(), binary()) -> nil.
report_load_error(Key, Policy) ->
    telega@telemetry:execute([~"telega", ~"session", ~"load_error"], [{~"count", 1}], [{~"key", {string_value, Key}}, {~"policy", {string_value, Policy}}]).

-spec start_chat_instance(chat_instance_args(ADDN, ADDO, ADDP)) -> {ok, gleam@otp@actor:started(gleam@erlang@process:subject(chat_instance_message(ADDN, ADDO, ADDP)))} | {error, gleam@otp@actor:start_error()}.
-doc(~" Start a chat instance. Used as the template function for factory_supervisor.
 Self-registers in the registry on start (handles both first start and restart after crash).

 The session is loaded **inside** the initialiser, so it runs in the instance
 process: a slow storage backend delays only this chat, and a crash there
 fails this one start instead of taking the factory supervisor — and every
 other chat instance with it — down.").
start_chat_instance(Args) ->
    _pipe = gleam@otp@actor:new_with_initialiser(erlang:element(3, erlang:element(11, Args)), fun(Subject) ->
        gleam@result:'try'(case (erlang:element(3, erlang:element(4, Args)))(erlang:element(2, Args)) of
            {ok, {some, Session}} ->
                {ok, {Session, false}};

            {ok, none} ->
                {ok, {(erlang:element(4, erlang:element(4, Args)))(), false}};

            {error, Error} ->
                Reason = <<<<<<"Failed to get session for key "/utf8, (erlang:element(2, Args))/binary>>/binary, ": "/utf8>>/binary, (gleam@string:inspect(Error))/binary>>,
                case erlang:element(8, erlang:element(11, Args)) of
                    fail_update ->
                        telega@internal@log:error(Reason),
                        {error, Reason};

                    use_default ->
                        telega@internal@log:error(<<Reason/binary, " — starting on the default session"/utf8>>),
                        report_load_error(erlang:element(2, Args), ~"use_default"),
                        {ok, {(erlang:element(4, erlang:element(4, Args)))(), false}};

                    read_only ->
                        telega@internal@log:error(<<Reason/binary, " — starting read-only, writes are skipped"/utf8>>),
                        report_load_error(erlang:element(2, Args), ~"read_only"),
                        {ok, {(erlang:element(4, erlang:element(4, Args)))(), true}}
                end
        end, fun(_use0) ->
            {Session@1, Read_only} = _use0,
            Chat_instance = {chat_instance, erlang:element(2, Args), Session@1, erlang:element(6, Args), erlang:element(3, Args), erlang:element(4, Args), Subject, none, erlang:element(7, Args), erlang:element(5, Args), erlang:element(8, Args), erlang:element(10, Args), erlang:element(9, Args), erlang:element(11, Args), gleam@time@timestamp:system_time(), false, false, maps:new(), Read_only, false},
            telega@internal@registry:register(erlang:element(9, Args), erlang:element(2, Args), Subject),
            _pipe@1 = gleam@otp@actor:initialised(arm_tick(Chat_instance)),
            _pipe@2 = gleam@otp@actor:returning(_pipe@1, Subject),
            {ok, _pipe@2}
        end)
    end),
    _pipe@1 = gleam@otp@actor:on_message(_pipe, fun loop_chat_instance/2),
    gleam@otp@actor:start(_pipe@1).

-spec next_session(telega@context:context(ADMY, ADMZ, ADNA), ADMY) -> {ok, telega@context:context(ADMY, ADMZ, ADNA)} | {error, ADMZ}.
next_session(Ctx, Session) ->
    {ok, {context, erlang:element(2, Ctx), erlang:element(3, Ctx), erlang:element(4, Ctx), Session, erlang:element(6, Ctx), erlang:element(7, Ctx), erlang:element(8, Ctx), erlang:element(9, Ctx)}}.

-spec chat_session_key(telega@update:update()) -> binary().
-doc(~" One session per chat, shared by everyone in it: `\"chat:{chat_id}\"`.

 The natural key for a group bot whose state is about the chat rather than
 the member — a shared counter, the group's language. Note that it also
 makes the chat a single instance, so members' updates are serialized
 through one process (which is what makes a shared counter safe).").
chat_session_key(Update) ->
    <<"chat:"/utf8, (erlang:integer_to_binary(erlang:element(3, Update)))/binary>>.

-spec user_session_key(telega@update:update()) -> binary().
-doc(~" One session per user, shared across every chat they write in:
 `\"user:{from_id}\"`. Careful with updates that carry no user (a poll update
 keys as `user:-1`).").
user_session_key(Update) ->
    <<"user:"/utf8, (erlang:integer_to_binary(erlang:element(2, Update)))/binary>>.

-spec get_session(session_settings(ADNJ, ADNK), telega@update:update()) -> {ok, gleam@option:option(ADNJ)} | {error, ADNK}.
-doc(~" Read the session an update maps to under the **default** key.

 A bot that changed its key with `telega.with_session_key` has to read
 through its own key function instead — this helper predates the setting and
 cannot see it.").
get_session(Session_settings, Update) ->
    _pipe = Update,
    _pipe@1 = default_session_key(_pipe),
    (erlang:element(3, Session_settings))(_pipe@1).

-spec send_and_await(gleam@erlang@process:subject(bot_message()), integer(), fun((gleam@erlang@process:subject(boolean())) -> bot_message())) -> boolean().
send_and_await(Bot_subject, Timeout, Message) ->
    case gleam@erlang@process:subject_owner(Bot_subject) of
        {error, nil} ->
            false;

        {ok, Bot_pid} ->
            Reply_with = gleam@erlang@process:new_subject(),
            Monitor = gleam@erlang@process:monitor(Bot_pid),
            Selector = begin
                _pipe = gleam_erlang_ffi:new_selector(),
                _pipe@1 = gleam@erlang@process:select(_pipe, Reply_with),
                gleam@erlang@process:select_specific_monitor(_pipe@1, Monitor, fun(_) ->
                    false
                end)
            end,
            gleam@erlang@process:send(Bot_subject, Message(Reply_with)),
            Handled = begin
                _pipe@2 = gleam_erlang_ffi:select(Selector, Timeout),
                gleam@result:unwrap(_pipe@2, false)
            end,
            gleam@erlang@process:demonitor_process(Monitor),
            Handled
    end.

-spec handle_update_within(gleam@erlang@process:subject(bot_message()), telega@update:update(), integer()) -> boolean().
-doc(false).
handle_update_within(Bot_subject, Update, Timeout) ->
    send_and_await(Bot_subject, Timeout, fun(Reply_with) ->
        {handle_update_bot_message, Update, Reply_with, none}
    end).

-spec handle_update(gleam@erlang@process:subject(bot_message()), telega@update:update()) -> boolean().
-doc(false).
handle_update(Bot_subject, Update) ->
    handle_update_within(Bot_subject, Update, 60000).

-spec replay_update(gleam@erlang@process:subject(bot_message()), telega@update:update()) -> boolean().
-doc(false).
replay_update(Bot_subject, Update) ->
    send_and_await(Bot_subject, 60000, fun(Reply_with) ->
        {replay_update_bot_message, Update, Reply_with}
    end).

-spec dispatch_update(gleam@erlang@process:subject(bot_message()), telega@update:update(), gleam@erlang@process:subject(boolean())) -> nil.
-doc(false).
dispatch_update(Bot_subject, Update, Reply_with) ->
    gleam@erlang@process:send(Bot_subject, {handle_update_bot_message, Update, Reply_with, none}).

-spec dispatch_update_with_envelope(gleam@erlang@process:subject(bot_message()), telega@update:update(), gleam@erlang@process:subject(boolean()), gleam@erlang@process:subject(telega@webhook_reply:envelope_message())) -> nil.
-doc(false).
dispatch_update_with_envelope(Bot_subject, Update, Reply_with, Envelope) ->
    gleam@erlang@process:send(Bot_subject, {handle_update_bot_message, Update, Reply_with, {some, Envelope}}).

-spec in_flow_step(telega@context:context(any(), any(), any()), binary(), fun(() -> ADOB)) -> ADOB.
-doc(false).
in_flow_step(Ctx, Flow_name, Step) ->
    telega@scope:put(erlang:element(9, Ctx), {key, ~"bot/flow_step"}, Flow_name),
    Result = Step(),
    telega@scope:erase(erlang:element(9, Ctx), {key, ~"bot/flow_step"}),
    Result.

-spec current_flow_step(telega@context:context(any(), any(), any())) -> gleam@option:option(binary()).
-doc(false).
current_flow_step(Ctx) ->
    _pipe = telega@scope:get(erlang:element(9, Ctx), {key, ~"bot/flow_step"}),
    gleam@option:from_result(_pipe).

-spec warn_if_inside_flow_step(telega@context:context(any(), any(), any())) -> nil.
-doc(~" A chat instance answers a pending continuation *before* it routes, so a
 `wait_*` armed from inside a flow step swallows the very update the flow
 is parked on: the flow never resumes, and its `wait_token` sits there
 until the TTL. The two waiting mechanisms cannot both own the next update,
 so say so rather than let the flow appear to hang.").
warn_if_inside_flow_step(Ctx) ->
    case telega@scope:get(erlang:element(9, Ctx), {key, ~"bot/flow_step"}) of
        {error, nil} ->
            nil;

        {ok, Flow_name} ->
            telega@telemetry:execute([~"telega", ~"flow", ~"wait_in_step"], [{~"count", 1}], [{~"flow_name", {string_value, Flow_name}}]),
            telega@internal@log:warning(<<<<<<<<<<<<"[flow:"/utf8, Flow_name/binary>>/binary, "] wait_* was called from inside a flow step. The chat instance's"/utf8>>/binary, " continuation is consulted before the router, so it will consume"/utf8>>/binary, " the update the flow is waiting for and the flow will not resume."/utf8>>/binary, " Park the step instead: `action.wait`/`action.wait_callback` in a"/utf8>>/binary, " flow, `on_text`/`on_message` in a dialog."/utf8>>)
    end.

-spec wait_handler(telega@context:context(ADOJ, ADOK, ADOL), handler(ADOJ, ADOK, ADOL), gleam@option:option(handler(ADOJ, ADOK, ADOL)), gleam@option:option(integer())) -> {ok, telega@context:context(ADOJ, ADOK, ADOL)} | {error, ADOK}.
-doc(~" Pass any handler to start waiting

 `or` - calls if there are any other updates
 `timeout` - the conversation will be canceled after this timeout").
wait_handler(Ctx, Handler, Handle_else, Timeout) ->
    warn_if_inside_flow_step(Ctx),
    Ttl = begin
        gleam@option:map(Timeout, fun(Timeout@1) ->
            _pipe = gleam@time@timestamp:system_time(),
            gleam@time@timestamp:add(_pipe, gleam@time@duration:milliseconds(Timeout@1))
        end)
    end,
    telega@scope:put(erlang:element(9, Ctx), pending_wait_key(), {arm_wait, {continuation, Handler, Handle_else, Ttl}}),
    {ok, Ctx}.

