-module(telega@polling).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([default_settings/0, retry_delay/1, stops_polling/1, calculate_new_offset/2, supervised/8, stop_worker/1, start_polling/6, start_polling_default/2, start_polling_with_offset/7, start_polling_with_notify/7, stop/1, get_status/1, get_config_info/1, is_running/1, wait_finish/1]).
-export_type([polling_config/0, polling_settings/0, poller/0, poller_status/0, polling_message/0, polling_state/0]).
-moduledoc(~" Long polling implementation for Telegram Bot API.

 This module provides long polling as an alternative to webhooks for receiving updates.
 A polling worker actor continuously fetches updates from Telegram and dispatches them
 to the bot's message handlers.

 ## Supervised mode (recommended)

 When using `telega.start()`, the polling worker is automatically started
 inside the supervision tree as a `Permanent` child. No manual setup is needed:

 ```gleam
 let assert Ok(_bot) =
   telega.new(api_client)
   |> telega.router(router)
   |> telega.start()

 process.sleep_forever()
 ```

 Use `telega.polling(settings)` on the builder to customize timeout, limit
 and poll interval before calling `telega.start()`.

 ## Manual mode

 For advanced use cases (custom offsets, separate lifecycle management),
 start polling manually:

 ```gleam
 let assert Ok(poller) =
   polling.start_polling_default(
     client: telega.get_api_config(bot),
     bot: telega.get_bot_subject_internal(bot),
   )
 ```

 ## Concurrency and backpressure

 Updates are dispatched to the bot without waiting for their handlers to
 finish, so a slow handler in one chat never holds up another chat or the
 next `getUpdates`. Ordering is preserved: the poller sends updates in the
 order Telegram returned them, and each chat has a single actor, so updates
 of the *same* chat are still handled one after another.

 To keep a burst from piling up without bound, the worker stops fetching
 once `limit` updates are in flight and resumes as soon as one settles —
 i.e. at most one `getUpdates` batch is being handled at a time. Tune it
 with `telega.polling(PollingSettings(..default_settings(), limit:))`.

 ## Error handling

 The worker retries forever with exponential backoff capped at one minute,
 so an outage of any length — a network partition, a Telegram incident, a
 webhook that is still registered (`409`) — is survived rather than turned
 into a stopped bot.

 Only errors that cannot resolve themselves stop polling: `401` (invalid
 token) and `404` (bot deleted). Those invoke the optional `on_stop`
 callback.

 `deleteWebhook` is called by the worker itself, lazily and with the same
 backoff, instead of in its `init` — a failing call there would have made
 the restart fail too, and taken the supervision tree down with it.").

-type polling_config() :: {polling_config, telega@client:telegram_client(), gleam@erlang@process:subject(telega@bot:bot_message()), integer(), integer(), list(binary()), integer(), gleam@option:option(fun((telega@error:telega_error()) -> nil))}.

-type polling_settings() :: {polling_settings, integer(), integer(), integer(), gleam@option:option(fun((telega@error:telega_error()) -> nil))}.

-opaque poller() :: {poller, gleam@erlang@process:subject(polling_message()), polling_config()}.

-type poller_status() :: starting | running | stopped | {failed, binary()}.

-opaque polling_message() :: {start_polling, gleam@option:option(integer())} | stop_polling | {poll_next, integer()} | {inject_updates, list(telega@model@types:update()), integer()} | {set_self, gleam@erlang@process:subject(polling_message())} | {handle_error, telega@error:telega_error(), integer()} | {get_status, gleam@erlang@process:subject(poller_status())} | update_settled | {capacity_timeout, integer(), integer()}.

-type polling_state() :: {polling_state, polling_config(), gleam@option:option(integer()), boolean(), gleam@option:option(gleam@erlang@process:subject(polling_message())), integer(), gleam@erlang@process:subject(boolean()), integer(), gleam@option:option(integer()), integer(), boolean()}.

-spec default_settings() -> polling_settings().
-doc(~" The polling settings a bot uses when it does not ask for others:
 a 30 second long poll, 100 updates per batch, a 1 second interval and no
 `on_stop` hook.").
default_settings() ->
    {polling_settings, 30, 100, 1000, none}.

-spec create_config(telega@client:telegram_client(), gleam@erlang@process:subject(telega@bot:bot_message()), integer(), integer(), list(binary()), integer(), gleam@option:option(fun((telega@error:telega_error()) -> nil))) -> polling_config().
-doc(~" Internal function to create default polling configuration").
create_config(Client, Bot, Timeout, Limit, Allowed_updates, Poll_interval, On_stop) ->
    {polling_config, Client, Bot, Timeout, Limit, Allowed_updates, Poll_interval, On_stop}.

-spec max_in_flight(polling_config()) -> integer().
-doc(~" How many updates the poller keeps in flight before it stops fetching more.

 Bounded by the batch size, so at most one `getUpdates` batch is being
 handled at a time — tune it with `telega.polling(PollingSettings(..))`.").
max_in_flight(Config) ->
    gleam@int:max(1, erlang:element(5, Config)).

-spec init_state(polling_config(), gleam@erlang@process:subject(polling_message()), gleam@erlang@process:subject(boolean())) -> polling_state().
init_state(Config, Self, Ack) ->
    {polling_state, Config, none, false, {some, Self}, 0, Ack, 0, none, 0, false}.

-spec polling_selector(gleam@erlang@process:subject(polling_message()), gleam@erlang@process:subject(boolean())) -> gleam@erlang@process:selector(polling_message()).
polling_selector(Self, Ack) ->
    _pipe = gleam_erlang_ffi:new_selector(),
    _pipe@1 = gleam@erlang@process:select(_pipe, Self),
    gleam@erlang@process:select_map(_pipe@1, Ack, fun(_) ->
        update_settled
    end).

-spec send_self(polling_state(), polling_message()) -> nil.
send_self(State, Message) ->
    case erlang:element(5, State) of
        {some, Self} ->
            gleam@erlang@process:send(Self, Message);

        none ->
            telega@internal@log:error(~"No self reference available for polling")
    end.

-spec retry_delay(integer()) -> integer().
-doc(false).
retry_delay(Attempt) ->
    Steps = gleam@int:clamp(Attempt - 1, 0, 6),
    gleam@int:min(60000, erlang:'bsl'(1000, Steps)).

-spec stops_polling(telega@error:telega_error()) -> boolean().
-doc(false).
stops_polling(Error) ->
    case Error of
        {telegram_api_error, 401, _, _} ->
            true;

        {telegram_api_error, 404, _, _} ->
            true;

        _ ->
            false
    end.

-spec calculate_new_offset(list(telega@model@types:update()), integer()) -> integer().
-doc(~" Calculate the next offset based on received updates").
calculate_new_offset(Updates, Current_offset) ->
    case Updates of
        [] ->
            Current_offset;

        _ ->
            case gleam@list:last(Updates) of
                {ok, Update} ->
                    erlang:element(2, Update) + 1;

                {error, _} ->
                    Current_offset
            end
    end.

-spec process_update(gleam@erlang@process:subject(telega@bot:bot_message()), gleam@erlang@process:subject(boolean()), telega@model@types:update()) -> nil.
-doc(~" Convert a raw update and dispatch it to the bot. The bot answers `ack` once
 the update settles, which is what keeps the in-flight count honest.").
process_update(Bot_subject, Ack, Update) ->
    telega@bot:dispatch_update(Bot_subject, telega@update:raw_to_update(Update), Ack).

-spec dispatch_updates(polling_state(), list(telega@model@types:update())) -> integer().
-doc(~" Hand every update to the bot without waiting for it to be handled, so a slow
 handler in one chat cannot hold up other chats or the next `getUpdates`.
 Sends stay in poller order, so updates of the same chat keep their order.").
dispatch_updates(State, Updates) ->
    gleam@list:each(Updates, fun(Update) ->
        process_update(erlang:element(3, erlang:element(2, State)), erlang:element(7, State), Update)
    end),
    erlang:length(Updates).

-spec schedule_next_poll(polling_state(), integer()) -> nil.
-doc(~" Schedule the next poll").
schedule_next_poll(State, Offset) ->
    Delay = case erlang:element(4, erlang:element(2, State)) of
        0 ->
            erlang:element(7, erlang:element(2, State));

        _ ->
            10
    end,
    case erlang:element(5, State) of
        {some, Self} ->
            gleam@erlang@process:send_after(Self, Delay, {poll_next, Offset}),
            nil;

        none ->
            nil
    end.

-spec poll_updates(polling_state(), integer()) -> {ok, {integer(), integer()}} | {error, telega@error:telega_error()}.
-doc(~" Poll for updates and dispatch them. Returns the next offset and how many
 updates were dispatched (and are therefore in flight).").
poll_updates(State, Offset) ->
    Parameters = {get_updates_parameters, {some, Offset}, {some, erlang:element(5, erlang:element(2, State))}, {some, erlang:element(4, erlang:element(2, State))}, case erlang:element(6, erlang:element(2, State)) of
        [] ->
            none;

        Updates ->
            {some, Updates}
    end},
    gleam@result:'try'(telega@api:get_updates(erlang:element(2, erlang:element(2, State)), {some, Parameters}), fun(Updates@1) ->
        Dispatched = dispatch_updates(State, Updates@1),
        {ok, {calculate_new_offset(Updates@1, Offset), Dispatched}}
    end).

-spec poll_now(polling_state(), integer()) -> gleam@otp@actor:next(polling_state(), polling_message()).
poll_now(State, Offset) ->
    case poll_updates(State, Offset) of
        {ok, {New_offset, Dispatched}} ->
            schedule_next_poll(State, New_offset),
            gleam@otp@actor:continue({polling_state, erlang:element(2, State), {some, New_offset}, erlang:element(4, State), erlang:element(5, State), 0, erlang:element(7, State), erlang:element(8, State) + Dispatched, erlang:element(9, State), erlang:element(10, State), erlang:element(11, State)});

        {error, Error} ->
            send_self(State, {handle_error, Error, Offset}),
            gleam@otp@actor:continue(State)
    end.

-spec pause_for_capacity(polling_state(), integer()) -> gleam@otp@actor:next(polling_state(), polling_message()).
-doc(~" Stop fetching until dispatched updates settle. Schedules a one-shot backstop
 so a handler that never answers cannot silence the poller for good.").
pause_for_capacity(State, Offset) ->
    case erlang:element(9, State) of
        {some, _} ->
            gleam@otp@actor:continue(State);

        none ->
            Epoch = erlang:element(10, State) + 1,
            State@1 = {polling_state, erlang:element(2, State), erlang:element(3, State), erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), erlang:element(7, State), erlang:element(8, State), {some, Offset}, Epoch, erlang:element(11, State)},
            case erlang:element(5, State@1) of
                {some, Self} ->
                    gleam@erlang@process:send_after(Self, 60000, {capacity_timeout, Offset, Epoch}),
                    nil;

                none ->
                    nil
            end,
            gleam@otp@actor:continue(State@1)
    end.

-spec handle_polling_message(polling_state(), polling_message()) -> gleam@otp@actor:next(polling_state(), polling_message()).
-doc(~" Handle messages in the polling worker").
handle_polling_message(State, Message) ->
    case Message of
        {set_self, Subject} ->
            gleam@otp@actor:continue({polling_state, erlang:element(2, State), erlang:element(3, State), erlang:element(4, State), {some, Subject}, erlang:element(6, State), erlang:element(7, State), erlang:element(8, State), erlang:element(9, State), erlang:element(10, State), erlang:element(11, State)});

        {start_polling, Offset} ->
            State@1 = {polling_state, erlang:element(2, State), Offset, true, erlang:element(5, State), erlang:element(6, State), erlang:element(7, State), erlang:element(8, State), erlang:element(9, State), erlang:element(10, State), erlang:element(11, State)},
            case erlang:element(11, State@1) of
                true ->
                    send_self(State@1, {poll_next, gleam@option:unwrap(Offset, 0)}),
                    gleam@otp@actor:continue({polling_state, erlang:element(2, State@1), erlang:element(3, State@1), erlang:element(4, State@1), erlang:element(5, State@1), 0, erlang:element(7, State@1), erlang:element(8, State@1), erlang:element(9, State@1), erlang:element(10, State@1), erlang:element(11, State@1)});

                false ->
                    case telega@api:delete_webhook(erlang:element(2, erlang:element(2, State@1))) of
                        {ok, _} ->
                            State@2 = {polling_state, erlang:element(2, State@1), erlang:element(3, State@1), erlang:element(4, State@1), erlang:element(5, State@1), 0, erlang:element(7, State@1), erlang:element(8, State@1), erlang:element(9, State@1), erlang:element(10, State@1), true},
                            send_self(State@2, {poll_next, gleam@option:unwrap(Offset, 0)}),
                            gleam@otp@actor:continue(State@2);

                        {error, Err} ->
                            Attempts = erlang:element(6, State@1) + 1,
                            telega@internal@log:warning(<<<<<<<<"Failed to delete the webhook before polling (attempt "/utf8, (erlang:integer_to_binary(Attempts))/binary>>/binary, "): "/utf8>>/binary, (telega@error:to_string(Err))/binary>>/binary, " - retrying"/utf8>>),
                            case erlang:element(5, State@1) of
                                {some, Self} ->
                                    gleam@erlang@process:send_after(Self, retry_delay(Attempts), {start_polling, Offset}),
                                    nil;

                                none ->
                                    nil
                            end,
                            gleam@otp@actor:continue({polling_state, erlang:element(2, State@1), erlang:element(3, State@1), erlang:element(4, State@1), erlang:element(5, State@1), Attempts, erlang:element(7, State@1), erlang:element(8, State@1), erlang:element(9, State@1), erlang:element(10, State@1), erlang:element(11, State@1)})
                    end
            end;

        stop_polling ->
            gleam@otp@actor:continue({polling_state, erlang:element(2, State), erlang:element(3, State), false, erlang:element(5, State), erlang:element(6, State), erlang:element(7, State), erlang:element(8, State), erlang:element(9, State), erlang:element(10, State), erlang:element(11, State)});

        {get_status, Reply_with} ->
            Status = case {erlang:element(4, State), erlang:element(11, State)} of
                {true, true} ->
                    running;

                {true, false} ->
                    starting;

                {false, _} ->
                    stopped
            end,
            gleam@erlang@process:send(Reply_with, Status),
            gleam@otp@actor:continue(State);

        {poll_next, Offset@1} ->
            case erlang:element(4, State) of
                false ->
                    gleam@otp@actor:continue(State);

                true ->
                    case erlang:element(8, State) >= max_in_flight(erlang:element(2, State)) of
                        true ->
                            pause_for_capacity(State, Offset@1);

                        false ->
                            poll_now(State, Offset@1)
                    end
            end;

        update_settled ->
            In_flight = gleam@int:max(0, erlang:element(8, State) - 1),
            State@3 = {polling_state, erlang:element(2, State), erlang:element(3, State), erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), erlang:element(7, State), In_flight, erlang:element(9, State), erlang:element(10, State), erlang:element(11, State)},
            Capacity = max_in_flight(erlang:element(2, State@3)),
            case erlang:element(9, State@3) of
                {some, Offset@2} when In_flight < Capacity ->
                    State@4 = {polling_state, erlang:element(2, State@3), erlang:element(3, State@3), erlang:element(4, State@3), erlang:element(5, State@3), erlang:element(6, State@3), erlang:element(7, State@3), erlang:element(8, State@3), none, erlang:element(10, State@3), erlang:element(11, State@3)},
                    send_self(State@4, {poll_next, Offset@2}),
                    gleam@otp@actor:continue(State@4);

                _ ->
                    gleam@otp@actor:continue(State@3)
            end;

        {capacity_timeout, Offset@3, Epoch} ->
            Stale = erlang:element(10, State) /= Epoch,
            case erlang:element(9, State) of
                {some, _} when not Stale ->
                    telega@internal@log:warning(<<<<"Polling stalled: "/utf8, (gleam@string:inspect(erlang:element(8, State)))/binary>>/binary, " dispatched update(s) never settled — resuming intake"/utf8>>),
                    State@5 = {polling_state, erlang:element(2, State), erlang:element(3, State), erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), erlang:element(7, State), 0, none, erlang:element(10, State), erlang:element(11, State)},
                    send_self(State@5, {poll_next, Offset@3}),
                    gleam@otp@actor:continue(State@5);

                _ ->
                    gleam@otp@actor:continue(State)
            end;

        {inject_updates, Updates, Offset@4} ->
            Dispatched = dispatch_updates(State, Updates),
            New_offset = calculate_new_offset(Updates, Offset@4),
            gleam@otp@actor:continue({polling_state, erlang:element(2, State), {some, New_offset}, erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), erlang:element(7, State), erlang:element(8, State) + Dispatched, erlang:element(9, State), erlang:element(10, State), erlang:element(11, State)});

        {handle_error, Error, Offset@5} ->
            New_consecutive_errors = erlang:element(6, State) + 1,
            case stops_polling(Error) of
                true ->
                    telega@internal@log:error(<<<<<<<<"Critical polling error (consecutive: "/utf8, (gleam@string:inspect(New_consecutive_errors))/binary>>/binary, "): "/utf8>>/binary, (telega@error:to_string(Error))/binary>>/binary, " - stopping polling"/utf8>>),
                    case erlang:element(8, erlang:element(2, State)) of
                        {some, Callback} ->
                            Callback(Error);

                        none ->
                            nil
                    end,
                    gleam@otp@actor:stop();

                false ->
                    Is_timeout = Error =:= fetch_timeout_error,
                    case Is_timeout of
                        true ->
                            case New_consecutive_errors > 10 of
                                true ->
                                    telega@internal@log:warning(<<<<"Persistent timeout issues detected (count: "/utf8, (gleam@string:inspect(New_consecutive_errors))/binary>>/binary, ")"/utf8>>);

                                false ->
                                    nil
                            end;

                        false ->
                            telega@internal@log:error(<<<<<<<<"Polling error (consecutive: "/utf8, (gleam@string:inspect(New_consecutive_errors))/binary>>/binary, "): "/utf8>>/binary, (telega@error:to_string(Error))/binary>>/binary, " - retrying"/utf8>>)
                    end,
                    Delay = retry_delay(New_consecutive_errors),
                    {Retry_message, Webhook_deleted} = case Error of
                        {telegram_api_error, 409, _, _} ->
                            {{start_polling, {some, Offset@5}}, false};

                        _ ->
                            {{poll_next, Offset@5}, erlang:element(11, State)}
                    end,
                    case erlang:element(5, State) of
                        {some, Self@1} ->
                            gleam@erlang@process:send_after(Self@1, Delay, Retry_message),
                            nil;

                        none ->
                            nil
                    end,
                    gleam@otp@actor:continue({polling_state, erlang:element(2, State), erlang:element(3, State), erlang:element(4, State), erlang:element(5, State), New_consecutive_errors, erlang:element(7, State), erlang:element(8, State), erlang:element(9, State), erlang:element(10, State), Webhook_deleted})
            end
    end.

-spec start_polling_worker(polling_config()) -> {ok, gleam@erlang@process:subject(polling_message())} | {error, gleam@otp@actor:start_error()}.
-doc(~" Start the polling worker actor").
start_polling_worker(Config) ->
    gleam@result:'try'(begin
        _pipe = gleam@otp@actor:new_with_initialiser(1000, fun(Self) ->
            Ack = gleam@erlang@process:new_subject(),
            _pipe@1 = init_state(Config, Self, Ack),
            _pipe@2 = gleam@otp@actor:initialised(_pipe@1),
            _pipe@3 = gleam@otp@actor:selecting(_pipe@2, polling_selector(Self, Ack)),
            _pipe@4 = gleam@otp@actor:returning(_pipe@3, Self),
            {ok, _pipe@4}
        end),
        _pipe@1 = gleam@otp@actor:on_message(_pipe, fun handle_polling_message/2),
        gleam@otp@actor:start(_pipe@1)
    end, fun(Started) ->
        {ok, erlang:element(3, Started)}
    end).

-spec supervised(telega@client:telegram_client(), gleam@erlang@process:subject(telega@bot:bot_message()), integer(), integer(), list(binary()), integer(), gleam@option:option(fun((telega@error:telega_error()) -> nil)), gleam@erlang@process:name(polling_message())) -> gleam@otp@supervision:child_specification(gleam@erlang@process:subject(polling_message())).
-doc(~" Create a `ChildSpecification` for running polling inside a supervision tree.
 The polling worker will automatically delete the webhook and start polling.").
supervised(Client, Bot, Timeout, Limit, Allowed_updates, Poll_interval, On_stop, Name) ->
    _pipe = gleam@otp@supervision:worker(fun() ->
        Config = create_config(Client, Bot, Timeout, Limit, Allowed_updates, Poll_interval, On_stop),
        gleam@result:'try'(begin
            _pipe@1 = gleam@otp@actor:new_with_initialiser(1000, fun(Self) ->
                Ack = gleam@erlang@process:new_subject(),
                _pipe@2 = init_state(Config, Self, Ack),
                _pipe@3 = gleam@otp@actor:initialised(_pipe@2),
                _pipe@4 = gleam@otp@actor:selecting(_pipe@3, polling_selector(Self, Ack)),
                _pipe@5 = gleam@otp@actor:returning(_pipe@4, Self),
                {ok, _pipe@5}
            end),
            _pipe@2 = gleam@otp@actor:on_message(_pipe@1, fun handle_polling_message/2),
            _pipe@3 = gleam@otp@actor:named(_pipe@2, Name),
            gleam@otp@actor:start(_pipe@3)
        end, fun(Started) ->
            gleam@erlang@process:send(erlang:element(3, Started), {start_polling, none}),
            {ok, Started}
        end)
    end),
    gleam@otp@supervision:restart(_pipe, permanent).

-spec stop_worker(gleam@erlang@process:subject(polling_message())) -> nil.
-doc(~" Stop a supervised polling worker by its subject.

 Sends `StopPolling`, which makes the worker stop fetching new updates after
 its current batch. Used by graceful shutdown to halt intake before draining.").
stop_worker(Worker) ->
    gleam@erlang@process:send(Worker, stop_polling).

-spec start_polling_internal(polling_config(), gleam@option:option(integer())) -> {ok, poller()} | {error, telega@error:telega_error()}.
-doc(~" Internal function to start polling with given configuration and offset").
start_polling_internal(Config, Offset) ->
    gleam@result:'try'(begin
        _pipe = start_polling_worker(Config),
        gleam@result:map_error(_pipe, fun(Err) ->
            {actor_error, <<"Failed to start polling worker: "/utf8, (gleam@string:inspect(Err))/binary>>}
        end)
    end, fun(Worker) ->
        gleam@erlang@process:send(Worker, {start_polling, Offset}),
        {ok, {poller, Worker, Config}}
    end).

-spec start_polling(telega@client:telegram_client(), gleam@erlang@process:subject(telega@bot:bot_message()), integer(), integer(), list(binary()), integer()) -> {ok, poller()} | {error, telega@error:telega_error()}.
-doc(~" Start polling with the given client and bot subject.").
start_polling(Client, Bot, Timeout, Limit, Allowed_updates, Poll_interval) ->
    Config = create_config(Client, Bot, Timeout, Limit, Allowed_updates, Poll_interval, none),
    start_polling_internal(Config, none).

-spec start_polling_default(telega@client:telegram_client(), gleam@erlang@process:subject(telega@bot:bot_message())) -> {ok, poller()} | {error, telega@error:telega_error()}.
-doc(~" Start polling with default configuration.").
start_polling_default(Client, Bot) ->
    start_polling(Client, Bot, 30, 100, [], 1000).

-spec start_polling_with_offset(telega@client:telegram_client(), gleam@erlang@process:subject(telega@bot:bot_message()), integer(), integer(), integer(), list(binary()), integer()) -> {ok, poller()} | {error, telega@error:telega_error()}.
-doc(~" Start polling with a custom offset.").
start_polling_with_offset(Client, Bot, Offset, Timeout, Limit, Allowed_updates, Poll_interval) ->
    Config = create_config(Client, Bot, Timeout, Limit, Allowed_updates, Poll_interval, none),
    start_polling_internal(Config, {some, Offset}).

-spec start_polling_with_notify(telega@client:telegram_client(), gleam@erlang@process:subject(telega@bot:bot_message()), integer(), integer(), list(binary()), integer(), fun((telega@error:telega_error()) -> nil)) -> {ok, poller()} | {error, telega@error:telega_error()}.
-doc(~" Start polling with a notification callback for when polling stops due to errors.
 The callback will be invoked with the error that caused polling to stop.").
start_polling_with_notify(Client, Bot, Timeout, Limit, Allowed_updates, Poll_interval, On_stop) ->
    Config = create_config(Client, Bot, Timeout, Limit, Allowed_updates, Poll_interval, {some, On_stop}),
    start_polling_internal(Config, none).

-spec stop(poller()) -> nil.
-doc(~" Stop polling").
stop(Poller) ->
    gleam@erlang@process:send(erlang:element(2, Poller), stop_polling).

-spec get_status(poller()) -> poller_status().
-doc(~" Get the current status of the poller, as the worker itself sees it.

 A worker that is gone — stopped, or ended by a fatal error — reports
 `Stopped`; the error behind a fatal stop is delivered to the `on_stop`
 callback, not through the status.").
get_status(Poller) ->
    case gleam@erlang@process:subject_owner(erlang:element(2, Poller)) of
        {error, nil} ->
            stopped;

        {ok, Pid} ->
            Monitor = gleam@erlang@process:monitor(Pid),
            Reply = gleam@erlang@process:new_subject(),
            gleam@erlang@process:send(erlang:element(2, Poller), {get_status, Reply}),
            Selector = begin
                _pipe = gleam_erlang_ffi:new_selector(),
                _pipe@1 = gleam@erlang@process:select(_pipe, Reply),
                gleam@erlang@process:select_specific_monitor(_pipe@1, Monitor, fun(_) ->
                    stopped
                end)
            end,
            Status = gleam_erlang_ffi:select(Selector, 1000),
            gleam@erlang@process:demonitor_process(Monitor),
            gleam@result:unwrap(Status, stopped)
    end.

-spec get_config_info(poller()) -> {integer(), integer(), list(binary()), integer()}.
-doc(~" Get the polling configuration metadata").
get_config_info(Poller) ->
    {erlang:element(4, erlang:element(3, Poller)), erlang:element(5, erlang:element(3, Poller)), erlang:element(6, erlang:element(3, Poller)), erlang:element(7, erlang:element(3, Poller))}.

-spec is_running(poller()) -> boolean().
-doc(~" Check if poller is running").
is_running(Poller) ->
    case get_status(Poller) of
        running ->
            true;

        _ ->
            false
    end.

-spec wait_finish(poller()) -> nil.
-doc(~" Wait for the poller to finish
 This function blocks indefinitely until the polling worker stops").
wait_finish(Poller) ->
    case gleam@erlang@process:subject_owner(erlang:element(2, Poller)) of
        {ok, Pid} ->
            Monitor = gleam@erlang@process:monitor(Pid),
            Selector = begin
                _pipe = gleam_erlang_ffi:new_selector(),
                gleam@erlang@process:select_specific_monitor(_pipe, Monitor, fun(_) ->
                    nil
                end)
            end,
            gleam_erlang_ffi:select(Selector);

        {error, _} ->
            gleam_erlang_ffi:sleep_forever()
    end.

