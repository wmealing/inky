//// /tv: the Sony TV from chat, answered in inky:routes/0 before the model.
////
////   /tv                    status, what's set up and how to set up the rest,
////                          and the commands
////   /tv on | off           /tv volume 20 | up | down [N]   /tv mute | unmute
////   /tv inputs             /tv input hdmi 2
////   /tv apps               /tv app netflix
////   /tv play | pause | stop | back | home | ok | up | down 3 | next ...
////   /tv keys               /tv key <any key the TV lists>
////   /tv type <text>        into the text box open on the TV
////   /tv remote             all of it as buttons (bravia_remote)
////
//// Typed explicitly, so they act at once (no confirmation). Everything but
//// the status and the input list needs the TV's IP-control key; without it
//// the reply says how to set one up.
////
//// Written in Gleam, compiled to src/gleam/bravia_command.erl; the TV itself
//// is bravia (Erlang), reached through bravia_command_ffi. From Erlang,
//// handle/2 returns {reply, Text}, bravia_remote's keyboard, or pass. run/1
//// and problem/1 are for bravia_remote and home_remote, so their buttons act
//// and word things as typing does: run(help), run(status),
//// run({power, true}), run({key, Name, Times}), run({volume_by, 2}),
//// run({input, Title}), run({app, Title}), run({type, Text});
//// problem({error, Reason}) for one of bravia's errors.

import gleam/dynamic.{type Dynamic}
import gleam/erlang/process
import gleam/int
import gleam/list
import gleam/string
import slash_command
import splitter

pub type Answer {
  Reply(String)
  /// bravia_remote:message/0's buttons.
  ReplyKeyboard(text: String, rows: Dynamic)
  Pass
}

pub type Command {
  Help
  Status
  Power(Bool)
  Mute(Bool)
  VolumeStatus
  /// An absolute level, 0 to 100.
  Volume(Int)
  /// A step up (positive) or down.
  VolumeBy(Int)
  Inputs
  Input(String)
  Apps
  App(String)
  Keys
  /// A remote key by name, pressed Times times.
  Key(name: String, times: Int)
  /// Text for the TV's open text box, as written.
  Type(String)
  Remote
  Unknown(String)
}

/// One of the TV's inputs, plugged in (connected) or not.
pub type TvInput {
  TvInput(title: String, uri: String, connected: Bool)
}

pub type TvApp {
  TvApp(title: String, uri: String)
}

/// A BRAVIA found on the network, for setting one up.
pub type FoundTv {
  FoundTv(mac: String, ip: String, model: String)
}

/// What bravia's errors mean here.
pub type Problem {
  NotConfigured
  NeedsKey
  DisplayOff
  NoTextField
  Timeout
  Api(code: Int, text: String)
  Other(String)
}

pub type Match(a) {
  Found(a)
  NotFound
  Ambiguous(List(a))
}

const step = 5

const max_presses = 10

const press_gap_ms = 300

/// Words for the remote's keys, to the TV's own names for them. Anything
/// else the TV lists is reachable with /tv key <name>.
const keys = [
  #("play", "Play"),
  #("pause", "Pause"),
  #("stop", "Stop"),
  #("back", "Return"),
  #("return", "Return"),
  #("home", "Home"),
  #("exit", "Exit"),
  #("ok", "Confirm"),
  #("select", "Confirm"),
  #("enter", "Confirm"),
  #("up", "Up"),
  #("down", "Down"),
  #("left", "Left"),
  #("right", "Right"),
  #("next", "Next"),
  #("prev", "Prev"),
  #("previous", "Prev"),
  #("forward", "Forward"),
  #("ff", "Forward"),
  #("rewind", "Rewind"),
  #("rw", "Rewind"),
  #("options", "Options"),
  #("guide", "EPG"),
  #("subtitles", "SubTitle"),
]

pub fn handle(text: String, _context: Dynamic) -> Answer {
  case slash_command.parse(text, ["/tv"]) {
    Ok(slash_command.Bare) -> Reply(overview())
    Ok(slash_command.Args(args)) ->
      case parse(args) {
        Remote -> remote_message()
        command -> Reply(run(command))
      }
    Error(Nil) -> Pass
  }
}

// Parsing (pure) ------------------------------------------------------------

