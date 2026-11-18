-module(telega@api).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([set_webhook/2, get_webhook_info/1, delete_webhook/1, delete_webhook_and_drop_updates/1, log_out/1, close/1, send_message/2, send_dice/2, get_me/1, answer_callback_query/2, forward_message/2, get_updates/2, forward_messages/2, copy_message/2, copy_messages/2, send_photo/2, send_photo_bytes/7, send_ephemeral_photo_bytes/8, send_audio/2, send_document/2, send_video/2, send_animation/2, send_voice/2, send_video_note/2, send_media_group/2, send_media_group_files/3, send_location/2, send_venue/2, send_contact/2, send_poll/2, send_chat_action/2, set_message_reaction/2, get_user_profile_photos/2, get_user_profile_audios/2, set_my_profile_photo/2, remove_my_profile_photo/1, edit_message_text/2, edit_message_caption/2, edit_message_media/2, edit_message_live_location/2, stop_message_live_location/2, edit_message_reply_markup/2, stop_poll/2, delete_message/2, delete_messages/2, get_available_gifts/1, send_gift/2, gift_premium/2, verify_user/2, verify_chat/2, remove_user_verification/2, remove_chat_verification/2, read_business_message/2, delete_business_messages/2, set_business_account_username/2, set_business_account_bio/2, set_business_account_name/2, set_business_account_profile_photo/2, remove_business_account_profile_photo/2, set_business_account_gift_settings/2, get_business_account_star_balance/2, transfer_business_account_stars/2, get_business_account_gifts/2, convert_gift_to_stars/2, upgrade_gift/2, transfer_gift/2, post_business_story/2, edit_story/2, delete_story/2, get_chat/2, get_file/2, ban_chat_member/2, unban_chat_member/2, restrict_chat_member/2, promote_chat_member/2, set_chat_administrator_custom_title/2, ban_chat_sender_chat/2, unban_chat_sender_chat/2, set_chat_permissions/2, export_chat_invite_link/2, create_chat_invite_link/2, edit_chat_invite_link/2, create_chat_subscription_invite_link/2, edit_chat_subscription_invite_link/2, revoke_chat_invite_link/2, approve_chat_join_request/2, decline_chat_join_request/2, set_chat_photo/2, delete_chat_photo/2, set_chat_title/2, set_chat_description/2, pin_chat_message/2, unpin_chat_message/2, unpin_all_chat_messages/2, leave_chat/2, get_chat_administrators/2, get_chat_member_count/2, get_chat_member/2, set_chat_sticker_set/2, delete_chat_sticker_set/2, get_forum_topic_icon_stickers/1, create_forum_topic/2, edit_forum_topic/2, close_forum_topic/2, reopen_forum_topic/2, delete_forum_topic/2, unpin_all_forum_topic_pinned_messages/2, edit_general_forum_topic/2, close_general_forum_topic/2, reopen_general_forum_topic/2, hide_general_forum_topic/2, unhide_general_forum_topic/2, unpin_all_general_forum_topic_messages/2, get_user_chat_boosts/2, get_business_connection/2, set_my_commands/3, delete_my_commands/2, get_my_commands/2, set_my_name/2, get_my_name/2, set_my_description/2, get_my_description/2, set_my_short_description/2, get_my_short_description/2, set_chat_menu_button/2, get_chat_menu_button/2, set_my_default_administrator_rights/2, get_my_default_administrator_rights/2, send_sticker/2, get_sticker_set/2, get_custom_emoji_stickers/2, upload_sticker_file/2, create_new_sticker_set/2, add_sticker_to_set/2, set_sticker_position_in_set/2, delete_sticker_from_set/2, replace_sticker_in_set/2, set_sticker_emoji_list/2, set_sticker_keywords/2, set_sticker_mask_position/2, set_sticker_set_title/2, set_sticker_set_thumbnail/2, set_custom_emoji_sticker_set_thumbnail/2, delete_sticker_set/2, answer_inline_query/2, send_invoice/2, send_paid_media/2, create_invoice_link/2, answer_shipping_query/2, answer_pre_checkout_query/2, get_star_transactions/2, refund_star_payment/2, edit_user_star_subscription/2, send_game/2, set_game_score/2, get_game_high_scores/2, send_message_draft/2, get_user_gifts/2, get_chat_gifts/2, repost_story/2, answer_guest_query/2, delete_message_reaction/2, delete_all_message_reactions/2, send_live_photo/2, get_managed_bot_access_settings/2, set_managed_bot_access_settings/2, get_user_personal_chat_messages/2, send_rich_message/2, send_rich_message_draft/2, delete_ephemeral_message/2, edit_ephemeral_message_text/2, edit_ephemeral_message_caption/2, edit_ephemeral_message_media/2, edit_ephemeral_message_reply_markup/2, answer_chat_join_request_query/2, send_chat_join_request_web_app/2, set_user_emoji_status/2, save_prepared_inline_message/2, get_my_star_balance/1, send_checklist/2, edit_message_checklist/2, set_passport_data_errors/2, approve_suggested_post/2, decline_suggested_post/2, answer_web_app_query/2, save_prepared_keyboard_button/2, set_chat_member_tag/2, get_managed_bot_token/2, replace_managed_bot_token/2]).
-export_type([api_response/1, attachment/0]).
-moduledoc(~" This module provides an interface for interacting with the Telegram Bot API.
 It will be useful if you want to interact with the Telegram Bot API directly, without running a bot.
 But it will be more convenient to use the `reply` module in bot handlers.").

-type api_response(ABCC) :: {api_success_response, boolean(), ABCC} | {api_error_response, boolean(), integer(), binary(), gleam@option:option(telega@model@types:response_parameters())}.

-type attachment() :: {attachment, binary(), binary(), binary(), bitstring()}.

-spec response_decoder(gleam@dynamic@decode:decoder(ABSA)) -> gleam@dynamic@decode:decoder(api_response(ABSA)).
response_decoder(Result_decoder) ->
    gleam@dynamic@decode:field(~"ok", {decoder, fun gleam@dynamic@decode:decode_bool/1}, fun(Ok) ->
        case Ok of
            true ->
                gleam@dynamic@decode:field(~"result", Result_decoder, fun(Result) ->
                    gleam@dynamic@decode:success({api_success_response, Ok, Result})
                end);

            false ->
                gleam@dynamic@decode:field(~"error_code", {decoder, fun gleam@dynamic@decode:decode_int/1}, fun(Error_code) ->
                    gleam@dynamic@decode:field(~"description", {decoder, fun gleam@dynamic@decode:decode_string/1}, fun(Description) ->
                        gleam@dynamic@decode:optional_field(~"parameters", none, gleam@dynamic@decode:optional(telega@model@decoder:response_parameters_decoder()), fun(Parameters) ->
                            gleam@dynamic@decode:success({api_error_response, Ok, Error_code, Description, Parameters})
                        end)
                    end)
                end)
        end
    end).

-spec map_response({ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()}, gleam@dynamic@decode:decoder(ABRW)) -> {ok, ABRW} | {error, telega@error:telega_error()}.
map_response(Response, Result_decoder) ->
    gleam@result:'try'(Response, fun(Response@1) ->
        _pipe = gleam@json:parse(erlang:element(4, Response@1), response_decoder(Result_decoder)),
        _pipe@1 = gleam@result:map_error(_pipe, fun(_value) ->
            {json_decode_error, _value}
        end),
        gleam@result:'try'(_pipe@1, fun(Response@2) ->
            case Response@2 of
                {api_success_response, _, Result} ->
                    {ok, Result};

                {api_error_response, _, Error_code, Description, Parameters} ->
                    {error, {telegram_api_error, Error_code, Description, Parameters}}
            end
        end)
    end).

-spec set_webhook(telega@client:telegram_client(), telega@model@types:set_webhook_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Set the webhook URL using [setWebhook](https://core.telegram.org/bots/api#setwebhook) API.

 **Official reference:** https://core.telegram.org/bots/api#setwebhook").
set_webhook(Client, Parameters) ->
    Body = telega@model@encoder:encode_set_webhook_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setWebhook", gleam@json:to_string(Body)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec get_webhook_info(telega@client:telegram_client()) -> {ok, telega@model@types:webhook_info()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to get current webhook status.

 **Official reference:** https://core.telegram.org/bots/api#getwebhookinfo").
get_webhook_info(Client) ->
    _pipe = telega@client:new_get_request(Client, ~"getWebhookInfo", none),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:webhook_info_decoder()).

-spec delete_webhook(telega@client:telegram_client()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to remove webhook integration if you decide to switch back to [getUpdates](https://core.telegram.org/bots/api#getupdates).

 **Official reference:** https://core.telegram.org/bots/api#deletewebhook").
delete_webhook(Client) ->
    _pipe = telega@client:new_get_request(Client, ~"deleteWebhook", none),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec delete_webhook_and_drop_updates(telega@client:telegram_client()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" The same as [delete_webhook](#delete_webhook) but also drops all pending updates.").
delete_webhook_and_drop_updates(Client) ->
    _pipe = telega@client:new_get_request(Client, ~"deleteWebhook", {some, [{~"drop_pending_updates", ~"true"}]}),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec log_out(telega@client:telegram_client()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to log out from the cloud Bot API server before launching the bot locally.
 You **must** log out the bot before running it locally, otherwise there is no guarantee that the bot will receive updates.
 After a successful call, you can immediately log in on a local server, but will not be able to log in back to the cloud Bot API server for 10 minutes.

 **Official reference:** https://core.telegram.org/bots/api#logout").
log_out(Client) ->
    _pipe = telega@client:new_get_request(Client, ~"logOut", none),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec close(telega@client:telegram_client()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to close the bot instance before moving it from one local server to another.
 You need to delete the webhook before calling this method to ensure that the bot isn't launched again after server restart.
 The method will return error 429 in the first 10 minutes after the bot is launched.

 **Official reference:** https://core.telegram.org/bots/api#close").
close(Client) ->
    _pipe = telega@client:new_get_request(Client, ~"close", none),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec send_message(telega@client:telegram_client(), telega@model@types:send_message_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send text messages with additional parameters.

 **Official reference:** https://core.telegram.org/bots/api#sendmessage").
send_message(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_message_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendMessage", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec send_dice(telega@client:telegram_client(), telega@model@types:send_dice_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send an animated emoji that will display a random value.

 **Official reference:** https://core.telegram.org/bots/api#senddice").
send_dice(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_dice_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendDice", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec get_me(telega@client:telegram_client()) -> {ok, telega@model@types:user()} | {error, telega@error:telega_error()}.
-doc(~" A simple method for testing your bot's authentication token.

 **Official reference:** https://core.telegram.org/bots/api#getme").
get_me(Client) ->
    _pipe = telega@client:new_get_request(Client, ~"getMe", none),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:user_decoder()).

-spec answer_callback_query(telega@client:telegram_client(), telega@model@types:answer_callback_query_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send answers to callback queries sent from [inline keyboards](https://core.telegram.org/bots/features#inline-keyboards).
 The answer will be displayed to the user as a notification at the top of the chat screen or as an alert.
 On success, _True_ is returned.

 **Official reference:** https://core.telegram.org/bots/api#answercallbackquery").
answer_callback_query(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_answer_callback_query_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"answerCallbackQuery", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec forward_message(telega@client:telegram_client(), telega@model@types:forward_message_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to forward messages of any kind. Service messages and messages with protected content can't be forwarded.
 On success, the sent Message is returned.

 **Official reference:** https://core.telegram.org/bots/api#forwardmessage").
forward_message(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_forward_message_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"forwardMessage", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec get_updates(telega@client:telegram_client(), gleam@option:option(telega@model@types:get_updates_parameters())) -> {ok, list(telega@model@types:update())} | {error, telega@error:telega_error()}.
-doc(~" Use this method to receive incoming updates using long polling ([wiki](https://en.wikipedia.org/wiki/Push_technology#Long_polling)).

 > Notes
 > 1. This method will not work if an outgoing webhook is set up.
 > 2. In order to avoid getting duplicate updates, recalculate offset after each server response.

 **Official reference:** https://core.telegram.org/bots/api#getupdates").
get_updates(Client, Parameters) ->
    Query = case Parameters of
        {some, Params} ->
            {some, telega@model@encoder:encode_get_updates_parameters_as_query(Params)};

        none ->
            none
    end,
    _pipe = telega@client:new_get_request(Client, ~"getUpdates", Query),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, gleam@dynamic@decode:list(telega@model@decoder:lenient_update_decoder())).

-spec forward_messages(telega@client:telegram_client(), telega@model@types:forward_messages_parameters()) -> {ok, list(telega@model@types:message_id())} | {error, telega@error:telega_error()}.
-doc(~" Use this method to forward multiple messages of any kind. If some of the specified messages can't be found or forwarded, they are skipped. Service messages and messages with protected content can't be forwarded. Album grouping is kept for forwarded messages. On success, an array of [MessageId](https://core.telegram.org/bots/api#messageid) of the sent messages is returned.

 **Official reference:** https://core.telegram.org/bots/api#forwardmessages").
forward_messages(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_forward_messages_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"forwardMessages", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, gleam@dynamic@decode:list(telega@model@decoder:message_id_decoder())).

-spec copy_message(telega@client:telegram_client(), telega@model@types:copy_message_parameters()) -> {ok, telega@model@types:message_id()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to copy messages of any kind. Service messages, paid media messages, giveaway messages, giveaway winners messages, and invoice messages can't be copied. A quiz [poll](https://core.telegram.org/bots/api#poll) can be copied only if the value of the field correct_option_id is known to the bot. The method is analogous to the method [forwardMessage](https://core.telegram.org/bots/api#forwardmessage), but the copied message doesn't have a link to the original message. Returns the [MessageId](https://core.telegram.org/bots/api#messageid) of the sent message on success.

 **Official reference:** https://core.telegram.org/bots/api#copymessage").
copy_message(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_copy_message_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"copyMessage", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_id_decoder()).

-spec copy_messages(telega@client:telegram_client(), telega@model@types:copy_messages_parameters()) -> {ok, list(telega@model@types:message_id())} | {error, telega@error:telega_error()}.
-doc(~" Use this method to copy messages of any kind. If some of the specified messages can't be found or copied, they are skipped. Service messages, paid media messages, giveaway messages, giveaway winners messages, and invoice messages can't be copied. A quiz [poll](https://core.telegram.org/bots/api#poll) can be copied only if the value of the field correct_option_id is known to the bot. The method is analogous to the method [forwardMessage](https://core.telegram.org/bots/api#forwardmessage), but the copied message doesn't have a link to the original message. Returns the [MessageId](https://core.telegram.org/bots/api#messageid) of the sent message on success.

 **Official reference:** https://core.telegram.org/bots/api#copymessages").
copy_messages(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_copy_messages_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"copyMessages", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, gleam@dynamic@decode:list(telega@model@decoder:message_id_decoder())).

-spec send_photo(telega@client:telegram_client(), telega@model@types:send_photo_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send photos. On success, the sent [Message](https://core.telegram.org/bots/api#message) is returned.

 **Official reference:** https://core.telegram.org/bots/api#sendphoto").
send_photo(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_photo_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendPhoto", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec do_send_photo_bytes(telega@client:telegram_client(), binary(), bitstring(), binary(), binary(), gleam@option:option(binary()), gleam@option:option(binary()), gleam@option:option(telega@model@types:ephemeral_message_parameters())) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
do_send_photo_bytes(Client, Chat_id, Content, Filename, Content_type, Caption, Parse_mode, Ephemeral) ->
    Parts = begin
        _pipe = [{some, {field_part, ~"chat_id", Chat_id}}, gleam@option:map(Caption, fun(C) ->
            {field_part, ~"caption", C}
        end), gleam@option:map(Parse_mode, fun(M) ->
            {field_part, ~"parse_mode", M}
        end), gleam@option:map(Ephemeral, fun(Parameters) ->
            {field_part, ~"ephemeral_message_parameters", gleam@json:to_string(telega@model@encoder:encode_ephemeral_message_parameters(Parameters))}
        end), {some, {file_part, ~"photo", Filename, Content_type, Content}}],
        gleam@list:filter_map(_pipe, fun(_capture) ->
            gleam@option:to_result(_capture, nil)
        end)
    end,
    Boundary = telega@internal@multipart:new_boundary(),
    _pipe@1 = telega@client:fetch_multipart(Client, ~"sendPhoto", telega@internal@multipart:content_type_header(Boundary), telega@internal@multipart:encode(Boundary, Parts)),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec send_photo_bytes(telega@client:telegram_client(), binary(), bitstring(), binary(), binary(), gleam@option:option(binary()), gleam@option:option(binary())) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Send a photo by uploading raw bytes (`multipart/form-data`), rather than by
 `file_id`/URL. Telegram answers with a `Message` whose largest `PhotoSize`
 carries the freshly-minted `file_id` — cache it and later sends of the same
 image can go back through `send_photo` as a plain JSON call.

 The upload rides `client.fetch_multipart`, so it shares the one request
 queue and 429-retry path with every other call. Requires a `FetchBitsClient`
 (adapters like `telega_httpc` configure one).

 **Official reference:** https://core.telegram.org/bots/api#sendphoto").
send_photo_bytes(Client, Chat_id, Content, Filename, Content_type, Caption, Parse_mode) ->
    do_send_photo_bytes(Client, Chat_id, Content, Filename, Content_type, Caption, Parse_mode, none).

-spec send_ephemeral_photo_bytes(telega@client:telegram_client(), binary(), bitstring(), binary(), binary(), gleam@option:option(binary()), gleam@option:option(binary()), telega@model@types:ephemeral_message_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Send a photo by uploading raw bytes as an ephemeral message — a group-chat
 message only `ephemeral.receiver_user_id` sees (Bot API 10.3).

 The byte-upload sibling of `send_photo` with
 `ephemeral_message_parameters` set; build the parameters with
 `types.new_ephemeral_message_parameters` or `reply.ephemeral_parameters`.
 Everything else matches `send_photo_bytes`.

 **Official reference:** https://core.telegram.org/bots/api#sendphoto").
send_ephemeral_photo_bytes(Client, Chat_id, Content, Filename, Content_type, Caption, Parse_mode, Ephemeral) ->
    do_send_photo_bytes(Client, Chat_id, Content, Filename, Content_type, Caption, Parse_mode, {some, Ephemeral}).

-spec send_audio(telega@client:telegram_client(), telega@model@types:send_audio_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send audio files, if you want Telegram clients to display them in the music player. Your audio must be in the .MP3 or .M4A format. On success, the sent [Message](https://core.telegram.org/bots/api#message) is returned. Bots can currently send audio files of up to 50 MB in size, this limit may be changed in the future.

 For sending voice messages, use the [sendVoice](https://core.telegram.org/bots/api#sendvoice) method instead.

 **Official reference:** https://core.telegram.org/bots/api#sendaudio").
send_audio(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_audio_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendAudio", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec send_document(telega@client:telegram_client(), telega@model@types:send_document_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send general files. On success, the sent [Message](https://core.telegram.org/bots/api#message) is returned. Bots can currently send files of any type of up to 50 MB in size, this limit may be changed in the future.

 **Official reference:** https://core.telegram.org/bots/api#senddocument").
send_document(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_document_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendDocument", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec send_video(telega@client:telegram_client(), telega@model@types:send_video_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send video files, Telegram clients support MPEG4 videos (other formats may be sent as Document). On success, the sent [Message](https://core.telegram.org/bots/api#message) is returned. Bots can currently send video files of up to 50 MB in size, this limit may be changed in the future.

 **Official reference:** https://core.telegram.org/bots/api#sendvideo").
send_video(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_video_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendVideo", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec send_animation(telega@client:telegram_client(), telega@model@types:send_animation_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send animation files (GIF or H.264/MPEG-4 AVC video without sound). On success, the sent [Message](https://core.telegram.org/bots/api#message) is returned. Bots can currently send animation files of up to 50 MB in size, this limit may be changed in the future.

 **Official reference:** https://core.telegram.org/bots/api#sendanimation").
send_animation(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_animation_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendAnimation", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec send_voice(telega@client:telegram_client(), telega@model@types:send_voice_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send audio files, if you want Telegram clients to display the file as a playable voice message. For this to work, your audio must be in an .ogg file encoded with OPUS (other formats may be sent as Audio or Document). On success, the sent [Message](https://core.telegram.org/bots/api#message) is returned. Bots can currently send voice messages of up to 50 MB in size, this limit may be changed in the future.

 **Official reference:** https://core.telegram.org/bots/api#sendvoice").
send_voice(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_voice_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendVoice", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec send_video_note(telega@client:telegram_client(), telega@model@types:send_video_note_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send video messages. On success, the sent [Message](https://core.telegram.org/bots/api#message) is returned.

 **Official reference:** https://core.telegram.org/bots/api#sendvideonote").
send_video_note(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_video_note_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendVideoNote", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec send_media_group(telega@client:telegram_client(), telega@model@types:send_media_group_parameters()) -> {ok, list(telega@model@types:message())} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send a group of photos, videos, documents or audio files as an album. Documents and audio files can be only grouped in an album with the first item having a filename. On success, an array of the sent Messages is returned.

 **Official reference:** https://core.telegram.org/bots/api#sendmediagroup").
send_media_group(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_media_group_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendMediaGroup", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:messages_array_decoder()).

-spec bool_value(boolean()) -> binary().
bool_value(Value) ->
    case Value of
        true ->
            ~"true";

        false ->
            ~"false"
    end.

-spec int_or_string_value(telega@model@types:int_or_string()) -> binary().
int_or_string_value(Value) ->
    case Value of
        {int, Value@1} ->
            erlang:integer_to_binary(Value@1);

        {str, Value@2} ->
            Value@2
    end.

-spec send_media_group_files(telega@client:telegram_client(), telega@model@types:send_media_group_parameters(), list(attachment())) -> {ok, list(telega@model@types:message())} | {error, telega@error:telega_error()}.
-doc(~" Send an album whose items include attached files, as
 `multipart/form-data`.

 The album JSON refers to each attachment by its `attach://<field_name>`
 name; the bytes ride along in the same request under that field. Reading
 local files is the caller's job — `media_group.send` does it for you.

 **Official reference:** https://core.telegram.org/bots/api#sendmediagroup").
send_media_group_files(Client, Parameters, Files) ->
    Media_json = begin
        _pipe = gleam@json:array(erlang:element(5, Parameters), fun telega@model@encoder:encode_input_media/1),
        gleam@json:to_string(_pipe)
    end,
    Fields = begin
        _pipe@1 = [{some, {field_part, ~"chat_id", int_or_string_value(erlang:element(2, Parameters))}}, {some, {field_part, ~"media", Media_json}}, gleam@option:map(erlang:element(3, Parameters), fun(Id) ->
            {field_part, ~"business_connection_id", Id}
        end), gleam@option:map(erlang:element(4, Parameters), fun(Id) ->
            {field_part, ~"message_thread_id", erlang:integer_to_binary(Id)}
        end), gleam@option:map(erlang:element(6, Parameters), fun(V) ->
            {field_part, ~"disable_notification", bool_value(V)}
        end), gleam@option:map(erlang:element(7, Parameters), fun(V) ->
            {field_part, ~"protect_content", bool_value(V)}
        end), gleam@option:map(erlang:element(8, Parameters), fun(V) ->
            {field_part, ~"allow_paid_broadcast", bool_value(V)}
        end), gleam@option:map(erlang:element(9, Parameters), fun(Id) ->
            {field_part, ~"message_effect_id", Id}
        end), gleam@option:map(erlang:element(10, Parameters), fun(P) ->
            {field_part, ~"reply_parameters", gleam@json:to_string(telega@model@encoder:encode_reply_parameters(P))}
        end)],
        gleam@list:filter_map(_pipe@1, fun(_capture) ->
            gleam@option:to_result(_capture, nil)
        end)
    end,
    Attachments = gleam@list:map(Files, fun(F) ->
        {file_part, erlang:element(2, F), erlang:element(3, F), erlang:element(4, F), erlang:element(5, F)}
    end),
    Boundary = telega@internal@multipart:new_boundary(),
    _pipe@2 = telega@client:fetch_multipart(Client, ~"sendMediaGroup", telega@internal@multipart:content_type_header(Boundary), telega@internal@multipart:encode(Boundary, lists:append(Fields, Attachments))),
    map_response(_pipe@2, telega@model@decoder:messages_array_decoder()).

-spec send_location(telega@client:telegram_client(), telega@model@types:send_location_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send point on the map. On success, the sent [Message](https://core.telegram.org/bots/api#message) is returned.

 **Official reference:** https://core.telegram.org/bots/api#sendlocation").
send_location(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_location_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendLocation", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec send_venue(telega@client:telegram_client(), telega@model@types:send_venue_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send information about a venue. On success, the sent [Message](https://core.telegram.org/bots/api#message) is returned.

 **Official reference:** https://core.telegram.org/bots/api#sendvenue").
send_venue(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_venue_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendVenue", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec send_contact(telega@client:telegram_client(), telega@model@types:send_contact_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send phone contacts. On success, the sent [Message](https://core.telegram.org/bots/api#message) is returned.

 **Official reference:** https://core.telegram.org/bots/api#sendcontact").
send_contact(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_contact_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendContact", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec send_poll(telega@client:telegram_client(), telega@model@types:send_poll_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send a native poll. On success, the sent [Message](https://core.telegram.org/bots/api#message) is returned.

 **Official reference:** https://core.telegram.org/bots/api#sendpoll").
send_poll(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_poll_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendPoll", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec send_chat_action(telega@client:telegram_client(), telega@model@types:send_chat_action_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method when you need to tell the user that something is happening on the bot's side. The status is set for 5 seconds or less (when a message arrives from your bot, Telegram clients clear its typing status). Returns True on success.

 > Example: The [ImageBot](https://t.me/imagebot) needs some time to process a request and upload the image. Instead of sending a text message along the lines of \"Retrieving image, please wait...\", the bot may use [sendChatAction](https://core.telegram.org/bots/api#sendchataction) with action = upload_photo. The user will see a \"sending photo\" status for the bot.

 We only recommend using this method when a response from the bot will take a noticeable amount of time to arrive.

 **Official reference:** https://core.telegram.org/bots/api#sendchataction").
send_chat_action(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_chat_action_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendChatAction", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec set_message_reaction(telega@client:telegram_client(), telega@model@types:set_message_reaction_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to change the chosen reactions on a message. Service messages of some types can't be reacted to. Automatically forwarded messages from a channel to its discussion group have the same available reactions as messages in the channel. Bots can't use paid reactions. Returns _True_ on success.

 **Official reference:** https://core.telegram.org/bots/api#setmessagereaction").
set_message_reaction(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_message_reaction_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setMessageReaction", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec get_user_profile_photos(telega@client:telegram_client(), telega@model@types:get_user_profile_photos_parameters()) -> {ok, telega@model@types:user_profile_photos()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to get a list of profile pictures for a user. Returns a [UserProfilePhotos](https://core.telegram.org/bots/api#userprofilephotos) object.

 **Official reference:** https://core.telegram.org/bots/api#getuserprofilephotos").
get_user_profile_photos(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_get_user_profile_photos_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"getUserProfilePhotos", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:user_profile_photos_decoder()).

-spec get_user_profile_audios(telega@client:telegram_client(), telega@model@types:get_user_profile_audios_parameters()) -> {ok, telega@model@types:user_profile_audios()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to get a list of profile audios of a user.

 **Official reference:** https://core.telegram.org/bots/api#getuserprofileaudios").
get_user_profile_audios(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_get_user_profile_audios_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"getUserProfileAudios", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:user_profile_audios_decoder()).

-spec set_my_profile_photo(telega@client:telegram_client(), telega@model@types:set_my_profile_photo_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to set the bot's profile photo. Returns True on success.

 **Official reference:** https://core.telegram.org/bots/api#setmyprofilephoto").
set_my_profile_photo(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_my_profile_photo_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setMyProfilePhoto", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec remove_my_profile_photo(telega@client:telegram_client()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to remove the bot's profile photo. Returns True on success.

 **Official reference:** https://core.telegram.org/bots/api#removemyprofilephoto").
remove_my_profile_photo(Client) ->
    _pipe = telega@client:new_post_request(Client, ~"removeMyProfilePhoto", ~"{}"),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec edit_message_text(telega@client:telegram_client(), telega@model@types:edit_message_text_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to edit text and game messages. On success, if the edited message is not an inline message, the edited [Message](https://core.telegram.org/bots/api#message) is returned, otherwise True is returned. Note that business messages that were not sent by the bot and do not contain an inline keyboard can only be edited within 48 hours from the time they were sent.

 **Official reference:** https://core.telegram.org/bots/api#editmessagetext").
edit_message_text(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_edit_message_text_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"editMessageText", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec edit_message_caption(telega@client:telegram_client(), telega@model@types:edit_message_caption_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to edit captions of messages. On success, if the edited message is not an inline message, the edited [Message](https://core.telegram.org/bots/api#message) is returned, otherwise True is returned. Note that business messages that were not sent by the bot and do not contain an inline keyboard can only be edited within 48 hours from the time they were sent.

 **Official reference:** https://core.telegram.org/bots/api#editmessagecaption").
edit_message_caption(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_edit_message_caption_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"editMessageCaption", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec edit_message_media(telega@client:telegram_client(), telega@model@types:edit_message_media_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to edit animation, audio, document, photo, or video messages, or to add media to text messages. If a message is part of a message album, then it can be edited only to an audio for audio albums, only to a document for document albums and to a photo or a video otherwise. When an inline message is edited, a new file can't be uploaded; use a previously uploaded file via its file_id or specify a URL. On success, if the edited message is not an inline message, the edited Message is returned, otherwise True is returned. Note that business messages that were not sent by the bot and do not contain an inline keyboard can only be edited within 48 hours from the time they were sent.

 **Official reference:** https://core.telegram.org/bots/api#editmessagemedia").
edit_message_media(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_edit_message_media_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"editMessageMedia", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec edit_message_live_location(telega@client:telegram_client(), telega@model@types:edit_message_live_location_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to edit live location messages. A location can be edited until its live_period expires or editing is explicitly disabled by a call to stopMessageLiveLocation. On success, if the edited message is not an inline message, the edited Message is returned, otherwise True is returned.

 **Official reference:** https://core.telegram.org/bots/api#editmessagelivelocation").
edit_message_live_location(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_edit_message_live_location_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"editMessageLiveLocation", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec stop_message_live_location(telega@client:telegram_client(), telega@model@types:stop_message_live_location_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to stop updating a live location message before live_period expires. On success, if the message is not an inline message, the edited Message is returned, otherwise True is returned.

 **Official reference:** https://core.telegram.org/bots/api#stopmessagelivelocation").
stop_message_live_location(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_stop_message_live_location_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"stopMessageLiveLocation", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec edit_message_reply_markup(telega@client:telegram_client(), telega@model@types:edit_message_reply_markup_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to edit only the reply markup of messages. On success, if the edited message is not an inline message, the edited Message is returned, otherwise True is returned. Note that business messages that were not sent by the bot and do not contain an inline keyboard can only be edited within 48 hours from the time they were sent.

 **Official reference:** https://core.telegram.org/bots/api#editmessagereplymarkup").
edit_message_reply_markup(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_edit_message_reply_markup_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"editMessageReplyMarkup", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec stop_poll(telega@client:telegram_client(), telega@model@types:stop_poll_parameters()) -> {ok, telega@model@types:poll()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to stop a poll which was sent by the bot. On success, the stopped Poll is returned.

 **Official reference:** https://core.telegram.org/bots/api#stoppoll").
stop_poll(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_stop_poll_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"stopPoll", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:poll_decoder()).

-spec delete_message(telega@client:telegram_client(), telega@model@types:delete_message_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to delete a message, including service messages, with the following limitations:
 - A message can only be deleted if it was sent less than 48 hours ago.
 - Service messages about a supergroup, channel, or forum topic creation can't be deleted.
 - A dice message in a private chat can only be deleted if it was sent more than 24 hours ago.
 - Bots can delete outgoing messages in private chats, groups, and supergroups.
 - Bots can delete incoming messages in private chats.
 - Bots granted can_post_messages permissions can delete outgoing messages in channels.
 - If the bot is an administrator of a group, it can delete any message there.
 - If the bot has can_delete_messages permission in a supergroup or a channel, it can delete any message there.
 Returns True on success.

 **Official reference:** https://core.telegram.org/bots/api#deletemessage").
delete_message(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_delete_message_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"deleteMessage", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec delete_messages(telega@client:telegram_client(), telega@model@types:delete_messages_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to delete multiple messages simultaneously. If some of the specified messages can't be found, they are skipped. Returns True on success.

 **Official reference:** https://core.telegram.org/bots/api#deletemessagessimultaneously").
delete_messages(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_delete_messages_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"deleteMessages", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec get_available_gifts(telega@client:telegram_client()) -> {ok, telega@model@types:gifts()} | {error, telega@error:telega_error()}.
-doc(~" Returns the list of gifts that can be sent by the bot to users and channel chats. Requires no parameters. Returns a Gifts object.

 **Official reference:** https://core.telegram.org/bots/api#getavailablegifts").
get_available_gifts(Client) ->
    _pipe = telega@client:new_get_request(Client, ~"getAvailableGifts", none),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:gifts_decoder()).

-spec send_gift(telega@client:telegram_client(), telega@model@types:send_gift_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Sends a gift to the given user or channel chat. The gift can't be converted to Telegram Stars by the receiver. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#sendgift").
send_gift(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_gift_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendGift", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec gift_premium(telega@client:telegram_client(), telega@model@types:gift_premium_subscription_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Gifts a Telegram Premium subscription to the given user. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#giftpremium").
gift_premium(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_gift_premium_subscription_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"giftPremiumSubscription", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec verify_user(telega@client:telegram_client(), telega@model@types:verify_user_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Verifies a user [on behalf of the organization](https://core.telegram.org/bots/api#verifyuser) which is represented by the bot. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#verifyuser").
verify_user(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_verify_user_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"verifyUser", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec verify_chat(telega@client:telegram_client(), telega@model@types:verify_chat_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Verifies a chat [on behalf of the organization](https://core.telegram.org/bots/api#verifychat) which is represented by the bot. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#verifychat").
verify_chat(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_verify_chat_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"verifyChat", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec remove_user_verification(telega@client:telegram_client(), telega@model@types:remove_user_verification_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Removes verification from a user who is currently verified [on behalf of the organization](https://core.telegram.org/bots/api#removeuserverification) represented by the bot. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#removeuserverification").
remove_user_verification(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_remove_user_verification_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"removeUserVerification", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec remove_chat_verification(telega@client:telegram_client(), telega@model@types:remove_chat_verification_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Removes verification from a chat that is currently verified [on behalf of the organization](https://core.telegram.org/bots/api#removechatverification) represented by the bot. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#removechatverification").
remove_chat_verification(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_remove_chat_verification_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"removeChatVerification", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec read_business_message(telega@client:telegram_client(), telega@model@types:read_business_message_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Marks incoming message as read on behalf of a business account. Requires the *can_read_messages* business bot right. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#readbusinessmessage").
read_business_message(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_read_business_message_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"readBusinessMessage", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec delete_business_messages(telega@client:telegram_client(), telega@model@types:delete_business_messages_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Delete messages on behalf of a business account. Requires the can_delete_sent_messages business bot right to delete messages sent by the bot itself, or the can_delete_all_messages business bot right to delete any message. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#deletebusinessmessages").
delete_business_messages(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_delete_business_messages_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"deleteBusinessMessages", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec set_business_account_username(telega@client:telegram_client(), telega@model@types:set_business_account_username_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Changes the username of a managed business account. Requires the can_change_username business bot right. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setbusinessaccountusername").
set_business_account_username(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_business_account_username_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setBusinessAccountUsername", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec set_business_account_bio(telega@client:telegram_client(), telega@model@types:set_business_account_bio_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Changes the bio of a managed business account. Requires the can_change_bio business bot right. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setbusinessaccountbio").
set_business_account_bio(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_business_account_bio_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setBusinessAccountBio", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec set_business_account_name(telega@client:telegram_client(), telega@model@types:set_business_account_name_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Changes the first and last name of a managed business account. Requires the can_change_name business bot right. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setbusinessaccountname").
set_business_account_name(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_business_account_name_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setBusinessAccountName", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec set_business_account_profile_photo(telega@client:telegram_client(), telega@model@types:set_business_account_profile_photo_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Changes the profile photo of a managed business account. Requires the *can_edit_profile_photo* business bot right. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setbusinessaccountprofilephoto").
set_business_account_profile_photo(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_business_account_profile_photo_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setBusinessAccountProfilePhoto", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec remove_business_account_profile_photo(telega@client:telegram_client(), telega@model@types:remove_business_account_profile_photo_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Removes the current profile photo of a managed business account. Requires the *can_edit_profile_photo* business bot right. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#removebusinessaccountprofilephoto").
remove_business_account_profile_photo(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_remove_business_account_profile_photo_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"removeBusinessAccountProfilePhoto", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec set_business_account_gift_settings(telega@client:telegram_client(), telega@model@types:set_business_account_gift_settings_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Changes the privacy settings pertaining to incoming gifts in a managed business account. Requires the *can_change_gift_settings* business bot right. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setbusinessaccountgiftsettings").
set_business_account_gift_settings(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_business_account_gift_settings_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setBusinessAccountGiftSettings", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec get_business_account_star_balance(telega@client:telegram_client(), telega@model@types:get_business_account_star_balance_parameters()) -> {ok, telega@model@types:star_amount()} | {error, telega@error:telega_error()}.
-doc(~" Returns the amount of Telegram Stars owned by a managed business account. Requires the can_view_gifts_and_stars business bot right. Returns [StarAmount](https://core.telegram.org/bots/api#staramount) on success.

 **Official reference:** https://core.telegram.org/bots/api#getbusinessaccountstarbalance").
get_business_account_star_balance(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_get_business_account_star_balance_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"getBusinessAccountStarBalance", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:star_amount_decoder()).

-spec transfer_business_account_stars(telega@client:telegram_client(), telega@model@types:transfer_business_account_stars_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Transfers Telegram Stars from the business account balance to the bot's balance. Requires the can_transfer_stars business bot right. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#transferbusinessaccountstars").
transfer_business_account_stars(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_transfer_business_account_stars_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"transferBusinessAccountStars", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec get_business_account_gifts(telega@client:telegram_client(), telega@model@types:get_business_account_gifts_parameters()) -> {ok, telega@model@types:owned_gifts()} | {error, telega@error:telega_error()}.
-doc(~" Returns the gifts received and owned by a managed business account. Requires the *can_view_gifts_and_stars* business bot right. Returns [OwnedGifts](https://core.telegram.org/bots/api#ownedgifts) on success.

 **Official reference:** https://core.telegram.org/bots/api#getbusinessaccountgifts").
get_business_account_gifts(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_get_business_account_gifts_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"getBusinessAccountGifts", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:owned_gifts_decoder()).

-spec convert_gift_to_stars(telega@client:telegram_client(), telega@model@types:convert_gift_to_stars_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Converts a given regular gift to Telegram Stars. Requires the *can_convert_gifts_to_stars* business bot right. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#convertgifttostars").
convert_gift_to_stars(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_convert_gift_to_stars_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"convertGiftToStars", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec upgrade_gift(telega@client:telegram_client(), telega@model@types:upgrade_gift_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Upgrades a given regular gift to a unique gift. Requires the *can_transfer_and_upgrade_gifts* business bot right. Additionally requires the *can_transfer_stars* business bot right if the upgrade is paid. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#upgradegift").
upgrade_gift(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_upgrade_gift_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"upgradeGift", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec transfer_gift(telega@client:telegram_client(), telega@model@types:transfer_gift_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Transfers an owned unique gift to another user. Requires the *can_transfer_and_upgrade_gifts* business bot right. Requires *can_transfer_stars* business bot right if the transfer is paid. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#transfergift").
transfer_gift(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_transfer_gift_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"transferGift", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec post_business_story(telega@client:telegram_client(), telega@model@types:post_story_parameters()) -> {ok, telega@model@types:story()} | {error, telega@error:telega_error()}.
-doc(~" Posts a story on behalf of a managed business account. Requires the *can_manage_stories* business bot right. Returns [Story](https://core.telegram.org/bots/api#story) on success.

 **Official reference:** https://core.telegram.org/bots/api#poststory").
post_business_story(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_post_story_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"postStory", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:story_decoder()).

-spec edit_story(telega@client:telegram_client(), telega@model@types:edit_story_parameters()) -> {ok, telega@model@types:story()} | {error, telega@error:telega_error()}.
-doc(~" Edits a story previously posted by the bot on behalf of a managed business account. Requires the *can_manage_stories* business bot right. Returns [Story](https://core.telegram.org/bots/api#story) on success.

 **Official reference:** https://core.telegram.org/bots/api#editstory").
edit_story(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_edit_story_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"editStory", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:story_decoder()).

-spec delete_story(telega@client:telegram_client(), telega@model@types:delete_story_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Deletes a story previously posted by the bot on behalf of a managed business account. Requires the can_manage_stories business bot right. Returns True on success.

 **Official reference:** https://core.telegram.org/bots/api#deletestory").
delete_story(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_delete_story_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"deleteStory", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec get_chat(telega@client:telegram_client(), binary()) -> {ok, telega@model@types:chat_full_info()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to get up-to-date information about the chat. Returns a [ChatFullInfo](https://core.telegram.org/bots/api#chatfullinfo) object on success.

 **Official reference:** https://core.telegram.org/bots/api#getchat").
get_chat(Client, Chat_id) ->
    _pipe = telega@client:new_get_request(Client, ~"getChat", {some, [{~"chat_id", Chat_id}]}),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:chat_full_info_decoder()).

-spec get_file(telega@client:telegram_client(), binary()) -> {ok, telega@model@types:file()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to get basic information about a file and prepare it for downloading. For the moment, bots can download files of up to 20MB in size. On success, a File object is returned. The file can then be downloaded via the link `https://api.telegram.org/file/bot<token>/<file_path>`, where `<file_path>` is taken from the response. It is guaranteed that the link will be valid for at least 1 hour. When the link expires, a new one can be requested by calling getFile again.

 **Official reference:** https://core.telegram.org/bots/api#getfile").
get_file(Client, File_id) ->
    _pipe = telega@client:new_get_request(Client, ~"getFile", {some, [{~"file_id", File_id}]}),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:file_decoder()).

-spec ban_chat_member(telega@client:telegram_client(), telega@model@types:ban_chat_member_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to ban a user in a group, a supergroup or a channel. In the case of supergroups and channels, the user will not be able to return to the chat on their own using invite links, etc., unless unbanned first. The bot must be an administrator in the chat for this to work and must have the appropriate administrator rights. Returns True on success.

 **Official reference:** https://core.telegram.org/bots/api#banchatmember").
ban_chat_member(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_ban_chat_member_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"banChatMember", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec unban_chat_member(telega@client:telegram_client(), telega@model@types:unban_chat_member_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to unban a previously banned user in a supergroup or channel. The user will not return to the group or channel automatically, but will be able to join via link, etc. The bot must be an administrator for this to work. By default, this method guarantees that after the call the user is not a member of the chat, but will be able to join it. So if the user is a member of the chat they will also be removed from the chat. If you don't want this, use the parameter only_if_banned. Returns True on success.

 **Official reference:** https://core.telegram.org/bots/api#unbanchatmember").
unban_chat_member(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_unban_chat_member_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"unbanChatMember", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec restrict_chat_member(telega@client:telegram_client(), telega@model@types:restrict_chat_member_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to restrict a user in a supergroup. The bot must be an administrator in the supergroup for this to work and must have the appropriate administrator rights. Pass `True` for all permissions to lift restrictions from a user. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#restrictchatmember").
restrict_chat_member(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_restrict_chat_member_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"restrictChatMember", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec promote_chat_member(telega@client:telegram_client(), telega@model@types:promote_chat_member_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to promote or demote a user in a supergroup or a channel. The bot must be an administrator in the chat for this to work and must have the appropriate administrator rights. Pass `False` for all boolean parameters to demote a user. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#promotechatmember").
promote_chat_member(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_promote_chat_member_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"promoteChatMember", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec set_chat_administrator_custom_title(telega@client:telegram_client(), telega@model@types:set_chat_administrator_custom_title_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to set a custom title for an administrator in a supergroup promoted by the bot. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setchatadministratorcustomtitle").
set_chat_administrator_custom_title(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_chat_administrator_custom_title_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setChatAdministratorCustomTitle", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec ban_chat_sender_chat(telega@client:telegram_client(), telega@model@types:ban_chat_sender_chat_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to ban a channel chat in a supergroup or a channel. Until the chat is [unbanned](https://core.telegram.org/bots/api#unbanchatsenderchat), the owner of the banned chat won't be able to send messages on behalf of **any of their channels**. The bot must be an administrator in the supergroup or channel for this to work and must have the appropriate administrator rights. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#banchatsenderchat").
ban_chat_sender_chat(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_ban_chat_sender_chat_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"banChatSenderChat", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec unban_chat_sender_chat(telega@client:telegram_client(), telega@model@types:unban_chat_sender_chat_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to unban a previously banned channel chat in a supergroup or channel. The bot must be an administrator for this to work and must have the appropriate administrator rights. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#unbanchatsenderchat").
unban_chat_sender_chat(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_unban_chat_sender_chat_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"unbanChatSenderChat", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec set_chat_permissions(telega@client:telegram_client(), telega@model@types:set_chat_permissions_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to set default chat permissions for all members. The bot must be an administrator in the group or a supergroup for this to work and must have the `can_restrict_members` administrator rights. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setchatpermissions").
set_chat_permissions(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_chat_permissions_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setChatPermissions", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec export_chat_invite_link(telega@client:telegram_client(), telega@model@types:export_chat_invite_link_parameters()) -> {ok, binary()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to generate a new primary invite link for a chat; any previously generated primary link is revoked. The bot must be an administrator in the chat for this to work and must have the appropriate administrator rights. Returns the new invite link as String on success.

 > Note: Each administrator in a chat generates their own invite links. Bots can't use invite links generated by other administrators. If you want your bot to work with invite links, it will need to generate its own link using [exportChatInviteLink](https://core.telegram.org/bots/api#exportchatinvitelink) or by calling the [getChat](https://core.telegram.org/bots/api#getchat) method. If your bot needs to generate a new primary invite link replacing its previous one, use [exportChatInviteLink](https://core.telegram.org/bots/api#exportchatinvitelink) again.

 **Official reference:** https://core.telegram.org/bots/api#exportchatinvitelink").
export_chat_invite_link(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_export_chat_invite_link_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"exportChatInviteLink", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_string/1}).

-spec create_chat_invite_link(telega@client:telegram_client(), telega@model@types:create_chat_invite_link_parameters()) -> {ok, telega@model@types:chat_invite_link()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to create an additional invite link for a chat. The bot must be an administrator in the chat for this to work and must have the appropriate administrator rights. The link can be revoked using the method [revokeChatInviteLink](https://core.telegram.org/bots/api#revokechatinvitelink). Returns the new invite link as [ChatInviteLink](https://core.telegram.org/bots/api#chatinvitelink) object.

 **Official reference:** https://core.telegram.org/bots/api#createchatinvitelink").
create_chat_invite_link(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_create_chat_invite_link_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"createChatInviteLink", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:chat_invite_link_decoder()).

-spec edit_chat_invite_link(telega@client:telegram_client(), telega@model@types:edit_chat_invite_link_parameters()) -> {ok, telega@model@types:chat_invite_link()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to edit a non-primary invite link created by the bot. The bot must be an administrator in the chat for this to work and must have the appropriate administrator rights. Returns the edited invite link as a [ChatInviteLink](https://core.telegram.org/bots/api#chatinvitelink) object.

 **Official reference:** https://core.telegram.org/bots/api#editchatinvitelink").
edit_chat_invite_link(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_edit_chat_invite_link_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"editChatInviteLink", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:chat_invite_link_decoder()).

-spec create_chat_subscription_invite_link(telega@client:telegram_client(), telega@model@types:create_chat_subscription_invite_link_parameters()) -> {ok, telega@model@types:chat_invite_link()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to create a [subscription invite link](https://core.telegram.org/bots/api#chatinvitelink) for a channel chat. The bot must have the `can_invite_users` administrator rights. The link can be edited using the method [editChatSubscriptionInviteLink](https://core.telegram.org/bots/api#editchatsubscriptioninvitelink) or revoked using the method [revokeChatInviteLink](https://core.telegram.org/bots/api#revokechatinvitelink). Returns the new invite link as a [ChatInviteLink](https://core.telegram.org/bots/api#chatinvitelink) object.

 **Official reference:** https://core.telegram.org/bots/api#createchatsubscriptioninvitelink").
create_chat_subscription_invite_link(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_create_chat_subscription_invite_link_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"createChatSubscriptionInviteLink", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:chat_invite_link_decoder()).

-spec edit_chat_subscription_invite_link(telega@client:telegram_client(), telega@model@types:edit_chat_subscription_invite_link_parameters()) -> {ok, telega@model@types:chat_invite_link()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to edit a subscription invite link created by the bot. The bot must have the can_invite_users administrator rights. Returns the edited invite link as a [ChatInviteLink](https://core.telegram.org/bots/api#chatinvitelink) object.

 **Official reference:** https://core.telegram.org/bots/api#editchatsubscriptioninvitelink").
edit_chat_subscription_invite_link(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_edit_chat_subscription_invite_link_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"editChatSubscriptionInviteLink", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:chat_invite_link_decoder()).

-spec revoke_chat_invite_link(telega@client:telegram_client(), telega@model@types:revoke_chat_invite_link_parameters()) -> {ok, telega@model@types:chat_invite_link()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to revoke an invite link created by the bot. If the primary link is revoked, a new link is automatically generated. The bot must be an administrator in the chat for this to work and must have the appropriate administrator rights. Returns the revoked invite link as [ChatInviteLink](https://core.telegram.org/bots/api#chatinvitelink) object.

 **Official reference:** https://core.telegram.org/bots/api#revokechatinvitelink").
revoke_chat_invite_link(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_revoke_chat_invite_link_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"revokeChatInviteLink", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:chat_invite_link_decoder()).

-spec approve_chat_join_request(telega@client:telegram_client(), telega@model@types:approve_chat_join_request_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to approve a chat join request. The bot must be an administrator in the chat for this to work and must have the `can_invite_users` administrator right. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#approvechatjoinrequest").
approve_chat_join_request(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_approve_chat_join_request_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"approveChatJoinRequest", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec decline_chat_join_request(telega@client:telegram_client(), telega@model@types:decline_chat_join_request_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to decline a chat join request. The bot must be an administrator in the chat for this to work and must have the `can_invite_users` administrator right. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#declinechatjoinrequest").
decline_chat_join_request(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_decline_chat_join_request_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"declineChatJoinRequest", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec set_chat_photo(telega@client:telegram_client(), telega@model@types:set_chat_photo_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to set a new profile photo for the chat. Photos can't be changed for private chats. The bot must be an administrator in the chat for this to work and must have the appropriate administrator rights. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setchatphoto").
set_chat_photo(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_chat_photo_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setChatPhoto", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec delete_chat_photo(telega@client:telegram_client(), telega@model@types:delete_chat_photo_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to delete a chat photo. Photos can't be changed for private chats. The bot must be an administrator in the chat for this to work and must have the appropriate administrator rights. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#deletechatphoto").
delete_chat_photo(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_delete_chat_photo_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"deleteChatPhoto", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec set_chat_title(telega@client:telegram_client(), telega@model@types:set_chat_title_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to change the title of a chat. Titles can't be changed for private chats. The bot must be an administrator in the chat for this to work and must have the appropriate administrator rights. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setchattitle").
set_chat_title(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_chat_title_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setChatTitle", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec set_chat_description(telega@client:telegram_client(), telega@model@types:set_chat_description_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to change the description of a group, a supergroup or a channel. The bot must be an administrator in the chat for this to work and must have the appropriate administrator rights. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setchatdescription").
set_chat_description(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_chat_description_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setChatDescription", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec pin_chat_message(telega@client:telegram_client(), telega@model@types:pin_chat_message_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to add a message to the list of pinned messages in a chat. If the chat is not a private chat, the bot must be an administrator in the chat for this to work and must have the 'can_pin_messages' administrator right in a supergroup or 'can_edit_messages' administrator right in a channel. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#pinchatmessage").
pin_chat_message(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_pin_chat_message_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"pinChatMessage", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec unpin_chat_message(telega@client:telegram_client(), telega@model@types:unpin_chat_message_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to remove a message from the list of pinned messages in a chat. If the chat is not a private chat, the bot must be an administrator in the chat for this to work and must have the 'can_pin_messages' administrator right in a supergroup or 'can_edit_messages' administrator right in a channel. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#unpinchatmessage").
unpin_chat_message(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_unpin_chat_message_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"unpinChatMessage", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec unpin_all_chat_messages(telega@client:telegram_client(), telega@model@types:unpin_all_chat_messages_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to clear the list of pinned messages in a chat. If the chat is not a private chat, the bot must be an administrator in the chat for this to work and must have the 'can_pin_messages' administrator right in a supergroup or 'can_edit_messages' administrator right in a channel. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#clearchatpinnedmessages").
unpin_all_chat_messages(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_unpin_all_chat_messages_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"unpinAllChatMessages", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec leave_chat(telega@client:telegram_client(), telega@model@types:leave_chat_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method for your bot to leave a group, supergroup or channel. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#leavechat").
leave_chat(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_leave_chat_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"leaveChat", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec get_chat_administrators(telega@client:telegram_client(), telega@model@types:get_chat_administrators_parameters()) -> {ok, list(telega@model@types:chat_member())} | {error, telega@error:telega_error()}.
-doc(~" Use this method to get a list of administrators in a chat, which aren't bots. Returns an Array of [ChatMember](https://core.telegram.org/bots/api#chatmember) objects.

 **Official reference:** https://core.telegram.org/bots/api#getchatadministrators").
get_chat_administrators(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_get_chat_administrators_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"getChatAdministrators", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, gleam@dynamic@decode:list(telega@model@decoder:chat_member_decoder())).

-spec get_chat_member_count(telega@client:telegram_client(), telega@model@types:get_chat_member_count_parameters()) -> {ok, integer()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to get the number of members in a chat. Returns `Int` on success.

 **Official reference:** https://core.telegram.org/bots/api#getchatmembercount").
get_chat_member_count(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_get_chat_member_count_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"getChatMemberCount", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_int/1}).

-spec get_chat_member(telega@client:telegram_client(), telega@model@types:get_chat_member_parameters()) -> {ok, telega@model@types:chat_member()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to get information about a member of a chat. The method is only guaranteed to work for other users if the bot is an administrator in the chat. Returns a [ChatMember](https://core.telegram.org/bots/api#chatmember) object on success.

 **Official reference:** https://core.telegram.org/bots/api#getchatmember").
get_chat_member(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_get_chat_member_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"getChatMember", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:chat_member_decoder()).

-spec set_chat_sticker_set(telega@client:telegram_client(), telega@model@types:set_chat_sticker_set_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to set a new group sticker set for a supergroup. The bot must be an administrator in the chat for this to work and must have the appropriate administrator rights. Use the field `can_set_sticker_set` optionally returned in `getChat` requests to check if the bot can use this method. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setchatstickerset").
set_chat_sticker_set(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_chat_sticker_set_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setChatStickerSet", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec delete_chat_sticker_set(telega@client:telegram_client(), telega@model@types:delete_chat_sticker_set_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to delete a group sticker set from a supergroup. The bot must be an administrator in the chat for this to work and must have the appropriate administrator rights. Use the field `can_set_sticker_set` optionally returned in `getChat` requests to check if the bot can use this method. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#deletechatstickerset").
delete_chat_sticker_set(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_delete_chat_sticker_set_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"deleteChatStickerSet", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec get_forum_topic_icon_stickers(telega@client:telegram_client()) -> {ok, list(telega@model@types:sticker())} | {error, telega@error:telega_error()}.
-doc(~" Use this method to get custom emoji stickers, which can be used as a forum topic icon by any user. Requires no parameters. Returns an Array of [Sticker](https://core.telegram.org/bots/api#sticker) objects.

 **Official reference:** https://core.telegram.org/bots/api#getforumtopiciconstickers").
get_forum_topic_icon_stickers(Client) ->
    _pipe = telega@client:new_get_request(Client, ~"getForumTopicIconStickers", none),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, gleam@dynamic@decode:list(telega@model@decoder:sticker_decoder())).

-spec create_forum_topic(telega@client:telegram_client(), telega@model@types:create_forum_topic_parameters()) -> {ok, telega@model@types:forum_topic()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to create a topic in a forum supergroup chat. The bot must be an administrator in the chat for this to work and must have the `can_manage_topics` administrator rights. Returns information about the created topic as a [ForumTopic](https://core.telegram.org/bots/api#forumtopic) object.

 **Official reference:** https://core.telegram.org/bots/api#createforumtopic").
create_forum_topic(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_create_forum_topic_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"createForumTopic", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:forum_topic_decoder()).

-spec edit_forum_topic(telega@client:telegram_client(), telega@model@types:edit_forum_topic_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to edit name and icon of a topic in a forum supergroup chat. The bot must be an administrator in the chat for this to work and must have the `can_manage_topics` administrator rights, unless it is the creator of the topic. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#editforumtopic").
edit_forum_topic(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_edit_forum_topic_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"editForumTopic", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec close_forum_topic(telega@client:telegram_client(), telega@model@types:close_forum_topic_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to close an open topic in a forum supergroup chat. The bot must be an administrator in the chat for this to work and must have the `can_manage_topics` administrator rights, unless it is the creator of the topic. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#closeforumtopic").
close_forum_topic(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_close_forum_topic_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"closeForumTopic", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec reopen_forum_topic(telega@client:telegram_client(), telega@model@types:reopen_forum_topic_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to reopen a closed topic in a forum supergroup chat. The bot must be an administrator in the chat for this to work and must have the `can_manage_topics` administrator rights, unless it is the creator of the topic. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#reopenforumtopic").
reopen_forum_topic(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_reopen_forum_topic_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"reopenForumTopic", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec delete_forum_topic(telega@client:telegram_client(), telega@model@types:delete_forum_topic_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to delete a forum topic along with all its messages in a forum supergroup chat. The bot must be an administrator in the chat for this to work and must have the `can_delete_messages` administrator rights. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#deleteforumtopic").
delete_forum_topic(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_delete_forum_topic_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"deleteForumTopic", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec unpin_all_forum_topic_pinned_messages(telega@client:telegram_client(), telega@model@types:unpin_all_forum_topic_messages_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to clear the list of pinned messages in a forum topic. The bot must be an administrator in the chat for this to work and must have the `can_pin_messages` administrator right in the supergroup. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#unpinallforumtopicpinnedmessages").
unpin_all_forum_topic_pinned_messages(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_unpin_all_forum_topic_messages_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"unpinAllForumTopicMessages", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec edit_general_forum_topic(telega@client:telegram_client(), telega@model@types:edit_general_forum_topic_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to edit the name of the 'General' topic in a forum supergroup chat. The bot must be an administrator in the chat for this to work and must have the `can_manage_topics` administrator rights. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#editgeneralforumtopic").
edit_general_forum_topic(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_edit_general_forum_topic_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"editGeneralForumTopic", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec close_general_forum_topic(telega@client:telegram_client(), telega@model@types:close_general_forum_topic_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to close an open 'General' topic in a forum supergroup chat. The bot must be an administrator in the chat for this to work and must have the `can_manage_topics` administrator rights. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#closegeneralforumtopic").
close_general_forum_topic(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_close_general_forum_topic_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"closeGeneralForumTopic", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec reopen_general_forum_topic(telega@client:telegram_client(), telega@model@types:reopen_general_forum_topic_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to reopen a closed 'General' topic in a forum supergroup chat. The bot must be an administrator in the chat for this to work and must have the `can_manage_topics` administrator rights. The topic will be automatically unhidden if it was hidden. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#reopengeneralforumtopic").
reopen_general_forum_topic(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_reopen_general_forum_topic_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"reopenGeneralForumTopic", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec hide_general_forum_topic(telega@client:telegram_client(), telega@model@types:hide_general_forum_topic_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to hide the 'General' topic in a forum supergroup chat. The bot must be an administrator in the chat for this to work and must have the `can_manage_topics` administrator rights. The topic will be automatically closed if it was open. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#hidegeneralforumtopic").
hide_general_forum_topic(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_hide_general_forum_topic_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"hideGeneralForumTopic", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec unhide_general_forum_topic(telega@client:telegram_client(), telega@model@types:unhide_general_forum_topic_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to unhide the 'General' topic in a forum supergroup chat. The bot must be an administrator in the chat for this to work and must have the `can_manage_topics` administrator rights. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#unhidegeneralforumtopic").
unhide_general_forum_topic(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_unhide_general_forum_topic_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"unhideGeneralForumTopic", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec unpin_all_general_forum_topic_messages(telega@client:telegram_client(), telega@model@types:unpin_all_general_forum_topic_pinned_messages_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to clear the list of pinned messages in a General forum topic. The bot must be an administrator in the chat for this to work and must have the `can_pin_messages` administrator right in the supergroup. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#unpinallgeneralforumtopicmessages").
unpin_all_general_forum_topic_messages(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_unpin_all_general_forum_topic_pinned_messages_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"unpinAllGeneralForumTopicMessages", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec get_user_chat_boosts(telega@client:telegram_client(), telega@model@types:get_user_chat_boosts_parameters()) -> {ok, telega@model@types:user_chat_boosts()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to get the list of boosts added to a chat by a user. Requires administrator rights in the chat. Returns a [UserChatBoosts](https://core.telegram.org/bots/api#userchatboosts) object.

 **Official reference:** https://core.telegram.org/bots/api#getuserchatboosts").
get_user_chat_boosts(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_get_user_chat_boosts_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"getUserChatBoosts", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:user_chat_boosts_decoder()).

-spec get_business_connection(telega@client:telegram_client(), telega@model@types:get_business_connection_parameters()) -> {ok, telega@model@types:business_connection()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to get information about the connection of the bot with a business account. Returns a [BusinessConnection](https://core.telegram.org/bots/api#businessconnection) object on success.

 **Official reference:** https://core.telegram.org/bots/api#getbusinessconnection").
get_business_connection(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_get_business_connection_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"getBusinessConnection", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:business_connection_decoder()).

-spec bot_command_parameter_fields(gleam@option:option(telega@model@types:bot_command_parameters())) -> list({binary(), gleam@json:json()}).
-doc(~" `scope` and `language_code` are fields of the *MyCommands request itself,
 not of a command inside it: a scope tucked into a command object is dropped
 by Telegram, and every localized call then overwrites the default menu
 instead of its own language.

 Only the ones that are set are sent. `\"scope\": null` is not the same
 request as one with no scope in it, and the difference is not worth
 discovering in production.").
bot_command_parameter_fields(Parameters) ->
    case Parameters of
        none ->
            [];

        {some, Parameters@1} ->
            Scope = case erlang:element(2, Parameters@1) of
                {some, Scope@1} ->
                    [{~"scope", telega@model@encoder:encode_bot_command_scope(Scope@1)}];

                none ->
                    []
            end,
            Language = case erlang:element(3, Parameters@1) of
                {some, Code} ->
                    [{~"language_code", gleam@json:string(Code)}];

                none ->
                    []
            end,
            lists:append(Scope, Language)
    end.

-spec set_my_commands(telega@client:telegram_client(), list(telega@model@types:bot_command()), gleam@option:option(telega@model@types:bot_command_parameters())) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to change the list of the bot's commands. See [commands documentation](https://core.telegram.org/bots/features#commands) for more details about bot commands.

 **Official reference:** https://core.telegram.org/bots/api#setmycommands").
set_my_commands(Client, Commands, Parameters) ->
    Body_json = gleam@json:object([{~"commands", gleam@json:array(Commands, fun telega@model@encoder:encode_bot_command/1)} | bot_command_parameter_fields(Parameters)]),
    _pipe = telega@client:new_post_request(Client, ~"setMyCommands", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec delete_my_commands(telega@client:telegram_client(), gleam@option:option(telega@model@types:bot_command_parameters())) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to delete the list of the bot's commands for the given scope and user language.
 After deletion, [higher level commands](https://core.telegram.org/bots/api#determining-list-of-commands) will be shown to affected users.

 **Official reference:** https://core.telegram.org/bots/api#deletemycommands").
delete_my_commands(Client, Parameters) ->
    Body_json = gleam@json:object(bot_command_parameter_fields(Parameters)),
    _pipe = telega@client:new_post_request(Client, ~"deleteMyCommands", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec get_my_commands(telega@client:telegram_client(), gleam@option:option(telega@model@types:bot_command_parameters())) -> {ok, list(telega@model@types:bot_command())} | {error, telega@error:telega_error()}.
-doc(~" Use this method to get the current list of the bot's commands for the given scope and user language.

 **Official reference:** https://core.telegram.org/bots/api#getmycommands").
get_my_commands(Client, Parameters) ->
    Body_json = gleam@json:object(bot_command_parameter_fields(Parameters)),
    _pipe = telega@client:new_post_request(Client, ~"getMyCommands", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, gleam@dynamic@decode:list(telega@model@decoder:bot_command_decoder())).

-spec set_my_name(telega@client:telegram_client(), telega@model@types:set_my_name_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to change the bot's name. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setmyname").
set_my_name(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_my_name_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setMyName", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec get_my_name(telega@client:telegram_client(), telega@model@types:get_my_name_parameters()) -> {ok, telega@model@types:bot_name()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to get the current bot name for the given user language. Returns [BotName](https://core.telegram.org/bots/api#botname) on success.

 **Official reference:** https://core.telegram.org/bots/api#getmyname").
get_my_name(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_get_my_name_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"getMyName", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:bot_name_decoder()).

-spec set_my_description(telega@client:telegram_client(), telega@model@types:set_my_description_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to change the bot's description, which is shown in the chat with the bot if the chat is empty. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setmydescription").
set_my_description(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_my_description_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setMyDescription", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec get_my_description(telega@client:telegram_client(), telega@model@types:get_my_description_parameters()) -> {ok, telega@model@types:bot_description()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to get the current bot description for the given user language. Returns [BotDescription](https://core.telegram.org/bots/api#botdescription) on success.

 **Official reference:** https://core.telegram.org/bots/api#getmydescription").
get_my_description(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_get_my_description_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"getMyDescription", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:bot_description_decoder()).

-spec set_my_short_description(telega@client:telegram_client(), telega@model@types:set_my_short_description_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to change the bot's short description, which is shown on the bot's profile page and is sent together with the link when users share the bot. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setmyshortdescription").
set_my_short_description(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_my_short_description_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setMyShortDescription", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec get_my_short_description(telega@client:telegram_client(), telega@model@types:get_my_short_description_parameters()) -> {ok, telega@model@types:bot_short_description()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to get the current bot short description for the given user language. Returns [BotShortDescription](https://core.telegram.org/bots/api#botshortdescription) on success.

 **Official reference:** https://core.telegram.org/bots/api#getmyshortdescription").
get_my_short_description(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_get_my_short_description_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"getMyShortDescription", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:bot_short_description_decoder()).

-spec set_chat_menu_button(telega@client:telegram_client(), telega@model@types:set_chat_menu_button_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to change the bot's menu button in a private chat, or the default menu button. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setchatmenubutton").
set_chat_menu_button(Client, Parameters) ->
    _pipe = telega@client:new_post_request(Client, ~"setChatMenuButton", begin
        _pipe@1 = telega@model@encoder:encode_set_chat_menu_button_parameters(Parameters),
        gleam@json:to_string(_pipe@1)
    end),
    _pipe@2 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@2, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec get_chat_menu_button(telega@client:telegram_client(), telega@model@types:get_chat_menu_button_parameters()) -> {ok, telega@model@types:menu_button()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to get the current value of the bot's menu button in a private chat, or the default menu button. Returns [MenuButton](https://core.telegram.org/bots/api#menubutton) on success.

 **Official reference:** https://core.telegram.org/bots/api#getchatmenubutton").
get_chat_menu_button(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_get_chat_menu_button_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"getChatMenuButton", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:menu_button_decoder()).

-spec set_my_default_administrator_rights(telega@client:telegram_client(), telega@model@types:set_my_default_administrator_rights_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to change the default administrator rights requested by the bot when it's added as an administrator to groups or channels. These rights will be suggested to users, but they are free to modify the list before adding the bot. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setmydefaultadministratorrights").
set_my_default_administrator_rights(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_my_default_administrator_rights_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setMyDefaultAdministratorRights", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec get_my_default_administrator_rights(telega@client:telegram_client(), telega@model@types:get_my_default_administrator_rights_parameters()) -> {ok, telega@model@types:chat_administrator_rights()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to get the current default administrator rights of the bot. Returns [ChatAdministratorRights](https://core.telegram.org/bots/api#chatadministratorrights) on success.

 **Official reference:** https://core.telegram.org/bots/api#getmydefaultadministratorrights").
get_my_default_administrator_rights(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_get_my_default_administrator_rights_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"getMyDefaultAdministratorRights", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:chat_administrator_rights_decoder()).

-spec send_sticker(telega@client:telegram_client(), telega@model@types:send_sticker_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send static .WEBP, [animated](https://telegram.org/blog/animated-stickers) .TGS, or [video](https://telegram.org/blog/video-stickers-better-reactions/ru?ln=a) .WEBM stickers. On success, the sent [Message](https://core.telegram.org/bots/api#message) is returned.

 **Official reference:** https://core.telegram.org/bots/api#sendsticker").
send_sticker(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_sticker_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendSticker", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec get_sticker_set(telega@client:telegram_client(), telega@model@types:get_sticker_set_parameters()) -> {ok, telega@model@types:sticker_set()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to get a sticker set. On success, a [StickerSet](https://core.telegram.org/bots/api#stickerset) object is returned.

 **Official reference:** https://core.telegram.org/bots/api#getstickerset").
get_sticker_set(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_get_sticker_set_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"getStickerSet", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:sticker_set_decoder()).

-spec get_custom_emoji_stickers(telega@client:telegram_client(), telega@model@types:get_custom_emoji_stickers_parameters()) -> {ok, list(telega@model@types:sticker())} | {error, telega@error:telega_error()}.
-doc(~" Use this method to get information about custom emoji stickers by their identifiers. Returns an Array of [Sticker](https://core.telegram.org/bots/api#sticker) objects.

 **Official reference:** https://core.telegram.org/bots/api#getcustomemojistickers").
get_custom_emoji_stickers(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_get_custom_emoji_stickers_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"getCustomEmojiStickers", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, gleam@dynamic@decode:list(telega@model@decoder:sticker_decoder())).

-spec upload_sticker_file(telega@client:telegram_client(), telega@model@types:upload_sticker_file_parameters()) -> {ok, telega@model@types:file()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to upload a file with a sticker for later use in the [createNewStickerSet](https://core.telegram.org/bots/api#createnewstickerset), [addStickerToSet](https://core.telegram.org/bots/api#addstickertoset), or [replaceStickerInSet](https://core.telegram.org/bots/api#replacestickerinset) methods (the file can be used multiple times). Returns the uploaded [File](https://core.telegram.org/bots/api#file) on success.

 **Official reference:** https://core.telegram.org/bots/api#uploadstickerfile").
upload_sticker_file(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_upload_sticker_file_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"uploadStickerFile", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:file_decoder()).

-spec create_new_sticker_set(telega@client:telegram_client(), telega@model@types:create_new_sticker_set_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to create a new sticker set owned by a user. The bot will be able to edit the sticker set thus created. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#createnewstickerset").
create_new_sticker_set(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_create_new_sticker_set_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"createNewStickerSet", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec add_sticker_to_set(telega@client:telegram_client(), telega@model@types:add_sticker_to_set_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to add a new sticker to a set created by the bot. Emoji sticker sets can have up to 200 stickers. Other sticker sets can have up to 120 stickers. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#addstickertoset").
add_sticker_to_set(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_add_sticker_to_set_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"addStickerToSet", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec set_sticker_position_in_set(telega@client:telegram_client(), telega@model@types:set_sticker_position_in_set_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to move a sticker in a set to a specific position. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setstickerpositioninset").
set_sticker_position_in_set(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_sticker_position_in_set_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setStickerPositionInSet", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec delete_sticker_from_set(telega@client:telegram_client(), telega@model@types:delete_sticker_from_set_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to delete a sticker from a set created by the bot. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#deletestickerfromset").
delete_sticker_from_set(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_delete_sticker_from_set_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"deleteStickerFromSet", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec replace_sticker_in_set(telega@client:telegram_client(), telega@model@types:replace_sticker_in_set_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to replace an existing sticker in a sticker set with a new one. The method is equivalent to calling deleteStickerFromSet, then addStickerToSet, then setStickerPositionInSet. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#replacestickerinset").
replace_sticker_in_set(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_replace_sticker_in_set_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"replaceStickerInSet", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec set_sticker_emoji_list(telega@client:telegram_client(), telega@model@types:set_sticker_emoji_list_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to change the list of emoji assigned to a regular or custom emoji sticker. The sticker must belong to a sticker set created by the bot. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setstickeremojilist").
set_sticker_emoji_list(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_sticker_emoji_list_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setStickerEmojiList", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec set_sticker_keywords(telega@client:telegram_client(), telega@model@types:set_sticker_keywords_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to change search keywords assigned to a regular or custom emoji sticker. The sticker must belong to a sticker set created by the bot. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setstickerkeywords").
set_sticker_keywords(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_sticker_keywords_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setStickerKeywords", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec set_sticker_mask_position(telega@client:telegram_client(), telega@model@types:set_sticker_mask_position_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to change the mask position of a mask sticker. The sticker must belong to a sticker set that was created by the bot. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setstickermaskposition").
set_sticker_mask_position(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_sticker_mask_position_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setStickerMaskPosition", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec set_sticker_set_title(telega@client:telegram_client(), telega@model@types:set_sticker_set_title_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to set the title of a created sticker set. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setstickersettitle").
set_sticker_set_title(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_sticker_set_title_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setStickerSetTitle", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec set_sticker_set_thumbnail(telega@client:telegram_client(), telega@model@types:set_sticker_set_thumbnail_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to set the thumbnail of a regular or mask sticker set. The format of the thumbnail file must match the format of the stickers in the set. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setstickersetthumbnail").
set_sticker_set_thumbnail(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_sticker_set_thumbnail_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setStickerSetThumbnail", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec set_custom_emoji_sticker_set_thumbnail(telega@client:telegram_client(), telega@model@types:set_custom_emoji_sticker_set_thumbnail_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to set the thumbnail of a custom emoji sticker set. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setcustomemojistickersetthumbnail").
set_custom_emoji_sticker_set_thumbnail(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_custom_emoji_sticker_set_thumbnail_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setCustomEmojiStickerSetThumbnail", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec delete_sticker_set(telega@client:telegram_client(), telega@model@types:delete_sticker_set_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to delete a sticker set that was created by the bot. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#deletestickerset").
delete_sticker_set(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_delete_sticker_set_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"deleteStickerSet", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec answer_inline_query(telega@client:telegram_client(), telega@model@types:answer_inline_query_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send answers to an inline query. On success, True is returned.
 No more than 50 results per query are allowed.

 **Official reference:** https://core.telegram.org/bots/api#answerinlinequery").
answer_inline_query(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_answer_inline_query_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"answerInlineQuery", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec send_invoice(telega@client:telegram_client(), telega@model@types:send_invoice_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send invoices. On success, the sent [Message](https://core.telegram.org/bots/api#message) is returned.

 **Official reference:** https://core.telegram.org/bots/api#sendinvoice").
send_invoice(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_invoice_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendInvoice", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec send_paid_media(telega@client:telegram_client(), telega@model@types:send_paid_media_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send paid media. On success, the sent [Message](https://core.telegram.org/bots/api#message) is returned.

 **Official reference:** https://core.telegram.org/bots/api#sendpaidmedia").
send_paid_media(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_paid_media_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendPaidMedia", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec create_invoice_link(telega@client:telegram_client(), telega@model@types:create_invoice_link_parameters()) -> {ok, binary()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to create a link for an invoice.

 **Official reference:** https://core.telegram.org/bots/api#createinvoicelink").
create_invoice_link(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_create_invoice_link_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"createInvoiceLink", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_string/1}).

-spec answer_shipping_query(telega@client:telegram_client(), telega@model@types:answer_shipping_query_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" If you sent an invoice requesting a shipping address and the parameter `is_flexible` was specified, the Bot API will send an [Update](https://core.telegram.org/bots/api#update) with a `shipping_query` field to the bot. Use this method to reply to shipping queries. On success, `True` is returned.

 **Official reference:** https://core.telegram.org/bots/api#answershippingquery").
answer_shipping_query(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_answer_shipping_query_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"answerShippingQuery", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec answer_pre_checkout_query(telega@client:telegram_client(), telega@model@types:answer_pre_checkout_query_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Once the user has confirmed their payment and shipping details, the Bot API sends the final confirmation in the form of an [Update](https://core.telegram.org/bots/api#update) with the field `pre_checkout_query`. Use this method to respond to such pre-checkout queries. On success, `True` is returned.
 > **Note:** The Bot API must receive an answer within 10 seconds after the pre-checkout query was sent.

 **Official reference:** https://core.telegram.org/bots/api#answerprecheckoutquery").
answer_pre_checkout_query(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_answer_pre_checkout_query_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"answerPreCheckoutQuery", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec get_star_transactions(telega@client:telegram_client(), telega@model@types:get_star_transactions_parameters()) -> {ok, telega@model@types:star_transactions()} | {error, telega@error:telega_error()}.
-doc(~" Returns the bot's Telegram Star transactions in chronological order. On success, returns a [StarTransactions](https://core.telegram.org/bots/api#startransactions) object.

 **Official reference:** https://core.telegram.org/bots/api#getmystartransactions").
get_star_transactions(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_get_star_transactions_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"getStarTransactions", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:star_transactions_decoder()).

-spec refund_star_payment(telega@client:telegram_client(), telega@model@types:refund_star_payment_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Refunds a successful payment in Telegram Stars. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#refundstars").
refund_star_payment(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_refund_star_payment_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"refundStarPayment", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec edit_user_star_subscription(telega@client:telegram_client(), telega@model@types:edit_user_star_subscription_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Allows the bot to cancel or re-enable extension of a subscription paid in Telegram Stars. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#edituserstarsubscription").
edit_user_star_subscription(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_edit_user_star_subscription_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"editUserStarSubscription", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec send_game(telega@client:telegram_client(), telega@model@types:send_game_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send a game. On success, the sent [Message](https://core.telegram.org/bots/api#message) is returned.

 **Official reference:** https://core.telegram.org/bots/api#sendgame").
send_game(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_game_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendGame", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec set_game_score(telega@client:telegram_client(), telega@model@types:set_game_score_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to set the score of the specified user in a game message. On success, if the message is not an inline message, the [Message](https://core.telegram.org/bots/api#message) is returned, otherwise `True` is returned. Returns an error, if the new score is not greater than the user's current score in the chat and `force` is `False`.

 **Official reference:** https://core.telegram.org/bots/api#setgamescore").
set_game_score(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_game_score_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setGameScore", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec get_game_high_scores(telega@client:telegram_client(), telega@model@types:get_game_high_scores_parameters()) -> {ok, list(telega@model@types:game_high_score())} | {error, telega@error:telega_error()}.
-doc(~" Use this method to get data for high score tables. Will return the score of the specified user and several of their neighbors in a game. Returns an Array of [GameHighScore](https://core.telegram.org/bots/api#gamehighscore) objects.

 > This method will currently return scores for the target user, plus two of their closest neighbors on each side. Will also return the top three users if the user and their neighbors are not among them. Please note that this behavior is subject to change.

 **Official reference:** https://core.telegram.org/bots/api#getgamehighscores").
get_game_high_scores(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_get_game_high_scores_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"getGameHighScores", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, gleam@dynamic@decode:list(telega@model@decoder:game_high_score_decoder())).

-spec send_message_draft(telega@client:telegram_client(), telega@model@types:send_message_draft_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send a draft message created by the user in a chat managed by the bot. Requires the `can_post_messages` administrator right. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#sendmessagedraft").
send_message_draft(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_message_draft_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendMessageDraft", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec get_user_gifts(telega@client:telegram_client(), telega@model@types:get_user_gifts_parameters()) -> {ok, telega@model@types:owned_gifts()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to get the list of gifts owned by a user. Requires no authorization if the user's gift list is public. Returns an [OwnedGifts](https://core.telegram.org/bots/api#ownedgifts) object.

 **Official reference:** https://core.telegram.org/bots/api#getusergifts").
get_user_gifts(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_get_user_gifts_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"getUserGifts", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:owned_gifts_decoder()).

-spec get_chat_gifts(telega@client:telegram_client(), telega@model@types:get_chat_gifts_parameters()) -> {ok, telega@model@types:owned_gifts()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to get the list of gifts received by a channel chat or a business account managed by the bot. Requires the `can_view_gifts_and_stars` administrator right if the chat is a channel. Returns an [OwnedGifts](https://core.telegram.org/bots/api#ownedgifts) object.

 **Official reference:** https://core.telegram.org/bots/api#getchatgifts").
get_chat_gifts(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_get_chat_gifts_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"getChatGifts", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:owned_gifts_decoder()).

-spec repost_story(telega@client:telegram_client(), telega@model@types:repost_story_parameters()) -> {ok, telega@model@types:story()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to repost a story to another chat. The story must have been originally posted by the bot or must be a repostable chat story. Returns [Story](https://core.telegram.org/bots/api#story) on success.

 **Official reference:** https://core.telegram.org/bots/api#repoststory").
repost_story(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_repost_story_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"repostStory", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:story_decoder()).

-spec answer_guest_query(telega@client:telegram_client(), telega@model@types:answer_guest_query_parameters()) -> {ok, telega@model@types:sent_guest_message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send a response to a guest query. Returns a [SentGuestMessage](https://core.telegram.org/bots/api#sentguestmessage).

 **Official reference:** https://core.telegram.org/bots/api#answerguestquery").
answer_guest_query(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_answer_guest_query_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"answerGuestQuery", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:sent_guest_message_decoder()).

-spec delete_message_reaction(telega@client:telegram_client(), telega@model@types:delete_message_reaction_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to remove a reaction from a message in a group or a supergroup chat.
 The bot must have the _can_delete_messages_ administrator right in the chat.
 Returns _True_ on success.

 Pass `user_id` when the reaction was added by a user, or `actor_chat_id` when it
 was added on behalf of a chat (channel/anonymous admin).

 **Official reference:** https://core.telegram.org/bots/api#deletemessagereaction").
delete_message_reaction(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_delete_message_reaction_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"deleteMessageReaction", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec delete_all_message_reactions(telega@client:telegram_client(), telega@model@types:delete_all_message_reactions_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to remove up to 10000 recent reactions in a group or a supergroup chat
 added by a given user or chat. The bot must have the _can_delete_messages_ administrator
 right in the chat. Returns _True_ on success.

 Pass `user_id` to remove reactions added by a user, or `actor_chat_id` to remove
 reactions added on behalf of a chat.

 **Official reference:** https://core.telegram.org/bots/api#deleteallmessagereactions").
delete_all_message_reactions(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_delete_all_message_reactions_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"deleteAllMessageReactions", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec send_live_photo(telega@client:telegram_client(), telega@model@types:send_live_photo_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send a live photo. On success, the sent [Message](https://core.telegram.org/bots/api#message) is returned.

 **Official reference:** https://core.telegram.org/bots/api#sendlivephoto").
send_live_photo(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_live_photo_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendLivePhoto", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec get_managed_bot_access_settings(telega@client:telegram_client(), telega@model@types:get_managed_bot_access_settings_parameters()) -> {ok, telega@model@types:bot_access_settings()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to get the access settings of a bot managed by the current bot. Returns a [BotAccessSettings](https://core.telegram.org/bots/api#botaccesssettings) object.

 **Official reference:** https://core.telegram.org/bots/api#getmanagedbotaccesssettings").
get_managed_bot_access_settings(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_get_managed_bot_access_settings_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"getManagedBotAccessSettings", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:bot_access_settings_decoder()).

-spec set_managed_bot_access_settings(telega@client:telegram_client(), telega@model@types:set_managed_bot_access_settings_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to change the access settings of a bot managed by the current bot. Returns _True_ on success.

 **Official reference:** https://core.telegram.org/bots/api#setmanagedbotaccesssettings").
set_managed_bot_access_settings(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_managed_bot_access_settings_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setManagedBotAccessSettings", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec get_user_personal_chat_messages(telega@client:telegram_client(), telega@model@types:get_user_personal_chat_messages_parameters()) -> {ok, list(telega@model@types:message())} | {error, telega@error:telega_error()}.
-doc(~" Use this method to fetch messages sent by the bot in the personal chat of a user. Returns a list of [Message](https://core.telegram.org/bots/api#message) objects.

 **Official reference:** https://core.telegram.org/bots/api#getuserpersonalchatmessages").
get_user_personal_chat_messages(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_get_user_personal_chat_messages_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"getUserPersonalChatMessages", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, gleam@dynamic@decode:list(telega@model@decoder:message_decoder())).

-spec send_rich_message(telega@client:telegram_client(), telega@model@types:send_rich_message_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send a rich message. On success, the sent [Message](https://core.telegram.org/bots/api#message) is returned.

 **Official reference:** https://core.telegram.org/bots/api#sendrichmessage").
send_rich_message(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_rich_message_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendRichMessage", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec send_rich_message_draft(telega@client:telegram_client(), telega@model@types:send_rich_message_draft_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send a draft of a rich message to a private chat. Returns _True_ on success.

 **Official reference:** https://core.telegram.org/bots/api#sendrichmessagedraft").
send_rich_message_draft(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_rich_message_draft_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendRichMessageDraft", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec delete_ephemeral_message(telega@client:telegram_client(), telega@model@types:delete_ephemeral_message_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to delete an ephemeral message. Returns _True_ on success.

 **Official reference:** https://core.telegram.org/bots/api#deleteephemeralmessage").
delete_ephemeral_message(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_delete_ephemeral_message_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"deleteEphemeralMessage", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec edit_ephemeral_message_text(telega@client:telegram_client(), telega@model@types:edit_ephemeral_message_text_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to edit the text of an ephemeral message. Returns _True_ on success.

 **Official reference:** https://core.telegram.org/bots/api#editephemeralmessagetext").
edit_ephemeral_message_text(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_edit_ephemeral_message_text_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"editEphemeralMessageText", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec edit_ephemeral_message_caption(telega@client:telegram_client(), telega@model@types:edit_ephemeral_message_caption_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to edit the caption of an ephemeral message. Returns _True_ on success.

 **Official reference:** https://core.telegram.org/bots/api#editephemeralmessagecaption").
edit_ephemeral_message_caption(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_edit_ephemeral_message_caption_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"editEphemeralMessageCaption", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec edit_ephemeral_message_media(telega@client:telegram_client(), telega@model@types:edit_ephemeral_message_media_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to edit the media content of an ephemeral message. Returns _True_ on success.

 **Official reference:** https://core.telegram.org/bots/api#editephemeralmessagemedia").
edit_ephemeral_message_media(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_edit_ephemeral_message_media_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"editEphemeralMessageMedia", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec edit_ephemeral_message_reply_markup(telega@client:telegram_client(), telega@model@types:edit_ephemeral_message_reply_markup_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to edit only the reply markup of an ephemeral message. Returns _True_ on success.

 **Official reference:** https://core.telegram.org/bots/api#editephemeralmessagereplymarkup").
edit_ephemeral_message_reply_markup(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_edit_ephemeral_message_reply_markup_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"editEphemeralMessageReplyMarkup", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec answer_chat_join_request_query(telega@client:telegram_client(), telega@model@types:answer_chat_join_request_query_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to answer a chat join request query. Returns _True_ on success.

 **Official reference:** https://core.telegram.org/bots/api#answerchatjoinrequestquery").
answer_chat_join_request_query(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_answer_chat_join_request_query_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"answerChatJoinRequestQuery", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec send_chat_join_request_web_app(telega@client:telegram_client(), telega@model@types:send_chat_join_request_web_app_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to open a Web App to process a chat join request. Returns _True_ on success.

 **Official reference:** https://core.telegram.org/bots/api#sendchatjoinrequestwebapp").
send_chat_join_request_web_app(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_chat_join_request_web_app_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendChatJoinRequestWebApp", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec set_user_emoji_status(telega@client:telegram_client(), telega@model@types:set_user_emoji_status_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Changes the emoji status for a given user that previously allowed the bot to manage their emoji status via the Mini App method [requestEmojiStatusAccess](https://core.telegram.org/bots/webapps#initializing-mini-apps). Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setuseremojistatus").
set_user_emoji_status(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_user_emoji_status_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setUserEmojiStatus", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec save_prepared_inline_message(telega@client:telegram_client(), telega@model@types:save_prepared_inline_message_parameters()) -> {ok, telega@model@types:prepared_inline_message()} | {error, telega@error:telega_error()}.
-doc(~" Stores a message that can be sent by a user of a Mini App. Returns a [PreparedInlineMessage](https://core.telegram.org/bots/api#preparedinlinemessage) object.

 **Official reference:** https://core.telegram.org/bots/api#savepreparedinlinemessage").
save_prepared_inline_message(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_save_prepared_inline_message_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"savePreparedInlineMessage", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:prepared_inline_message_decoder()).

-spec get_my_star_balance(telega@client:telegram_client()) -> {ok, telega@model@types:star_amount()} | {error, telega@error:telega_error()}.
-doc(~" A method for getting the current Telegram Stars balance of the bot. Returns a [StarAmount](https://core.telegram.org/bots/api#staramount) object.

 **Official reference:** https://core.telegram.org/bots/api#getmystarbalance").
get_my_star_balance(Client) ->
    _pipe = telega@client:new_get_request(Client, ~"getMyStarBalance", none),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:star_amount_decoder()).

-spec send_checklist(telega@client:telegram_client(), telega@model@types:send_checklist_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to send a checklist on behalf of a connected business account. On success, the sent [Message](https://core.telegram.org/bots/api#message) is returned.

 **Official reference:** https://core.telegram.org/bots/api#sendchecklist").
send_checklist(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_send_checklist_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"sendChecklist", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec edit_message_checklist(telega@client:telegram_client(), telega@model@types:edit_message_checklist_parameters()) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to edit a checklist on behalf of a connected business account. On success, the edited [Message](https://core.telegram.org/bots/api#message) is returned.

 **Official reference:** https://core.telegram.org/bots/api#editmessagechecklist").
edit_message_checklist(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_edit_message_checklist_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"editMessageChecklist", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:message_decoder()).

-spec set_passport_data_errors(telega@client:telegram_client(), telega@model@types:set_passport_data_errors_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Informs a user that some of the Telegram Passport elements they provided contain errors. The user will not be able to re-submit their Passport until the errors are fixed. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setpassportdataerrors").
set_passport_data_errors(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_passport_data_errors_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setPassportDataErrors", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec approve_suggested_post(telega@client:telegram_client(), telega@model@types:approve_suggested_post_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to approve a suggested post in a direct messages chat. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#approvesuggestedpost").
approve_suggested_post(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_approve_suggested_post_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"approveSuggestedPost", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec decline_suggested_post(telega@client:telegram_client(), telega@model@types:decline_suggested_post_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to decline a suggested post in a direct messages chat. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#declinesuggestedpost").
decline_suggested_post(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_decline_suggested_post_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"declineSuggestedPost", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec answer_web_app_query(telega@client:telegram_client(), telega@model@types:answer_web_app_query_parameters()) -> {ok, telega@model@types:sent_web_app_message()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to set the result of an interaction with a [Web App](https://core.telegram.org/bots/webapps) and send a corresponding message on behalf of the user. On success, a [SentWebAppMessage](https://core.telegram.org/bots/api#sentwebappmessage) object is returned.

 **Official reference:** https://core.telegram.org/bots/api#answerwebappquery").
answer_web_app_query(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_answer_web_app_query_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"answerWebAppQuery", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:sent_web_app_message_decoder()).

-spec save_prepared_keyboard_button(telega@client:telegram_client(), telega@model@types:save_prepared_keyboard_button_parameters()) -> {ok, telega@model@types:prepared_keyboard_button()} | {error, telega@error:telega_error()}.
-doc(~" Stores a keyboard button that can be pressed by a user of a Mini App. Returns a [PreparedKeyboardButton](https://core.telegram.org/bots/api#preparedkeyboardbutton) object.

 **Official reference:** https://core.telegram.org/bots/api#savepreparedkeyboardbutton").
save_prepared_keyboard_button(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_save_prepared_keyboard_button_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"savePreparedKeyboardButton", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, telega@model@decoder:prepared_keyboard_button_decoder()).

-spec set_chat_member_tag(telega@client:telegram_client(), telega@model@types:set_chat_member_tag_parameters()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to change the tag of a user in a supergroup chat. Returns `True` on success.

 **Official reference:** https://core.telegram.org/bots/api#setchatmembertag").
set_chat_member_tag(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_set_chat_member_tag_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"setChatMemberTag", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_bool/1}).

-spec get_managed_bot_token(telega@client:telegram_client(), telega@model@types:managed_bot_token_parameters()) -> {ok, binary()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to get the authentication token of a bot managed by the current bot. Returns the token as a `String` on success.

 **Official reference:** https://core.telegram.org/bots/api#getmanagedbottoken").
get_managed_bot_token(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_managed_bot_token_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"getManagedBotToken", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_string/1}).

-spec replace_managed_bot_token(telega@client:telegram_client(), telega@model@types:managed_bot_token_parameters()) -> {ok, binary()} | {error, telega@error:telega_error()}.
-doc(~" Use this method to replace the authentication token of a bot managed by the current bot. Returns the new token as a `String` on success.

 **Official reference:** https://core.telegram.org/bots/api#replacemanagedbottoken").
replace_managed_bot_token(Client, Parameters) ->
    Body_json = telega@model@encoder:encode_managed_bot_token_parameters(Parameters),
    _pipe = telega@client:new_post_request(Client, ~"replaceManagedBotToken", gleam@json:to_string(Body_json)),
    _pipe@1 = telega@client:fetch(_pipe, Client),
    map_response(_pipe@1, {decoder, fun gleam@dynamic@decode:decode_string/1}).

