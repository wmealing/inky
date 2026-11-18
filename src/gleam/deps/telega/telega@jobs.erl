-module(telega@jobs).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new/1, with_storage/2, with_handler/3, with_name/2, from_name/1, start/1, run_after/3, run_every/3, persisted/7, persisted_every/7, cancel/2, pending/2]).
-export_type([scheduler/3, message/3, memory_job/0, job_record/0, builder/3, state/3]).
-moduledoc(~" Work the bot does later: a reminder in an hour, a nightly digest, a
 retry after the rate limit clears.

 Two kinds of job, and the difference is what happens when the bot
 restarts:

 - **In-memory** (`run_after`, `run_every`) — a closure and a BEAM timer.
   Cheap, cancellable, and gone the moment the VM stops. Good for the
   periodic chores of a running bot: refreshing a cache, sweeping a table.
 - **Persisted** (`persisted`, `persisted_every`) — a named handler, a
   chat, a payload and a due time written to a `KeyValueStorage`. The
   scheduler re-reads them at start, so a reminder still fires after a
   deploy. Anything a *user* is waiting for belongs here.

 ```gleam
 import telega/jobs

 let assert Ok(scheduler) =
   jobs.new(bot)
   |> jobs.with_storage(storage)
   |> jobs.with_handler(\"reminder\", fn(ctx, payload) {
     let text = decode.run(payload, decode.at([\"text\"], decode.string))
     let _ = reply.with_text(ctx, result.unwrap(text, \"⏰\"))
     Nil
   })
   |> jobs.start()

 // ...from a handler, an hour from now:
 jobs.persisted(
   scheduler,
   id: \"reminder:\" <> int.to_string(ctx.update.chat_id),
   handler: \"reminder\",
   chat_id: ctx.update.chat_id,
   user_id: ctx.update.from_id,
   at: timestamp.add(timestamp.system_time(), duration.hours(1)),
   payload: json.object([#(\"text\", json.string(\"stand up\"))]),
 )
 ```

 A persisted job runs against a [`telega.background_context`](../telega.html#background_context):
 the session is loaded, `dependencies` are injected, and everything a
 handler can do — reply, edit, `dialog.refresh` — works. What does not is
 `wait_*`: there is no chat instance to suspend.

 ## Ids, and what they cost

 A persisted job's `id` is its identity in storage. Scheduling twice with
 the same id replaces the first — which is what you want for
 \"remind me at 9\", and not what you want for a queue of independent
 reminders. Include whatever makes them distinct (`\"digest:\" <> chat`,
 `\"reminder:\" <> chat <> \":\" <> nonce`). `cancel` takes the same id.

 ## Guarantees

 At-most-once, not exactly-once. A job whose handler crashes mid-run is
 not retried — it has already been taken out of storage. A job whose
 *context* cannot be built (an unreadable session) is retried a few times
 and then dropped with an error log, since retrying forever would be a
 louder failure than losing the job. A job whose handler name is not
 registered stays in storage untouched, so the deploy that adds the
 handler picks it up at start.

 Every run emits `telemetry.job_run`; a failure to run one emits
 `telemetry.job_error`.

 ## Several nodes

 A persisted job is armed on the node that scheduled it and on every node
 that started after it was written. When their timers fire, each node
 claims the run with the storage's `compare_and_set` — replacing the
 record with its next run, or with a claimed copy for a one-shot — and
 exactly one wins; the others arm whatever the winner left. So a shared
 Postgres or Redis is enough to run the scheduler on every node.").

-opaque scheduler(BTNL, BTNM, BTNN) :: {scheduler, gleam@erlang@process:subject(message(BTNL, BTNM, BTNN))}.

-opaque message(BTNO, BTNP, BTNQ) :: {fire, binary()} | {add_memory, memory_job(), integer()} | {add_persisted, job_record()} | {cancel_job, binary()} | {pending, gleam@erlang@process:subject(list(binary()))} | {gleam_phantom, BTNO, BTNP, BTNQ}.

-type memory_job() :: {memory_job, binary(), fun((telega@client:telegram_client()) -> nil), gleam@option:option(integer())}.

-type job_record() :: {job_record, binary(), binary(), integer(), integer(), integer(), binary(), gleam@option:option(integer()), integer(), boolean()}.

-opaque builder(BTNR, BTNS, BTNT) :: {builder, telega:telega(BTNR, BTNS, BTNT), gleam@option:option(telega@storage:key_value_storage(binary())), gleam@dict:dict(binary(), fun((telega@context:context(BTNR, BTNS, BTNT), gleam@dynamic:dynamic_()) -> nil)), gleam@option:option(gleam@erlang@process:name(message(BTNR, BTNS, BTNT)))}.

-type state(BTNU, BTNV, BTNW) :: {state, gleam@erlang@process:subject(message(BTNU, BTNV, BTNW)), telega:telega(BTNU, BTNV, BTNW), gleam@option:option(telega@storage:key_value_storage(binary())), gleam@dict:dict(binary(), fun((telega@context:context(BTNU, BTNV, BTNW), gleam@dynamic:dynamic_()) -> nil)), gleam@dict:dict(binary(), gleam@erlang@process:timer()), gleam@dict:dict(binary(), memory_job()), gleam@dict:dict(binary(), job_record())}.

-spec new(telega:telega(BTOD, BTOE, BTOF)) -> builder(BTOD, BTOE, BTOF).
-doc(~" Start configuring a scheduler for a started bot.").
new(Telega) ->
    {builder, Telega, none, maps:new(), none}.

-spec with_storage(builder(BTOM, BTON, BTOO), telega@storage:key_value_storage(any())) -> builder(BTOM, BTON, BTOO).
-doc(~" Give the scheduler somewhere to keep persisted jobs.

 Without it `persisted` has nowhere to write and logs an error instead; the
 in-memory jobs work either way. Use the same backend the sessions and flows
 use — jobs live under their own `job:` namespace.").
with_storage(Builder, Storage) ->
    {builder, erlang:element(2, Builder), {some, telega@storage:map_error(Storage, fun gleam@string:inspect/1)}, erlang:element(4, Builder), erlang:element(5, Builder)}.

-spec with_handler(builder(BTOX, BTOY, BTOZ), binary(), fun((telega@context:context(BTOX, BTOY, BTOZ), gleam@dynamic:dynamic_()) -> nil)) -> builder(BTOX, BTOY, BTOZ).
-doc(~" Register what a persisted job named `name` does.

 The name is what is written to storage in place of the closure, so it has
 to mean the same thing across deploys. Registering the same name twice
 keeps the last one.").
with_handler(Builder, Name, Run) ->
    {builder, erlang:element(2, Builder), erlang:element(3, Builder), gleam@dict:insert(erlang:element(4, Builder), Name, Run), erlang:element(5, Builder)}.

-spec with_name(builder(BTPJ, BTPK, BTPL), gleam@erlang@process:name(message(BTPJ, BTPK, BTPL))) -> builder(BTPJ, BTPK, BTPL).
-doc(~" Register the scheduler actor under a process name, so handlers can reach it
 with [`from_name`](#from_name) instead of being handed the value.").
with_name(Builder, Name) ->
    {builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), {some, Name}}.

-spec from_name(gleam@erlang@process:name(message(BTPW, BTPX, BTPY))) -> scheduler(BTPW, BTPX, BTPY).
-doc(~" A handle for a scheduler started under `name`.

 Nothing checks that it is running — a send to a dead name is dropped, the
 same as any named subject.").
from_name(Name) ->
    {scheduler, gleam@erlang@process:named_subject(Name)}.

-spec report_run(binary(), binary()) -> nil.
report_run(Id, Handler) ->
    telega@telemetry:execute([~"telega", ~"job", ~"run"], [{~"count", 1}], [{~"id", {string_value, Id}}, {~"handler", {string_value, Handler}}]).

-spec cancel_timer(state(BTTN, BTTO, BTTP), binary()) -> state(BTTN, BTTO, BTTP).
cancel_timer(State, Id) ->
    case gleam_stdlib:map_get(erlang:element(6, State), Id) of
        {ok, Timer} ->
            _ = gleam@erlang@process:cancel_timer(Timer),
            {state, erlang:element(2, State), erlang:element(3, State), erlang:element(4, State), erlang:element(5, State), gleam@dict:delete(erlang:element(6, State), Id), erlang:element(7, State), erlang:element(8, State)};

        {error, nil} ->
            State
    end.

-spec arm(state(BTTE, BTTF, BTTG), binary(), integer()) -> state(BTTE, BTTF, BTTG).
arm(State, Id, Delay_ms) ->
    State@1 = cancel_timer(State, Id),
    Timer = gleam@erlang@process:send_after(erlang:element(2, State@1), gleam@int:max(Delay_ms, 0), {fire, Id}),
    {state, erlang:element(2, State@1), erlang:element(3, State@1), erlang:element(4, State@1), erlang:element(5, State@1), gleam@dict:insert(erlang:element(6, State@1), Id, Timer), erlang:element(7, State@1), erlang:element(8, State@1)}.

-spec encode_record(job_record()) -> binary().
encode_record(Record) ->
    _pipe = gleam@json:object([{~"id", gleam@json:string(erlang:element(2, Record))}, {~"handler", gleam@json:string(erlang:element(3, Record))}, {~"chat_id", gleam@json:int(erlang:element(4, Record))}, {~"user_id", gleam@json:int(erlang:element(5, Record))}, {~"run_at", gleam@json:int(erlang:element(6, Record))}, {~"payload", gleam@json:string(erlang:element(7, Record))}, {~"repeat_ms", case erlang:element(8, Record) of
        none ->
            gleam@json:null();

        {some, Ms} ->
            gleam@json:int(Ms)
    end}, {~"attempts", gleam@json:int(erlang:element(9, Record))}, {~"claimed", gleam@json:bool(erlang:element(10, Record))}]),
    gleam@json:to_string(_pipe).

-spec schedule_persisted(state(BTSV, BTSW, BTSX), job_record()) -> state(BTSV, BTSW, BTSX).
-doc(~" Write the job, then arm it. A crash between the two loses only the timer —
 the next start reads the record back.").
schedule_persisted(State, Record) ->
    case erlang:element(4, State) of
        none ->
            telega@internal@log:error(<<<<"[jobs] cannot schedule the persisted job '"/utf8, (erlang:element(2, Record))/binary>>/binary, "': the scheduler was started without storage"/utf8>>),
            State;

        {some, Storage} ->
            case (erlang:element(3, Storage))(<<"job:"/utf8, (erlang:element(2, Record))/binary>>, encode_record(Record)) of
                {ok, _} ->
                    nil;

                {error, Reason} ->
                    telega@internal@log:error(<<<<<<"[jobs] failed to store the job '"/utf8, (erlang:element(2, Record))/binary>>/binary, "': "/utf8>>/binary, Reason/binary>>)
            end,
            arm({state, erlang:element(2, State), erlang:element(3, State), erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), erlang:element(7, State), gleam@dict:insert(erlang:element(8, State), erlang:element(2, Record), Record)}, erlang:element(2, Record), erlang:element(6, Record) - telega@internal@utils:current_time_ms())
    end.

-spec drop_stored(state(BTUF, BTUG, BTUH), binary()) -> state(BTUF, BTUG, BTUH).
drop_stored(State, Id) ->
    case erlang:element(4, State) of
        none ->
            State;

        {some, Storage} ->
            case (erlang:element(6, Storage))(<<"job:"/utf8, Id/binary>>) of
                {ok, _} ->
                    nil;

                {error, Reason} ->
                    telega@internal@log:error(<<<<<<"[jobs] failed to delete the job '"/utf8, Id/binary>>/binary, "': "/utf8>>/binary, Reason/binary>>)
            end,
            State
    end.

-spec forget(state(BTTW, BTTX, BTTY), binary()) -> state(BTTW, BTTX, BTTY).
forget(State, Id) ->
    State@1 = cancel_timer(State, Id),
    State@2 = {state, erlang:element(2, State@1), erlang:element(3, State@1), erlang:element(4, State@1), erlang:element(5, State@1), erlang:element(6, State@1), gleam@dict:delete(erlang:element(7, State@1), Id), gleam@dict:delete(erlang:element(8, State@1), Id)},
    drop_stored(State@2, Id).

-spec report_error(binary(), binary()) -> nil.
report_error(Id, Reason) ->
    telega@telemetry:execute([~"telega", ~"job", ~"error"], [{~"count", 1}], [{~"id", {string_value, Id}}, {~"reason", {string_value, Reason}}]).

-spec retry(state(BTYD, BTYE, BTYF), job_record()) -> state(BTYD, BTYE, BTYF).
-doc(~" The context could not be built — usually a session the backend would not
 hand over. Put the job back for a few more tries, then give up loudly.").
retry(State, Record) ->
    Attempts = erlang:element(9, Record) + 1,
    case Attempts >= 5 of
        true ->
            telega@internal@log:error(<<<<<<<<"[jobs] giving up on job '"/utf8, (erlang:element(2, Record))/binary>>/binary, "' after "/utf8>>/binary, (erlang:integer_to_binary(Attempts))/binary>>/binary, " failed attempts to build its context"/utf8>>),
            report_error(erlang:element(2, Record), ~"context_failed"),
            forget(State, erlang:element(2, Record));

        false ->
            telega@internal@log:warning(<<<<<<<<"[jobs] could not build the context for job '"/utf8, (erlang:element(2, Record))/binary>>/binary, "', retrying in "/utf8>>/binary, (erlang:integer_to_binary(60000))/binary>>/binary, "ms"/utf8>>),
            schedule_persisted(State, {job_record, erlang:element(2, Record), erlang:element(3, Record), erlang:element(4, Record), erlang:element(5, Record), telega@internal@utils:current_time_ms() + 60000, erlang:element(7, Record), erlang:element(8, Record), Attempts, erlang:element(10, Record)})
    end.

-spec claim_later(state(BTXL, BTXM, BTXN), binary(), binary()) -> state(BTXL, BTXM, BTXN).
-doc(~" The backend would not answer: the run is skipped rather than risked twice,
 and the claim is tried again later. A restart reads the job back anyway.").
claim_later(State, Id, Reason) ->
    telega@internal@log:error(<<<<<<<<<<"[jobs] could not claim the job '"/utf8, Id/binary>>/binary, "', trying again in "/utf8>>/binary, (erlang:integer_to_binary(60000))/binary>>/binary, "ms: "/utf8>>/binary, Reason/binary>>),
    arm(State, Id, 60000).

-spec forget_local(state(BTXU, BTXV, BTXW), binary()) -> state(BTXU, BTXV, BTXW).
forget_local(State, Id) ->
    {state, erlang:element(2, State), erlang:element(3, State), erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), erlang:element(7, State), gleam@dict:delete(erlang:element(8, State), Id)}.

-spec arm_stored(state(BTXC, BTXD, BTXE), job_record()) -> state(BTXC, BTXD, BTXE).
-doc(~" Hold `stored` as the job's current record and arm it for its due time.").
arm_stored(State, Stored) ->
    arm({state, erlang:element(2, State), erlang:element(3, State), erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), erlang:element(7, State), gleam@dict:insert(erlang:element(8, State), erlang:element(2, Stored), Stored)}, erlang:element(2, Stored), erlang:element(6, Stored) - telega@internal@utils:current_time_ms()).

-spec record_decoder() -> gleam@dynamic@decode:decoder(job_record()).
record_decoder() ->
    gleam@dynamic@decode:field(~"id", {decoder, fun gleam@dynamic@decode:decode_string/1}, fun(Id) ->
        gleam@dynamic@decode:field(~"handler", {decoder, fun gleam@dynamic@decode:decode_string/1}, fun(Handler) ->
            gleam@dynamic@decode:field(~"chat_id", {decoder, fun gleam@dynamic@decode:decode_int/1}, fun(Chat_id) ->
                gleam@dynamic@decode:field(~"user_id", {decoder, fun gleam@dynamic@decode:decode_int/1}, fun(User_id) ->
                    gleam@dynamic@decode:field(~"run_at", {decoder, fun gleam@dynamic@decode:decode_int/1}, fun(Run_at) ->
                        gleam@dynamic@decode:field(~"payload", {decoder, fun gleam@dynamic@decode:decode_string/1}, fun(Payload) ->
                            gleam@dynamic@decode:optional_field(~"repeat_ms", none, gleam@dynamic@decode:optional({decoder, fun gleam@dynamic@decode:decode_int/1}), fun(Repeat_ms) ->
                                gleam@dynamic@decode:optional_field(~"attempts", 0, {decoder, fun gleam@dynamic@decode:decode_int/1}, fun(Attempts) ->
                                    gleam@dynamic@decode:optional_field(~"claimed", false, {decoder, fun gleam@dynamic@decode:decode_bool/1}, fun(Claimed) ->
                                        gleam@dynamic@decode:success({job_record, Id, Handler, Chat_id, User_id, Run_at, Payload, Repeat_ms, Attempts, Claimed})
                                    end)
                                end)
                            end)
                        end)
                    end)
                end)
            end)
        end)
    end).

-spec follow(state(BTWS, BTWT, BTWU), telega@storage:key_value_storage(binary()), binary()) -> state(BTWS, BTWT, BTWU).
-doc(~" Another node changed the record first: arm what it left, or let go.").
follow(State, Storage, Id) ->
    case (erlang:element(2, Storage))(<<"job:"/utf8, Id/binary>>) of
        {ok, {some, Raw}} ->
            case gleam@json:parse(Raw, record_decoder()) of
                {ok, Stored} when not erlang:element(10, Stored) ->
                    arm_stored(State, Stored);

                _ ->
                    forget_local(State, Id)
            end;

        _ ->
            forget_local(State, Id)
    end.

-spec take(state(BTWD, BTWE, BTWF), telega@storage:key_value_storage(binary()), binary(), job_record()) -> {ok, {state(BTWD, BTWE, BTWF), job_record()}} | {error, state(BTWD, BTWE, BTWF)}.
take(State, Storage, Raw, Stored) ->
    Now = telega@internal@utils:current_time_ms(),
    {Replacement, Ttl} = case erlang:element(8, Stored) of
        none ->
            {{job_record, erlang:element(2, Stored), erlang:element(3, Stored), erlang:element(4, Stored), erlang:element(5, Stored), erlang:element(6, Stored), erlang:element(7, Stored), erlang:element(8, Stored), erlang:element(9, Stored), true}, {some, 60000}};

        {some, Interval} ->
            {{job_record, erlang:element(2, Stored), erlang:element(3, Stored), erlang:element(4, Stored), erlang:element(5, Stored), Now + Interval, erlang:element(7, Stored), erlang:element(8, Stored), 0, erlang:element(10, Stored)}, none}
    end,
    Key = <<"job:"/utf8, (erlang:element(2, Stored))/binary>>,
    case (erlang:element(5, Storage))(Key, {some, Raw}, encode_record(Replacement), Ttl) of
        {ok, true} ->
            State@1 = case erlang:element(8, Stored) of
                none ->
                    drop_stored(forget_local(State, erlang:element(2, Stored)), erlang:element(2, Stored));

                {some, _} ->
                    arm_stored(State, Replacement)
            end,
            {ok, {State@1, Stored}};

        {ok, false} ->
            {error, follow(State, Storage, erlang:element(2, Stored))};

        {error, Reason} ->
            {error, claim_later(State, erlang:element(2, Stored), Reason)}
    end.

-spec claim(state(BTVP, BTVQ, BTVR), job_record()) -> {ok, {state(BTVP, BTVQ, BTVR), job_record()}} | {error, state(BTVP, BTVQ, BTVR)}.
-doc(~" Take this run, or learn that another node has: of every scheduler holding
 the job, exactly one gets `Ok`, with the record as stored.

 The stored record is replaced with a `compare_and_set` against the exact
 string that was read — by its next run for a repeating job, by a claimed,
 short-lived copy for a one-shot, which is then deleted — so two nodes
 whose timers fired together cannot both win. The loser arms whatever the
 winner left, or lets the job go.").
claim(State, Record) ->
    case erlang:element(4, State) of
        none ->
            {ok, {State, Record}};

        {some, Storage} ->
            Now = telega@internal@utils:current_time_ms(),
            case (erlang:element(2, Storage))(<<"job:"/utf8, (erlang:element(2, Record))/binary>>) of
                {ok, {some, Raw}} ->
                    case gleam@json:parse(Raw, record_decoder()) of
                        {ok, Stored} when erlang:element(10, Stored) ->
                            {error, forget_local(State, erlang:element(2, Record))};

                        {ok, Stored@1} when erlang:element(6, Stored@1) > Now ->
                            {error, arm_stored(State, Stored@1)};

                        {ok, Stored@2} ->
                            take(State, Storage, Raw, Stored@2);

                        {error, _} ->
                            {error, forget_local(State, erlang:element(2, Record))}
                    end;

                {ok, none} ->
                    {error, forget_local(State, erlang:element(2, Record))};

                {error, Reason} ->
                    {error, claim_later(State, erlang:element(2, Record), Reason)}
            end
    end.

-spec fire_persisted(state(BTVG, BTVH, BTVI), job_record()) -> state(BTVG, BTVH, BTVI).
fire_persisted(State, Record) ->
    case gleam_stdlib:map_get(erlang:element(5, State), erlang:element(3, Record)) of
        {error, nil} ->
            telega@internal@log:error(<<<<<<<<"[jobs] no handler named '"/utf8, (erlang:element(3, Record))/binary>>/binary, "' for job '"/utf8>>/binary, (erlang:element(2, Record))/binary>>/binary, "' — leaving it in storage"/utf8>>),
            report_error(erlang:element(2, Record), ~"unknown_handler"),
            {state, erlang:element(2, State), erlang:element(3, State), erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), erlang:element(7, State), gleam@dict:delete(erlang:element(8, State), erlang:element(2, Record))};

        {ok, Handler} ->
            case claim(State, Record) of
                {error, State@1} ->
                    State@1;

                {ok, {State@2, Record@1}} ->
                    case telega:background_context(erlang:element(3, State@2), erlang:element(4, Record@1), erlang:element(5, Record@1)) of
                        {error, _} ->
                            retry(State@2, Record@1);

                        {ok, Ctx} ->
                            Payload = begin
                                _pipe = gleam@json:parse(erlang:element(7, Record@1), {decoder, fun gleam@dynamic@decode:decode_dynamic/1}),
                                gleam@result:unwrap(_pipe, gleam@dynamic:nil())
                            end,
                            report_run(erlang:element(2, Record@1), erlang:element(3, Record@1)),
                            _ = proc_lib:spawn(fun() ->
                                Handler(Ctx, Payload)
                            end),
                            State@2
                    end
            end
    end.

-spec fire_memory(state(BTUX, BTUY, BTUZ), memory_job()) -> state(BTUX, BTUY, BTUZ).
fire_memory(State, Job) ->
    Client = telega:get_api_config(erlang:element(3, State)),
    report_run(erlang:element(2, Job), ~"memory"),
    _ = proc_lib:spawn(fun() ->
        (erlang:element(3, Job))(Client)
    end),
    case erlang:element(4, Job) of
        none ->
            {state, erlang:element(2, State), erlang:element(3, State), erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), gleam@dict:delete(erlang:element(7, State), erlang:element(2, Job)), erlang:element(8, State)};

        {some, Interval} ->
            arm(State, erlang:element(2, Job), Interval)
    end.

-spec fire(state(BTUO, BTUP, BTUQ), binary()) -> state(BTUO, BTUP, BTUQ).
fire(State, Id) ->
    State@1 = {state, erlang:element(2, State), erlang:element(3, State), erlang:element(4, State), erlang:element(5, State), gleam@dict:delete(erlang:element(6, State), Id), erlang:element(7, State), erlang:element(8, State)},
    case gleam_stdlib:map_get(erlang:element(7, State@1), Id) of
        {ok, Job} ->
            fire_memory(State@1, Job);

        {error, nil} ->
            case gleam_stdlib:map_get(erlang:element(8, State@1), Id) of
                {ok, Record} ->
                    fire_persisted(State@1, Record);

                {error, nil} ->
                    State@1
            end
    end.

-spec loop(state(BTSE, BTSF, BTSG), message(BTSE, BTSF, BTSG)) -> gleam@otp@actor:next(state(BTSE, BTSF, BTSG), message(BTSE, BTSF, BTSG)).
loop(State, Message) ->
    case Message of
        {add_memory, Job, Delay_ms} ->
            gleam@otp@actor:continue(arm({state, erlang:element(2, State), erlang:element(3, State), erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), gleam@dict:insert(erlang:element(7, State), erlang:element(2, Job), Job), erlang:element(8, State)}, erlang:element(2, Job), Delay_ms));

        {add_persisted, Record} ->
            gleam@otp@actor:continue(schedule_persisted(State, Record));

        {cancel_job, Id} ->
            gleam@otp@actor:continue(forget(State, Id));

        {fire, Id@1} ->
            gleam@otp@actor:continue(fire(State, Id@1));

        {pending, Reply} ->
            Ids = lists:append(maps:keys(erlang:element(7, State)), maps:keys(erlang:element(8, State))),
            gleam@erlang@process:send(Reply, Ids),
            gleam@otp@actor:continue(State)
    end.

-spec restore(state(BTYM, BTYN, BTYO)) -> state(BTYM, BTYN, BTYO).
-doc(~" Read every stored job back and arm it. Anything already due is armed with
 no delay, so a bot that was down over a reminder still sends it.").
restore(State) ->
    case erlang:element(4, State) of
        none ->
            State;

        {some, Storage} ->
            case telega@storage:scan_all(Storage, ~"job:") of
                {error, Reason} ->
                    telega@internal@log:error(<<"[jobs] failed to read stored jobs: "/utf8, Reason/binary>>),
                    State;

                {ok, Keys} ->
                    gleam@list:fold(Keys, State, fun(State@1, Key) ->
                        case (erlang:element(2, Storage))(Key) of
                            {ok, {some, Raw}} ->
                                case gleam@json:parse(Raw, record_decoder()) of
                                    {ok, Record} ->
                                        arm({state, erlang:element(2, State@1), erlang:element(3, State@1), erlang:element(4, State@1), erlang:element(5, State@1), erlang:element(6, State@1), erlang:element(7, State@1), gleam@dict:insert(erlang:element(8, State@1), erlang:element(2, Record), Record)}, erlang:element(2, Record), erlang:element(6, Record) - telega@internal@utils:current_time_ms());

                                    {error, Err} ->
                                        telega@internal@log:error(<<<<<<"[jobs] failed to decode the stored job '"/utf8, Key/binary>>/binary, "': "/utf8>>/binary, (gleam@string:inspect(Err))/binary>>),
                                        State@1
                                end;

                            _ ->
                                State@1
                        end
                    end)
            end
    end.

-spec start(builder(BTQG, BTQH, BTQI)) -> {ok, scheduler(BTQG, BTQH, BTQI)} | {error, telega@error:telega_error()}.
-doc(~" Start the scheduler.

 Persisted jobs are read back from storage here: everything already due runs
 straight away, the rest is armed for its due time.").
start(Builder) ->
    Started = begin
        _pipe = gleam@otp@actor:new_with_initialiser(5000, fun(Self) ->
            State = {state, Self, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), maps:new(), maps:new(), maps:new()},
            _pipe@1 = gleam@otp@actor:initialised(restore(State)),
            _pipe@2 = gleam@otp@actor:returning(_pipe@1, Self),
            {ok, _pipe@2}
        end),
        gleam@otp@actor:on_message(_pipe, fun loop/2)
    end,
    Started@1 = case erlang:element(5, Builder) of
        {some, Name} ->
            gleam@otp@actor:named(Started, Name);

        none ->
            Started
    end,
    _pipe@1 = gleam@otp@actor:start(Started@1),
    _pipe@2 = gleam@result:map(_pipe@1, fun(Started@2) ->
        {scheduler, erlang:element(3, Started@2)}
    end),
    gleam@result:map_error(_pipe@2, fun(Reason) ->
        {actor_error, <<"Failed to start the job scheduler: "/utf8, (gleam@string:inspect(Reason))/binary>>}
    end).

-spec run_after(scheduler(any(), any(), any()), integer(), fun((telega@client:telegram_client()) -> nil)) -> binary().
-doc(~" Run `job` once, `delay_ms` from now, and forget it if the bot restarts
 first. Returns the id [`cancel`](#cancel) takes.").
run_after(Scheduler, Delay_ms, Job) ->
    Id = <<"mem:"/utf8, (telega@internal@utils:random_string(16))/binary>>,
    gleam@erlang@process:send(erlang:element(2, Scheduler), {add_memory, {memory_job, Id, Job, none}, gleam@int:max(Delay_ms, 0)}),
    Id.

-spec run_every(scheduler(any(), any(), any()), integer(), fun((telega@client:telegram_client()) -> nil)) -> binary().
-doc(~" Run `job` every `interval_ms`, starting one interval from now, until the
 bot stops or [`cancel`](#cancel) is called with the returned id.

 The next run is armed *after* the previous one is dispatched, so a job that
 takes longer than its interval does not pile up.").
run_every(Scheduler, Interval_ms, Job) ->
    Interval = gleam@int:max(Interval_ms, 1),
    Id = <<"mem:"/utf8, (telega@internal@utils:random_string(16))/binary>>,
    gleam@erlang@process:send(erlang:element(2, Scheduler), {add_memory, {memory_job, Id, Job, {some, Interval}}, Interval}),
    Id.

-spec to_unix_ms(gleam@time@timestamp:timestamp()) -> integer().
to_unix_ms(At) ->
    {Seconds, Nanoseconds} = gleam@time@timestamp:to_unix_seconds_and_nanoseconds(At),
    (Seconds * 1000) + (Nanoseconds div 1000000).

-spec persisted(scheduler(any(), any(), any()), binary(), binary(), integer(), integer(), gleam@time@timestamp:timestamp(), gleam@json:json()) -> nil.
-doc(~" Schedule a job that survives a restart: run `handler` for this chat at
 `at`, with `payload`.

 Scheduling an `id` that already exists replaces it. A time already in the
 past runs as soon as the scheduler sees it.").
persisted(Scheduler, Id, Handler, Chat_id, User_id, At, Payload) ->
    gleam@erlang@process:send(erlang:element(2, Scheduler), {add_persisted, {job_record, Id, Handler, Chat_id, User_id, to_unix_ms(At), gleam@json:to_string(Payload), none, 0, false}}).

-spec persisted_every(scheduler(any(), any(), any()), binary(), binary(), integer(), integer(), integer(), gleam@json:json()) -> nil.
-doc(~" Schedule a repeating job that survives a restart: run `handler` for this
 chat every `interval_ms`, starting one interval from now.

 Each run schedules the next one *and writes it* before it dispatches, so a
 restart mid-run resumes the series rather than ending it.").
persisted_every(Scheduler, Id, Handler, Chat_id, User_id, Interval_ms, Payload) ->
    Interval = gleam@int:max(Interval_ms, 1),
    gleam@erlang@process:send(erlang:element(2, Scheduler), {add_persisted, {job_record, Id, Handler, Chat_id, User_id, telega@internal@utils:current_time_ms() + Interval, gleam@json:to_string(Payload), {some, Interval}, 0, false}}).

-spec cancel(scheduler(any(), any(), any()), binary()) -> nil.
-doc(~" Forget a job, in memory or in storage. Unknown ids are ignored.").
cancel(Scheduler, Id) ->
    gleam@erlang@process:send(erlang:element(2, Scheduler), {cancel_job, Id}).

-spec pending(scheduler(any(), any(), any()), integer()) -> {ok, list(binary())} | {error, nil}.
-doc(~" The ids the scheduler is currently holding, in no particular order.

 Mostly for tests and health endpoints. A scheduler that is gone, or does
 not answer within `timeout` milliseconds, reports `Error(Nil)` rather than
 taking the caller down with it.").
pending(Scheduler, Timeout) ->
    gleam@result:'try'(gleam@erlang@process:subject_owner(erlang:element(2, Scheduler)), fun(Pid) ->
        Monitor = gleam@erlang@process:monitor(Pid),
        Reply = gleam@erlang@process:new_subject(),
        gleam@erlang@process:send(erlang:element(2, Scheduler), {pending, Reply}),
        Selector = begin
            _pipe = gleam_erlang_ffi:new_selector(),
            _pipe@1 = gleam@erlang@process:select_map(_pipe, Reply, fun(_value) ->
                {some, _value}
            end),
            gleam@erlang@process:select_specific_monitor(_pipe@1, Monitor, fun(_) ->
                none
            end)
        end,
        Ids = gleam_erlang_ffi:select(Selector, Timeout),
        gleam@erlang@process:demonitor_process(Monitor),
        case Ids of
            {ok, {some, Ids@1}} ->
                {ok, Ids@1};

            {ok, none} ->
                {error, nil};

            {error, nil} ->
                {error, nil}
        end
    end).