pub fn parse(args: String) -> Command {
  let args = string.trim(args)
  let words =
    string.split(string.lowercase(args), " ") |> list.filter(fn(w) { w != "" })
  case words {
    [] | ["help"] | ["setup"] -> Help
    ["status"] -> Status
    ["on"] | ["power", "on"] | ["turn", "on"] -> Power(True)
    ["off"] | ["power", "off"] | ["turn", "off"] -> Power(False)
    ["mute"] -> Mute(True)
    ["unmute"] -> Mute(False)
    ["volume", ..rest] | ["vol", ..rest] -> volume(rest)
    ["inputs"] -> Inputs
    ["input", ..name] | ["source", ..name] if name != [] ->
      Input(string.join(name, " "))
    ["apps"] -> Apps
    ["app", ..name] | ["open", ..name] if name != [] ->
      App(string.join(name, " "))
    ["keys"] -> Keys
    ["remote"] -> Remote
    // As written: the TV should get "Stranger Things", spacing and all.
    ["type", _, ..] -> Type(after_first_word(args))
    ["key", ..name] | ["press", ..name] if name != [] ->
      Key(string.concat(name), 1)
    ["channel", "up"] -> Key("ChannelUp", 1)
    ["channel", "down"] -> Key("ChannelDown", 1)
    // "pause", "down 3".
    [word] -> remote(word, "1", args)
    [word, n] -> remote(word, n, args)
    _ -> Unknown(args)
  }
}

fn remote(word, n, args) {
  case list.key_find(keys, word), presses(n) {
    Ok(key), Ok(times) -> Key(key, times)
    _, _ -> Unknown(args)
  }
}

fn presses(n) {
  case int.parse(n) {
    Ok(times) if times >= 1 && times <= max_presses -> Ok(times)
    _ -> Error(Nil)
  }
}

fn after_first_word(text) {
  let #(_, _, rest) = splitter.new([" ", "\t", "\n"]) |> splitter.split(text)
  string.trim_start(rest)
}

fn volume(rest) {
  case rest {
    [] -> VolumeStatus
    ["up"] -> VolumeBy(step)
    ["down"] -> VolumeBy(-step)
    [dir, n] if dir == "up" || dir == "down" ->
      case level(n), dir {
        Ok(l), "up" -> VolumeBy(l)
        Ok(l), _ -> VolumeBy(-l)
        Error(Nil), _ -> Unknown("volume " <> dir <> " " <> n)
      }
    [n] ->
      case level(n) {
        Ok(l) -> Volume(l)
        Error(Nil) -> Unknown("volume " <> n)
      }
    _ -> Unknown(string.join(["volume", ..rest], " "))
  }
}

fn level(n) {
  case int.parse(n) {
    Ok(l) if l >= 0 && l <= 100 -> Ok(l)
    _ -> Error(Nil)
  }
}

