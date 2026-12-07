//// The morning brief, once a day to the owner's chat: today's weather,
//// today's reminders, and what inky sent while you were away. It goes with
//// your first message from `from` (05:00) on, or at `at` (11:00) if you
//// haven't written by then, and not from `until` (14:00): inky down all
//// morning sends none rather than a stale one in the afternoon. "good
//// morning" or /morning (a route) asks for it any time, in any allowed chat.
////
//// Someone using the Nest Hub (cast_sensor, hub_activity) counts as that
//// first message too, unless [morning, hub] is false; it doesn't move "away".
////
//// "Away" is since your last message before this one, which is kept only in
//// memory (12 hours back after a restart), as are message_user's sends. The
//// day it last went out is kept in `file`, so a restart doesn't repeat it.
//// The wording and timing rules are morning_brief; this is the process that
//// gathers the parts and sends them, an actor registered as `morning`.
////
//// Settings (inky_env, read when used): [morning, enabled] (default true;
//// the route works regardless), hub (default true), from, at, until
//// ("HH:MM"), file.
////
//// Written in Gleam, compiled to src/gleam/morning.erl. From Erlang:
//// start_link() for inky_sup ({ok, Pid}); seen(Chat, Text), from inky for
//// every message from an allowed user before it is routed; hub_used(), from
//// cast_sensor; handle/2, the
//// route, {reply, Text} or pass. morning_ffi.erl is its view of inky.

import gleam/dynamic.{type Dynamic}
import gleam/erlang/process.{type Name, type Pid, type Subject, type Timer}
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/otp/actor
import morning_brief.{
  type Trigger, Message as MessageTrigger, Timer as TimerTrigger, Window,
}
import route.{type Answer, Pass, Reply}

pub opaque type Message {
  Seen(chat: Int, text: String, at: Int)
  Brief(chat: Int, reply: Subject(String))
  HubUsed
  Tick
}

type Date =
  #(Int, Int, Int)

type State {
  State(
    file: String,
    sent_on: Option(Date),
    last_seen: Option(Int),
    timer: Option(Timer),
  )
}

/// "Away" without a last message to go by (after a restart).
const away_fallback_ms = 43_200_000

/// How long the route waits for the brief (the weather alone may take 10s).
const brief_ms = 30_000

pub fn start_link() -> Result(Pid, actor.StartError) {
  actor.new_with_initialiser(1000, fn(subject) {
    process.send(subject, Tick)
    let file = file()
    State(
      file:,
      sent_on: option.from_result(read_sent(file)),
      last_seen: None,
      timer: None,
    )
    |> actor.initialised
    |> Ok
  })
  |> actor.named(name())
  |> actor.on_message(on_message)
  |> actor.start
  |> result_pid
}

fn result_pid(started) {
  case started {
    Ok(actor.Started(pid:, ..)) -> Ok(pid)
    Error(error) -> Error(error)
  }
}

/// Only the owner's chat counts; a request for the brief is left to handle/2.
/// Nothing if the actor isn't running: inky carries on regardless.
pub fn seen(chat: Int, text: String) -> Nil {
  case process.named(name()) {
    Ok(_) ->
      process.send(process.named_subject(name()), Seen(chat, text, now_ms()))
    Error(Nil) -> Nil
  }
}

/// Someone used the Nest Hub. Nothing if the actor isn't running.
pub fn hub_used() -> Nil {
  case process.named(name()) {
    Ok(_) -> process.send(process.named_subject(name()), HubUsed)
    Error(Nil) -> Nil
  }
}

/// The route: "good morning", "/morning".
pub fn handle(text: String, context: Dynamic) -> Answer {
  case morning_brief.is_request(text) {
    True ->
      Reply(
        actor.call(process.named_subject(name()), brief_ms, Brief(
          chat(context),
          _,
        )),
      )
    False -> Pass
  }
}

fn on_message(state: State, message: Message) -> actor.Next(State, Message) {
  case message {
    Brief(chat:, reply:) -> {
      let now = now_ms()
      process.send(reply, brief(chat, away_since(state, now)))
      case chat == owner() {
        True -> mark_sent(State(..state, last_seen: Some(now)))
        False -> state
      }
    }
    Seen(chat:, text:, at:) ->
      case chat == owner() && !morning_brief.is_request(text) {
        True -> {
          let state = send_if_due(state, MessageTrigger)
          State(
            ..state,
            last_seen: Some(case state.last_seen {
              Some(last) if last > at -> last
              _ -> at
            }),
          )
        }
        False -> state
      }
    HubUsed ->
      case hub_enabled() {
        True -> send_if_due(state, MessageTrigger)
        False -> state
      }
    Tick -> send_if_due(state, TimerTrigger) |> schedule
  }
  |> actor.continue
}

