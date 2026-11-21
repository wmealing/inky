//// /esp: the ESP32 nodes (esp_link) from chat, answered in inky:routes/0
//// before the model.
////
////   /esp                      each node: room, uptime, Wi-Fi, last scan
////   /esp heard                what the last background scan heard
////   /esp scan [secs]          scan now (default 10s) and list what's heard
////   /esp gatt <mac>           a device's GATT characteristics
////   /esp read <mac> <uuid>    read one ("2a19", or a full 128-bit UUID)
////   /esp tcp <host> <port>    can the ESP reach it, and how fast
////   /esp http <host> [port] [path]   the status line of a GET
////   /esp jobs                 the ESP jobs (esp_job) inky sends each node
////   /esp load <job>           send one again (each node gets all on connect)
////   /esp call <module> <function> [args]   run it there; args are Erlang
////                             terms, "/esp call esp_job_sys gpio_read 9"
////   /esp restart              reboot the node (to take a changed job)
////
//// Anything that waits on the ESP is asked through esp_link:ask/3, which
//// sends the answer itself when it comes, so inky's process never waits;
//// the immediate reply only says what's happening.
////
//// Req, Answer, Advert and Characteristic are the ESP's own types
//// (esp/app/src/esp_link.gleam): what it sends decodes straight into them,
//// once esp_link:check_answer/1 has checked the shape. Keep them in step.
//// Tables stay within 50 characters, for Telegram's code blocks.

import gleam/bit_array
import gleam/dynamic.{type Dynamic}
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import route.{type Answer as Response, Pass, Reply, ReplyPre}
import slash_command

pub type Advert {
  Advert(
    mac: String,
    random: Bool,
    rssi: Int,
    name: Option(String),
    company: Option(Int),
  )
}

pub type Characteristic {
  Characteristic(uuid: String, properties: Int, handle: Int)
}

pub type Answer {
  Heard(adverts: List(Advert))
  Value(bytes: BitArray)
  Characteristics(List(Characteristic))
  Reached(ms: Int)
  HttpStatus(status: Int, ms: Int)
  Loaded(module: String, fresh: Bool)
  Returned(term: BitArray)
}

pub type Req {
  Scan(ms: Int)
  GattRead(mac: String, uuid: String)
  GattList(mac: String)
  TcpProbe(host: String, port: Int)
  HttpProbe(host: String, port: Int, path: String)
  Load(module: String, beam: BitArray)
  Call(module: String, function: String, args: BitArray, timeout_ms: Int)
}

/// A connected node, as esp_command_ffi:nodes/0 gives it.
pub type Node {
  Node(
    name: String,
    ip: String,
    version: String,
    connected_s: Int,
    room: Option(String),
    heard: Option(Int),
    heard_ago_s: Option(Int),
    uptime_s: Option(Int),
    free_heap: Option(Int),
    wifi_rssi: Option(Int),
  )
}

pub type Command {
  Overview
  Help
  LastHeard
  Jobs
  LoadJob(module: String)
  CallFunction(module: String, function: String, args: String)
  Ask(req: Req)
  Unknown(String)
}

const default_scan_s = 10

const call_timeout_ms = 30_000

/// term_to_binary([])
const no_args = <<131, 106>>

pub fn handle(text: String, context: Dynamic) -> Response {
  case slash_command.parse(text, ["/esp"]) {
    Ok(slash_command.Bare) -> Reply(overview(nodes()))
    Ok(slash_command.Args(args)) -> run(parse(args), context)
    Error(Nil) -> Pass
  }
}

