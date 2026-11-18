-module(telega@chat_action).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([with_action_every/4, with_action/3]).
-export_type([action/0, worker_message/0]).
-moduledoc(~" Keeps a chat action indicator (\"typing…\", \"sending photo…\") alive while
 a long-running handler executes.

 Telegram clears a chat action after ~5 seconds, so a single
 `api.send_chat_action` call is not enough for slow handlers. `with_action`
 re-sends the action every ~4 seconds until the wrapped function returns:

 ```gleam
 import telega/chat_action

 fn handler(ctx, _) {
   use <- chat_action.with_action(ctx, chat_action.Typing)
   // ... long-running work: LLM call, file processing, etc.
   reply.with_text(ctx, \"Done!\")
 }
 ```

 The repeating sender runs in an unlinked worker process that monitors the
 caller: it stops when the wrapped function returns *or* when the calling
 process dies, so no processes are leaked even if the handler crashes.").

-type action() :: typing | upload_photo | record_video | upload_video | record_voice | upload_voice | upload_document | choose_sticker | find_location | record_video_note | upload_video_note.

-type worker_message() :: stop_worker.

-spec worker_loop(telega@client:telegram_client(), telega@model@types:send_chat_action_parameters(), integer(), gleam@erlang@process:selector(worker_message())) -> nil.
worker_loop(Client, Parameters, Interval, Selector) ->
    case gleam_erlang_ffi:select(Selector, Interval) of
        {ok, stop_worker} ->
            nil;

        {error, nil} ->
            _ = telega@api:send_chat_action(Client, Parameters),
            worker_loop(Client, Parameters, Interval, Selector)
    end.

-spec to_model_action(action()) -> telega@model@types:chat_action().
to_model_action(Action) ->
    case Action of
        typing ->
            typing;

        upload_photo ->
            upload_photo;

        record_video ->
            record_video;

        upload_video ->
            upload_video;

        record_voice ->
            record_voice;

        upload_voice ->
            upload_voice;

        upload_document ->
            upload_document;

        choose_sticker ->
            choose_sticker;

        find_location ->
            find_location;

        record_video_note ->
            record_video_note;

        upload_video_note ->
            upload_video_note
    end.

-spec with_action_every(telega@context:context(any(), any(), any()), action(), integer(), fun(() -> BASL)) -> BASL.
-doc(~" Same as `with_action` but with a custom re-send interval in milliseconds.
 Useful for tests and for long uploads where a different cadence is needed.").
with_action_every(Ctx, Action, Interval, Run) ->
    Client = erlang:element(5, erlang:element(4, Ctx)),
    Parameters = {send_chat_action_parameters, {int, erlang:element(3, erlang:element(3, Ctx))}, telega@update:business_connection_id(erlang:element(3, Ctx)), telega@update:message_thread_id(erlang:element(3, Ctx)), to_model_action(Action)},
    _ = telega@api:send_chat_action(Client, Parameters),
    Interval@1 = gleam@int:max(Interval, 1),
    Caller = erlang:self(),
    Handshake = gleam@erlang@process:new_subject(),
    proc_lib:spawn(fun() ->
        Stop = gleam@erlang@process:new_subject(),
        gleam@erlang@process:send(Handshake, Stop),
        Monitor = gleam@erlang@process:monitor(Caller),
        Selector = begin
            _pipe = gleam_erlang_ffi:new_selector(),
            _pipe@1 = gleam@erlang@process:select(_pipe, Stop),
            gleam@erlang@process:select_specific_monitor(_pipe@1, Monitor, fun(_) ->
                stop_worker
            end)
        end,
        worker_loop(Client, Parameters, Interval@1, Selector)
    end),
    Stop = gleam@erlang@process:'receive'(Handshake, 1000),
    Result = Run(),
    case Stop of
        {ok, Stop@1} ->
            gleam@erlang@process:send(Stop@1, stop_worker);

        {error, nil} ->
            nil
    end,
    Result.

-spec with_action(telega@context:context(any(), any(), any()), action(), fun(() -> BASE)) -> BASE.
-doc(~" Sends `action` immediately and then re-sends it every ~4 seconds while
 `run` executes. Returns the result of `run`.

 ```gleam
 use <- chat_action.with_action(ctx, chat_action.Typing)
 slow_work(ctx)
 ```").
with_action(Ctx, Action, Run) ->
    with_action_every(Ctx, Action, 4000, Run).