/// The input meant by "hdmi 2", "HDMI2", "hdmi3", a label set on the TV
/// ("soundbar"), or "mirroring": spaces and case don't matter, an exact
/// title wins over a partial one.
pub fn match_input(name: String, inputs: List(TvInput)) -> Match(TvInput) {
  best(squash(name), list.map(inputs, fn(i) { #(squash(i.title), i) }))
}

pub fn match_app(name: String, apps: List(TvApp)) -> Match(TvApp) {
  best(squash(name), list.map(apps, fn(a) { #(squash(a.title), a) }))
}

/// A remote key by name ("channelup", "Channel Up", "ChannelUp"): exact only,
/// since a key pressed by a partial match ("power" for "PowerOff") would be a
/// surprise. The TV's name for it and its code.
pub fn match_key(
  name: String,
  keys: List(#(String, String)),
) -> Result(#(String, String), Nil) {
  let want = squash(name)
  list.find(keys, fn(key) { squash(key.0) == want })
}

fn best(want, named: List(#(String, a))) -> Match(a) {
  case list.find(named, fn(n) { n.0 == want }) {
    Ok(#(_, x)) -> Found(x)
    Error(Nil) ->
      case list.filter(named, fn(n) { string.contains(n.0, want) }) {
        [#(_, x)] -> Found(x)
        [] -> NotFound
        several -> Ambiguous(list.map(several, fn(n) { n.1 }))
      }
  }
}

fn squash(text) {
  string.lowercase(text)
  |> string.to_graphemes
  |> list.filter(string.contains("abcdefghijklmnopqrstuvwxyz0123456789", _))
  |> string.concat
}

// Running -------------------------------------------------------------------

pub fn run(command: Command) -> String {
  case command {
    Help | Remote -> overview()
    Unknown(args) -> "I don't know \"/tv " <> args <> "\".\n\n" <> commands
    _ ->
      case configured() {
        False -> overview()
        True -> act(command)
      }
  }
}

fn act(command) {
  case command {
    Status -> status_line()
    VolumeStatus ->
      case get_volume() {
        Ok(#(v, muted)) ->
          "Volume "
          <> int.to_string(v)
          <> case muted {
            True -> " (muted)"
            False -> ""
          }
          <> "."
        Error(why) -> explain(why)
      }
    Power(True) -> said(set_power(True), "Turning the TV on.")
    Power(False) -> said(set_power(False), "Turning the TV off.")
    Mute(True) -> said(set_mute(True), "Muted.")
    Mute(False) -> said(set_mute(False), "Unmuted.")
    Volume(l) -> volume_set(int.to_string(l))
    VolumeBy(n) if n < 0 -> volume_set(int.to_string(n))
    VolumeBy(n) -> volume_set("+" <> int.to_string(n))
    Inputs ->
      case all_inputs() {
        Ok(inputs) -> input_list(inputs)
        Error(why) -> explain(why)
      }
    Input(name) ->
      case all_inputs() {
        Ok(inputs) ->
          case match_input(name, inputs) {
            Found(i) -> said(play(i.uri), "Switched to " <> i.title <> ".")
            NotFound ->
              "No input called \"" <> name <> "\". " <> input_list(inputs)
            Ambiguous(several) ->
              "Which one: "
              <> names(list.map(several, fn(i) { i.title }))
              <> "?"
          }
        Error(why) -> explain(why)
      }
    Apps ->
      case apps() {
        Ok(apps) ->
          "Apps: "
          <> names(list.map(apps, fn(a) { a.title }))
          <> ".\nOpen one with /tv app <name>."
        Error(why) -> explain(why)
      }
    App(name) ->
      case apps() {
        Ok(apps) ->
          case match_app(name, apps) {
            Found(a) -> said(open_app(a.uri), "Opening " <> a.title <> ".")
            NotFound -> "No app called \"" <> name <> "\". /tv apps lists them."
            Ambiguous(several) ->
              "Which one: "
              <> names(list.map(several, fn(a) { a.title }))
              <> "?"
          }
        Error(why) -> explain(why)
      }
    Type(text) ->
      said(
        set_text(text),
        "Typed \"" <> text <> "\" on the TV. Press OK or Enter to search.",
      )
    Keys ->
      case remote_keys() {
        Ok(keys) ->
          "The TV's remote keys: "
          <> names(list.map(keys, fn(k) { k.0 }))
          <> ".\nPress one with /tv key <name>."
        Error(why) -> explain(why)
      }
    Key(name, times) ->
      case remote_keys() {
        Ok(keys) ->
          case match_key(name, keys) {
            Ok(#(key, code)) ->
              said(
                press(code, times),
                "Pressed "
                  <> key
                  <> case times {
                  1 -> ""
                  _ -> " " <> int.to_string(times) <> " times"
                }
                  <> ".",
              )
            Error(Nil) ->
              "The TV has no \"" <> name <> "\" key. /tv keys lists them."
          }
        Error(why) -> explain(why)
      }
    Help | Remote | Unknown(_) -> overview()
  }
}

fn volume_set(level) {
  case set_volume(level) {
    Ok(Nil) ->
      case get_volume() {
        Ok(#(v, _)) -> "Volume " <> int.to_string(v) <> "."
        Error(_) -> "Volume changed."
      }
    Error(why) -> explain(why)
  }
}

fn input_list(inputs: List(TvInput)) {
  "Inputs (* = something plugged in):\n"
  <> list.map(inputs, fn(i) {
    case i.connected {
      True -> "* "
      False -> "  "
    }
    <> i.title
  })
  |> string.join("\n")
  <> "\nSwitch with /tv input <name>."
}

/// Times presses, a moment apart so the TV sees each one; stops at the
/// first that fails.
fn press(code, times) {
  case press_key(code) {
    Ok(Nil) if times > 1 -> {
      process.sleep(press_gap_ms)
      press(code, times - 1)
    }
    result -> result
  }
}

fn said(result, text) {
  case result {
    Ok(Nil) -> text
    Error(why) -> explain(why)
  }
}

fn names(titles) {
  string.join(titles, ", ")
}

/// What went wrong with one of bravia's {error, Reason}, and what to do
/// about it.
pub fn problem(error: Dynamic) -> String {
  explain(reason(error))
}

fn explain(why) {
  case why {
    NeedsKey ->
      case has_key() {
        True ->
          "The TV refused the key. Check that bravia psk matches the Pre-Shared Key set on the TV.\n\n"
          <> key_steps
        False -> "That needs the TV's IP-control key.\n\n" <> key_steps
      }
    NoTextField ->
      "There's no text box open on the TV. Open one (a search box, say), then send it again."
    DisplayOff -> "The TV is in standby; turn it on first with /tv on."
    NotConfigured -> address_steps()
    Timeout -> "The TV didn't answer. Is it plugged in and on the network?"
    Api(code, text) ->
      "The TV said no: " <> text <> " (error " <> int.to_string(code) <> ")."
    Other(what) -> "Couldn't reach the TV: " <> what
  }
}

// /tv on its own: status, setup, commands ------------------------------------

fn overview() {
  let address = configured()
  let key = has_key()
  let status = case address {
    True -> status_line()
    False -> "The TV isn't set up yet."
  }
  let finish = case address, key {
    True, True -> ""
    _, _ ->
      "\n\nTo finish setting up:\n"
      <> case address {
        True -> ""
        False -> address_steps() <> "\n"
      }
      <> case key {
        True -> ""
        False -> key_steps <> "\n"
      }
      <> "Then deploy with make deploy-full (a plain deploy keeps the old settings)."
  }
  status
  <> "\n\nSetup:\n"
  <> tick(address)
  <> " address"
  <> case address {
    True -> ""
    False -> " (needed for anything)"
  }
  <> "\n"
  <> tick(key)
  <> " IP-control key"
  <> case key {
    True -> ""
    False -> " (needed for what's playing and every control)"
  }
  <> finish
  <> "\n\nTo turn the TV on from standby, also set Settings > Network > Remote start to On."
  <> "\n\n"
  <> commands
}

/// A fresh reading, worded as the "tv" sensor words it.
fn status_line() {
  case reading() {
    Ok(text) -> text
    Error(why) -> explain(why)
  }
}

fn tick(done) {
  case done {
    True -> "[x]"
    False -> "[ ]"
  }
}

fn address_steps() {
  case find() {
    [tv, ..more] ->
      "Found a BRAVIA "
      <> tv.model
      <> " at "
      <> tv.ip
      <> case more {
        [] -> ""
        _ -> " (and " <> int.to_string(list.length(more)) <> " more)"
      }
      <> ". In config/sys.config, in the inky section, add\n  {bravia, [{mac, \""
      <> tv.mac
      <> "\"}]}\n(the MAC rather than the IP keeps working when the router gives the TV a new address)."
    [] ->
      "The TV's address: in config/sys.config, in the inky section, add
  {bravia, [{mac, \"<the TV's MAC>\"}]}
(or {host, \"192.168.1.x\"}). /devices shows the MAC; the mac form keeps working when the router gives the TV a new IP."
  }
}

const key_steps =
  "The key: on the TV, Settings > Network > Home network > IP control:
  Authentication: Normal and Pre-Shared Key
  Pre-Shared Key: choose one
then add {psk, \"<that key>\"} to the bravia settings in config/sys.config."

const commands =
  "Commands:
/tv status
/tv on, /tv off
/tv volume 20, /tv volume up, /tv volume down 10
/tv mute, /tv unmute
/tv inputs, /tv input hdmi 2
/tv apps, /tv app netflix
/tv play, pause, stop, back, home, ok
/tv up, down, left, right (or down 3), next, prev, forward, rewind
/tv channel up, /tv keys, /tv key <name>
/tv type <text>: into the TV's open text box
/tv remote: all of it as buttons"

// The TV --------------------------------------------------------------------

@external(erlang, "bravia", "configured")
fn configured() -> Bool

@external(erlang, "bravia", "has_key")
fn has_key() -> Bool

@external(erlang, "bravia_remote", "message")
fn remote_message() -> Answer

@external(erlang, "bravia_command_ffi", "reason")
fn reason(error: Dynamic) -> Problem

@external(erlang, "bravia_command_ffi", "reading")
fn reading() -> Result(String, Problem)

@external(erlang, "bravia_command_ffi", "find")
fn find() -> List(FoundTv)

@external(erlang, "bravia_command_ffi", "volume")
fn get_volume() -> Result(#(Int, Bool), Problem)

@external(erlang, "bravia_command_ffi", "set_volume")
fn set_volume(level: String) -> Result(Nil, Problem)

@external(erlang, "bravia_command_ffi", "set_power")
fn set_power(on: Bool) -> Result(Nil, Problem)

@external(erlang, "bravia_command_ffi", "set_mute")
fn set_mute(mute: Bool) -> Result(Nil, Problem)

@external(erlang, "bravia_command_ffi", "all_inputs")
fn all_inputs() -> Result(List(TvInput), Problem)

@external(erlang, "bravia_command_ffi", "play")
fn play(uri: String) -> Result(Nil, Problem)

@external(erlang, "bravia_command_ffi", "apps")
fn apps() -> Result(List(TvApp), Problem)

@external(erlang, "bravia_command_ffi", "open_app")
fn open_app(uri: String) -> Result(Nil, Problem)

@external(erlang, "bravia_command_ffi", "set_text")
fn set_text(text: String) -> Result(Nil, Problem)

@external(erlang, "bravia_command_ffi", "remote_keys")
fn remote_keys() -> Result(List(#(String, String)), Problem)

@external(erlang, "bravia_command_ffi", "press")
fn press_key(code: String) -> Result(Nil, Problem)
