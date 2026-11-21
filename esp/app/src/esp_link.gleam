//// One session with inky: the TCP link, the radio and the requests, all in
//// this one process.
////
//// The ESP connects to inky (esp_link on the NUC, src/esp/esp_link.erl), says
//// Hello with the shared token, and waits for Welcome, which carries how
//// often and how long to scan. From then on:
////
////  - every scan_every_ms it scans BLE for scan_ms and sends what it heard
////    as a Sighting, which inky feeds to its tracker;
////  - inky's Requests (an on-demand scan, a GATT read or listing, a TCP or
////    HTTP probe, loading a module, calling a function) are answered with a
////    Reply carrying the request's ref;
////  - every minute it sends a Status (uptime, free heap, Wi-Fi RSSI).
////
//// The radio does one thing at a time, so scans and GATT jobs wait in a
//// queue; the probes need no radio and run in their own processes. Frames
//// both ways are a 4-byte big-endian length and an Erlang term
//// (term_to_binary of these Gleam types, so a Gleam `Option` arrives as
//// `{some, X}` or `none`). Anything inky sends that isn't a Down is ignored.
////
//// Load and Call are how inky runs its own code here. Load is a compiled
//// module (inky has already uncompressed its literals, as AtomVM without
//// zlib needs); AtomVM can't replace a loaded module, so loading one that is
//// already loaded answers Loaded(fresh: False), and a changed one takes a
//// restart (Call esp:restart/0). Call runs Module:Function(Args...) -- args
//// a term_to_binary'd list, so no Gleam types for them -- in its own process
//// under a heap cap and timeout, and answers Returned with the result,
//// term_to_binary'd likewise.
////
//// session/1 returns when the link drops; inky_esp reconnects.

import gleam/dict.{type Dict}
import gleam/int
import gleam/io
import gleam/list
import gleam/option.{type Option, None, Some}

pub const version = "0.1.0"

const welcome_timeout_ms = 10_000

const status_every_ms = 60_000

const gatt_timeout_ms = 25_000

// --- the wire ---------------------------------------------------------------

/// ESP -> inky.
pub type Up {
  Hello(token: String, name: String, version: String)
  Sighting(adverts: List(Advert))
  Reply(ref: Int, result: Result(Answer, String))
  Status(uptime_s: Int, free_heap: Int, wifi_rssi: Int)
}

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

