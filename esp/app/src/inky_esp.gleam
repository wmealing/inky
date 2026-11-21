//// The inky ESP: an ESP32-C6 that scans Bluetooth LE where the NUC can't
//// hear, and runs probes for inky, over a TCP link to the NUC.
////
//// AtomVM calls start/0 at boot. It joins the Wi-Fi (restarting the chip if
//// that fails: nothing works without it), starts the radio (avm_ble.c; the
//// link still runs without it, scans then fail), and keeps a session with
//// inky up for good (esp_link), reconnecting with a backoff.
////
//// The Wi-Fi network, inky's address and the link token come from
//// esp_secrets, which esp/Makefile writes from esp/config/secrets.config at
//// build time (both gitignored).

import esp_link
import gleam/int
import gleam/io

const min_backoff_ms = 2000

const max_backoff_ms = 60_000

pub fn start() -> Nil {
  io.println("inky_esp " <> esp_link.version <> ": " <> name())
  case wifi(ssid(), psk(), name()) {
    Ok(ip) -> io.println("wifi: up as " <> ip)
    Error(why) -> {
      io.println("wifi: " <> why <> "; restarting")
      sleep(5000)
      restart()
    }
  }
  case ble_start() {
    Ok(Nil) -> io.println("ble: ready")
    Error(why) -> io.println("ble: " <> why <> "; no scanning")
  }
  stay_connected(min_backoff_ms)
}

fn stay_connected(backoff_ms: Int) -> Nil {
  case connect(inky_host(), inky_port()) {
    Ok(socket) -> {
      io.println("link: connected to " <> inky_host())
      esp_link.session(socket, token(), name())
      sleep(min_backoff_ms)
      stay_connected(min_backoff_ms)
    }
    Error(why) -> {
      io.println(
        "link: "
        <> why
        <> ", again in "
        <> int.to_string(backoff_ms / 1000)
        <> "s",
      )
      sleep(backoff_ms)
      stay_connected(int.min(backoff_ms * 2, max_backoff_ms))
    }
  }
}

@external(erlang, "inky_esp_ffi", "wifi")
fn wifi(ssid: String, psk: String, hostname: String) -> Result(String, String)

@external(erlang, "inky_esp_ffi", "ble_start")
fn ble_start() -> Result(Nil, String)

@external(erlang, "inky_esp_ffi", "connect")
fn connect(host: String, port: Int) -> Result(esp_link.Socket, String)

@external(erlang, "timer", "sleep")
fn sleep(ms: Int) -> Nil

@external(erlang, "esp", "restart")
fn restart() -> Nil

@external(erlang, "esp_secrets", "ssid")
fn ssid() -> String

@external(erlang, "esp_secrets", "psk")
fn psk() -> String

@external(erlang, "esp_secrets", "name")
fn name() -> String

@external(erlang, "esp_secrets", "inky_host")
fn inky_host() -> String

@external(erlang, "esp_secrets", "inky_port")
fn inky_port() -> Int

@external(erlang, "esp_secrets", "token")
fn token() -> String
