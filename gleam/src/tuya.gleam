//// A Tuya device's local protocol (TCP 6668), which Arlec Grid Connect gear
//// and most cheap Wi-Fi plugs and bulbs speak underneath. Talks to one device
//// by its id and local key, both from Tuya's cloud (sys.config.example says
//// how): the key can't be had from the network.
////
//// Three versions, each framed and encrypted differently:
////   3.3  55AA frames, CRC32, AES-128-ECB under the local key;
////   3.4  55AA frames, HMAC-SHA256, AES-128-ECB under a session key agreed
////        first (nonces swapped under the local key);
////   3.5  6699 frames, AES-128-GCM under a session key agreed the same way.
//// A device answers only its own version and drops anything else, so with no
//// version given each is tried, newest first, and the one that worked is
//// remembered (persistent_term) for next time.
////
//// A device's state is its data points (dps), a map from number ("20") to
//// value. query/1 reads them, set/2 writes some. One connection per request:
//// connect, agree a key, ask, close. The devices take few connections at
//// once, so requests to one host wait their turn.
////
//// Written in Gleam, compiled to src/gleam/tuya.erl; the crypto and the
//// socket are tuya_ffi.erl. From Erlang a device is
//// {device, Host, Port, Id, Key, Version}, Version {some, v33 | v34 | v35}
//// or none; query/1 and set/2 return {ok, #{Dp => Value}} or {error, Why}.

import gleam/bit_array
import gleam/dict.{type Dict}
import gleam/dynamic.{type Dynamic}
import gleam/dynamic/decode
import gleam/int
import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result

pub type Version {
  V33
  V34
  V35
}

pub type Device {
  Device(
    host: String,
    port: Int,
    id: String,
    key: BitArray,
    version: Option(Version),
  )
}

pub type Error {
  Connect(String)
  TimedOut
  Socket(String)
  Busy
  BadKeyLength
  NoVersionAnswered
  WrongKey
  BadHandshake
  BadChecksum
  ShortFrame
  BadFrame
  BadCipher
}

/// A frame from the device, checked and decrypted, the return code and
/// version header taken off.
pub type Frame {
  Frame(seq: Int, cmd: Int, retcode: Int, payload: BitArray)
}

