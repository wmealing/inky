//// /plug: the smart plugs (tuya_plug) from chat, answered in inky:routes/0
//// before the model.
////
////   /plug (or /plugs)          each plug: on or off, its power draw
////   /plug <name> on | off      /plug <name> usb on | off
////
//// Also "turn off the bedroom light", "switch the heater on", "fan off",
//// when the name is a plug's (anything else goes on to the model): on and off
//// are what's said most, and a small model answers "done!" without calling
//// anything often enough that these don't go to it. Typed explicitly, so
//// they act at once.
////
//// Written in Gleam, compiled to src/gleam/tuya_command.erl. switch/3,
//// describe/2, problem/1, overview/0, lines/1 and report/1 are for
//// tuya_sensor, tuya_controller and home_remote too, so all word things
//// alike. From Erlang, handle/2 returns {reply, Text} or pass.

import gleam/dynamic.{type Dynamic}
import gleam/int
import gleam/list
import gleam/option.{None, Some}
import gleam/regexp
import gleam/string
import slash_command
import tuya
import tuya_plug.{type Outlet, type Problem, type Status, Main, Usb}

pub type Answer {
  Reply(String)
  Pass
}

pub type Command {
  Status
  Help
  Switch(name: String, outlet: Outlet, on: Bool)
  Unknown(String)
}

pub fn handle(text: String, _context: Dynamic) -> Answer {
  case slash_command.parse(text, ["/plug", "/plugs"]) {
    Ok(slash_command.Bare) -> Reply(overview())
    Ok(slash_command.Args(args)) -> Reply(run(parse(args)))
    Error(Nil) ->
      case spoken(text) {
        Ok(#(name, on)) ->
          case tuya_plug.find(name) {
            Error(tuya_plug.Unknown(_)) -> Pass
            _ -> Reply(switch(name, Main, on))
          }
        Error(Nil) -> Pass
      }
  }
}

// Parsing (pure) ------------------------------------------------------------

pub fn parse(args: String) -> Command {
  let words =
    string.split(string.trim(args), " ") |> list.filter(fn(w) { w != "" })
  case list.reverse(list.map(words, string.lowercase)) {
    [] | ["status"] | ["list"] -> Status
    ["help"] | ["setup"] -> Help
    [word, "usb", _, ..] -> on_off(word, Usb, name(words, 2))
    [word, _, ..] -> on_off(word, Main, name(words, 1))
    _ -> Unknown(string.trim(args))
  }
}

fn on_off(word, outlet, name) {
  case word {
    "on" -> Switch(name, outlet, True)
    "off" -> Switch(name, outlet, False)
    _ -> Unknown(name)
  }
}

/// The words before the last n, as typed.
fn name(words, n) {
  list.take(words, list.length(words) - n) |> string.join(" ")
}

/// "turn off the bedroom light", "switch the heater on", "fan off": the
/// name and whether on.
pub fn spoken(text: String) -> Result(#(String, Bool), Nil) {
  let text = trim_end(string.trim(text))
  let options = regexp.Options(case_insensitive: True, multi_line: False)
  list.find_map(
    [
      #(
        "^(?:please\\s+)?(?:turn|switch)\\s+(on|off)\\s+(?:the\\s+)?(.+?)(?:\\s+please)?$",
        True,
      ),
      #(
        "^(?:please\\s+)?(?:turn|switch)\\s+(?:the\\s+)?(.+?)\\s+(on|off)(?:\\s+please)?$",
        False,
      ),
      #("^(?:the\\s+)?(.+?)\\s+(on|off)$", False),
    ],
    fn(pattern) {
      let #(source, on_first) = pattern
      let assert Ok(re) = regexp.compile(source, options)
      case regexp.scan(re, text) {
        [regexp.Match(submatches: [Some(a), Some(b)], ..), ..] -> {
          let #(on_off, name) = case on_first {
            True -> #(a, b)
            False -> #(b, a)
          }
          Ok(#(name, string.lowercase(on_off) == "on"))
        }
        _ -> Error(Nil)
      }
    },
  )
}

fn trim_end(text) {
  case string.ends_with(text, ".") || string.ends_with(text, "!") {
    True -> trim_end(string.drop_end(text, 1))
    False -> text
  }
}

