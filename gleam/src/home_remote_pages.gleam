//// /remote's pages and buttons: what home_remote draws, and what a press of
//// one of its buttons asks for. Only the pure part; home_remote does the
//// switching and the talking to Telegram.
////
//// Callback data, under Telegram's 64-byte cap:
////   r:p:home | tv | plugs | hub | laundry     show a page
////   r:pl:<N>:on | off | s        plug N: switch the outlet, or its status
////   r:pu:<N>:on | off            plug N's USB ports
////   r:h:up | down | mute | unmute | stop | s | say     the Nest Hub
////   r:l:<N>:pause                pause machine N at once
////   r:l:<N>:start | stop         ask first: a page with yes and cancel
////   r:ly:<N>:start | stop        the yes
//// Plugs and machines go by position (names can run long); home_remote
//// fetches the list again on the press.
////
//// Written in Gleam, compiled to src/gleam/home_remote_pages.erl. From
//// Erlang a page is [[{Label, Data}]] (both binaries), and parse/1 returns
//// {ok, Action} or {error, nil}, Action one of {show_page, Page} (home, tv,
//// plugs, hub or laundry), {plug_status, N}, {plug, N, On}, {usb, N, On},
//// {hub_key, Args} (Args for /hub, e.g. <<"volume up">>), hub_say,
//// {machine, N, Do} or {machine_ask, N, Do}, Do one of start, pause or stop.

import gleam/int
import gleam/list
import gleam/result
import gleam/string

pub type Page {
  Home
  Tv
  Plugs
  Hub
  Laundry
}

pub type MachineAction {
  Start
  Pause
  Stop
}

pub type Action {
  ShowPage(Page)
  PlugStatus(Int)
  Plug(Int, Bool)
  Usb(Int, Bool)
  HubKey(String)
  HubSay
  /// Do it now: pause, or the yes to a start or stop.
  Machine(Int, MachineAction)
  /// Start or stop pressed: ask first.
  MachineAsk(Int, MachineAction)
}

/// A button: its label and its callback data.
pub type Button =
  #(String, String)

/// Plugs and machines listed: two rows each, under Telegram's 100 buttons.
const max_listed = 15

