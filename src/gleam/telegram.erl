-module(telegram).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([keyboard/1, send_message/5, edit_text/4, edit_keyboard/4, answer_callback/3, typing/2, send_photo/4, send_document/4, parts/1, html_escape/1]).
-export_type([failure/0, markup/0, fetch_error/0]).
-moduledoc(~" Telegram's Bot API, as inky_telegram uses it: telega's typed API over
 OTP's httpc, one call each. inky_telegram is the Erlang
 face of this, and the place that logs failures.

 Why not pe4kin: it sent over one pooled HTTP/2 connection (gun) with no
 keepalive pings, which died after 20 minutes or so idle, and every send
 then failed until the pool was rebuilt (Oct 22 to Nov 1 2026). httpc
 opens HTTP/1.1 connections as it needs them, and gives up on a call
 after `timeout_ms`. The HTTP itself is telegram_ffi.erl, not
 telega_httpc: see why there.

 A failed call is tried once more when it got no answer at all (the
 connection, DNS, a timeout), as inky_telegram did with pe4kin; a 429 is
 waited out and retried by telega itself. Telegram's own refusals are
 returned at once: they would only fail again.

 Written in Gleam, compiled to src/gleam/telegram.erl. From Erlang, the
 token is a binary and the chat id an integer; Markup is no_markup,
 {buttons, [[{Label, Data}]]} or force_reply; a Failure is
 {refused, Code, Description} or {failed, Reason}.").

-type failure() :: {refused, integer(), binary()} | {failed, binary()}.

-type markup() :: no_markup | {buttons, list(list({binary(), binary()}))} | force_reply.

-type fetch_error() :: timeout | {other, binary()}.

-spec failure(telega@error:telega_error()) -> failure().
failure(E) ->
    case E of
        {telegram_api_error, Error_code, Description, _} ->
            {refused, Error_code, Description};

        _ ->
            {failed, telega@error:to_string(E)}
    end.

-spec message(integer(), binary()) -> telega@model@types:send_message_parameters().
-doc(~" A plain text message to chat_id; the rest set with record update syntax.").
message(Chat_id, Text) ->
    {send_message_parameters, none, {int, Chat_id}, none, Text, none, none, none, none, none, none, none, none, none, none, none, none}.

-spec fetch_bits(gleam@http@request:request(bitstring())) -> {ok, gleam@http@response:response(bitstring())} | {error, telega@error:telega_error()}.
fetch_bits(Req) ->
    Method = string:lowercase(gleam@http:method_to_string(erlang:element(2, Req))),
    Url = gleam@uri:to_string(gleam@http@request:to_uri(Req)),
    case telegram_ffi:fetch(Method, Url, erlang:element(3, Req), erlang:element(4, Req), 120000) of
        {ok, {Status, Headers, Body}} ->
            {ok, {response, Status, Headers, Body}};

        {error, timeout} ->
            {error, fetch_timeout_error};

        {error, {other, Reason}} ->
            {error, {fetch_error, Reason}}
    end.

-spec fetch(gleam@http@request:request(binary())) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()}.
fetch(Req) ->
    gleam@result:'try'(fetch_bits(gleam@http@request:map(Req, fun gleam_stdlib:identity/1)), fun(Got) ->
        case gleam@bit_array:to_string(erlang:element(4, Got)) of
            {ok, Body} ->
                {ok, gleam@http@response:set_body(Got, Body)};

            {error, nil} ->
                {error, {fetch_error, ~"an answer that isn't UTF-8"}}
        end
    end).

