//// Is a message one of our slash commands, and what follows it? "/tv",
//// "/tv volume 20", "/TV@inky_bot volume 20" (Telegram adds the bot's name
//// in groups) are all /tv; "/tvx" and "/tv@" aren't. The name is matched in
//// any case, the arguments are kept as they were (newlines and all).
////
//// Written in Gleam, compiled to src/gleam/slash_command.erl. From Erlang,
//// parse(Text, Names), Names lower case (<<"/plug">>, <<"/plugs">>), returns
//// {ok, bare} (the command alone), {ok, {args, Args}} or {error, nil}.

import gleam/list
import gleam/string
import splitter

pub type Command {
  Bare
  Args(String)
}

pub fn parse(text: String, names: List(String)) -> Result(Command, Nil) {
  let #(head, _, rest) =
    splitter.new(spaces) |> splitter.split(string.trim(text))
  let name = case string.split_once(head, "@") {
    Ok(#(_, "")) -> Error(Nil)
    Ok(#(name, _bot)) -> Ok(name)
    Error(Nil) -> Ok(head)
  }
  case name {
    Ok(name) ->
      case list.contains(names, string.lowercase(name)) {
        True ->
          case string.trim_start(rest) {
            "" -> Ok(Bare)
            args -> Ok(Args(args))
          }
        False -> Error(Nil)
      }
    Error(Nil) -> Error(Nil)
  }
}

/// What a regex's \s is.
const spaces = [" ", "\t", "\n", "\r", "\u{000B}", "\u{000C}"]
