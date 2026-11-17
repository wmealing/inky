//// /stats: the NUC (host_sensor's reading), inky's processes and their
//// crashes (what /crashes reports, without the picture), as one monospace
//// message. Only the wording; stats_command gathers the parts.
////
//// Written in Gleam, compiled to src/gleam/stats_report.erl. From Erlang,
//// is_command/1 takes the message, and report/3 takes the host text as
//// {ok, Text} or {error, Why}, crash_command:status() rows ({Name, State,
//// Note}, State one of up, down, failing or busy) and crash_chart's caption.

import gleam/int
import gleam/list
import gleam/string

pub type ProcessState {
  Up
  Down
  Failing
  Busy
}

/// "/stats" (or "/stat"), in any case, maybe addressed to the bot by name
/// ("/stats@inky_bot"). Nothing after it.
pub fn is_command(text: String) -> Bool {
  let text = string.lowercase(string.trim(text))
  case string.split_once(text, "@") {
    Ok(#(name, bot)) -> is_name(name) && bot != "" && !has_space(bot)
    Error(Nil) -> is_name(text)
  }
}

fn is_name(name: String) -> Bool {
  name == "/stats" || name == "/stat"
}

fn has_space(text: String) -> Bool {
  list.any([" ", "\t", "\n", "\r"], string.contains(text, _))
}

pub fn report(
  host: Result(String, String),
  processes: List(#(String, ProcessState, String)),
  crashes: String,
) -> String {
  let host = case host {
    Ok(text) -> text
    Error(why) -> "unavailable (" <> why <> ")"
  }
  [
    section("host", host),
    section("processes", processes_line(processes)),
    section("crashes", crashes),
  ]
  |> string.join("\n\n")
}

fn section(title: String, body: String) -> String {
  title <> "\n" <> body
}

/// "26 up", or "25 up; not: track_bt (fail 3)".
fn processes_line(processes: List(#(String, ProcessState, String))) -> String {
  let #(up, other) = list.partition(processes, fn(p) { p.1 == Up })
  let up = int.to_string(list.length(up)) <> " up"
  case other {
    [] -> up
    _ ->
      up
      <> "; not: "
      <> string.join(
        list.map(other, fn(p) { p.0 <> " (" <> note(p.1, p.2) <> ")" }),
        ", ",
      )
  }
}

fn note(state: ProcessState, note: String) -> String {
  case note, state {
    "", Down -> "down"
    "", Failing -> "failing"
    "", Busy -> "busy"
    "", Up -> "up"
    note, _ -> note
  }
}
