-module(telegram).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([get_updates/3, decode_updates/1, keyboard/1, send_message/5, edit_text/4, edit_keyboard/4, answer_callback/3, typing/2, send_photo/4, send_document/4, parts/1, html_escape/1]).
-export_type([failure/0, incoming/0, markup/0, profile/0, fetch_error/0]).
-moduledoc(~" Telegram's Bot API, as inky uses it: telega's typed API over OTP's
 httpc, one call each. Sending is inky_telegram's (its Erlang face, and
 the place that logs failures); receiving is telegram_poller's, through
 get_updates/3, with each update cut down to what inky handles
 (Incoming).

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
 {refused, Code, Description} or {failed, Reason}; an Incoming is
 {text, ChatId, Text, Username, ReplyTo}, {button, Id, Data, Username,
 Where} or other, ReplyTo and Where being {some, _} or none.").

-type failure() :: {refused, integer(), binary()} | {failed, binary()}.

-type incoming() :: {text, integer(), binary(), binary(), gleam@option:option(binary())} | {button, binary(), binary(), binary(), gleam@option:option({integer(), integer()})} | other.

-type markup() :: no_markup | {buttons, list(list({binary(), binary()}))} | force_reply.

-type profile() :: sends | polls.

-type fetch_error() :: timed_out | {unanswered, binary()}.

-spec failure(telega@error:telega_error()) -> failure().
failure(E) ->
    case E of
        {telegram_api_error, Error_code, Description, _} ->
            {refused, Error_code, Description};

        _ ->
            {failed, telega@error:to_string(E)}
    end.

-spec username(gleam@option:option(telega@model@types:user())) -> binary().
username(From) ->
    case From of
        {some, {user, _, _, _, _, {some, Name}, _, _, _, _, _, _, _, _, _, _, _, _, _}} ->
            Name;

        _ ->
            ~""
    end.

-spec incoming(telega@model@types:update()) -> incoming().
incoming(Update) ->
    case {erlang:element(3, Update), erlang:element(16, Update)} of
        {{some, {message, _, _, _, From, _, _, _, _, _, _, _, _, _, Chat, _, _, _, Reply_to_message, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, {some, Text}, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _}}, _} ->
            {text, erlang:element(2, Chat), Text, username(From), gleam@option:then(Reply_to_message, fun(M) ->
                erlang:element(35, M)
            end)};

        {_, {some, {callback_query, Id, From@1, Message, _, _, {some, Data}, _}}} ->
            {button, Id, Data, username({some, From@1}), case Message of
                {some, {message_maybe_inaccessible_message, M}} ->
                    {some, {erlang:element(2, erlang:element(15, M)), erlang:element(2, M)}};

                _ ->
                    none
            end};

        {_, _} ->
            other
    end.

-spec with_id(telega@model@types:update()) -> {integer(), incoming()}.
with_id(Update) ->
    {erlang:element(2, Update), incoming(Update)}.

-spec fetch_bits(gleam@http@request:request(bitstring()), profile(), integer()) -> {ok, gleam@http@response:response(bitstring())} | {error, telega@error:telega_error()}.
fetch_bits(Req, Profile, Timeout) ->
    Method = string:lowercase(gleam@http:method_to_string(erlang:element(2, Req))),
    Url = gleam@uri:to_string(gleam@http@request:to_uri(Req)),
    case telegram_ffi:fetch(Profile, Method, Url, erlang:element(3, Req), erlang:element(4, Req), Timeout) of
        {ok, {Status, Headers, Body}} ->
            {ok, {response, Status, Headers, Body}};

        {error, timed_out} ->
            {error, fetch_timeout_error};

        {error, {unanswered, Reason}} ->
            {error, {fetch_error, Reason}}
    end.

-spec fetch(gleam@http@request:request(binary()), profile(), integer()) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()}.
fetch(Req, Profile, Timeout) ->
    gleam@result:'try'(fetch_bits(gleam@http@request:map(Req, fun gleam_stdlib:identity/1), Profile, Timeout), fun(Got) ->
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
    client_on(Token, sends, 120000).

-spec client_on(binary(), profile(), integer()) -> telega@client:telegram_client().
client_on(Token, Profile, Timeout) ->
    Policy = telega@client:default_retry_policy(),
    _pipe = telega@client:new(Token, fun(_capture) ->
        fetch(_capture, Profile, Timeout)
    end),
    _pipe@1 = telega@client:set_fetch_bits_client(_pipe, fun(_capture) ->
        fetch_bits(_capture, Profile, Timeout)
    end),
    telega@client:set_retry_policy(_pipe@1, {retry_policy, 2, erlang:element(3, Policy), erlang:element(4, Policy), erlang:element(5, Policy), erlang:element(6, Policy), always, erlang:element(8, Policy)}).

-spec get_updates(binary(), integer(), integer()) -> {ok, list({integer(), incoming()})} | {error, failure()}.
-doc(~" The updates after `offset` (0 for whatever Telegram has waiting), each
 with its update id, waiting up to `timeout_s` for one to arrive. Only
 messages and button presses are asked for: Telegram keeps that list for
 the bot, so it holds from this call on.").
get_updates(Token, Offset, Timeout_s) ->
    Offset@1 = case Offset of
        0 ->
            none;

        _ ->
            {some, Offset}
    end,
    _pipe = telega@api:get_updates(client_on(Token, polls, (Timeout_s + 30) * 1000), {some, {get_updates_parameters, Offset@1, {some, 100}, {some, Timeout_s}, {some, [~"message", ~"callback_query"]}}}),
    _pipe@1 = gleam@result:map(_pipe, fun(_capture) ->
        gleam@list:map(_capture, fun with_id/1)
    end),
    gleam@result:map_error(_pipe@1, fun failure/1).

-spec decode_updates(binary()) -> {ok, list({integer(), incoming()})} | {error, failure()}.
-doc(~" A getUpdates answer's `result`, as JSON: what get_updates/3 makes of it.").
decode_updates(Body) ->
    _pipe = gleam@json:parse(Body, gleam@dynamic@decode:list(telega@model@decoder:lenient_update_decoder())),
    _pipe@1 = gleam@result:map(_pipe, fun(_capture) ->
        gleam@list:map(_capture, fun with_id/1)
    end),
    gleam@result:map_error(_pipe@1, fun(E) ->
        {failed, gleam@string:inspect(E)}
    end).

-spec message(integer(), binary()) -> telega@model@types:send_message_parameters().
-doc(~" A plain text message to chat_id; the rest set with record update syntax.").
message(Chat_id, Text) ->
    {send_message_parameters, none, {int, Chat_id}, none, Text, none, none, none, none, none, none, none, none, none, none, none, none}.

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

