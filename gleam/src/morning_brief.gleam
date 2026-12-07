//// The morning brief's wording, and when it is due. morning gathers the
//// parts (weather, today's reminders, what inky sent while you were away)
//// and sends it.
////
//// Written in Gleam, compiled to src/gleam/morning_brief.erl. From Erlang:
//// is_request(Text); clock(<<"11:00">>) -> {ok, Seconds} | {error, nil};
//// due(timer | message, Now, SentToday, {window, From, At, Until}), times in
//// seconds since local midnight; wait(Now, At); brief({ok, Weather} |
//// {error, Why}, Reminders, Away), the last two lists of {<<"14:30">>, Text}.

import gleam/int
import gleam/list
import gleam/result
import gleam/string
import slash_command

/// The day's brief goes out at the first message from `from` on, or at
/// `at` if there has been none; not from `until`, when it would be stale.
pub type Window {
  Window(from: Int, at: Int, until: Int)
}

pub type Trigger {
  Timer
  Message
}

/// Away lines shown before "and N more".
const max_away = 10

/// "good morning", "morning!", "/morning", "Good morning inky".
pub fn is_request(text: String) -> Bool {
  case slash_command.parse(text, ["/morning"]) {
    Ok(slash_command.Bare) -> True
    Ok(slash_command.Args(_)) -> False
    Error(Nil) ->
      list.contains(
        ["good morning", "morning", "good morning inky", "morning inky", "gm"],
        words(text),
      )
  }
}

/// Lower case, punctuation dropped, single spaces.
fn words(text: String) -> String {
  text
  |> string.lowercase
  |> string.to_graphemes
  |> list.map(fn(g) {
    case string.contains("!?.,", g) {
      True -> " "
      False -> g
    }
  })
  |> string.concat
  |> string.split(" ")
  |> list.filter(fn(w) { w != "" })
  |> string.join(" ")
}

/// "11:00" -> seconds since midnight.
pub fn clock(text: String) -> Result(Int, Nil) {
  case string.split(string.trim(text), ":") {
    [h, m] -> {
      use h <- result.try(int.parse(h))
      use m <- result.try(int.parse(m))
      case h >= 0 && h < 24 && m >= 0 && m < 60 {
        True -> Ok(h * 3600 + m * 60)
        False -> Error(Nil)
      }
    }
    _ -> Error(Nil)
  }
}

pub fn due(
  trigger: Trigger,
  now: Int,
  sent_today: Bool,
  window: Window,
) -> Bool {
  let start = case trigger {
    Timer -> window.at
    Message -> window.from
  }
  !sent_today && now >= start && now < window.until
}

/// Seconds from `now` until `at` comes round, today or tomorrow.
pub fn wait(now: Int, at: Int) -> Int {
  case at > now {
    True -> at - now
    False -> at + 86_400 - now
  }
}

pub fn brief(
  weather: Result(String, String),
  reminders: List(#(String, String)),
  away: List(#(String, String)),
) -> String {
  let weather = case weather {
    Ok(text) -> text
    Error(why) -> "Weather: unavailable (" <> why <> ")."
  }
  let reminders = case reminders {
    [] -> "No reminders today."
    _ -> "Today's reminders:\n" <> lines(reminders)
  }
  let away = case away {
    [] -> "Nothing new while you were away."
    _ -> {
      let more = list.length(away) - max_away
      "While you were away:\n"
      <> lines(list.take(away, max_away))
      <> case more > 0 {
        True -> "\n  and " <> int.to_string(more) <> " more"
        False -> ""
      }
    }
  }
  ["Good morning!", weather, reminders, away] |> string.join("\n\n")
}

/// "  14:30 pick up the parcel", the first line of each.
fn lines(items: List(#(String, String))) -> String {
  items
  |> list.map(fn(item) { "  " <> item.0 <> " " <> first_line(item.1) })
  |> string.join("\n")
}

fn first_line(text: String) -> String {
  case string.split_once(string.trim(text), "\n") {
    Ok(#(first, _)) -> first
    Error(Nil) -> string.trim(text)
  }
}
