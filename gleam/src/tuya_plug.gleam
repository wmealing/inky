//// The Tuya smart plugs (Arlec Grid Connect PC191HA, PC192HA), by name,
//// through their local protocol (tuya). tuya_sensor reads them all,
//// tuya_controller and /plug (tuya_command) switch them. Settings:
////   {tuya, [{devices, [#{name => "bedroom light", mac => "e4:ae:e4:52:4c:63",
////                        ip => "192.168.1.19", id => "...", key => "...",
////                        version => "3.5"}, ...]}]}
//// id, key and version come from `tinytuya wizard' (sys.config.example).
////
//// A plug's name is its name in /devices: the tracker knows each by its MAC,
//// so "call bedroom light bedside lamp" renames it for switching too. The
//// configured name is only for a plug the tracker hasn't seen. Its address
//// is the tracker's too, so a new DHCP lease doesn't lose it; ip is the
//// fallback.
////
//// What a plug reports: dp 1 the outlet; on a PC192HA dp 2 the USB ports;
//// on a PC191HA dp 18 current (mA), 19 power (0.1 W), 20 voltage (0.1 V).
//// The plug refreshes the energy figures only every so often, so watts just
//// after switching are the old ones.
////
//// Written in Gleam, compiled to src/gleam/tuya_plug.erl; the settings and
//// the tracker are read by tuya_plug_ffi.erl. From Erlang, names/0 is every
//// plug's name, statuses/0 [{Name, {ok, Status} | {error, Problem}}].

import gleam/bit_array
import gleam/dict.{type Dict}
import gleam/dynamic.{type Dynamic}
import gleam/dynamic/decode
import gleam/erlang/process
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import tuya

pub type Plug {
  Plug(
    name: String,
    mac: String,
    host: Option(String),
    id: String,
    key: String,
    version: Option(tuya.Version),
  )
}

pub type Status {
  Status(on: Bool, usb: Option(Bool), energy: Option(Energy))
}

/// Watts and volts in tenths, as the plug gives them.
pub type Energy {
  Energy(deciwatts: Int, decivolts: Int, milliamps: Int)
}

pub type Outlet {
  Main
  Usb
}

pub type Problem {
  NoAddress
  NoUsb
  Unknown(String)
  Ambiguous(List(String))
  UnexpectedDps(String)
  NotAnswered(String)
  Device(tuya.Error)
}

/// A plug in the settings, its values as given.
pub type Configured {
  Configured(
    mac: String,
    name: Option(String),
    ip: Option(String),
    id: String,
    key: String,
    version: Option(String),
  )
}

/// track:name_match/2's answer.
pub type Match {
  Exact
  Part
  Words
  Nomatch
}

pub fn all() -> List(Plug) {
  list.map(configured(), fn(c) {
    let #(name, ip) = case tracked(c.mac) {
      Some(#(name, ip)) -> #(Some(name), ip)
      None -> #(None, None)
    }
    Plug(
      name: name |> option.or(c.name) |> option.unwrap(c.mac),
      mac: c.mac,
      host: option.or(ip, c.ip),
      id: c.id,
      key: c.key,
      version: option.then(c.version, tuya.parse_version),
    )
  })
}

pub fn names() -> List(String) {
  list.map(all(), fn(plug) { plug.name })
}

/// Each plug's name and whether it has USB ports, as tuya_sensor last read
/// them: one it hasn't read yet counts as having none.
pub fn usb_ports() -> List(#(String, Bool)) {
  let read = last_reading()
  list.map(names(), fn(name) {
    case list.key_find(read, name) {
      Ok(Ok(Status(usb: Some(_), ..))) -> #(name, True)
      _ -> #(name, False)
    }
  })
}

/// The plug a name typed in chat means: the best match (track:name_match/2)
/// if one plug has it.
pub fn find(query: String) -> Result(Plug, Problem) {
  pick(query, all())
}

