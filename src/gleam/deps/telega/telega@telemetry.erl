-module(telega@telemetry).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([execute/3, attach_many/3, detach/1, monotonic_time/0, system_time/0, native_to_millisecond/1, span/3]).
-export_type([value/0]).
-moduledoc(~" Telemetry events for production observability.

 Telega emits [`telemetry`](https://hexdocs.pm/telemetry/) events at every
 key point of the update lifecycle, so standard BEAM exporters (PromEx,
 `opentelemetry_telemetry`, custom handlers) work out of the box.
 Emitting an event with no attached handlers is nearly free (a single ETS
 lookup), so instrumentation costs nothing until you attach a handler.

 ## Event reference

 | Event | Measurements | Metadata |
 |---|---|---|
 | `telega.update.start` | `system_time` | `update_type`, `chat_id`, `from_id`, `update_id` |
 | `telega.update.stop` | `duration` | `update_type`, `chat_id`, `from_id`, `update_id`, `route`, `router` |
 | `telega.update.exception` | `duration` | `error`, `update_type`, `chat_id`, `from_id`, `update_id`, `route`, `router` |
 | `telega.api_call.start` | `system_time` | `method` |
 | `telega.api_call.stop` | `duration` | `method`, `status` |
 | `telega.api_call.exception` | `duration` | `method`, `error` |
 | `telega.api_call.retry` | `retry_after` (ms) | `method`, `attempt` |
 | `telega.request_queue.depth` | `depth` | `rule_id`, `priority` |
 | `telega.rate_limit.hit` | `count` | `update_type`, `chat_id`, `from_id` |
 | `telega.handler.timeout` | `timeout` (ms) | `update_type`, `chat_id`, `from_id` |
 | `telega.chat_instance.spawn` | `count` | `chat_id`, `from_id` |
 | `telega.chat_instance.terminate` | `count` | `key`, `reason` |
 | `telega.chat_instance.down` | `unanswered` | `key` |
 | `telega.chat_instance.hibernate` | `count` | `key` |
 | `telega.session.load_error` | `count` | `key`, `policy` |
 | `telega.storage.decode_error` | `count` | `kind`, `key` |
 | `telega.dead_letter.recorded` | `count` | `key`, `update_id` |
 | `telega.flow.step` | `duration` | `flow_name`, `step` |
 | `telega.flow.timeout` | `count` | `flow_name`, `step` |
 | `telega.flow.cancel` | `count` | `flow_name`, `step` |
 | `telega.flow.exit` | `count` | `flow_name`, `step` |
 | `telega.flow.error` | `count` | `flow_name`, `step`, `reason` |
 | `telega.flow.wait_in_step` | `count` | `flow_name` |
 | `telega.dialog.action` | `count` | `dialog_id`, `window_id`, `action_id` |
 | `telega.dialog.render` | `duration` | `dialog_id`, `window_id` |
 | `telega.dialog.render_error` | `count` | `dialog_id`, `window_id` |
 | `telega.dialog.error` | `count` | `dialog_id`, `window_id` |
 | `telega.dialog.sub_start` / `sub_done` / `sub_cancel` | `count` | `dialog_id`, `window_id` |
 | `telega.job.run` | `count` | `id`, `handler` |
 | `telega.job.error` | `count` | `id`, `reason` |
 | `telega.shutdown.start` | `system_time` | — |
 | `telega.shutdown.stop` | `duration`, `drained` | `timed_out` |

 Every name is a constant in this module (`telemetry.update_stop`,
 `telemetry.flow_step`, …), so a handler attaches to the same value the
 library emits.

 - Update and API call events follow the **span convention**
   (`start`/`stop`/`exception` with a monotonic `duration`), the same
   pattern used by Phoenix and Ecto.
 - `duration` and `system_time` are in **native time units** — convert
   with `native_to_millisecond`.
 - `telega.update.exception` fires when a handler returns `Error(...)`,
   before your `catch_handler` runs.
 - `telega.chat_instance.terminate` fires only for abnormal stops;
   `reason` tells you which.
 - `telega.chat_instance.down` fires when a monitored instance exits with
   updates still unanswered; `unanswered` is how many the bot answered
   `False` on its behalf.
 - `telega.dead_letter.recorded` fires once per update stored by the
   [dead-letter queue](dead_letter.html), which only exists if the bot was
   built with `telega.with_dead_letters`.
 - `route` names the route that claimed the update — `\"command:/start\"`,
   `\"callback:prefix:menu:\"`, `\"text:exact:hi\"`, `\"photo\"`, `\"fallback\"`,
   `\"unmatched\"`, or `\"conversation\"` for an update a pending `wait_*`
   consumed — and `router` names the leaf router (the tree branch) it came
   from. Both are absent from `start`, which is emitted before the router
   has picked anything; correlate on `update_id`. Read them from inside a
   handler with `router.matched_route`/`router.matched_router`.
 - `telega.rate_limit.hit` fires for every update rejected by
   `router.with_rate_limit`.
 - `telega.shutdown.start`/`stop` wrap `telega.shutdown`'s graceful drain;
   `drained` is the number of in-flight updates waited for and `timed_out`
   is `True` if the drain timeout elapsed first.

 ## Attaching a handler

 `attach_many` subscribes one handler (identified by a unique id) to a
 list of events. The handler receives the event name, measurements, and
 metadata as lists of pairs:

 ```gleam
 import gleam/int
 import gleam/io
 import gleam/list
 import telega/telemetry

 pub fn attach_slow_update_logger() {
   telemetry.attach_many(
     id: \"my-bot-slow-updates\",
     events: [[\"telega\", \"update\", \"stop\"]],
     handler: fn(_event, measurements, metadata) {
       let assert Ok(duration) = list.key_find(measurements, \"duration\")
       let ms = telemetry.native_to_millisecond(duration)

       case ms > 1000 {
         True -> {
           let update_type = case list.key_find(metadata, \"update_type\") {
             Ok(telemetry.StringValue(t)) -> t
             _ -> \"unknown\"
           }
           io.println(
             \"slow update: \" <> update_type <> \" took \" <> int.to_string(ms) <> \"ms\",
           )
         }
         False -> Nil
       }
     },
   )
 }
 ```

 Call it once at startup, before `telega.start()` /
 `telega.start()`. Detach with `telemetry.detach(\"my-bot-slow-updates\")`.

 **Handlers run synchronously in the process that emitted the event.**
 Keep them fast, never call the Telegram API from a handler, and offload
 anything heavy to another process (see below). A handler that crashes is
 automatically detached by telemetry.

 ## Forwarding events to a process

 To get events out of the hot path, forward them to a subject and consume
 them from your own process (an actor, a metrics aggregator, a test
 assertion):

 ```gleam
 import gleam/erlang/process
 import telega/telemetry

 pub type Event {
   Event(
     name: List(String),
     measurements: List(#(String, Int)),
     metadata: List(#(String, telemetry.Value)),
   )
 }

 pub fn attach_forwarder(
   id id: String,
   events events: List(List(String)),
 ) -> process.Subject(Event) {
   let subject = process.new_subject()
   telemetry.attach_many(id:, events:, handler: fn(name, measurements, metadata) {
     process.send(subject, Event(name:, measurements:, metadata:))
   })
   subject
 }
 ```

 This is also the easiest way to assert on telemetry in tests:

 ```gleam
 pub fn api_call_emits_stop_test() {
   let subject =
     attach_forwarder(id: \"test-api-call\", events: [
       [\"telega\", \"api_call\", \"stop\"],
     ])

   // ... call the bot / client ...

   let assert Ok(Event(name:, ..)) = process.receive(subject, 100)
   assert name == [\"telega\", \"api_call\", \"stop\"]

   telemetry.detach(\"test-api-call\")
 }
 ```

 ## Exporters

 Because events follow the standard telemetry span convention, any BEAM
 exporter can consume them — attach it to the event names from the table
 above:

 - **Prometheus**: the [`prometheus`](https://hex.pm/packages/prometheus)
   Erlang package — register counters/histograms at startup and update
   them from an `attach_many` handler (convert durations with
   `native_to_millisecond`).
 - **Elixir releases**: [`telemetry_metrics`](https://hexdocs.pm/telemetry_metrics/) +
   [`telemetry_metrics_prometheus`](https://hexdocs.pm/telemetry_metrics_prometheus/),
   or a custom [PromEx](https://hexdocs.pm/prom_ex/) plugin — declare
   metrics like `counter(\"telega.update.stop.duration\")`.
 - **OpenTelemetry**: [`opentelemetry_telemetry`](https://hexdocs.pm/opentelemetry_telemetry/)
   bridges the `start`/`stop`/`exception` spans into traces.").

-type value() :: {string_value, binary()} | {int_value, integer()} | {float_value, float()} | {bool_value, boolean()}.

-spec value_to_dynamic(value()) -> gleam@dynamic:dynamic_().
value_to_dynamic(Value) ->
    case Value of
        {string_value, String} ->
            gleam_stdlib:identity(String);

        {int_value, Int} ->
            gleam_stdlib:identity(Int);

        {float_value, Float} ->
            gleam_stdlib:identity(Float);

        {bool_value, Bool} ->
            gleam_stdlib:identity(Bool)
    end.

-spec execute(list(binary()), list({binary(), integer()}), list({binary(), value()})) -> nil.
-doc(~" Emit a telemetry event.

 ```gleam
 telemetry.execute([\"telega\", \"update\", \"start\"], [#(\"system_time\", now)], [
   #(\"update_type\", telemetry.StringValue(\"text\")),
 ])
 ```").
execute(Event, Measurements, Metadata) ->
    _ = telemetry:execute(gleam@list:map(Event, fun erlang:binary_to_atom/1), begin
        _pipe = Measurements,
        _pipe@1 = gleam@list:map(_pipe, fun(Pair) ->
            {erlang:binary_to_atom(erlang:element(1, Pair)), erlang:element(2, Pair)}
        end),
        maps:from_list(_pipe@1)
    end, begin
        _pipe@2 = Metadata,
        _pipe@3 = gleam@list:map(_pipe@2, fun(Pair) ->
            {erlang:binary_to_atom(erlang:element(1, Pair)), value_to_dynamic(erlang:element(2, Pair))}
        end),
        maps:from_list(_pipe@3)
    end),
    nil.

-spec dynamic_to_value(gleam@dynamic:dynamic_()) -> value().
dynamic_to_value(Value) ->
    Decoder = gleam@dynamic@decode:one_of(gleam@dynamic@decode:map({decoder, fun gleam@dynamic@decode:decode_string/1}, fun(_value) ->
        {string_value, _value}
    end), [gleam@dynamic@decode:map({decoder, fun gleam@dynamic@decode:decode_bool/1}, fun(_value@1) ->
        {bool_value, _value@1}
    end), gleam@dynamic@decode:map({decoder, fun gleam@dynamic@decode:decode_int/1}, fun(_value@2) ->
        {int_value, _value@2}
    end), gleam@dynamic@decode:map({decoder, fun gleam@dynamic@decode:decode_float/1}, fun(_value@3) ->
        {float_value, _value@3}
    end)]),
    case gleam@dynamic@decode:run(Value, Decoder) of
        {ok, Value@1} ->
            Value@1;

        {error, _} ->
            {string_value, gleam@string:inspect(Value)}
    end.

-spec attach_many(binary(), list(list(binary())), fun((list(binary()), list({binary(), integer()}), list({binary(), value()})) -> nil)) -> nil.
-doc(~" Attach a handler to several events. The `id` must be unique.

 The handler runs synchronously in the process that emitted the event —
 keep it fast and never call the Telegram API from it. A handler that
 crashes is detached by telemetry.").
attach_many(Id, Events, Handler) ->
    _ = telemetry:attach_many(Id, gleam@list:map(Events, fun(Event) ->
        gleam@list:map(Event, fun erlang:binary_to_atom/1)
    end), fun(Event, Measurements, Metadata, _) ->
        Handler(gleam@list:map(Event, fun erlang:atom_to_binary/1), begin
            _pipe = Measurements,
            _pipe@1 = maps:to_list(_pipe),
            gleam@list:map(_pipe@1, fun(Pair) ->
                {erlang:atom_to_binary(erlang:element(1, Pair)), erlang:element(2, Pair)}
            end)
        end, begin
            _pipe@2 = Metadata,
            _pipe@3 = maps:to_list(_pipe@2),
            gleam@list:map(_pipe@3, fun(Pair) ->
                {erlang:atom_to_binary(erlang:element(1, Pair)), dynamic_to_value(erlang:element(2, Pair))}
            end)
        end)
    end, nil),
    nil.

-spec detach(binary()) -> nil.
-doc(~" Detach a previously attached handler by its id.").
detach(Id) ->
    _ = telemetry:detach(Id),
    nil.

-spec monotonic_time() -> integer().
-doc(~" Current monotonic time in native units. Use for measuring durations.").
monotonic_time() ->
    erlang:monotonic_time().

-spec system_time() -> integer().
-doc(~" Current system time in native units.").
system_time() ->
    erlang:system_time().

-spec native_to_millisecond(integer()) -> integer().
-doc(~" Convert a native time unit value (e.g. a `duration` measurement) to milliseconds.").
native_to_millisecond(Time) ->
    erlang:convert_time_unit(Time, erlang:binary_to_atom(~"native"), erlang:binary_to_atom(~"millisecond")).

-spec span(list(binary()), list({binary(), value()}), fun(() -> {ok, DWB} | {error, DWC})) -> {ok, DWB} | {error, DWC}.
-doc(~" Wrap a `Result`-returning function in a `start`/`stop`/`exception` span,
 following the Phoenix/Ecto span convention:

 - `event + [start]` with `system_time` before the function runs
 - `event + [stop]` with monotonic `duration` on `Ok`
 - `event + [exception]` with `duration` and inspected `error` metadata on `Error`").
span(Event, Metadata, Run) ->
    Started_at = erlang:monotonic_time(),
    execute(lists:append(Event, [~"start"]), [{~"system_time", erlang:system_time()}], Metadata),
    Result = Run(),
    Duration = erlang:monotonic_time() - Started_at,
    case Result of
        {ok, _} ->
            execute(lists:append(Event, [~"stop"]), [{~"duration", Duration}], Metadata);

        {error, Error} ->
            execute(lists:append(Event, [~"exception"]), [{~"duration", Duration}], [{~"error", {string_value, gleam@string:inspect(Error)}} | Metadata])
    end,
    Result.