// Acting --------------------------------------------------------------------

fn run(command) {
  case command {
    Status -> overview()
    Help -> commands
    Switch(name, outlet, on) -> switch(name, outlet, on)
    Unknown(what) ->
      "I don't know \"" <> what <> "\" for the plugs.\n\n" <> commands
  }
}

pub fn switch(name: String, outlet: Outlet, on: Bool) -> String {
  case tuya_plug.find(name) {
    Ok(plug) -> {
      let reply = case tuya_plug.set(plug, outlet, on) {
        Ok(status) -> describe(plug.name, status)
        Error(why) -> plug.name <> ": " <> problem(why)
      }
      // So a question straight after sees it.
      poll_sensor()
      reply
    }
    Error(why) -> problem(why)
  }
}

/// One plug, as a line of overview/0.
pub fn report(name: String) -> String {
  case tuya_plug.find(name) {
    Ok(plug) -> line(#(plug.name, tuya_plug.status(plug)))
    Error(why) -> problem(why)
  }
}

pub fn overview() -> String {
  case tuya_plug.statuses() {
    [] -> setup
    statuses -> lines(statuses)
  }
}

/// One line per plug, from tuya_plug.statuses/0.
pub fn lines(statuses: List(#(String, Result(Status, Problem)))) -> String {
  list.map(statuses, line) |> string.join("\n")
}

fn line(status) {
  case status {
    #(name, Ok(status)) -> describe(name, status)
    #(name, Error(why)) -> name <> ": " <> problem(why)
  }
}

pub fn describe(name: String, status: Status) -> String {
  let usb = case status.usb {
    Some(on) -> ", USB " <> on_off_word(on)
    None -> ""
  }
  let watts = case status.energy, status.on {
    Some(energy), True -> ", " <> tenths(energy.deciwatts) <> " W"
    _, _ -> ""
  }
  name <> ": " <> on_off_word(status.on) <> usb <> watts <> "."
}

fn on_off_word(on) {
  case on {
    True -> "on"
    False -> "off"
  }
}

fn tenths(n) {
  int.to_string(n / 10) <> "." <> int.to_string(n % 10)
}

pub fn problem(why: Problem) -> String {
  case why {
    tuya_plug.Device(tuya.Connect(_)) ->
      "not answering: is it plugged in and on the Wi-Fi?"
    tuya_plug.NoUsb -> "it has no USB ports."
    tuya_plug.NoAddress ->
      "I don't know its address yet: the tracker hasn't seen it."
    tuya_plug.Device(tuya.NoVersionAnswered) ->
      "it refused every protocol version: check its id and key."
    tuya_plug.Device(tuya.WrongKey) ->
      "it refused the local key: check it (re-pairing changes it)."
    tuya_plug.Device(tuya.BadKeyLength) ->
      "its local key must be 16 characters."
    tuya_plug.Device(tuya.Busy) -> "busy with another request; try again."
    tuya_plug.Unknown(name) ->
      "There's no plug called \""
      <> name
      <> "\". There's: "
      <> string.join(tuya_plug.names(), ", ")
      <> "."
    tuya_plug.Ambiguous(names) ->
      "Which one? " <> string.join(names, ", ") <> "."
    tuya_plug.UnexpectedDps(dps) -> "didn't answer properly: " <> dps
    tuya_plug.NotAnswered(why) -> "didn't answer properly: " <> why
    tuya_plug.Device(why) -> "didn't answer properly: " <> string.inspect(why)
  }
}

const commands =
  "/plug -- every plug, on or off and its power draw
/plug <name> on | off
/plug <name> usb on | off -- the USB ports, where it has them
Or just \"turn off the <name>\". Rename one as in /devices: \"call <name> <new name>\"."

const setup =
  "No smart plugs are set up. Each needs its device id and local key, which only Tuya's cloud has (`uvx --from tinytuya python -m tinytuya wizard` fetches them), set as {tuya, [{devices, [#{name => ..., mac => ..., id => ..., key => ...}]}]} in the inky settings."

@external(erlang, "tuya_plug_ffi", "poll_sensor")
fn poll_sensor() -> Nil