-spec client(binary()) -> telega@client:telegram_client().
-doc(~" Built for each call: it's only a record, and nothing held between calls
 can go stale (a hot reload would leave a kept client's functions dangling).").
client(Token) ->
    Policy = telega@client:default_retry_policy(),
    _pipe = telega@client:new(Token, fun fetch/1),
    _pipe@1 = telega@client:set_fetch_bits_client(_pipe, fun fetch_bits/1),
    telega@client:set_retry_policy(_pipe@1, {retry_policy, 2, erlang:element(3, Policy), erlang:element(4, Policy), erlang:element(5, Policy), erlang:element(6, Policy), always, erlang:element(8, Policy)}).

-spec button({binary(), binary()}) -> telega@model@types:inline_keyboard_button().
button(Label_and_data) ->
    {Text, Data} = Label_and_data,
    {inline_keyboard_button, Text, none, none, none, {some, Data}, none, none, none, none, none, none, none, none, none}.

-spec keyboard(list(list({binary(), binary()}))) -> telega@model@types:inline_keyboard_markup().
-doc(~" One button row per list, each button a label and its callback data.").
keyboard(Rows) ->
    {inline_keyboard_markup, gleam@list:map(Rows, fun(_capture) ->
        gleam@list:map(_capture, fun button/1)
    end), none}.

-spec send_message(binary(), integer(), binary(), boolean(), markup()) -> {ok, integer()} | {error, failure()}.
-doc(~" A message; its id comes back, to edit it later. `html` is Telegram's
 HTML parse mode (send_pre's <pre>).").
send_message(Token, Chat_id, Text, Html, Markup) ->
    Parse_mode = case Html of
        true ->
            {some, ~"HTML"};

        false ->
            none
    end,
    Reply_markup = case Markup of
        no_markup ->
            none;

        {buttons, Rows} ->
            {some, {send_message_reply_inline_keyboard_markup_parameters, keyboard(Rows)}};

        force_reply ->
            {some, {send_message_reply_force_reply_markup_parameters, {force_reply, true, none, none}}}
    end,
    _pipe = telega@api:send_message(client(Token), begin
        _record = message(Chat_id, Text),
        {send_message_parameters, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), Parse_mode, erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record), erlang:element(12, _record), erlang:element(13, _record), Reply_markup, erlang:element(15, _record), erlang:element(16, _record), erlang:element(17, _record)}
    end),
    _pipe@1 = gleam@result:map(_pipe, fun(Sent) ->
        erlang:element(2, Sent)
    end),
    gleam@result:map_error(_pipe@1, fun failure/1).

-spec unchanged_is_fine({ok, telega@model@types:message()} | {error, telega@error:telega_error()}) -> {ok, nil} | {error, failure()}.
unchanged_is_fine(Sent) ->
    case Sent of
        {ok, _} ->
            {ok, nil};

        {error, {telegram_api_error, 400, Description, _}} ->
            case gleam_stdlib:string_starts_with(Description, ~"Bad Request: message is not modified") of
                true ->
                    {ok, nil};

                false ->
                    {error, {refused, 400, Description}}
            end;

        {error, E} ->
            {error, failure(E)}
    end.

-spec edit_text(binary(), integer(), integer(), binary()) -> {ok, nil} | {error, failure()}.
-doc(~" Telegram refuses an edit that changes nothing; that's success here.").
edit_text(Token, Chat_id, Message_id, Text) ->
    _pipe = telega@api:edit_message_text(client(Token), {edit_message_text_parameters, none, {some, {int, Chat_id}}, {some, Message_id}, none, {some, Text}, none, none, none, none, none}),
    unchanged_is_fine(_pipe).

-spec edit_keyboard(binary(), integer(), integer(), list(list({binary(), binary()}))) -> {ok, nil} | {error, failure()}.
edit_keyboard(Token, Chat_id, Message_id, Rows) ->
    _pipe = telega@api:edit_message_reply_markup(client(Token), {edit_message_reply_markup_parameters, none, {some, {int, Chat_id}}, {some, Message_id}, none, {some, keyboard(Rows)}}),
    unchanged_is_fine(_pipe).

-spec answer_callback(binary(), binary(), binary()) -> {ok, nil} | {error, failure()}.
-doc(~" The small notice over the chat after a button press; \"\" for none.").
answer_callback(Token, Callback_query_id, Text) ->
    Parameters = telega@model@types:new_answer_callback_query_parameters(Callback_query_id),
    Text@1 = case Text of
        ~"" ->
            none;

        _ ->
            {some, Text}
    end,
    _pipe = telega@api:answer_callback_query(client(Token), {answer_callback_query_parameters, erlang:element(2, Parameters), Text@1, erlang:element(4, Parameters), erlang:element(5, Parameters), erlang:element(6, Parameters)}),
    _pipe@1 = gleam@result:replace(_pipe, nil),
    gleam@result:map_error(_pipe@1, fun failure/1).

-spec typing(binary(), integer()) -> {ok, nil} | {error, failure()}.
-doc(~" \"typing...\" in the chat until the next message, or about 5 seconds.").
typing(Token, Chat_id) ->
    _pipe = telega@api:send_chat_action(client(Token), {send_chat_action_parameters, {int, Chat_id}, none, none, typing}),
    _pipe@1 = gleam@result:replace(_pipe, nil),
    gleam@result:map_error(_pipe@1, fun failure/1).

-spec send_photo(binary(), integer(), bitstring(), binary()) -> {ok, nil} | {error, failure()}.
-doc(~" A PNG, with a caption under it (Telegram's cap: 1024 characters).").
send_photo(Token, Chat_id, Png, Caption) ->
    _pipe = telega@api:send_photo_bytes(client(Token), erlang:integer_to_binary(Chat_id), Png, ~"chart.png", ~"image/png", {some, gleam@string:slice(Caption, 0, 1024)}, none),
    _pipe@1 = gleam@result:replace(_pipe, nil),
    gleam@result:map_error(_pipe@1, fun failure/1).

-spec answered(binary()) -> {ok, nil} | {error, failure()}.
-doc(~" Telegram's answer to a call made without telega's decoding: `ok`, or an
 error code and description.").
answered(Body) ->
    Decoder = begin
        gleam@dynamic@decode:field(~"ok", {decoder, fun gleam@dynamic@decode:decode_bool/1}, fun(Ok) ->
            case Ok of
                true ->
                    gleam@dynamic@decode:success({ok, nil});

                false ->
                    gleam@dynamic@decode:field(~"error_code", {decoder, fun gleam@dynamic@decode:decode_int/1}, fun(Code) ->
                        gleam@dynamic@decode:field(~"description", {decoder, fun gleam@dynamic@decode:decode_string/1}, fun(Description) ->
                            gleam@dynamic@decode:success({error, {refused, Code, Description}})
                        end)
                    end)
            end
        end)
    end,
    _pipe = gleam@json:parse(Body, Decoder),
    _pipe@1 = gleam@result:map_error(_pipe, fun(E) ->
        {failed, gleam@string:inspect(E)}
    end),
    gleam@result:flatten(_pipe@1).

-spec send_document(binary(), integer(), binary(), bitstring()) -> {ok, nil} | {error, failure()}.
-doc(~" A file to download, called `filename`. telega uploads only photos by
 their bytes, so this is its multipart call made directly.").
send_document(Token, Chat_id, Filename, Content) ->
    Boundary = telega@internal@multipart:new_boundary(),
    _pipe = telega@client:fetch_multipart(client(Token), ~"sendDocument", telega@internal@multipart:content_type_header(Boundary), telega@internal@multipart:encode(Boundary, [{field_part, ~"chat_id", erlang:integer_to_binary(Chat_id)}, {file_part, ~"document", Filename, ~"application/octet-stream", Content}])),
    _pipe@1 = gleam@result:map_error(_pipe, fun failure/1),
    gleam@result:'try'(_pipe@1, fun(Response) ->
        answered(erlang:element(4, Response))
    end).

-spec parts(binary()) -> list(binary()).
-doc(~" Text split between lines so each part fits one message. A single line
 longer than that is left whole for Telegram to refuse.").
parts(Text) ->
    {Done, Current} = begin
        _pipe = gleam@string:split(Text, ~"\n"),
        gleam@list:fold(_pipe, {[], none}, fun(Acc, Line) ->
            case Acc of
                {Done@1, none} ->
                    {Done@1, {some, Line}};

                {Done@2, {some, Current@1}} ->
                    case (erlang:byte_size(Current@1) + erlang:byte_size(Line)) >= 4000 of
                        true ->
                            {[Current@1 | Done@2], {some, Line}};

                        false ->
                            {Done@2, {some, <<<<Current@1/binary, "\n"/utf8>>/binary, Line/binary>>}}
                    end
            end
        end)
    end,
    lists:reverse([gleam@option:unwrap(Current, ~"") | Done]).

-spec html_escape(binary()) -> binary().
-doc(~" For text inside Telegram's HTML parse mode.").
html_escape(Text) ->
    _pipe = Text,
    _pipe@1 = gleam@string:replace(_pipe, ~"&", ~"&amp;"),
    _pipe@2 = gleam@string:replace(_pipe@1, ~"<", ~"&lt;"),
    gleam@string:replace(_pipe@2, ~">", ~"&gt;").