fn send_if_due(state: State, trigger: Trigger) -> State {
  case enabled() && due(state, trigger) {
    True -> {
      send(brief(owner(), away_since(state, now_ms())))
      mark_sent(state)
    }
    False -> state
  }
}

fn due(state: State, trigger: Trigger) -> Bool {
  morning_brief.due(
    trigger,
    seconds_today(),
    state.sent_on == Some(today()),
    window(),
  )
}

/// The next tick is at `at`. A changed setting takes effect from the tick
/// after; a restart picks it up straight away.
fn schedule(state: State) -> State {
  case state.timer {
    Some(timer) -> {
      process.cancel_timer(timer)
      Nil
    }
    None -> Nil
  }
  let wait = morning_brief.wait(seconds_today(), window().at)
  let timer =
    process.send_after(process.named_subject(name()), wait * 1000, Tick)
  State(..state, timer: Some(timer))
}

fn mark_sent(state: State) -> State {
  let today = today()
  case write_sent(state.file, today) {
    Ok(Nil) -> Nil
    Error(why) -> log("can't save to " <> state.file <> ": " <> why)
  }
  State(..state, sent_on: Some(today))
}

fn away_since(state: State, now: Int) -> Int {
  option.unwrap(state.last_seen, now - away_fallback_ms)
}

// The brief's parts -----------------------------------------------------------

fn brief(chat: Int, since: Int) -> String {
  morning_brief.brief(weather(), todays_reminders(chat), away(since))
}

/// Those still to come before midnight, soonest first.
fn todays_reminders(chat: Int) -> List(#(String, String)) {
  let midnight = now_ms() / 1000 + 86_400 - seconds_today()
  reminders(chat)
  |> list.filter(fn(r) { r.0 < midnight })
  |> list.sort(fn(a, b) { int.compare(a.0, b.0) })
  |> list.map(fn(r) { #(clock(r.0), r.1) })
}

/// What message_user sent since then, except earlier briefs.
fn away(since: Int) -> List(#(String, String)) {
  recent(since)
  |> list.filter(fn(sent) { sent.1 != "morning" })
  |> list.map(fn(sent) { #(clock(sent.0 / 1000), sent.2) })
}

/// morning_brief's Window, in seconds since midnight. A bad setting is its
/// default.
fn window() -> morning_brief.Window {
  Window(
    from: setting_clock("from", "05:00"),
    at: setting_clock("at", "11:00"),
    until: setting_clock("until", "14:00"),
  )
}

fn setting_clock(key: String, default: String) -> Int {
  let text = setting(key, default)
  case morning_brief.clock(text) {
    Ok(seconds) -> seconds
    Error(Nil) -> {
      log("bad " <> key <> " setting \"" <> text <> "\", using " <> default)
      let assert Ok(seconds) = morning_brief.clock(default)
      seconds
    }
  }
}

// inky (morning_ffi) ------------------------------------------------------------

@external(erlang, "morning_ffi", "name")
fn name() -> Name(Message)

@external(erlang, "morning_ffi", "chat")
fn chat(context: Dynamic) -> Int

@external(erlang, "morning_ffi", "owner")
fn owner() -> Int

@external(erlang, "morning_ffi", "now_ms")
fn now_ms() -> Int

@external(erlang, "morning_ffi", "seconds_today")
fn seconds_today() -> Int

@external(erlang, "morning_ffi", "today")
fn today() -> Date

@external(erlang, "morning_ffi", "clock")
fn clock(seconds: Int) -> String

@external(erlang, "morning_ffi", "setting")
fn setting(key: String, default: String) -> String

@external(erlang, "morning_ffi", "enabled")
fn enabled() -> Bool

@external(erlang, "morning_ffi", "hub_enabled")
fn hub_enabled() -> Bool

@external(erlang, "morning_ffi", "file")
fn file() -> String

@external(erlang, "morning_ffi", "read_sent")
fn read_sent(file: String) -> Result(Date, Nil)

@external(erlang, "morning_ffi", "write_sent")
fn write_sent(file: String, date: Date) -> Result(Nil, String)

@external(erlang, "morning_ffi", "weather")
fn weather() -> Result(String, String)

@external(erlang, "morning_ffi", "reminders")
fn reminders(chat: Int) -> List(#(Int, String))

@external(erlang, "morning_ffi", "recent")
fn recent(since: Int) -> List(#(Int, String, String))

@external(erlang, "morning_ffi", "send")
fn send(text: String) -> Nil

@external(erlang, "morning_ffi", "log")
fn log(text: String) -> Nil