/// inky -> ESP.
pub type Down {
  Welcome(scan_every_ms: Int, scan_ms: Int)
  Request(ref: Int, request: Req)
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

/// What wakes the session (inky_esp_ffi:next_event/1 builds these).
pub type Event {
  Data(BitArray)
  Closed
  ScanTick
  StatusTick
  ScanDone(reason: Int)
  GattDone(status: Int)
  GattTimeout(ref: Int)
  ProbeDone(ref: Int, result: Result(Answer, String))
  Timeout
}

pub type GattOp {
  ListChars
  Read(uuid: BitArray)
}

// --- the Erlang side (inky_esp_ffi.erl) ---------------------------------------

pub type Socket

@external(erlang, "inky_esp_ffi", "next_event")
fn next_event(timeout_ms: Int) -> Event

@external(erlang, "inky_esp_ffi", "send_after")
fn send_after(ms: Int, event: Event) -> Nil

@external(erlang, "inky_esp_ffi", "send_frame")
fn send_frame(socket: Socket, up: Up) -> Nil

@external(erlang, "inky_esp_ffi", "split_frames")
fn split_frames(buffer: BitArray) -> #(List(BitArray), BitArray)

@external(erlang, "inky_esp_ffi", "decode_down")
fn decode_down(frame: BitArray) -> Result(Down, Nil)

@external(erlang, "inky_esp_ffi", "status")
fn status() -> #(Int, Int, Int)

@external(erlang, "inky_esp_ffi", "scan")
fn scan(ms: Int) -> Result(Nil, String)

@external(erlang, "inky_esp_ffi", "scan_results")
fn scan_results() -> List(Advert)

@external(erlang, "inky_esp_ffi", "gatt")
fn gatt(mac: String, random: Bool, op: GattOp) -> Result(Nil, String)

@external(erlang, "inky_esp_ffi", "gatt_result")
fn gatt_result() -> Result(Answer, String)

@external(erlang, "inky_esp_ffi", "gatt_cancel")
fn gatt_cancel() -> Nil

@external(erlang, "inky_esp_ffi", "uuid_bytes")
fn uuid_bytes(uuid: String) -> Result(BitArray, Nil)

@external(erlang, "inky_esp_ffi", "load")
fn load(module: String, beam: BitArray) -> Result(Answer, String)

@external(erlang, "inky_esp_ffi", "probe")
fn probe(ref: Int, req: Req) -> Nil

// --- the session ------------------------------------------------------------

type Job {
  ScanJob(ref: Option(Int), ms: Int)
  GattJob(ref: Int, mac: String, op: GattOp)
}

type Radio {
  Idle
  Scanning(ref: Option(Int))
  Connected(ref: Int)
}

type State {
  State(
    socket: Socket,
    buffer: BitArray,
    scan_every_ms: Int,
    scan_ms: Int,
    radio: Radio,
    queue: List(Job),
    /// mac -> whether its address is random, from the scans, for GATT
    random: Dict(String, Bool),
  )
}

pub fn session(socket: Socket, token: String, name: String) -> Nil {
  send(socket, Hello(token:, name:, version:))
  case await_welcome(<<>>) {
    Ok(#(Welcome(scan_every_ms:, scan_ms:), rest)) -> {
      io.println(
        "link: welcomed, scanning "
        <> int.to_string(scan_ms)
        <> "ms every "
        <> int.to_string(scan_every_ms)
        <> "ms",
      )
      send_after(1000, ScanTick)
      send_after(status_every_ms, StatusTick)
      State(socket, rest, scan_every_ms, scan_ms, Idle, [], dict.new())
      |> frames
      |> loop
    }
    _ -> io.println("link: no welcome from inky")
  }
}

fn await_welcome(buffer: BitArray) -> Result(#(Down, BitArray), Nil) {
  case next_event(welcome_timeout_ms) {
    Data(bytes) -> {
      let #(found, rest) = split_frames(<<buffer:bits, bytes:bits>>)
      case list.find_map(found, decode_down) {
        Ok(Welcome(..) as w) -> Ok(#(w, rest))
        _ -> await_welcome(rest)
      }
    }
    Closed | Timeout -> Error(Nil)
    _ -> await_welcome(buffer)
  }
}

fn loop(state: State) -> Nil {
  case next_event(60_000) {
    Closed -> io.println("link: closed")
    event -> state |> handle(event) |> run_queue |> loop
  }
}

fn handle(state: State, event: Event) -> State {
  case event {
    Data(bytes) ->
      frames(State(..state, buffer: <<state.buffer:bits, bytes:bits>>))

    ScanTick -> {
      send_after(state.scan_every_ms, ScanTick)
      case list.any(state.queue, is_background_scan) || state.radio != Idle {
        True -> state
        False ->
          State(
            ..state,
            queue: list.append(state.queue, [ScanJob(None, state.scan_ms)]),
          )
      }
    }

    StatusTick -> {
      send_after(status_every_ms, StatusTick)
      let #(uptime_s, free_heap, wifi_rssi) = status()
      send(state.socket, Status(uptime_s:, free_heap:, wifi_rssi:))
      state
    }

    ScanDone(_reason) -> {
      let adverts = scan_results()
      send(state.socket, Sighting(adverts))
      case state.radio {
        Scanning(Some(ref)) ->
          send(state.socket, Reply(ref, Ok(Heard(adverts))))
        _ -> Nil
      }
      let random =
        list.fold(adverts, state.random, fn(acc, a) {
          dict.insert(acc, a.mac, a.random)
        })
      State(..state, radio: Idle, random: random)
    }

    GattDone(_status) ->
      case state.radio {
        Connected(ref) -> {
          send(state.socket, Reply(ref, gatt_result()))
          State(..state, radio: Idle)
        }
        _ -> state
      }

    GattTimeout(ref) -> {
      // ble_gatt_done follows the cancel.
      case state.radio == Connected(ref) {
        True -> gatt_cancel()
        False -> Nil
      }
      state
    }

    ProbeDone(ref, result) -> {
      send(state.socket, Reply(ref, result))
      state
    }

    Closed | Timeout -> state
  }
}

fn is_background_scan(job: Job) -> Bool {
  case job {
    ScanJob(None, _) -> True
    _ -> False
  }
}

/// Act on every whole frame in the buffer.
fn frames(state: State) -> State {
  let #(found, rest) = split_frames(state.buffer)
  list.fold(found, State(..state, buffer: rest), fn(s, frame) {
    case decode_down(frame) {
      Ok(Request(ref, req)) -> request(s, ref, req)
      _ -> s
    }
  })
}

fn request(state: State, ref: Int, req: Req) -> State {
  case req {
    Scan(ms) -> enqueue(state, ScanJob(Some(ref), int.clamp(ms, 1000, 30_000)))
    GattRead(mac, uuid) ->
      case uuid_bytes(uuid) {
        Ok(bytes) -> enqueue(state, GattJob(ref, mac, Read(bytes)))
        Error(Nil) -> reply_error(state, ref, "not a UUID: " <> uuid)
      }
    GattList(mac) -> enqueue(state, GattJob(ref, mac, ListChars))
    TcpProbe(..) | HttpProbe(..) | Call(..) -> {
      probe(ref, req)
      state
    }
    Load(module, beam) -> {
      send(state.socket, Reply(ref, load(module, beam)))
      state
    }
  }
}

fn enqueue(state: State, job: Job) -> State {
  State(..state, queue: list.append(state.queue, [job]))
}

fn reply_error(state: State, ref: Int, why: String) -> State {
  send(state.socket, Reply(ref, Error(why)))
  state
}

/// Start the next radio job, if the radio is free.
fn run_queue(state: State) -> State {
  case state.radio, state.queue {
    Idle, [job, ..rest] -> {
      let state = State(..state, queue: rest)
      case job {
        ScanJob(ref, ms) ->
          case scan(ms) {
            Ok(Nil) -> State(..state, radio: Scanning(ref))
            Error(why) -> {
              case ref {
                Some(r) -> send(state.socket, Reply(r, Error(why)))
                None -> io.println("link: scan failed: " <> why)
              }
              run_queue(state)
            }
          }
        GattJob(ref, mac, op) -> {
          let random = dict.get(state.random, mac) |> option.from_result
          case gatt(mac, option.unwrap(random, False), op) {
            Ok(Nil) -> {
              send_after(gatt_timeout_ms, GattTimeout(ref))
              State(..state, radio: Connected(ref))
            }
            Error(why) -> run_queue(reply_error(state, ref, why))
          }
        }
      }
    }
    _, _ -> state
  }
}

fn send(socket: Socket, up: Up) -> Nil {
  send_frame(socket, up)
}
