//// What a handler in inky:routes/0 answers, and the pieces the chat commands
//// parse their arguments with.
////
//// Written in Gleam, compiled to src/gleam/route.erl. An Answer is what
//// inky:route/3 takes from Erlang handlers too: {reply, Text},
//// {reply_pre, Text} (monospace), {reply_keyboard, Text, Rows} (buttons
//// under the message, rows of {Label, Data}) or pass.

import gleam/dynamic.{type Dynamic}
import gleam/int
import gleam/list
import splitter

pub type Answer {
  Reply(String)
  ReplyPre(String)
  ReplyKeyboard(text: String, rows: Dynamic)
  Pass
}

/// The words of a message or a command's arguments, split at any run of
/// spaces, tabs or line breaks.
pub fn words(text: String) -> List(String) {
  splitter.new([" ", "\t", "\r", "\n"])
  |> splitter.split_all(text)
  |> list.filter(fn(w) { w != "" })
}

/// A whole number from min to max.
pub fn int_between(text: String, min: Int, max: Int) -> Result(Int, Nil) {
  case int.parse(text) {
    Ok(n) if n >= min && n <= max -> Ok(n)
    _ -> Error(Nil)
  }
}
