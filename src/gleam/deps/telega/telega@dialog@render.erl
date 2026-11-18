-module(telega@dialog@render).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([is_not_modified/1, is_message_not_found/1, is_cant_be_edited/1, callback_codec/0, callback_data/4, pack_callback_data/4, build_markup/3, render_window/7, remove_keyboard/3, callback_prefix/1, describe_error/1]).
-export_type([render_error/0, message_kind/0]).
-moduledoc(~" The edit-or-send engine behind dialogs.

 Keeps one live dialog message per chat: sends it the first time, edits it
 on every subsequent render. Media windows are supported by the strategy
 matrix below — the Bot API cannot turn a text message into a media one
 (or back), so a kind change recreates the message:

 | was \\ becomes     | text                       | media                      |
 |-------------------|----------------------------|----------------------------|
 | — (no message)    | `sendMessage`              | `sendPhoto`/`sendVideo`/…  |
 | text              | `editMessageText`          | delete (best effort) + send |
 | media (any kind)  | delete (best effort) + send | `editMessageMedia`         |

 `deleteMessage` is best effort (messages older than 48 hours cannot be
 deleted): its failure is swallowed and the fresh message is sent anyway.

 Also hosts the `alert`/`toast` helpers and the Bot API error classifiers
 (`is_not_modified` & co) — the latter are useful outside dialogs too.").

-type render_error() :: {api_error, telega@error:telega_error()} | {invalid_button, binary(), binary()}.

-type message_kind() :: text_message | media_message.

-spec is_not_modified(telega@error:telega_error()) -> boolean().
-doc(~" The edit was a no-op: new content equals the current one. Safe to treat
 as success.").
is_not_modified(Error) ->
    telega@error:is_message_not_modified(Error).

-spec is_message_not_found(telega@error:telega_error()) -> boolean().
-doc(~" The message to edit no longer exists (deleted by the user or too old).").
is_message_not_found(Error) ->
    telega@error:is_message_not_found(Error).

-spec is_cant_be_edited(telega@error:telega_error()) -> boolean().
-doc(~" The message exists but cannot be edited (e.g. not sent by the bot).").
is_cant_be_edited(Error) ->
    telega@error:is_message_cant_be_edited(Error).

-spec delete_best_effort(telega@context:context(any(), any(), any()), integer(), integer()) -> nil.
delete_best_effort(Ctx, Chat_id, Message_id) ->
    _ = telega@api:delete_message(erlang:element(5, erlang:element(4, Ctx)), {delete_message_parameters, {int, Chat_id}, Message_id}),
    nil.

-spec or_send_fallback({ok, integer()} | {error, telega@error:telega_error()}, integer(), message_kind(), fun(() -> {ok, {integer(), message_kind()}} | {error, render_error()})) -> {ok, {integer(), message_kind()}} | {error, render_error()}.
-doc(~" Apply the shared edit-fallback matrix: \"not modified\" is success, a gone
 message falls back to a fresh send, anything else is an error.").
or_send_fallback(Edited, Current_id, Kind, Send) ->
    case Edited of
        {ok, Message_id} ->
            {ok, {Message_id, Kind}};

        {error, Api_error} ->
            case {is_not_modified(Api_error), is_message_not_found(Api_error) orelse is_cant_be_edited(Api_error)} of
                {true, _} ->
                    {ok, {Current_id, Kind}};

                {_, true} ->
                    Send();

                {_, _} ->
                    {error, {api_error, Api_error}}
            end
    end.

-spec caption_for(binary()) -> gleam@option:option(binary()).
caption_for(Text) ->
    case Text of
        ~"" ->
            none;

        _ ->
            {some, Text}
    end.

-spec spoiler_option(boolean()) -> gleam@option:option(boolean()).
spoiler_option(Has_spoiler) ->
    case Has_spoiler of
        true ->
            {some, true};

        false ->
            none
    end.

-spec input_media(telega@dialog@types:dialog_media(), gleam@option:option(binary()), binary()) -> telega@model@types:input_media().
input_media(Media, Caption, Parse_mode) ->
    Parse_mode@1 = gleam@option:map(Caption, fun(_) ->
        Parse_mode
    end),
    case Media of
        {photo_media, Media@1, Has_spoiler} ->
            {input_media_photo_input_media, {input_media_photo, ~"photo", Media@1, Caption, Parse_mode@1, none, none, spoiler_option(Has_spoiler)}};

        {video_media, Media@2, Has_spoiler@1} ->
            {input_media_video_input_media, {input_media_video, ~"video", Media@2, none, none, none, Caption, Parse_mode@1, none, none, none, none, none, none, spoiler_option(Has_spoiler@1)}};

        {animation_media, Media@3} ->
            {input_media_animation_input_media, {input_media_animation, ~"animation", Media@3, none, Caption, Parse_mode@1, none, none, none, none, none, none}};

        {document_media, Media@4} ->
            {input_media_document_input_media, {input_media_document, ~"document", Media@4, none, Caption, Parse_mode@1, none, none}}
    end.

-spec edit_media_window(telega@context:context(any(), any(), any()), integer(), integer(), telega@dialog@types:dialog_media(), binary(), binary(), gleam@option:option(telega@model@types:inline_keyboard_markup())) -> {ok, integer()} | {error, telega@error:telega_error()}.
edit_media_window(Ctx, Chat_id, Message_id, Media, Text, Parse_mode, Markup) ->
    _pipe = telega@api:edit_message_media(erlang:element(5, erlang:element(4, Ctx)), {edit_message_media_parameters, telega@update:business_connection_id(erlang:element(3, Ctx)), {some, {int, Chat_id}}, {some, Message_id}, none, input_media(Media, caption_for(Text), Parse_mode), Markup}),
    gleam@result:map(_pipe, fun(Message) ->
        erlang:element(2, Message)
    end).

-spec edit_window(telega@context:context(any(), any(), any()), integer(), integer(), binary(), binary(), gleam@option:option(telega@model@types:inline_keyboard_markup())) -> {ok, integer()} | {error, telega@error:telega_error()}.
edit_window(Ctx, Chat_id, Message_id, Text, Parse_mode, Markup) ->
    _pipe = telega@api:edit_message_text(erlang:element(5, erlang:element(4, Ctx)), {edit_message_text_parameters, telega@update:business_connection_id(erlang:element(3, Ctx)), {some, {int, Chat_id}}, {some, Message_id}, none, {some, Text}, {some, Parse_mode}, none, none, Markup, none}),
    gleam@result:map(_pipe, fun(Message) ->
        erlang:element(2, Message)
    end).

-spec send_media_window(telega@context:context(any(), any(), any()), integer(), telega@dialog@types:dialog_media(), binary(), binary(), gleam@option:option(telega@model@types:inline_keyboard_markup())) -> {ok, integer()} | {error, render_error()}.
send_media_window(Ctx, Chat_id, Media, Text, Parse_mode, Markup) ->
    telega@webhook_reply:without_claim(erlang:element(9, Ctx), fun() ->
        Chat_id@1 = {int, Chat_id},
        Caption = caption_for(Text),
        Parse_mode@1 = gleam@option:map(Caption, fun(_) ->
            Parse_mode
        end),
        Reply_markup = gleam@option:map(Markup, fun(_value) ->
            {send_message_reply_inline_keyboard_markup_parameters, _value}
        end),
        _pipe = case Media of
            {photo_media, Media@1, Has_spoiler} ->
                telega@api:send_photo(erlang:element(5, erlang:element(4, Ctx)), {send_photo_parameters, Chat_id@1, telega@update:business_connection_id(erlang:element(3, Ctx)), telega@update:message_thread_id(erlang:element(3, Ctx)), {string_v, Media@1}, Caption, Parse_mode@1, none, none, spoiler_option(Has_spoiler), none, none, none, none, none, Reply_markup, none, telega@update:direct_messages_topic_id(erlang:element(3, Ctx)), none});

            {video_media, Media@2, Has_spoiler@1} ->
                telega@api:send_video(erlang:element(5, erlang:element(4, Ctx)), {send_video_parameters, Chat_id@1, telega@update:business_connection_id(erlang:element(3, Ctx)), telega@update:message_thread_id(erlang:element(3, Ctx)), {string_v, Media@2}, none, none, none, none, none, none, Caption, Parse_mode@1, none, none, spoiler_option(Has_spoiler@1), none, none, none, none, none, none, Reply_markup, none, telega@update:direct_messages_topic_id(erlang:element(3, Ctx)), none});

            {animation_media, Media@3} ->
                telega@api:send_animation(erlang:element(5, erlang:element(4, Ctx)), {send_animation_parameters, Chat_id@1, telega@update:business_connection_id(erlang:element(3, Ctx)), telega@update:message_thread_id(erlang:element(3, Ctx)), {string_v, Media@3}, none, none, none, none, Caption, Parse_mode@1, none, none, none, none, none, none, none, none, Reply_markup, none, telega@update:direct_messages_topic_id(erlang:element(3, Ctx)), none});

            {document_media, Media@4} ->
                telega@api:send_document(erlang:element(5, erlang:element(4, Ctx)), {send_document_parameters, Chat_id@1, telega@update:business_connection_id(erlang:element(3, Ctx)), telega@update:message_thread_id(erlang:element(3, Ctx)), {string_v, Media@4}, none, Caption, Parse_mode@1, none, none, none, none, none, none, none, Reply_markup, none, telega@update:direct_messages_topic_id(erlang:element(3, Ctx)), none})
        end,
        _pipe@1 = gleam@result:map(_pipe, fun(Message) ->
            erlang:element(2, Message)
        end),
        gleam@result:map_error(_pipe@1, fun(_value@1) ->
            {api_error, _value@1}
        end)
    end).

-spec send_window(telega@context:context(any(), any(), any()), integer(), binary(), binary(), gleam@option:option(telega@model@types:inline_keyboard_markup())) -> {ok, integer()} | {error, render_error()}.
send_window(Ctx, Chat_id, Text, Parse_mode, Markup) ->
    telega@webhook_reply:without_claim(erlang:element(9, Ctx), fun() ->
        _pipe = telega@api:send_message(erlang:element(5, erlang:element(4, Ctx)), {send_message_parameters, telega@update:business_connection_id(erlang:element(3, Ctx)), {int, Chat_id}, telega@update:message_thread_id(erlang:element(3, Ctx)), Text, {some, Parse_mode}, none, none, none, none, none, none, none, gleam@option:map(Markup, fun(_value) ->
            {send_message_reply_inline_keyboard_markup_parameters, _value}
        end), none, telega@update:direct_messages_topic_id(erlang:element(3, Ctx)), none}),
        _pipe@1 = gleam@result:map(_pipe, fun(Message) ->
            erlang:element(2, Message)
        end),
        gleam@result:map_error(_pipe@1, fun(_value@1) ->
            {api_error, _value@1}
        end)
    end).

-spec callback_codec() -> telega@keyboard:keyboard_callback_data({binary(), binary(), telega@dialog@types:action_event()}).
-doc(~" The `keyboard` codec every dialog button is packed with and every press is
 unpacked with: `dlg:<dialog_id>:<window_id>:<action_id>[:<arg>]`. Extra
 segments belong to the arg, so args may contain `:`.").
callback_codec() ->
    telega@keyboard:new_callback_data(~"dlg", fun(Value) ->
        {Dialog_id, Window_id, {action_event, Action_id, Arg}} = Value,
        Data = <<<<<<<<Dialog_id/binary, ":"/utf8>>/binary, Window_id/binary>>/binary, ":"/utf8>>/binary, Action_id/binary>>,
        case Arg of
            {some, Arg@1} ->
                <<<<Data/binary, ":"/utf8>>/binary, Arg@1/binary>>;

            none ->
                Data
        end
    end, fun(Data) ->
        case gleam@string:split(Data, ~":") of
            [Dialog_id, Window_id, Action_id] ->
                {ok, {Dialog_id, Window_id, {action_event, Action_id, none}}};

            [Dialog_id@1, Window_id@1, Action_id@1 | Arg_parts] ->
                {ok, {Dialog_id@1, Window_id@1, {action_event, Action_id@1, {some, gleam@string:join(Arg_parts, ~":")}}}};

            _ ->
                {error, nil}
        end
    end).

-spec callback_data(binary(), binary(), binary(), gleam@option:option(binary())) -> binary().
-doc(~" The exact callback-data string for an action. Build-time validation
 measures budgets through this same function, so packing and validation can
 never diverge.").
callback_data(Dialog_id, Window_id, Action_id, Arg) ->
    erlang:element(4, telega@keyboard:pack_callback(callback_codec(), {Dialog_id, Window_id, {action_event, Action_id, Arg}})).

-spec pack_callback_data(binary(), binary(), binary(), gleam@option:option(binary())) -> {ok, binary()} | {error, render_error()}.
-doc(~" Build callback data for an action, checking the reserved `:` in the
 action id and Telegram's 64-byte limit. The `w:` action-id prefix is the
 widget namespace (`w:<widget_id>:<cmd>`) and is the only place `:` is
 allowed — the engine routes such presses to the widget's `on_event`. The
 bare id `\"w\"` is rejected too: with a `:`-carrying arg it would be
 indistinguishable from a widget event on parse.").
pack_callback_data(Dialog_id, Window_id, Action_id, Arg) ->
    gleam@bool:guard(not (gleam_stdlib:string_starts_with(Action_id, telega@keyboard:callback_data_prefix(telega@dialog@widget:action_codec())) orelse not gleam_stdlib:contains_string(Action_id, ~":")), {error, {invalid_button, Action_id, ~"action id must not contain ':' (reserved for the w: widget namespace)"}}, fun() ->
        gleam@bool:guard(Action_id =:= ~"w", {error, {invalid_button, Action_id, ~"action id 'w' is reserved for the widget namespace"}}, fun() ->
            Data = callback_data(Dialog_id, Window_id, Action_id, Arg),
            Bytes = erlang:byte_size(Data),
            gleam@bool:guard(Bytes > 64, {error, {invalid_button, Action_id, <<<<<<"callback data is "/utf8, (erlang:integer_to_binary(Bytes))/binary>>/binary, " bytes, max is "/utf8>>/binary, (erlang:integer_to_binary(64))/binary>>}}, fun() ->
                {ok, Data}
            end)
        end)
    end).

-spec build_button(binary(), binary(), telega@dialog@types:dialog_button()) -> {ok, telega@model@types:inline_keyboard_button()} | {error, render_error()}.
build_button(Dialog_id, Window_id, Button) ->
    case Button of
        {action_button, Text, Action_id} ->
            gleam@result:'try'(pack_callback_data(Dialog_id, Window_id, Action_id, none), fun(Data) ->
                {ok, telega@keyboard:inline_raw_callback_button(Text, Data)}
            end);

        {action_arg_button, Text@1, Action_id@1, Arg} ->
            gleam@result:'try'(pack_callback_data(Dialog_id, Window_id, Action_id@1, {some, Arg}), fun(Data) ->
                {ok, telega@keyboard:inline_raw_callback_button(Text@1, Data)}
            end);

        {url_button, Text@2, Url} ->
            {ok, telega@keyboard:inline_url_button(Text@2, Url)};

        {web_app_button, Text@3, Url@1} ->
            {ok, telega@keyboard:inline_web_app_button(Text@3, Url@1)};

        {noop_button, Text@4} ->
            {ok, telega@keyboard:inline_copy_text_button(Text@4, Text@4)}
    end.

-spec build_markup(binary(), binary(), list(list(telega@dialog@types:dialog_button()))) -> {ok, gleam@option:option(telega@model@types:inline_keyboard_markup())} | {error, render_error()}.
-doc(~" Build the inline keyboard for a window, generating callback data by the
 `dlg:<dialog>:<window>:<action>[:<arg>]` scheme and validating the 64-byte
 limit and reserved characters per button.").
build_markup(Dialog_id, Window_id, Buttons) ->
    case Buttons of
        [] ->
            {ok, none};

        _ ->
            gleam@result:'try'(gleam@list:try_map(Buttons, fun(Row) ->
                gleam@list:try_map(Row, fun(Button) ->
                    build_button(Dialog_id, Window_id, Button)
                end)
            end), fun(Rows) ->
                {ok, {some, {inline_keyboard_markup, Rows, none}}}
            end)
    end.

-spec render_window(telega@context:context(any(), any(), any()), integer(), gleam@option:option({integer(), message_kind()}), binary(), binary(), telega@dialog@types:rendered_window(), boolean()) -> {ok, {integer(), message_kind()}} | {error, render_error()}.
-doc(~" Render a window into the live dialog message following the edit-or-send
 strategy matrix (see the module doc): send when there is no message yet,
 edit when the kind is unchanged, delete-and-resend when it changed. Edits
 fall back to a fresh send when the old message is gone. Returns the id
 and kind of the live message.").
render_window(Ctx, Chat_id, Message, Dialog_id, Window_id, Window, Resend) ->
    gleam@result:'try'(build_markup(Dialog_id, Window_id, erlang:element(3, Window)), fun(Markup) ->
        {Text, Parse_mode} = telega@format:render(erlang:element(2, Window)),
        Parse_mode@1 = telega@format:parse_mode_to_string(Parse_mode),
        Send_text = fun() ->
            _pipe = send_window(Ctx, Chat_id, Text, Parse_mode@1, Markup),
            gleam@result:map(_pipe, fun(Id) ->
                {Id, text_message}
            end)
        end,
        Send_media = fun(Media) ->
            _pipe = send_media_window(Ctx, Chat_id, Media, Text, Parse_mode@1, Markup),
            gleam@result:map(_pipe, fun(Id) ->
                {Id, media_message}
            end)
        end,
        Message@1 = case {Resend, Message} of
            {true, {some, {Message_id, _}}} ->
                delete_best_effort(Ctx, Chat_id, Message_id),
                none;

            {_, Message@2} ->
                Message@2
        end,
        case {Message@1, erlang:element(4, Window)} of
            {none, none} ->
                Send_text();

            {none, {some, Media}} ->
                Send_media(Media);

            {{some, {Message_id@1, text_message}}, none} ->
                _pipe = edit_window(Ctx, Chat_id, Message_id@1, Text, Parse_mode@1, Markup),
                or_send_fallback(_pipe, Message_id@1, text_message, Send_text);

            {{some, {Message_id@2, media_message}}, {some, Media@1}} ->
                _pipe@1 = edit_media_window(Ctx, Chat_id, Message_id@2, Media@1, Text, Parse_mode@1, Markup),
                or_send_fallback(_pipe@1, Message_id@2, media_message, fun() ->
                    Send_media(Media@1)
                end);

            {{some, {Message_id@3, text_message}}, {some, Media@2}} ->
                delete_best_effort(Ctx, Chat_id, Message_id@3),
                Send_media(Media@2);

            {{some, {Message_id@4, media_message}}, none} ->
                delete_best_effort(Ctx, Chat_id, Message_id@4),
                Send_text()
        end
    end).

-spec remove_keyboard(telega@context:context(any(), any(), any()), integer(), integer()) -> {ok, nil} | {error, telega@error:telega_error()}.
-doc(~" Remove the inline keyboard from the live dialog message (used on `Done`).
 Best effort: failures are reported but callers usually ignore them.").
remove_keyboard(Ctx, Chat_id, Message_id) ->
    _pipe = telega@api:edit_message_reply_markup(erlang:element(5, erlang:element(4, Ctx)), {edit_message_reply_markup_parameters, telega@update:business_connection_id(erlang:element(3, Ctx)), {some, {int, Chat_id}}, {some, Message_id}, none, none}),
    gleam@result:replace(_pipe, nil).

-spec callback_prefix(binary()) -> binary().
-doc(~" What every payload of one dialog starts with.").
callback_prefix(Dialog_id) ->
    <<<<(telega@keyboard:callback_data_prefix(callback_codec()))/binary, Dialog_id/binary>>/binary, ":"/utf8>>.

-spec describe_error(render_error()) -> binary().
-doc(false).
describe_error(Error) ->
    case Error of
        {api_error, Api_error} ->
            telega@error:to_string(Api_error);

        {invalid_button, Action_id, Reason} ->
            <<<<<<"invalid button '"/utf8, Action_id/binary>>/binary, "': "/utf8>>/binary, Reason/binary>>
    end.

