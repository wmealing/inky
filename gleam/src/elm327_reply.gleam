//// What an ELM327 says back to an OBD request, read into #{Header => Payload}:
//// one entry per ECU that answered (7E8 the engine, 7EA the hybrid
//// system...), CAN frames reassembled (ISO 15765-2 single, first and
//// consecutive frames) and the padding dropped. Headers on (ATH1) so replies
//// can be told apart, 11-bit (7E8) or 29-bit (18DAF110). elm327 does the
//// talking; this only reads, and obd decodes what it hands back.
////
//// Written in Gleam, compiled to src/gleam/elm327_reply.erl. From Erlang,
//// parse/1 returns {ok, #{Header => Payload}} or {error, Why}, Why one of
//// no_data, unable_to_connect, can_error, bus_error, buffer_full, stopped,
//// unknown_command or {unparsed, Line}.

import gleam/bit_array
import gleam/bool
import gleam/dict.{type Dict}
import gleam/int
import gleam/list
import gleam/result
import gleam/string

pub type ReplyError {
  UnknownCommand
  NoData
  UnableToConnect
  CanError
  BusError
  BufferFull
  Stopped
  Unparsed(String)
}

/// A message being put together: its length, as its first frame gave it,
/// and the data so far.
type Message {
  Message(length: Int, data: BitArray)
}

/// Anywhere in a line, these mean the request failed.
const errors = [
  #("NO DATA", NoData),
  #("UNABLE TO CONNECT", UnableToConnect),
  #("CAN ERROR", CanError),
  #("BUS ERROR", BusError),
  #("BUFFER FULL", BufferFull),
  #("STOPPED", Stopped),
]

/// Lines that say the ELM is busy, not what the car said.
const progress = ["SEARCHING...", "BUS INIT...", "OK"]

pub fn parse(reply: String) -> Result(Dict(String, BitArray), ReplyError) {
  // "\r\n" is one grapheme, which splitting on "\r" or "\n" alone won't break.
  let lines =
    string.replace(reply, "\r\n", "\n")
    |> string.split("\r")
    |> list.flat_map(string.split(_, "\n"))
    |> list.filter(fn(line) {
      line != "" && !list.contains(progress, string.trim(line))
    })
  case list.find_map(lines, reply_error) {
    Ok(error) -> Error(error)
    Error(Nil) -> frames(lines, dict.new())
  }
}

fn reply_error(line: String) -> Result(ReplyError, Nil) {
  case string.trim(line) {
    "?" -> Ok(UnknownCommand)
    text ->
      list.find_map(errors, fn(e) {
        case string.contains(text, e.0) {
          True -> Ok(e.1)
          False -> Error(Nil)
        }
      })
  }
}

/// Each line is a header and a CAN frame. An odd number of hex digits means
/// an 11-bit header (three digits), even a 29-bit one (eight).
fn frames(
  lines: List(String),
  acc: Dict(String, Message),
) -> Result(Dict(String, BitArray), ReplyError) {
  case lines {
    [] ->
      Ok(
        dict.map_values(acc, fn(_, m) {
          bit_array.slice(m.data, 0, int.min(m.length, bit_array.byte_size(m.data)))
          |> result.unwrap(m.data)
        }),
      )
    [line, ..rest] ->
      case header_and_frame(line) {
        Ok(#(header, frame)) -> frames(rest, add_frame(acc, header, frame))
        Error(Nil) -> Error(Unparsed(line))
      }
  }
}

/// Split by bytes, not graphemes: the header is the first 3 or 8 bytes.
fn header_and_frame(line: String) -> Result(#(String, BitArray), Nil) {
  let hex = line |> string.trim |> string.replace(" ", "") |> bit_array.from_string
  let size = bit_array.byte_size(hex)
  let header_size = case size % 2 {
    1 -> 3
    _ -> 8
  }
  use <- bool.guard(size <= header_size, Error(Nil))
  use header <- result.try(
    bit_array.slice(hex, 0, header_size) |> result.try(bit_array.to_string),
  )
  use digits <- result.try(
    bit_array.slice(hex, header_size, size - header_size)
    |> result.try(bit_array.to_string),
  )
  use frame <- result.map(bit_array.base16_decode(digits))
  #(header, frame)
}

/// The frame's top four bits say which kind: 0 single (a 4-bit length), 1
/// first (a 12-bit length), 2 consecutive (a sequence number), appended to
/// that header's first frame. Anything else, or a consecutive frame with no
/// first, is ignored.
fn add_frame(
  acc: Dict(String, Message),
  header: String,
  frame: BitArray,
) -> Dict(String, Message) {
  case frame {
    <<0:size(4), length:size(4), data:bytes>> ->
      dict.insert(acc, header, Message(length, data))
    <<1:size(4), length:size(12), data:bytes>> ->
      dict.insert(acc, header, Message(length, data))
    <<2:size(4), _sequence:size(4), data:bytes>> ->
      case dict.get(acc, header) {
        Ok(m) ->
          dict.insert(
            acc,
            header,
            Message(m.length, bit_array.append(m.data, data)),
          )
        Error(Nil) -> acc
      }
    _ -> acc
  }
}
