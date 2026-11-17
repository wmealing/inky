//// /stats: the NUC (host_sensor's reading), inky's processes and their
//// crashes (what /crashes reports, without the picture), as one monospace
//// message. Only the wording; stats_command gathers the parts.
////
//// Written in Gleam, compiled to src/gleam/stats_report.erl. From Erlang,
//// report/3 takes the host text as {ok, Text} or {error, Why},
//// crash_command:status() rows ({Name, State, Note}, State one of up, down,
//// failing or busy) and crash_chart's caption.

import gleam/int
import gleam/list
import gleam/string

pub type ProcessState {
  Up
  Down
  Failing
  Busy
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