fn run(command: Command, context: Dynamic) -> Response {
  case command {
    Overview -> Reply(overview(nodes()))
    Help -> Reply(help())
    LastHeard ->
      case last_sighting() {
        Ok(#(ago_s, adverts)) ->
          ReplyPre(
            "Heard " <> ago(ago_s) <> " ago:\n" <> scan_table(adverts, maker),
          )
        Error(why) -> Reply(why)
      }
    Jobs -> Reply(jobs_text(jobs()))
    LoadJob(module) ->
      case job_beam(module) {
        Ok(beam) -> run(Ask(Load(module, beam)), context)
        Error(why) -> Reply(why <> ". /esp jobs lists them.")
      }
    CallFunction(module, function, args) ->
      case encode_args(args) {
        Ok(bin) ->
          run(Ask(Call(module, function, bin, call_timeout_ms)), context)
        Error(why) -> Reply("I couldn't read the arguments: " <> why)
      }
    Ask(req) -> {
      ask(context, #(req, timeout_ms(req)), fn(result) { describe(req, result) })
      Reply(asking(req))
    }
    Unknown(args) ->
      Reply("I don't know \"/esp " <> args <> "\".\n\n" <> help())
  }
}

// Parsing (pure) ------------------------------------------------------------

pub fn parse(args: String) -> Command {
  let words = route.words(args)
  case list.map(words, string.lowercase) {
    [] | ["status"] -> Overview
    ["help"] -> Help
    ["heard"] | ["last"] -> LastHeard
    ["scan"] -> Ask(Scan(default_scan_s * 1000))
    ["scan", secs] ->
      case route.int_between(string.replace(secs, "s", ""), 1, 30) {
        Ok(s) -> Ask(Scan(s * 1000))
        Error(Nil) -> Unknown(args)
      }
    ["gatt", mac] | ["list", mac] -> with_mac(mac, args, GattList)
    ["read", mac, uuid] -> with_mac(mac, args, GattRead(_, uuid))
    ["tcp", host, port] ->
      case port_number(port) {
        Ok(p) -> Ask(TcpProbe(host, p))
        Error(Nil) -> Unknown(args)
      }
    ["http", host] -> Ask(HttpProbe(host, 80, "/"))
    ["http", host, port] -> http(host, port, "/", args)
    ["http", host, port, ..] ->
      // The path as typed: case matters there.
      http(host, port, list.drop(words, 3) |> string.join(" "), args)
    ["jobs"] -> Jobs
    ["load", _] ->
      case words {
        [_, module] -> LoadJob(module)
        _ -> Unknown(args)
      }
    ["call", _, _, ..] ->
      // Names and arguments as typed: atoms and strings are case-sensitive.
      case words {
        [_, module, function, ..rest] ->
          CallFunction(module, function, string.join(rest, " "))
        _ -> Unknown(args)
      }
    ["restart"] -> Ask(Call("esp", "restart", no_args, 1000))
    _ -> Unknown(string.trim(args))
  }
}

fn http(host, port, path, args) {
  case port_number(port) {
    Ok(p) -> Ask(HttpProbe(host, p, path))
    Error(Nil) -> Unknown(args)
  }
}

fn with_mac(mac: String, args: String, make: fn(String) -> Req) -> Command {
  case is_mac(mac) {
    True -> Ask(make(mac))
    False -> Unknown(args)
  }
}

/// "aa:bb:cc:dd:ee:ff", lower case.
fn is_mac(mac: String) -> Bool {
  let parts = string.split(mac, ":")
  list.length(parts) == 6
  && list.all(parts, fn(part) {
    string.length(part) == 2
    && list.all(string.to_graphemes(part), string.contains(
      "0123456789abcdef",
      _,
    ))
  })
}

fn port_number(s: String) -> Result(Int, Nil) {
  route.int_between(s, 1, 65_535)
}

/// How long to wait: a background scan may hold the radio first (scan_ms,
/// 8s by default), and a connection the ESP gives up on after 25s.
pub fn timeout_ms(req: Req) -> Int {
  case req {
    Scan(ms) -> ms + 15_000
    GattRead(..) | GattList(..) -> 45_000
    TcpProbe(..) | HttpProbe(..) -> 15_000
    Load(..) -> 20_000
    Call(timeout_ms:, ..) -> timeout_ms + 5000
  }
}

// Wording (pure) ------------------------------------------------------------

fn asking(req: Req) -> String {
  case req {
    Scan(ms) -> "Scanning from the ESP for " <> int.to_string(ms / 1000) <> "s…"
    GattList(mac) -> "Connecting to " <> mac <> " from the ESP…"
    GattRead(mac, uuid) -> "Reading " <> uuid <> " on " <> mac <> "…"
    TcpProbe(host, port) ->
      "Trying " <> host <> ":" <> int.to_string(port) <> " from the ESP…"
    HttpProbe(host, port, path) ->
      "Fetching http://" <> host <> ":" <> int.to_string(port) <> path <> "…"
    Load(module, _) -> "Loading " <> module <> " on the ESP…"
    Call("esp", "restart", _, _) -> "Restarting the ESP…"
    Call(module, function, _, _) ->
      "Running " <> module <> ":" <> function <> " on the ESP…"
  }
}

/// The answer's message: #(monospace?, text).
pub fn describe(req: Req, result: Result(Answer, String)) -> #(Bool, String) {
  case req, result {
    // It reboots before it can answer.
    Call("esp", "restart", _, _), _ -> #(
      False,
      "The ESP is restarting. It reconnects in a few seconds and is sent its jobs again.",
    )
    _, Error(why) -> #(False, "The ESP couldn't: " <> why <> ".")
    Load(module, _), Ok(Loaded(fresh: True, ..)) -> #(
      False,
      "Loaded " <> module <> " on the ESP.",
    )
    Load(module, _), Ok(Loaded(fresh: False, ..)) -> #(
      False,
      module
        <> " was already loaded on the ESP, and AtomVM can't replace it: /esp restart to load a changed one.",
    )
    Call(module, function, _, _), Ok(Returned(term)) -> #(
      True,
      module <> ":" <> function <> " returned:\n" <> show_term(term),
    )
    Scan(ms), Ok(Heard(adverts)) -> #(
      True,
      "Heard in "
        <> int.to_string(ms / 1000)
        <> "s:\n"
        <> scan_table(adverts, maker),
    )
    GattList(mac), Ok(Characteristics(chrs)) -> #(True, chr_table(mac, chrs))
    GattRead(mac, uuid), Ok(Value(bytes)) -> #(
      False,
      uuid_name(uuid) <> " on " <> mac <> ": " <> value_text(bytes),
    )
    TcpProbe(host, port), Ok(Reached(ms)) -> #(
      False,
      host
        <> ":"
        <> int.to_string(port)
        <> " answered in "
        <> int.to_string(ms)
        <> "ms.",
    )
    HttpProbe(host, _, path), Ok(HttpStatus(status, ms)) -> #(
      False,
      "http://"
        <> host
        <> path
        <> " answered "
        <> int.to_string(status)
        <> " in "
        <> int.to_string(ms)
        <> "ms.",
    )
    _, Ok(_) -> #(False, "The ESP answered something else.")
  }
}

