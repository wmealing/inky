//// Telegram's Bot API, as inky uses it: telega's typed API over OTP's
//// httpc, one call each. Sending is inky_telegram's (its Erlang face, and
//// the place that logs failures); receiving is telegram_poller's, through
//// get_updates/3, with each update cut down to what inky handles
//// (Incoming).
////
//// Why not pe4kin: it sent over one pooled HTTP/2 connection (gun) with no
//// keepalive pings, which died after 20 minutes or so idle, and every send
//// then failed until the pool was rebuilt (Oct 22 to Nov 1 2026). httpc
//// opens HTTP/1.1 connections as it needs them, and gives up on a call
//// after `timeout_ms`. The HTTP itself is telegram_ffi.erl, not
//// telega_httpc: see why there.
////
//// A failed call is tried once more when it got no answer at all (the
//// connection, DNS, a timeout), as inky_telegram did with pe4kin; a 429 is
//// waited out and retried by telega itself. Telegram's own refusals are
//// returned at once: they would only fail again.
////
//// Written in Gleam, compiled to src/gleam/telegram.erl. From Erlang, the
//// token is a binary and the chat id an integer; Markup is no_markup,
//// {buttons, [[{Label, Data}]]} or force_reply; a Failure is
//// {refused, Code, Description} or {failed, Reason}; an Incoming is
//// {text, ChatId, Text, Username, ReplyTo}, {button, Id, Data, Username,
//// Where} or other, ReplyTo and Where being {some, _} or none.

import gleam/bit_array
import gleam/dynamic/decode
import gleam/http
import gleam/http/request.{type Request}
import gleam/http/response.{type Response, Response}
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import gleam/uri
import telega/api
import telega/client.{type TelegramClient}
import telega/error.{type TelegaError}
import telega/internal/multipart
import telega/model/decoder
import telega/model/types

/// Telegram's cap is 4096 characters a message (longer is refused outright,
/// "message is too long"); leave room for <pre> tags.
pub const part_max = 4000

/// A send that takes longer than this has failed. Long enough for a 50 MB
/// upload over the NUC's Wi-Fi.
const timeout_ms = 120_000

pub type Failure {
  /// Telegram answered, and said no.
  Refused(code: Int, description: String)
  /// No answer, or one that made no sense.
  Failed(reason: String)
}

