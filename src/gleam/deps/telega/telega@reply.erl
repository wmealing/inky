-module(telega@reply).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([with_text/2, with_long_text/2, with_markup/3, with_formatted/2, with_html/2, with_markdown/2, with_markdown_v2/2, with_formatted_markup/3, with_dice/2, with_photo/3, with_photo_bytes/5, edit_text/2, edit_text_formatted/3, forward/2, ephemeral_parameters/1, with_ephemeral/3, with_ephemeral_text/2, with_ephemeral_markup/3, answer_callback_query/2, with_file_link/2, with_poll/3, with_invoice/6, with_sticker/2, with_media_group/2, with_paid_media/3, text/2, with_entities/2, quote/2, remove_keyboard/2, edit_callback_message/2, edit_callback_markup/3, answer_toast/2, answer_alert/2, answer_quietly/1, callback_answered/1, answer_callback_once/1, stream_text/3, stream_into/4]).
-export_type([stream/0]).
-moduledoc(~" `reply` provides a convenient way to send messages to the active chat.
 It uses the `Context` object to access the chat ID and other necessary information.

 ## Ephemeral messages (Bot API 10.3)

 In a group chat a message can be addressed to a single user — nobody else
 sees it. `with_ephemeral_text` and `with_ephemeral_markup` aim at the user
 of the current update, wiring `callback_query_id` in when that update is a
 callback query, so the message appears under the pressed button:

 ```gleam
 let assert Ok(_) = reply.with_ephemeral_text(ctx, \"Booked — only you see this\")
 ```

 `with_ephemeral` takes explicit parameters instead, built with
 `ephemeral_parameters` or `types.new_ephemeral_message_parameters`:

 ```gleam
 reply.with_ephemeral(
   ctx:,
   text: \"Shown in place of the original message\",
   parameters: types.EphemeralMessageParameters(
     ..reply.ephemeral_parameters(ctx),
     replace_callback_query_message: Some(True),
   ),
 )
 ```

 Every `send*` parameter record carries the same optional
 `ephemeral_message_parameters` field, so photos, videos, stickers and the
 rest can be ephemeral too:

 ```gleam
 api.send_photo(
   client,
   parameters: types.SendPhotoParameters(
     ..parameters,
     ephemeral_message_parameters: Some(reply.ephemeral_parameters(ctx)),
   ),
 )
 ```

 The sent `Message` carries an `ephemeral_message_id`; pass it to
 `api.edit_ephemeral_message_*` / `api.delete_ephemeral_message` to change or
 remove the message later. Under `handle_bot_with_reply` the first eligible
 send of an update is answered through the webhook response itself and comes
 back as a stub `Message` without that id — wrap such a call in
 `webhook_reply.without_claim` when you need the real one.").

-type stream() :: {stream, gleam@option:option(integer()), binary(), integer(), integer()}.

-spec base_message_parameters(telega@context:context(any(), any(), any()), binary()) -> telega@model@types:send_message_parameters().
-doc(~" The `sendMessage` parameters every text send starts from: this chat — in
 the topic, business connection or direct-messages topic the update came
 from — and the client's default parse mode, nothing else set.").
base_message_parameters(Ctx, Text) ->
    {send_message_parameters, telega@update:business_connection_id(erlang:element(3, Ctx)), {int, erlang:element(3, erlang:element(3, Ctx))}, telega@update:message_thread_id(erlang:element(3, Ctx)), Text, telega@client:default_parse_mode_string(erlang:element(5, erlang:element(4, Ctx))), none, none, none, none, none, none, none, none, none, telega@update:direct_messages_topic_id(erlang:element(3, Ctx)), none}.

-spec with_text(telega@context:context(any(), any(), any()), binary()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send text messages.

 Uses the client's default parse mode if one is configured
 via `client.set_default_parse_mode`.

 **Official reference:** https://core.telegram.org/bots/api#sendmessage").
with_text(Ctx, Text) ->
    telega@api:send_message(erlang:element(5, erlang:element(4, Ctx)), base_message_parameters(Ctx, Text)).

-spec utf16_units(integer()) -> integer().
-doc(~" A codepoint beyond the Basic Multilingual Plane (an emoji, most of them)
 is a surrogate pair in UTF-16.").
utf16_units(Codepoint) ->
    case gleam_stdlib:identity(Codepoint) > 65535 of
        true ->
            2;

        false ->
            1
    end.

-spec cut_point(list(integer()), integer(), integer(), integer(), gleam@option:option(integer()), gleam@option:option(integer())) -> gleam@option:option({integer(), integer()}).
-doc(~" Where to cut `codepoints`: the index to cut at and how many codepoints
 (the separator) to drop there. `None` when they fit.").
cut_point(Codepoints, Limit, Index, Units, Newline, Space) ->
    case Codepoints of
        [] ->
            none;

        [Codepoint | Rest] ->
            Units@1 = Units + utf16_units(Codepoint),
            case Units@1 > Limit of
                true ->
                    {some, case {Newline, Space} of
                        {{some, At}, _} ->
                            {At, 1};

                        {none, {some, At@1}} ->
                            {At@1, 1};

                        {none, none} ->
                            {gleam@int:max(Index, 1), 0}
                    end};

                false ->
                    {Newline@1, Space@1} = case {gleam_stdlib:identity(Codepoint), Index > 0} of
                        {10, true} ->
                            {{some, Index}, Space};

                        {32, true} ->
                            {Newline, {some, Index}};

                        {_, _} ->
                            {Newline, Space}
                    end,
                    cut_point(Rest, Limit, Index + 1, Units@1, Newline@1, Space@1)
            end
    end.

-spec split_to_fit(binary(), integer()) -> {binary(), gleam@option:option(binary())}.
-doc(~" `text` cut so the head fits `limit` UTF-16 units: at the last line break
 before the limit, failing that the last space, failing that right at it.
 The separator itself is dropped. `None` when the whole text fits.").
split_to_fit(Text, Limit) ->
    Codepoints = gleam@string:to_utf_codepoints(Text),
    case cut_point(Codepoints, Limit, 0, 0, none, none) of
        none ->
            {Text, none};

        {some, {At, Dropped}} ->
            {Head, Rest} = gleam@list:split(Codepoints, At),
            {gleam_stdlib:utf_codepoint_list_to_string(Head), {some, gleam_stdlib:utf_codepoint_list_to_string(gleam@list:drop(Rest, Dropped))}}
    end.

-spec split_text(binary(), integer()) -> list(binary()).
-doc(~" `text` in pieces that each fit `limit` UTF-16 units.").
split_text(Text, Limit) ->
    case split_to_fit(Text, Limit) of
        {Piece, none} ->
            [Piece];

        {Piece@1, {some, Rest}} ->
            [Piece@1 | split_text(Rest, Limit)]
    end.

-spec with_long_text(telega@context:context(any(), any(), any()), binary()) -> {ok, list(telega@model@types:message())} | {error, telega@error:telega_error()}.
-doc(~" Send `text` as as many messages as it takes, in order.

 Each piece is cut at the last line break before the limit, failing that
 the last space, failing that at the limit itself. The messages come back
 in the order they were sent; the first failure stops the rest.

 A parse mode set on the client is not split-aware: a `<b>` opened in one
 piece and closed in the next is rejected by Telegram. Send such text
 with `with_entities`, or split it yourself at a safe point.").
with_long_text(Ctx, Text) ->
    _pipe = split_text(Text, 4096),
    gleam@list:try_map(_pipe, fun(Piece) ->
        with_text(Ctx, Piece)
    end).

-spec with_markup(telega@context:context(any(), any(), any()), binary(), telega@model@types:send_message_reply_markup_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send text messages with keyboard markup.

 Uses the client's default parse mode if one is configured
 via `client.set_default_parse_mode`.

 **Official reference:** https://core.telegram.org/bots/api#sendmessage").
with_markup(Ctx, Text, Reply_markup) ->
    telega@api:send_message(erlang:element(5, erlang:element(4, Ctx)), begin
        _record = base_message_parameters(Ctx, Text),
        {send_message_parameters, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record), erlang:element(12, _record), erlang:element(13, _record), {some, Reply_markup}, erlang:element(15, _record), erlang:element(16, _record), erlang:element(17, _record)}
    end).

-spec with_formatted(telega@context:context(any(), any(), any()), telega@format:formatted_text()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send formatted text messages.

 ## Example
 ```gleam
 let formatted = format.build()
   |> format.bold_text(\"Important!\")
   |> format.to_formatted()
 reply.with_formatted(ctx, formatted)
 ```

 **Official reference:** https://core.telegram.org/bots/api#sendmessage").
with_formatted(Ctx, Formatted) ->
    {Text, Parse_mode} = telega@format:render(Formatted),
    telega@api:send_message(erlang:element(5, erlang:element(4, Ctx)), begin
        _record = base_message_parameters(Ctx, Text),
        {send_message_parameters, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), {some, telega@format:parse_mode_to_string(Parse_mode)}, erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record), erlang:element(12, _record), erlang:element(13, _record), erlang:element(14, _record), erlang:element(15, _record), erlang:element(16, _record), erlang:element(17, _record)}
    end).

-spec with_html(telega@context:context(any(), any(), any()), binary()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send HTML formatted text messages.

 ## Example
 ```gleam
 let html = format.bold(\"Hello\") <> \" \" <> format.italic(\"World\")
 reply.with_html(ctx, html)
 ```

 **Official reference:** https://core.telegram.org/bots/api#sendmessage").
with_html(Ctx, Html) ->
    telega@api:send_message(erlang:element(5, erlang:element(4, Ctx)), begin
        _record = base_message_parameters(Ctx, Html),
        {send_message_parameters, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), {some, ~"HTML"}, erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record), erlang:element(12, _record), erlang:element(13, _record), erlang:element(14, _record), erlang:element(15, _record), erlang:element(16, _record), erlang:element(17, _record)}
    end).

-spec with_markdown(telega@context:context(any(), any(), any()), binary()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send Markdown formatted text messages.

 ## Example
 ```gleam
 reply.with_markdown(ctx, \"*Bold* _Italic_\")
 ```

 **Official reference:** https://core.telegram.org/bots/api#sendmessage").
with_markdown(Ctx, Markdown) ->
    telega@api:send_message(erlang:element(5, erlang:element(4, Ctx)), begin
        _record = base_message_parameters(Ctx, Markdown),
        {send_message_parameters, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), {some, ~"Markdown"}, erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record), erlang:element(12, _record), erlang:element(13, _record), erlang:element(14, _record), erlang:element(15, _record), erlang:element(16, _record), erlang:element(17, _record)}
    end).

-spec with_markdown_v2(telega@context:context(any(), any(), any()), binary()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send MarkdownV2 formatted text messages.

 ## Example
 ```gleam
 reply.with_markdown_v2(ctx, \"*Bold* _Italic_ __Underline__\")
 ```

 **Official reference:** https://core.telegram.org/bots/api#sendmessage").
with_markdown_v2(Ctx, Markdown) ->
    telega@api:send_message(erlang:element(5, erlang:element(4, Ctx)), begin
        _record = base_message_parameters(Ctx, Markdown),
        {send_message_parameters, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), {some, ~"MarkdownV2"}, erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record), erlang:element(12, _record), erlang:element(13, _record), erlang:element(14, _record), erlang:element(15, _record), erlang:element(16, _record), erlang:element(17, _record)}
    end).

-spec with_formatted_markup(telega@context:context(any(), any(), any()), telega@format:formatted_text(), telega@model@types:send_message_reply_markup_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send formatted text messages with keyboard markup.

 **Official reference:** https://core.telegram.org/bots/api#sendmessage").
with_formatted_markup(Ctx, Formatted, Reply_markup) ->
    {Text, Parse_mode} = telega@format:render(Formatted),
    telega@api:send_message(erlang:element(5, erlang:element(4, Ctx)), begin
        _record = base_message_parameters(Ctx, Text),
        {send_message_parameters, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), {some, telega@format:parse_mode_to_string(Parse_mode)}, erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record), erlang:element(12, _record), erlang:element(13, _record), {some, Reply_markup}, erlang:element(15, _record), erlang:element(16, _record), erlang:element(17, _record)}
    end).

-spec with_dice(telega@context:context(any(), any(), any()), gleam@option:option(telega@model@types:send_dice_parameters())) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send an animated emoji that will display a random value.

 **Official reference:** https://core.telegram.org/bots/api#senddice").
with_dice(Ctx, Parameters) ->
    Parameters@1 = begin
        _pipe = Parameters,
        gleam@option:lazy_unwrap(_pipe, fun() ->
            {send_dice_parameters, {int, erlang:element(3, erlang:element(3, Ctx))}, telega@update:message_thread_id(erlang:element(3, Ctx)), none, none, none, none, telega@update:business_connection_id(erlang:element(3, Ctx)), telega@update:direct_messages_topic_id(erlang:element(3, Ctx)), none, none, none, none}
        end)
    end,
    telega@api:send_dice(erlang:element(5, erlang:element(4, Ctx)), Parameters@1).

-spec with_photo(telega@context:context(any(), any(), any()), telega@model@types:file_or_string(), gleam@option:option(binary())) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send a photo — by `file_id`, URL, or upload.

 The caption uses the client's default parse mode if one is configured
 via `client.set_default_parse_mode`.

 ## Example
 ```gleam
 reply.with_photo(ctx, types.StringV(\"https://example.com/cat.jpg\"), Some(\"A cat\"))
 ```

 **Official reference:** https://core.telegram.org/bots/api#sendphoto").
with_photo(Ctx, Photo, Caption) ->
    telega@api:send_photo(erlang:element(5, erlang:element(4, Ctx)), {send_photo_parameters, {int, erlang:element(3, erlang:element(3, Ctx))}, telega@update:business_connection_id(erlang:element(3, Ctx)), telega@update:message_thread_id(erlang:element(3, Ctx)), Photo, Caption, gleam@option:then(Caption, fun(_) ->
        telega@client:default_parse_mode_string(erlang:element(5, erlang:element(4, Ctx)))
    end), none, none, none, none, none, none, none, none, none, none, telega@update:direct_messages_topic_id(erlang:element(3, Ctx)), none}).

-spec with_photo_bytes(telega@context:context(any(), any(), any()), bitstring(), binary(), binary(), gleam@option:option(binary())) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Send a photo to the active chat by uploading raw `bytes`
 (`multipart/form-data`) — for art the bot holds in memory / object storage
 but has never sent before, so there is no `file_id` yet. The returned
 `Message`'s largest `PhotoSize` carries the new `file_id`; cache it and reuse
 `with_photo` (a plain JSON send) next time.

 If `caption` is `Some`, the client's default parse mode (if configured) is
 applied, matching `with_photo`.").
with_photo_bytes(Ctx, Bytes, Filename, Content_type, Caption) ->
    telega@api:send_photo_bytes(erlang:element(5, erlang:element(4, Ctx)), erlang:integer_to_binary(erlang:element(3, erlang:element(3, Ctx))), Bytes, Filename, Content_type, Caption, gleam@option:then(Caption, fun(_) ->
        telega@client:default_parse_mode_string(erlang:element(5, erlang:element(4, Ctx)))
    end)).

-spec edit_text(telega@context:context(any(), any(), any()), telega@model@types:edit_message_text_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to edit text and game messages.
 On success, if the edited message is not an inline message, the edited Message is returned, otherwise True is returned.

 If `parameters.parse_mode` is `None`, the client's default parse mode
 (set via `client.set_default_parse_mode`) is used.

 **Official reference:** https://core.telegram.org/bots/api#editmessagetext").
edit_text(Ctx, Parameters) ->
    Parameters@1 = case erlang:element(7, Parameters) of
        none ->
            {edit_message_text_parameters, erlang:element(2, Parameters), erlang:element(3, Parameters), erlang:element(4, Parameters), erlang:element(5, Parameters), erlang:element(6, Parameters), telega@client:default_parse_mode_string(erlang:element(5, erlang:element(4, Ctx))), erlang:element(8, Parameters), erlang:element(9, Parameters), erlang:element(10, Parameters), erlang:element(11, Parameters)};

        {some, _} ->
            Parameters
    end,
    telega@api:edit_message_text(erlang:element(5, erlang:element(4, Ctx)), Parameters@1).

-spec edit_text_formatted(telega@context:context(any(), any(), any()), integer(), telega@format:formatted_text()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to edit formatted text messages.

 **Official reference:** https://core.telegram.org/bots/api#editmessagetext").
edit_text_formatted(Ctx, Message_id, Formatted) ->
    {Text, Parse_mode} = telega@format:render(Formatted),
    Parameters = {edit_message_text_parameters, telega@update:business_connection_id(erlang:element(3, Ctx)), {some, {int, erlang:element(3, erlang:element(3, Ctx))}}, {some, Message_id}, none, {some, Text}, {some, telega@format:parse_mode_to_string(Parse_mode)}, none, none, none, none},
    telega@api:edit_message_text(erlang:element(5, erlang:element(4, Ctx)), Parameters).

-spec forward(telega@context:context(any(), any(), any()), telega@model@types:forward_message_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to forward messages of any kind. Service messages and messages with protected content can't be forwarded.
 On success, the sent Message is returned.

 **Official reference:** https://core.telegram.org/bots/api#forwardmessage").
forward(Ctx, Parameters) ->
    telega@api:forward_message(erlang:element(5, erlang:element(4, Ctx)), Parameters).

-spec ephemeral_parameters(telega@context:context(any(), any(), any())) -> telega@model@types:ephemeral_message_parameters().
-doc(~" Ephemeral parameters aimed at the user of the current update (Bot API 10.3).

 When the update is a callback query, its id is wired in, so Telegram can
 attach the ephemeral message to the pressed button. Adjust the result with
 a record update to show the message in place of the original one:

 ```gleam
 types.EphemeralMessageParameters(
   ..reply.ephemeral_parameters(ctx),
   replace_callback_query_message: Some(True),
 )
 ```").
ephemeral_parameters(Ctx) ->
    Parameters = telega@model@types:new_ephemeral_message_parameters(erlang:element(2, erlang:element(3, Ctx))),
    case erlang:element(3, Ctx) of
        {callback_query_update, _, _, Query, _} ->
            {ephemeral_message_parameters, erlang:element(2, Parameters), {some, erlang:element(2, Query)}, erlang:element(4, Parameters)};

        _ ->
            Parameters
    end.

-spec with_ephemeral(telega@context:context(any(), any(), any()), binary(), telega@model@types:ephemeral_message_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send an ephemeral text message with explicit
 `EphemeralMessageParameters` (Bot API 10.3).

 **Official reference:** https://core.telegram.org/bots/api#sendmessage").
with_ephemeral(Ctx, Text, Ephemeral_message_parameters) ->
    telega@api:send_message(erlang:element(5, erlang:element(4, Ctx)), begin
        _record = base_message_parameters(Ctx, Text),
        {send_message_parameters, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record), erlang:element(12, _record), erlang:element(13, _record), erlang:element(14, _record), {some, Ephemeral_message_parameters}, erlang:element(16, _record), erlang:element(17, _record)}
    end).

-spec with_ephemeral_text(telega@context:context(any(), any(), any()), binary()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send a text message that only one user of the chat sees
 (Bot API 10.3). Ephemeral messages work in group chats only; in private
 chats use `with_text`.

 The message is aimed at the user of the current update — see
 `ephemeral_parameters` for finer control, and pass the result to
 `with_ephemeral`.

 **Official reference:** https://core.telegram.org/bots/api#sendmessage").
with_ephemeral_text(Ctx, Text) ->
    with_ephemeral(Ctx, Text, ephemeral_parameters(Ctx)).

-spec with_ephemeral_markup(telega@context:context(any(), any(), any()), binary(), telega@model@types:send_message_reply_markup_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send an ephemeral text message with keyboard markup
 (Bot API 10.3).

 **Official reference:** https://core.telegram.org/bots/api#sendmessage").
with_ephemeral_markup(Ctx, Text, Reply_markup) ->
    telega@api:send_message(erlang:element(5, erlang:element(4, Ctx)), begin
        _record = base_message_parameters(Ctx, Text),
        {send_message_parameters, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record), erlang:element(12, _record), erlang:element(13, _record), {some, Reply_markup}, {some, ephemeral_parameters(Ctx)}, erlang:element(16, _record), erlang:element(17, _record)}
    end).

-spec answer_callback_query(telega@context:context(any(), any(), any()), telega@model@types:answer_callback_query_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send answers to callback queries sent from inline keyboards.
 The answer will be displayed to the user as a notification at the top of the chat screen or as an alert.
 On success, _True_ is returned.

 **Official reference:** https://core.telegram.org/bots/api#answercallbackquery").
answer_callback_query(Ctx, Parameters) ->
    telega@api:answer_callback_query(erlang:element(5, erlang:element(4, Ctx)), Parameters).

-spec with_file_link(telega@context:context(any(), any(), any()), binary()) -> {ok, binary()} | {error, telega@error:telega_error()}.
-doc(~" Get download link for the file.

 The link embeds the bot token: it grants access to every file of the bot,
 so keep it server-side instead of sending it to a user.").
with_file_link(Ctx, File_id) ->
    gleam@result:'try'(telega@api:get_file(erlang:element(5, erlang:element(4, Ctx)), File_id), fun(File) ->
        gleam@result:'try'(gleam@option:to_result(erlang:element(5, File), file_not_found_error), fun(File_path) ->
            {ok, telega@file:file_url(erlang:element(5, erlang:element(4, Ctx)), File_path)}
        end)
    end).

-spec with_poll(telega@context:context(any(), any(), any()), binary(), list(binary())) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send a native poll.

 **Official reference:** https://core.telegram.org/bots/api#sendpoll").
with_poll(Ctx, Question, Options) ->
    telega@api:send_poll(erlang:element(5, erlang:element(4, Ctx)), {send_poll_parameters, {int, erlang:element(3, erlang:element(3, Ctx))}, telega@update:business_connection_id(erlang:element(3, Ctx)), telega@update:message_thread_id(erlang:element(3, Ctx)), Question, none, none, Options, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none}).

-spec with_invoice(telega@context:context(any(), any(), any()), binary(), binary(), binary(), binary(), list({binary(), integer()})) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send an invoice.

 **Official reference:** https://core.telegram.org/bots/api#sendinvoice").
with_invoice(Ctx, Title, Description, Payload, Currency, Prices) ->
    telega@api:send_invoice(erlang:element(5, erlang:element(4, Ctx)), {send_invoice_parameters, {int, erlang:element(3, erlang:element(3, Ctx))}, telega@update:message_thread_id(erlang:element(3, Ctx)), Title, Description, Payload, none, Currency, gleam@list:map(Prices, fun(Price) ->
        {Label, Amount} = Price,
        {labeled_price, Label, Amount}
    end), none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, telega@update:direct_messages_topic_id(erlang:element(3, Ctx)), none}).

-spec with_sticker(telega@context:context(any(), any(), any()), telega@model@types:file_or_string()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send a sticker.

 **Official reference:** https://core.telegram.org/bots/api#sendsticker").
with_sticker(Ctx, Sticker) ->
    telega@api:send_sticker(erlang:element(5, erlang:element(4, Ctx)), {send_sticker_parameters, {int, erlang:element(3, erlang:element(3, Ctx))}, telega@update:business_connection_id(erlang:element(3, Ctx)), telega@update:message_thread_id(erlang:element(3, Ctx)), Sticker, none, none, none, none, none, none, none, none, telega@update:direct_messages_topic_id(erlang:element(3, Ctx)), none}).

-spec with_media_group(telega@context:context(any(), any(), any()), list(telega@model@types:input_media())) -> {ok, list(telega@model@types:message())} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send a group of photos, videos, documents or audios as an album.
 Documents and audio files can be only grouped in an album with messages of the same type.
 Returns a list of messages that were sent.

 ## Example
 ```gleam
 let media_group = media_group.new()
   |> media_group.add_photo(\"https://example.com/photo1.jpg\", None)
   |> media_group.add_photo(\"https://example.com/photo2.jpg\", Some(
     media_group.PhotoOptions(
       caption: Some(\"Second photo\"),
       parse_mode: Some(\"Markdown\"),
       ..media_group.default_photo_options()
     )
   ))
   |> media_group.build()

 reply.with_media_group(ctx, media_group)
 ```

 **Official reference:** https://core.telegram.org/bots/api#sendmediagroup").
with_media_group(Ctx, Media) ->
    telega@api:send_media_group(erlang:element(5, erlang:element(4, Ctx)), {send_media_group_parameters, {int, erlang:element(3, erlang:element(3, Ctx))}, telega@update:business_connection_id(erlang:element(3, Ctx)), telega@update:message_thread_id(erlang:element(3, Ctx)), Media, none, none, none, none, none, telega@update:direct_messages_topic_id(erlang:element(3, Ctx))}).

-spec with_paid_media(telega@context:context(any(), any(), any()), integer(), list(telega@model@types:input_paid_media())) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send paid media — photos and videos that the user must
 pay Telegram Stars to unlock.

 Uses the client's default parse mode if one is configured
 via `client.set_default_parse_mode`.

 ## Example
 ```gleam
 reply.with_paid_media(ctx, star_count: 10, media: [
   types.InputPaidMediaPhotoInputPaidMedia(types.InputPaidMediaPhoto(
     type_: \"photo\",
     media: \"https://example.com/photo.jpg\",
   )),
 ])
 ```

 **Official reference:** https://core.telegram.org/bots/api#sendpaidmedia").
with_paid_media(Ctx, Star_count, Media) ->
    telega@api:send_paid_media(erlang:element(5, erlang:element(4, Ctx)), {send_paid_media_parameters, telega@update:business_connection_id(erlang:element(3, Ctx)), {int, erlang:element(3, erlang:element(3, Ctx))}, Star_count, Media, none, none, telega@client:default_parse_mode_string(erlang:element(5, erlang:element(4, Ctx))), none, none, none, none, none, none, none, telega@update:message_thread_id(erlang:element(3, Ctx)), telega@update:direct_messages_topic_id(erlang:element(3, Ctx)), none}).

-spec text(telega@context:context(AJGP, AJGQ, AJGR), binary()) -> {ok, telega@context:context(AJGP, AJGQ, AJGR)} | {error, telega@error:telega_error()}.
-doc(~" Send `text` to the active chat and hand the context back unchanged.

 The shape a handler wants: `reply.text` *is* the handler body, with no
 `let assert` and no `use _ <- result.try` around a `Message` nobody reads.

 ```gleam
 fn handle_text(ctx, text) {
   reply.text(ctx, \"You said: \" <> text)
 }
 ```

 The failure is a `TelegaError`, so a router using this shortcut has
 `TelegaError` as its error type. A bot with an error type of its own keeps
 using `with_text` and maps the error itself.").
text(Ctx, Text) ->
    gleam@result:'try'(with_text(Ctx, Text), fun(_) ->
        {ok, Ctx}
    end).

-spec with_entities(telega@context:context(any(), any(), any()), telega@format:formatted_text()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Send text with formatting described positionally, as `MessageEntity`s,
 instead of through a parse mode.

 Nothing is escaped, because nothing is special: a user-supplied string
 carrying `*`, `_` or `<b>` arrives exactly as typed. See `format.entities`.

 ```gleam
 format.build()
 |> format.text(\"Result: \")
 |> format.bold_text(whatever_the_user_typed)
 |> format.to_formatted
 |> reply.with_entities(ctx, _)
 ```").
with_entities(Ctx, Formatted) ->
    {Text, Entities} = telega@format:entities(Formatted),
    telega@api:send_message(erlang:element(5, erlang:element(4, Ctx)), begin
        _record = base_message_parameters(Ctx, Text),
        {send_message_parameters, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), none, {some, Entities}, erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record), erlang:element(12, _record), erlang:element(13, _record), erlang:element(14, _record), erlang:element(15, _record), erlang:element(16, _record), erlang:element(17, _record)}
    end).

-spec quote(telega@context:context(any(), any(), any()), binary()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Reply to the message that triggered this update, quoting it in the client.

 An update that is not about a message (a callback query, an inline query)
 has nothing to quote, so the text is sent as a plain message.").
quote(Ctx, Text) ->
    Reply_parameters = begin
        _pipe = telega@update:message(erlang:element(3, Ctx)),
        gleam@option:map(_pipe, fun(Message) ->
            {reply_parameters, {some, erlang:element(2, Message)}, none, none, {some, true}, none, none, none, none, none, none}
        end)
    end,
    telega@api:send_message(erlang:element(5, erlang:element(4, Ctx)), begin
        _record = base_message_parameters(Ctx, Text),
        {send_message_parameters, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record), erlang:element(12, _record), Reply_parameters, erlang:element(14, _record), erlang:element(15, _record), erlang:element(16, _record), erlang:element(17, _record)}
    end).

-spec remove_keyboard(telega@context:context(any(), any(), any()), binary()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Send `text` and take the custom (reply) keyboard off the user's screen.").
remove_keyboard(Ctx, Text) ->
    telega@api:send_message(erlang:element(5, erlang:element(4, Ctx)), begin
        _record = base_message_parameters(Ctx, Text),
        {send_message_parameters, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record), erlang:element(12, _record), erlang:element(13, _record), {some, {send_message_reply_remove_keyboard_markup_parameters, {reply_keyboard_remove, true, none}}}, erlang:element(15, _record), erlang:element(16, _record), erlang:element(17, _record)}
    end).

-spec callback_query(telega@context:context(any(), any(), any()), binary()) -> {ok, telega@model@types:callback_query()} | {error, telega@error:telega_error()}.
callback_query(Ctx, Caller) ->
    case erlang:element(3, Ctx) of
        {callback_query_update, _, _, Query, _} ->
            {ok, Query};

        _ ->
            {error, {bot_handle_update_error, <<<<<<"reply."/utf8, Caller/binary>>/binary, " needs a callback query update, got a "/utf8>>/binary, (telega@update:type_to_string(erlang:element(3, Ctx)))/binary>>}}
    end.

-spec edit_callback(telega@context:context(any(), any(), any()), binary(), gleam@option:option(telega@model@types:inline_keyboard_markup())) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
edit_callback(Ctx, Text, Reply_markup) ->
    gleam@result:'try'(callback_query(Ctx, ~"edit_callback_message"), fun(Query) ->
        {Chat_id, Message_id} = case erlang:element(4, Query) of
            {some, {message_maybe_inaccessible_message, Message}} ->
                {{some, {int, erlang:element(2, erlang:element(15, Message))}}, {some, erlang:element(2, Message)}};

            {some, {inaccessible_message_maybe_inaccessible_message, Message@1}} ->
                {{some, {int, erlang:element(2, erlang:element(2, Message@1))}}, {some, erlang:element(3, Message@1)}};

            none ->
                {none, none}
        end,
        telega@api:edit_message_text(erlang:element(5, erlang:element(4, Ctx)), {edit_message_text_parameters, telega@update:business_connection_id(erlang:element(3, Ctx)), Chat_id, Message_id, erlang:element(5, Query), {some, Text}, telega@client:default_parse_mode_string(erlang:element(5, erlang:element(4, Ctx))), none, none, Reply_markup, none})
    end).

-spec edit_callback_message(telega@context:context(any(), any(), any()), binary()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Replace the text of the message the pressed button belongs to.

 Works for an inline-mode message too (`inline_message_id`), which is why it
 returns whatever `editMessageText` returned rather than assuming a chat
 message. Errors when the update is not a callback query.").
edit_callback_message(Ctx, Text) ->
    edit_callback(Ctx, Text, none).

-spec edit_callback_markup(telega@context:context(any(), any(), any()), binary(), telega@model@types:inline_keyboard_markup()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" `edit_callback_message` that also replaces the inline keyboard — the usual
 way to advance a menu in place.").
edit_callback_markup(Ctx, Text, Markup) ->
    edit_callback(Ctx, Text, {some, Markup}).

-spec answer_query(telega@context:context(any(), any(), any()), binary(), gleam@option:option(binary()), boolean()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
answer_query(Ctx, Caller, Text, Show_alert) ->
    gleam@result:'try'(callback_query(Ctx, Caller), fun(Query) ->
        gleam@result:map(telega@api:answer_callback_query(erlang:element(5, erlang:element(4, Ctx)), {answer_callback_query_parameters, erlang:element(2, Query), Text, {some, Show_alert}, none, none}), fun(Answered) ->
            telega@scope:put(erlang:element(9, Ctx), {key, ~"reply/answered"}, erlang:element(2, Query)),
            Answered
        end)
    end).

-spec answer_toast(telega@context:context(any(), any(), any()), binary()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Answer the callback query of this update with a toast — the notification
 strip at the top of the chat.

 Every callback query must be answered, or the client keeps showing a
 spinner on the button for a minute. Errors when the update is not a
 callback query.").
answer_toast(Ctx, Text) ->
    answer_query(Ctx, ~"answer_toast", {some, Text}, false).

-spec answer_alert(telega@context:context(any(), any(), any()), binary()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Answer the callback query of this update with a modal alert the user has to
 dismiss. Use it for refusals and mistakes; `answer_toast` for everything
 else.").
answer_alert(Ctx, Text) ->
    answer_query(Ctx, ~"answer_alert", {some, Text}, true).

-spec answer_quietly(telega@context:context(any(), any(), any())) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Answer the callback query of this update without showing anything — just
 stop the button's spinner.").
answer_quietly(Ctx) ->
    answer_query(Ctx, ~"answer_quietly", none, false).

-spec callback_answered(telega@context:context(any(), any(), any())) -> boolean().
-doc(~" Whether the callback query of this update has already been answered during
 this update through `reply`.").
callback_answered(Ctx) ->
    case erlang:element(3, Ctx) of
        {callback_query_update, _, _, Query, _} ->
            telega@scope:get(erlang:element(9, Ctx), {key, ~"reply/answered"}) =:= {ok, erlang:element(2, Query)};

        _ ->
            false
    end.

-spec answer_callback_once(telega@context:context(any(), any(), any())) -> nil.
-doc(~" Answer the callback query of this update quietly, unless it has already
 been answered during this update — by `answer_toast`, `answer_alert`,
 `answer_quietly` or an earlier call of this. A no-op when the update is not
 a callback query.

 This is what the dialog engine, the flow registry and `wait_choice` call
 once they are done with a button press, so a handler that said nothing
 still stops the spinner, and one that showed a toast is not answered twice
 (Telegram rejects the second answer).").
answer_callback_once(Ctx) ->
    case erlang:element(3, Ctx) of
        {callback_query_update, _, _, _, _} ->
            case callback_answered(Ctx) of
                true ->
                    nil;

                false ->
                    _ = answer_query(Ctx, ~"answer_callback_once", none, false),
                    nil
            end;

        _ ->
            nil
    end.

-spec edit_stream_message(telega@context:context(any(), any(), any()), integer(), binary()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
edit_stream_message(Ctx, Message_id, Text) ->
    telega@api:edit_message_text(erlang:element(5, erlang:element(4, Ctx)), {edit_message_text_parameters, telega@update:business_connection_id(erlang:element(3, Ctx)), {some, {int, erlang:element(3, erlang:element(3, Ctx))}}, {some, Message_id}, none, {some, Text}, telega@client:default_parse_mode_string(erlang:element(5, erlang:element(4, Ctx))), none, none, none, none}).

-spec finish_stream(telega@context:context(any(), any(), any()), stream()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" The last write: the full text, no cursor.").
finish_stream(Ctx, Stream) ->
    case {erlang:element(2, Stream), erlang:element(3, Stream)} of
        {_, ~""} ->
            {error, {bot_handle_update_error, ~"reply.stream_text: the stream produced no text"}};

        {none, Text} ->
            with_text(Ctx, Text);

        {{some, Message_id}, Text@1} ->
            edit_stream_message(Ctx, Message_id, Text@1)
    end.

-spec flush(telega@context:context(any(), any(), any()), stream(), integer()) -> {ok, stream()} | {error, telega@error:telega_error()}.
-doc(~" Show what has accumulated so far, with the cursor.

 Only the very first send can fail the stream: without a message there is
 nothing to edit later, and a second attempt could leave the user with two
 half-written answers. A failed *edit* costs nothing — the text is still in
 `stream.text` and the next flush carries it — so it is swallowed, and only
 the clock moves on.").
flush(Ctx, Stream, Now) ->
    Body = <<(erlang:element(3, Stream))/binary, "▌"/utf8>>,
    case erlang:element(2, Stream) of
        none ->
            gleam@result:'try'(with_text(Ctx, Body), fun(Message) ->
                {ok, {stream, {some, erlang:element(2, Message)}, erlang:element(3, Stream), erlang:element(4, Stream), Now}}
            end);

        {some, Message_id} ->
            _ = edit_stream_message(Ctx, Message_id, Body),
            {ok, {stream, erlang:element(2, Stream), erlang:element(3, Stream), erlang:element(4, Stream), Now}}
    end.

-spec utf16_length(binary()) -> integer().
utf16_length(Text) ->
    _pipe = gleam@string:to_utf_codepoints(Text),
    gleam@list:fold(_pipe, 0, fun(Units, Codepoint) ->
        Units + utf16_units(Codepoint)
    end).

-spec roll_over(telega@context:context(any(), any(), any()), stream(), integer()) -> {ok, stream()} | {error, telega@error:telega_error()}.
-doc(~" A message that would no longer fit (with its cursor) is finished where it
 is and the rest starts a new one. Repeats for a chunk larger than a
 message.").
roll_over(Ctx, Stream, Now) ->
    Limit = 4096 - utf16_length(~"▌"),
    gleam@bool:guard(erlang:element(4, Stream) =< Limit, {ok, Stream}, fun() ->
        {Full, Rest} = split_to_fit(erlang:element(3, Stream), Limit),
        gleam@result:'try'(finish_stream(Ctx, {stream, erlang:element(2, Stream), Full, erlang:element(4, Stream), erlang:element(5, Stream)}), fun(_) ->
            Rest@1 = gleam@option:unwrap(Rest, ~""),
            roll_over(Ctx, {stream, none, Rest@1, utf16_length(Rest@1), Now}, Now)
        end)
    end).

-spec monotonic_ms() -> integer().
monotonic_ms() ->
    erlang:monotonic_time(erlang:binary_to_atom(~"millisecond")).

-spec push_chunk(telega@context:context(any(), any(), any()), stream(), binary(), integer()) -> {ok, stream()} | {error, telega@error:telega_error()}.
push_chunk(Ctx, Stream, Chunk, Every_ms) ->
    Stream@1 = {stream, erlang:element(2, Stream), <<(erlang:element(3, Stream))/binary, Chunk/binary>>, erlang:element(4, Stream) + utf16_length(Chunk), erlang:element(5, Stream)},
    Now = monotonic_ms(),
    gleam@result:'try'(roll_over(Ctx, Stream@1, Now), fun(Stream@2) ->
        case (erlang:element(3, Stream@2) =:= ~"") orelse ((Now - erlang:element(5, Stream@2)) < Every_ms) of
            true ->
                {ok, Stream@2};

            false ->
                flush(Ctx, Stream@2, Now)
        end
    end).

-spec stream(telega@context:context(any(), any(), any()), gleam@yielder:yielder(binary()), integer(), gleam@option:option(integer())) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
stream(Ctx, Chunks, Every_ms, Message_id) ->
    Initial = {stream, Message_id, ~"", 0, monotonic_ms() - Every_ms},
    telega@webhook_reply:without_claim(erlang:element(9, Ctx), fun() ->
        gleam@result:'try'(gleam@yielder:try_fold(Chunks, Initial, fun(Stream, Chunk) ->
            push_chunk(Ctx, Stream, Chunk, Every_ms)
        end), fun(Stream) ->
            finish_stream(Ctx, Stream)
        end)
    end).

-spec stream_text(telega@context:context(any(), any(), any()), gleam@yielder:yielder(binary()), integer()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Stream text into a single message that is edited as it grows.

 `chunks` is pulled to exhaustion — token by token from an LLM, line by line
 from a long job. The first non-empty chunk sends a message; after that the
 message is edited at most once per `every_ms`, and a final edit drops the
 cursor and shows the complete text. A stream of 400 tokens costs a handful
 of API calls, not 400.

 ```gleam
 use ctx <- telega.log_context(ctx, \"answer\")
 let assert Ok(_) = reply.stream_text(ctx, llm_tokens(prompt), every_ms: 700)
 ```

 Pick `every_ms` above Telegram's per-chat pacing — 700 ms is a good
 default, and below ~500 ms in a private chat the edits queue up behind the
 rate limiter and the animation stutters.

 Edits that fail while the stream runs are swallowed: a flood wait halfway
 through must not cost the user the answer, and the next flush carries the
 text the failed one would have. The first send and the final edit are not —
 their failure is returned. An empty stream sends nothing and is an error,
 since Telegram has no empty message to return.

 Text past `max_text_length` continues in a new message: the full one is
 finished at its last line break (or space) and the rest streams on below
 it. The returned `Message` is the last one.").
stream_text(Ctx, Chunks, Every_ms) ->
    stream(Ctx, Chunks, Every_ms, none).

-spec stream_into(telega@context:context(any(), any(), any()), integer(), gleam@yielder:yielder(binary()), integer()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" `stream_text` into a message that already exists — the \"Thinking…\" placeholder
 you sent before calling the model, so the user sees something immediately.

 The message must be one the bot can edit in this chat. Under
 `handle_bot_with_reply`, send that placeholder inside
 `webhook_reply.without_claim` — a claimed send returns a stub with
 `message_id: -1`, and there is nothing to write into.").
stream_into(Ctx, Message_id, Chunks, Every_ms) ->
    stream(Ctx, Chunks, Every_ms, {some, Message_id}).