type Request {
  Query
  Set(List(#(String, Json)))
}

pub type Socket

pub const port = 6668

const connect_timeout = 3000

const reply_timeout = 3000

const versions = [V35, V34, V33]

const control = 7

const heart_beat = 9

const dp_query = 10

const control_new = 13

const dp_query_new = 16

const updatedps = 18

const neg_start = 3

const neg_resp = 4

const neg_finish = 5

const lan_ext_stream = 64

/// Sent without the version header ("3.x" and 12 zero bytes).
const no_header = [
  dp_query,
  dp_query_new,
  updatedps,
  heart_beat,
  neg_start,
  neg_resp,
  neg_finish,
  lan_ext_stream,
]

/// A version as configured ("3.5").
pub fn parse_version(text: String) -> Option(Version) {
  case text {
    "3.3" -> Some(V33)
    "3.4" -> Some(V34)
    "3.5" -> Some(V35)
    _ -> None
  }
}

pub fn query(device: Device) -> Result(Dict(String, Dynamic), Error) {
  request(device, Query)
}

/// What the device reported back, often just what changed, and an empty
/// map if it only acknowledged.
pub fn set(
  device: Device,
  dps: List(#(String, Json)),
) -> Result(Dict(String, Dynamic), Error) {
  request(device, Set(dps))
}

fn request(
  device: Device,
  what: Request,
) -> Result(Dict(String, Dynamic), Error) {
  case bit_array.byte_size(device.key) {
    16 ->
      exclusive(device.host, fn() { by_version(device, what) })
      |> result.unwrap(Error(Busy))
    _ -> Error(BadKeyLength)
  }
}

fn by_version(device: Device, what: Request) {
  case device.version {
    Some(v) -> exchange(device, v, what)
    None -> {
      let known = remembered(device.host, device.id)
      let order = case known {
        None -> versions
        Some(v) -> [v, ..list.filter(versions, fn(other) { other != v })]
      }
      try_versions(device, what, order, known)
    }
  }
}

fn try_versions(device: Device, what, order: List(Version), known) {
  case order {
    [] -> Error(NoVersionAnswered)
    [v, ..rest] ->
      case exchange(device, v, what) {
        Ok(dps) -> {
          case known == Some(v) {
            True -> Nil
            False -> remember(device.host, device.id, v)
          }
          Ok(dps)
        }
        Error(Connect(_) as e) -> Error(e)
        Error(_) -> try_versions(device, what, rest, known)
      }
  }
}

fn exchange(device: Device, v: Version, what: Request) {
  use socket <- result.try(connect(device.host, device.port, connect_timeout))
  let answer = {
    use #(key, seq) <- result.try(session(socket, v, device.key))
    ask(socket, v, device.id, key, seq, what)
  }
  close(socket)
  answer
}

/// The key to use from here, and the next sequence number.
fn session(
  socket: Socket,
  v: Version,
  key: BitArray,
) -> Result(#(BitArray, Int), Error) {
  case v {
    V33 -> Ok(#(key, 1))
    _ -> {
      let local = random_bytes(16)
      use _ <- result.try(send(socket, encode(v, key, 1, neg_start, local)))
      use raw <- result.try(recv_frame(socket, deadline()))
      use frame <- result.try(decode(v, key, raw))
      case frame.cmd == neg_resp {
        True -> agree(socket, v, key, local, frame.payload)
        False -> Error(BadHandshake)
      }
    }
  }
}

/// The reply is the device's nonce and an HMAC of ours, proving it has the
/// key; ours of its nonce finishes the swap.
fn agree(socket, v, key, local, payload) {
  case bit_array.slice(payload, bit_array.byte_size(payload) - 48, 48) {
    Ok(<<remote:bytes-size(16), mac:bytes-size(32)>>) ->
      case hmac(key, local) == mac {
        True -> {
          let finish = encode(v, key, 2, neg_finish, hmac(key, remote))
          use _ <- result.try(send(socket, finish))
          Ok(#(session_key(v, key, local, remote), 3))
        }
        False -> Error(WrongKey)
      }
    _ -> Error(BadHandshake)
  }
}

/// 3.4: the nonces XORed, encrypted under the local key. 3.5: the same
/// under GCM, the local nonce's first 12 bytes the IV.
pub fn session_key(
  v: Version,
  key: BitArray,
  local: BitArray,
  remote: BitArray,
) -> BitArray {
  let mixed = exor(local, remote)
  case v, local {
    V35, <<iv:bytes-size(12), _:bytes>> -> gcm_encrypt(key, iv, mixed, <<>>).0
    _, _ -> aes_ecb(key, mixed, True)
  }
}

fn ask(socket, v, id, key, seq, what) {
  let #(cmd, payload) = message(v, id, what, unix_seconds())
  use _ <- result.try(send(socket, encode(v, key, seq, cmd, payload)))
  await(socket, v, key, seq, deadline(), False)
}

fn message(
  v: Version,
  id: String,
  what: Request,
  now: Int,
) -> #(Int, BitArray) {
  let t = json.string(int.to_string(now))
  let #(cmd, body) = case v, what {
    V33, Query -> #(
      dp_query,
      json.object([
        #("gwId", json.string(id)),
        #("devId", json.string(id)),
        #("uid", json.string(id)),
        #("t", t),
      ]),
    )
    V33, Set(dps) -> #(
      control,
      json.object([
        #("devId", json.string(id)),
        #("uid", json.string(id)),
        #("t", t),
        #("dps", json.object(dps)),
      ]),
    )
    _, Query -> #(dp_query_new, json.object([]))
    _, Set(dps) -> #(
      control_new,
      json.object([
        #("protocol", json.int(5)),
        #("t", json.int(now)),
        #("data", json.object([#("dps", json.object(dps))])),
      ]),
    )
  }
  #(cmd, bit_array.from_string(json.to_string(body)))
}

/// Read until a frame carries dps. The device may first acknowledge with an
/// empty frame, or send a heartbeat; an acknowledgement and then silence is
/// still success, with nothing to report.
fn await(socket, v, key, seq, deadline, acked) {
  case recv_frame(socket, deadline) {
    Ok(raw) -> {
      use frame <- result.try(decode(v, key, raw))
      case dps(frame.payload) {
        Ok(dps) -> Ok(dps)
        Error(Nil) ->
          await(socket, v, key, seq, deadline, acked || frame.seq == seq)
      }
    }
    Error(TimedOut) if acked -> Ok(dict.new())
    Error(e) -> Error(e)
  }
}

pub fn dps(payload: BitArray) -> Result(Dict(String, Dynamic), Nil) {
  let points = decode.dict(decode.string, decode.dynamic)
  let decoder =
    decode.one_of(decode.at(["dps"], points), [
      decode.at(["data", "dps"], points),
    ])
  json.parse_bits(payload, decoder) |> result.replace_error(Nil)
}

// Frames (pure) -------------------------------------------------------------