/// What inky does something with; everything else Telegram sends (edits,
/// stickers, my_chat_member...) is Other.
pub type Incoming {
  /// A text message. Someone with no Telegram username has "", which
  /// validate:for/1 turns away like any stranger. `reply_to` is the text of
  /// the message this one replies to.
  Text(chat_id: Int, text: String, username: String, reply_to: Option(String))
  /// A press of one of our buttons: its id (to answer it), its data, who
  /// pressed it, and #(chat_id, message_id) of the message it was under
  /// (None if Telegram left that out, as it does for very old messages).
  Button(id: String, data: String, username: String, where: Option(#(Int, Int)))
  Other
}

/// The updates after `offset` (0 for whatever Telegram has waiting), each
/// with its update id, waiting up to `timeout_s` for one to arrive. Only
/// messages and button presses are asked for: Telegram keeps that list for
/// the bot, so it holds from this call on.
pub fn get_updates(
  token: String,
  offset: Int,
  timeout_s: Int,
) -> Result(List(#(Int, Incoming)), Failure) {
  let offset = case offset {
    0 -> None
    _ -> Some(offset)
  }
  api.get_updates(
    client_on(token, Polls, { timeout_s + 30 } * 1000),
    Some(types.GetUpdatesParameters(
      offset:,
      limit: Some(100),
      timeout: Some(timeout_s),
      allowed_updates: Some(["message", "callback_query"]),
    )),
  )
  |> result.map(list.map(_, with_id))
  |> result.map_error(failure)
}

/// A getUpdates answer's `result`, as JSON: what get_updates/3 makes of it.
pub fn decode_updates(body: String) -> Result(List(#(Int, Incoming)), Failure) {
  json.parse(body, decode.list(decoder.lenient_update_decoder()))
  |> result.map(list.map(_, with_id))
  |> result.map_error(fn(e) { Failed(string.inspect(e)) })
}

fn with_id(update: types.Update) -> #(Int, Incoming) {
  #(update.update_id, incoming(update))
}

fn incoming(update: types.Update) -> Incoming {
  case update.message, update.callback_query {
    Some(types.Message(chat:, text: Some(text), from:, reply_to_message:, ..)),
      _
    ->
      Text(
        chat_id: chat.id,
        text:,
        username: username(from),
        reply_to: option.then(reply_to_message, fn(m) { m.text }),
      )
    _, Some(types.CallbackQuery(id:, data: Some(data), from:, message:, ..)) ->
      Button(id:, data:, username: username(Some(from)), where: case message {
        Some(types.MessageMaybeInaccessibleMessage(m)) ->
          Some(#(m.chat.id, m.message_id))
        _ -> None
      })
    _, _ -> Other
  }
}

fn username(from: Option(types.User)) -> String {
  case from {
    Some(types.User(username: Some(name), ..)) -> name
    _ -> ""
  }
}

pub type Markup {
  NoMarkup
  Buttons(rows: List(List(#(String, String))))
  ForceReply
}

/// A message; its id comes back, to edit it later. `html` is Telegram's
/// HTML parse mode (send_pre's <pre>).
pub fn send_message(
  token: String,
  chat_id: Int,
  text: String,
  html: Bool,
  markup: Markup,
) -> Result(Int, Failure) {
  let parse_mode = case html {
    True -> Some("HTML")
    False -> None
  }
  let reply_markup = case markup {
    NoMarkup -> None
    Buttons(rows) ->
      Some(types.SendMessageReplyInlineKeyboardMarkupParameters(keyboard(rows)))
    ForceReply ->
      Some(
        types.SendMessageReplyForceReplyMarkupParameters(types.ForceReply(
          force_reply: True,
          input_field_placeholder: None,
          selective: None,
        )),
      )
  }
  api.send_message(
    client(token),
    types.SendMessageParameters(
      ..message(chat_id, text),
      parse_mode:,
      reply_markup:,
    ),
  )
  |> result.map(fn(sent) { sent.message_id })
  |> result.map_error(failure)
}

/// Telegram refuses an edit that changes nothing; that's success here.
pub fn edit_text(
  token: String,
  chat_id: Int,
  message_id: Int,
  text: String,
) -> Result(Nil, Failure) {
  api.edit_message_text(
    client(token),
    types.EditMessageTextParameters(
      business_connection_id: None,
      chat_id: Some(types.Int(chat_id)),
      message_id: Some(message_id),
      inline_message_id: None,
      text: Some(text),
      parse_mode: None,
      entities: None,
      link_preview_options: None,
      reply_markup: None,
      rich_message: None,
    ),
  )
  |> unchanged_is_fine
}

pub fn edit_keyboard(
  token: String,
  chat_id: Int,
  message_id: Int,
  rows: List(List(#(String, String))),
) -> Result(Nil, Failure) {
  api.edit_message_reply_markup(
    client(token),
    types.EditMessageReplyMarkupParameters(
      business_connection_id: None,
      chat_id: Some(types.Int(chat_id)),
      message_id: Some(message_id),
      inline_message_id: None,
      reply_markup: Some(keyboard(rows)),
    ),
  )
  |> unchanged_is_fine
}

/// The small notice over the chat after a button press; "" for none.
pub fn answer_callback(
  token: String,
  callback_query_id: String,
  text: String,
) -> Result(Nil, Failure) {
  let parameters = types.new_answer_callback_query_parameters(callback_query_id)
  let text = case text {
    "" -> None
    _ -> Some(text)
  }
  api.answer_callback_query(
    client(token),
    types.AnswerCallbackQueryParameters(..parameters, text:),
  )
  |> result.replace(Nil)
  |> result.map_error(failure)
}

/// "typing..." in the chat until the next message, or about 5 seconds.
pub fn typing(token: String, chat_id: Int) -> Result(Nil, Failure) {
  api.send_chat_action(
    client(token),
    types.SendChatActionParameters(
      chat_id: types.Int(chat_id),
      business_connection_id: None,
      message_thread_id: None,
      action: types.Typing,
    ),
  )
  |> result.replace(Nil)
  |> result.map_error(failure)
}

/// A PNG, with a caption under it (Telegram's cap: 1024 characters).
pub fn send_photo(
  token: String,
  chat_id: Int,
  png: BitArray,
  caption: String,
) -> Result(Nil, Failure) {
  api.send_photo_bytes(
    client(token),
    chat_id: int.to_string(chat_id),
    content: png,
    filename: "chart.png",
    content_type: "image/png",
    caption: Some(string.slice(caption, 0, 1024)),
    parse_mode: None,
  )
  |> result.replace(Nil)
  |> result.map_error(failure)
}

/// A file to download, called `filename`. telega uploads only photos by
/// their bytes, so this is its multipart call made directly.
pub fn send_document(
  token: String,
  chat_id: Int,
  filename: String,
  content: BitArray,
) -> Result(Nil, Failure) {
  let boundary = multipart.new_boundary()
  client.fetch_multipart(
    client: client(token),
    method: "sendDocument",
    content_type: multipart.content_type_header(boundary),
    body: multipart.encode(boundary, [
      multipart.FieldPart(name: "chat_id", value: int.to_string(chat_id)),
      multipart.FilePart(
        name: "document",
        filename:,
        content_type: "application/octet-stream",
        content:,
      ),
    ]),
  )
  |> result.map_error(failure)
  |> result.try(fn(response) { answered(response.body) })
}

/// Text split between lines so each part fits one message. A single line
/// longer than that is left whole for Telegram to refuse.
pub fn parts(text: String) -> List(String) {
  let #(done, current) =
    string.split(text, "\n")
    |> list.fold(#([], None), fn(acc, line) {
      case acc {
        #(done, None) -> #(done, Some(line))
        #(done, Some(current)) ->
          case string.byte_size(current) + string.byte_size(line) >= part_max {
            True -> #([current, ..done], Some(line))
            False -> #(done, Some(current <> "\n" <> line))
          }
      }
    })
  list.reverse([option.unwrap(current, ""), ..done])
}

/// For text inside Telegram's HTML parse mode.
pub fn html_escape(text: String) -> String {
  text
  |> string.replace("&", "&amp;")
  |> string.replace("<", "&lt;")
  |> string.replace(">", "&gt;")
}

/// One button row per list, each button a label and its callback data.
pub fn keyboard(
  rows: List(List(#(String, String))),
) -> types.InlineKeyboardMarkup {
  types.InlineKeyboardMarkup(
    inline_keyboard: list.map(rows, list.map(_, button)),
    force_reply: None,
  )
}

fn button(label_and_data: #(String, String)) -> types.InlineKeyboardButton {
  let #(text, data) = label_and_data
  types.InlineKeyboardButton(
    text:,
    icon_custom_emoji_id: None,
    style: None,
    callback_data: Some(data),
    url: None,
    login_url: None,
    pay: None,
    switch_inline_query: None,
    switch_inline_query_current_chat: None,
    switch_inline_query_chosen_chat: None,
    web_app: None,
    callback_game: None,
    copy_text: None,
    disabled: None,
  )
}

/// A plain text message to chat_id; the rest set with record update syntax.
fn message(chat_id: Int, text: String) -> types.SendMessageParameters {
  types.SendMessageParameters(
    business_connection_id: None,
    chat_id: types.Int(chat_id),
    message_thread_id: None,
    text:,
    parse_mode: None,
    entities: None,
    link_preview_options: None,
    disable_notification: None,
    protect_content: None,
    allow_paid_broadcast: None,
    message_effect_id: None,
    reply_parameters: None,
    reply_markup: None,
    ephemeral_message_parameters: None,
    direct_messages_topic_id: None,
    suggested_post_parameters: None,
  )
}

/// Built for each call: it's only a record, and nothing held between calls
/// can go stale (a hot reload would leave a kept client's functions dangling).
fn client(token: String) -> TelegramClient {
  client_on(token, Sends, timeout_ms)
}

/// Which of httpc's profiles a call goes through. The long poll has its
/// own: on one shared profile, a send could queue behind it on the same
/// kept connection for the poll's whole wait.
type Profile {
  Sends
  Polls
}

fn client_on(token: String, profile: Profile, timeout: Int) -> TelegramClient {
  let policy = client.default_retry_policy()
  client.new(token:, fetch_client: fetch(_, profile, timeout))
  |> client.set_fetch_bits_client(fetch_bits(_, profile, timeout))
  |> client.set_retry_policy(
    client.RetryPolicy(
      ..policy,
      max_attempts: 2,
      retry_on_transport_errors: client.Always,
    ),
  )
}

type FetchError {
  TimedOut
  Unanswered(String)
}

@external(erlang, "telegram_ffi", "fetch")
fn ffi_fetch(
  profile: Profile,
  method: String,
  url: String,
  headers: List(#(String, String)),
  body: BitArray,
  timeout_ms: Int,
) -> Result(#(Int, List(#(String, String)), BitArray), FetchError)

fn fetch_bits(
  req: Request(BitArray),
  profile: Profile,
  timeout: Int,
) -> Result(Response(BitArray), TelegaError) {
  let method = string.lowercase(http.method_to_string(req.method))
  let url = uri.to_string(request.to_uri(req))
  case ffi_fetch(profile, method, url, req.headers, req.body, timeout) {
    Ok(#(status, headers, body)) -> Ok(Response(status:, headers:, body:))
    Error(TimedOut) -> Error(error.FetchTimeoutError)
    Error(Unanswered(reason)) -> Error(error.FetchError(reason))
  }
}

fn fetch(
  req: Request(String),
  profile: Profile,
  timeout: Int,
) -> Result(Response(String), TelegaError) {
  use got <- result.try(fetch_bits(
    request.map(req, bit_array.from_string),
    profile,
    timeout,
  ))
  case bit_array.to_string(got.body) {
    Ok(body) -> Ok(response.set_body(got, body))
    Error(Nil) -> Error(error.FetchError("an answer that isn't UTF-8"))
  }
}

fn unchanged_is_fine(
  sent: Result(types.Message, TelegaError),
) -> Result(Nil, Failure) {
  case sent {
    Ok(_) -> Ok(Nil)
    Error(error.TelegramApiError(400, description, _)) ->
      case
        string.starts_with(description, "Bad Request: message is not modified")
      {
        True -> Ok(Nil)
        False -> Error(Refused(400, description))
      }
    Error(e) -> Error(failure(e))
  }
}

/// Telegram's answer to a call made without telega's decoding: `ok`, or an
/// error code and description.
fn answered(body: String) -> Result(Nil, Failure) {
  let decoder = {
    use ok <- decode.field("ok", decode.bool)
    case ok {
      True -> decode.success(Ok(Nil))
      False -> {
        use code <- decode.field("error_code", decode.int)
        use description <- decode.field("description", decode.string)
        decode.success(Error(Refused(code, description)))
      }
    }
  }
  json.parse(body, decoder)
  |> result.map_error(fn(e) { Failed(string.inspect(e)) })
  |> result.flatten
}

fn failure(e: TelegaError) -> Failure {
  case e {
    error.TelegramApiError(error_code:, description:, ..) ->
      Refused(error_code, description)
    _ -> Failed(error.to_string(e))
  }
}
