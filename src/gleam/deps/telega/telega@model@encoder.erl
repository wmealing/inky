-module(telega@model@encoder).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([encode_accepted_gift_types/1, encode_chat/1, encode_user/1, encode_affiliate_info/1, encode_photo_size/1, encode_animation/1, encode_audio/1, encode_background_fill_freeform_gradient/1, encode_background_fill_gradient/1, encode_background_fill_solid/1, encode_background_type_chat_theme/1, encode_background_fill/1, encode_background_type_fill/1, encode_document/1, encode_background_type_pattern/1, encode_background_type_wallpaper/1, encode_birthdate/1, encode_bot_access_settings/1, encode_bot_command/1, encode_bot_command_scope_all_chat_administrators/1, encode_bot_command_scope_all_group_chats/1, encode_bot_command_scope_all_private_chats/1, encode_int_or_string/1, encode_bot_command_scope_chat/1, encode_bot_command_scope_chat_administrators/1, encode_bot_command_scope_chat_member/1, encode_bot_command_scope_default/1, encode_bot_description/1, encode_bot_name/1, encode_bot_short_description/1, encode_bot_subscription_updated/1, encode_business_bot_rights/1, encode_business_connection/1, encode_mask_position/1, encode_file/1, encode_sticker/1, encode_business_intro/1, encode_location/1, encode_business_location/1, encode_business_messages_deleted/1, encode_business_opening_hours_interval/1, encode_business_opening_hours/1, encode_callback_game/1, encode_inaccessible_message/1, encode_disabled_button/1, encode_copy_text_button/1, encode_switch_inline_query_chosen_chat/1, encode_login_url/1, encode_web_app_info/1, encode_inline_keyboard_button/1, encode_inline_keyboard_markup/1, encode_web_app_data/1, encode_video_chat_participants_invited/1, encode_video_chat_ended/1, encode_video_chat_started/1, encode_video_chat_scheduled/1, encode_star_amount/1, encode_suggested_post_price/1, encode_message_entity/1, encode_paid_message_price_changed/1, encode_managed_bot_created/1, encode_giveaway_winners/1, encode_giveaway/1, encode_giveaway_created/1, encode_general_forum_topic_unhidden/1, encode_general_forum_topic_hidden/1, encode_forum_topic_reopened/1, encode_forum_topic_closed/1, encode_forum_topic_edited/1, encode_forum_topic_created/1, encode_direct_message_price_changed/1, encode_community_chat_removed/1, encode_community/1, encode_community_chat_joined/1, encode_community_chat_added/1, encode_checklist_task/1, encode_background_type/1, encode_chat_background/1, encode_chat_boost_added/1, encode_proximity_alert_triggered/1, encode_encrypted_credentials/1, encode_passport_file/1, encode_encrypted_passport_element/1, encode_passport_data/1, encode_write_access_allowed/1, encode_gift_background/1, encode_gift/1, encode_gift_info/1, encode_unique_gift_colors/1, encode_unique_gift_backdrop_colors/1, encode_unique_gift_backdrop/1, encode_unique_gift_symbol/1, encode_unique_gift_model/1, encode_unique_gift/1, encode_unique_gift_info/1, encode_chat_shared/1, encode_shared_user/1, encode_users_shared/1, encode_refunded_payment/1, encode_shipping_address/1, encode_order_info/1, encode_successful_payment/1, encode_invoice/1, encode_message_auto_delete_timer_changed/1, encode_chat_owner_changed/1, encode_chat_owner_left/1, encode_venue/1, encode_video_quality/1, encode_video/1, encode_live_photo/1, encode_link/1, encode_poll_media/1, encode_poll_option/1, encode_poll/1, encode_game/1, encode_dice/1, encode_contact/1, encode_checklist/1, encode_voice/1, encode_video_note/1, encode_story/1, encode_paid_media_video/1, encode_paid_media_preview/1, encode_paid_media_photo/1, encode_paid_media_live_photo/1, encode_paid_media/1, encode_paid_media_info/1, encode_rich_text_anchor/1, encode_rich_text_mathematical_expression/1, encode_rich_text_custom_emoji/1, encode_rich_text_reference_link/1, encode_rich_text_reference/1, encode_rich_text_anchor_link/1, encode_rich_message_button/1, encode_rich_text_button/1, encode_rich_text_bot_command/1, encode_rich_text_cashtag/1, encode_rich_text_hashtag/1, encode_rich_text_mention/1, encode_rich_text_bank_card_number/1, encode_rich_text_phone_number/1, encode_rich_text_email_address/1, encode_rich_text_url/1, encode_rich_text_code/1, encode_rich_text_marked/1, encode_rich_text_superscript/1, encode_rich_text_subscript/1, encode_rich_text_text_mention/1, encode_rich_text_date_time/1, encode_rich_text_spoiler/1, encode_rich_text_strikethrough/1, encode_rich_text_underline/1, encode_rich_text_italic/1, encode_rich_text_bold/1, encode_rich_text/1, encode_rich_block_thinking/1, encode_rich_block_caption/1, encode_rich_block_voice_note/1, encode_rich_block_video/1, encode_rich_block_photo/1, encode_rich_block_document/1, encode_rich_block_audio/1, encode_rich_block_animation/1, encode_rich_block_buttons/1, encode_rich_block_map/1, encode_rich_block_table_cell/1, encode_rich_block_table/1, encode_rich_block_pull_quotation/1, encode_rich_block_expandable_block_quotation/1, encode_rich_block_anchor/1, encode_rich_block_mathematical_expression/1, encode_rich_block_divider/1, encode_rich_block_footer/1, encode_rich_block_preformatted/1, encode_rich_block_section_heading/1, encode_rich_block_paragraph/1, encode_rich_block_details/1, encode_rich_block_slideshow/1, encode_rich_block_collage/1, encode_rich_block_block_quotation/1, encode_rich_block_list_item/1, encode_rich_block_list/1, encode_rich_block/1, encode_rich_message/1, encode_suggested_post_info/1, encode_link_preview_options/1, encode_text_quote/1, encode_message_origin_channel/1, encode_message_origin_chat/1, encode_message_origin_hidden_user/1, encode_message_origin_user/1, encode_message_origin/1, encode_external_reply_info/1, encode_direct_messages_topic/1, encode_suggested_post_refunded/1, encode_suggested_post_paid/1, encode_suggested_post_declined/1, encode_suggested_post_approval_failed/1, encode_suggested_post_approved/1, encode_poll_option_deleted/1, encode_poll_option_added/1, encode_giveaway_completed/1, encode_checklist_tasks_added/1, encode_checklist_tasks_done/1, encode_message/1, encode_maybe_inaccessible_message/1, encode_callback_query/1, encode_chat_administrator_rights/1, encode_chat_boost_source_giveaway/1, encode_chat_boost_source_gift_code/1, encode_chat_boost_source_premium/1, encode_chat_boost_source/1, encode_chat_boost/1, encode_chat_boost_removed/1, encode_chat_boost_updated/1, encode_user_rating/1, encode_chat_location/1, encode_chat_permissions/1, encode_reaction_type_paid/1, encode_reaction_type_custom_emoji/1, encode_reaction_type_emoji/1, encode_reaction_type/1, encode_chat_photo/1, encode_chat_full_info/1, encode_chat_invite_link/1, encode_chat_join_request/1, encode_chat_member_administrator/1, encode_chat_member_banned/1, encode_chat_member_left/1, encode_chat_member_member/1, encode_chat_member_owner/1, encode_chat_member_restricted/1, encode_chat_member/1, encode_chat_member_updated/1, encode_chosen_inline_result/1, encode_ephemeral_message_parameters/1, encode_force_reply/1, encode_forum_topic/1, encode_game_high_score/1, encode_gifts/1, encode_inline_query/1, encode_labeled_price/1, encode_input_invoice_message_content/1, encode_input_contact_message_content/1, encode_input_venue_message_content/1, encode_input_location_message_content/1, encode_input_media_animation/1, encode_input_rich_message_media/1, encode_input_rich_block_thinking/1, encode_input_media_voice_note/1, encode_input_rich_block_voice_note/1, encode_input_media_video/1, encode_input_rich_block_video/1, encode_input_media_photo/1, encode_input_rich_block_photo/1, encode_input_media_document/1, encode_input_rich_block_document/1, encode_input_media_audio/1, encode_input_rich_block_audio/1, encode_input_rich_block_animation/1, encode_input_rich_block_buttons/1, encode_input_rich_block_map/1, encode_input_rich_block_table/1, encode_input_rich_block_pull_quotation/1, encode_input_rich_block_expandable_block_quotation/1, encode_input_rich_block_anchor/1, encode_input_rich_block_mathematical_expression/1, encode_input_rich_block_divider/1, encode_input_rich_block_footer/1, encode_input_rich_block_preformatted/1, encode_input_rich_block_section_heading/1, encode_input_rich_block_paragraph/1, encode_input_rich_block_details/1, encode_input_rich_block_slideshow/1, encode_input_rich_block_collage/1, encode_input_rich_block_block_quotation/1, encode_input_rich_block_list_item/1, encode_input_rich_block_list/1, encode_input_rich_block/1, encode_input_rich_message/1, encode_input_rich_message_content/1, encode_input_text_message_content/1, encode_input_message_content/1, encode_inline_query_result_article/1, encode_inline_query_result_audio/1, encode_inline_query_result_cached_audio/1, encode_inline_query_result_cached_document/1, encode_inline_query_result_cached_gif/1, encode_inline_query_result_cached_mpeg4_gif/1, encode_inline_query_result_cached_photo/1, encode_inline_query_result_cached_sticker/1, encode_inline_query_result_cached_video/1, encode_inline_query_result_cached_voice/1, encode_inline_query_result_contact/1, encode_inline_query_result_document/1, encode_inline_query_result_game/1, encode_inline_query_result_gif/1, encode_inline_query_result_location/1, encode_inline_query_result_mpeg4_gif/1, encode_inline_query_result_photo/1, encode_inline_query_result_venue/1, encode_inline_query_result_video/1, encode_inline_query_result_voice/1, encode_inline_query_results_button/1, encode_input_checklist_task/1, encode_input_checklist/1, encode_input_media_link/1, encode_input_media_live_photo/1, encode_input_media_location/1, encode_input_media_sticker/1, encode_input_media_venue/1, encode_input_paid_media_live_photo/1, encode_input_paid_media_photo/1, encode_input_paid_media_video/1, encode_input_poll_option_media/1, encode_input_poll_option/1, encode_input_profile_photo_animated/1, encode_input_profile_photo_static/1, encode_input_sticker/1, encode_input_story_content_photo/1, encode_input_story_content_video/1, encode_keyboard_button_poll_type/1, encode_keyboard_button_request_managed_bot/1, encode_keyboard_button_request_chat/1, encode_keyboard_button_request_users/1, encode_keyboard_button/1, encode_location_address/1, encode_managed_bot_updated/1, encode_menu_button_commands/1, encode_menu_button_default/1, encode_menu_button_web_app/1, encode_message_generation_stopped/1, encode_message_id/1, encode_reaction_count/1, encode_message_reaction_count_updated/1, encode_message_reaction_updated/1, encode_owned_gift_regular/1, encode_owned_gift_unique/1, encode_owned_gift/1, encode_owned_gifts/1, encode_paid_media_purchased/1, encode_passport_element_error_data_field/1, encode_passport_element_error_file/1, encode_passport_element_error_files/1, encode_passport_element_error_front_side/1, encode_passport_element_error_reverse_side/1, encode_passport_element_error_selfie/1, encode_passport_element_error_translation_file/1, encode_passport_element_error_translation_files/1, encode_passport_element_error_unspecified/1, encode_poll_answer/1, encode_pre_checkout_query/1, encode_prepared_inline_message/1, encode_prepared_keyboard_button/1, encode_reply_keyboard_markup/1, encode_reply_keyboard_remove/1, encode_reply_parameters/1, encode_response_parameters/1, encode_revenue_withdrawal_state_failed/1, encode_revenue_withdrawal_state_pending/1, encode_revenue_withdrawal_state_succeeded/1, encode_sent_guest_message/1, encode_sent_web_app_message/1, encode_shipping_option/1, encode_shipping_query/1, encode_transaction_partner_other/1, encode_transaction_partner_telegram_api/1, encode_transaction_partner_telegram_ads/1, encode_revenue_withdrawal_state/1, encode_transaction_partner_fragment/1, encode_transaction_partner_affiliate_program/1, encode_transaction_partner_chat/1, encode_transaction_partner_user/1, encode_transaction_partner/1, encode_star_transaction/1, encode_star_transactions/1, encode_sticker_set/1, encode_story_area_type_unique_gift/1, encode_story_area_type_weather/1, encode_story_area_type_link/1, encode_story_area_type_suggested_reaction/1, encode_story_area_type_location/1, encode_story_area_type/1, encode_story_area_position/1, encode_story_area/1, encode_suggested_post_parameters/1, encode_update/1, encode_user_chat_boosts/1, encode_user_profile_audios/1, encode_user_profile_photos/1, encode_webhook_info/1, encode_bot_command_scope/1, encode_inline_query_result/1, encode_input_paid_media/1, encode_input_poll_media/1, encode_input_profile_photo/1, encode_input_story_content/1, encode_menu_button/1, encode_passport_element_error/1, encode_input_media/1, encode_file_or_string/1, encode_answer_callback_query_parameters/1, encode_bot_command_parameters/1, bot_commands_from/1, encode_edit_message_text_parameters/1, encode_forward_message_parameters/1, encode_forward_messages_parameters/1, encode_send_message_reply_markup_parameters/1, encode_send_dice_parameters/1, encode_send_message_parameters/1, encode_set_chat_menu_button_parameters/1, encode_set_webhook_parameters/1, encode_get_updates_parameters/1, encode_get_updates_parameters_as_query/1, encode_copy_message_parameters/1, encode_copy_messages_parameters/1, encode_send_photo_parameters/1, encode_send_audio_parameters/1, encode_send_document_parameters/1, encode_send_video_parameters/1, encode_send_animation_parameters/1, encode_send_voice_parameters/1, encode_send_video_note_parameters/1, encode_send_media_group_parameters/1, encode_send_location_parameters/1, encode_send_venue_parameters/1, encode_send_contact_parameters/1, encode_send_poll_parameters/1, encode_send_chat_action_parameters/1, encode_send_invoice_parameters/1, encode_create_invoice_link_parameters/1, encode_send_sticker_parameters/1, encode_get_sticker_set_parameters/1, encode_set_message_reaction_parameters/1, encode_get_user_profile_photos_parameters/1, encode_get_user_profile_audios_parameters/1, encode_set_my_profile_photo_parameters/1, encode_edit_message_caption_parameters/1, encode_edit_message_media_parameters/1, encode_edit_message_live_location_parameters/1, encode_stop_message_live_location_parameters/1, encode_edit_message_reply_markup_parameters/1, encode_stop_poll_parameters/1, encode_delete_message_parameters/1, encode_delete_messages_parameters/1, encode_ban_chat_member_parameters/1, encode_unban_chat_member_parameters/1, encode_restrict_chat_member_parameters/1, encode_promote_chat_member_parameters/1, encode_set_chat_administrator_custom_title_parameters/1, encode_ban_chat_sender_chat_parameters/1, encode_unban_chat_sender_chat_parameters/1, encode_set_chat_permissions_parameters/1, encode_export_chat_invite_link_parameters/1, encode_create_chat_invite_link_parameters/1, encode_edit_chat_invite_link_parameters/1, encode_create_chat_subscription_invite_link_parameters/1, encode_edit_chat_subscription_invite_link_parameters/1, encode_revoke_chat_invite_link_parameters/1, encode_approve_chat_join_request_parameters/1, encode_decline_chat_join_request_parameters/1, encode_set_chat_photo_parameters/1, encode_delete_chat_photo_parameters/1, encode_set_chat_title_parameters/1, encode_set_chat_description_parameters/1, encode_pin_chat_message_parameters/1, encode_unpin_chat_message_parameters/1, encode_unpin_all_chat_messages_parameters/1, encode_leave_chat_parameters/1, encode_get_chat_administrators_parameters/1, encode_get_chat_member_count_parameters/1, encode_get_chat_member_parameters/1, encode_set_chat_sticker_set_parameters/1, encode_delete_chat_sticker_set_parameters/1, encode_create_forum_topic_parameters/1, encode_edit_forum_topic_parameters/1, encode_close_forum_topic_parameters/1, encode_reopen_forum_topic_parameters/1, encode_delete_forum_topic_parameters/1, encode_unpin_all_forum_topic_messages_parameters/1, encode_unpin_all_general_forum_topic_pinned_messages_parameters/1, encode_edit_general_forum_topic_parameters/1, encode_close_general_forum_topic_parameters/1, encode_reopen_general_forum_topic_parameters/1, encode_hide_general_forum_topic_parameters/1, encode_unhide_general_forum_topic_parameters/1, encode_unpin_all_general_forum_topic_messages_parameters/1, encode_get_user_chat_boosts_parameters/1, encode_get_business_connection_parameters/1, encode_set_my_name_parameters/1, encode_get_my_name_parameters/1, encode_set_my_description_parameters/1, encode_get_my_description_parameters/1, encode_set_my_short_description_parameters/1, encode_get_my_short_description_parameters/1, encode_get_chat_menu_button_parameters/1, encode_set_my_default_administrator_rights_parameters/1, encode_get_my_default_administrator_rights_parameters/1, encode_send_gift_parameters/1, encode_gift_premium_subscription_parameters/1, encode_send_message_draft_parameters/1, encode_get_user_gifts_parameters/1, encode_get_chat_gifts_parameters/1, encode_repost_story_parameters/1, encode_verify_user_parameters/1, encode_verify_chat_parameters/1, encode_remove_user_verification_parameters/1, encode_remove_chat_verification_parameters/1, encode_get_custom_emoji_stickers_parameters/1, encode_upload_sticker_file_parameters/1, encode_create_new_sticker_set_parameters/1, encode_add_sticker_to_set_parameters/1, encode_set_sticker_position_in_set_parameters/1, encode_delete_sticker_from_set_parameters/1, encode_replace_sticker_in_set_parameters/1, encode_set_sticker_emoji_list_parameters/1, encode_set_sticker_keywords_parameters/1, encode_set_sticker_mask_position_parameters/1, encode_set_sticker_set_title_parameters/1, encode_set_sticker_set_thumbnail_parameters/1, encode_set_custom_emoji_sticker_set_thumbnail_parameters/1, encode_delete_sticker_set_parameters/1, encode_answer_inline_query_parameters/1, encode_answer_shipping_query_parameters/1, encode_answer_pre_checkout_query_parameters/1, encode_get_star_transactions_parameters/1, encode_refund_star_payment_parameters/1, encode_edit_user_star_subscription_parameters/1, encode_send_game_parameters/1, encode_set_game_score_parameters/1, encode_get_game_high_scores_parameters/1, encode_read_business_message_parameters/1, encode_delete_business_messages_parameters/1, encode_set_business_account_name_parameters/1, encode_set_business_account_username_parameters/1, encode_set_business_account_bio_parameters/1, encode_set_business_account_profile_photo_parameters/1, encode_remove_business_account_profile_photo_parameters/1, encode_set_business_account_gift_settings_parameters/1, encode_get_business_account_star_balance_parameters/1, encode_transfer_business_account_stars_parameters/1, encode_get_business_account_gifts_parameters/1, encode_convert_gift_to_stars_parameters/1, encode_upgrade_gift_parameters/1, encode_transfer_gift_parameters/1, encode_post_story_parameters/1, encode_edit_story_parameters/1, encode_delete_story_parameters/1, encode_answer_guest_query_parameters/1, encode_delete_message_reaction_parameters/1, encode_delete_all_message_reactions_parameters/1, encode_send_live_photo_parameters/1, encode_get_managed_bot_access_settings_parameters/1, encode_set_managed_bot_access_settings_parameters/1, encode_get_user_personal_chat_messages_parameters/1, encode_send_paid_media_parameters/1, encode_send_rich_message_parameters/1, encode_send_rich_message_draft_parameters/1, encode_delete_ephemeral_message_parameters/1, encode_edit_ephemeral_message_text_parameters/1, encode_edit_ephemeral_message_caption_parameters/1, encode_edit_ephemeral_message_media_parameters/1, encode_edit_ephemeral_message_reply_markup_parameters/1, encode_answer_chat_join_request_query_parameters/1, encode_send_chat_join_request_web_app_parameters/1, encode_set_user_emoji_status_parameters/1, encode_save_prepared_inline_message_parameters/1, encode_send_checklist_parameters/1, encode_edit_message_checklist_parameters/1, encode_set_passport_data_errors_parameters/1, encode_approve_suggested_post_parameters/1, encode_decline_suggested_post_parameters/1, encode_answer_web_app_query_parameters/1, encode_save_prepared_keyboard_button_parameters/1, encode_set_chat_member_tag_parameters/1, encode_managed_bot_token_parameters/1]).
-moduledoc(~" This module contains all encoders for types [Telegram Bot API](https://core.telegram.org/bots/api).").

-spec encode_accepted_gift_types(telega@model@types:accepted_gift_types()) -> gleam@json:json().
encode_accepted_gift_types(Accepted_gift_types) ->
    telega@internal@utils:json_object_filter_nulls([{~"unlimited_gifts", gleam@json:bool(erlang:element(2, Accepted_gift_types))}, {~"limited_gifts", gleam@json:bool(erlang:element(3, Accepted_gift_types))}, {~"unique_gifts", gleam@json:bool(erlang:element(4, Accepted_gift_types))}, {~"premium_subscription", gleam@json:bool(erlang:element(5, Accepted_gift_types))}, {~"gifts_from_channels", gleam@json:bool(erlang:element(6, Accepted_gift_types))}]).

-spec encode_chat(telega@model@types:chat()) -> gleam@json:json().
encode_chat(Chat) ->
    telega@internal@utils:json_object_filter_nulls([{~"id", gleam@json:int(erlang:element(2, Chat))}, {~"type", gleam@json:string(erlang:element(3, Chat))}, {~"title", gleam@json:nullable(erlang:element(4, Chat), fun gleam@json:string/1)}, {~"username", gleam@json:nullable(erlang:element(5, Chat), fun gleam@json:string/1)}, {~"first_name", gleam@json:nullable(erlang:element(6, Chat), fun gleam@json:string/1)}, {~"last_name", gleam@json:nullable(erlang:element(7, Chat), fun gleam@json:string/1)}, {~"is_forum", gleam@json:nullable(erlang:element(8, Chat), fun gleam@json:bool/1)}, {~"is_direct_messages", gleam@json:nullable(erlang:element(9, Chat), fun gleam@json:bool/1)}]).

-spec encode_user(telega@model@types:user()) -> gleam@json:json().
encode_user(User) ->
    telega@internal@utils:json_object_filter_nulls([{~"id", gleam@json:int(erlang:element(2, User))}, {~"is_bot", gleam@json:bool(erlang:element(3, User))}, {~"first_name", gleam@json:string(erlang:element(4, User))}, {~"last_name", gleam@json:nullable(erlang:element(5, User), fun gleam@json:string/1)}, {~"username", gleam@json:nullable(erlang:element(6, User), fun gleam@json:string/1)}, {~"language_code", gleam@json:nullable(erlang:element(7, User), fun gleam@json:string/1)}, {~"is_premium", gleam@json:nullable(erlang:element(8, User), fun gleam@json:bool/1)}, {~"added_to_attachment_menu", gleam@json:nullable(erlang:element(9, User), fun gleam@json:bool/1)}, {~"can_join_groups", gleam@json:nullable(erlang:element(10, User), fun gleam@json:bool/1)}, {~"can_read_all_group_messages", gleam@json:nullable(erlang:element(11, User), fun gleam@json:bool/1)}, {~"supports_guest_queries", gleam@json:nullable(erlang:element(12, User), fun gleam@json:bool/1)}, {~"supports_inline_queries", gleam@json:nullable(erlang:element(13, User), fun gleam@json:bool/1)}, {~"can_connect_to_business", gleam@json:nullable(erlang:element(14, User), fun gleam@json:bool/1)}, {~"has_main_web_app", gleam@json:nullable(erlang:element(15, User), fun gleam@json:bool/1)}, {~"has_topics_enabled", gleam@json:nullable(erlang:element(16, User), fun gleam@json:bool/1)}, {~"allows_users_to_create_topics", gleam@json:nullable(erlang:element(17, User), fun gleam@json:bool/1)}, {~"can_manage_bots", gleam@json:nullable(erlang:element(18, User), fun gleam@json:bool/1)}, {~"supports_join_request_queries", gleam@json:nullable(erlang:element(19, User), fun gleam@json:bool/1)}]).

-spec encode_affiliate_info(telega@model@types:affiliate_info()) -> gleam@json:json().
encode_affiliate_info(Affiliate_info) ->
    telega@internal@utils:json_object_filter_nulls([{~"affiliate_user", gleam@json:nullable(erlang:element(2, Affiliate_info), fun encode_user/1)}, {~"affiliate_chat", gleam@json:nullable(erlang:element(3, Affiliate_info), fun encode_chat/1)}, {~"commission_per_mille", gleam@json:int(erlang:element(4, Affiliate_info))}, {~"amount", gleam@json:int(erlang:element(5, Affiliate_info))}, {~"nanostar_amount", gleam@json:nullable(erlang:element(6, Affiliate_info), fun gleam@json:int/1)}]).

-spec encode_photo_size(telega@model@types:photo_size()) -> gleam@json:json().
encode_photo_size(Photo_size) ->
    telega@internal@utils:json_object_filter_nulls([{~"file_id", gleam@json:string(erlang:element(2, Photo_size))}, {~"file_unique_id", gleam@json:string(erlang:element(3, Photo_size))}, {~"width", gleam@json:int(erlang:element(4, Photo_size))}, {~"height", gleam@json:int(erlang:element(5, Photo_size))}, {~"file_size", gleam@json:nullable(erlang:element(6, Photo_size), fun gleam@json:int/1)}]).

-spec encode_animation(telega@model@types:animation()) -> gleam@json:json().
encode_animation(Animation) ->
    telega@internal@utils:json_object_filter_nulls([{~"file_id", gleam@json:string(erlang:element(2, Animation))}, {~"file_unique_id", gleam@json:string(erlang:element(3, Animation))}, {~"width", gleam@json:int(erlang:element(4, Animation))}, {~"height", gleam@json:int(erlang:element(5, Animation))}, {~"duration", gleam@json:int(erlang:element(6, Animation))}, {~"thumbnail", gleam@json:nullable(erlang:element(7, Animation), fun encode_photo_size/1)}, {~"file_name", gleam@json:nullable(erlang:element(8, Animation), fun gleam@json:string/1)}, {~"mime_type", gleam@json:nullable(erlang:element(9, Animation), fun gleam@json:string/1)}, {~"file_size", gleam@json:nullable(erlang:element(10, Animation), fun gleam@json:int/1)}]).

-spec encode_audio(telega@model@types:audio()) -> gleam@json:json().
encode_audio(Audio) ->
    telega@internal@utils:json_object_filter_nulls([{~"file_id", gleam@json:string(erlang:element(2, Audio))}, {~"file_unique_id", gleam@json:string(erlang:element(3, Audio))}, {~"duration", gleam@json:int(erlang:element(4, Audio))}, {~"performer", gleam@json:nullable(erlang:element(5, Audio), fun gleam@json:string/1)}, {~"title", gleam@json:nullable(erlang:element(6, Audio), fun gleam@json:string/1)}, {~"file_name", gleam@json:nullable(erlang:element(7, Audio), fun gleam@json:string/1)}, {~"mime_type", gleam@json:nullable(erlang:element(8, Audio), fun gleam@json:string/1)}, {~"file_size", gleam@json:nullable(erlang:element(9, Audio), fun gleam@json:int/1)}, {~"thumbnail", gleam@json:nullable(erlang:element(10, Audio), fun encode_photo_size/1)}]).

-spec encode_background_fill_freeform_gradient(telega@model@types:background_fill_freeform_gradient()) -> gleam@json:json().
encode_background_fill_freeform_gradient(Background_fill_freeform_gradient) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Background_fill_freeform_gradient))}, {~"colors", fun(_capture) ->
        gleam@json:array(_capture, fun gleam@json:int/1)
    end(erlang:element(3, Background_fill_freeform_gradient))}]).

-spec encode_background_fill_gradient(telega@model@types:background_fill_gradient()) -> gleam@json:json().
encode_background_fill_gradient(Background_fill_gradient) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Background_fill_gradient))}, {~"top_color", gleam@json:int(erlang:element(3, Background_fill_gradient))}, {~"bottom_color", gleam@json:int(erlang:element(4, Background_fill_gradient))}, {~"rotation_angle", gleam@json:int(erlang:element(5, Background_fill_gradient))}]).

-spec encode_background_fill_solid(telega@model@types:background_fill_solid()) -> gleam@json:json().
encode_background_fill_solid(Background_fill_solid) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Background_fill_solid))}, {~"color", gleam@json:int(erlang:element(3, Background_fill_solid))}]).

-spec encode_background_type_chat_theme(telega@model@types:background_type_chat_theme()) -> gleam@json:json().
encode_background_type_chat_theme(Background_type_chat_theme) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Background_type_chat_theme))}, {~"theme_name", gleam@json:string(erlang:element(3, Background_type_chat_theme))}]).

-spec encode_background_fill(telega@model@types:background_fill()) -> gleam@json:json().
encode_background_fill(Value) ->
    case Value of
        {background_fill_solid_background_fill, Inner_value} ->
            encode_background_fill_solid(Inner_value);

        {background_fill_gradient_background_fill, Inner_value@1} ->
            encode_background_fill_gradient(Inner_value@1);

        {background_fill_freeform_gradient_background_fill, Inner_value@2} ->
            encode_background_fill_freeform_gradient(Inner_value@2)
    end.

-spec encode_background_type_fill(telega@model@types:background_type_fill()) -> gleam@json:json().
encode_background_type_fill(Background_type_fill) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Background_type_fill))}, {~"fill", encode_background_fill(erlang:element(3, Background_type_fill))}, {~"dark_theme_dimming", gleam@json:int(erlang:element(4, Background_type_fill))}]).

-spec encode_document(telega@model@types:document()) -> gleam@json:json().
encode_document(Document) ->
    telega@internal@utils:json_object_filter_nulls([{~"file_id", gleam@json:string(erlang:element(2, Document))}, {~"file_unique_id", gleam@json:string(erlang:element(3, Document))}, {~"thumbnail", gleam@json:nullable(erlang:element(4, Document), fun encode_photo_size/1)}, {~"file_name", gleam@json:nullable(erlang:element(5, Document), fun gleam@json:string/1)}, {~"mime_type", gleam@json:nullable(erlang:element(6, Document), fun gleam@json:string/1)}, {~"file_size", gleam@json:nullable(erlang:element(7, Document), fun gleam@json:int/1)}]).

-spec encode_background_type_pattern(telega@model@types:background_type_pattern()) -> gleam@json:json().
encode_background_type_pattern(Background_type_pattern) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Background_type_pattern))}, {~"document", encode_document(erlang:element(3, Background_type_pattern))}, {~"fill", encode_background_fill(erlang:element(4, Background_type_pattern))}, {~"intensity", gleam@json:int(erlang:element(5, Background_type_pattern))}, {~"is_inverted", gleam@json:nullable(erlang:element(6, Background_type_pattern), fun gleam@json:bool/1)}, {~"is_moving", gleam@json:nullable(erlang:element(7, Background_type_pattern), fun gleam@json:bool/1)}]).

-spec encode_background_type_wallpaper(telega@model@types:background_type_wallpaper()) -> gleam@json:json().
encode_background_type_wallpaper(Background_type_wallpaper) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Background_type_wallpaper))}, {~"document", encode_document(erlang:element(3, Background_type_wallpaper))}, {~"dark_theme_dimming", gleam@json:int(erlang:element(4, Background_type_wallpaper))}, {~"is_blurred", gleam@json:nullable(erlang:element(5, Background_type_wallpaper), fun gleam@json:bool/1)}, {~"is_moving", gleam@json:nullable(erlang:element(6, Background_type_wallpaper), fun gleam@json:bool/1)}]).

-spec encode_birthdate(telega@model@types:birthdate()) -> gleam@json:json().
encode_birthdate(Birthdate) ->
    telega@internal@utils:json_object_filter_nulls([{~"day", gleam@json:int(erlang:element(2, Birthdate))}, {~"month", gleam@json:int(erlang:element(3, Birthdate))}, {~"year", gleam@json:nullable(erlang:element(4, Birthdate), fun gleam@json:int/1)}]).

-spec encode_bot_access_settings(telega@model@types:bot_access_settings()) -> gleam@json:json().
encode_bot_access_settings(Bot_access_settings) ->
    telega@internal@utils:json_object_filter_nulls([{~"is_access_restricted", gleam@json:bool(erlang:element(2, Bot_access_settings))}, {~"added_users", gleam@json:nullable(erlang:element(3, Bot_access_settings), fun(_capture) ->
        gleam@json:array(_capture, fun encode_user/1)
    end)}]).

-spec encode_bot_command(telega@model@types:bot_command()) -> gleam@json:json().
encode_bot_command(Bot_command) ->
    telega@internal@utils:json_object_filter_nulls([{~"command", gleam@json:string(erlang:element(2, Bot_command))}, {~"description", gleam@json:string(erlang:element(3, Bot_command))}, {~"is_ephemeral", gleam@json:nullable(erlang:element(4, Bot_command), fun gleam@json:bool/1)}]).

-spec encode_bot_command_scope_all_chat_administrators(telega@model@types:bot_command_scope_all_chat_administrators()) -> gleam@json:json().
encode_bot_command_scope_all_chat_administrators(Bot_command_scope_all_chat_administrators) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Bot_command_scope_all_chat_administrators))}]).

-spec encode_bot_command_scope_all_group_chats(telega@model@types:bot_command_scope_all_group_chats()) -> gleam@json:json().
encode_bot_command_scope_all_group_chats(Bot_command_scope_all_group_chats) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Bot_command_scope_all_group_chats))}]).

-spec encode_bot_command_scope_all_private_chats(telega@model@types:bot_command_scope_all_private_chats()) -> gleam@json:json().
encode_bot_command_scope_all_private_chats(Bot_command_scope_all_private_chats) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Bot_command_scope_all_private_chats))}]).

-spec encode_int_or_string(telega@model@types:int_or_string()) -> gleam@json:json().
encode_int_or_string(Value) ->
    case Value of
        {int, Value@1} ->
            gleam@json:int(Value@1);

        {str, Value@2} ->
            gleam@json:string(Value@2)
    end.

-spec encode_bot_command_scope_chat(telega@model@types:bot_command_scope_chat()) -> gleam@json:json().
encode_bot_command_scope_chat(Bot_command_scope_chat) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Bot_command_scope_chat))}, {~"chat_id", encode_int_or_string(erlang:element(3, Bot_command_scope_chat))}]).

-spec encode_bot_command_scope_chat_administrators(telega@model@types:bot_command_scope_chat_administrators()) -> gleam@json:json().
encode_bot_command_scope_chat_administrators(Bot_command_scope_chat_administrators) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Bot_command_scope_chat_administrators))}, {~"chat_id", encode_int_or_string(erlang:element(3, Bot_command_scope_chat_administrators))}]).

-spec encode_bot_command_scope_chat_member(telega@model@types:bot_command_scope_chat_member()) -> gleam@json:json().
encode_bot_command_scope_chat_member(Bot_command_scope_chat_member) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Bot_command_scope_chat_member))}, {~"chat_id", encode_int_or_string(erlang:element(3, Bot_command_scope_chat_member))}, {~"user_id", gleam@json:int(erlang:element(4, Bot_command_scope_chat_member))}]).

-spec encode_bot_command_scope_default(telega@model@types:bot_command_scope_default()) -> gleam@json:json().
encode_bot_command_scope_default(Bot_command_scope_default) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Bot_command_scope_default))}]).

-spec encode_bot_description(telega@model@types:bot_description()) -> gleam@json:json().
encode_bot_description(Bot_description) ->
    telega@internal@utils:json_object_filter_nulls([{~"description", gleam@json:string(erlang:element(2, Bot_description))}]).

-spec encode_bot_name(telega@model@types:bot_name()) -> gleam@json:json().
encode_bot_name(Bot_name) ->
    telega@internal@utils:json_object_filter_nulls([{~"name", gleam@json:string(erlang:element(2, Bot_name))}]).

-spec encode_bot_short_description(telega@model@types:bot_short_description()) -> gleam@json:json().
encode_bot_short_description(Bot_short_description) ->
    telega@internal@utils:json_object_filter_nulls([{~"short_description", gleam@json:string(erlang:element(2, Bot_short_description))}]).

-spec encode_bot_subscription_updated(telega@model@types:bot_subscription_updated()) -> gleam@json:json().
encode_bot_subscription_updated(Bot_subscription_updated) ->
    telega@internal@utils:json_object_filter_nulls([{~"user", encode_user(erlang:element(2, Bot_subscription_updated))}, {~"invoice_payload", gleam@json:string(erlang:element(3, Bot_subscription_updated))}, {~"state", gleam@json:string(erlang:element(4, Bot_subscription_updated))}]).

-spec encode_business_bot_rights(telega@model@types:business_bot_rights()) -> gleam@json:json().
encode_business_bot_rights(Business_bot_rights) ->
    telega@internal@utils:json_object_filter_nulls([{~"can_reply", gleam@json:nullable(erlang:element(2, Business_bot_rights), fun gleam@json:bool/1)}, {~"can_read_messages", gleam@json:nullable(erlang:element(3, Business_bot_rights), fun gleam@json:bool/1)}, {~"can_delete_sent_messages", gleam@json:nullable(erlang:element(4, Business_bot_rights), fun gleam@json:bool/1)}, {~"can_delete_all_messages", gleam@json:nullable(erlang:element(5, Business_bot_rights), fun gleam@json:bool/1)}, {~"can_edit_name", gleam@json:nullable(erlang:element(6, Business_bot_rights), fun gleam@json:bool/1)}, {~"can_edit_bio", gleam@json:nullable(erlang:element(7, Business_bot_rights), fun gleam@json:bool/1)}, {~"can_edit_profile_photo", gleam@json:nullable(erlang:element(8, Business_bot_rights), fun gleam@json:bool/1)}, {~"can_edit_username", gleam@json:nullable(erlang:element(9, Business_bot_rights), fun gleam@json:bool/1)}, {~"can_change_gift_settings", gleam@json:nullable(erlang:element(10, Business_bot_rights), fun gleam@json:bool/1)}, {~"can_view_gifts_and_stars", gleam@json:nullable(erlang:element(11, Business_bot_rights), fun gleam@json:bool/1)}, {~"can_convert_gifts_to_stars", gleam@json:nullable(erlang:element(12, Business_bot_rights), fun gleam@json:bool/1)}, {~"can_transfer_and_upgrade_gifts", gleam@json:nullable(erlang:element(13, Business_bot_rights), fun gleam@json:bool/1)}, {~"can_transfer_stars", gleam@json:nullable(erlang:element(14, Business_bot_rights), fun gleam@json:bool/1)}, {~"can_manage_stories", gleam@json:nullable(erlang:element(15, Business_bot_rights), fun gleam@json:bool/1)}]).

-spec encode_business_connection(telega@model@types:business_connection()) -> gleam@json:json().
encode_business_connection(Business_connection) ->
    telega@internal@utils:json_object_filter_nulls([{~"id", gleam@json:string(erlang:element(2, Business_connection))}, {~"user", encode_user(erlang:element(3, Business_connection))}, {~"user_chat_id", gleam@json:int(erlang:element(4, Business_connection))}, {~"date", gleam@json:int(erlang:element(5, Business_connection))}, {~"rights", gleam@json:nullable(erlang:element(6, Business_connection), fun encode_business_bot_rights/1)}, {~"is_enabled", gleam@json:bool(erlang:element(7, Business_connection))}]).

-spec encode_mask_position(telega@model@types:mask_position()) -> gleam@json:json().
encode_mask_position(Mask_position) ->
    telega@internal@utils:json_object_filter_nulls([{~"point", gleam@json:string(erlang:element(2, Mask_position))}, {~"x_shift", gleam@json:float(erlang:element(3, Mask_position))}, {~"y_shift", gleam@json:float(erlang:element(4, Mask_position))}, {~"scale", gleam@json:float(erlang:element(5, Mask_position))}]).

-spec encode_file(telega@model@types:file()) -> gleam@json:json().
encode_file(File) ->
    telega@internal@utils:json_object_filter_nulls([{~"file_id", gleam@json:string(erlang:element(2, File))}, {~"file_unique_id", gleam@json:string(erlang:element(3, File))}, {~"file_size", gleam@json:nullable(erlang:element(4, File), fun gleam@json:int/1)}, {~"file_path", gleam@json:nullable(erlang:element(5, File), fun gleam@json:string/1)}]).

-spec encode_sticker(telega@model@types:sticker()) -> gleam@json:json().
encode_sticker(Sticker) ->
    telega@internal@utils:json_object_filter_nulls([{~"file_id", gleam@json:string(erlang:element(2, Sticker))}, {~"file_unique_id", gleam@json:string(erlang:element(3, Sticker))}, {~"type", gleam@json:string(erlang:element(4, Sticker))}, {~"width", gleam@json:int(erlang:element(5, Sticker))}, {~"height", gleam@json:int(erlang:element(6, Sticker))}, {~"is_animated", gleam@json:bool(erlang:element(7, Sticker))}, {~"is_video", gleam@json:bool(erlang:element(8, Sticker))}, {~"thumbnail", gleam@json:nullable(erlang:element(9, Sticker), fun encode_photo_size/1)}, {~"emoji", gleam@json:nullable(erlang:element(10, Sticker), fun gleam@json:string/1)}, {~"set_name", gleam@json:nullable(erlang:element(11, Sticker), fun gleam@json:string/1)}, {~"premium_animation", gleam@json:nullable(erlang:element(12, Sticker), fun encode_file/1)}, {~"mask_position", gleam@json:nullable(erlang:element(13, Sticker), fun encode_mask_position/1)}, {~"custom_emoji_id", gleam@json:nullable(erlang:element(14, Sticker), fun gleam@json:string/1)}, {~"needs_repainting", gleam@json:nullable(erlang:element(15, Sticker), fun gleam@json:bool/1)}, {~"file_size", gleam@json:nullable(erlang:element(16, Sticker), fun gleam@json:int/1)}]).

-spec encode_business_intro(telega@model@types:business_intro()) -> gleam@json:json().
encode_business_intro(Business_intro) ->
    telega@internal@utils:json_object_filter_nulls([{~"title", gleam@json:nullable(erlang:element(2, Business_intro), fun gleam@json:string/1)}, {~"message", gleam@json:nullable(erlang:element(3, Business_intro), fun gleam@json:string/1)}, {~"sticker", gleam@json:nullable(erlang:element(4, Business_intro), fun encode_sticker/1)}]).

-spec encode_location(telega@model@types:location()) -> gleam@json:json().
encode_location(Location) ->
    telega@internal@utils:json_object_filter_nulls([{~"latitude", gleam@json:float(erlang:element(2, Location))}, {~"longitude", gleam@json:float(erlang:element(3, Location))}, {~"horizontal_accuracy", gleam@json:nullable(erlang:element(4, Location), fun gleam@json:float/1)}, {~"live_period", gleam@json:nullable(erlang:element(5, Location), fun gleam@json:int/1)}, {~"heading", gleam@json:nullable(erlang:element(6, Location), fun gleam@json:int/1)}, {~"proximity_alert_radius", gleam@json:nullable(erlang:element(7, Location), fun gleam@json:int/1)}]).

-spec encode_business_location(telega@model@types:business_location()) -> gleam@json:json().
encode_business_location(Business_location) ->
    telega@internal@utils:json_object_filter_nulls([{~"address", gleam@json:string(erlang:element(2, Business_location))}, {~"location", gleam@json:nullable(erlang:element(3, Business_location), fun encode_location/1)}]).

-spec encode_business_messages_deleted(telega@model@types:business_messages_deleted()) -> gleam@json:json().
encode_business_messages_deleted(Business_messages_deleted) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:string(erlang:element(2, Business_messages_deleted))}, {~"chat", encode_chat(erlang:element(3, Business_messages_deleted))}, {~"message_ids", fun(_capture) ->
        gleam@json:array(_capture, fun gleam@json:int/1)
    end(erlang:element(4, Business_messages_deleted))}]).

-spec encode_business_opening_hours_interval(telega@model@types:business_opening_hours_interval()) -> gleam@json:json().
encode_business_opening_hours_interval(Business_opening_hours_interval) ->
    telega@internal@utils:json_object_filter_nulls([{~"opening_minute", gleam@json:int(erlang:element(2, Business_opening_hours_interval))}, {~"closing_minute", gleam@json:int(erlang:element(3, Business_opening_hours_interval))}]).

-spec encode_business_opening_hours(telega@model@types:business_opening_hours()) -> gleam@json:json().
encode_business_opening_hours(Business_opening_hours) ->
    telega@internal@utils:json_object_filter_nulls([{~"time_zone_name", gleam@json:string(erlang:element(2, Business_opening_hours))}, {~"opening_hours", fun(_capture) ->
        gleam@json:array(_capture, fun encode_business_opening_hours_interval/1)
    end(erlang:element(3, Business_opening_hours))}]).

-spec encode_callback_game(telega@model@types:callback_game()) -> gleam@json:json().
encode_callback_game(_) ->
    telega@internal@utils:json_object_filter_nulls([]).

-spec encode_inaccessible_message(telega@model@types:inaccessible_message()) -> gleam@json:json().
encode_inaccessible_message(Inaccessible_message) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat", encode_chat(erlang:element(2, Inaccessible_message))}, {~"message_id", gleam@json:int(erlang:element(3, Inaccessible_message))}, {~"date", gleam@json:int(erlang:element(4, Inaccessible_message))}]).

-spec encode_disabled_button(telega@model@types:disabled_button()) -> gleam@json:json().
encode_disabled_button(_) ->
    telega@internal@utils:json_object_filter_nulls([]).

-spec encode_copy_text_button(telega@model@types:copy_text_button()) -> gleam@json:json().
encode_copy_text_button(Copy_text_button) ->
    telega@internal@utils:json_object_filter_nulls([{~"text", gleam@json:string(erlang:element(2, Copy_text_button))}]).

-spec encode_switch_inline_query_chosen_chat(telega@model@types:switch_inline_query_chosen_chat()) -> gleam@json:json().
encode_switch_inline_query_chosen_chat(Switch_inline_query_chosen_chat) ->
    telega@internal@utils:json_object_filter_nulls([{~"query", gleam@json:nullable(erlang:element(2, Switch_inline_query_chosen_chat), fun gleam@json:string/1)}, {~"allow_user_chats", gleam@json:nullable(erlang:element(3, Switch_inline_query_chosen_chat), fun gleam@json:bool/1)}, {~"allow_bot_chats", gleam@json:nullable(erlang:element(4, Switch_inline_query_chosen_chat), fun gleam@json:bool/1)}, {~"allow_group_chats", gleam@json:nullable(erlang:element(5, Switch_inline_query_chosen_chat), fun gleam@json:bool/1)}, {~"allow_channel_chats", gleam@json:nullable(erlang:element(6, Switch_inline_query_chosen_chat), fun gleam@json:bool/1)}]).

-spec encode_login_url(telega@model@types:login_url()) -> gleam@json:json().
encode_login_url(Login_url) ->
    telega@internal@utils:json_object_filter_nulls([{~"url", gleam@json:string(erlang:element(2, Login_url))}, {~"forward_text", gleam@json:nullable(erlang:element(3, Login_url), fun gleam@json:string/1)}, {~"bot_username", gleam@json:nullable(erlang:element(4, Login_url), fun gleam@json:string/1)}, {~"request_write_access", gleam@json:nullable(erlang:element(5, Login_url), fun gleam@json:bool/1)}]).

-spec encode_web_app_info(telega@model@types:web_app_info()) -> gleam@json:json().
encode_web_app_info(Web_app_info) ->
    telega@internal@utils:json_object_filter_nulls([{~"url", gleam@json:string(erlang:element(2, Web_app_info))}]).

-spec encode_inline_keyboard_button(telega@model@types:inline_keyboard_button()) -> gleam@json:json().
encode_inline_keyboard_button(Inline_keyboard_button) ->
    telega@internal@utils:json_object_filter_nulls([{~"text", gleam@json:string(erlang:element(2, Inline_keyboard_button))}, {~"icon_custom_emoji_id", gleam@json:nullable(erlang:element(3, Inline_keyboard_button), fun gleam@json:string/1)}, {~"style", gleam@json:nullable(erlang:element(4, Inline_keyboard_button), fun gleam@json:string/1)}, {~"url", gleam@json:nullable(erlang:element(5, Inline_keyboard_button), fun gleam@json:string/1)}, {~"callback_data", gleam@json:nullable(erlang:element(6, Inline_keyboard_button), fun gleam@json:string/1)}, {~"web_app", gleam@json:nullable(erlang:element(7, Inline_keyboard_button), fun encode_web_app_info/1)}, {~"login_url", gleam@json:nullable(erlang:element(8, Inline_keyboard_button), fun encode_login_url/1)}, {~"switch_inline_query", gleam@json:nullable(erlang:element(9, Inline_keyboard_button), fun gleam@json:string/1)}, {~"switch_inline_query_current_chat", gleam@json:nullable(erlang:element(10, Inline_keyboard_button), fun gleam@json:string/1)}, {~"switch_inline_query_chosen_chat", gleam@json:nullable(erlang:element(11, Inline_keyboard_button), fun encode_switch_inline_query_chosen_chat/1)}, {~"copy_text", gleam@json:nullable(erlang:element(12, Inline_keyboard_button), fun encode_copy_text_button/1)}, {~"callback_game", gleam@json:nullable(erlang:element(13, Inline_keyboard_button), fun encode_callback_game/1)}, {~"pay", gleam@json:nullable(erlang:element(14, Inline_keyboard_button), fun gleam@json:bool/1)}, {~"disabled", gleam@json:nullable(erlang:element(15, Inline_keyboard_button), fun encode_disabled_button/1)}]).

-spec encode_inline_keyboard_markup(telega@model@types:inline_keyboard_markup()) -> gleam@json:json().
encode_inline_keyboard_markup(Inline_keyboard_markup) ->
    telega@internal@utils:json_object_filter_nulls([{~"inline_keyboard", fun(Rows) ->
        gleam@json:array(Rows, fun(Row) ->
            gleam@json:array(Row, fun encode_inline_keyboard_button/1)
        end)
    end(erlang:element(2, Inline_keyboard_markup))}, {~"force_reply", gleam@json:nullable(erlang:element(3, Inline_keyboard_markup), fun gleam@json:bool/1)}]).

-spec encode_web_app_data(telega@model@types:web_app_data()) -> gleam@json:json().
encode_web_app_data(Web_app_data) ->
    telega@internal@utils:json_object_filter_nulls([{~"data", gleam@json:string(erlang:element(2, Web_app_data))}, {~"button_text", gleam@json:string(erlang:element(3, Web_app_data))}]).

-spec encode_video_chat_participants_invited(telega@model@types:video_chat_participants_invited()) -> gleam@json:json().
encode_video_chat_participants_invited(Video_chat_participants_invited) ->
    telega@internal@utils:json_object_filter_nulls([{~"users", fun(_capture) ->
        gleam@json:array(_capture, fun encode_user/1)
    end(erlang:element(2, Video_chat_participants_invited))}]).

-spec encode_video_chat_ended(telega@model@types:video_chat_ended()) -> gleam@json:json().
encode_video_chat_ended(Video_chat_ended) ->
    telega@internal@utils:json_object_filter_nulls([{~"duration", gleam@json:int(erlang:element(2, Video_chat_ended))}]).

-spec encode_video_chat_started(telega@model@types:video_chat_started()) -> gleam@json:json().
encode_video_chat_started(_) ->
    telega@internal@utils:json_object_filter_nulls([]).

-spec encode_video_chat_scheduled(telega@model@types:video_chat_scheduled()) -> gleam@json:json().
encode_video_chat_scheduled(Video_chat_scheduled) ->
    telega@internal@utils:json_object_filter_nulls([{~"start_date", gleam@json:int(erlang:element(2, Video_chat_scheduled))}]).

-spec encode_star_amount(telega@model@types:star_amount()) -> gleam@json:json().
encode_star_amount(Star_amount) ->
    telega@internal@utils:json_object_filter_nulls([{~"amount", gleam@json:int(erlang:element(2, Star_amount))}, {~"nanostar_amount", gleam@json:nullable(erlang:element(3, Star_amount), fun gleam@json:int/1)}]).

-spec encode_suggested_post_price(telega@model@types:suggested_post_price()) -> gleam@json:json().
encode_suggested_post_price(Suggested_post_price) ->
    telega@internal@utils:json_object_filter_nulls([{~"currency", gleam@json:string(erlang:element(2, Suggested_post_price))}, {~"amount", gleam@json:int(erlang:element(3, Suggested_post_price))}]).

-spec encode_message_entity(telega@model@types:message_entity()) -> gleam@json:json().
encode_message_entity(Message_entity) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Message_entity))}, {~"offset", gleam@json:int(erlang:element(3, Message_entity))}, {~"length", gleam@json:int(erlang:element(4, Message_entity))}, {~"url", gleam@json:nullable(erlang:element(5, Message_entity), fun gleam@json:string/1)}, {~"user", gleam@json:nullable(erlang:element(6, Message_entity), fun encode_user/1)}, {~"language", gleam@json:nullable(erlang:element(7, Message_entity), fun gleam@json:string/1)}, {~"custom_emoji_id", gleam@json:nullable(erlang:element(8, Message_entity), fun gleam@json:string/1)}, {~"unix_time", gleam@json:nullable(erlang:element(9, Message_entity), fun gleam@json:int/1)}, {~"date_time_format", gleam@json:nullable(erlang:element(10, Message_entity), fun gleam@json:string/1)}]).

-spec encode_paid_message_price_changed(telega@model@types:paid_message_price_changed()) -> gleam@json:json().
encode_paid_message_price_changed(Paid_message_price_changed) ->
    telega@internal@utils:json_object_filter_nulls([{~"paid_message_star_count", gleam@json:int(erlang:element(2, Paid_message_price_changed))}]).

-spec encode_managed_bot_created(telega@model@types:managed_bot_created()) -> gleam@json:json().
encode_managed_bot_created(Managed_bot_created) ->
    telega@internal@utils:json_object_filter_nulls([{~"bot", encode_user(erlang:element(2, Managed_bot_created))}]).

-spec encode_giveaway_winners(telega@model@types:giveaway_winners()) -> gleam@json:json().
encode_giveaway_winners(Giveaway_winners) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat", encode_chat(erlang:element(2, Giveaway_winners))}, {~"giveaway_message_id", gleam@json:int(erlang:element(3, Giveaway_winners))}, {~"winners_selection_date", gleam@json:int(erlang:element(4, Giveaway_winners))}, {~"winner_count", gleam@json:int(erlang:element(5, Giveaway_winners))}, {~"winners", fun(_capture) ->
        gleam@json:array(_capture, fun encode_user/1)
    end(erlang:element(6, Giveaway_winners))}, {~"additional_chat_count", gleam@json:nullable(erlang:element(7, Giveaway_winners), fun gleam@json:int/1)}, {~"prize_star_count", gleam@json:nullable(erlang:element(8, Giveaway_winners), fun gleam@json:int/1)}, {~"premium_subscription_month_count", gleam@json:nullable(erlang:element(9, Giveaway_winners), fun gleam@json:int/1)}, {~"unclaimed_prize_count", gleam@json:nullable(erlang:element(10, Giveaway_winners), fun gleam@json:int/1)}, {~"only_new_members", gleam@json:nullable(erlang:element(11, Giveaway_winners), fun gleam@json:bool/1)}, {~"was_refunded", gleam@json:nullable(erlang:element(12, Giveaway_winners), fun gleam@json:bool/1)}, {~"prize_description", gleam@json:nullable(erlang:element(13, Giveaway_winners), fun gleam@json:string/1)}]).

-spec encode_giveaway(telega@model@types:giveaway()) -> gleam@json:json().
encode_giveaway(Giveaway) ->
    telega@internal@utils:json_object_filter_nulls([{~"chats", fun(_capture) ->
        gleam@json:array(_capture, fun encode_chat/1)
    end(erlang:element(2, Giveaway))}, {~"winners_selection_date", gleam@json:int(erlang:element(3, Giveaway))}, {~"winner_count", gleam@json:int(erlang:element(4, Giveaway))}, {~"only_new_members", gleam@json:nullable(erlang:element(5, Giveaway), fun gleam@json:bool/1)}, {~"has_public_winners", gleam@json:nullable(erlang:element(6, Giveaway), fun gleam@json:bool/1)}, {~"prize_description", gleam@json:nullable(erlang:element(7, Giveaway), fun gleam@json:string/1)}, {~"country_codes", gleam@json:nullable(erlang:element(8, Giveaway), fun(_capture) ->
        gleam@json:array(_capture, fun gleam@json:string/1)
    end)}, {~"prize_star_count", gleam@json:nullable(erlang:element(9, Giveaway), fun gleam@json:int/1)}, {~"premium_subscription_month_count", gleam@json:nullable(erlang:element(10, Giveaway), fun gleam@json:int/1)}]).

-spec encode_giveaway_created(telega@model@types:giveaway_created()) -> gleam@json:json().
encode_giveaway_created(Giveaway_created) ->
    telega@internal@utils:json_object_filter_nulls([{~"prize_star_count", gleam@json:nullable(erlang:element(2, Giveaway_created), fun gleam@json:int/1)}]).

-spec encode_general_forum_topic_unhidden(telega@model@types:general_forum_topic_unhidden()) -> gleam@json:json().
encode_general_forum_topic_unhidden(_) ->
    telega@internal@utils:json_object_filter_nulls([]).

-spec encode_general_forum_topic_hidden(telega@model@types:general_forum_topic_hidden()) -> gleam@json:json().
encode_general_forum_topic_hidden(_) ->
    telega@internal@utils:json_object_filter_nulls([]).

-spec encode_forum_topic_reopened(telega@model@types:forum_topic_reopened()) -> gleam@json:json().
encode_forum_topic_reopened(_) ->
    telega@internal@utils:json_object_filter_nulls([]).

-spec encode_forum_topic_closed(telega@model@types:forum_topic_closed()) -> gleam@json:json().
encode_forum_topic_closed(_) ->
    telega@internal@utils:json_object_filter_nulls([]).

-spec encode_forum_topic_edited(telega@model@types:forum_topic_edited()) -> gleam@json:json().
encode_forum_topic_edited(Forum_topic_edited) ->
    telega@internal@utils:json_object_filter_nulls([{~"name", gleam@json:nullable(erlang:element(2, Forum_topic_edited), fun gleam@json:string/1)}, {~"icon_custom_emoji_id", gleam@json:nullable(erlang:element(3, Forum_topic_edited), fun gleam@json:string/1)}]).

-spec encode_forum_topic_created(telega@model@types:forum_topic_created()) -> gleam@json:json().
encode_forum_topic_created(Forum_topic_created) ->
    telega@internal@utils:json_object_filter_nulls([{~"name", gleam@json:string(erlang:element(2, Forum_topic_created))}, {~"icon_color", gleam@json:int(erlang:element(3, Forum_topic_created))}, {~"icon_custom_emoji_id", gleam@json:nullable(erlang:element(4, Forum_topic_created), fun gleam@json:string/1)}, {~"is_name_implicit", gleam@json:nullable(erlang:element(5, Forum_topic_created), fun gleam@json:bool/1)}]).

-spec encode_direct_message_price_changed(telega@model@types:direct_message_price_changed()) -> gleam@json:json().
encode_direct_message_price_changed(Direct_message_price_changed) ->
    telega@internal@utils:json_object_filter_nulls([{~"are_direct_messages_enabled", gleam@json:bool(erlang:element(2, Direct_message_price_changed))}, {~"direct_message_star_count", gleam@json:nullable(erlang:element(3, Direct_message_price_changed), fun gleam@json:int/1)}]).

-spec encode_community_chat_removed(telega@model@types:community_chat_removed()) -> gleam@json:json().
encode_community_chat_removed(_) ->
    telega@internal@utils:json_object_filter_nulls([]).

-spec encode_community(telega@model@types:community()) -> gleam@json:json().
encode_community(Community) ->
    telega@internal@utils:json_object_filter_nulls([{~"id", gleam@json:int(erlang:element(2, Community))}, {~"name", gleam@json:string(erlang:element(3, Community))}]).

-spec encode_community_chat_joined(telega@model@types:community_chat_joined()) -> gleam@json:json().
encode_community_chat_joined(Community_chat_joined) ->
    telega@internal@utils:json_object_filter_nulls([{~"community", encode_community(erlang:element(2, Community_chat_joined))}]).

-spec encode_community_chat_added(telega@model@types:community_chat_added()) -> gleam@json:json().
encode_community_chat_added(Community_chat_added) ->
    telega@internal@utils:json_object_filter_nulls([{~"community", encode_community(erlang:element(2, Community_chat_added))}]).

-spec encode_checklist_task(telega@model@types:checklist_task()) -> gleam@json:json().
encode_checklist_task(Checklist_task) ->
    telega@internal@utils:json_object_filter_nulls([{~"id", gleam@json:int(erlang:element(2, Checklist_task))}, {~"text", gleam@json:string(erlang:element(3, Checklist_task))}, {~"text_entities", gleam@json:nullable(erlang:element(4, Checklist_task), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"completed_by_user", gleam@json:nullable(erlang:element(5, Checklist_task), fun encode_user/1)}, {~"completed_by_chat", gleam@json:nullable(erlang:element(6, Checklist_task), fun encode_chat/1)}, {~"completion_date", gleam@json:nullable(erlang:element(7, Checklist_task), fun gleam@json:int/1)}]).

-spec encode_background_type(telega@model@types:background_type()) -> gleam@json:json().
encode_background_type(Value) ->
    case Value of
        {background_type_fill_background_type, Inner_value} ->
            encode_background_type_fill(Inner_value);

        {background_type_wallpaper_background_type, Inner_value@1} ->
            encode_background_type_wallpaper(Inner_value@1);

        {background_type_pattern_background_type, Inner_value@2} ->
            encode_background_type_pattern(Inner_value@2);

        {background_type_chat_theme_background_type, Inner_value@3} ->
            encode_background_type_chat_theme(Inner_value@3)
    end.

-spec encode_chat_background(telega@model@types:chat_background()) -> gleam@json:json().
encode_chat_background(Chat_background) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", encode_background_type(erlang:element(2, Chat_background))}]).

-spec encode_chat_boost_added(telega@model@types:chat_boost_added()) -> gleam@json:json().
encode_chat_boost_added(Chat_boost_added) ->
    telega@internal@utils:json_object_filter_nulls([{~"boost_count", gleam@json:int(erlang:element(2, Chat_boost_added))}]).

-spec encode_proximity_alert_triggered(telega@model@types:proximity_alert_triggered()) -> gleam@json:json().
encode_proximity_alert_triggered(Proximity_alert_triggered) ->
    telega@internal@utils:json_object_filter_nulls([{~"traveler", encode_user(erlang:element(2, Proximity_alert_triggered))}, {~"watcher", encode_user(erlang:element(3, Proximity_alert_triggered))}, {~"distance", gleam@json:int(erlang:element(4, Proximity_alert_triggered))}]).

-spec encode_encrypted_credentials(telega@model@types:encrypted_credentials()) -> gleam@json:json().
encode_encrypted_credentials(Encrypted_credentials) ->
    telega@internal@utils:json_object_filter_nulls([{~"data", gleam@json:string(erlang:element(2, Encrypted_credentials))}, {~"hash", gleam@json:string(erlang:element(3, Encrypted_credentials))}, {~"secret", gleam@json:string(erlang:element(4, Encrypted_credentials))}]).

-spec encode_passport_file(telega@model@types:passport_file()) -> gleam@json:json().
encode_passport_file(Passport_file) ->
    telega@internal@utils:json_object_filter_nulls([{~"file_id", gleam@json:string(erlang:element(2, Passport_file))}, {~"file_unique_id", gleam@json:string(erlang:element(3, Passport_file))}, {~"file_size", gleam@json:int(erlang:element(4, Passport_file))}, {~"file_date", gleam@json:int(erlang:element(5, Passport_file))}]).

-spec encode_encrypted_passport_element(telega@model@types:encrypted_passport_element()) -> gleam@json:json().
encode_encrypted_passport_element(Encrypted_passport_element) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Encrypted_passport_element))}, {~"data", gleam@json:nullable(erlang:element(3, Encrypted_passport_element), fun gleam@json:string/1)}, {~"phone_number", gleam@json:nullable(erlang:element(4, Encrypted_passport_element), fun gleam@json:string/1)}, {~"email", gleam@json:nullable(erlang:element(5, Encrypted_passport_element), fun gleam@json:string/1)}, {~"files", gleam@json:nullable(erlang:element(6, Encrypted_passport_element), fun(_capture) ->
        gleam@json:array(_capture, fun encode_passport_file/1)
    end)}, {~"front_side", gleam@json:nullable(erlang:element(7, Encrypted_passport_element), fun encode_passport_file/1)}, {~"reverse_side", gleam@json:nullable(erlang:element(8, Encrypted_passport_element), fun encode_passport_file/1)}, {~"selfie", gleam@json:nullable(erlang:element(9, Encrypted_passport_element), fun encode_passport_file/1)}, {~"translation", gleam@json:nullable(erlang:element(10, Encrypted_passport_element), fun(_capture) ->
        gleam@json:array(_capture, fun encode_passport_file/1)
    end)}, {~"hash", gleam@json:string(erlang:element(11, Encrypted_passport_element))}]).

-spec encode_passport_data(telega@model@types:passport_data()) -> gleam@json:json().
encode_passport_data(Passport_data) ->
    telega@internal@utils:json_object_filter_nulls([{~"data", fun(_capture) ->
        gleam@json:array(_capture, fun encode_encrypted_passport_element/1)
    end(erlang:element(2, Passport_data))}, {~"credentials", encode_encrypted_credentials(erlang:element(3, Passport_data))}]).

-spec encode_write_access_allowed(telega@model@types:write_access_allowed()) -> gleam@json:json().
encode_write_access_allowed(Write_access_allowed) ->
    telega@internal@utils:json_object_filter_nulls([{~"from_request", gleam@json:nullable(erlang:element(2, Write_access_allowed), fun gleam@json:bool/1)}, {~"web_app_name", gleam@json:nullable(erlang:element(3, Write_access_allowed), fun gleam@json:string/1)}, {~"from_attachment_menu", gleam@json:nullable(erlang:element(4, Write_access_allowed), fun gleam@json:bool/1)}]).

-spec encode_gift_background(telega@model@types:gift_background()) -> gleam@json:json().
encode_gift_background(Gift_background) ->
    telega@internal@utils:json_object_filter_nulls([{~"center_color", gleam@json:int(erlang:element(2, Gift_background))}, {~"edge_color", gleam@json:int(erlang:element(3, Gift_background))}, {~"text_color", gleam@json:int(erlang:element(4, Gift_background))}]).

-spec encode_gift(telega@model@types:gift()) -> gleam@json:json().
encode_gift(Gift) ->
    telega@internal@utils:json_object_filter_nulls([{~"id", gleam@json:string(erlang:element(2, Gift))}, {~"sticker", encode_sticker(erlang:element(3, Gift))}, {~"star_count", gleam@json:int(erlang:element(4, Gift))}, {~"upgrade_star_count", gleam@json:nullable(erlang:element(5, Gift), fun gleam@json:int/1)}, {~"is_premium", gleam@json:nullable(erlang:element(6, Gift), fun gleam@json:bool/1)}, {~"has_colors", gleam@json:nullable(erlang:element(7, Gift), fun gleam@json:bool/1)}, {~"total_count", gleam@json:nullable(erlang:element(8, Gift), fun gleam@json:int/1)}, {~"remaining_count", gleam@json:nullable(erlang:element(9, Gift), fun gleam@json:int/1)}, {~"personal_total_count", gleam@json:nullable(erlang:element(10, Gift), fun gleam@json:int/1)}, {~"personal_remaining_count", gleam@json:nullable(erlang:element(11, Gift), fun gleam@json:int/1)}, {~"background", gleam@json:nullable(erlang:element(12, Gift), fun encode_gift_background/1)}, {~"unique_gift_variant_count", gleam@json:nullable(erlang:element(13, Gift), fun gleam@json:int/1)}, {~"publisher_chat", gleam@json:nullable(erlang:element(14, Gift), fun encode_chat/1)}]).

-spec encode_gift_info(telega@model@types:gift_info()) -> gleam@json:json().
encode_gift_info(Gift_info) ->
    telega@internal@utils:json_object_filter_nulls([{~"gift", encode_gift(erlang:element(2, Gift_info))}, {~"owned_gift_id", gleam@json:nullable(erlang:element(3, Gift_info), fun gleam@json:string/1)}, {~"convert_star_count", gleam@json:nullable(erlang:element(4, Gift_info), fun gleam@json:int/1)}, {~"prepaid_upgrade_star_count", gleam@json:nullable(erlang:element(5, Gift_info), fun gleam@json:int/1)}, {~"is_upgrade_separate", gleam@json:nullable(erlang:element(6, Gift_info), fun gleam@json:bool/1)}, {~"can_be_upgraded", gleam@json:nullable(erlang:element(7, Gift_info), fun gleam@json:bool/1)}, {~"text", gleam@json:nullable(erlang:element(8, Gift_info), fun gleam@json:string/1)}, {~"entities", gleam@json:nullable(erlang:element(9, Gift_info), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"is_private", gleam@json:nullable(erlang:element(10, Gift_info), fun gleam@json:bool/1)}, {~"unique_gift_number", gleam@json:nullable(erlang:element(11, Gift_info), fun gleam@json:int/1)}]).

-spec encode_unique_gift_colors(telega@model@types:unique_gift_colors()) -> gleam@json:json().
encode_unique_gift_colors(Unique_gift_colors) ->
    telega@internal@utils:json_object_filter_nulls([{~"model_custom_emoji_id", gleam@json:string(erlang:element(2, Unique_gift_colors))}, {~"symbol_custom_emoji_id", gleam@json:string(erlang:element(3, Unique_gift_colors))}, {~"light_theme_main_color", gleam@json:int(erlang:element(4, Unique_gift_colors))}, {~"light_theme_other_colors", fun(_capture) ->
        gleam@json:array(_capture, fun gleam@json:int/1)
    end(erlang:element(5, Unique_gift_colors))}, {~"dark_theme_main_color", gleam@json:int(erlang:element(6, Unique_gift_colors))}, {~"dark_theme_other_colors", fun(_capture) ->
        gleam@json:array(_capture, fun gleam@json:int/1)
    end(erlang:element(7, Unique_gift_colors))}]).

-spec encode_unique_gift_backdrop_colors(telega@model@types:unique_gift_backdrop_colors()) -> gleam@json:json().
encode_unique_gift_backdrop_colors(Unique_gift_backdrop_colors) ->
    telega@internal@utils:json_object_filter_nulls([{~"center_color", gleam@json:int(erlang:element(2, Unique_gift_backdrop_colors))}, {~"edge_color", gleam@json:int(erlang:element(3, Unique_gift_backdrop_colors))}, {~"symbol_color", gleam@json:int(erlang:element(4, Unique_gift_backdrop_colors))}, {~"text_color", gleam@json:int(erlang:element(5, Unique_gift_backdrop_colors))}]).

-spec encode_unique_gift_backdrop(telega@model@types:unique_gift_backdrop()) -> gleam@json:json().
encode_unique_gift_backdrop(Unique_gift_backdrop) ->
    telega@internal@utils:json_object_filter_nulls([{~"name", gleam@json:string(erlang:element(2, Unique_gift_backdrop))}, {~"colors", encode_unique_gift_backdrop_colors(erlang:element(3, Unique_gift_backdrop))}, {~"rarity_per_mille", gleam@json:int(erlang:element(4, Unique_gift_backdrop))}]).

-spec encode_unique_gift_symbol(telega@model@types:unique_gift_symbol()) -> gleam@json:json().
encode_unique_gift_symbol(Unique_gift_symbol) ->
    telega@internal@utils:json_object_filter_nulls([{~"name", gleam@json:string(erlang:element(2, Unique_gift_symbol))}, {~"sticker", encode_sticker(erlang:element(3, Unique_gift_symbol))}, {~"rarity_per_mille", gleam@json:int(erlang:element(4, Unique_gift_symbol))}]).

-spec encode_unique_gift_model(telega@model@types:unique_gift_model()) -> gleam@json:json().
encode_unique_gift_model(Unique_gift_model) ->
    telega@internal@utils:json_object_filter_nulls([{~"name", gleam@json:string(erlang:element(2, Unique_gift_model))}, {~"sticker", encode_sticker(erlang:element(3, Unique_gift_model))}, {~"rarity_per_mille", gleam@json:int(erlang:element(4, Unique_gift_model))}, {~"rarity", gleam@json:nullable(erlang:element(5, Unique_gift_model), fun gleam@json:string/1)}]).

-spec encode_unique_gift(telega@model@types:unique_gift()) -> gleam@json:json().
encode_unique_gift(Unique_gift) ->
    telega@internal@utils:json_object_filter_nulls([{~"gift_id", gleam@json:string(erlang:element(2, Unique_gift))}, {~"base_name", gleam@json:string(erlang:element(3, Unique_gift))}, {~"name", gleam@json:string(erlang:element(4, Unique_gift))}, {~"number", gleam@json:int(erlang:element(5, Unique_gift))}, {~"model", encode_unique_gift_model(erlang:element(6, Unique_gift))}, {~"symbol", encode_unique_gift_symbol(erlang:element(7, Unique_gift))}, {~"backdrop", encode_unique_gift_backdrop(erlang:element(8, Unique_gift))}, {~"is_premium", gleam@json:nullable(erlang:element(9, Unique_gift), fun gleam@json:bool/1)}, {~"is_burned", gleam@json:nullable(erlang:element(10, Unique_gift), fun gleam@json:bool/1)}, {~"is_from_blockchain", gleam@json:nullable(erlang:element(11, Unique_gift), fun gleam@json:bool/1)}, {~"colors", gleam@json:nullable(erlang:element(12, Unique_gift), fun encode_unique_gift_colors/1)}, {~"publisher_chat", gleam@json:nullable(erlang:element(13, Unique_gift), fun encode_chat/1)}]).

-spec encode_unique_gift_info(telega@model@types:unique_gift_info()) -> gleam@json:json().
encode_unique_gift_info(Unique_gift_info) ->
    telega@internal@utils:json_object_filter_nulls([{~"gift", encode_unique_gift(erlang:element(2, Unique_gift_info))}, {~"origin", gleam@json:string(erlang:element(3, Unique_gift_info))}, {~"text", gleam@json:nullable(erlang:element(4, Unique_gift_info), fun gleam@json:string/1)}, {~"entities", gleam@json:nullable(erlang:element(5, Unique_gift_info), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"is_private", gleam@json:nullable(erlang:element(6, Unique_gift_info), fun gleam@json:bool/1)}, {~"last_resale_currency", gleam@json:nullable(erlang:element(7, Unique_gift_info), fun gleam@json:string/1)}, {~"last_resale_amount", gleam@json:nullable(erlang:element(8, Unique_gift_info), fun gleam@json:int/1)}, {~"owned_gift_id", gleam@json:nullable(erlang:element(9, Unique_gift_info), fun gleam@json:string/1)}, {~"transfer_star_count", gleam@json:nullable(erlang:element(10, Unique_gift_info), fun gleam@json:int/1)}, {~"next_transfer_date", gleam@json:nullable(erlang:element(11, Unique_gift_info), fun gleam@json:int/1)}]).

-spec encode_chat_shared(telega@model@types:chat_shared()) -> gleam@json:json().
encode_chat_shared(Chat_shared) ->
    telega@internal@utils:json_object_filter_nulls([{~"request_id", gleam@json:int(erlang:element(2, Chat_shared))}, {~"chat_id", gleam@json:int(erlang:element(3, Chat_shared))}, {~"title", gleam@json:nullable(erlang:element(4, Chat_shared), fun gleam@json:string/1)}, {~"username", gleam@json:nullable(erlang:element(5, Chat_shared), fun gleam@json:string/1)}, {~"photo", gleam@json:nullable(erlang:element(6, Chat_shared), fun(_capture) ->
        gleam@json:array(_capture, fun encode_photo_size/1)
    end)}]).

-spec encode_shared_user(telega@model@types:shared_user()) -> gleam@json:json().
encode_shared_user(Shared_user) ->
    telega@internal@utils:json_object_filter_nulls([{~"user_id", gleam@json:int(erlang:element(2, Shared_user))}, {~"first_name", gleam@json:nullable(erlang:element(3, Shared_user), fun gleam@json:string/1)}, {~"last_name", gleam@json:nullable(erlang:element(4, Shared_user), fun gleam@json:string/1)}, {~"username", gleam@json:nullable(erlang:element(5, Shared_user), fun gleam@json:string/1)}, {~"photo", gleam@json:nullable(erlang:element(6, Shared_user), fun(_capture) ->
        gleam@json:array(_capture, fun encode_photo_size/1)
    end)}]).

-spec encode_users_shared(telega@model@types:users_shared()) -> gleam@json:json().
encode_users_shared(Users_shared) ->
    telega@internal@utils:json_object_filter_nulls([{~"request_id", gleam@json:int(erlang:element(2, Users_shared))}, {~"users", fun(_capture) ->
        gleam@json:array(_capture, fun encode_shared_user/1)
    end(erlang:element(3, Users_shared))}]).

-spec encode_refunded_payment(telega@model@types:refunded_payment()) -> gleam@json:json().
encode_refunded_payment(Refunded_payment) ->
    telega@internal@utils:json_object_filter_nulls([{~"currency", gleam@json:string(erlang:element(2, Refunded_payment))}, {~"total_amount", gleam@json:int(erlang:element(3, Refunded_payment))}, {~"invoice_payload", gleam@json:string(erlang:element(4, Refunded_payment))}, {~"telegram_payment_charge_id", gleam@json:string(erlang:element(5, Refunded_payment))}, {~"provider_payment_charge_id", gleam@json:nullable(erlang:element(6, Refunded_payment), fun gleam@json:string/1)}]).

-spec encode_shipping_address(telega@model@types:shipping_address()) -> gleam@json:json().
encode_shipping_address(Shipping_address) ->
    telega@internal@utils:json_object_filter_nulls([{~"country_code", gleam@json:string(erlang:element(2, Shipping_address))}, {~"state", gleam@json:string(erlang:element(3, Shipping_address))}, {~"city", gleam@json:string(erlang:element(4, Shipping_address))}, {~"street_line1", gleam@json:string(erlang:element(5, Shipping_address))}, {~"street_line2", gleam@json:string(erlang:element(6, Shipping_address))}, {~"post_code", gleam@json:string(erlang:element(7, Shipping_address))}]).

-spec encode_order_info(telega@model@types:order_info()) -> gleam@json:json().
encode_order_info(Order_info) ->
    telega@internal@utils:json_object_filter_nulls([{~"name", gleam@json:nullable(erlang:element(2, Order_info), fun gleam@json:string/1)}, {~"phone_number", gleam@json:nullable(erlang:element(3, Order_info), fun gleam@json:string/1)}, {~"email", gleam@json:nullable(erlang:element(4, Order_info), fun gleam@json:string/1)}, {~"shipping_address", gleam@json:nullable(erlang:element(5, Order_info), fun encode_shipping_address/1)}]).

-spec encode_successful_payment(telega@model@types:successful_payment()) -> gleam@json:json().
encode_successful_payment(Successful_payment) ->
    telega@internal@utils:json_object_filter_nulls([{~"currency", gleam@json:string(erlang:element(2, Successful_payment))}, {~"total_amount", gleam@json:int(erlang:element(3, Successful_payment))}, {~"invoice_payload", gleam@json:string(erlang:element(4, Successful_payment))}, {~"subscription_expiration_date", gleam@json:nullable(erlang:element(5, Successful_payment), fun gleam@json:int/1)}, {~"is_recurring", gleam@json:nullable(erlang:element(6, Successful_payment), fun gleam@json:bool/1)}, {~"is_first_recurring", gleam@json:nullable(erlang:element(7, Successful_payment), fun gleam@json:bool/1)}, {~"shipping_option_id", gleam@json:nullable(erlang:element(8, Successful_payment), fun gleam@json:string/1)}, {~"order_info", gleam@json:nullable(erlang:element(9, Successful_payment), fun encode_order_info/1)}, {~"telegram_payment_charge_id", gleam@json:string(erlang:element(10, Successful_payment))}, {~"provider_payment_charge_id", gleam@json:string(erlang:element(11, Successful_payment))}]).

-spec encode_invoice(telega@model@types:invoice()) -> gleam@json:json().
encode_invoice(Invoice) ->
    telega@internal@utils:json_object_filter_nulls([{~"title", gleam@json:string(erlang:element(2, Invoice))}, {~"description", gleam@json:string(erlang:element(3, Invoice))}, {~"start_parameter", gleam@json:string(erlang:element(4, Invoice))}, {~"currency", gleam@json:string(erlang:element(5, Invoice))}, {~"total_amount", gleam@json:int(erlang:element(6, Invoice))}]).

-spec encode_message_auto_delete_timer_changed(telega@model@types:message_auto_delete_timer_changed()) -> gleam@json:json().
encode_message_auto_delete_timer_changed(Message_auto_delete_timer_changed) ->
    telega@internal@utils:json_object_filter_nulls([{~"message_auto_delete_time", gleam@json:int(erlang:element(2, Message_auto_delete_timer_changed))}]).

-spec encode_chat_owner_changed(telega@model@types:chat_owner_changed()) -> gleam@json:json().
encode_chat_owner_changed(Chat_owner_changed) ->
    telega@internal@utils:json_object_filter_nulls([{~"new_owner", encode_user(erlang:element(2, Chat_owner_changed))}]).

-spec encode_chat_owner_left(telega@model@types:chat_owner_left()) -> gleam@json:json().
encode_chat_owner_left(Chat_owner_left) ->
    telega@internal@utils:json_object_filter_nulls([{~"new_owner", gleam@json:nullable(erlang:element(2, Chat_owner_left), fun encode_user/1)}]).

-spec encode_venue(telega@model@types:venue()) -> gleam@json:json().
encode_venue(Venue) ->
    telega@internal@utils:json_object_filter_nulls([{~"location", encode_location(erlang:element(2, Venue))}, {~"title", gleam@json:string(erlang:element(3, Venue))}, {~"address", gleam@json:string(erlang:element(4, Venue))}, {~"foursquare_id", gleam@json:nullable(erlang:element(5, Venue), fun gleam@json:string/1)}, {~"foursquare_type", gleam@json:nullable(erlang:element(6, Venue), fun gleam@json:string/1)}, {~"google_place_id", gleam@json:nullable(erlang:element(7, Venue), fun gleam@json:string/1)}, {~"google_place_type", gleam@json:nullable(erlang:element(8, Venue), fun gleam@json:string/1)}]).

-spec encode_video_quality(telega@model@types:video_quality()) -> gleam@json:json().
encode_video_quality(Video_quality) ->
    telega@internal@utils:json_object_filter_nulls([{~"file_id", gleam@json:string(erlang:element(2, Video_quality))}, {~"file_unique_id", gleam@json:string(erlang:element(3, Video_quality))}, {~"width", gleam@json:int(erlang:element(4, Video_quality))}, {~"height", gleam@json:int(erlang:element(5, Video_quality))}, {~"codec", gleam@json:string(erlang:element(6, Video_quality))}, {~"file_size", gleam@json:nullable(erlang:element(7, Video_quality), fun gleam@json:int/1)}]).

-spec encode_video(telega@model@types:video()) -> gleam@json:json().
encode_video(Video) ->
    telega@internal@utils:json_object_filter_nulls([{~"file_id", gleam@json:string(erlang:element(2, Video))}, {~"file_unique_id", gleam@json:string(erlang:element(3, Video))}, {~"width", gleam@json:int(erlang:element(4, Video))}, {~"height", gleam@json:int(erlang:element(5, Video))}, {~"duration", gleam@json:int(erlang:element(6, Video))}, {~"thumbnail", gleam@json:nullable(erlang:element(7, Video), fun encode_photo_size/1)}, {~"cover", gleam@json:nullable(erlang:element(8, Video), fun(_capture) ->
        gleam@json:array(_capture, fun encode_photo_size/1)
    end)}, {~"start_timestamp", gleam@json:nullable(erlang:element(9, Video), fun gleam@json:int/1)}, {~"qualities", gleam@json:nullable(erlang:element(10, Video), fun(_capture) ->
        gleam@json:array(_capture, fun encode_video_quality/1)
    end)}, {~"file_name", gleam@json:nullable(erlang:element(11, Video), fun gleam@json:string/1)}, {~"mime_type", gleam@json:nullable(erlang:element(12, Video), fun gleam@json:string/1)}, {~"file_size", gleam@json:nullable(erlang:element(13, Video), fun gleam@json:int/1)}]).

-spec encode_live_photo(telega@model@types:live_photo()) -> gleam@json:json().
encode_live_photo(Live_photo) ->
    telega@internal@utils:json_object_filter_nulls([{~"photo", gleam@json:nullable(erlang:element(2, Live_photo), fun(_capture) ->
        gleam@json:array(_capture, fun encode_photo_size/1)
    end)}, {~"file_id", gleam@json:string(erlang:element(3, Live_photo))}, {~"file_unique_id", gleam@json:string(erlang:element(4, Live_photo))}, {~"width", gleam@json:int(erlang:element(5, Live_photo))}, {~"height", gleam@json:int(erlang:element(6, Live_photo))}, {~"duration", gleam@json:int(erlang:element(7, Live_photo))}, {~"mime_type", gleam@json:nullable(erlang:element(8, Live_photo), fun gleam@json:string/1)}, {~"file_size", gleam@json:nullable(erlang:element(9, Live_photo), fun gleam@json:int/1)}]).

-spec encode_link(telega@model@types:link()) -> gleam@json:json().
encode_link(Link) ->
    telega@internal@utils:json_object_filter_nulls([{~"url", gleam@json:string(erlang:element(2, Link))}]).

-spec encode_poll_media(telega@model@types:poll_media()) -> gleam@json:json().
encode_poll_media(Poll_media) ->
    telega@internal@utils:json_object_filter_nulls([{~"animation", gleam@json:nullable(erlang:element(2, Poll_media), fun encode_animation/1)}, {~"audio", gleam@json:nullable(erlang:element(3, Poll_media), fun encode_audio/1)}, {~"document", gleam@json:nullable(erlang:element(4, Poll_media), fun encode_document/1)}, {~"link", gleam@json:nullable(erlang:element(5, Poll_media), fun encode_link/1)}, {~"live_photo", gleam@json:nullable(erlang:element(6, Poll_media), fun encode_live_photo/1)}, {~"location", gleam@json:nullable(erlang:element(7, Poll_media), fun encode_location/1)}, {~"photo", gleam@json:nullable(erlang:element(8, Poll_media), fun(_capture) ->
        gleam@json:array(_capture, fun encode_photo_size/1)
    end)}, {~"sticker", gleam@json:nullable(erlang:element(9, Poll_media), fun encode_sticker/1)}, {~"venue", gleam@json:nullable(erlang:element(10, Poll_media), fun encode_venue/1)}, {~"video", gleam@json:nullable(erlang:element(11, Poll_media), fun encode_video/1)}]).

-spec encode_poll_option(telega@model@types:poll_option()) -> gleam@json:json().
encode_poll_option(Poll_option) ->
    telega@internal@utils:json_object_filter_nulls([{~"persistent_id", gleam@json:string(erlang:element(2, Poll_option))}, {~"text", gleam@json:string(erlang:element(3, Poll_option))}, {~"text_entities", gleam@json:nullable(erlang:element(4, Poll_option), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"media", gleam@json:nullable(erlang:element(5, Poll_option), fun encode_poll_media/1)}, {~"voter_count", gleam@json:int(erlang:element(6, Poll_option))}, {~"added_by_user", gleam@json:nullable(erlang:element(7, Poll_option), fun encode_user/1)}, {~"added_by_chat", gleam@json:nullable(erlang:element(8, Poll_option), fun encode_chat/1)}, {~"addition_date", gleam@json:nullable(erlang:element(9, Poll_option), fun gleam@json:int/1)}]).

-spec encode_poll(telega@model@types:poll()) -> gleam@json:json().
encode_poll(Poll) ->
    telega@internal@utils:json_object_filter_nulls([{~"id", gleam@json:string(erlang:element(2, Poll))}, {~"question", gleam@json:string(erlang:element(3, Poll))}, {~"question_entities", gleam@json:nullable(erlang:element(4, Poll), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"options", fun(_capture) ->
        gleam@json:array(_capture, fun encode_poll_option/1)
    end(erlang:element(5, Poll))}, {~"total_voter_count", gleam@json:int(erlang:element(6, Poll))}, {~"is_closed", gleam@json:bool(erlang:element(7, Poll))}, {~"is_anonymous", gleam@json:bool(erlang:element(8, Poll))}, {~"type", gleam@json:string(erlang:element(9, Poll))}, {~"allows_multiple_answers", gleam@json:bool(erlang:element(10, Poll))}, {~"allows_revoting", gleam@json:bool(erlang:element(11, Poll))}, {~"members_only", gleam@json:bool(erlang:element(12, Poll))}, {~"country_codes", gleam@json:nullable(erlang:element(13, Poll), fun(_capture) ->
        gleam@json:array(_capture, fun gleam@json:string/1)
    end)}, {~"correct_option_ids", gleam@json:nullable(erlang:element(14, Poll), fun(_capture) ->
        gleam@json:array(_capture, fun gleam@json:int/1)
    end)}, {~"explanation", gleam@json:nullable(erlang:element(15, Poll), fun gleam@json:string/1)}, {~"explanation_entities", gleam@json:nullable(erlang:element(16, Poll), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"explanation_media", gleam@json:nullable(erlang:element(17, Poll), fun encode_poll_media/1)}, {~"open_period", gleam@json:nullable(erlang:element(18, Poll), fun gleam@json:int/1)}, {~"close_date", gleam@json:nullable(erlang:element(19, Poll), fun gleam@json:int/1)}, {~"description", gleam@json:nullable(erlang:element(20, Poll), fun gleam@json:string/1)}, {~"description_entities", gleam@json:nullable(erlang:element(21, Poll), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"media", gleam@json:nullable(erlang:element(22, Poll), fun encode_poll_media/1)}]).

-spec encode_game(telega@model@types:game()) -> gleam@json:json().
encode_game(Game) ->
    telega@internal@utils:json_object_filter_nulls([{~"title", gleam@json:string(erlang:element(2, Game))}, {~"description", gleam@json:string(erlang:element(3, Game))}, {~"photo", fun(_capture) ->
        gleam@json:array(_capture, fun encode_photo_size/1)
    end(erlang:element(4, Game))}, {~"text", gleam@json:nullable(erlang:element(5, Game), fun gleam@json:string/1)}, {~"text_entities", gleam@json:nullable(erlang:element(6, Game), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"animation", gleam@json:nullable(erlang:element(7, Game), fun encode_animation/1)}]).

-spec encode_dice(telega@model@types:dice()) -> gleam@json:json().
encode_dice(Dice) ->
    telega@internal@utils:json_object_filter_nulls([{~"emoji", gleam@json:string(erlang:element(2, Dice))}, {~"value", gleam@json:int(erlang:element(3, Dice))}]).

-spec encode_contact(telega@model@types:contact()) -> gleam@json:json().
encode_contact(Contact) ->
    telega@internal@utils:json_object_filter_nulls([{~"phone_number", gleam@json:string(erlang:element(2, Contact))}, {~"first_name", gleam@json:string(erlang:element(3, Contact))}, {~"last_name", gleam@json:nullable(erlang:element(4, Contact), fun gleam@json:string/1)}, {~"user_id", gleam@json:nullable(erlang:element(5, Contact), fun gleam@json:int/1)}, {~"vcard", gleam@json:nullable(erlang:element(6, Contact), fun gleam@json:string/1)}]).

-spec encode_checklist(telega@model@types:checklist()) -> gleam@json:json().
encode_checklist(Checklist) ->
    telega@internal@utils:json_object_filter_nulls([{~"title", gleam@json:string(erlang:element(2, Checklist))}, {~"title_entities", gleam@json:nullable(erlang:element(3, Checklist), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"tasks", fun(_capture) ->
        gleam@json:array(_capture, fun encode_checklist_task/1)
    end(erlang:element(4, Checklist))}, {~"others_can_add_tasks", gleam@json:nullable(erlang:element(5, Checklist), fun gleam@json:bool/1)}, {~"others_can_mark_tasks_as_done", gleam@json:nullable(erlang:element(6, Checklist), fun gleam@json:bool/1)}]).

-spec encode_voice(telega@model@types:voice()) -> gleam@json:json().
encode_voice(Voice) ->
    telega@internal@utils:json_object_filter_nulls([{~"file_id", gleam@json:string(erlang:element(2, Voice))}, {~"file_unique_id", gleam@json:string(erlang:element(3, Voice))}, {~"duration", gleam@json:int(erlang:element(4, Voice))}, {~"mime_type", gleam@json:nullable(erlang:element(5, Voice), fun gleam@json:string/1)}, {~"file_size", gleam@json:nullable(erlang:element(6, Voice), fun gleam@json:int/1)}]).

-spec encode_video_note(telega@model@types:video_note()) -> gleam@json:json().
encode_video_note(Video_note) ->
    telega@internal@utils:json_object_filter_nulls([{~"file_id", gleam@json:string(erlang:element(2, Video_note))}, {~"file_unique_id", gleam@json:string(erlang:element(3, Video_note))}, {~"length", gleam@json:int(erlang:element(4, Video_note))}, {~"duration", gleam@json:int(erlang:element(5, Video_note))}, {~"thumbnail", gleam@json:nullable(erlang:element(6, Video_note), fun encode_photo_size/1)}, {~"file_size", gleam@json:nullable(erlang:element(7, Video_note), fun gleam@json:int/1)}]).

-spec encode_story(telega@model@types:story()) -> gleam@json:json().
encode_story(Story) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat", encode_chat(erlang:element(2, Story))}, {~"id", gleam@json:int(erlang:element(3, Story))}]).

-spec encode_paid_media_video(telega@model@types:paid_media_video()) -> gleam@json:json().
encode_paid_media_video(Paid_media_video) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Paid_media_video))}, {~"video", encode_video(erlang:element(3, Paid_media_video))}]).

-spec encode_paid_media_preview(telega@model@types:paid_media_preview()) -> gleam@json:json().
encode_paid_media_preview(Paid_media_preview) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Paid_media_preview))}, {~"width", gleam@json:nullable(erlang:element(3, Paid_media_preview), fun gleam@json:int/1)}, {~"height", gleam@json:nullable(erlang:element(4, Paid_media_preview), fun gleam@json:int/1)}, {~"duration", gleam@json:nullable(erlang:element(5, Paid_media_preview), fun gleam@json:int/1)}]).

-spec encode_paid_media_photo(telega@model@types:paid_media_photo()) -> gleam@json:json().
encode_paid_media_photo(Paid_media_photo) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Paid_media_photo))}, {~"photo", fun(_capture) ->
        gleam@json:array(_capture, fun encode_photo_size/1)
    end(erlang:element(3, Paid_media_photo))}]).

-spec encode_paid_media_live_photo(telega@model@types:paid_media_live_photo()) -> gleam@json:json().
encode_paid_media_live_photo(Paid_media_live_photo) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Paid_media_live_photo))}, {~"live_photo", encode_live_photo(erlang:element(3, Paid_media_live_photo))}]).

-spec encode_paid_media(telega@model@types:paid_media()) -> gleam@json:json().
encode_paid_media(Value) ->
    case Value of
        {paid_media_live_photo_paid_media, Inner_value} ->
            encode_paid_media_live_photo(Inner_value);

        {paid_media_photo_paid_media, Inner_value@1} ->
            encode_paid_media_photo(Inner_value@1);

        {paid_media_preview_paid_media, Inner_value@2} ->
            encode_paid_media_preview(Inner_value@2);

        {paid_media_video_paid_media, Inner_value@3} ->
            encode_paid_media_video(Inner_value@3)
    end.

-spec encode_paid_media_info(telega@model@types:paid_media_info()) -> gleam@json:json().
encode_paid_media_info(Paid_media_info) ->
    telega@internal@utils:json_object_filter_nulls([{~"star_count", gleam@json:int(erlang:element(2, Paid_media_info))}, {~"paid_media", fun(_capture) ->
        gleam@json:array(_capture, fun encode_paid_media/1)
    end(erlang:element(3, Paid_media_info))}]).

-spec encode_rich_text_anchor(telega@model@types:rich_text_anchor()) -> gleam@json:json().
encode_rich_text_anchor(Rich_text_anchor) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_anchor))}, {~"name", gleam@json:string(erlang:element(3, Rich_text_anchor))}]).

-spec encode_rich_text_mathematical_expression(telega@model@types:rich_text_mathematical_expression()) -> gleam@json:json().
encode_rich_text_mathematical_expression(Rich_text_mathematical_expression) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_mathematical_expression))}, {~"expression", gleam@json:string(erlang:element(3, Rich_text_mathematical_expression))}]).

-spec encode_rich_text_custom_emoji(telega@model@types:rich_text_custom_emoji()) -> gleam@json:json().
encode_rich_text_custom_emoji(Rich_text_custom_emoji) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_custom_emoji))}, {~"custom_emoji_id", gleam@json:string(erlang:element(3, Rich_text_custom_emoji))}, {~"alternative_text", gleam@json:string(erlang:element(4, Rich_text_custom_emoji))}]).

-spec encode_rich_text_reference_link(telega@model@types:rich_text_reference_link()) -> gleam@json:json().
encode_rich_text_reference_link(Rich_text_reference_link) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_reference_link))}, {~"text", encode_rich_text(erlang:element(3, Rich_text_reference_link))}, {~"reference_name", gleam@json:string(erlang:element(4, Rich_text_reference_link))}]).

-spec encode_rich_text_reference(telega@model@types:rich_text_reference()) -> gleam@json:json().
encode_rich_text_reference(Rich_text_reference) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_reference))}, {~"text", encode_rich_text(erlang:element(3, Rich_text_reference))}, {~"name", gleam@json:string(erlang:element(4, Rich_text_reference))}]).

-spec encode_rich_text_anchor_link(telega@model@types:rich_text_anchor_link()) -> gleam@json:json().
encode_rich_text_anchor_link(Rich_text_anchor_link) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_anchor_link))}, {~"text", encode_rich_text(erlang:element(3, Rich_text_anchor_link))}, {~"anchor_name", gleam@json:string(erlang:element(4, Rich_text_anchor_link))}]).

-spec encode_rich_message_button(telega@model@types:rich_message_button()) -> gleam@json:json().
encode_rich_message_button(Rich_message_button) ->
    telega@internal@utils:json_object_filter_nulls([{~"text", encode_rich_text(erlang:element(2, Rich_message_button))}, {~"style", gleam@json:nullable(erlang:element(3, Rich_message_button), fun gleam@json:string/1)}, {~"url", gleam@json:nullable(erlang:element(4, Rich_message_button), fun gleam@json:string/1)}, {~"callback_data", gleam@json:nullable(erlang:element(5, Rich_message_button), fun gleam@json:string/1)}, {~"web_app", gleam@json:nullable(erlang:element(6, Rich_message_button), fun encode_web_app_info/1)}, {~"login_url", gleam@json:nullable(erlang:element(7, Rich_message_button), fun encode_login_url/1)}, {~"switch_inline_query", gleam@json:nullable(erlang:element(8, Rich_message_button), fun gleam@json:string/1)}, {~"switch_inline_query_current_chat", gleam@json:nullable(erlang:element(9, Rich_message_button), fun gleam@json:string/1)}, {~"switch_inline_query_chosen_chat", gleam@json:nullable(erlang:element(10, Rich_message_button), fun encode_switch_inline_query_chosen_chat/1)}, {~"copy_text", gleam@json:nullable(erlang:element(11, Rich_message_button), fun encode_copy_text_button/1)}, {~"disabled", gleam@json:nullable(erlang:element(12, Rich_message_button), fun encode_disabled_button/1)}]).

-spec encode_rich_text_button(telega@model@types:rich_text_button()) -> gleam@json:json().
encode_rich_text_button(Rich_text_button) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_button))}, {~"button", encode_rich_message_button(erlang:element(3, Rich_text_button))}]).

-spec encode_rich_text_bot_command(telega@model@types:rich_text_bot_command()) -> gleam@json:json().
encode_rich_text_bot_command(Rich_text_bot_command) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_bot_command))}, {~"text", encode_rich_text(erlang:element(3, Rich_text_bot_command))}, {~"bot_command", gleam@json:string(erlang:element(4, Rich_text_bot_command))}]).

-spec encode_rich_text_cashtag(telega@model@types:rich_text_cashtag()) -> gleam@json:json().
encode_rich_text_cashtag(Rich_text_cashtag) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_cashtag))}, {~"text", encode_rich_text(erlang:element(3, Rich_text_cashtag))}, {~"cashtag", gleam@json:string(erlang:element(4, Rich_text_cashtag))}]).

-spec encode_rich_text_hashtag(telega@model@types:rich_text_hashtag()) -> gleam@json:json().
encode_rich_text_hashtag(Rich_text_hashtag) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_hashtag))}, {~"text", encode_rich_text(erlang:element(3, Rich_text_hashtag))}, {~"hashtag", gleam@json:string(erlang:element(4, Rich_text_hashtag))}]).

-spec encode_rich_text_mention(telega@model@types:rich_text_mention()) -> gleam@json:json().
encode_rich_text_mention(Rich_text_mention) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_mention))}, {~"text", encode_rich_text(erlang:element(3, Rich_text_mention))}, {~"username", gleam@json:string(erlang:element(4, Rich_text_mention))}]).

-spec encode_rich_text_bank_card_number(telega@model@types:rich_text_bank_card_number()) -> gleam@json:json().
encode_rich_text_bank_card_number(Rich_text_bank_card_number) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_bank_card_number))}, {~"text", encode_rich_text(erlang:element(3, Rich_text_bank_card_number))}, {~"bank_card_number", gleam@json:string(erlang:element(4, Rich_text_bank_card_number))}]).

-spec encode_rich_text_phone_number(telega@model@types:rich_text_phone_number()) -> gleam@json:json().
encode_rich_text_phone_number(Rich_text_phone_number) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_phone_number))}, {~"text", encode_rich_text(erlang:element(3, Rich_text_phone_number))}, {~"phone_number", gleam@json:string(erlang:element(4, Rich_text_phone_number))}]).

-spec encode_rich_text_email_address(telega@model@types:rich_text_email_address()) -> gleam@json:json().
encode_rich_text_email_address(Rich_text_email_address) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_email_address))}, {~"text", encode_rich_text(erlang:element(3, Rich_text_email_address))}, {~"email_address", gleam@json:string(erlang:element(4, Rich_text_email_address))}]).

-spec encode_rich_text_url(telega@model@types:rich_text_url()) -> gleam@json:json().
encode_rich_text_url(Rich_text_url) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_url))}, {~"text", encode_rich_text(erlang:element(3, Rich_text_url))}, {~"url", gleam@json:string(erlang:element(4, Rich_text_url))}]).

-spec encode_rich_text_code(telega@model@types:rich_text_code()) -> gleam@json:json().
encode_rich_text_code(Rich_text_code) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_code))}, {~"text", encode_rich_text(erlang:element(3, Rich_text_code))}]).

-spec encode_rich_text_marked(telega@model@types:rich_text_marked()) -> gleam@json:json().
encode_rich_text_marked(Rich_text_marked) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_marked))}, {~"text", encode_rich_text(erlang:element(3, Rich_text_marked))}]).

-spec encode_rich_text_superscript(telega@model@types:rich_text_superscript()) -> gleam@json:json().
encode_rich_text_superscript(Rich_text_superscript) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_superscript))}, {~"text", encode_rich_text(erlang:element(3, Rich_text_superscript))}]).

-spec encode_rich_text_subscript(telega@model@types:rich_text_subscript()) -> gleam@json:json().
encode_rich_text_subscript(Rich_text_subscript) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_subscript))}, {~"text", encode_rich_text(erlang:element(3, Rich_text_subscript))}]).

-spec encode_rich_text_text_mention(telega@model@types:rich_text_text_mention()) -> gleam@json:json().
encode_rich_text_text_mention(Rich_text_text_mention) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_text_mention))}, {~"text", encode_rich_text(erlang:element(3, Rich_text_text_mention))}, {~"user", encode_user(erlang:element(4, Rich_text_text_mention))}]).

-spec encode_rich_text_date_time(telega@model@types:rich_text_date_time()) -> gleam@json:json().
encode_rich_text_date_time(Rich_text_date_time) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_date_time))}, {~"text", encode_rich_text(erlang:element(3, Rich_text_date_time))}, {~"unix_time", gleam@json:int(erlang:element(4, Rich_text_date_time))}, {~"date_time_format", gleam@json:string(erlang:element(5, Rich_text_date_time))}]).

-spec encode_rich_text_spoiler(telega@model@types:rich_text_spoiler()) -> gleam@json:json().
encode_rich_text_spoiler(Rich_text_spoiler) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_spoiler))}, {~"text", encode_rich_text(erlang:element(3, Rich_text_spoiler))}]).

-spec encode_rich_text_strikethrough(telega@model@types:rich_text_strikethrough()) -> gleam@json:json().
encode_rich_text_strikethrough(Rich_text_strikethrough) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_strikethrough))}, {~"text", encode_rich_text(erlang:element(3, Rich_text_strikethrough))}]).

-spec encode_rich_text_underline(telega@model@types:rich_text_underline()) -> gleam@json:json().
encode_rich_text_underline(Rich_text_underline) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_underline))}, {~"text", encode_rich_text(erlang:element(3, Rich_text_underline))}]).

-spec encode_rich_text_italic(telega@model@types:rich_text_italic()) -> gleam@json:json().
encode_rich_text_italic(Rich_text_italic) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_italic))}, {~"text", encode_rich_text(erlang:element(3, Rich_text_italic))}]).

-spec encode_rich_text_bold(telega@model@types:rich_text_bold()) -> gleam@json:json().
encode_rich_text_bold(Rich_text_bold) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_text_bold))}, {~"text", encode_rich_text(erlang:element(3, Rich_text_bold))}]).

-spec encode_rich_text(telega@model@types:rich_text()) -> gleam@json:json().
encode_rich_text(Value) ->
    case Value of
        {string_rich_text, Inner_value} ->
            gleam@json:string(Inner_value);

        {list_rich_text, Inner_value@1} ->
            gleam@json:array(Inner_value@1, fun encode_rich_text/1);

        {rich_text_bold_rich_text, Inner_value@2} ->
            encode_rich_text_bold(Inner_value@2);

        {rich_text_italic_rich_text, Inner_value@3} ->
            encode_rich_text_italic(Inner_value@3);

        {rich_text_underline_rich_text, Inner_value@4} ->
            encode_rich_text_underline(Inner_value@4);

        {rich_text_strikethrough_rich_text, Inner_value@5} ->
            encode_rich_text_strikethrough(Inner_value@5);

        {rich_text_spoiler_rich_text, Inner_value@6} ->
            encode_rich_text_spoiler(Inner_value@6);

        {rich_text_date_time_rich_text, Inner_value@7} ->
            encode_rich_text_date_time(Inner_value@7);

        {rich_text_text_mention_rich_text, Inner_value@8} ->
            encode_rich_text_text_mention(Inner_value@8);

        {rich_text_subscript_rich_text, Inner_value@9} ->
            encode_rich_text_subscript(Inner_value@9);

        {rich_text_superscript_rich_text, Inner_value@10} ->
            encode_rich_text_superscript(Inner_value@10);

        {rich_text_marked_rich_text, Inner_value@11} ->
            encode_rich_text_marked(Inner_value@11);

        {rich_text_code_rich_text, Inner_value@12} ->
            encode_rich_text_code(Inner_value@12);

        {rich_text_custom_emoji_rich_text, Inner_value@13} ->
            encode_rich_text_custom_emoji(Inner_value@13);

        {rich_text_mathematical_expression_rich_text, Inner_value@14} ->
            encode_rich_text_mathematical_expression(Inner_value@14);

        {rich_text_url_rich_text, Inner_value@15} ->
            encode_rich_text_url(Inner_value@15);

        {rich_text_email_address_rich_text, Inner_value@16} ->
            encode_rich_text_email_address(Inner_value@16);

        {rich_text_phone_number_rich_text, Inner_value@17} ->
            encode_rich_text_phone_number(Inner_value@17);

        {rich_text_bank_card_number_rich_text, Inner_value@18} ->
            encode_rich_text_bank_card_number(Inner_value@18);

        {rich_text_mention_rich_text, Inner_value@19} ->
            encode_rich_text_mention(Inner_value@19);

        {rich_text_hashtag_rich_text, Inner_value@20} ->
            encode_rich_text_hashtag(Inner_value@20);

        {rich_text_cashtag_rich_text, Inner_value@21} ->
            encode_rich_text_cashtag(Inner_value@21);

        {rich_text_bot_command_rich_text, Inner_value@22} ->
            encode_rich_text_bot_command(Inner_value@22);

        {rich_text_button_rich_text, Inner_value@23} ->
            encode_rich_text_button(Inner_value@23);

        {rich_text_anchor_rich_text, Inner_value@24} ->
            encode_rich_text_anchor(Inner_value@24);

        {rich_text_anchor_link_rich_text, Inner_value@25} ->
            encode_rich_text_anchor_link(Inner_value@25);

        {rich_text_reference_rich_text, Inner_value@26} ->
            encode_rich_text_reference(Inner_value@26);

        {rich_text_reference_link_rich_text, Inner_value@27} ->
            encode_rich_text_reference_link(Inner_value@27)
    end.

-spec encode_rich_block_thinking(telega@model@types:rich_block_thinking()) -> gleam@json:json().
encode_rich_block_thinking(Rich_block_thinking) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_block_thinking))}, {~"text", encode_rich_text(erlang:element(3, Rich_block_thinking))}]).

-spec encode_rich_block_caption(telega@model@types:rich_block_caption()) -> gleam@json:json().
encode_rich_block_caption(Rich_block_caption) ->
    telega@internal@utils:json_object_filter_nulls([{~"text", encode_rich_text(erlang:element(2, Rich_block_caption))}, {~"credit", gleam@json:nullable(erlang:element(3, Rich_block_caption), fun encode_rich_text/1)}]).

-spec encode_rich_block_voice_note(telega@model@types:rich_block_voice_note()) -> gleam@json:json().
encode_rich_block_voice_note(Rich_block_voice_note) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_block_voice_note))}, {~"voice_note", encode_voice(erlang:element(3, Rich_block_voice_note))}, {~"caption", gleam@json:nullable(erlang:element(4, Rich_block_voice_note), fun encode_rich_block_caption/1)}]).

-spec encode_rich_block_video(telega@model@types:rich_block_video()) -> gleam@json:json().
encode_rich_block_video(Rich_block_video) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_block_video))}, {~"video", encode_video(erlang:element(3, Rich_block_video))}, {~"has_spoiler", gleam@json:nullable(erlang:element(4, Rich_block_video), fun gleam@json:bool/1)}, {~"caption", gleam@json:nullable(erlang:element(5, Rich_block_video), fun encode_rich_block_caption/1)}]).

-spec encode_rich_block_photo(telega@model@types:rich_block_photo()) -> gleam@json:json().
encode_rich_block_photo(Rich_block_photo) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_block_photo))}, {~"photo", fun(_capture) ->
        gleam@json:array(_capture, fun encode_photo_size/1)
    end(erlang:element(3, Rich_block_photo))}, {~"has_spoiler", gleam@json:nullable(erlang:element(4, Rich_block_photo), fun gleam@json:bool/1)}, {~"caption", gleam@json:nullable(erlang:element(5, Rich_block_photo), fun encode_rich_block_caption/1)}]).

-spec encode_rich_block_document(telega@model@types:rich_block_document()) -> gleam@json:json().
encode_rich_block_document(Rich_block_document) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_block_document))}, {~"document", encode_document(erlang:element(3, Rich_block_document))}, {~"caption", gleam@json:nullable(erlang:element(4, Rich_block_document), fun encode_rich_block_caption/1)}]).

-spec encode_rich_block_audio(telega@model@types:rich_block_audio()) -> gleam@json:json().
encode_rich_block_audio(Rich_block_audio) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_block_audio))}, {~"audio", encode_audio(erlang:element(3, Rich_block_audio))}, {~"caption", gleam@json:nullable(erlang:element(4, Rich_block_audio), fun encode_rich_block_caption/1)}]).

-spec encode_rich_block_animation(telega@model@types:rich_block_animation()) -> gleam@json:json().
encode_rich_block_animation(Rich_block_animation) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_block_animation))}, {~"animation", encode_animation(erlang:element(3, Rich_block_animation))}, {~"has_spoiler", gleam@json:nullable(erlang:element(4, Rich_block_animation), fun gleam@json:bool/1)}, {~"caption", gleam@json:nullable(erlang:element(5, Rich_block_animation), fun encode_rich_block_caption/1)}]).

-spec encode_rich_block_buttons(telega@model@types:rich_block_buttons()) -> gleam@json:json().
encode_rich_block_buttons(Rich_block_buttons) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_block_buttons))}, {~"buttons", fun(_capture) ->
        gleam@json:array(_capture, fun encode_rich_message_button/1)
    end(erlang:element(3, Rich_block_buttons))}, {~"align", gleam@json:nullable(erlang:element(4, Rich_block_buttons), fun gleam@json:string/1)}]).

-spec encode_rich_block_map(telega@model@types:rich_block_map()) -> gleam@json:json().
encode_rich_block_map(Rich_block_map) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_block_map))}, {~"location", encode_location(erlang:element(3, Rich_block_map))}, {~"zoom", gleam@json:int(erlang:element(4, Rich_block_map))}, {~"width", gleam@json:int(erlang:element(5, Rich_block_map))}, {~"height", gleam@json:int(erlang:element(6, Rich_block_map))}, {~"caption", gleam@json:nullable(erlang:element(7, Rich_block_map), fun encode_rich_block_caption/1)}]).

-spec encode_rich_block_table_cell(telega@model@types:rich_block_table_cell()) -> gleam@json:json().
encode_rich_block_table_cell(Rich_block_table_cell) ->
    telega@internal@utils:json_object_filter_nulls([{~"text", gleam@json:nullable(erlang:element(2, Rich_block_table_cell), fun encode_rich_text/1)}, {~"is_header", gleam@json:nullable(erlang:element(3, Rich_block_table_cell), fun gleam@json:bool/1)}, {~"colspan", gleam@json:nullable(erlang:element(4, Rich_block_table_cell), fun gleam@json:int/1)}, {~"rowspan", gleam@json:nullable(erlang:element(5, Rich_block_table_cell), fun gleam@json:int/1)}, {~"align", gleam@json:string(erlang:element(6, Rich_block_table_cell))}, {~"valign", gleam@json:string(erlang:element(7, Rich_block_table_cell))}]).

-spec encode_rich_block_table(telega@model@types:rich_block_table()) -> gleam@json:json().
encode_rich_block_table(Rich_block_table) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_block_table))}, {~"cells", fun(Rows) ->
        gleam@json:array(Rows, fun(Row) ->
            gleam@json:array(Row, fun encode_rich_block_table_cell/1)
        end)
    end(erlang:element(3, Rich_block_table))}, {~"is_bordered", gleam@json:nullable(erlang:element(4, Rich_block_table), fun gleam@json:bool/1)}, {~"is_striped", gleam@json:nullable(erlang:element(5, Rich_block_table), fun gleam@json:bool/1)}, {~"is_compact", gleam@json:nullable(erlang:element(6, Rich_block_table), fun gleam@json:bool/1)}, {~"caption", gleam@json:nullable(erlang:element(7, Rich_block_table), fun encode_rich_text/1)}]).

-spec encode_rich_block_pull_quotation(telega@model@types:rich_block_pull_quotation()) -> gleam@json:json().
encode_rich_block_pull_quotation(Rich_block_pull_quotation) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_block_pull_quotation))}, {~"text", encode_rich_text(erlang:element(3, Rich_block_pull_quotation))}, {~"credit", gleam@json:nullable(erlang:element(4, Rich_block_pull_quotation), fun encode_rich_text/1)}]).

-spec encode_rich_block_expandable_block_quotation(telega@model@types:rich_block_expandable_block_quotation()) -> gleam@json:json().
encode_rich_block_expandable_block_quotation(Rich_block_expandable_block_quotation) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_block_expandable_block_quotation))}, {~"text", encode_rich_text(erlang:element(3, Rich_block_expandable_block_quotation))}, {~"credit", gleam@json:nullable(erlang:element(4, Rich_block_expandable_block_quotation), fun encode_rich_text/1)}]).

-spec encode_rich_block_anchor(telega@model@types:rich_block_anchor()) -> gleam@json:json().
encode_rich_block_anchor(Rich_block_anchor) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_block_anchor))}, {~"name", gleam@json:string(erlang:element(3, Rich_block_anchor))}]).

-spec encode_rich_block_mathematical_expression(telega@model@types:rich_block_mathematical_expression()) -> gleam@json:json().
encode_rich_block_mathematical_expression(Rich_block_mathematical_expression) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_block_mathematical_expression))}, {~"expression", gleam@json:string(erlang:element(3, Rich_block_mathematical_expression))}]).

-spec encode_rich_block_divider(telega@model@types:rich_block_divider()) -> gleam@json:json().
encode_rich_block_divider(Rich_block_divider) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_block_divider))}]).

-spec encode_rich_block_footer(telega@model@types:rich_block_footer()) -> gleam@json:json().
encode_rich_block_footer(Rich_block_footer) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_block_footer))}, {~"text", encode_rich_text(erlang:element(3, Rich_block_footer))}]).

-spec encode_rich_block_preformatted(telega@model@types:rich_block_preformatted()) -> gleam@json:json().
encode_rich_block_preformatted(Rich_block_preformatted) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_block_preformatted))}, {~"text", encode_rich_text(erlang:element(3, Rich_block_preformatted))}, {~"language", gleam@json:nullable(erlang:element(4, Rich_block_preformatted), fun gleam@json:string/1)}]).

-spec encode_rich_block_section_heading(telega@model@types:rich_block_section_heading()) -> gleam@json:json().
encode_rich_block_section_heading(Rich_block_section_heading) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_block_section_heading))}, {~"text", encode_rich_text(erlang:element(3, Rich_block_section_heading))}, {~"size", gleam@json:int(erlang:element(4, Rich_block_section_heading))}]).

-spec encode_rich_block_paragraph(telega@model@types:rich_block_paragraph()) -> gleam@json:json().
encode_rich_block_paragraph(Rich_block_paragraph) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_block_paragraph))}, {~"text", encode_rich_text(erlang:element(3, Rich_block_paragraph))}]).

-spec encode_rich_block_details(telega@model@types:rich_block_details()) -> gleam@json:json().
encode_rich_block_details(Rich_block_details) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_block_details))}, {~"summary", encode_rich_text(erlang:element(3, Rich_block_details))}, {~"blocks", fun(_capture) ->
        gleam@json:array(_capture, fun encode_rich_block/1)
    end(erlang:element(4, Rich_block_details))}, {~"is_open", gleam@json:nullable(erlang:element(5, Rich_block_details), fun gleam@json:bool/1)}]).

-spec encode_rich_block_slideshow(telega@model@types:rich_block_slideshow()) -> gleam@json:json().
encode_rich_block_slideshow(Rich_block_slideshow) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_block_slideshow))}, {~"blocks", fun(_capture) ->
        gleam@json:array(_capture, fun encode_rich_block/1)
    end(erlang:element(3, Rich_block_slideshow))}, {~"caption", gleam@json:nullable(erlang:element(4, Rich_block_slideshow), fun encode_rich_block_caption/1)}]).

-spec encode_rich_block_collage(telega@model@types:rich_block_collage()) -> gleam@json:json().
encode_rich_block_collage(Rich_block_collage) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_block_collage))}, {~"blocks", fun(_capture) ->
        gleam@json:array(_capture, fun encode_rich_block/1)
    end(erlang:element(3, Rich_block_collage))}, {~"caption", gleam@json:nullable(erlang:element(4, Rich_block_collage), fun encode_rich_block_caption/1)}]).

-spec encode_rich_block_block_quotation(telega@model@types:rich_block_block_quotation()) -> gleam@json:json().
encode_rich_block_block_quotation(Rich_block_block_quotation) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_block_block_quotation))}, {~"blocks", fun(_capture) ->
        gleam@json:array(_capture, fun encode_rich_block/1)
    end(erlang:element(3, Rich_block_block_quotation))}, {~"credit", gleam@json:nullable(erlang:element(4, Rich_block_block_quotation), fun encode_rich_text/1)}]).

-spec encode_rich_block_list_item(telega@model@types:rich_block_list_item()) -> gleam@json:json().
encode_rich_block_list_item(Rich_block_list_item) ->
    telega@internal@utils:json_object_filter_nulls([{~"label", gleam@json:string(erlang:element(2, Rich_block_list_item))}, {~"blocks", fun(_capture) ->
        gleam@json:array(_capture, fun encode_rich_block/1)
    end(erlang:element(3, Rich_block_list_item))}, {~"has_checkbox", gleam@json:nullable(erlang:element(4, Rich_block_list_item), fun gleam@json:bool/1)}, {~"is_checked", gleam@json:nullable(erlang:element(5, Rich_block_list_item), fun gleam@json:bool/1)}, {~"value", gleam@json:nullable(erlang:element(6, Rich_block_list_item), fun gleam@json:int/1)}, {~"type", gleam@json:nullable(erlang:element(7, Rich_block_list_item), fun gleam@json:string/1)}]).

-spec encode_rich_block_list(telega@model@types:rich_block_list()) -> gleam@json:json().
encode_rich_block_list(Rich_block_list) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Rich_block_list))}, {~"items", fun(_capture) ->
        gleam@json:array(_capture, fun encode_rich_block_list_item/1)
    end(erlang:element(3, Rich_block_list))}]).

-spec encode_rich_block(telega@model@types:rich_block()) -> gleam@json:json().
encode_rich_block(Value) ->
    case Value of
        {rich_block_paragraph_rich_block, Inner_value} ->
            encode_rich_block_paragraph(Inner_value);

        {rich_block_section_heading_rich_block, Inner_value@1} ->
            encode_rich_block_section_heading(Inner_value@1);

        {rich_block_preformatted_rich_block, Inner_value@2} ->
            encode_rich_block_preformatted(Inner_value@2);

        {rich_block_footer_rich_block, Inner_value@3} ->
            encode_rich_block_footer(Inner_value@3);

        {rich_block_divider_rich_block, Inner_value@4} ->
            encode_rich_block_divider(Inner_value@4);

        {rich_block_mathematical_expression_rich_block, Inner_value@5} ->
            encode_rich_block_mathematical_expression(Inner_value@5);

        {rich_block_anchor_rich_block, Inner_value@6} ->
            encode_rich_block_anchor(Inner_value@6);

        {rich_block_list_rich_block, Inner_value@7} ->
            encode_rich_block_list(Inner_value@7);

        {rich_block_block_quotation_rich_block, Inner_value@8} ->
            encode_rich_block_block_quotation(Inner_value@8);

        {rich_block_expandable_block_quotation_rich_block, Inner_value@9} ->
            encode_rich_block_expandable_block_quotation(Inner_value@9);

        {rich_block_pull_quotation_rich_block, Inner_value@10} ->
            encode_rich_block_pull_quotation(Inner_value@10);

        {rich_block_collage_rich_block, Inner_value@11} ->
            encode_rich_block_collage(Inner_value@11);

        {rich_block_slideshow_rich_block, Inner_value@12} ->
            encode_rich_block_slideshow(Inner_value@12);

        {rich_block_table_rich_block, Inner_value@13} ->
            encode_rich_block_table(Inner_value@13);

        {rich_block_details_rich_block, Inner_value@14} ->
            encode_rich_block_details(Inner_value@14);

        {rich_block_map_rich_block, Inner_value@15} ->
            encode_rich_block_map(Inner_value@15);

        {rich_block_buttons_rich_block, Inner_value@16} ->
            encode_rich_block_buttons(Inner_value@16);

        {rich_block_animation_rich_block, Inner_value@17} ->
            encode_rich_block_animation(Inner_value@17);

        {rich_block_audio_rich_block, Inner_value@18} ->
            encode_rich_block_audio(Inner_value@18);

        {rich_block_document_rich_block, Inner_value@19} ->
            encode_rich_block_document(Inner_value@19);

        {rich_block_photo_rich_block, Inner_value@20} ->
            encode_rich_block_photo(Inner_value@20);

        {rich_block_video_rich_block, Inner_value@21} ->
            encode_rich_block_video(Inner_value@21);

        {rich_block_voice_note_rich_block, Inner_value@22} ->
            encode_rich_block_voice_note(Inner_value@22);

        {rich_block_thinking_rich_block, Inner_value@23} ->
            encode_rich_block_thinking(Inner_value@23)
    end.

-spec encode_rich_message(telega@model@types:rich_message()) -> gleam@json:json().
encode_rich_message(Rich_message) ->
    telega@internal@utils:json_object_filter_nulls([{~"blocks", fun(_capture) ->
        gleam@json:array(_capture, fun encode_rich_block/1)
    end(erlang:element(2, Rich_message))}, {~"is_rtl", gleam@json:nullable(erlang:element(3, Rich_message), fun gleam@json:bool/1)}]).

-spec encode_suggested_post_info(telega@model@types:suggested_post_info()) -> gleam@json:json().
encode_suggested_post_info(Suggested_post_info) ->
    telega@internal@utils:json_object_filter_nulls([{~"state", gleam@json:string(erlang:element(2, Suggested_post_info))}, {~"price", gleam@json:nullable(erlang:element(3, Suggested_post_info), fun encode_suggested_post_price/1)}, {~"send_date", gleam@json:nullable(erlang:element(4, Suggested_post_info), fun gleam@json:int/1)}]).

-spec encode_link_preview_options(telega@model@types:link_preview_options()) -> gleam@json:json().
encode_link_preview_options(Link_preview_options) ->
    telega@internal@utils:json_object_filter_nulls([{~"is_disabled", gleam@json:nullable(erlang:element(2, Link_preview_options), fun gleam@json:bool/1)}, {~"url", gleam@json:nullable(erlang:element(3, Link_preview_options), fun gleam@json:string/1)}, {~"prefer_small_media", gleam@json:nullable(erlang:element(4, Link_preview_options), fun gleam@json:bool/1)}, {~"prefer_large_media", gleam@json:nullable(erlang:element(5, Link_preview_options), fun gleam@json:bool/1)}, {~"show_above_text", gleam@json:nullable(erlang:element(6, Link_preview_options), fun gleam@json:bool/1)}]).

-spec encode_text_quote(telega@model@types:text_quote()) -> gleam@json:json().
encode_text_quote(Text_quote) ->
    telega@internal@utils:json_object_filter_nulls([{~"text", gleam@json:string(erlang:element(2, Text_quote))}, {~"entities", gleam@json:nullable(erlang:element(3, Text_quote), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"position", gleam@json:int(erlang:element(4, Text_quote))}, {~"is_manual", gleam@json:nullable(erlang:element(5, Text_quote), fun gleam@json:bool/1)}]).

-spec encode_message_origin_channel(telega@model@types:message_origin_channel()) -> gleam@json:json().
encode_message_origin_channel(Message_origin_channel) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Message_origin_channel))}, {~"date", gleam@json:int(erlang:element(3, Message_origin_channel))}, {~"chat", encode_chat(erlang:element(4, Message_origin_channel))}, {~"message_id", gleam@json:int(erlang:element(5, Message_origin_channel))}, {~"author_signature", gleam@json:nullable(erlang:element(6, Message_origin_channel), fun gleam@json:string/1)}]).

-spec encode_message_origin_chat(telega@model@types:message_origin_chat()) -> gleam@json:json().
encode_message_origin_chat(Message_origin_chat) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Message_origin_chat))}, {~"date", gleam@json:int(erlang:element(3, Message_origin_chat))}, {~"sender_chat", encode_chat(erlang:element(4, Message_origin_chat))}, {~"author_signature", gleam@json:nullable(erlang:element(5, Message_origin_chat), fun gleam@json:string/1)}]).

-spec encode_message_origin_hidden_user(telega@model@types:message_origin_hidden_user()) -> gleam@json:json().
encode_message_origin_hidden_user(Message_origin_hidden_user) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Message_origin_hidden_user))}, {~"date", gleam@json:int(erlang:element(3, Message_origin_hidden_user))}, {~"sender_user_name", gleam@json:string(erlang:element(4, Message_origin_hidden_user))}]).

-spec encode_message_origin_user(telega@model@types:message_origin_user()) -> gleam@json:json().
encode_message_origin_user(Message_origin_user) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Message_origin_user))}, {~"date", gleam@json:int(erlang:element(3, Message_origin_user))}, {~"sender_user", encode_user(erlang:element(4, Message_origin_user))}]).

-spec encode_message_origin(telega@model@types:message_origin()) -> gleam@json:json().
encode_message_origin(Value) ->
    case Value of
        {message_origin_user_message_origin, Inner_value} ->
            encode_message_origin_user(Inner_value);

        {message_origin_hidden_user_message_origin, Inner_value@1} ->
            encode_message_origin_hidden_user(Inner_value@1);

        {message_origin_chat_message_origin, Inner_value@2} ->
            encode_message_origin_chat(Inner_value@2);

        {message_origin_channel_message_origin, Inner_value@3} ->
            encode_message_origin_channel(Inner_value@3)
    end.

-spec encode_external_reply_info(telega@model@types:external_reply_info()) -> gleam@json:json().
encode_external_reply_info(External_reply_info) ->
    telega@internal@utils:json_object_filter_nulls([{~"origin", encode_message_origin(erlang:element(2, External_reply_info))}, {~"chat", gleam@json:nullable(erlang:element(3, External_reply_info), fun encode_chat/1)}, {~"message_id", gleam@json:nullable(erlang:element(4, External_reply_info), fun gleam@json:int/1)}, {~"link_preview_options", gleam@json:nullable(erlang:element(5, External_reply_info), fun encode_link_preview_options/1)}, {~"animation", gleam@json:nullable(erlang:element(6, External_reply_info), fun encode_animation/1)}, {~"audio", gleam@json:nullable(erlang:element(7, External_reply_info), fun encode_audio/1)}, {~"document", gleam@json:nullable(erlang:element(8, External_reply_info), fun encode_document/1)}, {~"live_photo", gleam@json:nullable(erlang:element(9, External_reply_info), fun encode_live_photo/1)}, {~"paid_media", gleam@json:nullable(erlang:element(10, External_reply_info), fun encode_paid_media_info/1)}, {~"photo", gleam@json:nullable(erlang:element(11, External_reply_info), fun(_capture) ->
        gleam@json:array(_capture, fun encode_photo_size/1)
    end)}, {~"sticker", gleam@json:nullable(erlang:element(12, External_reply_info), fun encode_sticker/1)}, {~"story", gleam@json:nullable(erlang:element(13, External_reply_info), fun encode_story/1)}, {~"video", gleam@json:nullable(erlang:element(14, External_reply_info), fun encode_video/1)}, {~"video_note", gleam@json:nullable(erlang:element(15, External_reply_info), fun encode_video_note/1)}, {~"voice", gleam@json:nullable(erlang:element(16, External_reply_info), fun encode_voice/1)}, {~"has_media_spoiler", gleam@json:nullable(erlang:element(17, External_reply_info), fun gleam@json:bool/1)}, {~"checklist", gleam@json:nullable(erlang:element(18, External_reply_info), fun encode_checklist/1)}, {~"contact", gleam@json:nullable(erlang:element(19, External_reply_info), fun encode_contact/1)}, {~"dice", gleam@json:nullable(erlang:element(20, External_reply_info), fun encode_dice/1)}, {~"game", gleam@json:nullable(erlang:element(21, External_reply_info), fun encode_game/1)}, {~"giveaway", gleam@json:nullable(erlang:element(22, External_reply_info), fun encode_giveaway/1)}, {~"giveaway_winners", gleam@json:nullable(erlang:element(23, External_reply_info), fun encode_giveaway_winners/1)}, {~"invoice", gleam@json:nullable(erlang:element(24, External_reply_info), fun encode_invoice/1)}, {~"location", gleam@json:nullable(erlang:element(25, External_reply_info), fun encode_location/1)}, {~"poll", gleam@json:nullable(erlang:element(26, External_reply_info), fun encode_poll/1)}, {~"venue", gleam@json:nullable(erlang:element(27, External_reply_info), fun encode_venue/1)}]).

-spec encode_direct_messages_topic(telega@model@types:direct_messages_topic()) -> gleam@json:json().
encode_direct_messages_topic(Direct_messages_topic) ->
    telega@internal@utils:json_object_filter_nulls([{~"topic_id", gleam@json:int(erlang:element(2, Direct_messages_topic))}, {~"user", gleam@json:nullable(erlang:element(3, Direct_messages_topic), fun encode_user/1)}]).

-spec encode_suggested_post_refunded(telega@model@types:suggested_post_refunded()) -> gleam@json:json().
encode_suggested_post_refunded(Suggested_post_refunded) ->
    telega@internal@utils:json_object_filter_nulls([{~"suggested_post_message", gleam@json:nullable(erlang:element(2, Suggested_post_refunded), fun encode_message/1)}, {~"reason", gleam@json:string(erlang:element(3, Suggested_post_refunded))}]).

-spec encode_suggested_post_paid(telega@model@types:suggested_post_paid()) -> gleam@json:json().
encode_suggested_post_paid(Suggested_post_paid) ->
    telega@internal@utils:json_object_filter_nulls([{~"suggested_post_message", gleam@json:nullable(erlang:element(2, Suggested_post_paid), fun encode_message/1)}, {~"currency", gleam@json:string(erlang:element(3, Suggested_post_paid))}, {~"amount", gleam@json:nullable(erlang:element(4, Suggested_post_paid), fun gleam@json:int/1)}, {~"star_amount", gleam@json:nullable(erlang:element(5, Suggested_post_paid), fun encode_star_amount/1)}]).

-spec encode_suggested_post_declined(telega@model@types:suggested_post_declined()) -> gleam@json:json().
encode_suggested_post_declined(Suggested_post_declined) ->
    telega@internal@utils:json_object_filter_nulls([{~"suggested_post_message", gleam@json:nullable(erlang:element(2, Suggested_post_declined), fun encode_message/1)}, {~"comment", gleam@json:nullable(erlang:element(3, Suggested_post_declined), fun gleam@json:string/1)}]).

-spec encode_suggested_post_approval_failed(telega@model@types:suggested_post_approval_failed()) -> gleam@json:json().
encode_suggested_post_approval_failed(Suggested_post_approval_failed) ->
    telega@internal@utils:json_object_filter_nulls([{~"suggested_post_message", gleam@json:nullable(erlang:element(2, Suggested_post_approval_failed), fun encode_message/1)}, {~"price", encode_suggested_post_price(erlang:element(3, Suggested_post_approval_failed))}]).

-spec encode_suggested_post_approved(telega@model@types:suggested_post_approved()) -> gleam@json:json().
encode_suggested_post_approved(Suggested_post_approved) ->
    telega@internal@utils:json_object_filter_nulls([{~"suggested_post_message", gleam@json:nullable(erlang:element(2, Suggested_post_approved), fun encode_message/1)}, {~"price", gleam@json:nullable(erlang:element(3, Suggested_post_approved), fun encode_suggested_post_price/1)}, {~"send_date", gleam@json:int(erlang:element(4, Suggested_post_approved))}]).

-spec encode_poll_option_deleted(telega@model@types:poll_option_deleted()) -> gleam@json:json().
encode_poll_option_deleted(Poll_option_deleted) ->
    telega@internal@utils:json_object_filter_nulls([{~"poll_message", gleam@json:nullable(erlang:element(2, Poll_option_deleted), fun encode_maybe_inaccessible_message/1)}, {~"option_persistent_id", gleam@json:string(erlang:element(3, Poll_option_deleted))}, {~"option_text", gleam@json:string(erlang:element(4, Poll_option_deleted))}, {~"option_text_entities", gleam@json:nullable(erlang:element(5, Poll_option_deleted), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}]).

-spec encode_poll_option_added(telega@model@types:poll_option_added()) -> gleam@json:json().
encode_poll_option_added(Poll_option_added) ->
    telega@internal@utils:json_object_filter_nulls([{~"poll_message", gleam@json:nullable(erlang:element(2, Poll_option_added), fun encode_maybe_inaccessible_message/1)}, {~"option_persistent_id", gleam@json:string(erlang:element(3, Poll_option_added))}, {~"option_text", gleam@json:string(erlang:element(4, Poll_option_added))}, {~"option_text_entities", gleam@json:nullable(erlang:element(5, Poll_option_added), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}]).

-spec encode_giveaway_completed(telega@model@types:giveaway_completed()) -> gleam@json:json().
encode_giveaway_completed(Giveaway_completed) ->
    telega@internal@utils:json_object_filter_nulls([{~"winner_count", gleam@json:int(erlang:element(2, Giveaway_completed))}, {~"unclaimed_prize_count", gleam@json:nullable(erlang:element(3, Giveaway_completed), fun gleam@json:int/1)}, {~"giveaway_message", gleam@json:nullable(erlang:element(4, Giveaway_completed), fun encode_message/1)}, {~"is_star_giveaway", gleam@json:nullable(erlang:element(5, Giveaway_completed), fun gleam@json:bool/1)}]).

-spec encode_checklist_tasks_added(telega@model@types:checklist_tasks_added()) -> gleam@json:json().
encode_checklist_tasks_added(Checklist_tasks_added) ->
    telega@internal@utils:json_object_filter_nulls([{~"checklist_message", gleam@json:nullable(erlang:element(2, Checklist_tasks_added), fun encode_message/1)}, {~"tasks", fun(_capture) ->
        gleam@json:array(_capture, fun encode_checklist_task/1)
    end(erlang:element(3, Checklist_tasks_added))}]).

-spec encode_checklist_tasks_done(telega@model@types:checklist_tasks_done()) -> gleam@json:json().
encode_checklist_tasks_done(Checklist_tasks_done) ->
    telega@internal@utils:json_object_filter_nulls([{~"checklist_message", gleam@json:nullable(erlang:element(2, Checklist_tasks_done), fun encode_message/1)}, {~"marked_as_done_task_ids", gleam@json:nullable(erlang:element(3, Checklist_tasks_done), fun(_capture) ->
        gleam@json:array(_capture, fun gleam@json:int/1)
    end)}, {~"marked_as_not_done_task_ids", gleam@json:nullable(erlang:element(4, Checklist_tasks_done), fun(_capture) ->
        gleam@json:array(_capture, fun gleam@json:int/1)
    end)}]).

-spec encode_message(telega@model@types:message()) -> gleam@json:json().
encode_message(Message) ->
    telega@internal@utils:json_object_filter_nulls([{~"message_id", gleam@json:int(erlang:element(2, Message))}, {~"message_thread_id", gleam@json:nullable(erlang:element(3, Message), fun gleam@json:int/1)}, {~"direct_messages_topic", gleam@json:nullable(erlang:element(4, Message), fun encode_direct_messages_topic/1)}, {~"from", gleam@json:nullable(erlang:element(5, Message), fun encode_user/1)}, {~"sender_chat", gleam@json:nullable(erlang:element(6, Message), fun encode_chat/1)}, {~"sender_boost_count", gleam@json:nullable(erlang:element(7, Message), fun gleam@json:int/1)}, {~"sender_business_bot", gleam@json:nullable(erlang:element(8, Message), fun encode_user/1)}, {~"sender_tag", gleam@json:nullable(erlang:element(9, Message), fun gleam@json:string/1)}, {~"receiver_user", gleam@json:nullable(erlang:element(10, Message), fun encode_user/1)}, {~"ephemeral_message_id", gleam@json:nullable(erlang:element(11, Message), fun gleam@json:int/1)}, {~"date", gleam@json:int(erlang:element(12, Message))}, {~"guest_query_id", gleam@json:nullable(erlang:element(13, Message), fun gleam@json:string/1)}, {~"business_connection_id", gleam@json:nullable(erlang:element(14, Message), fun gleam@json:string/1)}, {~"chat", encode_chat(erlang:element(15, Message))}, {~"forward_origin", gleam@json:nullable(erlang:element(16, Message), fun encode_message_origin/1)}, {~"is_topic_message", gleam@json:nullable(erlang:element(17, Message), fun gleam@json:bool/1)}, {~"is_automatic_forward", gleam@json:nullable(erlang:element(18, Message), fun gleam@json:bool/1)}, {~"reply_to_message", gleam@json:nullable(erlang:element(19, Message), fun encode_message/1)}, {~"external_reply", gleam@json:nullable(erlang:element(20, Message), fun encode_external_reply_info/1)}, {~"quote", gleam@json:nullable(erlang:element(21, Message), fun encode_text_quote/1)}, {~"reply_to_story", gleam@json:nullable(erlang:element(22, Message), fun encode_story/1)}, {~"reply_to_checklist_task_id", gleam@json:nullable(erlang:element(23, Message), fun gleam@json:int/1)}, {~"reply_to_poll_option_id", gleam@json:nullable(erlang:element(24, Message), fun gleam@json:string/1)}, {~"via_bot", gleam@json:nullable(erlang:element(25, Message), fun encode_user/1)}, {~"guest_bot_caller_user", gleam@json:nullable(erlang:element(26, Message), fun encode_user/1)}, {~"guest_bot_caller_chat", gleam@json:nullable(erlang:element(27, Message), fun encode_chat/1)}, {~"edit_date", gleam@json:nullable(erlang:element(28, Message), fun gleam@json:int/1)}, {~"has_protected_content", gleam@json:nullable(erlang:element(29, Message), fun gleam@json:bool/1)}, {~"is_from_offline", gleam@json:nullable(erlang:element(30, Message), fun gleam@json:bool/1)}, {~"is_paid_post", gleam@json:nullable(erlang:element(31, Message), fun gleam@json:bool/1)}, {~"media_group_id", gleam@json:nullable(erlang:element(32, Message), fun gleam@json:string/1)}, {~"author_signature", gleam@json:nullable(erlang:element(33, Message), fun gleam@json:string/1)}, {~"paid_star_count", gleam@json:nullable(erlang:element(34, Message), fun gleam@json:int/1)}, {~"text", gleam@json:nullable(erlang:element(35, Message), fun gleam@json:string/1)}, {~"entities", gleam@json:nullable(erlang:element(36, Message), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"link_preview_options", gleam@json:nullable(erlang:element(37, Message), fun encode_link_preview_options/1)}, {~"suggested_post_info", gleam@json:nullable(erlang:element(38, Message), fun encode_suggested_post_info/1)}, {~"effect_id", gleam@json:nullable(erlang:element(39, Message), fun gleam@json:string/1)}, {~"rich_message", gleam@json:nullable(erlang:element(40, Message), fun encode_rich_message/1)}, {~"animation", gleam@json:nullable(erlang:element(41, Message), fun encode_animation/1)}, {~"audio", gleam@json:nullable(erlang:element(42, Message), fun encode_audio/1)}, {~"document", gleam@json:nullable(erlang:element(43, Message), fun encode_document/1)}, {~"live_photo", gleam@json:nullable(erlang:element(44, Message), fun encode_live_photo/1)}, {~"paid_media", gleam@json:nullable(erlang:element(45, Message), fun encode_paid_media_info/1)}, {~"photo", gleam@json:nullable(erlang:element(46, Message), fun(_capture) ->
        gleam@json:array(_capture, fun encode_photo_size/1)
    end)}, {~"sticker", gleam@json:nullable(erlang:element(47, Message), fun encode_sticker/1)}, {~"story", gleam@json:nullable(erlang:element(48, Message), fun encode_story/1)}, {~"video", gleam@json:nullable(erlang:element(49, Message), fun encode_video/1)}, {~"video_note", gleam@json:nullable(erlang:element(50, Message), fun encode_video_note/1)}, {~"voice", gleam@json:nullable(erlang:element(51, Message), fun encode_voice/1)}, {~"caption", gleam@json:nullable(erlang:element(52, Message), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(53, Message), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"show_caption_above_media", gleam@json:nullable(erlang:element(54, Message), fun gleam@json:bool/1)}, {~"has_media_spoiler", gleam@json:nullable(erlang:element(55, Message), fun gleam@json:bool/1)}, {~"checklist", gleam@json:nullable(erlang:element(56, Message), fun encode_checklist/1)}, {~"contact", gleam@json:nullable(erlang:element(57, Message), fun encode_contact/1)}, {~"dice", gleam@json:nullable(erlang:element(58, Message), fun encode_dice/1)}, {~"game", gleam@json:nullable(erlang:element(59, Message), fun encode_game/1)}, {~"poll", gleam@json:nullable(erlang:element(60, Message), fun encode_poll/1)}, {~"venue", gleam@json:nullable(erlang:element(61, Message), fun encode_venue/1)}, {~"location", gleam@json:nullable(erlang:element(62, Message), fun encode_location/1)}, {~"new_chat_members", gleam@json:nullable(erlang:element(63, Message), fun(_capture) ->
        gleam@json:array(_capture, fun encode_user/1)
    end)}, {~"left_chat_member", gleam@json:nullable(erlang:element(64, Message), fun encode_user/1)}, {~"chat_owner_left", gleam@json:nullable(erlang:element(65, Message), fun encode_chat_owner_left/1)}, {~"chat_owner_changed", gleam@json:nullable(erlang:element(66, Message), fun encode_chat_owner_changed/1)}, {~"new_chat_title", gleam@json:nullable(erlang:element(67, Message), fun gleam@json:string/1)}, {~"new_chat_photo", gleam@json:nullable(erlang:element(68, Message), fun(_capture) ->
        gleam@json:array(_capture, fun encode_photo_size/1)
    end)}, {~"delete_chat_photo", gleam@json:nullable(erlang:element(69, Message), fun gleam@json:bool/1)}, {~"group_chat_created", gleam@json:nullable(erlang:element(70, Message), fun gleam@json:bool/1)}, {~"supergroup_chat_created", gleam@json:nullable(erlang:element(71, Message), fun gleam@json:bool/1)}, {~"channel_chat_created", gleam@json:nullable(erlang:element(72, Message), fun gleam@json:bool/1)}, {~"message_auto_delete_timer_changed", gleam@json:nullable(erlang:element(73, Message), fun encode_message_auto_delete_timer_changed/1)}, {~"migrate_to_chat_id", gleam@json:nullable(erlang:element(74, Message), fun gleam@json:int/1)}, {~"migrate_from_chat_id", gleam@json:nullable(erlang:element(75, Message), fun gleam@json:int/1)}, {~"pinned_message", gleam@json:nullable(erlang:element(76, Message), fun encode_maybe_inaccessible_message/1)}, {~"invoice", gleam@json:nullable(erlang:element(77, Message), fun encode_invoice/1)}, {~"successful_payment", gleam@json:nullable(erlang:element(78, Message), fun encode_successful_payment/1)}, {~"refunded_payment", gleam@json:nullable(erlang:element(79, Message), fun encode_refunded_payment/1)}, {~"users_shared", gleam@json:nullable(erlang:element(80, Message), fun encode_users_shared/1)}, {~"chat_shared", gleam@json:nullable(erlang:element(81, Message), fun encode_chat_shared/1)}, {~"gift", gleam@json:nullable(erlang:element(82, Message), fun encode_gift_info/1)}, {~"unique_gift", gleam@json:nullable(erlang:element(83, Message), fun encode_unique_gift_info/1)}, {~"gift_upgrade_sent", gleam@json:nullable(erlang:element(84, Message), fun encode_gift_info/1)}, {~"connected_website", gleam@json:nullable(erlang:element(85, Message), fun gleam@json:string/1)}, {~"write_access_allowed", gleam@json:nullable(erlang:element(86, Message), fun encode_write_access_allowed/1)}, {~"passport_data", gleam@json:nullable(erlang:element(87, Message), fun encode_passport_data/1)}, {~"proximity_alert_triggered", gleam@json:nullable(erlang:element(88, Message), fun encode_proximity_alert_triggered/1)}, {~"boost_added", gleam@json:nullable(erlang:element(89, Message), fun encode_chat_boost_added/1)}, {~"chat_background_set", gleam@json:nullable(erlang:element(90, Message), fun encode_chat_background/1)}, {~"checklist_tasks_done", gleam@json:nullable(erlang:element(91, Message), fun encode_checklist_tasks_done/1)}, {~"checklist_tasks_added", gleam@json:nullable(erlang:element(92, Message), fun encode_checklist_tasks_added/1)}, {~"community_chat_added", gleam@json:nullable(erlang:element(93, Message), fun encode_community_chat_added/1)}, {~"community_chat_joined", gleam@json:nullable(erlang:element(94, Message), fun encode_community_chat_joined/1)}, {~"community_chat_removed", gleam@json:nullable(erlang:element(95, Message), fun encode_community_chat_removed/1)}, {~"direct_message_price_changed", gleam@json:nullable(erlang:element(96, Message), fun encode_direct_message_price_changed/1)}, {~"forum_topic_created", gleam@json:nullable(erlang:element(97, Message), fun encode_forum_topic_created/1)}, {~"forum_topic_edited", gleam@json:nullable(erlang:element(98, Message), fun encode_forum_topic_edited/1)}, {~"forum_topic_closed", gleam@json:nullable(erlang:element(99, Message), fun encode_forum_topic_closed/1)}, {~"forum_topic_reopened", gleam@json:nullable(erlang:element(100, Message), fun encode_forum_topic_reopened/1)}, {~"general_forum_topic_hidden", gleam@json:nullable(erlang:element(101, Message), fun encode_general_forum_topic_hidden/1)}, {~"general_forum_topic_unhidden", gleam@json:nullable(erlang:element(102, Message), fun encode_general_forum_topic_unhidden/1)}, {~"giveaway_created", gleam@json:nullable(erlang:element(103, Message), fun encode_giveaway_created/1)}, {~"giveaway", gleam@json:nullable(erlang:element(104, Message), fun encode_giveaway/1)}, {~"giveaway_winners", gleam@json:nullable(erlang:element(105, Message), fun encode_giveaway_winners/1)}, {~"giveaway_completed", gleam@json:nullable(erlang:element(106, Message), fun encode_giveaway_completed/1)}, {~"managed_bot_created", gleam@json:nullable(erlang:element(107, Message), fun encode_managed_bot_created/1)}, {~"paid_message_price_changed", gleam@json:nullable(erlang:element(108, Message), fun encode_paid_message_price_changed/1)}, {~"poll_option_added", gleam@json:nullable(erlang:element(109, Message), fun encode_poll_option_added/1)}, {~"poll_option_deleted", gleam@json:nullable(erlang:element(110, Message), fun encode_poll_option_deleted/1)}, {~"suggested_post_approved", gleam@json:nullable(erlang:element(111, Message), fun encode_suggested_post_approved/1)}, {~"suggested_post_approval_failed", gleam@json:nullable(erlang:element(112, Message), fun encode_suggested_post_approval_failed/1)}, {~"suggested_post_declined", gleam@json:nullable(erlang:element(113, Message), fun encode_suggested_post_declined/1)}, {~"suggested_post_paid", gleam@json:nullable(erlang:element(114, Message), fun encode_suggested_post_paid/1)}, {~"suggested_post_refunded", gleam@json:nullable(erlang:element(115, Message), fun encode_suggested_post_refunded/1)}, {~"video_chat_scheduled", gleam@json:nullable(erlang:element(116, Message), fun encode_video_chat_scheduled/1)}, {~"video_chat_started", gleam@json:nullable(erlang:element(117, Message), fun encode_video_chat_started/1)}, {~"video_chat_ended", gleam@json:nullable(erlang:element(118, Message), fun encode_video_chat_ended/1)}, {~"video_chat_participants_invited", gleam@json:nullable(erlang:element(119, Message), fun encode_video_chat_participants_invited/1)}, {~"web_app_data", gleam@json:nullable(erlang:element(120, Message), fun encode_web_app_data/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(121, Message), fun encode_inline_keyboard_markup/1)}]).

-spec encode_maybe_inaccessible_message(telega@model@types:maybe_inaccessible_message()) -> gleam@json:json().
encode_maybe_inaccessible_message(Value) ->
    case Value of
        {message_maybe_inaccessible_message, Inner_value} ->
            encode_message(Inner_value);

        {inaccessible_message_maybe_inaccessible_message, Inner_value@1} ->
            encode_inaccessible_message(Inner_value@1)
    end.

-spec encode_callback_query(telega@model@types:callback_query()) -> gleam@json:json().
encode_callback_query(Callback_query) ->
    telega@internal@utils:json_object_filter_nulls([{~"id", gleam@json:string(erlang:element(2, Callback_query))}, {~"from", encode_user(erlang:element(3, Callback_query))}, {~"message", gleam@json:nullable(erlang:element(4, Callback_query), fun encode_maybe_inaccessible_message/1)}, {~"inline_message_id", gleam@json:nullable(erlang:element(5, Callback_query), fun gleam@json:string/1)}, {~"chat_instance", gleam@json:string(erlang:element(6, Callback_query))}, {~"data", gleam@json:nullable(erlang:element(7, Callback_query), fun gleam@json:string/1)}, {~"game_short_name", gleam@json:nullable(erlang:element(8, Callback_query), fun gleam@json:string/1)}]).

-spec encode_chat_administrator_rights(telega@model@types:chat_administrator_rights()) -> gleam@json:json().
encode_chat_administrator_rights(Chat_administrator_rights) ->
    telega@internal@utils:json_object_filter_nulls([{~"is_anonymous", gleam@json:bool(erlang:element(2, Chat_administrator_rights))}, {~"can_manage_chat", gleam@json:bool(erlang:element(3, Chat_administrator_rights))}, {~"can_delete_messages", gleam@json:bool(erlang:element(4, Chat_administrator_rights))}, {~"can_manage_video_chats", gleam@json:bool(erlang:element(5, Chat_administrator_rights))}, {~"can_restrict_members", gleam@json:bool(erlang:element(6, Chat_administrator_rights))}, {~"can_promote_members", gleam@json:bool(erlang:element(7, Chat_administrator_rights))}, {~"can_change_info", gleam@json:bool(erlang:element(8, Chat_administrator_rights))}, {~"can_invite_users", gleam@json:bool(erlang:element(9, Chat_administrator_rights))}, {~"can_post_stories", gleam@json:bool(erlang:element(10, Chat_administrator_rights))}, {~"can_edit_stories", gleam@json:bool(erlang:element(11, Chat_administrator_rights))}, {~"can_delete_stories", gleam@json:bool(erlang:element(12, Chat_administrator_rights))}, {~"can_post_messages", gleam@json:nullable(erlang:element(13, Chat_administrator_rights), fun gleam@json:bool/1)}, {~"can_edit_messages", gleam@json:nullable(erlang:element(14, Chat_administrator_rights), fun gleam@json:bool/1)}, {~"can_pin_messages", gleam@json:nullable(erlang:element(15, Chat_administrator_rights), fun gleam@json:bool/1)}, {~"can_manage_topics", gleam@json:nullable(erlang:element(16, Chat_administrator_rights), fun gleam@json:bool/1)}, {~"can_manage_direct_messages", gleam@json:nullable(erlang:element(17, Chat_administrator_rights), fun gleam@json:bool/1)}, {~"can_manage_tags", gleam@json:nullable(erlang:element(18, Chat_administrator_rights), fun gleam@json:bool/1)}, {~"can_send_welcome_messages", gleam@json:bool(erlang:element(19, Chat_administrator_rights))}]).

-spec encode_chat_boost_source_giveaway(telega@model@types:chat_boost_source_giveaway()) -> gleam@json:json().
encode_chat_boost_source_giveaway(Chat_boost_source_giveaway) ->
    telega@internal@utils:json_object_filter_nulls([{~"source", gleam@json:string(erlang:element(2, Chat_boost_source_giveaway))}, {~"giveaway_message_id", gleam@json:int(erlang:element(3, Chat_boost_source_giveaway))}, {~"user", gleam@json:nullable(erlang:element(4, Chat_boost_source_giveaway), fun encode_user/1)}, {~"prize_star_count", gleam@json:nullable(erlang:element(5, Chat_boost_source_giveaway), fun gleam@json:int/1)}, {~"is_unclaimed", gleam@json:nullable(erlang:element(6, Chat_boost_source_giveaway), fun gleam@json:bool/1)}]).

-spec encode_chat_boost_source_gift_code(telega@model@types:chat_boost_source_gift_code()) -> gleam@json:json().
encode_chat_boost_source_gift_code(Chat_boost_source_gift_code) ->
    telega@internal@utils:json_object_filter_nulls([{~"source", gleam@json:string(erlang:element(2, Chat_boost_source_gift_code))}, {~"user", encode_user(erlang:element(3, Chat_boost_source_gift_code))}]).

-spec encode_chat_boost_source_premium(telega@model@types:chat_boost_source_premium()) -> gleam@json:json().
encode_chat_boost_source_premium(Chat_boost_source_premium) ->
    telega@internal@utils:json_object_filter_nulls([{~"source", gleam@json:string(erlang:element(2, Chat_boost_source_premium))}, {~"user", encode_user(erlang:element(3, Chat_boost_source_premium))}]).

-spec encode_chat_boost_source(telega@model@types:chat_boost_source()) -> gleam@json:json().
encode_chat_boost_source(Value) ->
    case Value of
        {chat_boost_source_premium_chat_boost_source, Inner_value} ->
            encode_chat_boost_source_premium(Inner_value);

        {chat_boost_source_gift_code_chat_boost_source, Inner_value@1} ->
            encode_chat_boost_source_gift_code(Inner_value@1);

        {chat_boost_source_giveaway_chat_boost_source, Inner_value@2} ->
            encode_chat_boost_source_giveaway(Inner_value@2)
    end.

-spec encode_chat_boost(telega@model@types:chat_boost()) -> gleam@json:json().
encode_chat_boost(Chat_boost) ->
    telega@internal@utils:json_object_filter_nulls([{~"boost_id", gleam@json:string(erlang:element(2, Chat_boost))}, {~"add_date", gleam@json:int(erlang:element(3, Chat_boost))}, {~"expiration_date", gleam@json:int(erlang:element(4, Chat_boost))}, {~"source", encode_chat_boost_source(erlang:element(5, Chat_boost))}]).

-spec encode_chat_boost_removed(telega@model@types:chat_boost_removed()) -> gleam@json:json().
encode_chat_boost_removed(Chat_boost_removed) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat", encode_chat(erlang:element(2, Chat_boost_removed))}, {~"boost_id", gleam@json:string(erlang:element(3, Chat_boost_removed))}, {~"remove_date", gleam@json:int(erlang:element(4, Chat_boost_removed))}, {~"source", encode_chat_boost_source(erlang:element(5, Chat_boost_removed))}]).

-spec encode_chat_boost_updated(telega@model@types:chat_boost_updated()) -> gleam@json:json().
encode_chat_boost_updated(Chat_boost_updated) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat", encode_chat(erlang:element(2, Chat_boost_updated))}, {~"boost", encode_chat_boost(erlang:element(3, Chat_boost_updated))}]).

-spec encode_user_rating(telega@model@types:user_rating()) -> gleam@json:json().
encode_user_rating(User_rating) ->
    telega@internal@utils:json_object_filter_nulls([{~"level", gleam@json:int(erlang:element(2, User_rating))}, {~"rating", gleam@json:int(erlang:element(3, User_rating))}, {~"current_level_rating", gleam@json:int(erlang:element(4, User_rating))}, {~"next_level_rating", gleam@json:nullable(erlang:element(5, User_rating), fun gleam@json:int/1)}]).

-spec encode_chat_location(telega@model@types:chat_location()) -> gleam@json:json().
encode_chat_location(Chat_location) ->
    telega@internal@utils:json_object_filter_nulls([{~"location", encode_location(erlang:element(2, Chat_location))}, {~"address", gleam@json:string(erlang:element(3, Chat_location))}]).

-spec encode_chat_permissions(telega@model@types:chat_permissions()) -> gleam@json:json().
encode_chat_permissions(Chat_permissions) ->
    telega@internal@utils:json_object_filter_nulls([{~"can_send_messages", gleam@json:nullable(erlang:element(2, Chat_permissions), fun gleam@json:bool/1)}, {~"can_send_audios", gleam@json:nullable(erlang:element(3, Chat_permissions), fun gleam@json:bool/1)}, {~"can_send_documents", gleam@json:nullable(erlang:element(4, Chat_permissions), fun gleam@json:bool/1)}, {~"can_send_photos", gleam@json:nullable(erlang:element(5, Chat_permissions), fun gleam@json:bool/1)}, {~"can_send_videos", gleam@json:nullable(erlang:element(6, Chat_permissions), fun gleam@json:bool/1)}, {~"can_send_video_notes", gleam@json:nullable(erlang:element(7, Chat_permissions), fun gleam@json:bool/1)}, {~"can_send_voice_notes", gleam@json:nullable(erlang:element(8, Chat_permissions), fun gleam@json:bool/1)}, {~"can_send_polls", gleam@json:nullable(erlang:element(9, Chat_permissions), fun gleam@json:bool/1)}, {~"can_send_other_messages", gleam@json:nullable(erlang:element(10, Chat_permissions), fun gleam@json:bool/1)}, {~"can_add_web_page_previews", gleam@json:nullable(erlang:element(11, Chat_permissions), fun gleam@json:bool/1)}, {~"can_react_to_messages", gleam@json:nullable(erlang:element(12, Chat_permissions), fun gleam@json:bool/1)}, {~"can_edit_tag", gleam@json:nullable(erlang:element(13, Chat_permissions), fun gleam@json:bool/1)}, {~"can_change_info", gleam@json:nullable(erlang:element(14, Chat_permissions), fun gleam@json:bool/1)}, {~"can_invite_users", gleam@json:nullable(erlang:element(15, Chat_permissions), fun gleam@json:bool/1)}, {~"can_pin_messages", gleam@json:nullable(erlang:element(16, Chat_permissions), fun gleam@json:bool/1)}, {~"can_manage_topics", gleam@json:nullable(erlang:element(17, Chat_permissions), fun gleam@json:bool/1)}]).

-spec encode_reaction_type_paid(telega@model@types:reaction_type_paid()) -> gleam@json:json().
encode_reaction_type_paid(Reaction_type_paid) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Reaction_type_paid))}]).

-spec encode_reaction_type_custom_emoji(telega@model@types:reaction_type_custom_emoji()) -> gleam@json:json().
encode_reaction_type_custom_emoji(Reaction_type_custom_emoji) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Reaction_type_custom_emoji))}, {~"custom_emoji_id", gleam@json:string(erlang:element(3, Reaction_type_custom_emoji))}]).

-spec encode_reaction_type_emoji(telega@model@types:reaction_type_emoji()) -> gleam@json:json().
encode_reaction_type_emoji(Reaction_type_emoji) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Reaction_type_emoji))}, {~"emoji", gleam@json:string(erlang:element(3, Reaction_type_emoji))}]).

-spec encode_reaction_type(telega@model@types:reaction_type()) -> gleam@json:json().
encode_reaction_type(Value) ->
    case Value of
        {reaction_type_emoji_reaction_type, Inner_value} ->
            encode_reaction_type_emoji(Inner_value);

        {reaction_type_custom_emoji_reaction_type, Inner_value@1} ->
            encode_reaction_type_custom_emoji(Inner_value@1);

        {reaction_type_paid_reaction_type, Inner_value@2} ->
            encode_reaction_type_paid(Inner_value@2)
    end.

-spec encode_chat_photo(telega@model@types:chat_photo()) -> gleam@json:json().
encode_chat_photo(Chat_photo) ->
    telega@internal@utils:json_object_filter_nulls([{~"small_file_id", gleam@json:string(erlang:element(2, Chat_photo))}, {~"small_file_unique_id", gleam@json:string(erlang:element(3, Chat_photo))}, {~"big_file_id", gleam@json:string(erlang:element(4, Chat_photo))}, {~"big_file_unique_id", gleam@json:string(erlang:element(5, Chat_photo))}]).

-spec encode_chat_full_info(telega@model@types:chat_full_info()) -> gleam@json:json().
encode_chat_full_info(Chat_full_info) ->
    telega@internal@utils:json_object_filter_nulls([{~"id", gleam@json:int(erlang:element(2, Chat_full_info))}, {~"type", gleam@json:string(erlang:element(3, Chat_full_info))}, {~"title", gleam@json:nullable(erlang:element(4, Chat_full_info), fun gleam@json:string/1)}, {~"username", gleam@json:nullable(erlang:element(5, Chat_full_info), fun gleam@json:string/1)}, {~"first_name", gleam@json:nullable(erlang:element(6, Chat_full_info), fun gleam@json:string/1)}, {~"last_name", gleam@json:nullable(erlang:element(7, Chat_full_info), fun gleam@json:string/1)}, {~"is_forum", gleam@json:nullable(erlang:element(8, Chat_full_info), fun gleam@json:bool/1)}, {~"is_direct_messages", gleam@json:nullable(erlang:element(9, Chat_full_info), fun gleam@json:bool/1)}, {~"accent_color_id", gleam@json:int(erlang:element(10, Chat_full_info))}, {~"max_reaction_count", gleam@json:int(erlang:element(11, Chat_full_info))}, {~"photo", gleam@json:nullable(erlang:element(12, Chat_full_info), fun encode_chat_photo/1)}, {~"active_usernames", gleam@json:nullable(erlang:element(13, Chat_full_info), fun(_capture) ->
        gleam@json:array(_capture, fun gleam@json:string/1)
    end)}, {~"birthdate", gleam@json:nullable(erlang:element(14, Chat_full_info), fun encode_birthdate/1)}, {~"business_intro", gleam@json:nullable(erlang:element(15, Chat_full_info), fun encode_business_intro/1)}, {~"business_location", gleam@json:nullable(erlang:element(16, Chat_full_info), fun encode_business_location/1)}, {~"business_opening_hours", gleam@json:nullable(erlang:element(17, Chat_full_info), fun encode_business_opening_hours/1)}, {~"personal_chat", gleam@json:nullable(erlang:element(18, Chat_full_info), fun encode_chat/1)}, {~"parent_chat", gleam@json:nullable(erlang:element(19, Chat_full_info), fun encode_chat/1)}, {~"available_reactions", gleam@json:nullable(erlang:element(20, Chat_full_info), fun(_capture) ->
        gleam@json:array(_capture, fun encode_reaction_type/1)
    end)}, {~"background_custom_emoji_id", gleam@json:nullable(erlang:element(21, Chat_full_info), fun gleam@json:string/1)}, {~"profile_accent_color_id", gleam@json:nullable(erlang:element(22, Chat_full_info), fun gleam@json:int/1)}, {~"profile_background_custom_emoji_id", gleam@json:nullable(erlang:element(23, Chat_full_info), fun gleam@json:string/1)}, {~"emoji_status_custom_emoji_id", gleam@json:nullable(erlang:element(24, Chat_full_info), fun gleam@json:string/1)}, {~"emoji_status_expiration_date", gleam@json:nullable(erlang:element(25, Chat_full_info), fun gleam@json:int/1)}, {~"bio", gleam@json:nullable(erlang:element(26, Chat_full_info), fun gleam@json:string/1)}, {~"has_private_forwards", gleam@json:nullable(erlang:element(27, Chat_full_info), fun gleam@json:bool/1)}, {~"has_restricted_voice_and_video_messages", gleam@json:nullable(erlang:element(28, Chat_full_info), fun gleam@json:bool/1)}, {~"join_to_send_messages", gleam@json:nullable(erlang:element(29, Chat_full_info), fun gleam@json:bool/1)}, {~"join_by_request", gleam@json:nullable(erlang:element(30, Chat_full_info), fun gleam@json:bool/1)}, {~"description", gleam@json:nullable(erlang:element(31, Chat_full_info), fun gleam@json:string/1)}, {~"invite_link", gleam@json:nullable(erlang:element(32, Chat_full_info), fun gleam@json:string/1)}, {~"pinned_message", gleam@json:nullable(erlang:element(33, Chat_full_info), fun encode_message/1)}, {~"permissions", gleam@json:nullable(erlang:element(34, Chat_full_info), fun encode_chat_permissions/1)}, {~"accepted_gift_types", encode_accepted_gift_types(erlang:element(35, Chat_full_info))}, {~"can_send_paid_media", gleam@json:nullable(erlang:element(36, Chat_full_info), fun gleam@json:bool/1)}, {~"slow_mode_delay", gleam@json:nullable(erlang:element(37, Chat_full_info), fun gleam@json:int/1)}, {~"unrestrict_boost_count", gleam@json:nullable(erlang:element(38, Chat_full_info), fun gleam@json:int/1)}, {~"message_auto_delete_time", gleam@json:nullable(erlang:element(39, Chat_full_info), fun gleam@json:int/1)}, {~"has_aggressive_anti_spam_enabled", gleam@json:nullable(erlang:element(40, Chat_full_info), fun gleam@json:bool/1)}, {~"has_hidden_members", gleam@json:nullable(erlang:element(41, Chat_full_info), fun gleam@json:bool/1)}, {~"has_protected_content", gleam@json:nullable(erlang:element(42, Chat_full_info), fun gleam@json:bool/1)}, {~"has_visible_history", gleam@json:nullable(erlang:element(43, Chat_full_info), fun gleam@json:bool/1)}, {~"sticker_set_name", gleam@json:nullable(erlang:element(44, Chat_full_info), fun gleam@json:string/1)}, {~"can_set_sticker_set", gleam@json:nullable(erlang:element(45, Chat_full_info), fun gleam@json:bool/1)}, {~"custom_emoji_sticker_set_name", gleam@json:nullable(erlang:element(46, Chat_full_info), fun gleam@json:string/1)}, {~"linked_chat_id", gleam@json:nullable(erlang:element(47, Chat_full_info), fun gleam@json:int/1)}, {~"location", gleam@json:nullable(erlang:element(48, Chat_full_info), fun encode_chat_location/1)}, {~"rating", gleam@json:nullable(erlang:element(49, Chat_full_info), fun encode_user_rating/1)}, {~"first_profile_audio", gleam@json:nullable(erlang:element(50, Chat_full_info), fun encode_audio/1)}, {~"unique_gift_colors", gleam@json:nullable(erlang:element(51, Chat_full_info), fun encode_unique_gift_colors/1)}, {~"paid_message_star_count", gleam@json:nullable(erlang:element(52, Chat_full_info), fun gleam@json:int/1)}, {~"guard_bot", gleam@json:nullable(erlang:element(53, Chat_full_info), fun encode_user/1)}, {~"community", gleam@json:nullable(erlang:element(54, Chat_full_info), fun encode_community/1)}]).

-spec encode_chat_invite_link(telega@model@types:chat_invite_link()) -> gleam@json:json().
encode_chat_invite_link(Chat_invite_link) ->
    telega@internal@utils:json_object_filter_nulls([{~"invite_link", gleam@json:string(erlang:element(2, Chat_invite_link))}, {~"creator", encode_user(erlang:element(3, Chat_invite_link))}, {~"creates_join_request", gleam@json:bool(erlang:element(4, Chat_invite_link))}, {~"is_primary", gleam@json:bool(erlang:element(5, Chat_invite_link))}, {~"is_revoked", gleam@json:bool(erlang:element(6, Chat_invite_link))}, {~"name", gleam@json:nullable(erlang:element(7, Chat_invite_link), fun gleam@json:string/1)}, {~"expire_date", gleam@json:nullable(erlang:element(8, Chat_invite_link), fun gleam@json:int/1)}, {~"member_limit", gleam@json:nullable(erlang:element(9, Chat_invite_link), fun gleam@json:int/1)}, {~"pending_join_request_count", gleam@json:nullable(erlang:element(10, Chat_invite_link), fun gleam@json:int/1)}, {~"subscription_period", gleam@json:nullable(erlang:element(11, Chat_invite_link), fun gleam@json:int/1)}, {~"subscription_price", gleam@json:nullable(erlang:element(12, Chat_invite_link), fun gleam@json:int/1)}]).

-spec encode_chat_join_request(telega@model@types:chat_join_request()) -> gleam@json:json().
encode_chat_join_request(Chat_join_request) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat", encode_chat(erlang:element(2, Chat_join_request))}, {~"from", encode_user(erlang:element(3, Chat_join_request))}, {~"user_chat_id", gleam@json:int(erlang:element(4, Chat_join_request))}, {~"date", gleam@json:int(erlang:element(5, Chat_join_request))}, {~"bio", gleam@json:nullable(erlang:element(6, Chat_join_request), fun gleam@json:string/1)}, {~"invite_link", gleam@json:nullable(erlang:element(7, Chat_join_request), fun encode_chat_invite_link/1)}, {~"query_id", gleam@json:nullable(erlang:element(8, Chat_join_request), fun gleam@json:string/1)}]).

-spec encode_chat_member_administrator(telega@model@types:chat_member_administrator()) -> gleam@json:json().
encode_chat_member_administrator(Chat_member_administrator) ->
    telega@internal@utils:json_object_filter_nulls([{~"status", gleam@json:string(erlang:element(2, Chat_member_administrator))}, {~"user", encode_user(erlang:element(3, Chat_member_administrator))}, {~"can_be_edited", gleam@json:bool(erlang:element(4, Chat_member_administrator))}, {~"is_anonymous", gleam@json:bool(erlang:element(5, Chat_member_administrator))}, {~"can_manage_chat", gleam@json:bool(erlang:element(6, Chat_member_administrator))}, {~"can_delete_messages", gleam@json:bool(erlang:element(7, Chat_member_administrator))}, {~"can_manage_video_chats", gleam@json:bool(erlang:element(8, Chat_member_administrator))}, {~"can_restrict_members", gleam@json:bool(erlang:element(9, Chat_member_administrator))}, {~"can_promote_members", gleam@json:bool(erlang:element(10, Chat_member_administrator))}, {~"can_change_info", gleam@json:bool(erlang:element(11, Chat_member_administrator))}, {~"can_invite_users", gleam@json:bool(erlang:element(12, Chat_member_administrator))}, {~"can_post_stories", gleam@json:bool(erlang:element(13, Chat_member_administrator))}, {~"can_edit_stories", gleam@json:bool(erlang:element(14, Chat_member_administrator))}, {~"can_delete_stories", gleam@json:bool(erlang:element(15, Chat_member_administrator))}, {~"can_post_messages", gleam@json:nullable(erlang:element(16, Chat_member_administrator), fun gleam@json:bool/1)}, {~"can_edit_messages", gleam@json:nullable(erlang:element(17, Chat_member_administrator), fun gleam@json:bool/1)}, {~"can_pin_messages", gleam@json:nullable(erlang:element(18, Chat_member_administrator), fun gleam@json:bool/1)}, {~"can_manage_topics", gleam@json:nullable(erlang:element(19, Chat_member_administrator), fun gleam@json:bool/1)}, {~"can_manage_direct_messages", gleam@json:nullable(erlang:element(20, Chat_member_administrator), fun gleam@json:bool/1)}, {~"can_manage_tags", gleam@json:nullable(erlang:element(21, Chat_member_administrator), fun gleam@json:bool/1)}, {~"can_send_welcome_messages", gleam@json:bool(erlang:element(22, Chat_member_administrator))}, {~"custom_title", gleam@json:nullable(erlang:element(23, Chat_member_administrator), fun gleam@json:string/1)}]).

-spec encode_chat_member_banned(telega@model@types:chat_member_banned()) -> gleam@json:json().
encode_chat_member_banned(Chat_member_banned) ->
    telega@internal@utils:json_object_filter_nulls([{~"status", gleam@json:string(erlang:element(2, Chat_member_banned))}, {~"user", encode_user(erlang:element(3, Chat_member_banned))}, {~"until_date", gleam@json:int(erlang:element(4, Chat_member_banned))}]).

-spec encode_chat_member_left(telega@model@types:chat_member_left()) -> gleam@json:json().
encode_chat_member_left(Chat_member_left) ->
    telega@internal@utils:json_object_filter_nulls([{~"status", gleam@json:string(erlang:element(2, Chat_member_left))}, {~"user", encode_user(erlang:element(3, Chat_member_left))}]).

-spec encode_chat_member_member(telega@model@types:chat_member_member()) -> gleam@json:json().
encode_chat_member_member(Chat_member_member) ->
    telega@internal@utils:json_object_filter_nulls([{~"status", gleam@json:string(erlang:element(2, Chat_member_member))}, {~"tag", gleam@json:nullable(erlang:element(3, Chat_member_member), fun gleam@json:string/1)}, {~"user", encode_user(erlang:element(4, Chat_member_member))}, {~"until_date", gleam@json:nullable(erlang:element(5, Chat_member_member), fun gleam@json:int/1)}]).

-spec encode_chat_member_owner(telega@model@types:chat_member_owner()) -> gleam@json:json().
encode_chat_member_owner(Chat_member_owner) ->
    telega@internal@utils:json_object_filter_nulls([{~"status", gleam@json:string(erlang:element(2, Chat_member_owner))}, {~"user", encode_user(erlang:element(3, Chat_member_owner))}, {~"is_anonymous", gleam@json:bool(erlang:element(4, Chat_member_owner))}, {~"custom_title", gleam@json:nullable(erlang:element(5, Chat_member_owner), fun gleam@json:string/1)}]).

-spec encode_chat_member_restricted(telega@model@types:chat_member_restricted()) -> gleam@json:json().
encode_chat_member_restricted(Chat_member_restricted) ->
    telega@internal@utils:json_object_filter_nulls([{~"status", gleam@json:string(erlang:element(2, Chat_member_restricted))}, {~"tag", gleam@json:nullable(erlang:element(3, Chat_member_restricted), fun gleam@json:string/1)}, {~"user", encode_user(erlang:element(4, Chat_member_restricted))}, {~"is_member", gleam@json:bool(erlang:element(5, Chat_member_restricted))}, {~"can_send_messages", gleam@json:bool(erlang:element(6, Chat_member_restricted))}, {~"can_send_audios", gleam@json:bool(erlang:element(7, Chat_member_restricted))}, {~"can_send_documents", gleam@json:bool(erlang:element(8, Chat_member_restricted))}, {~"can_send_photos", gleam@json:bool(erlang:element(9, Chat_member_restricted))}, {~"can_send_videos", gleam@json:bool(erlang:element(10, Chat_member_restricted))}, {~"can_send_video_notes", gleam@json:bool(erlang:element(11, Chat_member_restricted))}, {~"can_send_voice_notes", gleam@json:bool(erlang:element(12, Chat_member_restricted))}, {~"can_send_polls", gleam@json:bool(erlang:element(13, Chat_member_restricted))}, {~"can_send_other_messages", gleam@json:bool(erlang:element(14, Chat_member_restricted))}, {~"can_add_web_page_previews", gleam@json:bool(erlang:element(15, Chat_member_restricted))}, {~"can_react_to_messages", gleam@json:bool(erlang:element(16, Chat_member_restricted))}, {~"can_edit_tag", gleam@json:bool(erlang:element(17, Chat_member_restricted))}, {~"can_change_info", gleam@json:bool(erlang:element(18, Chat_member_restricted))}, {~"can_invite_users", gleam@json:bool(erlang:element(19, Chat_member_restricted))}, {~"can_pin_messages", gleam@json:bool(erlang:element(20, Chat_member_restricted))}, {~"can_manage_topics", gleam@json:bool(erlang:element(21, Chat_member_restricted))}, {~"until_date", gleam@json:int(erlang:element(22, Chat_member_restricted))}]).

-spec encode_chat_member(telega@model@types:chat_member()) -> gleam@json:json().
encode_chat_member(Value) ->
    case Value of
        {chat_member_owner_chat_member, Inner_value} ->
            encode_chat_member_owner(Inner_value);

        {chat_member_administrator_chat_member, Inner_value@1} ->
            encode_chat_member_administrator(Inner_value@1);

        {chat_member_member_chat_member, Inner_value@2} ->
            encode_chat_member_member(Inner_value@2);

        {chat_member_restricted_chat_member, Inner_value@3} ->
            encode_chat_member_restricted(Inner_value@3);

        {chat_member_left_chat_member, Inner_value@4} ->
            encode_chat_member_left(Inner_value@4);

        {chat_member_banned_chat_member, Inner_value@5} ->
            encode_chat_member_banned(Inner_value@5)
    end.

-spec encode_chat_member_updated(telega@model@types:chat_member_updated()) -> gleam@json:json().
encode_chat_member_updated(Chat_member_updated) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat", encode_chat(erlang:element(2, Chat_member_updated))}, {~"from", encode_user(erlang:element(3, Chat_member_updated))}, {~"date", gleam@json:int(erlang:element(4, Chat_member_updated))}, {~"old_chat_member", encode_chat_member(erlang:element(5, Chat_member_updated))}, {~"new_chat_member", encode_chat_member(erlang:element(6, Chat_member_updated))}, {~"invite_link", gleam@json:nullable(erlang:element(7, Chat_member_updated), fun encode_chat_invite_link/1)}, {~"via_join_request", gleam@json:nullable(erlang:element(8, Chat_member_updated), fun gleam@json:bool/1)}, {~"via_chat_folder_invite_link", gleam@json:nullable(erlang:element(9, Chat_member_updated), fun gleam@json:bool/1)}]).

-spec encode_chosen_inline_result(telega@model@types:chosen_inline_result()) -> gleam@json:json().
encode_chosen_inline_result(Chosen_inline_result) ->
    telega@internal@utils:json_object_filter_nulls([{~"result_id", gleam@json:string(erlang:element(2, Chosen_inline_result))}, {~"from", encode_user(erlang:element(3, Chosen_inline_result))}, {~"location", gleam@json:nullable(erlang:element(4, Chosen_inline_result), fun encode_location/1)}, {~"inline_message_id", gleam@json:nullable(erlang:element(5, Chosen_inline_result), fun gleam@json:string/1)}, {~"query", gleam@json:string(erlang:element(6, Chosen_inline_result))}]).

-spec encode_ephemeral_message_parameters(telega@model@types:ephemeral_message_parameters()) -> gleam@json:json().
encode_ephemeral_message_parameters(Ephemeral_message_parameters) ->
    telega@internal@utils:json_object_filter_nulls([{~"receiver_user_id", gleam@json:int(erlang:element(2, Ephemeral_message_parameters))}, {~"callback_query_id", gleam@json:nullable(erlang:element(3, Ephemeral_message_parameters), fun gleam@json:string/1)}, {~"replace_callback_query_message", gleam@json:nullable(erlang:element(4, Ephemeral_message_parameters), fun gleam@json:bool/1)}]).

-spec encode_force_reply(telega@model@types:force_reply()) -> gleam@json:json().
encode_force_reply(Force_reply) ->
    telega@internal@utils:json_object_filter_nulls([{~"force_reply", gleam@json:bool(erlang:element(2, Force_reply))}, {~"input_field_placeholder", gleam@json:nullable(erlang:element(3, Force_reply), fun gleam@json:string/1)}, {~"selective", gleam@json:nullable(erlang:element(4, Force_reply), fun gleam@json:bool/1)}]).

-spec encode_forum_topic(telega@model@types:forum_topic()) -> gleam@json:json().
encode_forum_topic(Forum_topic) ->
    telega@internal@utils:json_object_filter_nulls([{~"message_thread_id", gleam@json:int(erlang:element(2, Forum_topic))}, {~"name", gleam@json:string(erlang:element(3, Forum_topic))}, {~"icon_color", gleam@json:int(erlang:element(4, Forum_topic))}, {~"icon_custom_emoji_id", gleam@json:nullable(erlang:element(5, Forum_topic), fun gleam@json:string/1)}, {~"is_name_implicit", gleam@json:nullable(erlang:element(6, Forum_topic), fun gleam@json:bool/1)}]).

-spec encode_game_high_score(telega@model@types:game_high_score()) -> gleam@json:json().
encode_game_high_score(Game_high_score) ->
    telega@internal@utils:json_object_filter_nulls([{~"position", gleam@json:int(erlang:element(2, Game_high_score))}, {~"user", encode_user(erlang:element(3, Game_high_score))}, {~"score", gleam@json:int(erlang:element(4, Game_high_score))}]).

-spec encode_gifts(telega@model@types:gifts()) -> gleam@json:json().
encode_gifts(Gifts) ->
    telega@internal@utils:json_object_filter_nulls([{~"gifts", fun(_capture) ->
        gleam@json:array(_capture, fun encode_gift/1)
    end(erlang:element(2, Gifts))}]).

-spec encode_inline_query(telega@model@types:inline_query()) -> gleam@json:json().
encode_inline_query(Inline_query) ->
    telega@internal@utils:json_object_filter_nulls([{~"id", gleam@json:string(erlang:element(2, Inline_query))}, {~"from", encode_user(erlang:element(3, Inline_query))}, {~"query", gleam@json:string(erlang:element(4, Inline_query))}, {~"offset", gleam@json:string(erlang:element(5, Inline_query))}, {~"chat_type", gleam@json:nullable(erlang:element(6, Inline_query), fun gleam@json:string/1)}, {~"location", gleam@json:nullable(erlang:element(7, Inline_query), fun encode_location/1)}]).

-spec encode_labeled_price(telega@model@types:labeled_price()) -> gleam@json:json().
encode_labeled_price(Labeled_price) ->
    telega@internal@utils:json_object_filter_nulls([{~"label", gleam@json:string(erlang:element(2, Labeled_price))}, {~"amount", gleam@json:int(erlang:element(3, Labeled_price))}]).

-spec encode_input_invoice_message_content(telega@model@types:input_invoice_message_content()) -> gleam@json:json().
encode_input_invoice_message_content(Input_invoice_message_content) ->
    telega@internal@utils:json_object_filter_nulls([{~"title", gleam@json:string(erlang:element(2, Input_invoice_message_content))}, {~"description", gleam@json:string(erlang:element(3, Input_invoice_message_content))}, {~"payload", gleam@json:string(erlang:element(4, Input_invoice_message_content))}, {~"provider_token", gleam@json:nullable(erlang:element(5, Input_invoice_message_content), fun gleam@json:string/1)}, {~"currency", gleam@json:string(erlang:element(6, Input_invoice_message_content))}, {~"prices", fun(_capture) ->
        gleam@json:array(_capture, fun encode_labeled_price/1)
    end(erlang:element(7, Input_invoice_message_content))}, {~"max_tip_amount", gleam@json:nullable(erlang:element(8, Input_invoice_message_content), fun gleam@json:int/1)}, {~"suggested_tip_amounts", gleam@json:nullable(erlang:element(9, Input_invoice_message_content), fun(_capture) ->
        gleam@json:array(_capture, fun gleam@json:int/1)
    end)}, {~"provider_data", gleam@json:nullable(erlang:element(10, Input_invoice_message_content), fun gleam@json:string/1)}, {~"photo_url", gleam@json:nullable(erlang:element(11, Input_invoice_message_content), fun gleam@json:string/1)}, {~"photo_size", gleam@json:nullable(erlang:element(12, Input_invoice_message_content), fun gleam@json:int/1)}, {~"photo_width", gleam@json:nullable(erlang:element(13, Input_invoice_message_content), fun gleam@json:int/1)}, {~"photo_height", gleam@json:nullable(erlang:element(14, Input_invoice_message_content), fun gleam@json:int/1)}, {~"need_name", gleam@json:nullable(erlang:element(15, Input_invoice_message_content), fun gleam@json:bool/1)}, {~"need_phone_number", gleam@json:nullable(erlang:element(16, Input_invoice_message_content), fun gleam@json:bool/1)}, {~"need_email", gleam@json:nullable(erlang:element(17, Input_invoice_message_content), fun gleam@json:bool/1)}, {~"need_shipping_address", gleam@json:nullable(erlang:element(18, Input_invoice_message_content), fun gleam@json:bool/1)}, {~"send_phone_number_to_provider", gleam@json:nullable(erlang:element(19, Input_invoice_message_content), fun gleam@json:bool/1)}, {~"send_email_to_provider", gleam@json:nullable(erlang:element(20, Input_invoice_message_content), fun gleam@json:bool/1)}, {~"is_flexible", gleam@json:nullable(erlang:element(21, Input_invoice_message_content), fun gleam@json:bool/1)}]).

-spec encode_input_contact_message_content(telega@model@types:input_contact_message_content()) -> gleam@json:json().
encode_input_contact_message_content(Input_contact_message_content) ->
    telega@internal@utils:json_object_filter_nulls([{~"phone_number", gleam@json:string(erlang:element(2, Input_contact_message_content))}, {~"first_name", gleam@json:string(erlang:element(3, Input_contact_message_content))}, {~"last_name", gleam@json:nullable(erlang:element(4, Input_contact_message_content), fun gleam@json:string/1)}, {~"vcard", gleam@json:nullable(erlang:element(5, Input_contact_message_content), fun gleam@json:string/1)}]).

-spec encode_input_venue_message_content(telega@model@types:input_venue_message_content()) -> gleam@json:json().
encode_input_venue_message_content(Input_venue_message_content) ->
    telega@internal@utils:json_object_filter_nulls([{~"latitude", gleam@json:float(erlang:element(2, Input_venue_message_content))}, {~"longitude", gleam@json:float(erlang:element(3, Input_venue_message_content))}, {~"title", gleam@json:string(erlang:element(4, Input_venue_message_content))}, {~"address", gleam@json:string(erlang:element(5, Input_venue_message_content))}, {~"foursquare_id", gleam@json:nullable(erlang:element(6, Input_venue_message_content), fun gleam@json:string/1)}, {~"foursquare_type", gleam@json:nullable(erlang:element(7, Input_venue_message_content), fun gleam@json:string/1)}, {~"google_place_id", gleam@json:nullable(erlang:element(8, Input_venue_message_content), fun gleam@json:string/1)}, {~"google_place_type", gleam@json:nullable(erlang:element(9, Input_venue_message_content), fun gleam@json:string/1)}]).

-spec encode_input_location_message_content(telega@model@types:input_location_message_content()) -> gleam@json:json().
encode_input_location_message_content(Input_location_message_content) ->
    telega@internal@utils:json_object_filter_nulls([{~"latitude", gleam@json:float(erlang:element(2, Input_location_message_content))}, {~"longitude", gleam@json:float(erlang:element(3, Input_location_message_content))}, {~"horizontal_accuracy", gleam@json:nullable(erlang:element(4, Input_location_message_content), fun gleam@json:float/1)}, {~"live_period", gleam@json:nullable(erlang:element(5, Input_location_message_content), fun gleam@json:int/1)}, {~"heading", gleam@json:nullable(erlang:element(6, Input_location_message_content), fun gleam@json:int/1)}, {~"proximity_alert_radius", gleam@json:nullable(erlang:element(7, Input_location_message_content), fun gleam@json:int/1)}]).

-spec encode_input_media_animation(telega@model@types:input_media_animation()) -> gleam@json:json().
encode_input_media_animation(Input_media_animation) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_media_animation))}, {~"media", gleam@json:string(erlang:element(3, Input_media_animation))}, {~"thumbnail", gleam@json:nullable(erlang:element(4, Input_media_animation), fun gleam@json:string/1)}, {~"caption", gleam@json:nullable(erlang:element(5, Input_media_animation), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(6, Input_media_animation), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(7, Input_media_animation), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"show_caption_above_media", gleam@json:nullable(erlang:element(8, Input_media_animation), fun gleam@json:bool/1)}, {~"width", gleam@json:nullable(erlang:element(9, Input_media_animation), fun gleam@json:int/1)}, {~"height", gleam@json:nullable(erlang:element(10, Input_media_animation), fun gleam@json:int/1)}, {~"duration", gleam@json:nullable(erlang:element(11, Input_media_animation), fun gleam@json:int/1)}, {~"has_spoiler", gleam@json:nullable(erlang:element(12, Input_media_animation), fun gleam@json:bool/1)}]).

-spec encode_input_rich_message_media(telega@model@types:input_rich_message_media()) -> gleam@json:json().
encode_input_rich_message_media(Input_rich_message_media) ->
    telega@internal@utils:json_object_filter_nulls([{~"id", gleam@json:string(erlang:element(2, Input_rich_message_media))}, {~"media", encode_input_media_animation(erlang:element(3, Input_rich_message_media))}]).

-spec encode_input_rich_block_thinking(telega@model@types:input_rich_block_thinking()) -> gleam@json:json().
encode_input_rich_block_thinking(Input_rich_block_thinking) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_rich_block_thinking))}, {~"text", encode_rich_text(erlang:element(3, Input_rich_block_thinking))}]).

-spec encode_input_media_voice_note(telega@model@types:input_media_voice_note()) -> gleam@json:json().
encode_input_media_voice_note(Input_media_voice_note) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_media_voice_note))}, {~"media", gleam@json:string(erlang:element(3, Input_media_voice_note))}, {~"caption", gleam@json:nullable(erlang:element(4, Input_media_voice_note), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(5, Input_media_voice_note), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(6, Input_media_voice_note), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"duration", gleam@json:nullable(erlang:element(7, Input_media_voice_note), fun gleam@json:int/1)}]).

-spec encode_input_rich_block_voice_note(telega@model@types:input_rich_block_voice_note()) -> gleam@json:json().
encode_input_rich_block_voice_note(Input_rich_block_voice_note) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_rich_block_voice_note))}, {~"voice_note", encode_input_media_voice_note(erlang:element(3, Input_rich_block_voice_note))}, {~"caption", gleam@json:nullable(erlang:element(4, Input_rich_block_voice_note), fun encode_rich_block_caption/1)}]).

-spec encode_input_media_video(telega@model@types:input_media_video()) -> gleam@json:json().
encode_input_media_video(Input_media_video) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_media_video))}, {~"media", gleam@json:string(erlang:element(3, Input_media_video))}, {~"thumbnail", gleam@json:nullable(erlang:element(4, Input_media_video), fun gleam@json:string/1)}, {~"cover", gleam@json:nullable(erlang:element(5, Input_media_video), fun gleam@json:string/1)}, {~"start_timestamp", gleam@json:nullable(erlang:element(6, Input_media_video), fun gleam@json:int/1)}, {~"caption", gleam@json:nullable(erlang:element(7, Input_media_video), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(8, Input_media_video), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(9, Input_media_video), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"show_caption_above_media", gleam@json:nullable(erlang:element(10, Input_media_video), fun gleam@json:bool/1)}, {~"width", gleam@json:nullable(erlang:element(11, Input_media_video), fun gleam@json:int/1)}, {~"height", gleam@json:nullable(erlang:element(12, Input_media_video), fun gleam@json:int/1)}, {~"duration", gleam@json:nullable(erlang:element(13, Input_media_video), fun gleam@json:int/1)}, {~"supports_streaming", gleam@json:nullable(erlang:element(14, Input_media_video), fun gleam@json:bool/1)}, {~"has_spoiler", gleam@json:nullable(erlang:element(15, Input_media_video), fun gleam@json:bool/1)}]).

-spec encode_input_rich_block_video(telega@model@types:input_rich_block_video()) -> gleam@json:json().
encode_input_rich_block_video(Input_rich_block_video) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_rich_block_video))}, {~"video", encode_input_media_video(erlang:element(3, Input_rich_block_video))}, {~"caption", gleam@json:nullable(erlang:element(4, Input_rich_block_video), fun encode_rich_block_caption/1)}]).

-spec encode_input_media_photo(telega@model@types:input_media_photo()) -> gleam@json:json().
encode_input_media_photo(Input_media_photo) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_media_photo))}, {~"media", gleam@json:string(erlang:element(3, Input_media_photo))}, {~"caption", gleam@json:nullable(erlang:element(4, Input_media_photo), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(5, Input_media_photo), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(6, Input_media_photo), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"show_caption_above_media", gleam@json:nullable(erlang:element(7, Input_media_photo), fun gleam@json:bool/1)}, {~"has_spoiler", gleam@json:nullable(erlang:element(8, Input_media_photo), fun gleam@json:bool/1)}]).

-spec encode_input_rich_block_photo(telega@model@types:input_rich_block_photo()) -> gleam@json:json().
encode_input_rich_block_photo(Input_rich_block_photo) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_rich_block_photo))}, {~"photo", encode_input_media_photo(erlang:element(3, Input_rich_block_photo))}, {~"caption", gleam@json:nullable(erlang:element(4, Input_rich_block_photo), fun encode_rich_block_caption/1)}]).

-spec encode_input_media_document(telega@model@types:input_media_document()) -> gleam@json:json().
encode_input_media_document(Input_media_document) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_media_document))}, {~"media", gleam@json:string(erlang:element(3, Input_media_document))}, {~"thumbnail", gleam@json:nullable(erlang:element(4, Input_media_document), fun gleam@json:string/1)}, {~"caption", gleam@json:nullable(erlang:element(5, Input_media_document), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(6, Input_media_document), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(7, Input_media_document), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"disable_content_type_detection", gleam@json:nullable(erlang:element(8, Input_media_document), fun gleam@json:bool/1)}]).

-spec encode_input_rich_block_document(telega@model@types:input_rich_block_document()) -> gleam@json:json().
encode_input_rich_block_document(Input_rich_block_document) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_rich_block_document))}, {~"document", encode_input_media_document(erlang:element(3, Input_rich_block_document))}, {~"caption", gleam@json:nullable(erlang:element(4, Input_rich_block_document), fun encode_rich_block_caption/1)}]).

-spec encode_input_media_audio(telega@model@types:input_media_audio()) -> gleam@json:json().
encode_input_media_audio(Input_media_audio) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_media_audio))}, {~"media", gleam@json:string(erlang:element(3, Input_media_audio))}, {~"thumbnail", gleam@json:nullable(erlang:element(4, Input_media_audio), fun gleam@json:string/1)}, {~"caption", gleam@json:nullable(erlang:element(5, Input_media_audio), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(6, Input_media_audio), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(7, Input_media_audio), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"duration", gleam@json:nullable(erlang:element(8, Input_media_audio), fun gleam@json:int/1)}, {~"performer", gleam@json:nullable(erlang:element(9, Input_media_audio), fun gleam@json:string/1)}, {~"title", gleam@json:nullable(erlang:element(10, Input_media_audio), fun gleam@json:string/1)}]).

-spec encode_input_rich_block_audio(telega@model@types:input_rich_block_audio()) -> gleam@json:json().
encode_input_rich_block_audio(Input_rich_block_audio) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_rich_block_audio))}, {~"audio", encode_input_media_audio(erlang:element(3, Input_rich_block_audio))}, {~"caption", gleam@json:nullable(erlang:element(4, Input_rich_block_audio), fun encode_rich_block_caption/1)}]).

-spec encode_input_rich_block_animation(telega@model@types:input_rich_block_animation()) -> gleam@json:json().
encode_input_rich_block_animation(Input_rich_block_animation) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_rich_block_animation))}, {~"animation", encode_input_media_animation(erlang:element(3, Input_rich_block_animation))}, {~"caption", gleam@json:nullable(erlang:element(4, Input_rich_block_animation), fun encode_rich_block_caption/1)}]).

-spec encode_input_rich_block_buttons(telega@model@types:input_rich_block_buttons()) -> gleam@json:json().
encode_input_rich_block_buttons(Input_rich_block_buttons) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_rich_block_buttons))}, {~"buttons", fun(_capture) ->
        gleam@json:array(_capture, fun encode_rich_message_button/1)
    end(erlang:element(3, Input_rich_block_buttons))}, {~"align", gleam@json:nullable(erlang:element(4, Input_rich_block_buttons), fun gleam@json:string/1)}]).

-spec encode_input_rich_block_map(telega@model@types:input_rich_block_map()) -> gleam@json:json().
encode_input_rich_block_map(Input_rich_block_map) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_rich_block_map))}, {~"location", encode_location(erlang:element(3, Input_rich_block_map))}, {~"zoom", gleam@json:nullable(erlang:element(4, Input_rich_block_map), fun gleam@json:int/1)}, {~"width", gleam@json:nullable(erlang:element(5, Input_rich_block_map), fun gleam@json:int/1)}, {~"height", gleam@json:nullable(erlang:element(6, Input_rich_block_map), fun gleam@json:int/1)}, {~"caption", gleam@json:nullable(erlang:element(7, Input_rich_block_map), fun encode_rich_block_caption/1)}]).

-spec encode_input_rich_block_table(telega@model@types:input_rich_block_table()) -> gleam@json:json().
encode_input_rich_block_table(Input_rich_block_table) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_rich_block_table))}, {~"cells", fun(Rows) ->
        gleam@json:array(Rows, fun(Row) ->
            gleam@json:array(Row, fun encode_rich_block_table_cell/1)
        end)
    end(erlang:element(3, Input_rich_block_table))}, {~"is_bordered", gleam@json:nullable(erlang:element(4, Input_rich_block_table), fun gleam@json:bool/1)}, {~"is_striped", gleam@json:nullable(erlang:element(5, Input_rich_block_table), fun gleam@json:bool/1)}, {~"is_compact", gleam@json:nullable(erlang:element(6, Input_rich_block_table), fun gleam@json:bool/1)}, {~"caption", gleam@json:nullable(erlang:element(7, Input_rich_block_table), fun encode_rich_text/1)}]).

-spec encode_input_rich_block_pull_quotation(telega@model@types:input_rich_block_pull_quotation()) -> gleam@json:json().
encode_input_rich_block_pull_quotation(Input_rich_block_pull_quotation) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_rich_block_pull_quotation))}, {~"text", encode_rich_text(erlang:element(3, Input_rich_block_pull_quotation))}, {~"credit", gleam@json:nullable(erlang:element(4, Input_rich_block_pull_quotation), fun encode_rich_text/1)}]).

-spec encode_input_rich_block_expandable_block_quotation(telega@model@types:input_rich_block_expandable_block_quotation()) -> gleam@json:json().
encode_input_rich_block_expandable_block_quotation(Input_rich_block_expandable_block_quotation) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_rich_block_expandable_block_quotation))}, {~"text", encode_rich_text(erlang:element(3, Input_rich_block_expandable_block_quotation))}, {~"credit", gleam@json:nullable(erlang:element(4, Input_rich_block_expandable_block_quotation), fun encode_rich_text/1)}]).

-spec encode_input_rich_block_anchor(telega@model@types:input_rich_block_anchor()) -> gleam@json:json().
encode_input_rich_block_anchor(Input_rich_block_anchor) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_rich_block_anchor))}, {~"name", gleam@json:string(erlang:element(3, Input_rich_block_anchor))}]).

-spec encode_input_rich_block_mathematical_expression(telega@model@types:input_rich_block_mathematical_expression()) -> gleam@json:json().
encode_input_rich_block_mathematical_expression(Input_rich_block_mathematical_expression) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_rich_block_mathematical_expression))}, {~"expression", gleam@json:string(erlang:element(3, Input_rich_block_mathematical_expression))}]).

-spec encode_input_rich_block_divider(telega@model@types:input_rich_block_divider()) -> gleam@json:json().
encode_input_rich_block_divider(Input_rich_block_divider) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_rich_block_divider))}]).

-spec encode_input_rich_block_footer(telega@model@types:input_rich_block_footer()) -> gleam@json:json().
encode_input_rich_block_footer(Input_rich_block_footer) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_rich_block_footer))}, {~"text", encode_rich_text(erlang:element(3, Input_rich_block_footer))}]).

-spec encode_input_rich_block_preformatted(telega@model@types:input_rich_block_preformatted()) -> gleam@json:json().
encode_input_rich_block_preformatted(Input_rich_block_preformatted) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_rich_block_preformatted))}, {~"text", encode_rich_text(erlang:element(3, Input_rich_block_preformatted))}, {~"language", gleam@json:nullable(erlang:element(4, Input_rich_block_preformatted), fun gleam@json:string/1)}]).

-spec encode_input_rich_block_section_heading(telega@model@types:input_rich_block_section_heading()) -> gleam@json:json().
encode_input_rich_block_section_heading(Input_rich_block_section_heading) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_rich_block_section_heading))}, {~"text", encode_rich_text(erlang:element(3, Input_rich_block_section_heading))}, {~"size", gleam@json:int(erlang:element(4, Input_rich_block_section_heading))}]).

-spec encode_input_rich_block_paragraph(telega@model@types:input_rich_block_paragraph()) -> gleam@json:json().
encode_input_rich_block_paragraph(Input_rich_block_paragraph) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_rich_block_paragraph))}, {~"text", encode_rich_text(erlang:element(3, Input_rich_block_paragraph))}]).

-spec encode_input_rich_block_details(telega@model@types:input_rich_block_details()) -> gleam@json:json().
encode_input_rich_block_details(Input_rich_block_details) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_rich_block_details))}, {~"summary", encode_rich_text(erlang:element(3, Input_rich_block_details))}, {~"blocks", fun(_capture) ->
        gleam@json:array(_capture, fun encode_input_rich_block/1)
    end(erlang:element(4, Input_rich_block_details))}, {~"is_open", gleam@json:nullable(erlang:element(5, Input_rich_block_details), fun gleam@json:bool/1)}]).

-spec encode_input_rich_block_slideshow(telega@model@types:input_rich_block_slideshow()) -> gleam@json:json().
encode_input_rich_block_slideshow(Input_rich_block_slideshow) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_rich_block_slideshow))}, {~"blocks", fun(_capture) ->
        gleam@json:array(_capture, fun encode_input_rich_block/1)
    end(erlang:element(3, Input_rich_block_slideshow))}, {~"caption", gleam@json:nullable(erlang:element(4, Input_rich_block_slideshow), fun encode_rich_block_caption/1)}]).

-spec encode_input_rich_block_collage(telega@model@types:input_rich_block_collage()) -> gleam@json:json().
encode_input_rich_block_collage(Input_rich_block_collage) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_rich_block_collage))}, {~"blocks", fun(_capture) ->
        gleam@json:array(_capture, fun encode_input_rich_block/1)
    end(erlang:element(3, Input_rich_block_collage))}, {~"caption", gleam@json:nullable(erlang:element(4, Input_rich_block_collage), fun encode_rich_block_caption/1)}]).

-spec encode_input_rich_block_block_quotation(telega@model@types:input_rich_block_block_quotation()) -> gleam@json:json().
encode_input_rich_block_block_quotation(Input_rich_block_block_quotation) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_rich_block_block_quotation))}, {~"blocks", fun(_capture) ->
        gleam@json:array(_capture, fun encode_input_rich_block/1)
    end(erlang:element(3, Input_rich_block_block_quotation))}, {~"credit", gleam@json:nullable(erlang:element(4, Input_rich_block_block_quotation), fun encode_rich_text/1)}]).

-spec encode_input_rich_block_list_item(telega@model@types:input_rich_block_list_item()) -> gleam@json:json().
encode_input_rich_block_list_item(Input_rich_block_list_item) ->
    telega@internal@utils:json_object_filter_nulls([{~"blocks", fun(_capture) ->
        gleam@json:array(_capture, fun encode_input_rich_block/1)
    end(erlang:element(2, Input_rich_block_list_item))}, {~"has_checkbox", gleam@json:nullable(erlang:element(3, Input_rich_block_list_item), fun gleam@json:bool/1)}, {~"is_checked", gleam@json:nullable(erlang:element(4, Input_rich_block_list_item), fun gleam@json:bool/1)}, {~"value", gleam@json:nullable(erlang:element(5, Input_rich_block_list_item), fun gleam@json:int/1)}, {~"type", gleam@json:nullable(erlang:element(6, Input_rich_block_list_item), fun gleam@json:string/1)}]).

-spec encode_input_rich_block_list(telega@model@types:input_rich_block_list()) -> gleam@json:json().
encode_input_rich_block_list(Input_rich_block_list) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_rich_block_list))}, {~"items", fun(_capture) ->
        gleam@json:array(_capture, fun encode_input_rich_block_list_item/1)
    end(erlang:element(3, Input_rich_block_list))}]).

-spec encode_input_rich_block(telega@model@types:input_rich_block()) -> gleam@json:json().
encode_input_rich_block(Value) ->
    case Value of
        {input_rich_block_paragraph_input_rich_block, Inner_value} ->
            encode_input_rich_block_paragraph(Inner_value);

        {input_rich_block_section_heading_input_rich_block, Inner_value@1} ->
            encode_input_rich_block_section_heading(Inner_value@1);

        {input_rich_block_preformatted_input_rich_block, Inner_value@2} ->
            encode_input_rich_block_preformatted(Inner_value@2);

        {input_rich_block_footer_input_rich_block, Inner_value@3} ->
            encode_input_rich_block_footer(Inner_value@3);

        {input_rich_block_divider_input_rich_block, Inner_value@4} ->
            encode_input_rich_block_divider(Inner_value@4);

        {input_rich_block_mathematical_expression_input_rich_block, Inner_value@5} ->
            encode_input_rich_block_mathematical_expression(Inner_value@5);

        {input_rich_block_anchor_input_rich_block, Inner_value@6} ->
            encode_input_rich_block_anchor(Inner_value@6);

        {input_rich_block_list_input_rich_block, Inner_value@7} ->
            encode_input_rich_block_list(Inner_value@7);

        {input_rich_block_block_quotation_input_rich_block, Inner_value@8} ->
            encode_input_rich_block_block_quotation(Inner_value@8);

        {input_rich_block_expandable_block_quotation_input_rich_block, Inner_value@9} ->
            encode_input_rich_block_expandable_block_quotation(Inner_value@9);

        {input_rich_block_pull_quotation_input_rich_block, Inner_value@10} ->
            encode_input_rich_block_pull_quotation(Inner_value@10);

        {input_rich_block_collage_input_rich_block, Inner_value@11} ->
            encode_input_rich_block_collage(Inner_value@11);

        {input_rich_block_slideshow_input_rich_block, Inner_value@12} ->
            encode_input_rich_block_slideshow(Inner_value@12);

        {input_rich_block_table_input_rich_block, Inner_value@13} ->
            encode_input_rich_block_table(Inner_value@13);

        {input_rich_block_details_input_rich_block, Inner_value@14} ->
            encode_input_rich_block_details(Inner_value@14);

        {input_rich_block_map_input_rich_block, Inner_value@15} ->
            encode_input_rich_block_map(Inner_value@15);

        {input_rich_block_buttons_input_rich_block, Inner_value@16} ->
            encode_input_rich_block_buttons(Inner_value@16);

        {input_rich_block_animation_input_rich_block, Inner_value@17} ->
            encode_input_rich_block_animation(Inner_value@17);

        {input_rich_block_audio_input_rich_block, Inner_value@18} ->
            encode_input_rich_block_audio(Inner_value@18);

        {input_rich_block_document_input_rich_block, Inner_value@19} ->
            encode_input_rich_block_document(Inner_value@19);

        {input_rich_block_photo_input_rich_block, Inner_value@20} ->
            encode_input_rich_block_photo(Inner_value@20);

        {input_rich_block_video_input_rich_block, Inner_value@21} ->
            encode_input_rich_block_video(Inner_value@21);

        {input_rich_block_voice_note_input_rich_block, Inner_value@22} ->
            encode_input_rich_block_voice_note(Inner_value@22);

        {input_rich_block_thinking_input_rich_block, Inner_value@23} ->
            encode_input_rich_block_thinking(Inner_value@23)
    end.

-spec encode_input_rich_message(telega@model@types:input_rich_message()) -> gleam@json:json().
encode_input_rich_message(Input_rich_message) ->
    telega@internal@utils:json_object_filter_nulls([{~"blocks", gleam@json:nullable(erlang:element(2, Input_rich_message), fun(_capture) ->
        gleam@json:array(_capture, fun encode_input_rich_block/1)
    end)}, {~"html", gleam@json:nullable(erlang:element(3, Input_rich_message), fun gleam@json:string/1)}, {~"markdown", gleam@json:nullable(erlang:element(4, Input_rich_message), fun gleam@json:string/1)}, {~"media", gleam@json:nullable(erlang:element(5, Input_rich_message), fun(_capture) ->
        gleam@json:array(_capture, fun encode_input_rich_message_media/1)
    end)}, {~"is_rtl", gleam@json:nullable(erlang:element(6, Input_rich_message), fun gleam@json:bool/1)}, {~"skip_entity_detection", gleam@json:nullable(erlang:element(7, Input_rich_message), fun gleam@json:bool/1)}]).

-spec encode_input_rich_message_content(telega@model@types:input_rich_message_content()) -> gleam@json:json().
encode_input_rich_message_content(Input_rich_message_content) ->
    telega@internal@utils:json_object_filter_nulls([{~"rich_message", encode_input_rich_message(erlang:element(2, Input_rich_message_content))}]).

-spec encode_input_text_message_content(telega@model@types:input_text_message_content()) -> gleam@json:json().
encode_input_text_message_content(Input_text_message_content) ->
    telega@internal@utils:json_object_filter_nulls([{~"message_text", gleam@json:string(erlang:element(2, Input_text_message_content))}, {~"parse_mode", gleam@json:nullable(erlang:element(3, Input_text_message_content), fun gleam@json:string/1)}, {~"entities", gleam@json:nullable(erlang:element(4, Input_text_message_content), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"link_preview_options", gleam@json:nullable(erlang:element(5, Input_text_message_content), fun encode_link_preview_options/1)}]).

-spec encode_input_message_content(telega@model@types:input_message_content()) -> gleam@json:json().
encode_input_message_content(Value) ->
    case Value of
        {input_text_message_content_input_message_content, Inner_value} ->
            encode_input_text_message_content(Inner_value);

        {input_rich_message_content_input_message_content, Inner_value@1} ->
            encode_input_rich_message_content(Inner_value@1);

        {input_location_message_content_input_message_content, Inner_value@2} ->
            encode_input_location_message_content(Inner_value@2);

        {input_venue_message_content_input_message_content, Inner_value@3} ->
            encode_input_venue_message_content(Inner_value@3);

        {input_contact_message_content_input_message_content, Inner_value@4} ->
            encode_input_contact_message_content(Inner_value@4);

        {input_invoice_message_content_input_message_content, Inner_value@5} ->
            encode_input_invoice_message_content(Inner_value@5)
    end.

-spec encode_inline_query_result_article(telega@model@types:inline_query_result_article()) -> gleam@json:json().
encode_inline_query_result_article(Inline_query_result_article) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Inline_query_result_article))}, {~"id", gleam@json:string(erlang:element(3, Inline_query_result_article))}, {~"title", gleam@json:string(erlang:element(4, Inline_query_result_article))}, {~"input_message_content", encode_input_message_content(erlang:element(5, Inline_query_result_article))}, {~"reply_markup", gleam@json:nullable(erlang:element(6, Inline_query_result_article), fun encode_inline_keyboard_markup/1)}, {~"url", gleam@json:nullable(erlang:element(7, Inline_query_result_article), fun gleam@json:string/1)}, {~"description", gleam@json:nullable(erlang:element(8, Inline_query_result_article), fun gleam@json:string/1)}, {~"thumbnail_url", gleam@json:nullable(erlang:element(9, Inline_query_result_article), fun gleam@json:string/1)}, {~"thumbnail_width", gleam@json:nullable(erlang:element(10, Inline_query_result_article), fun gleam@json:int/1)}, {~"thumbnail_height", gleam@json:nullable(erlang:element(11, Inline_query_result_article), fun gleam@json:int/1)}]).

-spec encode_inline_query_result_audio(telega@model@types:inline_query_result_audio()) -> gleam@json:json().
encode_inline_query_result_audio(Inline_query_result_audio) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Inline_query_result_audio))}, {~"id", gleam@json:string(erlang:element(3, Inline_query_result_audio))}, {~"audio_url", gleam@json:string(erlang:element(4, Inline_query_result_audio))}, {~"title", gleam@json:string(erlang:element(5, Inline_query_result_audio))}, {~"caption", gleam@json:nullable(erlang:element(6, Inline_query_result_audio), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(7, Inline_query_result_audio), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(8, Inline_query_result_audio), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"performer", gleam@json:nullable(erlang:element(9, Inline_query_result_audio), fun gleam@json:string/1)}, {~"audio_duration", gleam@json:nullable(erlang:element(10, Inline_query_result_audio), fun gleam@json:int/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(11, Inline_query_result_audio), fun encode_inline_keyboard_markup/1)}, {~"input_message_content", gleam@json:nullable(erlang:element(12, Inline_query_result_audio), fun encode_input_message_content/1)}]).

-spec encode_inline_query_result_cached_audio(telega@model@types:inline_query_result_cached_audio()) -> gleam@json:json().
encode_inline_query_result_cached_audio(Inline_query_result_cached_audio) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Inline_query_result_cached_audio))}, {~"id", gleam@json:string(erlang:element(3, Inline_query_result_cached_audio))}, {~"audio_file_id", gleam@json:string(erlang:element(4, Inline_query_result_cached_audio))}, {~"caption", gleam@json:nullable(erlang:element(5, Inline_query_result_cached_audio), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(6, Inline_query_result_cached_audio), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(7, Inline_query_result_cached_audio), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"reply_markup", gleam@json:nullable(erlang:element(8, Inline_query_result_cached_audio), fun encode_inline_keyboard_markup/1)}, {~"input_message_content", gleam@json:nullable(erlang:element(9, Inline_query_result_cached_audio), fun encode_input_message_content/1)}]).

-spec encode_inline_query_result_cached_document(telega@model@types:inline_query_result_cached_document()) -> gleam@json:json().
encode_inline_query_result_cached_document(Inline_query_result_cached_document) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Inline_query_result_cached_document))}, {~"id", gleam@json:string(erlang:element(3, Inline_query_result_cached_document))}, {~"title", gleam@json:string(erlang:element(4, Inline_query_result_cached_document))}, {~"document_file_id", gleam@json:string(erlang:element(5, Inline_query_result_cached_document))}, {~"description", gleam@json:nullable(erlang:element(6, Inline_query_result_cached_document), fun gleam@json:string/1)}, {~"caption", gleam@json:nullable(erlang:element(7, Inline_query_result_cached_document), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(8, Inline_query_result_cached_document), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(9, Inline_query_result_cached_document), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"reply_markup", gleam@json:nullable(erlang:element(10, Inline_query_result_cached_document), fun encode_inline_keyboard_markup/1)}, {~"input_message_content", gleam@json:nullable(erlang:element(11, Inline_query_result_cached_document), fun encode_input_message_content/1)}]).

-spec encode_inline_query_result_cached_gif(telega@model@types:inline_query_result_cached_gif()) -> gleam@json:json().
encode_inline_query_result_cached_gif(Inline_query_result_cached_gif) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Inline_query_result_cached_gif))}, {~"id", gleam@json:string(erlang:element(3, Inline_query_result_cached_gif))}, {~"gif_file_id", gleam@json:string(erlang:element(4, Inline_query_result_cached_gif))}, {~"title", gleam@json:nullable(erlang:element(5, Inline_query_result_cached_gif), fun gleam@json:string/1)}, {~"caption", gleam@json:nullable(erlang:element(6, Inline_query_result_cached_gif), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(7, Inline_query_result_cached_gif), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(8, Inline_query_result_cached_gif), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"show_caption_above_media", gleam@json:nullable(erlang:element(9, Inline_query_result_cached_gif), fun gleam@json:bool/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(10, Inline_query_result_cached_gif), fun encode_inline_keyboard_markup/1)}, {~"input_message_content", gleam@json:nullable(erlang:element(11, Inline_query_result_cached_gif), fun encode_input_message_content/1)}]).

-spec encode_inline_query_result_cached_mpeg4_gif(telega@model@types:inline_query_result_cached_mpeg4_gif()) -> gleam@json:json().
encode_inline_query_result_cached_mpeg4_gif(Inline_query_result_cached_mpeg4_gif) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Inline_query_result_cached_mpeg4_gif))}, {~"id", gleam@json:string(erlang:element(3, Inline_query_result_cached_mpeg4_gif))}, {~"mpeg4_file_id", gleam@json:string(erlang:element(4, Inline_query_result_cached_mpeg4_gif))}, {~"title", gleam@json:nullable(erlang:element(5, Inline_query_result_cached_mpeg4_gif), fun gleam@json:string/1)}, {~"caption", gleam@json:nullable(erlang:element(6, Inline_query_result_cached_mpeg4_gif), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(7, Inline_query_result_cached_mpeg4_gif), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(8, Inline_query_result_cached_mpeg4_gif), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"show_caption_above_media", gleam@json:nullable(erlang:element(9, Inline_query_result_cached_mpeg4_gif), fun gleam@json:bool/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(10, Inline_query_result_cached_mpeg4_gif), fun encode_inline_keyboard_markup/1)}, {~"input_message_content", gleam@json:nullable(erlang:element(11, Inline_query_result_cached_mpeg4_gif), fun encode_input_message_content/1)}]).

-spec encode_inline_query_result_cached_photo(telega@model@types:inline_query_result_cached_photo()) -> gleam@json:json().
encode_inline_query_result_cached_photo(Inline_query_result_cached_photo) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Inline_query_result_cached_photo))}, {~"id", gleam@json:string(erlang:element(3, Inline_query_result_cached_photo))}, {~"photo_file_id", gleam@json:string(erlang:element(4, Inline_query_result_cached_photo))}, {~"title", gleam@json:nullable(erlang:element(5, Inline_query_result_cached_photo), fun gleam@json:string/1)}, {~"description", gleam@json:nullable(erlang:element(6, Inline_query_result_cached_photo), fun gleam@json:string/1)}, {~"caption", gleam@json:nullable(erlang:element(7, Inline_query_result_cached_photo), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(8, Inline_query_result_cached_photo), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(9, Inline_query_result_cached_photo), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"show_caption_above_media", gleam@json:nullable(erlang:element(10, Inline_query_result_cached_photo), fun gleam@json:bool/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(11, Inline_query_result_cached_photo), fun encode_inline_keyboard_markup/1)}, {~"input_message_content", gleam@json:nullable(erlang:element(12, Inline_query_result_cached_photo), fun encode_input_message_content/1)}]).

-spec encode_inline_query_result_cached_sticker(telega@model@types:inline_query_result_cached_sticker()) -> gleam@json:json().
encode_inline_query_result_cached_sticker(Inline_query_result_cached_sticker) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Inline_query_result_cached_sticker))}, {~"id", gleam@json:string(erlang:element(3, Inline_query_result_cached_sticker))}, {~"sticker_file_id", gleam@json:string(erlang:element(4, Inline_query_result_cached_sticker))}, {~"reply_markup", gleam@json:nullable(erlang:element(5, Inline_query_result_cached_sticker), fun encode_inline_keyboard_markup/1)}, {~"input_message_content", gleam@json:nullable(erlang:element(6, Inline_query_result_cached_sticker), fun encode_input_message_content/1)}]).

-spec encode_inline_query_result_cached_video(telega@model@types:inline_query_result_cached_video()) -> gleam@json:json().
encode_inline_query_result_cached_video(Inline_query_result_cached_video) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Inline_query_result_cached_video))}, {~"id", gleam@json:string(erlang:element(3, Inline_query_result_cached_video))}, {~"video_file_id", gleam@json:string(erlang:element(4, Inline_query_result_cached_video))}, {~"title", gleam@json:string(erlang:element(5, Inline_query_result_cached_video))}, {~"description", gleam@json:nullable(erlang:element(6, Inline_query_result_cached_video), fun gleam@json:string/1)}, {~"caption", gleam@json:nullable(erlang:element(7, Inline_query_result_cached_video), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(8, Inline_query_result_cached_video), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(9, Inline_query_result_cached_video), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"show_caption_above_media", gleam@json:nullable(erlang:element(10, Inline_query_result_cached_video), fun gleam@json:bool/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(11, Inline_query_result_cached_video), fun encode_inline_keyboard_markup/1)}, {~"input_message_content", gleam@json:nullable(erlang:element(12, Inline_query_result_cached_video), fun encode_input_message_content/1)}]).

-spec encode_inline_query_result_cached_voice(telega@model@types:inline_query_result_cached_voice()) -> gleam@json:json().
encode_inline_query_result_cached_voice(Inline_query_result_cached_voice) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Inline_query_result_cached_voice))}, {~"id", gleam@json:string(erlang:element(3, Inline_query_result_cached_voice))}, {~"voice_file_id", gleam@json:string(erlang:element(4, Inline_query_result_cached_voice))}, {~"title", gleam@json:string(erlang:element(5, Inline_query_result_cached_voice))}, {~"caption", gleam@json:nullable(erlang:element(6, Inline_query_result_cached_voice), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(7, Inline_query_result_cached_voice), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(8, Inline_query_result_cached_voice), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"reply_markup", gleam@json:nullable(erlang:element(9, Inline_query_result_cached_voice), fun encode_inline_keyboard_markup/1)}, {~"input_message_content", gleam@json:nullable(erlang:element(10, Inline_query_result_cached_voice), fun encode_input_message_content/1)}]).

-spec encode_inline_query_result_contact(telega@model@types:inline_query_result_contact()) -> gleam@json:json().
encode_inline_query_result_contact(Inline_query_result_contact) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Inline_query_result_contact))}, {~"id", gleam@json:string(erlang:element(3, Inline_query_result_contact))}, {~"phone_number", gleam@json:string(erlang:element(4, Inline_query_result_contact))}, {~"first_name", gleam@json:string(erlang:element(5, Inline_query_result_contact))}, {~"last_name", gleam@json:nullable(erlang:element(6, Inline_query_result_contact), fun gleam@json:string/1)}, {~"vcard", gleam@json:nullable(erlang:element(7, Inline_query_result_contact), fun gleam@json:string/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(8, Inline_query_result_contact), fun encode_inline_keyboard_markup/1)}, {~"input_message_content", gleam@json:nullable(erlang:element(9, Inline_query_result_contact), fun encode_input_message_content/1)}, {~"thumbnail_url", gleam@json:nullable(erlang:element(10, Inline_query_result_contact), fun gleam@json:string/1)}, {~"thumbnail_width", gleam@json:nullable(erlang:element(11, Inline_query_result_contact), fun gleam@json:int/1)}, {~"thumbnail_height", gleam@json:nullable(erlang:element(12, Inline_query_result_contact), fun gleam@json:int/1)}]).

-spec encode_inline_query_result_document(telega@model@types:inline_query_result_document()) -> gleam@json:json().
encode_inline_query_result_document(Inline_query_result_document) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Inline_query_result_document))}, {~"id", gleam@json:string(erlang:element(3, Inline_query_result_document))}, {~"title", gleam@json:string(erlang:element(4, Inline_query_result_document))}, {~"caption", gleam@json:nullable(erlang:element(5, Inline_query_result_document), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(6, Inline_query_result_document), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(7, Inline_query_result_document), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"document_url", gleam@json:string(erlang:element(8, Inline_query_result_document))}, {~"mime_type", gleam@json:string(erlang:element(9, Inline_query_result_document))}, {~"description", gleam@json:nullable(erlang:element(10, Inline_query_result_document), fun gleam@json:string/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(11, Inline_query_result_document), fun encode_inline_keyboard_markup/1)}, {~"input_message_content", gleam@json:nullable(erlang:element(12, Inline_query_result_document), fun encode_input_message_content/1)}, {~"thumbnail_url", gleam@json:nullable(erlang:element(13, Inline_query_result_document), fun gleam@json:string/1)}, {~"thumbnail_width", gleam@json:nullable(erlang:element(14, Inline_query_result_document), fun gleam@json:int/1)}, {~"thumbnail_height", gleam@json:nullable(erlang:element(15, Inline_query_result_document), fun gleam@json:int/1)}]).

-spec encode_inline_query_result_game(telega@model@types:inline_query_result_game()) -> gleam@json:json().
encode_inline_query_result_game(Inline_query_result_game) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Inline_query_result_game))}, {~"id", gleam@json:string(erlang:element(3, Inline_query_result_game))}, {~"game_short_name", gleam@json:string(erlang:element(4, Inline_query_result_game))}, {~"reply_markup", gleam@json:nullable(erlang:element(5, Inline_query_result_game), fun encode_inline_keyboard_markup/1)}]).

-spec encode_inline_query_result_gif(telega@model@types:inline_query_result_gif()) -> gleam@json:json().
encode_inline_query_result_gif(Inline_query_result_gif) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Inline_query_result_gif))}, {~"id", gleam@json:string(erlang:element(3, Inline_query_result_gif))}, {~"gif_url", gleam@json:string(erlang:element(4, Inline_query_result_gif))}, {~"gif_width", gleam@json:nullable(erlang:element(5, Inline_query_result_gif), fun gleam@json:int/1)}, {~"gif_height", gleam@json:nullable(erlang:element(6, Inline_query_result_gif), fun gleam@json:int/1)}, {~"gif_duration", gleam@json:nullable(erlang:element(7, Inline_query_result_gif), fun gleam@json:int/1)}, {~"thumbnail_url", gleam@json:string(erlang:element(8, Inline_query_result_gif))}, {~"thumbnail_mime_type", gleam@json:nullable(erlang:element(9, Inline_query_result_gif), fun gleam@json:string/1)}, {~"title", gleam@json:nullable(erlang:element(10, Inline_query_result_gif), fun gleam@json:string/1)}, {~"caption", gleam@json:nullable(erlang:element(11, Inline_query_result_gif), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(12, Inline_query_result_gif), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(13, Inline_query_result_gif), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"show_caption_above_media", gleam@json:nullable(erlang:element(14, Inline_query_result_gif), fun gleam@json:bool/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(15, Inline_query_result_gif), fun encode_inline_keyboard_markup/1)}, {~"input_message_content", gleam@json:nullable(erlang:element(16, Inline_query_result_gif), fun encode_input_message_content/1)}]).

-spec encode_inline_query_result_location(telega@model@types:inline_query_result_location()) -> gleam@json:json().
encode_inline_query_result_location(Inline_query_result_location) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Inline_query_result_location))}, {~"id", gleam@json:string(erlang:element(3, Inline_query_result_location))}, {~"latitude", gleam@json:float(erlang:element(4, Inline_query_result_location))}, {~"longitude", gleam@json:float(erlang:element(5, Inline_query_result_location))}, {~"title", gleam@json:string(erlang:element(6, Inline_query_result_location))}, {~"horizontal_accuracy", gleam@json:nullable(erlang:element(7, Inline_query_result_location), fun gleam@json:float/1)}, {~"live_period", gleam@json:nullable(erlang:element(8, Inline_query_result_location), fun gleam@json:int/1)}, {~"heading", gleam@json:nullable(erlang:element(9, Inline_query_result_location), fun gleam@json:int/1)}, {~"proximity_alert_radius", gleam@json:nullable(erlang:element(10, Inline_query_result_location), fun gleam@json:int/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(11, Inline_query_result_location), fun encode_inline_keyboard_markup/1)}, {~"input_message_content", gleam@json:nullable(erlang:element(12, Inline_query_result_location), fun encode_input_message_content/1)}, {~"thumbnail_url", gleam@json:nullable(erlang:element(13, Inline_query_result_location), fun gleam@json:string/1)}, {~"thumbnail_width", gleam@json:nullable(erlang:element(14, Inline_query_result_location), fun gleam@json:int/1)}, {~"thumbnail_height", gleam@json:nullable(erlang:element(15, Inline_query_result_location), fun gleam@json:int/1)}]).

-spec encode_inline_query_result_mpeg4_gif(telega@model@types:inline_query_result_mpeg4_gif()) -> gleam@json:json().
encode_inline_query_result_mpeg4_gif(Inline_query_result_mpeg4_gif) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Inline_query_result_mpeg4_gif))}, {~"id", gleam@json:string(erlang:element(3, Inline_query_result_mpeg4_gif))}, {~"mpeg4_url", gleam@json:string(erlang:element(4, Inline_query_result_mpeg4_gif))}, {~"mpeg4_width", gleam@json:nullable(erlang:element(5, Inline_query_result_mpeg4_gif), fun gleam@json:int/1)}, {~"mpeg4_height", gleam@json:nullable(erlang:element(6, Inline_query_result_mpeg4_gif), fun gleam@json:int/1)}, {~"mpeg4_duration", gleam@json:nullable(erlang:element(7, Inline_query_result_mpeg4_gif), fun gleam@json:int/1)}, {~"thumbnail_url", gleam@json:string(erlang:element(8, Inline_query_result_mpeg4_gif))}, {~"thumbnail_mime_type", gleam@json:nullable(erlang:element(9, Inline_query_result_mpeg4_gif), fun gleam@json:string/1)}, {~"title", gleam@json:nullable(erlang:element(10, Inline_query_result_mpeg4_gif), fun gleam@json:string/1)}, {~"caption", gleam@json:nullable(erlang:element(11, Inline_query_result_mpeg4_gif), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(12, Inline_query_result_mpeg4_gif), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(13, Inline_query_result_mpeg4_gif), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"show_caption_above_media", gleam@json:nullable(erlang:element(14, Inline_query_result_mpeg4_gif), fun gleam@json:bool/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(15, Inline_query_result_mpeg4_gif), fun encode_inline_keyboard_markup/1)}, {~"input_message_content", gleam@json:nullable(erlang:element(16, Inline_query_result_mpeg4_gif), fun encode_input_message_content/1)}]).

-spec encode_inline_query_result_photo(telega@model@types:inline_query_result_photo()) -> gleam@json:json().
encode_inline_query_result_photo(Inline_query_result_photo) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Inline_query_result_photo))}, {~"id", gleam@json:string(erlang:element(3, Inline_query_result_photo))}, {~"photo_url", gleam@json:string(erlang:element(4, Inline_query_result_photo))}, {~"thumbnail_url", gleam@json:string(erlang:element(5, Inline_query_result_photo))}, {~"photo_width", gleam@json:nullable(erlang:element(6, Inline_query_result_photo), fun gleam@json:int/1)}, {~"photo_height", gleam@json:nullable(erlang:element(7, Inline_query_result_photo), fun gleam@json:int/1)}, {~"title", gleam@json:nullable(erlang:element(8, Inline_query_result_photo), fun gleam@json:string/1)}, {~"description", gleam@json:nullable(erlang:element(9, Inline_query_result_photo), fun gleam@json:string/1)}, {~"caption", gleam@json:nullable(erlang:element(10, Inline_query_result_photo), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(11, Inline_query_result_photo), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(12, Inline_query_result_photo), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"show_caption_above_media", gleam@json:nullable(erlang:element(13, Inline_query_result_photo), fun gleam@json:bool/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(14, Inline_query_result_photo), fun encode_inline_keyboard_markup/1)}, {~"input_message_content", gleam@json:nullable(erlang:element(15, Inline_query_result_photo), fun encode_input_message_content/1)}]).

-spec encode_inline_query_result_venue(telega@model@types:inline_query_result_venue()) -> gleam@json:json().
encode_inline_query_result_venue(Inline_query_result_venue) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Inline_query_result_venue))}, {~"id", gleam@json:string(erlang:element(3, Inline_query_result_venue))}, {~"latitude", gleam@json:float(erlang:element(4, Inline_query_result_venue))}, {~"longitude", gleam@json:float(erlang:element(5, Inline_query_result_venue))}, {~"title", gleam@json:string(erlang:element(6, Inline_query_result_venue))}, {~"address", gleam@json:string(erlang:element(7, Inline_query_result_venue))}, {~"foursquare_id", gleam@json:nullable(erlang:element(8, Inline_query_result_venue), fun gleam@json:string/1)}, {~"foursquare_type", gleam@json:nullable(erlang:element(9, Inline_query_result_venue), fun gleam@json:string/1)}, {~"google_place_id", gleam@json:nullable(erlang:element(10, Inline_query_result_venue), fun gleam@json:string/1)}, {~"google_place_type", gleam@json:nullable(erlang:element(11, Inline_query_result_venue), fun gleam@json:string/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(12, Inline_query_result_venue), fun encode_inline_keyboard_markup/1)}, {~"input_message_content", gleam@json:nullable(erlang:element(13, Inline_query_result_venue), fun encode_input_message_content/1)}, {~"thumbnail_url", gleam@json:nullable(erlang:element(14, Inline_query_result_venue), fun gleam@json:string/1)}, {~"thumbnail_width", gleam@json:nullable(erlang:element(15, Inline_query_result_venue), fun gleam@json:int/1)}, {~"thumbnail_height", gleam@json:nullable(erlang:element(16, Inline_query_result_venue), fun gleam@json:int/1)}]).

-spec encode_inline_query_result_video(telega@model@types:inline_query_result_video()) -> gleam@json:json().
encode_inline_query_result_video(Inline_query_result_video) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Inline_query_result_video))}, {~"id", gleam@json:string(erlang:element(3, Inline_query_result_video))}, {~"video_url", gleam@json:string(erlang:element(4, Inline_query_result_video))}, {~"mime_type", gleam@json:string(erlang:element(5, Inline_query_result_video))}, {~"thumbnail_url", gleam@json:string(erlang:element(6, Inline_query_result_video))}, {~"title", gleam@json:string(erlang:element(7, Inline_query_result_video))}, {~"caption", gleam@json:nullable(erlang:element(8, Inline_query_result_video), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(9, Inline_query_result_video), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(10, Inline_query_result_video), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"show_caption_above_media", gleam@json:nullable(erlang:element(11, Inline_query_result_video), fun gleam@json:bool/1)}, {~"video_width", gleam@json:nullable(erlang:element(12, Inline_query_result_video), fun gleam@json:int/1)}, {~"video_height", gleam@json:nullable(erlang:element(13, Inline_query_result_video), fun gleam@json:int/1)}, {~"video_duration", gleam@json:nullable(erlang:element(14, Inline_query_result_video), fun gleam@json:int/1)}, {~"description", gleam@json:nullable(erlang:element(15, Inline_query_result_video), fun gleam@json:string/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(16, Inline_query_result_video), fun encode_inline_keyboard_markup/1)}, {~"input_message_content", gleam@json:nullable(erlang:element(17, Inline_query_result_video), fun encode_input_message_content/1)}]).

-spec encode_inline_query_result_voice(telega@model@types:inline_query_result_voice()) -> gleam@json:json().
encode_inline_query_result_voice(Inline_query_result_voice) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Inline_query_result_voice))}, {~"id", gleam@json:string(erlang:element(3, Inline_query_result_voice))}, {~"voice_url", gleam@json:string(erlang:element(4, Inline_query_result_voice))}, {~"title", gleam@json:string(erlang:element(5, Inline_query_result_voice))}, {~"caption", gleam@json:nullable(erlang:element(6, Inline_query_result_voice), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(7, Inline_query_result_voice), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(8, Inline_query_result_voice), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"voice_duration", gleam@json:nullable(erlang:element(9, Inline_query_result_voice), fun gleam@json:int/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(10, Inline_query_result_voice), fun encode_inline_keyboard_markup/1)}, {~"input_message_content", gleam@json:nullable(erlang:element(11, Inline_query_result_voice), fun encode_input_message_content/1)}]).

-spec encode_inline_query_results_button(telega@model@types:inline_query_results_button()) -> gleam@json:json().
encode_inline_query_results_button(Inline_query_results_button) ->
    telega@internal@utils:json_object_filter_nulls([{~"text", gleam@json:string(erlang:element(2, Inline_query_results_button))}, {~"web_app", gleam@json:nullable(erlang:element(3, Inline_query_results_button), fun encode_web_app_info/1)}, {~"start_parameter", gleam@json:nullable(erlang:element(4, Inline_query_results_button), fun gleam@json:string/1)}]).

-spec encode_input_checklist_task(telega@model@types:input_checklist_task()) -> gleam@json:json().
encode_input_checklist_task(Input_checklist_task) ->
    telega@internal@utils:json_object_filter_nulls([{~"id", gleam@json:int(erlang:element(2, Input_checklist_task))}, {~"text", gleam@json:string(erlang:element(3, Input_checklist_task))}, {~"parse_mode", gleam@json:nullable(erlang:element(4, Input_checklist_task), fun gleam@json:string/1)}, {~"text_entities", gleam@json:nullable(erlang:element(5, Input_checklist_task), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}]).

-spec encode_input_checklist(telega@model@types:input_checklist()) -> gleam@json:json().
encode_input_checklist(Input_checklist) ->
    telega@internal@utils:json_object_filter_nulls([{~"title", gleam@json:string(erlang:element(2, Input_checklist))}, {~"parse_mode", gleam@json:nullable(erlang:element(3, Input_checklist), fun gleam@json:string/1)}, {~"title_entities", gleam@json:nullable(erlang:element(4, Input_checklist), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"tasks", fun(_capture) ->
        gleam@json:array(_capture, fun encode_input_checklist_task/1)
    end(erlang:element(5, Input_checklist))}, {~"others_can_add_tasks", gleam@json:nullable(erlang:element(6, Input_checklist), fun gleam@json:bool/1)}, {~"others_can_mark_tasks_as_done", gleam@json:nullable(erlang:element(7, Input_checklist), fun gleam@json:bool/1)}]).

-spec encode_input_media_link(telega@model@types:input_media_link()) -> gleam@json:json().
encode_input_media_link(Input_media_link) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_media_link))}, {~"url", gleam@json:string(erlang:element(3, Input_media_link))}]).

-spec encode_input_media_live_photo(telega@model@types:input_media_live_photo()) -> gleam@json:json().
encode_input_media_live_photo(Input_media_live_photo) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_media_live_photo))}, {~"media", gleam@json:string(erlang:element(3, Input_media_live_photo))}, {~"photo", gleam@json:string(erlang:element(4, Input_media_live_photo))}, {~"caption", gleam@json:nullable(erlang:element(5, Input_media_live_photo), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(6, Input_media_live_photo), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(7, Input_media_live_photo), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"show_caption_above_media", gleam@json:nullable(erlang:element(8, Input_media_live_photo), fun gleam@json:bool/1)}, {~"has_spoiler", gleam@json:nullable(erlang:element(9, Input_media_live_photo), fun gleam@json:bool/1)}]).

-spec encode_input_media_location(telega@model@types:input_media_location()) -> gleam@json:json().
encode_input_media_location(Input_media_location) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_media_location))}, {~"latitude", gleam@json:float(erlang:element(3, Input_media_location))}, {~"longitude", gleam@json:float(erlang:element(4, Input_media_location))}, {~"horizontal_accuracy", gleam@json:nullable(erlang:element(5, Input_media_location), fun gleam@json:float/1)}]).

-spec encode_input_media_sticker(telega@model@types:input_media_sticker()) -> gleam@json:json().
encode_input_media_sticker(Input_media_sticker) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_media_sticker))}, {~"media", gleam@json:string(erlang:element(3, Input_media_sticker))}, {~"emoji", gleam@json:nullable(erlang:element(4, Input_media_sticker), fun gleam@json:string/1)}]).

-spec encode_input_media_venue(telega@model@types:input_media_venue()) -> gleam@json:json().
encode_input_media_venue(Input_media_venue) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_media_venue))}, {~"latitude", gleam@json:float(erlang:element(3, Input_media_venue))}, {~"longitude", gleam@json:float(erlang:element(4, Input_media_venue))}, {~"title", gleam@json:string(erlang:element(5, Input_media_venue))}, {~"address", gleam@json:string(erlang:element(6, Input_media_venue))}, {~"foursquare_id", gleam@json:nullable(erlang:element(7, Input_media_venue), fun gleam@json:string/1)}, {~"foursquare_type", gleam@json:nullable(erlang:element(8, Input_media_venue), fun gleam@json:string/1)}, {~"google_place_id", gleam@json:nullable(erlang:element(9, Input_media_venue), fun gleam@json:string/1)}, {~"google_place_type", gleam@json:nullable(erlang:element(10, Input_media_venue), fun gleam@json:string/1)}]).

-spec encode_input_paid_media_live_photo(telega@model@types:input_paid_media_live_photo()) -> gleam@json:json().
encode_input_paid_media_live_photo(Input_paid_media_live_photo) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_paid_media_live_photo))}, {~"media", gleam@json:string(erlang:element(3, Input_paid_media_live_photo))}, {~"photo", gleam@json:string(erlang:element(4, Input_paid_media_live_photo))}]).

-spec encode_input_paid_media_photo(telega@model@types:input_paid_media_photo()) -> gleam@json:json().
encode_input_paid_media_photo(Input_paid_media_photo) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_paid_media_photo))}, {~"media", gleam@json:string(erlang:element(3, Input_paid_media_photo))}]).

-spec encode_input_paid_media_video(telega@model@types:input_paid_media_video()) -> gleam@json:json().
encode_input_paid_media_video(Input_paid_media_video) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_paid_media_video))}, {~"media", gleam@json:string(erlang:element(3, Input_paid_media_video))}, {~"thumbnail", gleam@json:nullable(erlang:element(4, Input_paid_media_video), fun gleam@json:string/1)}, {~"cover", gleam@json:nullable(erlang:element(5, Input_paid_media_video), fun gleam@json:string/1)}, {~"start_timestamp", gleam@json:nullable(erlang:element(6, Input_paid_media_video), fun gleam@json:int/1)}, {~"width", gleam@json:nullable(erlang:element(7, Input_paid_media_video), fun gleam@json:int/1)}, {~"height", gleam@json:nullable(erlang:element(8, Input_paid_media_video), fun gleam@json:int/1)}, {~"duration", gleam@json:nullable(erlang:element(9, Input_paid_media_video), fun gleam@json:int/1)}, {~"supports_streaming", gleam@json:nullable(erlang:element(10, Input_paid_media_video), fun gleam@json:bool/1)}]).

-spec encode_input_poll_option_media(telega@model@types:input_poll_option_media()) -> gleam@json:json().
encode_input_poll_option_media(Value) ->
    case Value of
        {input_media_animation_input_poll_option_media, Inner_value} ->
            encode_input_media_animation(Inner_value);

        {input_media_link_input_poll_option_media, Inner_value@1} ->
            encode_input_media_link(Inner_value@1);

        {input_media_live_photo_input_poll_option_media, Inner_value@2} ->
            encode_input_media_live_photo(Inner_value@2);

        {input_media_location_input_poll_option_media, Inner_value@3} ->
            encode_input_media_location(Inner_value@3);

        {input_media_photo_input_poll_option_media, Inner_value@4} ->
            encode_input_media_photo(Inner_value@4);

        {input_media_sticker_input_poll_option_media, Inner_value@5} ->
            encode_input_media_sticker(Inner_value@5);

        {input_media_venue_input_poll_option_media, Inner_value@6} ->
            encode_input_media_venue(Inner_value@6);

        {input_media_video_input_poll_option_media, Inner_value@7} ->
            encode_input_media_video(Inner_value@7)
    end.

-spec encode_input_poll_option(telega@model@types:input_poll_option()) -> gleam@json:json().
encode_input_poll_option(Input_poll_option) ->
    telega@internal@utils:json_object_filter_nulls([{~"text", gleam@json:string(erlang:element(2, Input_poll_option))}, {~"text_parse_mode", gleam@json:nullable(erlang:element(3, Input_poll_option), fun gleam@json:string/1)}, {~"text_entities", gleam@json:nullable(erlang:element(4, Input_poll_option), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"media", gleam@json:nullable(erlang:element(5, Input_poll_option), fun encode_input_poll_option_media/1)}]).

-spec encode_input_profile_photo_animated(telega@model@types:input_profile_photo_animated()) -> gleam@json:json().
encode_input_profile_photo_animated(Input_profile_photo_animated) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_profile_photo_animated))}, {~"animation", gleam@json:string(erlang:element(3, Input_profile_photo_animated))}, {~"main_frame_timestamp", gleam@json:nullable(erlang:element(4, Input_profile_photo_animated), fun gleam@json:float/1)}]).

-spec encode_input_profile_photo_static(telega@model@types:input_profile_photo_static()) -> gleam@json:json().
encode_input_profile_photo_static(Input_profile_photo_static) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_profile_photo_static))}, {~"photo", gleam@json:string(erlang:element(3, Input_profile_photo_static))}]).

-spec encode_input_sticker(telega@model@types:input_sticker()) -> gleam@json:json().
encode_input_sticker(Input_sticker) ->
    telega@internal@utils:json_object_filter_nulls([{~"sticker", gleam@json:string(erlang:element(2, Input_sticker))}, {~"format", gleam@json:string(erlang:element(3, Input_sticker))}, {~"emoji_list", fun(_capture) ->
        gleam@json:array(_capture, fun gleam@json:string/1)
    end(erlang:element(4, Input_sticker))}, {~"mask_position", gleam@json:nullable(erlang:element(5, Input_sticker), fun encode_mask_position/1)}, {~"keywords", gleam@json:nullable(erlang:element(6, Input_sticker), fun(_capture) ->
        gleam@json:array(_capture, fun gleam@json:string/1)
    end)}]).

-spec encode_input_story_content_photo(telega@model@types:input_story_content_photo()) -> gleam@json:json().
encode_input_story_content_photo(Input_story_content_photo) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_story_content_photo))}, {~"photo", gleam@json:string(erlang:element(3, Input_story_content_photo))}]).

-spec encode_input_story_content_video(telega@model@types:input_story_content_video()) -> gleam@json:json().
encode_input_story_content_video(Input_story_content_video) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Input_story_content_video))}, {~"video", gleam@json:string(erlang:element(3, Input_story_content_video))}, {~"duration", gleam@json:nullable(erlang:element(4, Input_story_content_video), fun gleam@json:float/1)}, {~"cover_frame_timestamp", gleam@json:nullable(erlang:element(5, Input_story_content_video), fun gleam@json:float/1)}, {~"is_animation", gleam@json:nullable(erlang:element(6, Input_story_content_video), fun gleam@json:bool/1)}]).

-spec encode_keyboard_button_poll_type(telega@model@types:keyboard_button_poll_type()) -> gleam@json:json().
encode_keyboard_button_poll_type(Keyboard_button_poll_type) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:nullable(erlang:element(2, Keyboard_button_poll_type), fun gleam@json:string/1)}]).

-spec encode_keyboard_button_request_managed_bot(telega@model@types:keyboard_button_request_managed_bot()) -> gleam@json:json().
encode_keyboard_button_request_managed_bot(Keyboard_button_request_managed_bot) ->
    telega@internal@utils:json_object_filter_nulls([{~"request_id", gleam@json:int(erlang:element(2, Keyboard_button_request_managed_bot))}, {~"suggested_name", gleam@json:nullable(erlang:element(3, Keyboard_button_request_managed_bot), fun gleam@json:string/1)}, {~"suggested_username", gleam@json:nullable(erlang:element(4, Keyboard_button_request_managed_bot), fun gleam@json:string/1)}]).

-spec encode_keyboard_button_request_chat(telega@model@types:keyboard_button_request_chat()) -> gleam@json:json().
encode_keyboard_button_request_chat(Keyboard_button_request_chat) ->
    telega@internal@utils:json_object_filter_nulls([{~"request_id", gleam@json:int(erlang:element(2, Keyboard_button_request_chat))}, {~"chat_is_channel", gleam@json:bool(erlang:element(3, Keyboard_button_request_chat))}, {~"chat_is_forum", gleam@json:nullable(erlang:element(4, Keyboard_button_request_chat), fun gleam@json:bool/1)}, {~"chat_has_username", gleam@json:nullable(erlang:element(5, Keyboard_button_request_chat), fun gleam@json:bool/1)}, {~"chat_is_created", gleam@json:nullable(erlang:element(6, Keyboard_button_request_chat), fun gleam@json:bool/1)}, {~"user_administrator_rights", gleam@json:nullable(erlang:element(7, Keyboard_button_request_chat), fun encode_chat_administrator_rights/1)}, {~"bot_administrator_rights", gleam@json:nullable(erlang:element(8, Keyboard_button_request_chat), fun encode_chat_administrator_rights/1)}, {~"bot_is_member", gleam@json:nullable(erlang:element(9, Keyboard_button_request_chat), fun gleam@json:bool/1)}, {~"request_title", gleam@json:nullable(erlang:element(10, Keyboard_button_request_chat), fun gleam@json:bool/1)}, {~"request_username", gleam@json:nullable(erlang:element(11, Keyboard_button_request_chat), fun gleam@json:bool/1)}, {~"request_photo", gleam@json:nullable(erlang:element(12, Keyboard_button_request_chat), fun gleam@json:bool/1)}]).

-spec encode_keyboard_button_request_users(telega@model@types:keyboard_button_request_users()) -> gleam@json:json().
encode_keyboard_button_request_users(Keyboard_button_request_users) ->
    telega@internal@utils:json_object_filter_nulls([{~"request_id", gleam@json:int(erlang:element(2, Keyboard_button_request_users))}, {~"user_is_bot", gleam@json:nullable(erlang:element(3, Keyboard_button_request_users), fun gleam@json:bool/1)}, {~"user_is_premium", gleam@json:nullable(erlang:element(4, Keyboard_button_request_users), fun gleam@json:bool/1)}, {~"max_quantity", gleam@json:nullable(erlang:element(5, Keyboard_button_request_users), fun gleam@json:int/1)}, {~"request_name", gleam@json:nullable(erlang:element(6, Keyboard_button_request_users), fun gleam@json:bool/1)}, {~"request_username", gleam@json:nullable(erlang:element(7, Keyboard_button_request_users), fun gleam@json:bool/1)}, {~"request_photo", gleam@json:nullable(erlang:element(8, Keyboard_button_request_users), fun gleam@json:bool/1)}]).

-spec encode_keyboard_button(telega@model@types:keyboard_button()) -> gleam@json:json().
encode_keyboard_button(Keyboard_button) ->
    telega@internal@utils:json_object_filter_nulls([{~"text", gleam@json:string(erlang:element(2, Keyboard_button))}, {~"icon_custom_emoji_id", gleam@json:nullable(erlang:element(3, Keyboard_button), fun gleam@json:string/1)}, {~"style", gleam@json:nullable(erlang:element(4, Keyboard_button), fun gleam@json:string/1)}, {~"request_users", gleam@json:nullable(erlang:element(5, Keyboard_button), fun encode_keyboard_button_request_users/1)}, {~"request_chat", gleam@json:nullable(erlang:element(6, Keyboard_button), fun encode_keyboard_button_request_chat/1)}, {~"request_managed_bot", gleam@json:nullable(erlang:element(7, Keyboard_button), fun encode_keyboard_button_request_managed_bot/1)}, {~"request_contact", gleam@json:nullable(erlang:element(8, Keyboard_button), fun gleam@json:bool/1)}, {~"request_location", gleam@json:nullable(erlang:element(9, Keyboard_button), fun gleam@json:bool/1)}, {~"request_poll", gleam@json:nullable(erlang:element(10, Keyboard_button), fun encode_keyboard_button_poll_type/1)}, {~"web_app", gleam@json:nullable(erlang:element(11, Keyboard_button), fun encode_web_app_info/1)}]).

-spec encode_location_address(telega@model@types:location_address()) -> gleam@json:json().
encode_location_address(Location_address) ->
    telega@internal@utils:json_object_filter_nulls([{~"country_code", gleam@json:string(erlang:element(2, Location_address))}, {~"state", gleam@json:nullable(erlang:element(3, Location_address), fun gleam@json:string/1)}, {~"city", gleam@json:nullable(erlang:element(4, Location_address), fun gleam@json:string/1)}, {~"street", gleam@json:nullable(erlang:element(5, Location_address), fun gleam@json:string/1)}]).

-spec encode_managed_bot_updated(telega@model@types:managed_bot_updated()) -> gleam@json:json().
encode_managed_bot_updated(Managed_bot_updated) ->
    telega@internal@utils:json_object_filter_nulls([{~"user", encode_user(erlang:element(2, Managed_bot_updated))}, {~"bot", encode_user(erlang:element(3, Managed_bot_updated))}]).

-spec encode_menu_button_commands(telega@model@types:menu_button_commands()) -> gleam@json:json().
encode_menu_button_commands(Menu_button_commands) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Menu_button_commands))}]).

-spec encode_menu_button_default(telega@model@types:menu_button_default()) -> gleam@json:json().
encode_menu_button_default(Menu_button_default) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Menu_button_default))}]).

-spec encode_menu_button_web_app(telega@model@types:menu_button_web_app()) -> gleam@json:json().
encode_menu_button_web_app(Menu_button_web_app) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Menu_button_web_app))}, {~"text", gleam@json:string(erlang:element(3, Menu_button_web_app))}, {~"web_app", encode_web_app_info(erlang:element(4, Menu_button_web_app))}]).

-spec encode_message_generation_stopped(telega@model@types:message_generation_stopped()) -> gleam@json:json().
encode_message_generation_stopped(Message_generation_stopped) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat", encode_chat(erlang:element(2, Message_generation_stopped))}, {~"message_thread_id", gleam@json:nullable(erlang:element(3, Message_generation_stopped), fun gleam@json:int/1)}, {~"draft_id", gleam@json:int(erlang:element(4, Message_generation_stopped))}]).

-spec encode_message_id(telega@model@types:message_id()) -> gleam@json:json().
encode_message_id(Message_id) ->
    telega@internal@utils:json_object_filter_nulls([{~"message_id", gleam@json:int(erlang:element(2, Message_id))}]).

-spec encode_reaction_count(telega@model@types:reaction_count()) -> gleam@json:json().
encode_reaction_count(Reaction_count) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", encode_reaction_type(erlang:element(2, Reaction_count))}, {~"total_count", gleam@json:int(erlang:element(3, Reaction_count))}]).

-spec encode_message_reaction_count_updated(telega@model@types:message_reaction_count_updated()) -> gleam@json:json().
encode_message_reaction_count_updated(Message_reaction_count_updated) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat", encode_chat(erlang:element(2, Message_reaction_count_updated))}, {~"message_id", gleam@json:int(erlang:element(3, Message_reaction_count_updated))}, {~"date", gleam@json:int(erlang:element(4, Message_reaction_count_updated))}, {~"reactions", fun(_capture) ->
        gleam@json:array(_capture, fun encode_reaction_count/1)
    end(erlang:element(5, Message_reaction_count_updated))}]).

-spec encode_message_reaction_updated(telega@model@types:message_reaction_updated()) -> gleam@json:json().
encode_message_reaction_updated(Message_reaction_updated) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat", encode_chat(erlang:element(2, Message_reaction_updated))}, {~"message_id", gleam@json:int(erlang:element(3, Message_reaction_updated))}, {~"user", gleam@json:nullable(erlang:element(4, Message_reaction_updated), fun encode_user/1)}, {~"actor_chat", gleam@json:nullable(erlang:element(5, Message_reaction_updated), fun encode_chat/1)}, {~"date", gleam@json:int(erlang:element(6, Message_reaction_updated))}, {~"old_reaction", fun(_capture) ->
        gleam@json:array(_capture, fun encode_reaction_type/1)
    end(erlang:element(7, Message_reaction_updated))}, {~"new_reaction", fun(_capture) ->
        gleam@json:array(_capture, fun encode_reaction_type/1)
    end(erlang:element(8, Message_reaction_updated))}]).

-spec encode_owned_gift_regular(telega@model@types:owned_gift_regular()) -> gleam@json:json().
encode_owned_gift_regular(Owned_gift_regular) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Owned_gift_regular))}, {~"gift", encode_gift(erlang:element(3, Owned_gift_regular))}, {~"owned_gift_id", gleam@json:nullable(erlang:element(4, Owned_gift_regular), fun gleam@json:string/1)}, {~"sender_user", gleam@json:nullable(erlang:element(5, Owned_gift_regular), fun encode_user/1)}, {~"send_date", gleam@json:int(erlang:element(6, Owned_gift_regular))}, {~"text", gleam@json:nullable(erlang:element(7, Owned_gift_regular), fun gleam@json:string/1)}, {~"entities", gleam@json:nullable(erlang:element(8, Owned_gift_regular), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"is_private", gleam@json:nullable(erlang:element(9, Owned_gift_regular), fun gleam@json:bool/1)}, {~"is_saved", gleam@json:nullable(erlang:element(10, Owned_gift_regular), fun gleam@json:bool/1)}, {~"can_be_upgraded", gleam@json:nullable(erlang:element(11, Owned_gift_regular), fun gleam@json:bool/1)}, {~"was_refunded", gleam@json:nullable(erlang:element(12, Owned_gift_regular), fun gleam@json:bool/1)}, {~"convert_star_count", gleam@json:nullable(erlang:element(13, Owned_gift_regular), fun gleam@json:int/1)}, {~"prepaid_upgrade_star_count", gleam@json:nullable(erlang:element(14, Owned_gift_regular), fun gleam@json:int/1)}, {~"is_upgrade_separate", gleam@json:nullable(erlang:element(15, Owned_gift_regular), fun gleam@json:bool/1)}, {~"unique_gift_number", gleam@json:nullable(erlang:element(16, Owned_gift_regular), fun gleam@json:int/1)}]).

-spec encode_owned_gift_unique(telega@model@types:owned_gift_unique()) -> gleam@json:json().
encode_owned_gift_unique(Owned_gift_unique) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Owned_gift_unique))}, {~"gift", encode_unique_gift(erlang:element(3, Owned_gift_unique))}, {~"owned_gift_id", gleam@json:nullable(erlang:element(4, Owned_gift_unique), fun gleam@json:string/1)}, {~"sender_user", gleam@json:nullable(erlang:element(5, Owned_gift_unique), fun encode_user/1)}, {~"send_date", gleam@json:int(erlang:element(6, Owned_gift_unique))}, {~"is_saved", gleam@json:nullable(erlang:element(7, Owned_gift_unique), fun gleam@json:bool/1)}, {~"can_be_transferred", gleam@json:nullable(erlang:element(8, Owned_gift_unique), fun gleam@json:bool/1)}, {~"transfer_star_count", gleam@json:nullable(erlang:element(9, Owned_gift_unique), fun gleam@json:int/1)}, {~"next_transfer_date", gleam@json:nullable(erlang:element(10, Owned_gift_unique), fun gleam@json:int/1)}]).

-spec encode_owned_gift(telega@model@types:owned_gift()) -> gleam@json:json().
encode_owned_gift(Value) ->
    case Value of
        {owned_gift_regular_owned_gift, Inner_value} ->
            encode_owned_gift_regular(Inner_value);

        {owned_gift_unique_owned_gift, Inner_value@1} ->
            encode_owned_gift_unique(Inner_value@1)
    end.

-spec encode_owned_gifts(telega@model@types:owned_gifts()) -> gleam@json:json().
encode_owned_gifts(Owned_gifts) ->
    telega@internal@utils:json_object_filter_nulls([{~"total_count", gleam@json:int(erlang:element(2, Owned_gifts))}, {~"gifts", fun(_capture) ->
        gleam@json:array(_capture, fun encode_owned_gift/1)
    end(erlang:element(3, Owned_gifts))}, {~"next_offset", gleam@json:nullable(erlang:element(4, Owned_gifts), fun gleam@json:string/1)}]).

-spec encode_paid_media_purchased(telega@model@types:paid_media_purchased()) -> gleam@json:json().
encode_paid_media_purchased(Paid_media_purchased) ->
    telega@internal@utils:json_object_filter_nulls([{~"from", encode_user(erlang:element(2, Paid_media_purchased))}, {~"paid_media_payload", gleam@json:string(erlang:element(3, Paid_media_purchased))}]).

-spec encode_passport_element_error_data_field(telega@model@types:passport_element_error_data_field()) -> gleam@json:json().
encode_passport_element_error_data_field(Passport_element_error_data_field) ->
    telega@internal@utils:json_object_filter_nulls([{~"source", gleam@json:string(erlang:element(2, Passport_element_error_data_field))}, {~"type", gleam@json:string(erlang:element(3, Passport_element_error_data_field))}, {~"field_name", gleam@json:string(erlang:element(4, Passport_element_error_data_field))}, {~"data_hash", gleam@json:string(erlang:element(5, Passport_element_error_data_field))}, {~"message", gleam@json:string(erlang:element(6, Passport_element_error_data_field))}]).

-spec encode_passport_element_error_file(telega@model@types:passport_element_error_file()) -> gleam@json:json().
encode_passport_element_error_file(Passport_element_error_file) ->
    telega@internal@utils:json_object_filter_nulls([{~"source", gleam@json:string(erlang:element(2, Passport_element_error_file))}, {~"type", gleam@json:string(erlang:element(3, Passport_element_error_file))}, {~"file_hash", gleam@json:string(erlang:element(4, Passport_element_error_file))}, {~"message", gleam@json:string(erlang:element(5, Passport_element_error_file))}]).

-spec encode_passport_element_error_files(telega@model@types:passport_element_error_files()) -> gleam@json:json().
encode_passport_element_error_files(Passport_element_error_files) ->
    telega@internal@utils:json_object_filter_nulls([{~"source", gleam@json:string(erlang:element(2, Passport_element_error_files))}, {~"type", gleam@json:string(erlang:element(3, Passport_element_error_files))}, {~"file_hashes", fun(_capture) ->
        gleam@json:array(_capture, fun gleam@json:string/1)
    end(erlang:element(4, Passport_element_error_files))}, {~"message", gleam@json:string(erlang:element(5, Passport_element_error_files))}]).

-spec encode_passport_element_error_front_side(telega@model@types:passport_element_error_front_side()) -> gleam@json:json().
encode_passport_element_error_front_side(Passport_element_error_front_side) ->
    telega@internal@utils:json_object_filter_nulls([{~"source", gleam@json:string(erlang:element(2, Passport_element_error_front_side))}, {~"type", gleam@json:string(erlang:element(3, Passport_element_error_front_side))}, {~"file_hash", gleam@json:string(erlang:element(4, Passport_element_error_front_side))}, {~"message", gleam@json:string(erlang:element(5, Passport_element_error_front_side))}]).

-spec encode_passport_element_error_reverse_side(telega@model@types:passport_element_error_reverse_side()) -> gleam@json:json().
encode_passport_element_error_reverse_side(Passport_element_error_reverse_side) ->
    telega@internal@utils:json_object_filter_nulls([{~"source", gleam@json:string(erlang:element(2, Passport_element_error_reverse_side))}, {~"type", gleam@json:string(erlang:element(3, Passport_element_error_reverse_side))}, {~"file_hash", gleam@json:string(erlang:element(4, Passport_element_error_reverse_side))}, {~"message", gleam@json:string(erlang:element(5, Passport_element_error_reverse_side))}]).

-spec encode_passport_element_error_selfie(telega@model@types:passport_element_error_selfie()) -> gleam@json:json().
encode_passport_element_error_selfie(Passport_element_error_selfie) ->
    telega@internal@utils:json_object_filter_nulls([{~"source", gleam@json:string(erlang:element(2, Passport_element_error_selfie))}, {~"type", gleam@json:string(erlang:element(3, Passport_element_error_selfie))}, {~"file_hash", gleam@json:string(erlang:element(4, Passport_element_error_selfie))}, {~"message", gleam@json:string(erlang:element(5, Passport_element_error_selfie))}]).

-spec encode_passport_element_error_translation_file(telega@model@types:passport_element_error_translation_file()) -> gleam@json:json().
encode_passport_element_error_translation_file(Passport_element_error_translation_file) ->
    telega@internal@utils:json_object_filter_nulls([{~"source", gleam@json:string(erlang:element(2, Passport_element_error_translation_file))}, {~"type", gleam@json:string(erlang:element(3, Passport_element_error_translation_file))}, {~"file_hash", gleam@json:string(erlang:element(4, Passport_element_error_translation_file))}, {~"message", gleam@json:string(erlang:element(5, Passport_element_error_translation_file))}]).

-spec encode_passport_element_error_translation_files(telega@model@types:passport_element_error_translation_files()) -> gleam@json:json().
encode_passport_element_error_translation_files(Passport_element_error_translation_files) ->
    telega@internal@utils:json_object_filter_nulls([{~"source", gleam@json:string(erlang:element(2, Passport_element_error_translation_files))}, {~"type", gleam@json:string(erlang:element(3, Passport_element_error_translation_files))}, {~"file_hashes", fun(_capture) ->
        gleam@json:array(_capture, fun gleam@json:string/1)
    end(erlang:element(4, Passport_element_error_translation_files))}, {~"message", gleam@json:string(erlang:element(5, Passport_element_error_translation_files))}]).

-spec encode_passport_element_error_unspecified(telega@model@types:passport_element_error_unspecified()) -> gleam@json:json().
encode_passport_element_error_unspecified(Passport_element_error_unspecified) ->
    telega@internal@utils:json_object_filter_nulls([{~"source", gleam@json:string(erlang:element(2, Passport_element_error_unspecified))}, {~"type", gleam@json:string(erlang:element(3, Passport_element_error_unspecified))}, {~"element_hash", gleam@json:string(erlang:element(4, Passport_element_error_unspecified))}, {~"message", gleam@json:string(erlang:element(5, Passport_element_error_unspecified))}]).

-spec encode_poll_answer(telega@model@types:poll_answer()) -> gleam@json:json().
encode_poll_answer(Poll_answer) ->
    telega@internal@utils:json_object_filter_nulls([{~"poll_id", gleam@json:string(erlang:element(2, Poll_answer))}, {~"voter_chat", gleam@json:nullable(erlang:element(3, Poll_answer), fun encode_chat/1)}, {~"user", gleam@json:nullable(erlang:element(4, Poll_answer), fun encode_user/1)}, {~"option_ids", fun(_capture) ->
        gleam@json:array(_capture, fun gleam@json:int/1)
    end(erlang:element(5, Poll_answer))}, {~"option_persistent_ids", fun(_capture) ->
        gleam@json:array(_capture, fun gleam@json:string/1)
    end(erlang:element(6, Poll_answer))}]).

-spec encode_pre_checkout_query(telega@model@types:pre_checkout_query()) -> gleam@json:json().
encode_pre_checkout_query(Pre_checkout_query) ->
    telega@internal@utils:json_object_filter_nulls([{~"id", gleam@json:string(erlang:element(2, Pre_checkout_query))}, {~"from", encode_user(erlang:element(3, Pre_checkout_query))}, {~"currency", gleam@json:string(erlang:element(4, Pre_checkout_query))}, {~"total_amount", gleam@json:int(erlang:element(5, Pre_checkout_query))}, {~"invoice_payload", gleam@json:string(erlang:element(6, Pre_checkout_query))}, {~"shipping_option_id", gleam@json:nullable(erlang:element(7, Pre_checkout_query), fun gleam@json:string/1)}, {~"order_info", gleam@json:nullable(erlang:element(8, Pre_checkout_query), fun encode_order_info/1)}]).

-spec encode_prepared_inline_message(telega@model@types:prepared_inline_message()) -> gleam@json:json().
encode_prepared_inline_message(Prepared_inline_message) ->
    telega@internal@utils:json_object_filter_nulls([{~"id", gleam@json:string(erlang:element(2, Prepared_inline_message))}, {~"expiration_date", gleam@json:int(erlang:element(3, Prepared_inline_message))}]).

-spec encode_prepared_keyboard_button(telega@model@types:prepared_keyboard_button()) -> gleam@json:json().
encode_prepared_keyboard_button(Prepared_keyboard_button) ->
    telega@internal@utils:json_object_filter_nulls([{~"id", gleam@json:string(erlang:element(2, Prepared_keyboard_button))}]).

-spec encode_reply_keyboard_markup(telega@model@types:reply_keyboard_markup()) -> gleam@json:json().
encode_reply_keyboard_markup(Reply_keyboard_markup) ->
    telega@internal@utils:json_object_filter_nulls([{~"keyboard", fun(Rows) ->
        gleam@json:array(Rows, fun(Row) ->
            gleam@json:array(Row, fun encode_keyboard_button/1)
        end)
    end(erlang:element(2, Reply_keyboard_markup))}, {~"is_persistent", gleam@json:nullable(erlang:element(3, Reply_keyboard_markup), fun gleam@json:bool/1)}, {~"resize_keyboard", gleam@json:nullable(erlang:element(4, Reply_keyboard_markup), fun gleam@json:bool/1)}, {~"one_time_keyboard", gleam@json:nullable(erlang:element(5, Reply_keyboard_markup), fun gleam@json:bool/1)}, {~"input_field_placeholder", gleam@json:nullable(erlang:element(6, Reply_keyboard_markup), fun gleam@json:string/1)}, {~"selective", gleam@json:nullable(erlang:element(7, Reply_keyboard_markup), fun gleam@json:bool/1)}, {~"force_reply", gleam@json:nullable(erlang:element(8, Reply_keyboard_markup), fun gleam@json:bool/1)}]).

-spec encode_reply_keyboard_remove(telega@model@types:reply_keyboard_remove()) -> gleam@json:json().
encode_reply_keyboard_remove(Reply_keyboard_remove) ->
    telega@internal@utils:json_object_filter_nulls([{~"remove_keyboard", gleam@json:bool(erlang:element(2, Reply_keyboard_remove))}, {~"selective", gleam@json:nullable(erlang:element(3, Reply_keyboard_remove), fun gleam@json:bool/1)}]).

-spec encode_reply_parameters(telega@model@types:reply_parameters()) -> gleam@json:json().
encode_reply_parameters(Reply_parameters) ->
    telega@internal@utils:json_object_filter_nulls([{~"message_id", gleam@json:nullable(erlang:element(2, Reply_parameters), fun gleam@json:int/1)}, {~"chat_id", gleam@json:nullable(erlang:element(3, Reply_parameters), fun encode_int_or_string/1)}, {~"ephemeral_message_id", gleam@json:nullable(erlang:element(4, Reply_parameters), fun gleam@json:int/1)}, {~"allow_sending_without_reply", gleam@json:nullable(erlang:element(5, Reply_parameters), fun gleam@json:bool/1)}, {~"quote", gleam@json:nullable(erlang:element(6, Reply_parameters), fun gleam@json:string/1)}, {~"quote_parse_mode", gleam@json:nullable(erlang:element(7, Reply_parameters), fun gleam@json:string/1)}, {~"quote_entities", gleam@json:nullable(erlang:element(8, Reply_parameters), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"quote_position", gleam@json:nullable(erlang:element(9, Reply_parameters), fun gleam@json:int/1)}, {~"checklist_task_id", gleam@json:nullable(erlang:element(10, Reply_parameters), fun gleam@json:int/1)}, {~"poll_option_id", gleam@json:nullable(erlang:element(11, Reply_parameters), fun gleam@json:string/1)}]).

-spec encode_response_parameters(telega@model@types:response_parameters()) -> gleam@json:json().
encode_response_parameters(Response_parameters) ->
    telega@internal@utils:json_object_filter_nulls([{~"migrate_to_chat_id", gleam@json:nullable(erlang:element(2, Response_parameters), fun gleam@json:int/1)}, {~"retry_after", gleam@json:nullable(erlang:element(3, Response_parameters), fun gleam@json:int/1)}]).

-spec encode_revenue_withdrawal_state_failed(telega@model@types:revenue_withdrawal_state_failed()) -> gleam@json:json().
encode_revenue_withdrawal_state_failed(Revenue_withdrawal_state_failed) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Revenue_withdrawal_state_failed))}]).

-spec encode_revenue_withdrawal_state_pending(telega@model@types:revenue_withdrawal_state_pending()) -> gleam@json:json().
encode_revenue_withdrawal_state_pending(Revenue_withdrawal_state_pending) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Revenue_withdrawal_state_pending))}]).

-spec encode_revenue_withdrawal_state_succeeded(telega@model@types:revenue_withdrawal_state_succeeded()) -> gleam@json:json().
encode_revenue_withdrawal_state_succeeded(Revenue_withdrawal_state_succeeded) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Revenue_withdrawal_state_succeeded))}, {~"date", gleam@json:int(erlang:element(3, Revenue_withdrawal_state_succeeded))}, {~"url", gleam@json:string(erlang:element(4, Revenue_withdrawal_state_succeeded))}]).

-spec encode_sent_guest_message(telega@model@types:sent_guest_message()) -> gleam@json:json().
encode_sent_guest_message(Sent_guest_message) ->
    telega@internal@utils:json_object_filter_nulls([{~"inline_message_id", gleam@json:string(erlang:element(2, Sent_guest_message))}]).

-spec encode_sent_web_app_message(telega@model@types:sent_web_app_message()) -> gleam@json:json().
encode_sent_web_app_message(Sent_web_app_message) ->
    telega@internal@utils:json_object_filter_nulls([{~"inline_message_id", gleam@json:nullable(erlang:element(2, Sent_web_app_message), fun gleam@json:string/1)}]).

-spec encode_shipping_option(telega@model@types:shipping_option()) -> gleam@json:json().
encode_shipping_option(Shipping_option) ->
    telega@internal@utils:json_object_filter_nulls([{~"id", gleam@json:string(erlang:element(2, Shipping_option))}, {~"title", gleam@json:string(erlang:element(3, Shipping_option))}, {~"prices", fun(_capture) ->
        gleam@json:array(_capture, fun encode_labeled_price/1)
    end(erlang:element(4, Shipping_option))}]).

-spec encode_shipping_query(telega@model@types:shipping_query()) -> gleam@json:json().
encode_shipping_query(Shipping_query) ->
    telega@internal@utils:json_object_filter_nulls([{~"id", gleam@json:string(erlang:element(2, Shipping_query))}, {~"from", encode_user(erlang:element(3, Shipping_query))}, {~"invoice_payload", gleam@json:string(erlang:element(4, Shipping_query))}, {~"shipping_address", encode_shipping_address(erlang:element(5, Shipping_query))}]).

-spec encode_transaction_partner_other(telega@model@types:transaction_partner_other()) -> gleam@json:json().
encode_transaction_partner_other(Transaction_partner_other) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Transaction_partner_other))}]).

-spec encode_transaction_partner_telegram_api(telega@model@types:transaction_partner_telegram_api()) -> gleam@json:json().
encode_transaction_partner_telegram_api(Transaction_partner_telegram_api) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Transaction_partner_telegram_api))}, {~"request_count", gleam@json:int(erlang:element(3, Transaction_partner_telegram_api))}]).

-spec encode_transaction_partner_telegram_ads(telega@model@types:transaction_partner_telegram_ads()) -> gleam@json:json().
encode_transaction_partner_telegram_ads(Transaction_partner_telegram_ads) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Transaction_partner_telegram_ads))}]).

-spec encode_revenue_withdrawal_state(telega@model@types:revenue_withdrawal_state()) -> gleam@json:json().
encode_revenue_withdrawal_state(Value) ->
    case Value of
        {revenue_withdrawal_state_pending_revenue_withdrawal_state, Inner_value} ->
            encode_revenue_withdrawal_state_pending(Inner_value);

        {revenue_withdrawal_state_succeeded_revenue_withdrawal_state, Inner_value@1} ->
            encode_revenue_withdrawal_state_succeeded(Inner_value@1);

        {revenue_withdrawal_state_failed_revenue_withdrawal_state, Inner_value@2} ->
            encode_revenue_withdrawal_state_failed(Inner_value@2)
    end.

-spec encode_transaction_partner_fragment(telega@model@types:transaction_partner_fragment()) -> gleam@json:json().
encode_transaction_partner_fragment(Transaction_partner_fragment) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Transaction_partner_fragment))}, {~"withdrawal_state", gleam@json:nullable(erlang:element(3, Transaction_partner_fragment), fun encode_revenue_withdrawal_state/1)}]).

-spec encode_transaction_partner_affiliate_program(telega@model@types:transaction_partner_affiliate_program()) -> gleam@json:json().
encode_transaction_partner_affiliate_program(Transaction_partner_affiliate_program) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Transaction_partner_affiliate_program))}, {~"sponsor_user", gleam@json:nullable(erlang:element(3, Transaction_partner_affiliate_program), fun encode_user/1)}, {~"commission_per_mille", gleam@json:int(erlang:element(4, Transaction_partner_affiliate_program))}]).

-spec encode_transaction_partner_chat(telega@model@types:transaction_partner_chat()) -> gleam@json:json().
encode_transaction_partner_chat(Transaction_partner_chat) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Transaction_partner_chat))}, {~"chat", encode_chat(erlang:element(3, Transaction_partner_chat))}, {~"gift", gleam@json:nullable(erlang:element(4, Transaction_partner_chat), fun encode_gift/1)}]).

-spec encode_transaction_partner_user(telega@model@types:transaction_partner_user()) -> gleam@json:json().
encode_transaction_partner_user(Transaction_partner_user) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Transaction_partner_user))}, {~"transaction_type", gleam@json:string(erlang:element(3, Transaction_partner_user))}, {~"user", encode_user(erlang:element(4, Transaction_partner_user))}, {~"affiliate", gleam@json:nullable(erlang:element(5, Transaction_partner_user), fun encode_affiliate_info/1)}, {~"invoice_payload", gleam@json:nullable(erlang:element(6, Transaction_partner_user), fun gleam@json:string/1)}, {~"subscription_period", gleam@json:nullable(erlang:element(7, Transaction_partner_user), fun gleam@json:int/1)}, {~"paid_media", gleam@json:nullable(erlang:element(8, Transaction_partner_user), fun(_capture) ->
        gleam@json:array(_capture, fun encode_paid_media/1)
    end)}, {~"paid_media_payload", gleam@json:nullable(erlang:element(9, Transaction_partner_user), fun gleam@json:string/1)}, {~"gift", gleam@json:nullable(erlang:element(10, Transaction_partner_user), fun encode_gift/1)}, {~"premium_subscription_duration", gleam@json:nullable(erlang:element(11, Transaction_partner_user), fun gleam@json:int/1)}]).

-spec encode_transaction_partner(telega@model@types:transaction_partner()) -> gleam@json:json().
encode_transaction_partner(Value) ->
    case Value of
        {transaction_partner_user_transaction_partner, Inner_value} ->
            encode_transaction_partner_user(Inner_value);

        {transaction_partner_chat_transaction_partner, Inner_value@1} ->
            encode_transaction_partner_chat(Inner_value@1);

        {transaction_partner_affiliate_program_transaction_partner, Inner_value@2} ->
            encode_transaction_partner_affiliate_program(Inner_value@2);

        {transaction_partner_fragment_transaction_partner, Inner_value@3} ->
            encode_transaction_partner_fragment(Inner_value@3);

        {transaction_partner_telegram_ads_transaction_partner, Inner_value@4} ->
            encode_transaction_partner_telegram_ads(Inner_value@4);

        {transaction_partner_telegram_api_transaction_partner, Inner_value@5} ->
            encode_transaction_partner_telegram_api(Inner_value@5);

        {transaction_partner_other_transaction_partner, Inner_value@6} ->
            encode_transaction_partner_other(Inner_value@6)
    end.

-spec encode_star_transaction(telega@model@types:star_transaction()) -> gleam@json:json().
encode_star_transaction(Star_transaction) ->
    telega@internal@utils:json_object_filter_nulls([{~"id", gleam@json:string(erlang:element(2, Star_transaction))}, {~"amount", gleam@json:int(erlang:element(3, Star_transaction))}, {~"nanostar_amount", gleam@json:nullable(erlang:element(4, Star_transaction), fun gleam@json:int/1)}, {~"date", gleam@json:int(erlang:element(5, Star_transaction))}, {~"source", gleam@json:nullable(erlang:element(6, Star_transaction), fun encode_transaction_partner/1)}, {~"receiver", gleam@json:nullable(erlang:element(7, Star_transaction), fun encode_transaction_partner/1)}]).

-spec encode_star_transactions(telega@model@types:star_transactions()) -> gleam@json:json().
encode_star_transactions(Star_transactions) ->
    telega@internal@utils:json_object_filter_nulls([{~"transactions", fun(_capture) ->
        gleam@json:array(_capture, fun encode_star_transaction/1)
    end(erlang:element(2, Star_transactions))}]).

-spec encode_sticker_set(telega@model@types:sticker_set()) -> gleam@json:json().
encode_sticker_set(Sticker_set) ->
    telega@internal@utils:json_object_filter_nulls([{~"name", gleam@json:string(erlang:element(2, Sticker_set))}, {~"title", gleam@json:string(erlang:element(3, Sticker_set))}, {~"sticker_type", gleam@json:string(erlang:element(4, Sticker_set))}, {~"stickers", fun(_capture) ->
        gleam@json:array(_capture, fun encode_sticker/1)
    end(erlang:element(5, Sticker_set))}, {~"thumbnail", gleam@json:nullable(erlang:element(6, Sticker_set), fun encode_photo_size/1)}]).

-spec encode_story_area_type_unique_gift(telega@model@types:story_area_type_unique_gift()) -> gleam@json:json().
encode_story_area_type_unique_gift(Story_area_type_unique_gift) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Story_area_type_unique_gift))}, {~"name", gleam@json:string(erlang:element(3, Story_area_type_unique_gift))}]).

-spec encode_story_area_type_weather(telega@model@types:story_area_type_weather()) -> gleam@json:json().
encode_story_area_type_weather(Story_area_type_weather) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Story_area_type_weather))}, {~"temperature", gleam@json:float(erlang:element(3, Story_area_type_weather))}, {~"emoji", gleam@json:string(erlang:element(4, Story_area_type_weather))}, {~"background_color", gleam@json:int(erlang:element(5, Story_area_type_weather))}]).

-spec encode_story_area_type_link(telega@model@types:story_area_type_link()) -> gleam@json:json().
encode_story_area_type_link(Story_area_type_link) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Story_area_type_link))}, {~"url", gleam@json:string(erlang:element(3, Story_area_type_link))}]).

-spec encode_story_area_type_suggested_reaction(telega@model@types:story_area_type_suggested_reaction()) -> gleam@json:json().
encode_story_area_type_suggested_reaction(Story_area_type_suggested_reaction) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Story_area_type_suggested_reaction))}, {~"reaction_type", encode_reaction_type(erlang:element(3, Story_area_type_suggested_reaction))}, {~"is_dark", gleam@json:nullable(erlang:element(4, Story_area_type_suggested_reaction), fun gleam@json:bool/1)}, {~"is_flipped", gleam@json:nullable(erlang:element(5, Story_area_type_suggested_reaction), fun gleam@json:bool/1)}]).

-spec encode_story_area_type_location(telega@model@types:story_area_type_location()) -> gleam@json:json().
encode_story_area_type_location(Story_area_type_location) ->
    telega@internal@utils:json_object_filter_nulls([{~"type", gleam@json:string(erlang:element(2, Story_area_type_location))}, {~"latitude", gleam@json:float(erlang:element(3, Story_area_type_location))}, {~"longitude", gleam@json:float(erlang:element(4, Story_area_type_location))}, {~"address", gleam@json:nullable(erlang:element(5, Story_area_type_location), fun encode_location_address/1)}]).

-spec encode_story_area_type(telega@model@types:story_area_type()) -> gleam@json:json().
encode_story_area_type(Value) ->
    case Value of
        {story_area_type_location_story_area_type, Inner_value} ->
            encode_story_area_type_location(Inner_value);

        {story_area_type_suggested_reaction_story_area_type, Inner_value@1} ->
            encode_story_area_type_suggested_reaction(Inner_value@1);

        {story_area_type_link_story_area_type, Inner_value@2} ->
            encode_story_area_type_link(Inner_value@2);

        {story_area_type_weather_story_area_type, Inner_value@3} ->
            encode_story_area_type_weather(Inner_value@3);

        {story_area_type_unique_gift_story_area_type, Inner_value@4} ->
            encode_story_area_type_unique_gift(Inner_value@4)
    end.

-spec encode_story_area_position(telega@model@types:story_area_position()) -> gleam@json:json().
encode_story_area_position(Story_area_position) ->
    telega@internal@utils:json_object_filter_nulls([{~"x_percentage", gleam@json:float(erlang:element(2, Story_area_position))}, {~"y_percentage", gleam@json:float(erlang:element(3, Story_area_position))}, {~"width_percentage", gleam@json:float(erlang:element(4, Story_area_position))}, {~"height_percentage", gleam@json:float(erlang:element(5, Story_area_position))}, {~"rotation_angle", gleam@json:float(erlang:element(6, Story_area_position))}, {~"corner_radius_percentage", gleam@json:float(erlang:element(7, Story_area_position))}]).

-spec encode_story_area(telega@model@types:story_area()) -> gleam@json:json().
encode_story_area(Story_area) ->
    telega@internal@utils:json_object_filter_nulls([{~"position", encode_story_area_position(erlang:element(2, Story_area))}, {~"type", encode_story_area_type(erlang:element(3, Story_area))}]).

-spec encode_suggested_post_parameters(telega@model@types:suggested_post_parameters()) -> gleam@json:json().
encode_suggested_post_parameters(Suggested_post_parameters) ->
    telega@internal@utils:json_object_filter_nulls([{~"price", gleam@json:nullable(erlang:element(2, Suggested_post_parameters), fun encode_suggested_post_price/1)}, {~"send_date", gleam@json:nullable(erlang:element(3, Suggested_post_parameters), fun gleam@json:int/1)}]).

-spec encode_update(telega@model@types:update()) -> gleam@json:json().
encode_update(Update) ->
    telega@internal@utils:json_object_filter_nulls([{~"update_id", gleam@json:int(erlang:element(2, Update))}, {~"message", gleam@json:nullable(erlang:element(3, Update), fun encode_message/1)}, {~"edited_message", gleam@json:nullable(erlang:element(4, Update), fun encode_message/1)}, {~"channel_post", gleam@json:nullable(erlang:element(5, Update), fun encode_message/1)}, {~"edited_channel_post", gleam@json:nullable(erlang:element(6, Update), fun encode_message/1)}, {~"business_connection", gleam@json:nullable(erlang:element(7, Update), fun encode_business_connection/1)}, {~"business_message", gleam@json:nullable(erlang:element(8, Update), fun encode_message/1)}, {~"edited_business_message", gleam@json:nullable(erlang:element(9, Update), fun encode_message/1)}, {~"deleted_business_messages", gleam@json:nullable(erlang:element(10, Update), fun encode_business_messages_deleted/1)}, {~"guest_message", gleam@json:nullable(erlang:element(11, Update), fun encode_message/1)}, {~"message_reaction", gleam@json:nullable(erlang:element(12, Update), fun encode_message_reaction_updated/1)}, {~"message_reaction_count", gleam@json:nullable(erlang:element(13, Update), fun encode_message_reaction_count_updated/1)}, {~"inline_query", gleam@json:nullable(erlang:element(14, Update), fun encode_inline_query/1)}, {~"chosen_inline_result", gleam@json:nullable(erlang:element(15, Update), fun encode_chosen_inline_result/1)}, {~"callback_query", gleam@json:nullable(erlang:element(16, Update), fun encode_callback_query/1)}, {~"shipping_query", gleam@json:nullable(erlang:element(17, Update), fun encode_shipping_query/1)}, {~"pre_checkout_query", gleam@json:nullable(erlang:element(18, Update), fun encode_pre_checkout_query/1)}, {~"purchased_paid_media", gleam@json:nullable(erlang:element(19, Update), fun encode_paid_media_purchased/1)}, {~"poll", gleam@json:nullable(erlang:element(20, Update), fun encode_poll/1)}, {~"poll_answer", gleam@json:nullable(erlang:element(21, Update), fun encode_poll_answer/1)}, {~"my_chat_member", gleam@json:nullable(erlang:element(22, Update), fun encode_chat_member_updated/1)}, {~"chat_member", gleam@json:nullable(erlang:element(23, Update), fun encode_chat_member_updated/1)}, {~"chat_join_request", gleam@json:nullable(erlang:element(24, Update), fun encode_chat_join_request/1)}, {~"chat_boost", gleam@json:nullable(erlang:element(25, Update), fun encode_chat_boost_updated/1)}, {~"removed_chat_boost", gleam@json:nullable(erlang:element(26, Update), fun encode_chat_boost_removed/1)}, {~"managed_bot", gleam@json:nullable(erlang:element(27, Update), fun encode_managed_bot_updated/1)}, {~"subscription", gleam@json:nullable(erlang:element(28, Update), fun encode_bot_subscription_updated/1)}, {~"stopped_message_generation", gleam@json:nullable(erlang:element(29, Update), fun encode_message_generation_stopped/1)}]).

-spec encode_user_chat_boosts(telega@model@types:user_chat_boosts()) -> gleam@json:json().
encode_user_chat_boosts(User_chat_boosts) ->
    telega@internal@utils:json_object_filter_nulls([{~"boosts", fun(_capture) ->
        gleam@json:array(_capture, fun encode_chat_boost/1)
    end(erlang:element(2, User_chat_boosts))}]).

-spec encode_user_profile_audios(telega@model@types:user_profile_audios()) -> gleam@json:json().
encode_user_profile_audios(User_profile_audios) ->
    telega@internal@utils:json_object_filter_nulls([{~"total_count", gleam@json:int(erlang:element(2, User_profile_audios))}, {~"audios", fun(_capture) ->
        gleam@json:array(_capture, fun encode_audio/1)
    end(erlang:element(3, User_profile_audios))}]).

-spec encode_user_profile_photos(telega@model@types:user_profile_photos()) -> gleam@json:json().
encode_user_profile_photos(User_profile_photos) ->
    telega@internal@utils:json_object_filter_nulls([{~"total_count", gleam@json:int(erlang:element(2, User_profile_photos))}, {~"photos", fun(Rows) ->
        gleam@json:array(Rows, fun(Row) ->
            gleam@json:array(Row, fun encode_photo_size/1)
        end)
    end(erlang:element(3, User_profile_photos))}]).

-spec encode_webhook_info(telega@model@types:webhook_info()) -> gleam@json:json().
encode_webhook_info(Webhook_info) ->
    telega@internal@utils:json_object_filter_nulls([{~"url", gleam@json:string(erlang:element(2, Webhook_info))}, {~"has_custom_certificate", gleam@json:bool(erlang:element(3, Webhook_info))}, {~"pending_update_count", gleam@json:int(erlang:element(4, Webhook_info))}, {~"ip_address", gleam@json:nullable(erlang:element(5, Webhook_info), fun gleam@json:string/1)}, {~"last_error_date", gleam@json:nullable(erlang:element(6, Webhook_info), fun gleam@json:int/1)}, {~"last_error_message", gleam@json:nullable(erlang:element(7, Webhook_info), fun gleam@json:string/1)}, {~"last_synchronization_error_date", gleam@json:nullable(erlang:element(8, Webhook_info), fun gleam@json:int/1)}, {~"max_connections", gleam@json:nullable(erlang:element(9, Webhook_info), fun gleam@json:int/1)}, {~"allowed_updates", gleam@json:nullable(erlang:element(10, Webhook_info), fun(_capture) ->
        gleam@json:array(_capture, fun gleam@json:string/1)
    end)}]).

-spec encode_bot_command_scope(telega@model@types:bot_command_scope()) -> gleam@json:json().
encode_bot_command_scope(Value) ->
    case Value of
        {bot_command_scope_default_bot_command_scope, Inner_value} ->
            encode_bot_command_scope_default(Inner_value);

        {bot_command_scope_all_private_chats_bot_command_scope, Inner_value@1} ->
            encode_bot_command_scope_all_private_chats(Inner_value@1);

        {bot_command_scope_all_group_chats_bot_command_scope, Inner_value@2} ->
            encode_bot_command_scope_all_group_chats(Inner_value@2);

        {bot_command_scope_all_chat_administrators_bot_command_scope, Inner_value@3} ->
            encode_bot_command_scope_all_chat_administrators(Inner_value@3);

        {bot_command_scope_chat_bot_command_scope, Inner_value@4} ->
            encode_bot_command_scope_chat(Inner_value@4);

        {bot_command_scope_chat_administrators_bot_command_scope, Inner_value@5} ->
            encode_bot_command_scope_chat_administrators(Inner_value@5);

        {bot_command_scope_chat_member_bot_command_scope, Inner_value@6} ->
            encode_bot_command_scope_chat_member(Inner_value@6)
    end.

-spec encode_inline_query_result(telega@model@types:inline_query_result()) -> gleam@json:json().
encode_inline_query_result(Value) ->
    case Value of
        {inline_query_result_cached_audio_inline_query_result, Inner_value} ->
            encode_inline_query_result_cached_audio(Inner_value);

        {inline_query_result_cached_document_inline_query_result, Inner_value@1} ->
            encode_inline_query_result_cached_document(Inner_value@1);

        {inline_query_result_cached_gif_inline_query_result, Inner_value@2} ->
            encode_inline_query_result_cached_gif(Inner_value@2);

        {inline_query_result_cached_mpeg4_gif_inline_query_result, Inner_value@3} ->
            encode_inline_query_result_cached_mpeg4_gif(Inner_value@3);

        {inline_query_result_cached_photo_inline_query_result, Inner_value@4} ->
            encode_inline_query_result_cached_photo(Inner_value@4);

        {inline_query_result_cached_sticker_inline_query_result, Inner_value@5} ->
            encode_inline_query_result_cached_sticker(Inner_value@5);

        {inline_query_result_cached_video_inline_query_result, Inner_value@6} ->
            encode_inline_query_result_cached_video(Inner_value@6);

        {inline_query_result_cached_voice_inline_query_result, Inner_value@7} ->
            encode_inline_query_result_cached_voice(Inner_value@7);

        {inline_query_result_article_inline_query_result, Inner_value@8} ->
            encode_inline_query_result_article(Inner_value@8);

        {inline_query_result_audio_inline_query_result, Inner_value@9} ->
            encode_inline_query_result_audio(Inner_value@9);

        {inline_query_result_contact_inline_query_result, Inner_value@10} ->
            encode_inline_query_result_contact(Inner_value@10);

        {inline_query_result_game_inline_query_result, Inner_value@11} ->
            encode_inline_query_result_game(Inner_value@11);

        {inline_query_result_document_inline_query_result, Inner_value@12} ->
            encode_inline_query_result_document(Inner_value@12);

        {inline_query_result_gif_inline_query_result, Inner_value@13} ->
            encode_inline_query_result_gif(Inner_value@13);

        {inline_query_result_location_inline_query_result, Inner_value@14} ->
            encode_inline_query_result_location(Inner_value@14);

        {inline_query_result_mpeg4_gif_inline_query_result, Inner_value@15} ->
            encode_inline_query_result_mpeg4_gif(Inner_value@15);

        {inline_query_result_photo_inline_query_result, Inner_value@16} ->
            encode_inline_query_result_photo(Inner_value@16);

        {inline_query_result_venue_inline_query_result, Inner_value@17} ->
            encode_inline_query_result_venue(Inner_value@17);

        {inline_query_result_video_inline_query_result, Inner_value@18} ->
            encode_inline_query_result_video(Inner_value@18);

        {inline_query_result_voice_inline_query_result, Inner_value@19} ->
            encode_inline_query_result_voice(Inner_value@19)
    end.

-spec encode_input_paid_media(telega@model@types:input_paid_media()) -> gleam@json:json().
encode_input_paid_media(Value) ->
    case Value of
        {input_paid_media_live_photo_input_paid_media, Inner_value} ->
            encode_input_paid_media_live_photo(Inner_value);

        {input_paid_media_photo_input_paid_media, Inner_value@1} ->
            encode_input_paid_media_photo(Inner_value@1);

        {input_paid_media_video_input_paid_media, Inner_value@2} ->
            encode_input_paid_media_video(Inner_value@2)
    end.

-spec encode_input_poll_media(telega@model@types:input_poll_media()) -> gleam@json:json().
encode_input_poll_media(Value) ->
    case Value of
        {input_media_animation_input_poll_media, Inner_value} ->
            encode_input_media_animation(Inner_value);

        {input_media_audio_input_poll_media, Inner_value@1} ->
            encode_input_media_audio(Inner_value@1);

        {input_media_document_input_poll_media, Inner_value@2} ->
            encode_input_media_document(Inner_value@2);

        {input_media_live_photo_input_poll_media, Inner_value@3} ->
            encode_input_media_live_photo(Inner_value@3);

        {input_media_location_input_poll_media, Inner_value@4} ->
            encode_input_media_location(Inner_value@4);

        {input_media_photo_input_poll_media, Inner_value@5} ->
            encode_input_media_photo(Inner_value@5);

        {input_media_venue_input_poll_media, Inner_value@6} ->
            encode_input_media_venue(Inner_value@6);

        {input_media_video_input_poll_media, Inner_value@7} ->
            encode_input_media_video(Inner_value@7)
    end.

-spec encode_input_profile_photo(telega@model@types:input_profile_photo()) -> gleam@json:json().
encode_input_profile_photo(Value) ->
    case Value of
        {input_profile_photo_static_input_profile_photo, Inner_value} ->
            encode_input_profile_photo_static(Inner_value);

        {input_profile_photo_animated_input_profile_photo, Inner_value@1} ->
            encode_input_profile_photo_animated(Inner_value@1)
    end.

-spec encode_input_story_content(telega@model@types:input_story_content()) -> gleam@json:json().
encode_input_story_content(Value) ->
    case Value of
        {input_story_content_photo_input_story_content, Inner_value} ->
            encode_input_story_content_photo(Inner_value);

        {input_story_content_video_input_story_content, Inner_value@1} ->
            encode_input_story_content_video(Inner_value@1)
    end.

-spec encode_menu_button(telega@model@types:menu_button()) -> gleam@json:json().
encode_menu_button(Value) ->
    case Value of
        {menu_button_commands_menu_button, Inner_value} ->
            encode_menu_button_commands(Inner_value);

        {menu_button_web_app_menu_button, Inner_value@1} ->
            encode_menu_button_web_app(Inner_value@1);

        {menu_button_default_menu_button, Inner_value@2} ->
            encode_menu_button_default(Inner_value@2)
    end.

-spec encode_passport_element_error(telega@model@types:passport_element_error()) -> gleam@json:json().
encode_passport_element_error(Value) ->
    case Value of
        {passport_element_error_data_field_passport_element_error, Inner_value} ->
            encode_passport_element_error_data_field(Inner_value);

        {passport_element_error_front_side_passport_element_error, Inner_value@1} ->
            encode_passport_element_error_front_side(Inner_value@1);

        {passport_element_error_reverse_side_passport_element_error, Inner_value@2} ->
            encode_passport_element_error_reverse_side(Inner_value@2);

        {passport_element_error_selfie_passport_element_error, Inner_value@3} ->
            encode_passport_element_error_selfie(Inner_value@3);

        {passport_element_error_file_passport_element_error, Inner_value@4} ->
            encode_passport_element_error_file(Inner_value@4);

        {passport_element_error_files_passport_element_error, Inner_value@5} ->
            encode_passport_element_error_files(Inner_value@5);

        {passport_element_error_translation_file_passport_element_error, Inner_value@6} ->
            encode_passport_element_error_translation_file(Inner_value@6);

        {passport_element_error_translation_files_passport_element_error, Inner_value@7} ->
            encode_passport_element_error_translation_files(Inner_value@7);

        {passport_element_error_unspecified_passport_element_error, Inner_value@8} ->
            encode_passport_element_error_unspecified(Inner_value@8)
    end.

-spec encode_input_media(telega@model@types:input_media()) -> gleam@json:json().
encode_input_media(Value) ->
    case Value of
        {input_media_animation_input_media, Inner_value} ->
            encode_input_media_animation(Inner_value);

        {input_media_document_input_media, Inner_value@1} ->
            encode_input_media_document(Inner_value@1);

        {input_media_audio_input_media, Inner_value@2} ->
            encode_input_media_audio(Inner_value@2);

        {input_media_photo_input_media, Inner_value@3} ->
            encode_input_media_photo(Inner_value@3);

        {input_media_video_input_media, Inner_value@4} ->
            encode_input_media_video(Inner_value@4);

        {input_media_live_photo_input_media, Inner_value@5} ->
            encode_input_media_live_photo(Inner_value@5);

        {input_media_location_input_media, Inner_value@6} ->
            encode_input_media_location(Inner_value@6);

        {input_media_sticker_input_media, Inner_value@7} ->
            encode_input_media_sticker(Inner_value@7);

        {input_media_venue_input_media, Inner_value@8} ->
            encode_input_media_venue(Inner_value@8)
    end.

-spec encode_file_or_string(telega@model@types:file_or_string()) -> gleam@json:json().
encode_file_or_string(Value) ->
    case Value of
        {file_v, Value@1} ->
            encode_file(Value@1);

        {string_v, String} ->
            gleam@json:string(String)
    end.

-spec encode_answer_callback_query_parameters(telega@model@types:answer_callback_query_parameters()) -> gleam@json:json().
encode_answer_callback_query_parameters(Params) ->
    Callback_query_id = {~"callback_query_id", gleam@json:string(erlang:element(2, Params))},
    Text = {~"text", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)},
    Show_alert = {~"show_alert", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:bool/1)},
    Url = {~"url", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:string/1)},
    Cache_time = {~"cache_time", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:int/1)},
    telega@internal@utils:json_object_filter_nulls([Callback_query_id, Text, Show_alert, Url, Cache_time]).

-spec encode_bot_command_parameters(telega@model@types:bot_command_parameters()) -> list({binary(), gleam@json:json()}).
encode_bot_command_parameters(Params) ->
    [{~"scope", gleam@json:nullable(erlang:element(2, Params), fun encode_bot_command_scope/1)}, {~"language_code", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}].

-spec bot_commands_from(list({binary(), binary()})) -> list(telega@model@types:bot_command()).
bot_commands_from(Commands) ->
    _pipe = Commands,
    gleam@list:map(_pipe, fun(Cmd) ->
        {Command, Description} = Cmd,
        {bot_command, Command, Description, none}
    end).

-spec encode_edit_message_text_parameters(telega@model@types:edit_message_text_parameters()) -> gleam@json:json().
encode_edit_message_text_parameters(Params) ->
    Chat_id = {~"chat_id", gleam@json:nullable(erlang:element(3, Params), fun encode_int_or_string/1)},
    Message_id = {~"message_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)},
    Inline_message_id = {~"inline_message_id", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:string/1)},
    Text = {~"text", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:string/1)},
    Parse_mode = {~"parse_mode", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:string/1)},
    Entities = {~"entities", gleam@json:nullable(erlang:element(8, Params), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)},
    Link_preview_options = {~"link_preview_options", gleam@json:nullable(erlang:element(9, Params), fun encode_link_preview_options/1)},
    Reply_markup = {~"reply_markup", gleam@json:nullable(erlang:element(10, Params), fun encode_inline_keyboard_markup/1)},
    telega@internal@utils:json_object_filter_nulls([Chat_id, Message_id, Inline_message_id, Text, Parse_mode, Entities, Link_preview_options, Reply_markup, {~"rich_message", gleam@json:nullable(erlang:element(11, Params), fun encode_input_rich_message/1)}, {~"business_connection_id", gleam@json:nullable(erlang:element(2, Params), fun gleam@json:string/1)}]).

-spec encode_forward_message_parameters(telega@model@types:forward_message_parameters()) -> gleam@json:json().
encode_forward_message_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"from_chat_id", encode_int_or_string(erlang:element(3, Params))}, {~"message_id", gleam@json:int(erlang:element(4, Params))}, {~"disable_notification", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:bool/1)}, {~"message_thread_id", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:int/1)}, {~"protect_content", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:bool/1)}, {~"direct_messages_topic_id", gleam@json:nullable(erlang:element(8, Params), fun gleam@json:int/1)}, {~"video_start_timestamp", gleam@json:nullable(erlang:element(9, Params), fun gleam@json:int/1)}, {~"message_effect_id", gleam@json:nullable(erlang:element(10, Params), fun gleam@json:string/1)}, {~"suggested_post_parameters", gleam@json:nullable(erlang:element(11, Params), fun encode_suggested_post_parameters/1)}]).

-spec encode_forward_messages_parameters(telega@model@types:forward_messages_parameters()) -> gleam@json:json().
encode_forward_messages_parameters(Forward_messages_parameters) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Forward_messages_parameters))}, {~"message_thread_id", gleam@json:nullable(erlang:element(3, Forward_messages_parameters), fun gleam@json:int/1)}, {~"from_chat_id", encode_int_or_string(erlang:element(4, Forward_messages_parameters))}, {~"message_ids", gleam@json:array(erlang:element(5, Forward_messages_parameters), fun gleam@json:int/1)}, {~"disable_notification", gleam@json:nullable(erlang:element(6, Forward_messages_parameters), fun gleam@json:bool/1)}, {~"protect_content", gleam@json:nullable(erlang:element(7, Forward_messages_parameters), fun gleam@json:bool/1)}, {~"direct_messages_topic_id", gleam@json:nullable(erlang:element(8, Forward_messages_parameters), fun gleam@json:int/1)}]).

-spec encode_send_message_reply_markup_parameters(telega@model@types:send_message_reply_markup_parameters()) -> gleam@json:json().
encode_send_message_reply_markup_parameters(Params) ->
    case Params of
        {send_message_reply_inline_keyboard_markup_parameters, Inline_keyboard} ->
            encode_inline_keyboard_markup(Inline_keyboard);

        {send_message_reply_reply_keyboard_markup_parameters, Reply_keyboard} ->
            encode_reply_keyboard_markup(Reply_keyboard);

        {send_message_reply_remove_keyboard_markup_parameters, Remove_keyboard} ->
            encode_reply_keyboard_remove(Remove_keyboard);

        {send_message_reply_force_reply_markup_parameters, Force_reply} ->
            encode_force_reply(Force_reply)
    end.

-spec encode_send_dice_parameters(telega@model@types:send_dice_parameters()) -> gleam@json:json().
encode_send_dice_parameters(Params) ->
    Chat_id = {~"chat_id", encode_int_or_string(erlang:element(2, Params))},
    Message_thread_id = {~"message_thread_id", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:int/1)},
    Emoji = {~"emoji", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:string/1)},
    Disable_notification = {~"disable_notification", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:bool/1)},
    Protect_content = {~"protect_content", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:bool/1)},
    Reply_parameters = {~"reply_parameters", gleam@json:nullable(erlang:element(7, Params), fun encode_reply_parameters/1)},
    telega@internal@utils:json_object_filter_nulls([Chat_id, Message_thread_id, Emoji, Disable_notification, Protect_content, Reply_parameters, {~"business_connection_id", gleam@json:nullable(erlang:element(8, Params), fun gleam@json:string/1)}, {~"direct_messages_topic_id", gleam@json:nullable(erlang:element(9, Params), fun gleam@json:int/1)}, {~"allow_paid_broadcast", gleam@json:nullable(erlang:element(10, Params), fun gleam@json:bool/1)}, {~"message_effect_id", gleam@json:nullable(erlang:element(11, Params), fun gleam@json:string/1)}, {~"suggested_post_parameters", gleam@json:nullable(erlang:element(12, Params), fun encode_suggested_post_parameters/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(13, Params), fun encode_send_message_reply_markup_parameters/1)}]).

-spec encode_send_message_parameters(telega@model@types:send_message_parameters()) -> gleam@json:json().
encode_send_message_parameters(Send_message_parameters) ->
    Business_connection_id = {~"business_connection_id", gleam@json:nullable(erlang:element(2, Send_message_parameters), fun gleam@json:string/1)},
    Chat_id = {~"chat_id", encode_int_or_string(erlang:element(3, Send_message_parameters))},
    Message_thread_id = {~"message_thread_id", gleam@json:nullable(erlang:element(4, Send_message_parameters), fun gleam@json:int/1)},
    Text = {~"text", gleam@json:string(erlang:element(5, Send_message_parameters))},
    Parse_mode = {~"parse_mode", gleam@json:nullable(erlang:element(6, Send_message_parameters), fun gleam@json:string/1)},
    Entities = {~"entities", gleam@json:nullable(erlang:element(7, Send_message_parameters), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)},
    Link_preview_options = {~"link_preview_options", gleam@json:nullable(erlang:element(8, Send_message_parameters), fun encode_link_preview_options/1)},
    Disable_notification = {~"disable_notification", gleam@json:nullable(erlang:element(9, Send_message_parameters), fun gleam@json:bool/1)},
    Protect_content = {~"protect_content", gleam@json:nullable(erlang:element(10, Send_message_parameters), fun gleam@json:bool/1)},
    Reply_parameters = {~"reply_parameters", gleam@json:nullable(erlang:element(13, Send_message_parameters), fun encode_reply_parameters/1)},
    Reply_markup = {~"reply_markup", gleam@json:nullable(erlang:element(14, Send_message_parameters), fun encode_send_message_reply_markup_parameters/1)},
    Ephemeral_message_parameters = {~"ephemeral_message_parameters", gleam@json:nullable(erlang:element(15, Send_message_parameters), fun encode_ephemeral_message_parameters/1)},
    telega@internal@utils:json_object_filter_nulls([Business_connection_id, Chat_id, Message_thread_id, Text, Parse_mode, Entities, Link_preview_options, Disable_notification, Protect_content, Reply_parameters, Reply_markup, Ephemeral_message_parameters, {~"direct_messages_topic_id", gleam@json:nullable(erlang:element(16, Send_message_parameters), fun gleam@json:int/1)}, {~"suggested_post_parameters", gleam@json:nullable(erlang:element(17, Send_message_parameters), fun encode_suggested_post_parameters/1)}]).

-spec encode_set_chat_menu_button_parameters(telega@model@types:set_chat_menu_button_parameters()) -> gleam@json:json().
encode_set_chat_menu_button_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", gleam@json:nullable(erlang:element(2, Params), fun gleam@json:int/1)}, {~"menu_button", gleam@json:nullable(erlang:element(3, Params), fun encode_menu_button/1)}]).

-spec encode_set_webhook_parameters(telega@model@types:set_webhook_parameters()) -> gleam@json:json().
encode_set_webhook_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"url", gleam@json:string(erlang:element(2, Params))}, {~"max_connections", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"ip_address", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:string/1)}, {~"allowed_updates", gleam@json:nullable(erlang:element(6, Params), fun(_capture) ->
        gleam@json:array(_capture, fun gleam@json:string/1)
    end)}, {~"drop_pending_updates", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:bool/1)}, {~"secret_token", gleam@json:nullable(erlang:element(8, Params), fun gleam@json:string/1)}]).

-spec encode_get_updates_parameters(telega@model@types:get_updates_parameters()) -> gleam@json:json().
encode_get_updates_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"offset", gleam@json:nullable(erlang:element(2, Params), fun gleam@json:int/1)}, {~"limit", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:int/1)}, {~"timeout", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"allowed_updates", gleam@json:nullable(erlang:element(5, Params), fun(_capture) ->
        gleam@json:array(_capture, fun gleam@json:string/1)
    end)}]).

-spec encode_get_updates_parameters_as_query(telega@model@types:get_updates_parameters()) -> list({binary(), binary()}).
encode_get_updates_parameters_as_query(Params) ->
    Mut_query = [],
    Mut_query@1 = case erlang:element(2, Params) of
        {some, Offset} ->
            [{~"offset", erlang:integer_to_binary(Offset)} | Mut_query];

        none ->
            Mut_query
    end,
    Mut_query@2 = case erlang:element(3, Params) of
        {some, Limit} ->
            [{~"limit", erlang:integer_to_binary(Limit)} | Mut_query@1];

        none ->
            Mut_query@1
    end,
    Mut_query@3 = case erlang:element(4, Params) of
        {some, Timeout} ->
            [{~"timeout", erlang:integer_to_binary(Timeout)} | Mut_query@2];

        none ->
            Mut_query@2
    end,
    Mut_query@4 = case erlang:element(5, Params) of
        {some, Allowed_updates} ->
            [{~"allowed_updates", begin
                _pipe = gleam@json:array(Allowed_updates, fun gleam@json:string/1),
                gleam@json:to_string(_pipe)
            end} | Mut_query@3];

        none ->
            Mut_query@3
    end,
    lists:reverse(Mut_query@4).

-spec encode_copy_message_parameters(telega@model@types:copy_message_parameters()) -> gleam@json:json().
encode_copy_message_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"message_thread_id", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:int/1)}, {~"from_chat_id", encode_int_or_string(erlang:element(4, Params))}, {~"message_id", gleam@json:int(erlang:element(5, Params))}, {~"video_start_timestamp", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:int/1)}, {~"caption", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(8, Params), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(9, Params), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"show_caption_above_media", gleam@json:nullable(erlang:element(10, Params), fun gleam@json:bool/1)}, {~"disable_notification", gleam@json:nullable(erlang:element(11, Params), fun gleam@json:bool/1)}, {~"protect_content", gleam@json:nullable(erlang:element(12, Params), fun gleam@json:bool/1)}, {~"allow_paid_broadcast", gleam@json:nullable(erlang:element(13, Params), fun gleam@json:bool/1)}, {~"reply_parameters", gleam@json:nullable(erlang:element(14, Params), fun encode_reply_parameters/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(15, Params), fun encode_send_message_reply_markup_parameters/1)}, {~"direct_messages_topic_id", gleam@json:nullable(erlang:element(16, Params), fun gleam@json:int/1)}, {~"message_effect_id", gleam@json:nullable(erlang:element(17, Params), fun gleam@json:string/1)}, {~"suggested_post_parameters", gleam@json:nullable(erlang:element(18, Params), fun encode_suggested_post_parameters/1)}]).

-spec encode_copy_messages_parameters(telega@model@types:copy_messages_parameters()) -> gleam@json:json().
encode_copy_messages_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"message_thread_id", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:int/1)}, {~"from_chat_id", encode_int_or_string(erlang:element(4, Params))}, {~"message_ids", gleam@json:array(erlang:element(5, Params), fun gleam@json:int/1)}, {~"disable_notification", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:bool/1)}, {~"protect_content", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:bool/1)}, {~"remove_caption", gleam@json:nullable(erlang:element(8, Params), fun gleam@json:bool/1)}, {~"direct_messages_topic_id", gleam@json:nullable(erlang:element(9, Params), fun gleam@json:int/1)}]).

-spec encode_send_photo_parameters(telega@model@types:send_photo_parameters()) -> gleam@json:json().
encode_send_photo_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"business_connection_id", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}, {~"message_thread_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"photo", encode_file_or_string(erlang:element(5, Params))}, {~"caption", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(8, Params), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"show_caption_above_media", gleam@json:nullable(erlang:element(9, Params), fun gleam@json:bool/1)}, {~"has_spoiler", gleam@json:nullable(erlang:element(10, Params), fun gleam@json:bool/1)}, {~"disable_notification", gleam@json:nullable(erlang:element(11, Params), fun gleam@json:bool/1)}, {~"protect_content", gleam@json:nullable(erlang:element(12, Params), fun gleam@json:bool/1)}, {~"allow_paid_broadcast", gleam@json:nullable(erlang:element(13, Params), fun gleam@json:bool/1)}, {~"message_effect_id", gleam@json:nullable(erlang:element(14, Params), fun gleam@json:string/1)}, {~"reply_parameters", gleam@json:nullable(erlang:element(15, Params), fun encode_reply_parameters/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(16, Params), fun encode_send_message_reply_markup_parameters/1)}, {~"ephemeral_message_parameters", gleam@json:nullable(erlang:element(17, Params), fun encode_ephemeral_message_parameters/1)}, {~"direct_messages_topic_id", gleam@json:nullable(erlang:element(18, Params), fun gleam@json:int/1)}, {~"suggested_post_parameters", gleam@json:nullable(erlang:element(19, Params), fun encode_suggested_post_parameters/1)}]).

-spec encode_send_audio_parameters(telega@model@types:send_audio_parameters()) -> gleam@json:json().
encode_send_audio_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"business_connection_id", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}, {~"message_thread_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"audio", encode_file_or_string(erlang:element(5, Params))}, {~"caption", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(8, Params), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"duration", gleam@json:nullable(erlang:element(9, Params), fun gleam@json:int/1)}, {~"performer", gleam@json:nullable(erlang:element(10, Params), fun gleam@json:string/1)}, {~"title", gleam@json:nullable(erlang:element(11, Params), fun gleam@json:string/1)}, {~"thumbnail", gleam@json:nullable(erlang:element(12, Params), fun encode_file_or_string/1)}, {~"disable_notification", gleam@json:nullable(erlang:element(13, Params), fun gleam@json:bool/1)}, {~"protect_content", gleam@json:nullable(erlang:element(14, Params), fun gleam@json:bool/1)}, {~"allow_paid_broadcast", gleam@json:nullable(erlang:element(15, Params), fun gleam@json:bool/1)}, {~"message_effect_id", gleam@json:nullable(erlang:element(16, Params), fun gleam@json:string/1)}, {~"reply_parameters", gleam@json:nullable(erlang:element(17, Params), fun encode_reply_parameters/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(18, Params), fun encode_send_message_reply_markup_parameters/1)}, {~"ephemeral_message_parameters", gleam@json:nullable(erlang:element(19, Params), fun encode_ephemeral_message_parameters/1)}, {~"direct_messages_topic_id", gleam@json:nullable(erlang:element(20, Params), fun gleam@json:int/1)}, {~"suggested_post_parameters", gleam@json:nullable(erlang:element(21, Params), fun encode_suggested_post_parameters/1)}]).

-spec encode_send_document_parameters(telega@model@types:send_document_parameters()) -> gleam@json:json().
encode_send_document_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"business_connection_id", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}, {~"message_thread_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"document", encode_file_or_string(erlang:element(5, Params))}, {~"thumbnail", gleam@json:nullable(erlang:element(6, Params), fun encode_file_or_string/1)}, {~"caption", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(8, Params), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(9, Params), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"disable_content_type_detection", gleam@json:nullable(erlang:element(10, Params), fun gleam@json:bool/1)}, {~"disable_notification", gleam@json:nullable(erlang:element(11, Params), fun gleam@json:bool/1)}, {~"protect_content", gleam@json:nullable(erlang:element(12, Params), fun gleam@json:bool/1)}, {~"allow_paid_broadcast", gleam@json:nullable(erlang:element(13, Params), fun gleam@json:bool/1)}, {~"message_effect_id", gleam@json:nullable(erlang:element(14, Params), fun gleam@json:string/1)}, {~"reply_parameters", gleam@json:nullable(erlang:element(15, Params), fun encode_reply_parameters/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(16, Params), fun encode_send_message_reply_markup_parameters/1)}, {~"ephemeral_message_parameters", gleam@json:nullable(erlang:element(17, Params), fun encode_ephemeral_message_parameters/1)}, {~"direct_messages_topic_id", gleam@json:nullable(erlang:element(18, Params), fun gleam@json:int/1)}, {~"suggested_post_parameters", gleam@json:nullable(erlang:element(19, Params), fun encode_suggested_post_parameters/1)}]).

-spec encode_send_video_parameters(telega@model@types:send_video_parameters()) -> gleam@json:json().
encode_send_video_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"business_connection_id", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}, {~"message_thread_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"video", encode_file_or_string(erlang:element(5, Params))}, {~"duration", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:int/1)}, {~"width", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:int/1)}, {~"height", gleam@json:nullable(erlang:element(8, Params), fun gleam@json:int/1)}, {~"thumbnail", gleam@json:nullable(erlang:element(9, Params), fun encode_file_or_string/1)}, {~"cover", gleam@json:nullable(erlang:element(10, Params), fun encode_file_or_string/1)}, {~"start_timestamp", gleam@json:nullable(erlang:element(11, Params), fun gleam@json:int/1)}, {~"caption", gleam@json:nullable(erlang:element(12, Params), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(13, Params), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(14, Params), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"show_caption_above_media", gleam@json:nullable(erlang:element(15, Params), fun gleam@json:bool/1)}, {~"has_spoiler", gleam@json:nullable(erlang:element(16, Params), fun gleam@json:bool/1)}, {~"supports_streaming", gleam@json:nullable(erlang:element(17, Params), fun gleam@json:bool/1)}, {~"disable_notification", gleam@json:nullable(erlang:element(18, Params), fun gleam@json:bool/1)}, {~"protect_content", gleam@json:nullable(erlang:element(19, Params), fun gleam@json:bool/1)}, {~"allow_paid_broadcast", gleam@json:nullable(erlang:element(20, Params), fun gleam@json:bool/1)}, {~"message_effect_id", gleam@json:nullable(erlang:element(21, Params), fun gleam@json:string/1)}, {~"reply_parameters", gleam@json:nullable(erlang:element(22, Params), fun encode_reply_parameters/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(23, Params), fun encode_send_message_reply_markup_parameters/1)}, {~"ephemeral_message_parameters", gleam@json:nullable(erlang:element(24, Params), fun encode_ephemeral_message_parameters/1)}, {~"direct_messages_topic_id", gleam@json:nullable(erlang:element(25, Params), fun gleam@json:int/1)}, {~"suggested_post_parameters", gleam@json:nullable(erlang:element(26, Params), fun encode_suggested_post_parameters/1)}]).

-spec encode_send_animation_parameters(telega@model@types:send_animation_parameters()) -> gleam@json:json().
encode_send_animation_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"business_connection_id", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}, {~"message_thread_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"animation", encode_file_or_string(erlang:element(5, Params))}, {~"duration", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:int/1)}, {~"width", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:int/1)}, {~"height", gleam@json:nullable(erlang:element(8, Params), fun gleam@json:int/1)}, {~"thumbnail", gleam@json:nullable(erlang:element(9, Params), fun encode_file_or_string/1)}, {~"caption", gleam@json:nullable(erlang:element(10, Params), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(11, Params), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(12, Params), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"show_caption_above_media", gleam@json:nullable(erlang:element(13, Params), fun gleam@json:bool/1)}, {~"has_spoiler", gleam@json:nullable(erlang:element(14, Params), fun gleam@json:bool/1)}, {~"disable_notification", gleam@json:nullable(erlang:element(15, Params), fun gleam@json:bool/1)}, {~"protect_content", gleam@json:nullable(erlang:element(16, Params), fun gleam@json:bool/1)}, {~"allow_paid_broadcast", gleam@json:nullable(erlang:element(17, Params), fun gleam@json:bool/1)}, {~"message_effect_id", gleam@json:nullable(erlang:element(18, Params), fun gleam@json:string/1)}, {~"reply_parameters", gleam@json:nullable(erlang:element(19, Params), fun encode_reply_parameters/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(20, Params), fun encode_send_message_reply_markup_parameters/1)}, {~"ephemeral_message_parameters", gleam@json:nullable(erlang:element(21, Params), fun encode_ephemeral_message_parameters/1)}, {~"direct_messages_topic_id", gleam@json:nullable(erlang:element(22, Params), fun gleam@json:int/1)}, {~"suggested_post_parameters", gleam@json:nullable(erlang:element(23, Params), fun encode_suggested_post_parameters/1)}]).

-spec encode_send_voice_parameters(telega@model@types:send_voice_parameters()) -> gleam@json:json().
encode_send_voice_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"business_connection_id", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}, {~"message_thread_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"voice", encode_file_or_string(erlang:element(5, Params))}, {~"caption", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(8, Params), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"duration", gleam@json:nullable(erlang:element(9, Params), fun gleam@json:int/1)}, {~"disable_notification", gleam@json:nullable(erlang:element(10, Params), fun gleam@json:bool/1)}, {~"protect_content", gleam@json:nullable(erlang:element(11, Params), fun gleam@json:bool/1)}, {~"allow_paid_broadcast", gleam@json:nullable(erlang:element(12, Params), fun gleam@json:bool/1)}, {~"message_effect_id", gleam@json:nullable(erlang:element(13, Params), fun gleam@json:string/1)}, {~"reply_parameters", gleam@json:nullable(erlang:element(14, Params), fun encode_reply_parameters/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(15, Params), fun encode_send_message_reply_markup_parameters/1)}, {~"ephemeral_message_parameters", gleam@json:nullable(erlang:element(16, Params), fun encode_ephemeral_message_parameters/1)}, {~"direct_messages_topic_id", gleam@json:nullable(erlang:element(17, Params), fun gleam@json:int/1)}, {~"suggested_post_parameters", gleam@json:nullable(erlang:element(18, Params), fun encode_suggested_post_parameters/1)}]).

-spec encode_send_video_note_parameters(telega@model@types:send_video_note_parameters()) -> gleam@json:json().
encode_send_video_note_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"business_connection_id", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}, {~"message_thread_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"video_note", encode_file_or_string(erlang:element(5, Params))}, {~"duration", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:int/1)}, {~"length", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:int/1)}, {~"thumbnail", gleam@json:nullable(erlang:element(8, Params), fun encode_file_or_string/1)}, {~"disable_notification", gleam@json:nullable(erlang:element(9, Params), fun gleam@json:bool/1)}, {~"protect_content", gleam@json:nullable(erlang:element(10, Params), fun gleam@json:bool/1)}, {~"allow_paid_broadcast", gleam@json:nullable(erlang:element(11, Params), fun gleam@json:bool/1)}, {~"message_effect_id", gleam@json:nullable(erlang:element(12, Params), fun gleam@json:string/1)}, {~"reply_parameters", gleam@json:nullable(erlang:element(13, Params), fun encode_reply_parameters/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(14, Params), fun encode_send_message_reply_markup_parameters/1)}, {~"ephemeral_message_parameters", gleam@json:nullable(erlang:element(15, Params), fun encode_ephemeral_message_parameters/1)}, {~"direct_messages_topic_id", gleam@json:nullable(erlang:element(16, Params), fun gleam@json:int/1)}, {~"suggested_post_parameters", gleam@json:nullable(erlang:element(17, Params), fun encode_suggested_post_parameters/1)}]).

-spec encode_send_media_group_parameters(telega@model@types:send_media_group_parameters()) -> gleam@json:json().
encode_send_media_group_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"business_connection_id", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}, {~"message_thread_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"media", gleam@json:array(erlang:element(5, Params), fun encode_input_media/1)}, {~"disable_notification", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:bool/1)}, {~"protect_content", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:bool/1)}, {~"allow_paid_broadcast", gleam@json:nullable(erlang:element(8, Params), fun gleam@json:bool/1)}, {~"message_effect_id", gleam@json:nullable(erlang:element(9, Params), fun gleam@json:string/1)}, {~"reply_parameters", gleam@json:nullable(erlang:element(10, Params), fun encode_reply_parameters/1)}, {~"direct_messages_topic_id", gleam@json:nullable(erlang:element(11, Params), fun gleam@json:int/1)}]).

-spec encode_send_location_parameters(telega@model@types:send_location_parameters()) -> gleam@json:json().
encode_send_location_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"business_connection_id", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}, {~"message_thread_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"latitude", gleam@json:float(erlang:element(5, Params))}, {~"longitude", gleam@json:float(erlang:element(6, Params))}, {~"horizontal_accuracy", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:float/1)}, {~"live_period", gleam@json:nullable(erlang:element(8, Params), fun gleam@json:int/1)}, {~"heading", gleam@json:nullable(erlang:element(9, Params), fun gleam@json:int/1)}, {~"proximity_alert_radius", gleam@json:nullable(erlang:element(10, Params), fun gleam@json:int/1)}, {~"disable_notification", gleam@json:nullable(erlang:element(11, Params), fun gleam@json:bool/1)}, {~"protect_content", gleam@json:nullable(erlang:element(12, Params), fun gleam@json:bool/1)}, {~"allow_paid_broadcast", gleam@json:nullable(erlang:element(13, Params), fun gleam@json:bool/1)}, {~"message_effect_id", gleam@json:nullable(erlang:element(14, Params), fun gleam@json:string/1)}, {~"reply_parameters", gleam@json:nullable(erlang:element(15, Params), fun encode_reply_parameters/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(16, Params), fun encode_send_message_reply_markup_parameters/1)}, {~"ephemeral_message_parameters", gleam@json:nullable(erlang:element(17, Params), fun encode_ephemeral_message_parameters/1)}, {~"direct_messages_topic_id", gleam@json:nullable(erlang:element(18, Params), fun gleam@json:int/1)}, {~"suggested_post_parameters", gleam@json:nullable(erlang:element(19, Params), fun encode_suggested_post_parameters/1)}]).

-spec encode_send_venue_parameters(telega@model@types:send_venue_parameters()) -> gleam@json:json().
encode_send_venue_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"business_connection_id", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}, {~"message_thread_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"latitude", gleam@json:float(erlang:element(5, Params))}, {~"longitude", gleam@json:float(erlang:element(6, Params))}, {~"title", gleam@json:string(erlang:element(7, Params))}, {~"address", gleam@json:string(erlang:element(8, Params))}, {~"foursquare_id", gleam@json:nullable(erlang:element(9, Params), fun gleam@json:string/1)}, {~"foursquare_type", gleam@json:nullable(erlang:element(10, Params), fun gleam@json:string/1)}, {~"google_place_id", gleam@json:nullable(erlang:element(11, Params), fun gleam@json:string/1)}, {~"google_place_type", gleam@json:nullable(erlang:element(12, Params), fun gleam@json:string/1)}, {~"disable_notification", gleam@json:nullable(erlang:element(13, Params), fun gleam@json:bool/1)}, {~"protect_content", gleam@json:nullable(erlang:element(14, Params), fun gleam@json:bool/1)}, {~"allow_paid_broadcast", gleam@json:nullable(erlang:element(15, Params), fun gleam@json:bool/1)}, {~"message_effect_id", gleam@json:nullable(erlang:element(16, Params), fun gleam@json:string/1)}, {~"reply_parameters", gleam@json:nullable(erlang:element(17, Params), fun encode_reply_parameters/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(18, Params), fun encode_send_message_reply_markup_parameters/1)}, {~"ephemeral_message_parameters", gleam@json:nullable(erlang:element(19, Params), fun encode_ephemeral_message_parameters/1)}, {~"direct_messages_topic_id", gleam@json:nullable(erlang:element(20, Params), fun gleam@json:int/1)}, {~"suggested_post_parameters", gleam@json:nullable(erlang:element(21, Params), fun encode_suggested_post_parameters/1)}]).

-spec encode_send_contact_parameters(telega@model@types:send_contact_parameters()) -> gleam@json:json().
encode_send_contact_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"business_connection_id", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}, {~"message_thread_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"phone_number", gleam@json:string(erlang:element(5, Params))}, {~"first_name", gleam@json:string(erlang:element(6, Params))}, {~"last_name", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:string/1)}, {~"vcard", gleam@json:nullable(erlang:element(8, Params), fun gleam@json:string/1)}, {~"disable_notification", gleam@json:nullable(erlang:element(9, Params), fun gleam@json:bool/1)}, {~"protect_content", gleam@json:nullable(erlang:element(10, Params), fun gleam@json:bool/1)}, {~"allow_paid_broadcast", gleam@json:nullable(erlang:element(11, Params), fun gleam@json:bool/1)}, {~"message_effect_id", gleam@json:nullable(erlang:element(12, Params), fun gleam@json:string/1)}, {~"reply_parameters", gleam@json:nullable(erlang:element(13, Params), fun encode_reply_parameters/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(14, Params), fun encode_send_message_reply_markup_parameters/1)}, {~"ephemeral_message_parameters", gleam@json:nullable(erlang:element(15, Params), fun encode_ephemeral_message_parameters/1)}, {~"direct_messages_topic_id", gleam@json:nullable(erlang:element(16, Params), fun gleam@json:int/1)}, {~"suggested_post_parameters", gleam@json:nullable(erlang:element(17, Params), fun encode_suggested_post_parameters/1)}]).

-spec encode_send_poll_parameters(telega@model@types:send_poll_parameters()) -> gleam@json:json().
encode_send_poll_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"business_connection_id", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}, {~"message_thread_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"question", gleam@json:string(erlang:element(5, Params))}, {~"question_parse_mode", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:string/1)}, {~"question_entities", gleam@json:nullable(erlang:element(7, Params), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"options", gleam@json:array(erlang:element(8, Params), fun gleam@json:string/1)}, {~"is_anonymous", gleam@json:nullable(erlang:element(9, Params), fun gleam@json:bool/1)}, {~"type", gleam@json:nullable(erlang:element(10, Params), fun gleam@json:string/1)}, {~"allows_multiple_answers", gleam@json:nullable(erlang:element(11, Params), fun gleam@json:bool/1)}, {~"allows_revoting", gleam@json:nullable(erlang:element(12, Params), fun gleam@json:bool/1)}, {~"members_only", gleam@json:nullable(erlang:element(13, Params), fun gleam@json:bool/1)}, {~"country_codes", gleam@json:nullable(erlang:element(14, Params), fun(_capture) ->
        gleam@json:array(_capture, fun gleam@json:string/1)
    end)}, {~"correct_option_ids", gleam@json:nullable(erlang:element(15, Params), fun(_capture) ->
        gleam@json:array(_capture, fun gleam@json:int/1)
    end)}, {~"explanation", gleam@json:nullable(erlang:element(16, Params), fun gleam@json:string/1)}, {~"explanation_parse_mode", gleam@json:nullable(erlang:element(17, Params), fun gleam@json:string/1)}, {~"explanation_entities", gleam@json:nullable(erlang:element(18, Params), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"explanation_media", gleam@json:nullable(erlang:element(19, Params), fun encode_input_poll_media/1)}, {~"media", gleam@json:nullable(erlang:element(20, Params), fun encode_input_poll_media/1)}, {~"open_period", gleam@json:nullable(erlang:element(21, Params), fun gleam@json:int/1)}, {~"close_date", gleam@json:nullable(erlang:element(22, Params), fun gleam@json:int/1)}, {~"is_closed", gleam@json:nullable(erlang:element(23, Params), fun gleam@json:bool/1)}, {~"shuffle_options", gleam@json:nullable(erlang:element(24, Params), fun gleam@json:bool/1)}, {~"allow_adding_options", gleam@json:nullable(erlang:element(25, Params), fun gleam@json:bool/1)}, {~"hide_results_until_closes", gleam@json:nullable(erlang:element(26, Params), fun gleam@json:bool/1)}, {~"description", gleam@json:nullable(erlang:element(27, Params), fun gleam@json:string/1)}, {~"description_parse_mode", gleam@json:nullable(erlang:element(28, Params), fun gleam@json:string/1)}, {~"description_entities", gleam@json:nullable(erlang:element(29, Params), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"disable_notification", gleam@json:nullable(erlang:element(30, Params), fun gleam@json:bool/1)}, {~"protect_content", gleam@json:nullable(erlang:element(31, Params), fun gleam@json:bool/1)}, {~"allow_paid_broadcast", gleam@json:nullable(erlang:element(32, Params), fun gleam@json:bool/1)}, {~"message_effect_id", gleam@json:nullable(erlang:element(33, Params), fun gleam@json:string/1)}, {~"reply_parameters", gleam@json:nullable(erlang:element(34, Params), fun encode_reply_parameters/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(35, Params), fun encode_send_message_reply_markup_parameters/1)}]).

-spec encode_chat_action(telega@model@types:chat_action()) -> binary().
encode_chat_action(Action) ->
    case Action of
        typing ->
            ~"typing";

        upload_photo ->
            ~"upload_photo";

        record_video ->
            ~"record_video";

        upload_video ->
            ~"upload_video";

        record_voice ->
            ~"record_voice";

        upload_voice ->
            ~"upload_voice";

        upload_document ->
            ~"upload_document";

        choose_sticker ->
            ~"choose_sticker";

        find_location ->
            ~"find_location";

        record_video_note ->
            ~"record_video_note";

        upload_video_note ->
            ~"upload_video_note"
    end.

-spec encode_send_chat_action_parameters(telega@model@types:send_chat_action_parameters()) -> gleam@json:json().
encode_send_chat_action_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"business_connection_id", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}, {~"message_thread_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"action", gleam@json:string(encode_chat_action(erlang:element(5, Params)))}]).

-spec encode_send_invoice_parameters(telega@model@types:send_invoice_parameters()) -> gleam@json:json().
encode_send_invoice_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"message_thread_id", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:int/1)}, {~"title", gleam@json:string(erlang:element(4, Params))}, {~"description", gleam@json:string(erlang:element(5, Params))}, {~"payload", gleam@json:string(erlang:element(6, Params))}, {~"provider_token", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:string/1)}, {~"currency", gleam@json:string(erlang:element(8, Params))}, {~"prices", gleam@json:array(erlang:element(9, Params), fun encode_labeled_price/1)}, {~"max_tip_amount", gleam@json:nullable(erlang:element(10, Params), fun gleam@json:int/1)}, {~"suggested_tip_amounts", gleam@json:nullable(erlang:element(11, Params), fun(_capture) ->
        gleam@json:array(_capture, fun gleam@json:int/1)
    end)}, {~"start_parameter", gleam@json:nullable(erlang:element(12, Params), fun gleam@json:string/1)}, {~"provider_data", gleam@json:nullable(erlang:element(13, Params), fun gleam@json:string/1)}, {~"photo_url", gleam@json:nullable(erlang:element(14, Params), fun gleam@json:string/1)}, {~"photo_size", gleam@json:nullable(erlang:element(15, Params), fun gleam@json:int/1)}, {~"photo_width", gleam@json:nullable(erlang:element(16, Params), fun gleam@json:int/1)}, {~"photo_height", gleam@json:nullable(erlang:element(17, Params), fun gleam@json:int/1)}, {~"need_name", gleam@json:nullable(erlang:element(18, Params), fun gleam@json:bool/1)}, {~"need_phone_number", gleam@json:nullable(erlang:element(19, Params), fun gleam@json:bool/1)}, {~"need_email", gleam@json:nullable(erlang:element(20, Params), fun gleam@json:bool/1)}, {~"need_shipping_address", gleam@json:nullable(erlang:element(21, Params), fun gleam@json:bool/1)}, {~"send_phone_number_to_provider", gleam@json:nullable(erlang:element(22, Params), fun gleam@json:bool/1)}, {~"send_email_to_provider", gleam@json:nullable(erlang:element(23, Params), fun gleam@json:bool/1)}, {~"is_flexible", gleam@json:nullable(erlang:element(24, Params), fun gleam@json:bool/1)}, {~"disable_notification", gleam@json:nullable(erlang:element(25, Params), fun gleam@json:bool/1)}, {~"protect_content", gleam@json:nullable(erlang:element(26, Params), fun gleam@json:bool/1)}, {~"allow_paid_broadcast", gleam@json:nullable(erlang:element(27, Params), fun gleam@json:bool/1)}, {~"message_effect_id", gleam@json:nullable(erlang:element(28, Params), fun gleam@json:string/1)}, {~"reply_parameters", gleam@json:nullable(erlang:element(29, Params), fun encode_reply_parameters/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(30, Params), fun encode_inline_keyboard_markup/1)}, {~"direct_messages_topic_id", gleam@json:nullable(erlang:element(31, Params), fun gleam@json:int/1)}, {~"suggested_post_parameters", gleam@json:nullable(erlang:element(32, Params), fun encode_suggested_post_parameters/1)}]).

-spec encode_create_invoice_link_parameters(telega@model@types:create_invoice_link_parameters()) -> gleam@json:json().
encode_create_invoice_link_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:nullable(erlang:element(2, Params), fun gleam@json:string/1)}, {~"title", gleam@json:string(erlang:element(3, Params))}, {~"description", gleam@json:string(erlang:element(4, Params))}, {~"payload", gleam@json:string(erlang:element(5, Params))}, {~"provider_token", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:string/1)}, {~"currency", gleam@json:string(erlang:element(7, Params))}, {~"prices", gleam@json:array(erlang:element(8, Params), fun encode_labeled_price/1)}, {~"subscription_period", gleam@json:nullable(erlang:element(9, Params), fun gleam@json:int/1)}, {~"max_tip_amount", gleam@json:nullable(erlang:element(10, Params), fun gleam@json:int/1)}, {~"suggested_tip_amounts", gleam@json:nullable(erlang:element(11, Params), fun(_capture) ->
        gleam@json:array(_capture, fun gleam@json:int/1)
    end)}, {~"provider_data", gleam@json:nullable(erlang:element(12, Params), fun gleam@json:string/1)}, {~"photo_url", gleam@json:nullable(erlang:element(13, Params), fun gleam@json:string/1)}, {~"photo_size", gleam@json:nullable(erlang:element(14, Params), fun gleam@json:int/1)}, {~"photo_width", gleam@json:nullable(erlang:element(15, Params), fun gleam@json:int/1)}, {~"photo_height", gleam@json:nullable(erlang:element(16, Params), fun gleam@json:int/1)}, {~"need_name", gleam@json:nullable(erlang:element(17, Params), fun gleam@json:bool/1)}, {~"need_phone_number", gleam@json:nullable(erlang:element(18, Params), fun gleam@json:bool/1)}, {~"need_email", gleam@json:nullable(erlang:element(19, Params), fun gleam@json:bool/1)}, {~"need_shipping_address", gleam@json:nullable(erlang:element(20, Params), fun gleam@json:bool/1)}, {~"send_phone_number_to_provider", gleam@json:nullable(erlang:element(21, Params), fun gleam@json:bool/1)}, {~"send_email_to_provider", gleam@json:nullable(erlang:element(22, Params), fun gleam@json:bool/1)}, {~"is_flexible", gleam@json:nullable(erlang:element(23, Params), fun gleam@json:bool/1)}]).

-spec encode_send_sticker_parameters(telega@model@types:send_sticker_parameters()) -> gleam@json:json().
encode_send_sticker_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"business_connection_id", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}, {~"message_thread_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"sticker", encode_file_or_string(erlang:element(5, Params))}, {~"emoji", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:string/1)}, {~"disable_notification", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:bool/1)}, {~"protect_content", gleam@json:nullable(erlang:element(8, Params), fun gleam@json:bool/1)}, {~"allow_paid_broadcast", gleam@json:nullable(erlang:element(9, Params), fun gleam@json:bool/1)}, {~"message_effect_id", gleam@json:nullable(erlang:element(10, Params), fun gleam@json:string/1)}, {~"reply_parameters", gleam@json:nullable(erlang:element(11, Params), fun encode_reply_parameters/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(12, Params), fun encode_send_message_reply_markup_parameters/1)}, {~"ephemeral_message_parameters", gleam@json:nullable(erlang:element(13, Params), fun encode_ephemeral_message_parameters/1)}, {~"direct_messages_topic_id", gleam@json:nullable(erlang:element(14, Params), fun gleam@json:int/1)}, {~"suggested_post_parameters", gleam@json:nullable(erlang:element(15, Params), fun encode_suggested_post_parameters/1)}]).

-spec encode_get_sticker_set_parameters(telega@model@types:get_sticker_set_parameters()) -> gleam@json:json().
encode_get_sticker_set_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"name", gleam@json:string(erlang:element(2, Params))}]).

-spec encode_set_message_reaction_parameters(telega@model@types:set_message_reaction_parameters()) -> gleam@json:json().
encode_set_message_reaction_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"message_id", gleam@json:int(erlang:element(3, Params))}, {~"reaction", gleam@json:nullable(erlang:element(4, Params), fun(_capture) ->
        gleam@json:array(_capture, fun encode_reaction_type/1)
    end)}, {~"is_big", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:bool/1)}]).

-spec encode_get_user_profile_photos_parameters(telega@model@types:get_user_profile_photos_parameters()) -> gleam@json:json().
encode_get_user_profile_photos_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"user_id", gleam@json:int(erlang:element(2, Params))}, {~"offset", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:int/1)}, {~"limit", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}]).

-spec encode_get_user_profile_audios_parameters(telega@model@types:get_user_profile_audios_parameters()) -> gleam@json:json().
encode_get_user_profile_audios_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"user_id", gleam@json:int(erlang:element(2, Params))}, {~"offset", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:int/1)}, {~"limit", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}]).

-spec encode_set_my_profile_photo_parameters(telega@model@types:set_my_profile_photo_parameters()) -> gleam@json:json().
encode_set_my_profile_photo_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"photo", encode_input_profile_photo(erlang:element(2, Params))}]).

-spec encode_edit_message_caption_parameters(telega@model@types:edit_message_caption_parameters()) -> gleam@json:json().
encode_edit_message_caption_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:nullable(erlang:element(2, Params), fun gleam@json:string/1)}, {~"chat_id", gleam@json:nullable(erlang:element(3, Params), fun encode_int_or_string/1)}, {~"message_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"inline_message_id", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:string/1)}, {~"caption", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(8, Params), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"show_caption_above_media", gleam@json:nullable(erlang:element(9, Params), fun gleam@json:bool/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(10, Params), fun encode_inline_keyboard_markup/1)}]).

-spec encode_edit_message_media_parameters(telega@model@types:edit_message_media_parameters()) -> gleam@json:json().
encode_edit_message_media_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:nullable(erlang:element(2, Params), fun gleam@json:string/1)}, {~"chat_id", gleam@json:nullable(erlang:element(3, Params), fun encode_int_or_string/1)}, {~"message_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"inline_message_id", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:string/1)}, {~"media", encode_input_media(erlang:element(6, Params))}, {~"reply_markup", gleam@json:nullable(erlang:element(7, Params), fun encode_inline_keyboard_markup/1)}]).

-spec encode_edit_message_live_location_parameters(telega@model@types:edit_message_live_location_parameters()) -> gleam@json:json().
encode_edit_message_live_location_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:nullable(erlang:element(2, Params), fun gleam@json:string/1)}, {~"chat_id", gleam@json:nullable(erlang:element(3, Params), fun encode_int_or_string/1)}, {~"message_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"inline_message_id", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:string/1)}, {~"latitude", gleam@json:float(erlang:element(6, Params))}, {~"longitude", gleam@json:float(erlang:element(7, Params))}, {~"live_period", gleam@json:nullable(erlang:element(8, Params), fun gleam@json:int/1)}, {~"horizontal_accuracy", gleam@json:nullable(erlang:element(9, Params), fun gleam@json:float/1)}, {~"heading", gleam@json:nullable(erlang:element(10, Params), fun gleam@json:int/1)}, {~"proximity_alert_radius", gleam@json:nullable(erlang:element(11, Params), fun gleam@json:int/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(12, Params), fun encode_inline_keyboard_markup/1)}]).

-spec encode_stop_message_live_location_parameters(telega@model@types:stop_message_live_location_parameters()) -> gleam@json:json().
encode_stop_message_live_location_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:nullable(erlang:element(2, Params), fun gleam@json:string/1)}, {~"chat_id", gleam@json:nullable(erlang:element(3, Params), fun encode_int_or_string/1)}, {~"message_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"inline_message_id", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:string/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(6, Params), fun encode_inline_keyboard_markup/1)}]).

-spec encode_edit_message_reply_markup_parameters(telega@model@types:edit_message_reply_markup_parameters()) -> gleam@json:json().
encode_edit_message_reply_markup_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:nullable(erlang:element(2, Params), fun gleam@json:string/1)}, {~"chat_id", gleam@json:nullable(erlang:element(3, Params), fun encode_int_or_string/1)}, {~"message_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"inline_message_id", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:string/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(6, Params), fun encode_inline_keyboard_markup/1)}]).

-spec encode_stop_poll_parameters(telega@model@types:stop_poll_parameters()) -> gleam@json:json().
encode_stop_poll_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:nullable(erlang:element(2, Params), fun gleam@json:string/1)}, {~"chat_id", encode_int_or_string(erlang:element(3, Params))}, {~"message_id", gleam@json:int(erlang:element(4, Params))}, {~"reply_markup", gleam@json:nullable(erlang:element(5, Params), fun encode_inline_keyboard_markup/1)}]).

-spec encode_delete_message_parameters(telega@model@types:delete_message_parameters()) -> gleam@json:json().
encode_delete_message_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"message_id", gleam@json:int(erlang:element(3, Params))}]).

-spec encode_delete_messages_parameters(telega@model@types:delete_messages_parameters()) -> gleam@json:json().
encode_delete_messages_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"message_ids", gleam@json:array(erlang:element(3, Params), fun gleam@json:int/1)}]).

-spec encode_ban_chat_member_parameters(telega@model@types:ban_chat_member_parameters()) -> gleam@json:json().
encode_ban_chat_member_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"user_id", gleam@json:int(erlang:element(3, Params))}, {~"until_date", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"revoke_messages", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:bool/1)}]).

-spec encode_unban_chat_member_parameters(telega@model@types:unban_chat_member_parameters()) -> gleam@json:json().
encode_unban_chat_member_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"user_id", gleam@json:int(erlang:element(3, Params))}, {~"only_if_banned", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:bool/1)}]).

-spec encode_restrict_chat_member_parameters(telega@model@types:restrict_chat_member_parameters()) -> gleam@json:json().
encode_restrict_chat_member_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"user_id", gleam@json:int(erlang:element(3, Params))}, {~"permissions", encode_chat_permissions(erlang:element(4, Params))}, {~"until_date", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:int/1)}, {~"use_independent_chat_permissions", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:bool/1)}]).

-spec encode_promote_chat_member_parameters(telega@model@types:promote_chat_member_parameters()) -> gleam@json:json().
encode_promote_chat_member_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"user_id", gleam@json:int(erlang:element(3, Params))}, {~"is_anonymous", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:bool/1)}, {~"can_manage_chat", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:bool/1)}, {~"can_delete_messages", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:bool/1)}, {~"can_manage_video_chats", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:bool/1)}, {~"can_restrict_members", gleam@json:nullable(erlang:element(8, Params), fun gleam@json:bool/1)}, {~"can_promote_members", gleam@json:nullable(erlang:element(9, Params), fun gleam@json:bool/1)}, {~"can_change_info", gleam@json:nullable(erlang:element(10, Params), fun gleam@json:bool/1)}, {~"can_invite_users", gleam@json:nullable(erlang:element(11, Params), fun gleam@json:bool/1)}, {~"can_post_stories", gleam@json:nullable(erlang:element(12, Params), fun gleam@json:bool/1)}, {~"can_edit_stories", gleam@json:nullable(erlang:element(13, Params), fun gleam@json:bool/1)}, {~"can_delete_stories", gleam@json:nullable(erlang:element(14, Params), fun gleam@json:bool/1)}, {~"can_post_messages", gleam@json:nullable(erlang:element(15, Params), fun gleam@json:bool/1)}, {~"can_edit_messages", gleam@json:nullable(erlang:element(16, Params), fun gleam@json:bool/1)}, {~"can_pin_messages", gleam@json:nullable(erlang:element(17, Params), fun gleam@json:bool/1)}, {~"can_manage_topics", gleam@json:nullable(erlang:element(18, Params), fun gleam@json:bool/1)}, {~"can_send_welcome_messages", gleam@json:nullable(erlang:element(19, Params), fun gleam@json:bool/1)}, {~"can_manage_direct_messages", gleam@json:nullable(erlang:element(20, Params), fun gleam@json:bool/1)}, {~"can_manage_tags", gleam@json:nullable(erlang:element(21, Params), fun gleam@json:bool/1)}]).

-spec encode_set_chat_administrator_custom_title_parameters(telega@model@types:set_chat_administrator_custom_title_parameters()) -> gleam@json:json().
encode_set_chat_administrator_custom_title_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"user_id", gleam@json:int(erlang:element(3, Params))}, {~"custom_title", gleam@json:string(erlang:element(4, Params))}]).

-spec encode_ban_chat_sender_chat_parameters(telega@model@types:ban_chat_sender_chat_parameters()) -> gleam@json:json().
encode_ban_chat_sender_chat_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"sender_chat_id", gleam@json:int(erlang:element(3, Params))}]).

-spec encode_unban_chat_sender_chat_parameters(telega@model@types:unban_chat_sender_chat_parameters()) -> gleam@json:json().
encode_unban_chat_sender_chat_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"sender_chat_id", gleam@json:int(erlang:element(3, Params))}]).

-spec encode_set_chat_permissions_parameters(telega@model@types:set_chat_permissions_parameters()) -> gleam@json:json().
encode_set_chat_permissions_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"permissions", encode_chat_permissions(erlang:element(3, Params))}, {~"use_independent_chat_permissions", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:bool/1)}]).

-spec encode_export_chat_invite_link_parameters(telega@model@types:export_chat_invite_link_parameters()) -> gleam@json:json().
encode_export_chat_invite_link_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}]).

-spec encode_create_chat_invite_link_parameters(telega@model@types:create_chat_invite_link_parameters()) -> gleam@json:json().
encode_create_chat_invite_link_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"name", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}, {~"member_limit", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"expire_date", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:int/1)}, {~"creates_join_request", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:bool/1)}]).

-spec encode_edit_chat_invite_link_parameters(telega@model@types:edit_chat_invite_link_parameters()) -> gleam@json:json().
encode_edit_chat_invite_link_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"invite_link", gleam@json:string(erlang:element(3, Params))}, {~"name", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:string/1)}, {~"member_limit", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:int/1)}, {~"expire_date", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:int/1)}, {~"creates_join_request", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:bool/1)}]).

-spec encode_create_chat_subscription_invite_link_parameters(telega@model@types:create_chat_subscription_invite_link_parameters()) -> gleam@json:json().
encode_create_chat_subscription_invite_link_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"name", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}, {~"subscription_period", gleam@json:int(erlang:element(4, Params))}, {~"subscription_price", gleam@json:int(erlang:element(5, Params))}]).

-spec encode_edit_chat_subscription_invite_link_parameters(telega@model@types:edit_chat_subscription_invite_link_parameters()) -> gleam@json:json().
encode_edit_chat_subscription_invite_link_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"invite_link", gleam@json:string(erlang:element(3, Params))}, {~"name", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:string/1)}]).

-spec encode_revoke_chat_invite_link_parameters(telega@model@types:revoke_chat_invite_link_parameters()) -> gleam@json:json().
encode_revoke_chat_invite_link_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"invite_link", gleam@json:string(erlang:element(3, Params))}]).

-spec encode_approve_chat_join_request_parameters(telega@model@types:approve_chat_join_request_parameters()) -> gleam@json:json().
encode_approve_chat_join_request_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"user_id", gleam@json:int(erlang:element(3, Params))}]).

-spec encode_decline_chat_join_request_parameters(telega@model@types:decline_chat_join_request_parameters()) -> gleam@json:json().
encode_decline_chat_join_request_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"user_id", gleam@json:int(erlang:element(3, Params))}]).

-spec encode_set_chat_photo_parameters(telega@model@types:set_chat_photo_parameters()) -> gleam@json:json().
encode_set_chat_photo_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"photo", encode_file(erlang:element(3, Params))}]).

-spec encode_delete_chat_photo_parameters(telega@model@types:delete_chat_photo_parameters()) -> gleam@json:json().
encode_delete_chat_photo_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}]).

-spec encode_set_chat_title_parameters(telega@model@types:set_chat_title_parameters()) -> gleam@json:json().
encode_set_chat_title_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"title", gleam@json:string(erlang:element(3, Params))}]).

-spec encode_set_chat_description_parameters(telega@model@types:set_chat_description_parameters()) -> gleam@json:json().
encode_set_chat_description_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"description", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}]).

-spec encode_pin_chat_message_parameters(telega@model@types:pin_chat_message_parameters()) -> gleam@json:json().
encode_pin_chat_message_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"message_id", gleam@json:int(erlang:element(3, Params))}, {~"business_connection_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:string/1)}, {~"disable_notification", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:bool/1)}]).

-spec encode_unpin_chat_message_parameters(telega@model@types:unpin_chat_message_parameters()) -> gleam@json:json().
encode_unpin_chat_message_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"message_id", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:int/1)}, {~"business_connection_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:string/1)}]).

-spec encode_unpin_all_chat_messages_parameters(telega@model@types:unpin_all_chat_messages_parameters()) -> gleam@json:json().
encode_unpin_all_chat_messages_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}]).

-spec encode_leave_chat_parameters(telega@model@types:leave_chat_parameters()) -> gleam@json:json().
encode_leave_chat_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}]).

-spec encode_get_chat_administrators_parameters(telega@model@types:get_chat_administrators_parameters()) -> gleam@json:json().
encode_get_chat_administrators_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"return_bots", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:bool/1)}]).

-spec encode_get_chat_member_count_parameters(telega@model@types:get_chat_member_count_parameters()) -> gleam@json:json().
encode_get_chat_member_count_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}]).

-spec encode_get_chat_member_parameters(telega@model@types:get_chat_member_parameters()) -> gleam@json:json().
encode_get_chat_member_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"user_id", gleam@json:int(erlang:element(3, Params))}]).

-spec encode_set_chat_sticker_set_parameters(telega@model@types:set_chat_sticker_set_parameters()) -> gleam@json:json().
encode_set_chat_sticker_set_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"sticker_set_name", gleam@json:string(erlang:element(3, Params))}]).

-spec encode_delete_chat_sticker_set_parameters(telega@model@types:delete_chat_sticker_set_parameters()) -> gleam@json:json().
encode_delete_chat_sticker_set_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}]).

-spec encode_create_forum_topic_parameters(telega@model@types:create_forum_topic_parameters()) -> gleam@json:json().
encode_create_forum_topic_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"name", gleam@json:string(erlang:element(3, Params))}, {~"icon_color", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"icon_custom_emoji_id", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:string/1)}]).

-spec encode_edit_forum_topic_parameters(telega@model@types:edit_forum_topic_parameters()) -> gleam@json:json().
encode_edit_forum_topic_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"message_thread_id", gleam@json:int(erlang:element(3, Params))}, {~"name", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:string/1)}, {~"icon_custom_emoji_id", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:string/1)}]).

-spec encode_close_forum_topic_parameters(telega@model@types:close_forum_topic_parameters()) -> gleam@json:json().
encode_close_forum_topic_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"message_thread_id", gleam@json:int(erlang:element(3, Params))}]).

-spec encode_reopen_forum_topic_parameters(telega@model@types:reopen_forum_topic_parameters()) -> gleam@json:json().
encode_reopen_forum_topic_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"message_thread_id", gleam@json:int(erlang:element(3, Params))}]).

-spec encode_delete_forum_topic_parameters(telega@model@types:delete_forum_topic_parameters()) -> gleam@json:json().
encode_delete_forum_topic_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"message_thread_id", gleam@json:int(erlang:element(3, Params))}]).

-spec encode_unpin_all_forum_topic_messages_parameters(telega@model@types:unpin_all_forum_topic_messages_parameters()) -> gleam@json:json().
encode_unpin_all_forum_topic_messages_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"message_thread_id", gleam@json:int(erlang:element(3, Params))}]).

-spec encode_unpin_all_general_forum_topic_pinned_messages_parameters(telega@model@types:unpin_all_general_forum_topic_pinned_messages_parameters()) -> gleam@json:json().
encode_unpin_all_general_forum_topic_pinned_messages_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}]).

-spec encode_edit_general_forum_topic_parameters(telega@model@types:edit_general_forum_topic_parameters()) -> gleam@json:json().
encode_edit_general_forum_topic_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"name", gleam@json:string(erlang:element(3, Params))}]).

-spec encode_close_general_forum_topic_parameters(telega@model@types:close_general_forum_topic_parameters()) -> gleam@json:json().
encode_close_general_forum_topic_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}]).

-spec encode_reopen_general_forum_topic_parameters(telega@model@types:reopen_general_forum_topic_parameters()) -> gleam@json:json().
encode_reopen_general_forum_topic_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}]).

-spec encode_hide_general_forum_topic_parameters(telega@model@types:hide_general_forum_topic_parameters()) -> gleam@json:json().
encode_hide_general_forum_topic_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}]).

-spec encode_unhide_general_forum_topic_parameters(telega@model@types:unhide_general_forum_topic_parameters()) -> gleam@json:json().
encode_unhide_general_forum_topic_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}]).

-spec encode_unpin_all_general_forum_topic_messages_parameters(telega@model@types:unpin_all_general_forum_topic_messages_parameters()) -> gleam@json:json().
encode_unpin_all_general_forum_topic_messages_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}]).

-spec encode_get_user_chat_boosts_parameters(telega@model@types:get_user_chat_boosts_parameters()) -> gleam@json:json().
encode_get_user_chat_boosts_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"user_id", gleam@json:int(erlang:element(3, Params))}]).

-spec encode_get_business_connection_parameters(telega@model@types:get_business_connection_parameters()) -> gleam@json:json().
encode_get_business_connection_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:string(erlang:element(2, Params))}]).

-spec encode_set_my_name_parameters(telega@model@types:set_my_name_parameters()) -> gleam@json:json().
encode_set_my_name_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"name", gleam@json:nullable(erlang:element(2, Params), fun gleam@json:string/1)}, {~"language_code", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}]).

-spec encode_get_my_name_parameters(telega@model@types:get_my_name_parameters()) -> gleam@json:json().
encode_get_my_name_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"language_code", gleam@json:nullable(erlang:element(2, Params), fun gleam@json:string/1)}]).

-spec encode_set_my_description_parameters(telega@model@types:set_my_description_parameters()) -> gleam@json:json().
encode_set_my_description_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"description", gleam@json:nullable(erlang:element(2, Params), fun gleam@json:string/1)}, {~"language_code", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}]).

-spec encode_get_my_description_parameters(telega@model@types:get_my_description_parameters()) -> gleam@json:json().
encode_get_my_description_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"language_code", gleam@json:nullable(erlang:element(2, Params), fun gleam@json:string/1)}]).

-spec encode_set_my_short_description_parameters(telega@model@types:set_my_short_description_parameters()) -> gleam@json:json().
encode_set_my_short_description_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"short_description", gleam@json:nullable(erlang:element(2, Params), fun gleam@json:string/1)}, {~"language_code", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}]).

-spec encode_get_my_short_description_parameters(telega@model@types:get_my_short_description_parameters()) -> gleam@json:json().
encode_get_my_short_description_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"language_code", gleam@json:nullable(erlang:element(2, Params), fun gleam@json:string/1)}]).

-spec encode_get_chat_menu_button_parameters(telega@model@types:get_chat_menu_button_parameters()) -> gleam@json:json().
encode_get_chat_menu_button_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", gleam@json:nullable(erlang:element(2, Params), fun gleam@json:int/1)}]).

-spec encode_set_my_default_administrator_rights_parameters(telega@model@types:set_my_default_administrator_rights_parameters()) -> gleam@json:json().
encode_set_my_default_administrator_rights_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"rights", gleam@json:nullable(erlang:element(2, Params), fun encode_chat_administrator_rights/1)}, {~"for_channels", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:bool/1)}]).

-spec encode_get_my_default_administrator_rights_parameters(telega@model@types:get_my_default_administrator_rights_parameters()) -> gleam@json:json().
encode_get_my_default_administrator_rights_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"for_channels", gleam@json:nullable(erlang:element(2, Params), fun gleam@json:bool/1)}]).

-spec encode_send_gift_parameters(telega@model@types:send_gift_parameters()) -> gleam@json:json().
encode_send_gift_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"user_id", gleam@json:nullable(erlang:element(2, Params), fun gleam@json:int/1)}, {~"chat_id", gleam@json:nullable(erlang:element(3, Params), fun encode_int_or_string/1)}, {~"gift_id", gleam@json:string(erlang:element(4, Params))}, {~"pay_for_upgrade", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:bool/1)}, {~"text", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:string/1)}, {~"text_parse_mode", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:string/1)}, {~"text_entities", gleam@json:nullable(erlang:element(8, Params), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}]).

-spec encode_gift_premium_subscription_parameters(telega@model@types:gift_premium_subscription_parameters()) -> gleam@json:json().
encode_gift_premium_subscription_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"user_id", gleam@json:int(erlang:element(2, Params))}, {~"month_count", gleam@json:int(erlang:element(3, Params))}, {~"star_count", gleam@json:int(erlang:element(4, Params))}, {~"text", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:string/1)}, {~"text_parse_mode", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:string/1)}, {~"text_entities", gleam@json:nullable(erlang:element(7, Params), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}]).

-spec encode_send_message_draft_parameters(telega@model@types:send_message_draft_parameters()) -> gleam@json:json().
encode_send_message_draft_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", gleam@json:int(erlang:element(2, Params))}, {~"draft_id", gleam@json:int(erlang:element(3, Params))}, {~"text", gleam@json:string(erlang:element(4, Params))}, {~"message_thread_id", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:int/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:string/1)}, {~"entities", gleam@json:nullable(erlang:element(7, Params), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"can_stop", gleam@json:nullable(erlang:element(8, Params), fun gleam@json:bool/1)}, {~"keep_on_stop", gleam@json:nullable(erlang:element(9, Params), fun gleam@json:bool/1)}]).

-spec encode_get_user_gifts_parameters(telega@model@types:get_user_gifts_parameters()) -> gleam@json:json().
encode_get_user_gifts_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"user_id", gleam@json:int(erlang:element(2, Params))}, {~"exclude_unlimited", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:bool/1)}, {~"exclude_limited_upgradable", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:bool/1)}, {~"exclude_limited_non_upgradable", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:bool/1)}, {~"exclude_from_blockchain", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:bool/1)}, {~"exclude_unique", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:bool/1)}, {~"sort_by_price", gleam@json:nullable(erlang:element(8, Params), fun gleam@json:bool/1)}, {~"offset", gleam@json:nullable(erlang:element(9, Params), fun gleam@json:string/1)}, {~"limit", gleam@json:nullable(erlang:element(10, Params), fun gleam@json:int/1)}]).

-spec encode_get_chat_gifts_parameters(telega@model@types:get_chat_gifts_parameters()) -> gleam@json:json().
encode_get_chat_gifts_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"exclude_unsaved", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:bool/1)}, {~"exclude_saved", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:bool/1)}, {~"exclude_unlimited", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:bool/1)}, {~"exclude_limited_upgradable", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:bool/1)}, {~"exclude_limited_non_upgradable", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:bool/1)}, {~"exclude_from_blockchain", gleam@json:nullable(erlang:element(8, Params), fun gleam@json:bool/1)}, {~"exclude_unique", gleam@json:nullable(erlang:element(9, Params), fun gleam@json:bool/1)}, {~"sort_by_price", gleam@json:nullable(erlang:element(10, Params), fun gleam@json:bool/1)}, {~"offset", gleam@json:nullable(erlang:element(11, Params), fun gleam@json:string/1)}, {~"limit", gleam@json:nullable(erlang:element(12, Params), fun gleam@json:int/1)}]).

-spec encode_repost_story_parameters(telega@model@types:repost_story_parameters()) -> gleam@json:json().
encode_repost_story_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:string(erlang:element(2, Params))}, {~"from_chat_id", gleam@json:int(erlang:element(3, Params))}, {~"from_story_id", gleam@json:int(erlang:element(4, Params))}, {~"active_period", gleam@json:int(erlang:element(5, Params))}, {~"post_to_chat_page", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:bool/1)}, {~"protect_content", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:bool/1)}]).

-spec encode_verify_user_parameters(telega@model@types:verify_user_parameters()) -> gleam@json:json().
encode_verify_user_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"user_id", gleam@json:int(erlang:element(2, Params))}, {~"custom_description", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}]).

-spec encode_verify_chat_parameters(telega@model@types:verify_chat_parameters()) -> gleam@json:json().
encode_verify_chat_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"custom_description", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}]).

-spec encode_remove_user_verification_parameters(telega@model@types:remove_user_verification_parameters()) -> gleam@json:json().
encode_remove_user_verification_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"user_id", gleam@json:int(erlang:element(2, Params))}]).

-spec encode_remove_chat_verification_parameters(telega@model@types:remove_chat_verification_parameters()) -> gleam@json:json().
encode_remove_chat_verification_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}]).

-spec encode_get_custom_emoji_stickers_parameters(telega@model@types:get_custom_emoji_stickers_parameters()) -> gleam@json:json().
encode_get_custom_emoji_stickers_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"custom_emoji_ids", gleam@json:array(erlang:element(2, Params), fun gleam@json:string/1)}]).

-spec encode_upload_sticker_file_parameters(telega@model@types:upload_sticker_file_parameters()) -> gleam@json:json().
encode_upload_sticker_file_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"user_id", gleam@json:int(erlang:element(2, Params))}, {~"sticker", encode_file(erlang:element(3, Params))}, {~"sticker_format", gleam@json:string(erlang:element(4, Params))}]).

-spec encode_create_new_sticker_set_parameters(telega@model@types:create_new_sticker_set_parameters()) -> gleam@json:json().
encode_create_new_sticker_set_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"user_id", gleam@json:int(erlang:element(2, Params))}, {~"name", gleam@json:string(erlang:element(3, Params))}, {~"title", gleam@json:string(erlang:element(4, Params))}, {~"stickers", gleam@json:array(erlang:element(5, Params), fun encode_input_sticker/1)}, {~"sticker_type", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:string/1)}, {~"needs_repainting", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:bool/1)}]).

-spec encode_add_sticker_to_set_parameters(telega@model@types:add_sticker_to_set_parameters()) -> gleam@json:json().
encode_add_sticker_to_set_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"user_id", gleam@json:int(erlang:element(2, Params))}, {~"name", gleam@json:string(erlang:element(3, Params))}, {~"sticker", encode_input_sticker(erlang:element(4, Params))}]).

-spec encode_set_sticker_position_in_set_parameters(telega@model@types:set_sticker_position_in_set_parameters()) -> gleam@json:json().
encode_set_sticker_position_in_set_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"sticker", gleam@json:string(erlang:element(2, Params))}, {~"position", gleam@json:int(erlang:element(3, Params))}]).

-spec encode_delete_sticker_from_set_parameters(telega@model@types:delete_sticker_from_set_parameters()) -> gleam@json:json().
encode_delete_sticker_from_set_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"sticker", gleam@json:string(erlang:element(2, Params))}]).

-spec encode_replace_sticker_in_set_parameters(telega@model@types:replace_sticker_in_set_parameters()) -> gleam@json:json().
encode_replace_sticker_in_set_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"user_id", gleam@json:int(erlang:element(2, Params))}, {~"name", gleam@json:string(erlang:element(3, Params))}, {~"old_sticker", gleam@json:string(erlang:element(4, Params))}, {~"sticker", encode_input_sticker(erlang:element(5, Params))}]).

-spec encode_set_sticker_emoji_list_parameters(telega@model@types:set_sticker_emoji_list_parameters()) -> gleam@json:json().
encode_set_sticker_emoji_list_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"sticker", gleam@json:string(erlang:element(2, Params))}, {~"emoji_list", gleam@json:array(erlang:element(3, Params), fun gleam@json:string/1)}]).

-spec encode_set_sticker_keywords_parameters(telega@model@types:set_sticker_keywords_parameters()) -> gleam@json:json().
encode_set_sticker_keywords_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"sticker", gleam@json:string(erlang:element(2, Params))}, {~"keywords", gleam@json:nullable(erlang:element(3, Params), fun(Keywords) ->
        gleam@json:array(Keywords, fun gleam@json:string/1)
    end)}]).

-spec encode_set_sticker_mask_position_parameters(telega@model@types:set_sticker_mask_position_parameters()) -> gleam@json:json().
encode_set_sticker_mask_position_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"sticker", gleam@json:string(erlang:element(2, Params))}, {~"mask_position", gleam@json:nullable(erlang:element(3, Params), fun encode_mask_position/1)}]).

-spec encode_set_sticker_set_title_parameters(telega@model@types:set_sticker_set_title_parameters()) -> gleam@json:json().
encode_set_sticker_set_title_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"name", gleam@json:string(erlang:element(2, Params))}, {~"title", gleam@json:string(erlang:element(3, Params))}]).

-spec encode_set_sticker_set_thumbnail_parameters(telega@model@types:set_sticker_set_thumbnail_parameters()) -> gleam@json:json().
encode_set_sticker_set_thumbnail_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"name", gleam@json:string(erlang:element(2, Params))}, {~"user_id", gleam@json:int(erlang:element(3, Params))}, {~"thumbnail", gleam@json:nullable(erlang:element(4, Params), fun encode_file_or_string/1)}, {~"format", gleam@json:string(erlang:element(5, Params))}]).

-spec encode_set_custom_emoji_sticker_set_thumbnail_parameters(telega@model@types:set_custom_emoji_sticker_set_thumbnail_parameters()) -> gleam@json:json().
encode_set_custom_emoji_sticker_set_thumbnail_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"name", gleam@json:string(erlang:element(2, Params))}, {~"custom_emoji_id", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}]).

-spec encode_delete_sticker_set_parameters(telega@model@types:delete_sticker_set_parameters()) -> gleam@json:json().
encode_delete_sticker_set_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"name", gleam@json:string(erlang:element(2, Params))}]).

-spec encode_answer_inline_query_parameters(telega@model@types:answer_inline_query_parameters()) -> gleam@json:json().
encode_answer_inline_query_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"inline_query_id", gleam@json:string(erlang:element(2, Params))}, {~"results", gleam@json:array(erlang:element(3, Params), fun encode_inline_query_result/1)}, {~"cache_time", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"is_personal", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:bool/1)}, {~"next_offset", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:string/1)}, {~"button", gleam@json:nullable(erlang:element(7, Params), fun encode_inline_query_results_button/1)}]).

-spec encode_answer_shipping_query_parameters(telega@model@types:answer_shipping_query_parameters()) -> gleam@json:json().
encode_answer_shipping_query_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"shipping_query_id", gleam@json:string(erlang:element(2, Params))}, {~"ok", gleam@json:bool(erlang:element(3, Params))}, {~"shipping_options", gleam@json:nullable(erlang:element(4, Params), fun(Options) ->
        gleam@json:array(Options, fun encode_shipping_option/1)
    end)}, {~"error_message", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:string/1)}]).

-spec encode_answer_pre_checkout_query_parameters(telega@model@types:answer_pre_checkout_query_parameters()) -> gleam@json:json().
encode_answer_pre_checkout_query_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"pre_checkout_query_id", gleam@json:string(erlang:element(2, Params))}, {~"ok", gleam@json:bool(erlang:element(3, Params))}, {~"error_message", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:string/1)}]).

-spec encode_get_star_transactions_parameters(telega@model@types:get_star_transactions_parameters()) -> gleam@json:json().
encode_get_star_transactions_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"offset", gleam@json:nullable(erlang:element(2, Params), fun gleam@json:int/1)}, {~"limit", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:int/1)}]).

-spec encode_refund_star_payment_parameters(telega@model@types:refund_star_payment_parameters()) -> gleam@json:json().
encode_refund_star_payment_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"user_id", gleam@json:int(erlang:element(2, Params))}, {~"telegram_payment_charge_id", gleam@json:string(erlang:element(3, Params))}]).

-spec encode_edit_user_star_subscription_parameters(telega@model@types:edit_user_star_subscription_parameters()) -> gleam@json:json().
encode_edit_user_star_subscription_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"user_id", gleam@json:int(erlang:element(2, Params))}, {~"telegram_payment_charge_id", gleam@json:string(erlang:element(3, Params))}, {~"is_canceled", gleam@json:bool(erlang:element(4, Params))}]).

-spec encode_send_game_parameters(telega@model@types:send_game_parameters()) -> gleam@json:json().
encode_send_game_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:nullable(erlang:element(2, Params), fun gleam@json:string/1)}, {~"chat_id", gleam@json:int(erlang:element(3, Params))}, {~"message_thread_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"game_short_name", gleam@json:string(erlang:element(5, Params))}, {~"disable_notification", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:bool/1)}, {~"protect_content", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:bool/1)}, {~"allow_paid_broadcast", gleam@json:nullable(erlang:element(8, Params), fun gleam@json:bool/1)}, {~"message_effect_id", gleam@json:nullable(erlang:element(9, Params), fun gleam@json:string/1)}, {~"reply_parameters", gleam@json:nullable(erlang:element(10, Params), fun encode_reply_parameters/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(11, Params), fun encode_inline_keyboard_markup/1)}]).

-spec encode_set_game_score_parameters(telega@model@types:set_game_score_parameters()) -> gleam@json:json().
encode_set_game_score_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"user_id", gleam@json:int(erlang:element(2, Params))}, {~"score", gleam@json:int(erlang:element(3, Params))}, {~"force", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:bool/1)}, {~"disable_edit_message", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:bool/1)}, {~"chat_id", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:int/1)}, {~"message_id", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:int/1)}, {~"inline_message_id", gleam@json:nullable(erlang:element(8, Params), fun gleam@json:string/1)}]).

-spec encode_get_game_high_scores_parameters(telega@model@types:get_game_high_scores_parameters()) -> gleam@json:json().
encode_get_game_high_scores_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"user_id", gleam@json:int(erlang:element(2, Params))}, {~"chat_id", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:int/1)}, {~"message_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"inline_message_id", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:string/1)}]).

-spec encode_read_business_message_parameters(telega@model@types:read_business_message_parameters()) -> gleam@json:json().
encode_read_business_message_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:string(erlang:element(2, Params))}, {~"chat_id", gleam@json:int(erlang:element(3, Params))}, {~"message_id", gleam@json:int(erlang:element(4, Params))}]).

-spec encode_delete_business_messages_parameters(telega@model@types:delete_business_messages_parameters()) -> gleam@json:json().
encode_delete_business_messages_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:string(erlang:element(2, Params))}, {~"message_ids", gleam@json:array(erlang:element(3, Params), fun gleam@json:int/1)}]).

-spec encode_set_business_account_name_parameters(telega@model@types:set_business_account_name_parameters()) -> gleam@json:json().
encode_set_business_account_name_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:string(erlang:element(2, Params))}, {~"first_name", gleam@json:string(erlang:element(3, Params))}, {~"last_name", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:string/1)}]).

-spec encode_set_business_account_username_parameters(telega@model@types:set_business_account_username_parameters()) -> gleam@json:json().
encode_set_business_account_username_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:string(erlang:element(2, Params))}, {~"username", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}]).

-spec encode_set_business_account_bio_parameters(telega@model@types:set_business_account_bio_parameters()) -> gleam@json:json().
encode_set_business_account_bio_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:string(erlang:element(2, Params))}, {~"bio", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}]).

-spec encode_set_business_account_profile_photo_parameters(telega@model@types:set_business_account_profile_photo_parameters()) -> gleam@json:json().
encode_set_business_account_profile_photo_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:string(erlang:element(2, Params))}, {~"photo", encode_input_profile_photo(erlang:element(3, Params))}, {~"is_public", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:bool/1)}]).

-spec encode_remove_business_account_profile_photo_parameters(telega@model@types:remove_business_account_profile_photo_parameters()) -> gleam@json:json().
encode_remove_business_account_profile_photo_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:string(erlang:element(2, Params))}, {~"is_public", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:bool/1)}]).

-spec encode_set_business_account_gift_settings_parameters(telega@model@types:set_business_account_gift_settings_parameters()) -> gleam@json:json().
encode_set_business_account_gift_settings_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:string(erlang:element(2, Params))}, {~"show_gift_button", gleam@json:bool(erlang:element(3, Params))}, {~"accepted_gift_types", encode_accepted_gift_types(erlang:element(4, Params))}]).

-spec encode_get_business_account_star_balance_parameters(telega@model@types:get_business_account_star_balance_parameters()) -> gleam@json:json().
encode_get_business_account_star_balance_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:string(erlang:element(2, Params))}]).

-spec encode_transfer_business_account_stars_parameters(telega@model@types:transfer_business_account_stars_parameters()) -> gleam@json:json().
encode_transfer_business_account_stars_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:string(erlang:element(2, Params))}, {~"star_count", gleam@json:int(erlang:element(3, Params))}]).

-spec encode_get_business_account_gifts_parameters(telega@model@types:get_business_account_gifts_parameters()) -> gleam@json:json().
encode_get_business_account_gifts_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:string(erlang:element(2, Params))}, {~"exclude_unsaved", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:bool/1)}, {~"exclude_saved", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:bool/1)}, {~"exclude_unlimited", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:bool/1)}, {~"exclude_limited_upgradable", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:bool/1)}, {~"exclude_limited_non_upgradable", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:bool/1)}, {~"exclude_unique", gleam@json:nullable(erlang:element(8, Params), fun gleam@json:bool/1)}, {~"exclude_from_blockchain", gleam@json:nullable(erlang:element(9, Params), fun gleam@json:bool/1)}, {~"sort_by_price", gleam@json:nullable(erlang:element(10, Params), fun gleam@json:bool/1)}, {~"offset", gleam@json:nullable(erlang:element(11, Params), fun gleam@json:string/1)}, {~"limit", gleam@json:nullable(erlang:element(12, Params), fun gleam@json:int/1)}]).

-spec encode_convert_gift_to_stars_parameters(telega@model@types:convert_gift_to_stars_parameters()) -> gleam@json:json().
encode_convert_gift_to_stars_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:string(erlang:element(2, Params))}, {~"owned_gift_id", gleam@json:string(erlang:element(3, Params))}]).

-spec encode_upgrade_gift_parameters(telega@model@types:upgrade_gift_parameters()) -> gleam@json:json().
encode_upgrade_gift_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:string(erlang:element(2, Params))}, {~"owned_gift_id", gleam@json:string(erlang:element(3, Params))}, {~"keep_original_details", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:bool/1)}, {~"star_count", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:int/1)}]).

-spec encode_transfer_gift_parameters(telega@model@types:transfer_gift_parameters()) -> gleam@json:json().
encode_transfer_gift_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:string(erlang:element(2, Params))}, {~"owned_gift_id", gleam@json:string(erlang:element(3, Params))}, {~"new_owner_chat_id", gleam@json:int(erlang:element(4, Params))}, {~"star_count", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:int/1)}]).

-spec encode_post_story_parameters(telega@model@types:post_story_parameters()) -> gleam@json:json().
encode_post_story_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:string(erlang:element(2, Params))}, {~"content", encode_input_story_content(erlang:element(3, Params))}, {~"active_period", gleam@json:int(erlang:element(4, Params))}, {~"caption", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(7, Params), fun(Entities) ->
        gleam@json:array(Entities, fun encode_message_entity/1)
    end)}, {~"areas", gleam@json:nullable(erlang:element(8, Params), fun(Areas) ->
        gleam@json:array(Areas, fun encode_story_area/1)
    end)}, {~"post_to_chat_page", gleam@json:nullable(erlang:element(9, Params), fun gleam@json:bool/1)}, {~"protect_content", gleam@json:nullable(erlang:element(10, Params), fun gleam@json:bool/1)}]).

-spec encode_edit_story_parameters(telega@model@types:edit_story_parameters()) -> gleam@json:json().
encode_edit_story_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:string(erlang:element(2, Params))}, {~"story_id", gleam@json:int(erlang:element(3, Params))}, {~"content", encode_input_story_content(erlang:element(4, Params))}, {~"caption", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(7, Params), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"areas", gleam@json:nullable(erlang:element(8, Params), fun(_capture) ->
        gleam@json:array(_capture, fun encode_story_area/1)
    end)}]).

-spec encode_delete_story_parameters(telega@model@types:delete_story_parameters()) -> gleam@json:json().
encode_delete_story_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:string(erlang:element(2, Params))}, {~"story_id", gleam@json:int(erlang:element(3, Params))}]).

-spec encode_answer_guest_query_parameters(telega@model@types:answer_guest_query_parameters()) -> gleam@json:json().
encode_answer_guest_query_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"guest_query_id", gleam@json:string(erlang:element(2, Params))}, {~"result", encode_inline_query_result(erlang:element(3, Params))}]).

-spec encode_delete_message_reaction_parameters(telega@model@types:delete_message_reaction_parameters()) -> gleam@json:json().
encode_delete_message_reaction_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"message_id", gleam@json:int(erlang:element(3, Params))}, {~"user_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"actor_chat_id", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:int/1)}]).

-spec encode_delete_all_message_reactions_parameters(telega@model@types:delete_all_message_reactions_parameters()) -> gleam@json:json().
encode_delete_all_message_reactions_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"user_id", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:int/1)}, {~"actor_chat_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}]).

-spec encode_send_live_photo_parameters(telega@model@types:send_live_photo_parameters()) -> gleam@json:json().
encode_send_live_photo_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:nullable(erlang:element(2, Params), fun gleam@json:string/1)}, {~"chat_id", encode_int_or_string(erlang:element(3, Params))}, {~"message_thread_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"direct_messages_topic_id", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:int/1)}, {~"live_photo", encode_file_or_string(erlang:element(6, Params))}, {~"photo", encode_file_or_string(erlang:element(7, Params))}, {~"caption", gleam@json:nullable(erlang:element(8, Params), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(9, Params), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(10, Params), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"show_caption_above_media", gleam@json:nullable(erlang:element(11, Params), fun gleam@json:bool/1)}, {~"has_spoiler", gleam@json:nullable(erlang:element(12, Params), fun gleam@json:bool/1)}, {~"disable_notification", gleam@json:nullable(erlang:element(13, Params), fun gleam@json:bool/1)}, {~"protect_content", gleam@json:nullable(erlang:element(14, Params), fun gleam@json:bool/1)}, {~"allow_paid_broadcast", gleam@json:nullable(erlang:element(15, Params), fun gleam@json:bool/1)}, {~"message_effect_id", gleam@json:nullable(erlang:element(16, Params), fun gleam@json:string/1)}, {~"reply_parameters", gleam@json:nullable(erlang:element(17, Params), fun encode_reply_parameters/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(18, Params), fun encode_send_message_reply_markup_parameters/1)}, {~"ephemeral_message_parameters", gleam@json:nullable(erlang:element(19, Params), fun encode_ephemeral_message_parameters/1)}, {~"suggested_post_parameters", gleam@json:nullable(erlang:element(20, Params), fun encode_suggested_post_parameters/1)}]).

-spec encode_get_managed_bot_access_settings_parameters(telega@model@types:get_managed_bot_access_settings_parameters()) -> gleam@json:json().
encode_get_managed_bot_access_settings_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"user_id", gleam@json:int(erlang:element(2, Params))}]).

-spec encode_set_managed_bot_access_settings_parameters(telega@model@types:set_managed_bot_access_settings_parameters()) -> gleam@json:json().
encode_set_managed_bot_access_settings_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"user_id", gleam@json:int(erlang:element(2, Params))}, {~"is_access_restricted", gleam@json:bool(erlang:element(3, Params))}, {~"added_user_ids", gleam@json:nullable(erlang:element(4, Params), fun(_capture) ->
        gleam@json:array(_capture, fun gleam@json:int/1)
    end)}]).

-spec encode_get_user_personal_chat_messages_parameters(telega@model@types:get_user_personal_chat_messages_parameters()) -> gleam@json:json().
encode_get_user_personal_chat_messages_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"user_id", gleam@json:int(erlang:element(2, Params))}, {~"limit", gleam@json:int(erlang:element(3, Params))}]).

-spec encode_send_paid_media_parameters(telega@model@types:send_paid_media_parameters()) -> gleam@json:json().
encode_send_paid_media_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:nullable(erlang:element(2, Params), fun gleam@json:string/1)}, {~"chat_id", encode_int_or_string(erlang:element(3, Params))}, {~"star_count", gleam@json:int(erlang:element(4, Params))}, {~"media", gleam@json:array(erlang:element(5, Params), fun encode_input_paid_media/1)}, {~"payload", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:string/1)}, {~"caption", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(8, Params), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(9, Params), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"show_caption_above_media", gleam@json:nullable(erlang:element(10, Params), fun gleam@json:bool/1)}, {~"disable_notification", gleam@json:nullable(erlang:element(11, Params), fun gleam@json:bool/1)}, {~"protect_content", gleam@json:nullable(erlang:element(12, Params), fun gleam@json:bool/1)}, {~"allow_paid_broadcast", gleam@json:nullable(erlang:element(13, Params), fun gleam@json:bool/1)}, {~"reply_parameters", gleam@json:nullable(erlang:element(14, Params), fun encode_reply_parameters/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(15, Params), fun encode_send_message_reply_markup_parameters/1)}, {~"message_thread_id", gleam@json:nullable(erlang:element(16, Params), fun gleam@json:int/1)}, {~"direct_messages_topic_id", gleam@json:nullable(erlang:element(17, Params), fun gleam@json:int/1)}, {~"suggested_post_parameters", gleam@json:nullable(erlang:element(18, Params), fun encode_suggested_post_parameters/1)}]).

-spec encode_send_rich_message_parameters(telega@model@types:send_rich_message_parameters()) -> gleam@json:json().
encode_send_rich_message_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:nullable(erlang:element(2, Params), fun gleam@json:string/1)}, {~"chat_id", encode_int_or_string(erlang:element(3, Params))}, {~"message_thread_id", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}, {~"direct_messages_topic_id", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:int/1)}, {~"rich_message", encode_input_rich_message(erlang:element(6, Params))}, {~"disable_notification", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:bool/1)}, {~"protect_content", gleam@json:nullable(erlang:element(8, Params), fun gleam@json:bool/1)}, {~"allow_paid_broadcast", gleam@json:nullable(erlang:element(9, Params), fun gleam@json:bool/1)}, {~"message_effect_id", gleam@json:nullable(erlang:element(10, Params), fun gleam@json:string/1)}, {~"suggested_post_parameters", gleam@json:nullable(erlang:element(11, Params), fun encode_suggested_post_parameters/1)}, {~"reply_parameters", gleam@json:nullable(erlang:element(12, Params), fun encode_reply_parameters/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(13, Params), fun encode_send_message_reply_markup_parameters/1)}, {~"ephemeral_message_parameters", gleam@json:nullable(erlang:element(14, Params), fun encode_ephemeral_message_parameters/1)}]).

-spec encode_send_rich_message_draft_parameters(telega@model@types:send_rich_message_draft_parameters()) -> gleam@json:json().
encode_send_rich_message_draft_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", gleam@json:int(erlang:element(2, Params))}, {~"message_thread_id", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:int/1)}, {~"draft_id", gleam@json:int(erlang:element(4, Params))}, {~"rich_message", encode_input_rich_message(erlang:element(5, Params))}, {~"can_stop", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:bool/1)}, {~"keep_on_stop", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:bool/1)}]).

-spec encode_delete_ephemeral_message_parameters(telega@model@types:delete_ephemeral_message_parameters()) -> gleam@json:json().
encode_delete_ephemeral_message_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"receiver_user_id", gleam@json:int(erlang:element(3, Params))}, {~"ephemeral_message_id", gleam@json:int(erlang:element(4, Params))}]).

-spec encode_edit_ephemeral_message_text_parameters(telega@model@types:edit_ephemeral_message_text_parameters()) -> gleam@json:json().
encode_edit_ephemeral_message_text_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"receiver_user_id", gleam@json:int(erlang:element(3, Params))}, {~"ephemeral_message_id", gleam@json:int(erlang:element(4, Params))}, {~"text", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:string/1)}, {~"rich_message", gleam@json:nullable(erlang:element(6, Params), fun encode_input_rich_message/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:string/1)}, {~"entities", gleam@json:nullable(erlang:element(8, Params), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"link_preview_options", gleam@json:nullable(erlang:element(9, Params), fun encode_link_preview_options/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(10, Params), fun encode_inline_keyboard_markup/1)}]).

-spec encode_edit_ephemeral_message_caption_parameters(telega@model@types:edit_ephemeral_message_caption_parameters()) -> gleam@json:json().
encode_edit_ephemeral_message_caption_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"receiver_user_id", gleam@json:int(erlang:element(3, Params))}, {~"ephemeral_message_id", gleam@json:int(erlang:element(4, Params))}, {~"caption", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:string/1)}, {~"parse_mode", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:string/1)}, {~"caption_entities", gleam@json:nullable(erlang:element(7, Params), fun(_capture) ->
        gleam@json:array(_capture, fun encode_message_entity/1)
    end)}, {~"show_caption_above_media", gleam@json:nullable(erlang:element(8, Params), fun gleam@json:bool/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(9, Params), fun encode_inline_keyboard_markup/1)}]).

-spec encode_edit_ephemeral_message_media_parameters(telega@model@types:edit_ephemeral_message_media_parameters()) -> gleam@json:json().
encode_edit_ephemeral_message_media_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"receiver_user_id", gleam@json:int(erlang:element(3, Params))}, {~"ephemeral_message_id", gleam@json:int(erlang:element(4, Params))}, {~"media", encode_input_media(erlang:element(5, Params))}, {~"reply_markup", gleam@json:nullable(erlang:element(6, Params), fun encode_inline_keyboard_markup/1)}]).

-spec encode_edit_ephemeral_message_reply_markup_parameters(telega@model@types:edit_ephemeral_message_reply_markup_parameters()) -> gleam@json:json().
encode_edit_ephemeral_message_reply_markup_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"receiver_user_id", gleam@json:int(erlang:element(3, Params))}, {~"ephemeral_message_id", gleam@json:int(erlang:element(4, Params))}, {~"reply_markup", gleam@json:nullable(erlang:element(5, Params), fun encode_inline_keyboard_markup/1)}]).

-spec encode_answer_chat_join_request_query_parameters(telega@model@types:answer_chat_join_request_query_parameters()) -> gleam@json:json().
encode_answer_chat_join_request_query_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_join_request_query_id", gleam@json:string(erlang:element(2, Params))}, {~"result", gleam@json:string(erlang:element(3, Params))}]).

-spec encode_send_chat_join_request_web_app_parameters(telega@model@types:send_chat_join_request_web_app_parameters()) -> gleam@json:json().
encode_send_chat_join_request_web_app_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_join_request_query_id", gleam@json:string(erlang:element(2, Params))}, {~"web_app_url", gleam@json:string(erlang:element(3, Params))}]).

-spec encode_set_user_emoji_status_parameters(telega@model@types:set_user_emoji_status_parameters()) -> gleam@json:json().
encode_set_user_emoji_status_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"user_id", gleam@json:int(erlang:element(2, Params))}, {~"emoji_status_custom_emoji_id", gleam@json:nullable(erlang:element(3, Params), fun gleam@json:string/1)}, {~"emoji_status_expiration_date", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}]).

-spec encode_save_prepared_inline_message_parameters(telega@model@types:save_prepared_inline_message_parameters()) -> gleam@json:json().
encode_save_prepared_inline_message_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"user_id", gleam@json:int(erlang:element(2, Params))}, {~"result", encode_inline_query_result(erlang:element(3, Params))}, {~"allow_user_chats", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:bool/1)}, {~"allow_bot_chats", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:bool/1)}, {~"allow_group_chats", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:bool/1)}, {~"allow_channel_chats", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:bool/1)}]).

-spec encode_send_checklist_parameters(telega@model@types:send_checklist_parameters()) -> gleam@json:json().
encode_send_checklist_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:string(erlang:element(2, Params))}, {~"chat_id", encode_int_or_string(erlang:element(3, Params))}, {~"checklist", encode_input_checklist(erlang:element(4, Params))}, {~"disable_notification", gleam@json:nullable(erlang:element(5, Params), fun gleam@json:bool/1)}, {~"protect_content", gleam@json:nullable(erlang:element(6, Params), fun gleam@json:bool/1)}, {~"message_effect_id", gleam@json:nullable(erlang:element(7, Params), fun gleam@json:string/1)}, {~"reply_parameters", gleam@json:nullable(erlang:element(8, Params), fun encode_reply_parameters/1)}, {~"reply_markup", gleam@json:nullable(erlang:element(9, Params), fun encode_inline_keyboard_markup/1)}]).

-spec encode_edit_message_checklist_parameters(telega@model@types:edit_message_checklist_parameters()) -> gleam@json:json().
encode_edit_message_checklist_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"business_connection_id", gleam@json:string(erlang:element(2, Params))}, {~"chat_id", encode_int_or_string(erlang:element(3, Params))}, {~"message_id", gleam@json:int(erlang:element(4, Params))}, {~"checklist", encode_input_checklist(erlang:element(5, Params))}, {~"reply_markup", gleam@json:nullable(erlang:element(6, Params), fun encode_inline_keyboard_markup/1)}]).

-spec encode_set_passport_data_errors_parameters(telega@model@types:set_passport_data_errors_parameters()) -> gleam@json:json().
encode_set_passport_data_errors_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"user_id", gleam@json:int(erlang:element(2, Params))}, {~"errors", gleam@json:array(erlang:element(3, Params), fun encode_passport_element_error/1)}]).

-spec encode_approve_suggested_post_parameters(telega@model@types:approve_suggested_post_parameters()) -> gleam@json:json().
encode_approve_suggested_post_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", gleam@json:int(erlang:element(2, Params))}, {~"message_id", gleam@json:int(erlang:element(3, Params))}, {~"send_date", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:int/1)}]).

-spec encode_decline_suggested_post_parameters(telega@model@types:decline_suggested_post_parameters()) -> gleam@json:json().
encode_decline_suggested_post_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", gleam@json:int(erlang:element(2, Params))}, {~"message_id", gleam@json:int(erlang:element(3, Params))}, {~"comment", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:string/1)}]).

-spec encode_answer_web_app_query_parameters(telega@model@types:answer_web_app_query_parameters()) -> gleam@json:json().
encode_answer_web_app_query_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"web_app_query_id", gleam@json:string(erlang:element(2, Params))}, {~"result", encode_inline_query_result(erlang:element(3, Params))}]).

-spec encode_save_prepared_keyboard_button_parameters(telega@model@types:save_prepared_keyboard_button_parameters()) -> gleam@json:json().
encode_save_prepared_keyboard_button_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"user_id", gleam@json:int(erlang:element(2, Params))}, {~"button", encode_keyboard_button(erlang:element(3, Params))}]).

-spec encode_set_chat_member_tag_parameters(telega@model@types:set_chat_member_tag_parameters()) -> gleam@json:json().
encode_set_chat_member_tag_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"chat_id", encode_int_or_string(erlang:element(2, Params))}, {~"user_id", gleam@json:int(erlang:element(3, Params))}, {~"tag", gleam@json:nullable(erlang:element(4, Params), fun gleam@json:string/1)}]).

-spec encode_managed_bot_token_parameters(telega@model@types:managed_bot_token_parameters()) -> gleam@json:json().
encode_managed_bot_token_parameters(Params) ->
    telega@internal@utils:json_object_filter_nulls([{~"user_id", gleam@json:int(erlang:element(2, Params))}]).

