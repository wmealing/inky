//// File names in the bot's replies, and requests for a file. Only the words
//// are looked at here; file_send checks which are real files it may send.
////
//// candidates(Text): the words that look like a path ("learning.md",
//// "src/core/inky.erl", "`~/inky-work/todo.md`,"), punctuation and quotes
//// around them dropped, first mention only, in order. "1/2", "3.5" and URLs
//// aren't.
////
//// request(Text): the path in "send me learning.md", "can you download
//// notes/plan.txt?", "get me the file todo.md please", "/get learning.md".
//// Only one word after the verb, so "send me the weather" isn't one.
////
//// Written in Gleam, compiled to src/gleam/file_mentions.erl. From Erlang,
//// candidates(Text) -> [binary()], request(Text) -> {ok, Path} | {error, nil}.

import gleam/list
import gleam/string
import slash_command

pub fn candidates(text: String) -> List(String) {
  text
  |> words
  |> list.map(strip)
  |> list.filter(looks_like_file)
  |> list.unique
}

pub fn request(text: String) -> Result(String, Nil) {
  case slash_command.parse(text, ["/get"]) {
    Ok(slash_command.Args(path)) -> one_path(words(path))
    Ok(slash_command.Bare) -> Error(Nil)
    Error(Nil) -> spoken(text)
  }
}

/// "please send me the file x.md please?" -> "x.md".
fn spoken(text: String) -> Result(String, Nil) {
  let ws =
    words(trim_end(string.trim(text), "?!."))
    |> drop_words([["please"], ["can", "you"], ["could", "you"]])
  case ws {
    [verb, ..rest] ->
      case
        list.contains(
          ["send", "download", "get", "give"],
          string.lowercase(verb),
        )
      {
        True ->
          rest
          |> drop_words([["me"]])
          |> drop_words([["the", "file"], ["the"], ["file"]])
          |> list.reverse
          |> drop_words([["please"]])
          |> list.reverse
          |> one_path
        False -> Error(Nil)
      }
    [] -> Error(Nil)
  }
}

fn one_path(ws: List(String)) -> Result(String, Nil) {
  case list.map(ws, strip) {
    [path] ->
      case looks_like_file(path) {
        True -> Ok(path)
        False -> Error(Nil)
      }
    _ -> Error(Nil)
  }
}

/// Ws without the first of Prefixes it starts with (in any case).
fn drop_words(ws: List(String), prefixes: List(List(String))) -> List(String) {
  case prefixes {
    [] -> ws
    [p, ..others] -> {
      let n = list.length(p)
      case list.map(list.take(ws, n), string.lowercase) == p {
        True -> list.drop(ws, n)
        False -> drop_words(ws, others)
      }
    }
  }
}

fn words(text: String) -> List(String) {
  text
  |> string.replace("\r", " ")
  |> string.replace("\n", " ")
  |> string.replace("\t", " ")
  |> string.split(" ")
  |> list.filter(fn(w) { w != "" })
}

/// Quotes, brackets and sentence punctuation around a word.
fn strip(word: String) -> String {
  word
  |> trim_start("`'\"([<*_")
  |> trim_end("`'\")]>*_,;:!?.")
}

fn trim_start(s: String, chars: String) -> String {
  case string.pop_grapheme(s) {
    Ok(#(g, rest)) ->
      case string.contains(chars, g) {
        True -> trim_start(rest, chars)
        False -> s
      }
    Error(Nil) -> s
  }
}

fn trim_end(s: String, chars: String) -> String {
  string.reverse(trim_start(string.reverse(s), chars))
}

/// A path with a slash and a letter in its last part, or a name with an
/// extension that has a letter; never a URL.
fn looks_like_file(word: String) -> Bool {
  let has_letter = fn(s) {
    string.to_graphemes(s)
    |> list.any(fn(g) { string.lowercase(g) != string.uppercase(g) })
  }
  let base = case string.split(word, "/") |> list.last {
    Ok(b) -> b
    Error(Nil) -> word
  }
  let extension = case string.split(base, ".") {
    [_] -> False
    parts ->
      case list.last(parts) {
        Ok(ext) ->
          string.length(ext) >= 1 && string.length(ext) <= 6 && has_letter(ext)
        Error(Nil) -> False
      }
  }
  let url = string.contains(word, "://") || string.starts_with(word, "www.")
  !url
  && has_letter(word)
  && base != ""
  && { string.contains(word, "/") && has_letter(base) || extension }
}
