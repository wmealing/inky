//// OBD-II service 01 (current data), 03 (stored fault codes) and 07 (pending
//// ones): building requests and decoding what elm327_reply:parse/1 hands back.
//// Pure; car does the talking.
////
//// The PIDs read, by number:
////   01 MIL (check-engine light) and fault count   04 engine load
////   05 coolant      0C rpm      0D speed      1F time since start
////   21 km with the MIL on       2F fuel      31 km since codes were cleared
////   42 12V system ("module") voltage          46 outside temperature
////   5B hybrid battery charge   A6 odometer
//// Not every car has every one: supported/2 reads which it has, from the
//// bitmaps at 00, 20, 40, ... each of whose last bit says the next exists.
////
//// Written in Gleam, compiled to src/gleam/obd.erl by scripts/gleam-gen.sh.
//// From Erlang a parsed reply is a map of ECU header to bytes, a Reading is
//// a tagged tuple ({rpm, 1726}, {mil, true}), and value/2's miss is
//// {error, nil}.

import gleam/bit_array
import gleam/dict.{type Dict}
import gleam/float
import gleam/int
import gleam/list
import gleam/pair
import gleam/string

/// elm327_reply:parse/1's result: each ECU's reply, by its CAN header.
pub type Parsed =
  Dict(String, BitArray)

pub type Reading {
  Mil(Bool)
  DtcCount(Int)
  Load(Int)
  Coolant(Int)
  Rpm(Int)
  Speed(Int)
  Runtime(Int)
  MilDistance(Int)
  Fuel(Int)
  ClearedDistance(Int)
  ModuleVoltage(Float)
  Ambient(Int)
  HybridBattery(Int)
  Odometer(Int)
}

const engine = "7E8"

pub fn wanted() -> List(Int) {
  [
    0x01, 0x04, 0x05, 0x0C, 0x0D, 0x1F, 0x21, 0x2F, 0x31, 0x42, 0x46, 0x5B,
    0xA6,
  ]
}

/// "010C".
pub fn request(pid: Int) -> String {
  "01" <> bit_array.base16_encode(<<pid>>)
}

/// The PIDs from a support bitmap reply (to 01 Base), and whether the next
/// bitmap (Base + 32) exists. Any ECU's answer counts.
pub fn supported(parsed: Parsed, base: Int) -> #(List(Int), Bool) {
  let set =
    dict.values(parsed)
    |> list.flat_map(fn(reply) {
      case reply {
        <<0x41, b, bitmap:bits-size(32)>> if b == base ->
          set_bits(bitmap, base + 1)
        _ -> []
      }
    })
    |> list.unique
    |> list.sort(int.compare)
  #(list.filter(set, fn(p) { p != base + 32 }), list.contains(set, base + 32))
}

/// The PID each set bit stands for, the first bit being Pid.
fn set_bits(bits: BitArray, pid: Int) -> List(Int) {
  case bits {
    <<1:1, rest:bits>> -> [pid, ..set_bits(rest, pid + 1)]
    <<0:1, rest:bits>> -> set_bits(rest, pid + 1)
    _ -> []
  }
}

/// A PID's data bytes, from the engine's reply if it gave one, else from
/// whichever ECU did.
pub fn value(parsed: Parsed, pid: Int) -> Result(BitArray, Nil) {
  let others =
    dict.delete(parsed, engine)
    |> dict.to_list
    |> list.sort(fn(a, b) { string.compare(a.0, b.0) })
    |> list.map(pair.second)
  let replies = case dict.get(parsed, engine) {
    Ok(reply) -> [reply, ..others]
    Error(Nil) -> others
  }
  list.find_map(replies, fn(reply) {
    case reply {
      <<0x41, p, data:bytes>> if p == pid -> Ok(data)
      _ -> Error(Nil)
    }
  })
}

pub fn decode(pid: Int, data: BitArray) -> List(Reading) {
  case pid, data {
    0x01, <<a, _, _, _>> -> [
      Mil(int.bitwise_and(a, 128) != 0),
      DtcCount(int.bitwise_and(a, 127)),
    ]
    0x04, <<a>> -> [Load(percent(a))]
    0x05, <<a>> -> [Coolant(a - 40)]
    0x0C, <<n:16>> -> [Rpm(n / 4)]
    0x0D, <<a>> -> [Speed(a)]
    0x1F, <<n:16>> -> [Runtime(n)]
    0x21, <<n:16>> -> [MilDistance(n)]
    0x2F, <<a>> -> [Fuel(percent(a))]
    0x31, <<n:16>> -> [ClearedDistance(n)]
    0x42, <<n:16>> -> [ModuleVoltage(int.to_float(n) /. 1000.0)]
    0x46, <<a>> -> [Ambient(a - 40)]
    0x5B, <<a>> -> [HybridBattery(percent(a))]
    0xA6, <<n:32>> -> [Odometer(n / 10)]
    _, _ -> []
  }
}

/// A byte as 0-100.
fn percent(a: Int) -> Int {
  float.round(int.to_float(a * 100) /. 255.0)
}

/// Two bytes to "P0420": the top two bits the system (Powertrain, Chassis,
/// Body, network/U), then four hex digits. Anything but two bytes crashes,
/// as the Erlang version's function_clause did.
pub fn dtc(code: BitArray) -> String {
  let assert <<sys:2, d1:2, d2:4, d3:4, d4:4>> = code
  let system = case sys {
    0 -> "P"
    1 -> "C"
    2 -> "B"
    _ -> "U"
  }
  system
  <> int.to_base16(d1)
  <> int.to_base16(d2)
  <> int.to_base16(d3)
  <> int.to_base16(d4)
}

/// The fault codes in a reply to service 03 or 07, from every ECU, sorted.
pub fn dtcs(parsed: Parsed, service: Int) -> List(String) {
  let reply = 0x40 + service
  dict.values(parsed)
  |> list.flat_map(fn(r) {
    case r {
      <<code, _count, codes:bytes>> if code == reply -> codes_in(codes)
      _ -> []
    }
  })
  |> list.unique
  |> list.sort(string.compare)
}

/// Each two-byte code, skipping the 0000 padding.
fn codes_in(codes: BitArray) -> List(String) {
  case codes {
    <<0, 0, rest:bytes>> -> codes_in(rest)
    <<c:bytes-size(2), rest:bytes>> -> [dtc(c), ..codes_in(rest)]
    _ -> []
  }
}