pub fn pick(query: String, plugs: List(Plug)) -> Result(Plug, Problem) {
  let ranked =
    list.map(plugs, fn(plug) { #(name_match(query, [plug.name]), plug) })
  let best =
    list.find_map([Exact, Part, Words], fn(rank) {
      case list.filter(ranked, fn(r) { r.0 == rank }) {
        [] -> Error(Nil)
        found -> Ok(list.map(found, fn(r) { r.1 }))
      }
    })
  case best {
    Ok([plug]) -> Ok(plug)
    Ok(found) -> Error(Ambiguous(list.map(found, fn(plug) { plug.name })))
    Error(Nil) -> Error(Unknown(query))
  }
}

pub fn status(plug: Plug) -> Result(Status, Problem) {
  use device <- result.try(device(plug))
  tuya.query(device)
  |> result.map_error(Device)
  |> result.try(parse)
}

/// Every plug's status, read at once so one that's unplugged costs its
/// timeout once.
pub fn statuses() -> List(#(String, Result(Status, Problem))) {
  all()
  |> list.map(fn(plug) {
    let reply = process.new_subject()
    process.spawn(fn() {
      process.send(reply, within(fn() { status(plug) }, 8000))
    })
    #(plug.name, reply)
  })
  |> list.map(fn(waiting) {
    let #(name, reply) = waiting
    let result = case process.receive_forever(reply) {
      Ok(result) -> result
      Error(why) -> Error(NotAnswered(string.inspect(why)))
    }
    #(name, result)
  })
}

/// Switch the outlet or the USB ports, then read it back. USB is asked
/// about first, as only some plugs have it, and dp 2 may be something else
/// on the others.
pub fn set(plug: Plug, outlet: Outlet, on: Bool) -> Result(Status, Problem) {
  use device <- result.try(device(plug))
  use dp <- result.try(case outlet {
    Main -> Ok("1")
    Usb ->
      case status(plug) {
        Ok(Status(usb: Some(_), ..)) -> Ok("2")
        Ok(_) -> Error(NoUsb)
        Error(why) -> Error(why)
      }
  })
  use _ <- result.try(
    tuya.set(device, [#(dp, json.bool(on))]) |> result.map_error(Device),
  )
  status(plug)
}

fn device(plug: Plug) -> Result(tuya.Device, Problem) {
  case plug.host {
    None -> Error(NoAddress)
    Some(host) ->
      Ok(tuya.Device(
        host:,
        port: tuya.port,
        id: plug.id,
        key: bit_array.from_string(plug.key),
        version: plug.version,
      ))
  }
}

pub fn parse(dps: Dict(String, Dynamic)) -> Result(Status, Problem) {
  case point(dps, "1", decode.bool) {
    None -> Error(UnexpectedDps(string.inspect(dps)))
    Some(on) -> {
      let energy = case
        point(dps, "19", decode.int),
        point(dps, "20", decode.int)
      {
        Some(watts), Some(volts) ->
          Some(Energy(
            deciwatts: watts,
            decivolts: volts,
            milliamps: point(dps, "18", decode.int) |> option.unwrap(0),
          ))
        _, _ -> None
      }
      Ok(Status(on:, usb: point(dps, "2", decode.bool), energy:))
    }
  }
}

fn point(dps, dp, decoder) {
  dict.get(dps, dp)
  |> result.try(fn(v) { decode.run(v, decoder) |> result.replace_error(Nil) })
  |> option.from_result
}

@external(erlang, "tuya_plug_ffi", "configured")
fn configured() -> List(Configured)

/// Its /devices name and address, if the tracker knows it by name.
@external(erlang, "tuya_plug_ffi", "tracked")
fn tracked(mac: String) -> Option(#(String, Option(String)))

@external(erlang, "tuya_plug_ffi", "last_reading")
fn last_reading() -> List(#(String, Result(Status, Problem)))

@external(erlang, "track", "name_match")
fn name_match(query: String, names: List(String)) -> Match

/// inky_task:run/2: Ok, or Error(timeout | {crashed, _}).
@external(erlang, "inky_task", "run")
fn within(run: fn() -> a, timeout_ms: Int) -> Result(a, Dynamic)