/// A frame from us to the device.
pub fn encode(
  v: Version,
  key: BitArray,
  seq: Int,
  cmd: Int,
  payload: BitArray,
) -> BitArray {
  case v {
    V33 -> {
      let encrypted = ecb_encrypt(key, payload)
      let body = case list.contains(no_header, cmd) {
        True -> encrypted
        False -> bit_array.append(version_header(v), encrypted)
      }
      let len = bit_array.byte_size(body) + 8
      let signed = <<0x55AA:32, seq:32, cmd:32, len:32, body:bits>>
      let crc = crc32(signed)
      <<signed:bits, crc:32, 0xAA55:32>>
    }
    V34 -> {
      let encrypted = ecb_encrypt(key, with_header(v, cmd, payload))
      let len = bit_array.byte_size(encrypted) + 36
      let signed = <<0x55AA:32, seq:32, cmd:32, len:32, encrypted:bits>>
      <<signed:bits, hmac(key, signed):bits, 0xAA55:32>>
    }
    V35 -> {
      let plain = with_header(v, cmd, payload)
      let iv = random_bytes(12)
      let len = bit_array.byte_size(plain) + 28
      let aad = <<0:16, seq:32, cmd:32, len:32>>
      let #(cipher, tag) = gcm_encrypt(key, iv, plain, aad)
      <<0x6699:32, aad:bits, iv:bits, cipher:bits, tag:bits, 0x9966:32>>
    }
  }
}

/// A frame from the device: checked, decrypted, the return code and version
/// header taken off.
pub fn decode(
  v: Version,
  key: BitArray,
  raw: BitArray,
) -> Result(Frame, Error) {
  case v, raw {
    V35, <<0x6699:32, aad:bytes-size(14), rest:bytes>> ->
      decode_6699(key, aad, rest)
    V35, _ -> Error(BadFrame)
    _, <<0x55AA:32, seq:32, cmd:32, len:32, rest:bytes>> ->
      case bit_array.byte_size(rest) == len {
        True -> decode_55aa(v, key, raw, seq, cmd, len)
        False -> Error(BadFrame)
      }
    _, _ -> Error(BadFrame)
  }
}

fn decode_55aa(v, key, raw, seq, cmd, len) {
  let end = case v {
    V33 -> 8
    _ -> 36
  }
  case len >= end {
    False -> Error(ShortFrame)
    True -> {
      let signed_len = 16 + len - end
      let assert Ok(signed) = bit_array.slice(raw, 0, signed_len)
      let assert Ok(check) = bit_array.slice(raw, signed_len, end - 4)
      let assert Ok(body) = bit_array.slice(signed, 16, signed_len - 16)
      case checks(v, key, signed, check) {
        False -> Error(BadChecksum)
        True -> {
          let #(retcode, data) = retcode(body)
          case plain_55aa(v, key, data) {
            Ok(payload) -> Ok(Frame(seq:, cmd:, retcode:, payload:))
            Error(Nil) -> Error(BadCipher)
          }
        }
      }
    }
  }
}

fn decode_6699(key, aad, rest) {
  let assert <<_:16, seq:32, cmd:32, len:32>> = aad
  let cipher_len = len - 28
  case len >= 28 && bit_array.byte_size(rest) == len + 4 {
    False -> Error(ShortFrame)
    True -> {
      let assert Ok(iv) = bit_array.slice(rest, 0, 12)
      let assert Ok(cipher) = bit_array.slice(rest, 12, cipher_len)
      let assert Ok(tag) = bit_array.slice(rest, 12 + cipher_len, 16)
      case gcm_decrypt(key, iv, cipher, aad, tag) {
        Error(Nil) -> Error(BadChecksum)
        Ok(plain) -> {
          let #(retcode, data) = retcode(plain)
          Ok(Frame(seq:, cmd:, retcode:, payload: strip_header(V35, data)))
        }
      }
    }
  }
}

fn checks(v, key, signed, check) {
  case v, check {
    V33, <<crc:32>> -> crc32(signed) == crc
    V33, _ -> False
    _, _ -> hmac(key, signed) == check
  }
}

/// Replies start with a return code, which is small; anything else there is
/// the payload itself ("3.3..." or ciphertext).
fn retcode(body: BitArray) -> #(Int, BitArray) {
  case body {
    <<code:32, rest:bytes>> ->
      case int.bitwise_and(code, 0xFFFFFF00) {
        0 -> #(code, rest)
        _ -> #(0, body)
      }
    _ -> #(0, body)
  }
}

/// 3.3 puts its version header outside the ciphertext, 3.4 inside.
fn plain_55aa(v, key, data) {
  case v {
    V33 -> ecb_decrypt(key, strip_header(v, data))
    _ -> ecb_decrypt(key, data) |> result.map(strip_header(v, _))
  }
}

fn version_text(v: Version) -> BitArray {
  case v {
    V33 -> <<"3.3">>
    V34 -> <<"3.4">>
    V35 -> <<"3.5">>
  }
}

