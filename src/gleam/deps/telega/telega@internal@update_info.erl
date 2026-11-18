-module(telega@internal@update_info).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([update_fields/0, is_update_field/1, update_field_type/1]).
-moduledoc(false).

-spec update_fields() -> list(binary()).
-doc(false).
update_fields() ->
    [~"message", ~"edited_message", ~"channel_post", ~"edited_channel_post", ~"business_connection", ~"business_message", ~"edited_business_message", ~"deleted_business_messages", ~"guest_message", ~"message_reaction", ~"message_reaction_count", ~"inline_query", ~"chosen_inline_result", ~"callback_query", ~"shipping_query", ~"pre_checkout_query", ~"purchased_paid_media", ~"poll", ~"poll_answer", ~"my_chat_member", ~"chat_member", ~"chat_join_request", ~"chat_boost", ~"removed_chat_boost", ~"managed_bot", ~"subscription", ~"stopped_message_generation"].

-spec is_update_field(binary()) -> boolean().
-doc(false).
is_update_field(Name) ->
    case Name of
        ~"message" ->
            true;

        ~"edited_message" ->
            true;

        ~"channel_post" ->
            true;

        ~"edited_channel_post" ->
            true;

        ~"business_connection" ->
            true;

        ~"business_message" ->
            true;

        ~"edited_business_message" ->
            true;

        ~"deleted_business_messages" ->
            true;

        ~"guest_message" ->
            true;

        ~"message_reaction" ->
            true;

        ~"message_reaction_count" ->
            true;

        ~"inline_query" ->
            true;

        ~"chosen_inline_result" ->
            true;

        ~"callback_query" ->
            true;

        ~"shipping_query" ->
            true;

        ~"pre_checkout_query" ->
            true;

        ~"purchased_paid_media" ->
            true;

        ~"poll" ->
            true;

        ~"poll_answer" ->
            true;

        ~"my_chat_member" ->
            true;

        ~"chat_member" ->
            true;

        ~"chat_join_request" ->
            true;

        ~"chat_boost" ->
            true;

        ~"removed_chat_boost" ->
            true;

        ~"managed_bot" ->
            true;

        ~"subscription" ->
            true;

        ~"stopped_message_generation" ->
            true;

        _ ->
            false
    end.

-spec update_field_type(binary()) -> {ok, binary()} | {error, nil}.
-doc(false).
update_field_type(Field) ->
    case Field of
        ~"message" ->
            {ok, ~"Message"};

        ~"edited_message" ->
            {ok, ~"Message"};

        ~"channel_post" ->
            {ok, ~"Message"};

        ~"edited_channel_post" ->
            {ok, ~"Message"};

        ~"business_connection" ->
            {ok, ~"BusinessConnection"};

        ~"business_message" ->
            {ok, ~"Message"};

        ~"edited_business_message" ->
            {ok, ~"Message"};

        ~"deleted_business_messages" ->
            {ok, ~"BusinessMessagesDeleted"};

        ~"guest_message" ->
            {ok, ~"Message"};

        ~"message_reaction" ->
            {ok, ~"MessageReactionUpdated"};

        ~"message_reaction_count" ->
            {ok, ~"MessageReactionCountUpdated"};

        ~"inline_query" ->
            {ok, ~"InlineQuery"};

        ~"chosen_inline_result" ->
            {ok, ~"ChosenInlineResult"};

        ~"callback_query" ->
            {ok, ~"CallbackQuery"};

        ~"shipping_query" ->
            {ok, ~"ShippingQuery"};

        ~"pre_checkout_query" ->
            {ok, ~"PreCheckoutQuery"};

        ~"purchased_paid_media" ->
            {ok, ~"PaidMediaPurchased"};

        ~"poll" ->
            {ok, ~"Poll"};

        ~"poll_answer" ->
            {ok, ~"PollAnswer"};

        ~"my_chat_member" ->
            {ok, ~"ChatMemberUpdated"};

        ~"chat_member" ->
            {ok, ~"ChatMemberUpdated"};

        ~"chat_join_request" ->
            {ok, ~"ChatJoinRequest"};

        ~"chat_boost" ->
            {ok, ~"ChatBoostUpdated"};

        ~"removed_chat_boost" ->
            {ok, ~"ChatBoostRemoved"};

        ~"managed_bot" ->
            {ok, ~"ManagedBotUpdated"};

        ~"subscription" ->
            {ok, ~"BotSubscriptionUpdated"};

        ~"stopped_message_generation" ->
            {ok, ~"MessageGenerationStopped"};

        _ ->
            {error, nil}
    end.