/// Strongest first: mac, RSSI, maker, name.
pub fn scan_table(
  adverts: List(Advert),
  maker: fn(Option(Int)) -> String,
) -> String {
  case adverts {
    [] -> "nothing"
    _ ->
      adverts
      |> list.sort(fn(a, b) { int.compare(b.rssi, a.rssi) })
      |> list.map(fn(a) {
        let name = option.unwrap(a.name, "")
        string.trim_end(
          a.mac
          <> " "
          <> string.pad_start(int.to_string(a.rssi), 4, " ")
          <> " "
          <> string.pad_end(string.slice(maker(a.company), 0, 9), 9, " ")
          <> " "
          <> string.slice(name, 0, 17),
        )
      })
      |> string.join("\n")
  }
}

pub fn chr_table(mac: String, chrs: List(Characteristic)) -> String {
  case chrs {
    [] -> mac <> " has no characteristics I can see."
    _ ->
      mac
      <> ":\n"
      <> {
        chrs
        |> list.map(fn(c) {
          string.pad_end(props(c.properties), 5, " ")
          <> " "
          <> uuid_name(c.uuid)
        })
        |> string.join("\n")
      }
      <> "\n(r read, w write, n notify, i indicate)"
  }
}

fn props(p: Int) -> String {
  [#(0x02, "r"), #(0x08, "w"), #(0x04, "w"), #(0x10, "n"), #(0x20, "i")]
  |> list.filter(fn(bit) { int.bitwise_and(p, bit.0) != 0 })
  |> list.map(fn(bit) { bit.1 })
  |> list.unique
  |> string.concat
}

/// The common SIG characteristics by name; others as NimBLE prints them.
pub fn uuid_name(uuid: String) -> String {
  let short = string.lowercase(uuid) |> string.replace("0x", "")
  case short {
    "2a00" -> "Device Name (2a00)"
    "2a19" -> "Battery Level (2a19)"
    "2a24" -> "Model (2a24)"
    "2a25" -> "Serial Number (2a25)"
    "2a26" -> "Firmware (2a26)"
    "2a29" -> "Manufacturer (2a29)"
    "2a6e" -> "Temperature (2a6e)"
    "2a6f" -> "Humidity (2a6f)"
    _ -> uuid
  }
}

/// Text if it reads as text; the bytes in hex; and up to 4 bytes as the
/// little-endian number they usually are.
pub fn value_text(bytes: BitArray) -> String {
  let hex = string.lowercase(bit_array.base16_encode(bytes))
  let text = case bit_array.to_string(bytes) {
    Ok(s) ->
      case s != "" && list.all(string.to_utf_codepoints(s), printable) {
        True -> Some("\"" <> s <> "\"")
        False -> None
      }
    Error(Nil) -> None
  }
  let number = case bit_array.byte_size(bytes) {
    n if n >= 1 && n <= 4 -> Some(int.to_string(little_endian(bytes)))
    _ -> None
  }
  [text, Some("hex " <> hex), number]
  |> option.values
  |> string.join(", ")
}

fn printable(c: UtfCodepoint) -> Bool {
  string.utf_codepoint_to_int(c) >= 32
}

fn little_endian(bytes: BitArray) -> Int {
  case bytes {
    <<b, rest:bits>> -> b + 256 * little_endian(rest)
    _ -> 0
  }
}

pub fn overview(nodes: List(Node)) -> String {
  case nodes {
    [] ->
      "No ESP is connected. Its firmware and setup are in esp/ in inky's source."
    _ -> list.map(nodes, node_line) |> string.join("\n\n")
  }
}

fn node_line(n: Node) -> String {
  let room = case n.room {
    Some(r) -> " in " <> r
    None -> ""
  }
  let health = case n.uptime_s, n.free_heap, n.wifi_rssi {
    Some(up), Some(heap), Some(rssi) ->
      "\nup "
      <> ago(up)
      <> ", "
      <> int.to_string(heap / 1024)
      <> "KB free, Wi-Fi "
      <> int.to_string(rssi)
      <> " dBm"
    _, _, _ -> ""
  }
  let heard = case n.heard, n.heard_ago_s {
    Some(count), Some(s) ->
      "\nlast scan "
      <> ago(s)
      <> " ago heard "
      <> int.to_string(count)
      <> " devices (/esp heard)"
    _, _ -> "\nno scan yet"
  }
  n.name
  <> room
  <> " ("
  <> n.ip
  <> ", "
  <> n.version
  <> "), connected "
  <> ago(n.connected_s)
  <> health
  <> heard
}

pub fn jobs_text(jobs: List(#(String, String))) -> String {
  case jobs {
    [] ->
      "There are no ESP jobs: they're modules in src/esp/jobs/ with -behaviour(esp_job)."
    _ ->
      "Each node is sent these when it connects:\n"
      <> {
        list.map(jobs, fn(j) { j.0 <> ": " <> j.1 })
        |> string.join("\n")
      }
  }
}

fn help() -> String {
  "/esp: the ESP nodes and what they hear
/esp heard: the last background scan
/esp scan [secs]: scan now
/esp gatt <mac>: list a device's characteristics
/esp read <mac> <uuid>: read one
/esp tcp <host> <port>, /esp http <host> [port] [path]: probes
/esp jobs, /esp load <job>: inky's code on the ESP
/esp call <module> <function> [args]: run a function there
/esp restart: reboot it"
}

fn ago(s: Int) -> String {
  case s {
    s if s < 60 -> int.to_string(s) <> "s"
    s if s < 3600 -> int.to_string(s / 60) <> "m"
    s if s < 86_400 -> int.to_string(s / 3600) <> "h"
    s -> int.to_string(s / 86_400) <> "d"
  }
}

// Erlang --------------------------------------------------------------------

@external(erlang, "esp_command_ffi", "nodes")
fn nodes() -> List(Node)

@external(erlang, "esp_command_ffi", "last_sighting")
fn last_sighting() -> Result(#(Int, List(Advert)), String)

@external(erlang, "esp_command_ffi", "maker")
fn maker(company: Option(Int)) -> String

@external(erlang, "esp_command_ffi", "jobs")
fn jobs() -> List(#(String, String))

@external(erlang, "esp_command_ffi", "job_beam")
fn job_beam(module: String) -> Result(BitArray, String)

@external(erlang, "esp_command_ffi", "encode_args")
fn encode_args(text: String) -> Result(BitArray, String)

@external(erlang, "esp_command_ffi", "show_term")
fn show_term(term: BitArray) -> String

@external(erlang, "esp_link", "ask")
fn ask(
  context: Dynamic,
  request: #(Req, Int),
  format: fn(Result(Answer, String)) -> #(Bool, String),
) -> Nil