fn version_header(v: Version) -> BitArray {
  <<version_text(v):bits, 0:96>>
}

fn with_header(v, cmd, payload) {
  case list.contains(no_header, cmd) {
    True -> payload
    False -> bit_array.append(version_header(v), payload)
  }
}

fn strip_header(v: Version, data: BitArray) -> BitArray {
  case data {
    <<prefix:bytes-size(3), _:bytes-size(12), rest:bytes>> ->
      case prefix == version_text(v) {
        True -> rest
        False -> data
      }
    _ -> data
  }
}

fn ecb_encrypt(key, data) {
  let n = 16 - bit_array.byte_size(data) % 16
  let padding = bit_array.concat(list.repeat(<<n>>, n))
  aes_ecb(key, bit_array.append(data, padding), True)
}

fn ecb_decrypt(key, data) -> Result(BitArray, Nil) {
  let size = bit_array.byte_size(data)
  case size, size % 16 {
    0, _ -> Ok(<<>>)
    _, 0 -> {
      let plain = aes_ecb(key, data, False)
      case bit_array.slice(plain, size - 1, 1) {
        Ok(<<n>>) if n >= 1 && n <= 16 -> bit_array.slice(plain, 0, size - n)
        _ -> Error(Nil)
      }
    }
    _, _ -> Error(Nil)
  }
}

// Socket --------------------------------------------------------------------

fn recv_frame(socket, deadline) -> Result(BitArray, Error) {
  use prefix <- result.try(recv(socket, 4, deadline))
  case prefix {
    <<0x55AA:32>> -> {
      use head <- result.try(recv(socket, 12, deadline))
      case head {
        <<_:64, len:32>> if len <= 65_536 ->
          rest(socket, <<prefix:bits, head:bits>>, len, deadline)
        _ -> Error(BadFrame)
      }
    }
    <<0x6699:32>> -> {
      use head <- result.try(recv(socket, 14, deadline))
      case head {
        <<_:80, len:32>> if len <= 65_536 ->
          rest(socket, <<prefix:bits, head:bits>>, len + 4, deadline)
        _ -> Error(BadFrame)
      }
    }
    _ -> Error(BadFrame)
  }
}

fn rest(socket, head, n, deadline) {
  use body <- result.map(recv(socket, n, deadline))
  bit_array.append(head, body)
}

fn recv(socket, n, deadline) {
  recv_within(socket, n, int.max(0, deadline - monotonic_ms()))
}

fn deadline() {
  monotonic_ms() + reply_timeout
}

@external(erlang, "tuya_ffi", "connect")
fn connect(host: String, port: Int, timeout_ms: Int) -> Result(Socket, Error)

@external(erlang, "tuya_ffi", "send")
fn send(socket: Socket, data: BitArray) -> Result(Nil, Error)

@external(erlang, "tuya_ffi", "recv")
fn recv_within(
  socket: Socket,
  n: Int,
  timeout_ms: Int,
) -> Result(BitArray, Error)

@external(erlang, "tuya_ffi", "close")
fn close(socket: Socket) -> Nil

@external(erlang, "tuya_ffi", "exclusive")
fn exclusive(host: String, run: fn() -> a) -> Result(a, Nil)

@external(erlang, "tuya_ffi", "remembered")
fn remembered(host: String, id: String) -> Option(Version)

@external(erlang, "tuya_ffi", "remember")
fn remember(host: String, id: String, version: Version) -> Nil

@external(erlang, "tuya_ffi", "aes_ecb")
fn aes_ecb(key: BitArray, data: BitArray, encrypt: Bool) -> BitArray

@external(erlang, "tuya_ffi", "gcm_encrypt")
fn gcm_encrypt(
  key: BitArray,
  iv: BitArray,
  plain: BitArray,
  aad: BitArray,
) -> #(BitArray, BitArray)

@external(erlang, "tuya_ffi", "gcm_decrypt")
fn gcm_decrypt(
  key: BitArray,
  iv: BitArray,
  cipher: BitArray,
  aad: BitArray,
  tag: BitArray,
) -> Result(BitArray, Nil)

@external(erlang, "tuya_ffi", "hmac")
fn hmac(key: BitArray, data: BitArray) -> BitArray

@external(erlang, "erlang", "crc32")
fn crc32(data: BitArray) -> Int

@external(erlang, "crypto", "strong_rand_bytes")
fn random_bytes(n: Int) -> BitArray

@external(erlang, "crypto", "exor")
fn exor(a: BitArray, b: BitArray) -> BitArray

@external(erlang, "tuya_ffi", "monotonic_ms")
fn monotonic_ms() -> Int

@external(erlang, "tuya_ffi", "unix_seconds")
fn unix_seconds() -> Int