/// "/remote" (or "/remotes"), in any case, maybe addressed to the bot by
/// name ("/remote@inky_bot") as Telegram does in groups. Nothing after it.
pub fn is_command(text: String) -> Bool {
  let text = string.lowercase(string.trim(text))
  case string.split_once(text, "@") {
    Ok(#(name, bot)) -> is_name(name) && bot != "" && !has_space(bot)
    Error(Nil) -> is_name(text)
  }
}

fn is_name(name: String) -> Bool {
  name == "/remote" || name == "/remotes"
}

fn has_space(text: String) -> Bool {
  list.any([" ", "\t", "\n", "\r"], string.contains(text, _))
}

pub fn parse(data: String) -> Result(Action, Nil) {
  case string.split(data, ":") {
    ["r", "p", page] -> page_named(page) |> result.map(ShowPage)
    ["r", "pl", n, "s"] -> index(n) |> result.map(PlugStatus)
    ["r", "pl", n, on] -> on_off(n, on, Plug)
    ["r", "pu", n, on] -> on_off(n, on, Usb)
    ["r", "h", key] -> hub_key(key)
    ["r", "l", n, "pause"] -> index(n) |> result.map(Machine(_, Pause))
    ["r", "l", n, do] -> start_stop(n, do, MachineAsk)
    ["r", "ly", n, do] -> start_stop(n, do, Machine)
    _ -> Error(Nil)
  }
}

fn page_named(name: String) -> Result(Page, Nil) {
  case name {
    "home" -> Ok(Home)
    "tv" -> Ok(Tv)
    "plugs" -> Ok(Plugs)
    "hub" -> Ok(Hub)
    "laundry" -> Ok(Laundry)
    _ -> Error(Nil)
  }
}

fn index(n: String) -> Result(Int, Nil) {
  case int.parse(n) {
    Ok(i) if i >= 0 -> Ok(i)
    _ -> Error(Nil)
  }
}

fn on_off(
  n: String,
  on: String,
  f: fn(Int, Bool) -> Action,
) -> Result(Action, Nil) {
  case on {
    "on" -> index(n) |> result.map(f(_, True))
    "off" -> index(n) |> result.map(f(_, False))
    _ -> Error(Nil)
  }
}

fn start_stop(
  n: String,
  do: String,
  f: fn(Int, MachineAction) -> Action,
) -> Result(Action, Nil) {
  case do {
    "start" -> index(n) |> result.map(f(_, Start))
    "stop" -> index(n) |> result.map(f(_, Stop))
    _ -> Error(Nil)
  }
}

fn hub_key(key: String) -> Result(Action, Nil) {
  case key {
    "up" -> Ok(HubKey("volume up"))
    "down" -> Ok(HubKey("volume down"))
    "mute" -> Ok(HubKey("mute"))
    "unmute" -> Ok(HubKey("unmute"))
    "stop" -> Ok(HubKey("stop"))
    "s" -> Ok(HubKey("status"))
    "say" -> Ok(HubSay)
    _ -> Error(Nil)
  }
}

//--------------------------------------------------------------------
// Pages
//--------------------------------------------------------------------

pub fn home() -> List(List(Button)) {
  [
    [#("📺 TV", "r:p:tv"), #("🔊 Nest Hub", "r:p:hub")],
    [#("🔌 Plugs", "r:p:plugs"), #("🧺 Laundry", "r:p:laundry")],
  ]
}

pub fn hub() -> List(List(Button)) {
  [
    [#("🔉 Vol −", "r:h:down"), #("🔇 Mute", "r:h:mute"), #("🔊 Vol +", "r:h:up")],
    [
      #("🔈 Unmute", "r:h:unmute"),
      #("⏹ Stop", "r:h:stop"),
      #("ℹ️ Status", "r:h:s"),
    ],
    [#("🗣 Say…", "r:h:say")],
    back(),
  ]
}

/// A row per plug: its name (pressed, its status), on, off; then a row for
/// its USB ports (only some plugs have them: the others say so).
pub fn plugs(names: List(String)) -> List(List(Button)) {
  listed(names, fn(i, name) {
    [
      [
        #(name, data("r:pl:", i, "s")),
        #("On", data("r:pl:", i, "on")),
        #("Off", data("r:pl:", i, "off")),
      ],
      [
        #("USB on", data("r:pu:", i, "on")),
        #("USB off", data("r:pu:", i, "off")),
      ],
    ]
  })
}

/// A row per machine: its name, then start, pause, stop.
pub fn laundry(labels: List(String)) -> List(List(Button)) {
  listed(labels, fn(i, label) {
    [
      [#(label, "r:p:laundry")],
      [
        #("▶️ Start", data("r:l:", i, "start")),
        #("⏸ Pause", data("r:l:", i, "pause")),
        #("⏹ Stop", data("r:l:", i, "stop")),
      ],
    ]
  })
}

/// Starting or stopping a machine from afar: yes or cancel.
pub fn confirm(i: Int, do: MachineAction, label: String) -> List(List(Button)) {
  let word = action_name(do)
  [
    [#("Yes, " <> word <> " " <> label, data("r:ly:", i, word))],
    [#("Cancel", "r:p:laundry")],
  ]
}

/// What samsung_controller calls the action.
pub fn action_name(do: MachineAction) -> String {
  case do {
    Start -> "start"
    Pause -> "pause"
    Stop -> "stop"
  }
}

fn listed(
  items: List(String),
  rows: fn(Int, String) -> List(List(Button)),
) -> List(List(Button)) {
  items
  |> list.take(max_listed)
  |> list.index_map(fn(item, i) { rows(i, item) })
  |> list.flatten
  |> list.append([back()])
}

fn back() -> List(Button) {
  [#("« All remotes", "r:p:home")]
}

fn data(prefix: String, i: Int, suffix: String) -> String {
  prefix <> int.to_string(i) <> ":" <> suffix
}
