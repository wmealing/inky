-module(telega@update).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([decode_raw/1, raw_to_update/1, raw/1, background_update/2, chat/1, message/1, message_thread_id/1, business_connection_id/1, direct_messages_topic_id/1, to_string/1, type_to_string/1]).
-export_type([update/0, command/0]).

-type update() :: {text_update, integer(), integer(), binary(), telega@model@types:message(), telega@model@types:update()} | {command_update, integer(), integer(), command(), telega@model@types:message(), telega@model@types:update()} | {photo_update, integer(), integer(), list(telega@model@types:photo_size()), telega@model@types:message(), telega@model@types:update()} | {video_update, integer(), integer(), telega@model@types:video(), telega@model@types:message(), telega@model@types:update()} | {audio_update, integer(), integer(), telega@model@types:audio(), telega@model@types:message(), telega@model@types:update()} | {voice_update, integer(), integer(), telega@model@types:voice(), telega@model@types:message(), telega@model@types:update()} | {media_group_update, integer(), integer(), binary(), list(telega@model@types:message()), telega@model@types:update()} | {web_app_update, integer(), integer(), telega@model@types:web_app_data(), telega@model@types:message(), telega@model@types:update()} | {message_update, integer(), integer(), telega@model@types:message(), telega@model@types:update()} | {channel_post_update, integer(), integer(), telega@model@types:message(), telega@model@types:update()} | {edited_message_update, integer(), integer(), telega@model@types:message(), telega@model@types:update()} | {edited_channel_post_update, integer(), integer(), telega@model@types:message(), telega@model@types:update()} | {business_connection_update, integer(), integer(), telega@model@types:business_connection(), telega@model@types:update()} | {business_message_update, integer(), integer(), telega@model@types:message(), telega@model@types:update()} | {edited_business_message_update, integer(), integer(), telega@model@types:message(), telega@model@types:update()} | {deleted_business_message_update, integer(), integer(), telega@model@types:business_messages_deleted(), telega@model@types:update()} | {message_reaction_update, integer(), integer(), telega@model@types:message_reaction_updated(), telega@model@types:update()} | {message_reaction_count_update, integer(), integer(), telega@model@types:message_reaction_count_updated(), telega@model@types:update()} | {inline_query_update, integer(), integer(), telega@model@types:inline_query(), telega@model@types:update()} | {chosen_inline_result_update, integer(), integer(), telega@model@types:chosen_inline_result(), telega@model@types:update()} | {callback_query_update, integer(), integer(), telega@model@types:callback_query(), telega@model@types:update()} | {shipping_query_update, integer(), integer(), telega@model@types:shipping_query(), telega@model@types:update()} | {pre_checkout_query_update, integer(), integer(), telega@model@types:pre_checkout_query(), telega@model@types:update()} | {paid_media_purchase_update, integer(), integer(), telega@model@types:paid_media_purchased(), telega@model@types:update()} | {poll_update, integer(), integer(), telega@model@types:poll(), telega@model@types:update()} | {poll_answer_update, integer(), integer(), telega@model@types:poll_answer(), telega@model@types:update()} | {my_chat_member_update, integer(), integer(), telega@model@types:chat_member_updated(), telega@model@types:update()} | {chat_member_update, integer(), integer(), telega@model@types:chat_member_updated(), telega@model@types:update()} | {chat_join_request_update, integer(), integer(), telega@model@types:chat_join_request(), telega@model@types:update()} | {removed_chat_boost, integer(), integer(), telega@model@types:chat_boost_removed(), telega@model@types:update()} | {chat_boost_update, integer(), integer(), telega@model@types:chat_boost_updated(), telega@model@types:update()} | {managed_bot_update, integer(), integer(), telega@model@types:managed_bot_updated(), telega@model@types:update()} | {guest_message_update, integer(), integer(), telega@model@types:message(), telega@model@types:update()} | {subscription_update, integer(), integer(), telega@model@types:bot_subscription_updated(), telega@model@types:update()} | {message_generation_stopped_update, integer(), integer(), telega@model@types:message_generation_stopped(), telega@model@types:update()} | {unknown_update, integer(), integer(), telega@model@types:update()}.

-type command() :: {command, binary(), binary(), gleam@option:option(binary())}.

-spec decode_raw(gleam@dynamic:dynamic_()) -> {ok, telega@model@types:update()} | {error, telega@error:telega_error()}.
decode_raw(Json) ->
    _pipe = gleam@dynamic@decode:run(Json, telega@model@decoder:update_decoder()),
    gleam@result:map_error(_pipe, fun(E) ->
        {decode_update_error, <<<<<<"Cannot decode update: "/utf8, (gleam@string:inspect(Json))/binary>>/binary, " "/utf8>>/binary, (gleam@string:inspect(E))/binary>>}
    end).

-spec get_sender_id(telega@model@types:message()) -> integer().
get_sender_id(Message) ->
    case {erlang:element(5, Message), erlang:element(6, Message)} of
        {_, {some, Sender_chat}} ->
            erlang:element(2, Sender_chat);

        {{some, User}, _} ->
            erlang:element(2, User);

        {_, _} ->
            erlang:element(2, erlang:element(15, Message))
    end.

-spec new_message_update(telega@model@types:update(), telega@model@types:message()) -> update().
new_message_update(Raw, Message) ->
    {message_update, get_sender_id(Message), erlang:element(2, erlang:element(15, Message)), Message, Raw}.

-spec new_text_update(telega@model@types:update(), telega@model@types:message(), binary()) -> update().
new_text_update(Raw, Message, Text) ->
    {text_update, get_sender_id(Message), erlang:element(2, erlang:element(15, Message)), Text, Message, Raw}.

-spec is_whitespace(binary()) -> boolean().
is_whitespace(Grapheme) ->
    (((Grapheme =:= ~" ") orelse (Grapheme =:= ~"\n")) orelse (Grapheme =:= ~"\t")) orelse (Grapheme =:= ~"\r").

-spec split_at_whitespace(binary(), binary()) -> {binary(), binary()}.
split_at_whitespace(Rest, Command) ->
    case gleam_stdlib:string_pop_grapheme(Rest) of
        {error, nil} ->
            {Command, ~""};

        {ok, {Grapheme, Tail}} ->
            case is_whitespace(Grapheme) of
                true ->
                    {Command, Tail};

                false ->
                    split_at_whitespace(Tail, <<Command/binary, Grapheme/binary>>)
            end
    end.

-spec extract_command(binary()) -> command().
extract_command(Text) ->
    {Command, Payload} = split_at_whitespace(gleam@string:drop_start(Text, 1), ~""),
    {command, Text, Command, {some, Payload}}.

-spec new_command_update(telega@model@types:update(), telega@model@types:message(), binary()) -> update().
new_command_update(Raw, Message, Text) ->
    {command_update, get_sender_id(Message), erlang:element(2, erlang:element(15, Message)), extract_command(Text), Message, Raw}.

-spec is_command_entity(telega@model@types:message_entity()) -> boolean().
is_command_entity(Entity) ->
    (erlang:element(2, Entity) =:= ~"bot_command") andalso (erlang:element(3, Entity) =:= 0).

-spec is_command_update(binary(), telega@model@types:update()) -> boolean().
is_command_update(Text, Raw_update) ->
    gleam@bool:guard(not gleam_stdlib:string_starts_with(Text, ~"/"), false, fun() ->
        case erlang:element(3, Raw_update) of
            {some, Message} ->
                case erlang:element(36, Message) of
                    {some, Entities} ->
                        gleam@list:any(Entities, fun is_command_entity/1);

                    none ->
                        false
                end;

            none ->
                false
        end
    end).

-spec decode_text_message(telega@model@types:update(), telega@model@types:message(), binary()) -> update().
decode_text_message(Raw_update, Message, Text) ->
    case is_command_update(Text, Raw_update) of
        true ->
            new_command_update(Raw_update, Message, Text);

        false ->
            new_text_update(Raw_update, Message, Text)
    end.

-spec new_web_app_data_update(telega@model@types:update(), telega@model@types:message(), telega@model@types:web_app_data()) -> update().
new_web_app_data_update(Raw, Message, Web_app_data) ->
    {web_app_update, get_sender_id(Message), erlang:element(2, erlang:element(15, Message)), Web_app_data, Message, Raw}.

-spec new_voice_update(telega@model@types:update(), telega@model@types:message(), telega@model@types:voice()) -> update().
new_voice_update(Raw, Message, Voice) ->
    {voice_update, get_sender_id(Message), erlang:element(2, erlang:element(15, Message)), Voice, Message, Raw}.

-spec new_audio_update(telega@model@types:update(), telega@model@types:message(), telega@model@types:audio()) -> update().
new_audio_update(Raw, Message, Audio) ->
    {audio_update, get_sender_id(Message), erlang:element(2, erlang:element(15, Message)), Audio, Message, Raw}.

-spec new_video_update(telega@model@types:update(), telega@model@types:message(), telega@model@types:video()) -> update().
new_video_update(Raw, Message, Video) ->
    {video_update, get_sender_id(Message), erlang:element(2, erlang:element(15, Message)), Video, Message, Raw}.

-spec new_photo_update(telega@model@types:update(), telega@model@types:message(), list(telega@model@types:photo_size())) -> update().
new_photo_update(Raw, Message, Photos) ->
    {photo_update, get_sender_id(Message), erlang:element(2, erlang:element(15, Message)), Photos, Message, Raw}.

-spec decode_message_update(telega@model@types:update(), telega@model@types:message()) -> update().
decode_message_update(Raw_update, Message) ->
    case {erlang:element(46, Message), erlang:element(49, Message), erlang:element(42, Message), erlang:element(51, Message), erlang:element(120, Message), erlang:element(35, Message)} of
        {{some, Photos}, _, _, _, _, _} ->
            new_photo_update(Raw_update, Message, Photos);

        {_, {some, Video}, _, _, _, _} ->
            new_video_update(Raw_update, Message, Video);

        {_, _, {some, Audio}, _, _, _} ->
            new_audio_update(Raw_update, Message, Audio);

        {_, _, _, {some, Voice}, _, _} ->
            new_voice_update(Raw_update, Message, Voice);

        {_, _, _, _, {some, Web_app_data}, _} ->
            new_web_app_data_update(Raw_update, Message, Web_app_data);

        {_, _, _, _, _, {some, Text}} ->
            decode_text_message(Raw_update, Message, Text);

        {_, _, _, _, _, none} ->
            new_message_update(Raw_update, Message)
    end.

-spec on_field(gleam@option:option(ACKW), telega@model@types:update(), fun((telega@model@types:update(), ACKW) -> update()), fun(() -> update())) -> update().
-doc(~" Dispatch on the first update field Telegram filled in. The value comes out
 of the same `case` that tests it, so the chain is total by construction —
 no guard to keep in sync with an assertion.").
on_field(Field, Raw_update, Build, Otherwise) ->
    case Field of
        {some, Value} ->
            Build(Raw_update, Value);

        none ->
            Otherwise()
    end.

-spec new_message_generation_stopped_update(telega@model@types:update(), telega@model@types:message_generation_stopped()) -> update().
new_message_generation_stopped_update(Raw, Stopped_message_generation) ->
    {message_generation_stopped_update, -1, erlang:element(2, erlang:element(2, Stopped_message_generation)), Stopped_message_generation, Raw}.

-spec new_subscription_update(telega@model@types:update(), telega@model@types:bot_subscription_updated()) -> update().
new_subscription_update(Raw, Subscription) ->
    {subscription_update, erlang:element(2, erlang:element(2, Subscription)), erlang:element(2, erlang:element(2, Subscription)), Subscription, Raw}.

-spec new_managed_bot_update(telega@model@types:update(), telega@model@types:managed_bot_updated()) -> update().
new_managed_bot_update(Raw, Managed_bot) ->
    {managed_bot_update, erlang:element(2, erlang:element(2, Managed_bot)), erlang:element(2, erlang:element(2, Managed_bot)), Managed_bot, Raw}.

-spec new_removed_chat_boost_update(telega@model@types:update(), telega@model@types:chat_boost_removed()) -> update().
new_removed_chat_boost_update(Raw, Removed_chat_boost) ->
    {removed_chat_boost, erlang:element(2, erlang:element(2, Removed_chat_boost)), erlang:element(2, erlang:element(2, Removed_chat_boost)), Removed_chat_boost, Raw}.

-spec new_chat_boost_update(telega@model@types:update(), telega@model@types:chat_boost_updated()) -> update().
new_chat_boost_update(Raw, Chat_boost) ->
    {chat_boost_update, erlang:element(2, erlang:element(2, Chat_boost)), erlang:element(2, erlang:element(2, Chat_boost)), Chat_boost, Raw}.

-spec new_chat_join_request_update(telega@model@types:update(), telega@model@types:chat_join_request()) -> update().
new_chat_join_request_update(Raw, Chat_join_request) ->
    {chat_join_request_update, erlang:element(2, erlang:element(3, Chat_join_request)), erlang:element(2, erlang:element(2, Chat_join_request)), Chat_join_request, Raw}.

-spec new_chat_member_update(telega@model@types:update(), telega@model@types:chat_member_updated()) -> update().
new_chat_member_update(Raw, Chat_member) ->
    {chat_member_update, erlang:element(2, erlang:element(3, Chat_member)), erlang:element(2, erlang:element(2, Chat_member)), Chat_member, Raw}.

-spec new_my_chat_member_update(telega@model@types:update(), telega@model@types:chat_member_updated()) -> update().
new_my_chat_member_update(Raw, My_chat_member) ->
    {my_chat_member_update, erlang:element(2, erlang:element(3, My_chat_member)), erlang:element(2, erlang:element(2, My_chat_member)), My_chat_member, Raw}.

-spec new_poll_answer_update(telega@model@types:update(), telega@model@types:poll_answer()) -> update().
new_poll_answer_update(Raw, Poll_answer) ->
    From_id = case erlang:element(4, Poll_answer) of
        {some, User} ->
            erlang:element(2, User);

        none ->
            telega@internal@log:warning(<<"PollAnswer received with neither user nor voter_chat. Poll ID: "/utf8, (erlang:element(2, Poll_answer))/binary>>),
            0
    end,
    Chat_id = case erlang:element(3, Poll_answer) of
        {some, Chat} ->
            erlang:element(2, Chat);

        none ->
            case erlang:element(4, Poll_answer) of
                {some, User@1} ->
                    erlang:element(2, User@1);

                none ->
                    telega@internal@log:warning(<<"PollAnswer received with neither user nor voter_chat. Poll ID: "/utf8, (erlang:element(2, Poll_answer))/binary>>),
                    0
            end
    end,
    {poll_answer_update, From_id, Chat_id, Poll_answer, Raw}.

-spec new_poll_update(telega@model@types:update(), telega@model@types:poll()) -> update().
new_poll_update(Raw, Poll) ->
    {poll_update, -1, -1, Poll, Raw}.

-spec new_paid_media_purchase_update(telega@model@types:update(), telega@model@types:paid_media_purchased()) -> update().
new_paid_media_purchase_update(Raw, Paid_media_purchased) ->
    {paid_media_purchase_update, erlang:element(2, erlang:element(2, Paid_media_purchased)), erlang:element(2, erlang:element(2, Paid_media_purchased)), Paid_media_purchased, Raw}.

-spec new_pre_checkout_query_update(telega@model@types:update(), telega@model@types:pre_checkout_query()) -> update().
new_pre_checkout_query_update(Raw, Pre_checkout_query) ->
    {pre_checkout_query_update, erlang:element(2, erlang:element(3, Pre_checkout_query)), erlang:element(2, erlang:element(3, Pre_checkout_query)), Pre_checkout_query, Raw}.

-spec new_shipping_query_update(telega@model@types:update(), telega@model@types:shipping_query()) -> update().
new_shipping_query_update(Raw, Shipping_query) ->
    {shipping_query_update, erlang:element(2, erlang:element(3, Shipping_query)), erlang:element(2, erlang:element(3, Shipping_query)), Shipping_query, Raw}.

-spec new_callback_query_update(telega@model@types:update(), telega@model@types:callback_query()) -> update().
new_callback_query_update(Raw, Callback_query) ->
    {callback_query_update, erlang:element(2, erlang:element(3, Callback_query)), case erlang:element(4, Callback_query) of
        {some, Message} ->
            case Message of
                {message_maybe_inaccessible_message, Message@1} ->
                    erlang:element(2, erlang:element(15, Message@1));

                {inaccessible_message_maybe_inaccessible_message, Inaccessible} ->
                    erlang:element(2, erlang:element(2, Inaccessible))
            end;

        none ->
            erlang:element(2, erlang:element(3, Callback_query))
    end, Callback_query, Raw}.

-spec new_chosen_inline_result_update(telega@model@types:update(), telega@model@types:chosen_inline_result()) -> update().
new_chosen_inline_result_update(Raw, Chosen_inline_result) ->
    {chosen_inline_result_update, erlang:element(2, erlang:element(3, Chosen_inline_result)), erlang:element(2, erlang:element(3, Chosen_inline_result)), Chosen_inline_result, Raw}.

-spec new_inline_query_update(telega@model@types:update(), telega@model@types:inline_query()) -> update().
new_inline_query_update(Raw, Inline_query) ->
    {inline_query_update, erlang:element(2, erlang:element(3, Inline_query)), erlang:element(2, erlang:element(3, Inline_query)), Inline_query, Raw}.

-spec new_message_reaction_count_update(telega@model@types:update(), telega@model@types:message_reaction_count_updated()) -> update().
new_message_reaction_count_update(Raw, Message_reaction_count) ->
    {message_reaction_count_update, erlang:element(2, erlang:element(2, Message_reaction_count)), erlang:element(2, erlang:element(2, Message_reaction_count)), Message_reaction_count, Raw}.

-spec new_message_reaction_update(telega@model@types:update(), telega@model@types:message_reaction_updated()) -> update().
new_message_reaction_update(Raw, Message_reaction) ->
    {message_reaction_update, case {erlang:element(4, Message_reaction), erlang:element(5, Message_reaction)} of
        {_, {some, Actor_chat}} ->
            erlang:element(2, Actor_chat);

        {{some, User}, _} ->
            erlang:element(2, User);

        {_, _} ->
            erlang:element(2, erlang:element(2, Message_reaction))
    end, erlang:element(2, erlang:element(2, Message_reaction)), Message_reaction, Raw}.

-spec new_guest_message_update(telega@model@types:update(), telega@model@types:message()) -> update().
new_guest_message_update(Raw, Guest_message) ->
    {guest_message_update, get_sender_id(Guest_message), erlang:element(2, erlang:element(15, Guest_message)), Guest_message, Raw}.

-spec new_deleted_business_message_update(telega@model@types:update(), telega@model@types:business_messages_deleted()) -> update().
new_deleted_business_message_update(Raw, Deleted_business_messages) ->
    {deleted_business_message_update, erlang:element(2, erlang:element(3, Deleted_business_messages)), erlang:element(2, erlang:element(3, Deleted_business_messages)), Deleted_business_messages, Raw}.

-spec new_edited_business_message_update(telega@model@types:update(), telega@model@types:message()) -> update().
new_edited_business_message_update(Raw, Edited_business_message) ->
    {edited_business_message_update, case erlang:element(5, Edited_business_message) of
        {some, User} ->
            erlang:element(2, User);

        none ->
            erlang:element(2, erlang:element(15, Edited_business_message))
    end, erlang:element(2, erlang:element(15, Edited_business_message)), Edited_business_message, Raw}.

-spec new_business_message_update(telega@model@types:update(), telega@model@types:message()) -> update().
new_business_message_update(Raw, Business_message) ->
    {business_message_update, case erlang:element(5, Business_message) of
        {some, User} ->
            erlang:element(2, User);

        none ->
            erlang:element(2, erlang:element(15, Business_message))
    end, erlang:element(2, erlang:element(15, Business_message)), Business_message, Raw}.

-spec new_business_connection_update(telega@model@types:update(), telega@model@types:business_connection()) -> update().
new_business_connection_update(Raw, Business_connection) ->
    {business_connection_update, erlang:element(2, erlang:element(3, Business_connection)), erlang:element(4, Business_connection), Business_connection, Raw}.

-spec new_edited_channel_post_update(telega@model@types:update(), telega@model@types:message()) -> update().
new_edited_channel_post_update(Raw, Edited_channel_post) ->
    {edited_channel_post_update, get_sender_id(Edited_channel_post), erlang:element(2, erlang:element(15, Edited_channel_post)), Edited_channel_post, Raw}.

-spec new_channel_post_update(telega@model@types:update(), telega@model@types:message()) -> update().
new_channel_post_update(Raw, Channel_post) ->
    {channel_post_update, get_sender_id(Channel_post), erlang:element(2, erlang:element(15, Channel_post)), Channel_post, Raw}.

-spec new_edited_message_update(telega@model@types:update(), telega@model@types:message()) -> update().
new_edited_message_update(Raw, Edited_message) ->
    {edited_message_update, get_sender_id(Edited_message), erlang:element(2, erlang:element(15, Edited_message)), Edited_message, Raw}.

-spec raw_to_update(telega@model@types:update()) -> update().
-doc(~" Decode a update from the Telegram API to `Update` instance.

 One `on_field` line per field of the spec's `Update` type, `message`
 last because it dispatches further on the message's own content. The
 chain is generated, so a new update kind cannot be forgotten here.").
raw_to_update(Raw_update) ->
    on_field(erlang:element(4, Raw_update), Raw_update, fun new_edited_message_update/2, fun() ->
        on_field(erlang:element(5, Raw_update), Raw_update, fun new_channel_post_update/2, fun() ->
            on_field(erlang:element(6, Raw_update), Raw_update, fun new_edited_channel_post_update/2, fun() ->
                on_field(erlang:element(7, Raw_update), Raw_update, fun new_business_connection_update/2, fun() ->
                    on_field(erlang:element(8, Raw_update), Raw_update, fun new_business_message_update/2, fun() ->
                        on_field(erlang:element(9, Raw_update), Raw_update, fun new_edited_business_message_update/2, fun() ->
                            on_field(erlang:element(10, Raw_update), Raw_update, fun new_deleted_business_message_update/2, fun() ->
                                on_field(erlang:element(11, Raw_update), Raw_update, fun new_guest_message_update/2, fun() ->
                                    on_field(erlang:element(12, Raw_update), Raw_update, fun new_message_reaction_update/2, fun() ->
                                        on_field(erlang:element(13, Raw_update), Raw_update, fun new_message_reaction_count_update/2, fun() ->
                                            on_field(erlang:element(14, Raw_update), Raw_update, fun new_inline_query_update/2, fun() ->
                                                on_field(erlang:element(15, Raw_update), Raw_update, fun new_chosen_inline_result_update/2, fun() ->
                                                    on_field(erlang:element(16, Raw_update), Raw_update, fun new_callback_query_update/2, fun() ->
                                                        on_field(erlang:element(17, Raw_update), Raw_update, fun new_shipping_query_update/2, fun() ->
                                                            on_field(erlang:element(18, Raw_update), Raw_update, fun new_pre_checkout_query_update/2, fun() ->
                                                                on_field(erlang:element(19, Raw_update), Raw_update, fun new_paid_media_purchase_update/2, fun() ->
                                                                    on_field(erlang:element(20, Raw_update), Raw_update, fun new_poll_update/2, fun() ->
                                                                        on_field(erlang:element(21, Raw_update), Raw_update, fun new_poll_answer_update/2, fun() ->
                                                                            on_field(erlang:element(22, Raw_update), Raw_update, fun new_my_chat_member_update/2, fun() ->
                                                                                on_field(erlang:element(23, Raw_update), Raw_update, fun new_chat_member_update/2, fun() ->
                                                                                    on_field(erlang:element(24, Raw_update), Raw_update, fun new_chat_join_request_update/2, fun() ->
                                                                                        on_field(erlang:element(25, Raw_update), Raw_update, fun new_chat_boost_update/2, fun() ->
                                                                                            on_field(erlang:element(26, Raw_update), Raw_update, fun new_removed_chat_boost_update/2, fun() ->
                                                                                                on_field(erlang:element(27, Raw_update), Raw_update, fun new_managed_bot_update/2, fun() ->
                                                                                                    on_field(erlang:element(28, Raw_update), Raw_update, fun new_subscription_update/2, fun() ->
                                                                                                        on_field(erlang:element(29, Raw_update), Raw_update, fun new_message_generation_stopped_update/2, fun() ->
                                                                                                            on_field(erlang:element(3, Raw_update), Raw_update, fun decode_message_update/2, fun() ->
                                                                                                                telega@internal@log:warning(<<"Unknown update: "/utf8, (gleam@string:inspect(Raw_update))/binary>>),
                                                                                                                {unknown_update, -1, -1, Raw_update}
                                                                                                            end)
                                                                                                        end)
                                                                                                    end)
                                                                                                end)
                                                                                            end)
                                                                                        end)
                                                                                    end)
                                                                                end)
                                                                            end)
                                                                        end)
                                                                    end)
                                                                end)
                                                            end)
                                                        end)
                                                    end)
                                                end)
                                            end)
                                        end)
                                    end)
                                end)
                            end)
                        end)
                    end)
                end)
            end)
        end)
    end).

-spec raw(update()) -> telega@model@types:update().
-doc(~" Get the original raw `ModelUpdate` behind any typed update. Useful when you
 need a field that the typed variant does not surface (e.g. the sender's
 `language_code`).").
raw(Update) ->
    case Update of
        {text_update, _, _, _, _, Raw} ->
            Raw;

        {command_update, _, _, _, _, Raw@1} ->
            Raw@1;

        {message_update, _, _, _, Raw@2} ->
            Raw@2;

        {photo_update, _, _, _, _, Raw@3} ->
            Raw@3;

        {video_update, _, _, _, _, Raw@4} ->
            Raw@4;

        {audio_update, _, _, _, _, Raw@5} ->
            Raw@5;

        {voice_update, _, _, _, _, Raw@6} ->
            Raw@6;

        {media_group_update, _, _, _, _, Raw@7} ->
            Raw@7;

        {web_app_update, _, _, _, _, Raw@8} ->
            Raw@8;

        {callback_query_update, _, _, _, Raw@9} ->
            Raw@9;

        {channel_post_update, _, _, _, Raw@10} ->
            Raw@10;

        {edited_message_update, _, _, _, Raw@11} ->
            Raw@11;

        {edited_channel_post_update, _, _, _, Raw@12} ->
            Raw@12;

        {business_connection_update, _, _, _, Raw@13} ->
            Raw@13;

        {business_message_update, _, _, _, Raw@14} ->
            Raw@14;

        {chat_join_request_update, _, _, _, Raw@15} ->
            Raw@15;

        {chat_member_update, _, _, _, Raw@16} ->
            Raw@16;

        {chosen_inline_result_update, _, _, _, Raw@17} ->
            Raw@17;

        {deleted_business_message_update, _, _, _, Raw@18} ->
            Raw@18;

        {edited_business_message_update, _, _, _, Raw@19} ->
            Raw@19;

        {inline_query_update, _, _, _, Raw@20} ->
            Raw@20;

        {message_reaction_count_update, _, _, _, Raw@21} ->
            Raw@21;

        {message_reaction_update, _, _, _, Raw@22} ->
            Raw@22;

        {my_chat_member_update, _, _, _, Raw@23} ->
            Raw@23;

        {paid_media_purchase_update, _, _, _, Raw@24} ->
            Raw@24;

        {poll_answer_update, _, _, _, Raw@25} ->
            Raw@25;

        {poll_update, _, _, _, Raw@26} ->
            Raw@26;

        {pre_checkout_query_update, _, _, _, Raw@27} ->
            Raw@27;

        {removed_chat_boost, _, _, _, Raw@28} ->
            Raw@28;

        {chat_boost_update, _, _, _, Raw@29} ->
            Raw@29;

        {shipping_query_update, _, _, _, Raw@30} ->
            Raw@30;

        {managed_bot_update, _, _, _, Raw@31} ->
            Raw@31;

        {guest_message_update, _, _, _, Raw@32} ->
            Raw@32;

        {subscription_update, _, _, _, Raw@33} ->
            Raw@33;

        {message_generation_stopped_update, _, _, _, Raw@34} ->
            Raw@34;

        {unknown_update, _, _, Raw@35} ->
            Raw@35
    end.

-spec empty_raw_update() -> telega@model@types:update().
empty_raw_update() ->
    {update, 0, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none}.

-spec background_update(integer(), integer()) -> update().
-doc(~" A stand-in update for work happening outside the update cycle.

 It carries only the ids `telega.background_context` needs to address a
 chat; there is no Telegram event behind it. `UnknownUpdate` is deliberate —
 nothing routes it, and the dialog engine reads it as \"not the user sending
 a message\", so a background re-render edits the live message rather than
 resending it below one.").
background_update(Chat_id, User_id) ->
    {unknown_update, User_id, Chat_id, empty_raw_update()}.

-spec chat(update()) -> gleam@option:option(telega@model@types:chat()).
-doc(~" The chat an update happened in, when it happened in one.

 `None` for updates that carry no chat at all — inline queries, chosen
 inline results, polls, poll answers, shipping and pre-checkout queries,
 business connections, and updates this version cannot interpret. Those
 still have a `chat_id` (it is what the session key is built from), but it
 is a stand-in, not a chat: filtering on its sign is how an inline query
 ends up looking like a private chat.").
chat(Update) ->
    case Update of
        {text_update, _, _, _, Message, _} ->
            {some, erlang:element(15, Message)};

        {command_update, _, _, _, Message, _} ->
            {some, erlang:element(15, Message)};

        {message_update, _, _, Message, _} ->
            {some, erlang:element(15, Message)};

        {photo_update, _, _, _, Message, _} ->
            {some, erlang:element(15, Message)};

        {video_update, _, _, _, Message, _} ->
            {some, erlang:element(15, Message)};

        {audio_update, _, _, _, Message, _} ->
            {some, erlang:element(15, Message)};

        {voice_update, _, _, _, Message, _} ->
            {some, erlang:element(15, Message)};

        {web_app_update, _, _, _, Message, _} ->
            {some, erlang:element(15, Message)};

        {edited_message_update, _, _, Message, _} ->
            {some, erlang:element(15, Message)};

        {business_message_update, _, _, Message, _} ->
            {some, erlang:element(15, Message)};

        {edited_business_message_update, _, _, Message, _} ->
            {some, erlang:element(15, Message)};

        {guest_message_update, _, _, Message, _} ->
            {some, erlang:element(15, Message)};

        {channel_post_update, _, _, Post, _} ->
            {some, erlang:element(15, Post)};

        {edited_channel_post_update, _, _, Post, _} ->
            {some, erlang:element(15, Post)};

        {media_group_update, _, _, _, Messages, _} ->
            case Messages of
                [Message@1 | _] ->
                    {some, erlang:element(15, Message@1)};

                [] ->
                    none
            end;

        {callback_query_update, _, _, Query, _} ->
            case erlang:element(4, Query) of
                {some, {message_maybe_inaccessible_message, Message@2}} ->
                    {some, erlang:element(15, Message@2)};

                {some, {inaccessible_message_maybe_inaccessible_message, Message@3}} ->
                    {some, erlang:element(2, Message@3)};

                none ->
                    none
            end;

        {deleted_business_message_update, _, _, Business_messages_deleted, _} ->
            {some, erlang:element(3, Business_messages_deleted)};

        {message_reaction_update, _, _, Message_reaction_updated, _} ->
            {some, erlang:element(2, Message_reaction_updated)};

        {message_reaction_count_update, _, _, Message_reaction_count_updated, _} ->
            {some, erlang:element(2, Message_reaction_count_updated)};

        {my_chat_member_update, _, _, Chat_member_updated, _} ->
            {some, erlang:element(2, Chat_member_updated)};

        {chat_member_update, _, _, Chat_member_updated, _} ->
            {some, erlang:element(2, Chat_member_updated)};

        {chat_join_request_update, _, _, Chat_join_request, _} ->
            {some, erlang:element(2, Chat_join_request)};

        {chat_boost_update, _, _, Chat_boost, _} ->
            {some, erlang:element(2, Chat_boost)};

        {removed_chat_boost, _, _, Removed_chat_boost, _} ->
            {some, erlang:element(2, Removed_chat_boost)};

        {business_connection_update, _, _, _, _} ->
            none;

        {chosen_inline_result_update, _, _, _, _} ->
            none;

        {inline_query_update, _, _, _, _} ->
            none;

        {paid_media_purchase_update, _, _, _, _} ->
            none;

        {poll_answer_update, _, _, _, _} ->
            none;

        {poll_update, _, _, _, _} ->
            none;

        {pre_checkout_query_update, _, _, _, _} ->
            none;

        {shipping_query_update, _, _, _, _} ->
            none;

        {managed_bot_update, _, _, _, _} ->
            none;

        {subscription_update, _, _, _, _} ->
            none;

        {message_generation_stopped_update, _, _, _, _} ->
            none;

        {unknown_update, _, _, _} ->
            none
    end.

-spec message(update()) -> gleam@option:option(telega@model@types:message()).
-doc(~" The message an update carries, when it carries one.

 `None` for updates that are not about a message at all — callback queries
 (the pressed message is `query.message`, which may be inaccessible), inline
 queries, polls, chat member changes, boosts. `MediaGroupUpdate` answers with
 the album's first message, so content filters read the album's own flags.

 This is what the content filters in `telega/router` (`is_reply`,
 `is_forwarded`, `has_entity`, …) read.").
message(Update) ->
    case Update of
        {text_update, _, _, _, Message, _} ->
            {some, Message};

        {command_update, _, _, _, Message, _} ->
            {some, Message};

        {message_update, _, _, Message, _} ->
            {some, Message};

        {photo_update, _, _, _, Message, _} ->
            {some, Message};

        {video_update, _, _, _, Message, _} ->
            {some, Message};

        {audio_update, _, _, _, Message, _} ->
            {some, Message};

        {voice_update, _, _, _, Message, _} ->
            {some, Message};

        {web_app_update, _, _, _, Message, _} ->
            {some, Message};

        {edited_message_update, _, _, Message, _} ->
            {some, Message};

        {business_message_update, _, _, Message, _} ->
            {some, Message};

        {edited_business_message_update, _, _, Message, _} ->
            {some, Message};

        {guest_message_update, _, _, Message, _} ->
            {some, Message};

        {channel_post_update, _, _, Post, _} ->
            {some, Post};

        {edited_channel_post_update, _, _, Post, _} ->
            {some, Post};

        {media_group_update, _, _, _, Messages, _} ->
            _pipe = gleam@list:first(Messages),
            gleam@option:from_result(_pipe);

        {business_connection_update, _, _, _, _} ->
            none;

        {callback_query_update, _, _, _, _} ->
            none;

        {chat_boost_update, _, _, _, _} ->
            none;

        {chat_join_request_update, _, _, _, _} ->
            none;

        {chat_member_update, _, _, _, _} ->
            none;

        {chosen_inline_result_update, _, _, _, _} ->
            none;

        {deleted_business_message_update, _, _, _, _} ->
            none;

        {inline_query_update, _, _, _, _} ->
            none;

        {managed_bot_update, _, _, _, _} ->
            none;

        {message_generation_stopped_update, _, _, _, _} ->
            none;

        {message_reaction_count_update, _, _, _, _} ->
            none;

        {message_reaction_update, _, _, _, _} ->
            none;

        {my_chat_member_update, _, _, _, _} ->
            none;

        {paid_media_purchase_update, _, _, _, _} ->
            none;

        {poll_answer_update, _, _, _, _} ->
            none;

        {poll_update, _, _, _, _} ->
            none;

        {pre_checkout_query_update, _, _, _, _} ->
            none;

        {removed_chat_boost, _, _, _, _} ->
            none;

        {shipping_query_update, _, _, _, _} ->
            none;

        {subscription_update, _, _, _, _} ->
            none;

        {unknown_update, _, _, _} ->
            none
    end.

-spec target_message(update()) -> gleam@option:option(telega@model@types:message()).
-doc(~" The message a reply to this update lands next to: the update's own
 message, or, for a callback query, the message the pressed button sits on.").
target_message(Update) ->
    case Update of
        {callback_query_update, _, _, Query, _} ->
            case erlang:element(4, Query) of
                {some, {message_maybe_inaccessible_message, Message}} ->
                    {some, Message};

                _ ->
                    none
            end;

        _ ->
            message(Update)
    end.

-spec message_thread_id(update()) -> gleam@option:option(integer()).
-doc(~" The forum topic the update's message was sent in, when it was sent in one.

 `None` in a plain chat, in a forum's General topic and for an update that
 carries no message. A reply in a non-forum supergroup also has a
 `message_thread_id` (the root of its reply chain), which the Bot API
 rejects on a send, so this answers only for a topic message. For a
 callback query it is the topic of the message the button sits on.

 Every `reply.*` send passes it on, so a reply lands in the topic it was
 asked in rather than in General.").
message_thread_id(Update) ->
    gleam@option:then(target_message(Update), fun(Message) ->
        case erlang:element(17, Message) of
            {some, true} ->
                erlang:element(3, Message);

            _ ->
                none
        end
    end).

-spec business_connection_id(update()) -> gleam@option:option(binary()).
-doc(~" The business connection the update's message came through, when it came
 through one. A message in a business chat can only be sent or edited with
 it; every `reply.*` call passes it on.").
business_connection_id(Update) ->
    gleam@option:then(target_message(Update), fun(Message) ->
        erlang:element(14, Message)
    end).

-spec direct_messages_topic_id(update()) -> gleam@option:option(integer()).
-doc(~" The topic of a channel's direct messages chat the update's message is in,
 when it is in one. A send to such a chat has to name it; every `reply.*`
 send passes it on.").
direct_messages_topic_id(Update) ->
    gleam@option:then(target_message(Update), fun(Message) ->
        gleam@option:map(erlang:element(4, Message), fun(Topic) ->
            erlang:element(2, Topic)
        end)
    end).

-spec to_string(update()) -> binary().
to_string(Update) ->
    case Update of
        {command_update, From_id, _, Command, _, _} ->
            <<<<<<"command \""/utf8, (erlang:element(3, Command))/binary>>/binary, "\" from "/utf8>>/binary, (erlang:integer_to_binary(From_id))/binary>>;

        {text_update, From_id@1, _, Text, _, _} ->
            <<<<<<"text \""/utf8, Text/binary>>/binary, "\" from "/utf8>>/binary, (erlang:integer_to_binary(From_id@1))/binary>>;

        {message_update, From_id@2, _, Message, _} ->
            <<<<<<"message "/utf8, (erlang:integer_to_binary(erlang:element(2, Message)))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@2))/binary>>;

        {photo_update, From_id@3, _, _, _, _} ->
            <<"photo from "/utf8, (erlang:integer_to_binary(From_id@3))/binary>>;

        {video_update, From_id@4, _, Video, _, _} ->
            <<<<<<"video "/utf8, (erlang:element(2, Video))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@4))/binary>>;

        {audio_update, From_id@5, _, Audio, _, _} ->
            <<<<<<"audio "/utf8, (erlang:element(2, Audio))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@5))/binary>>;

        {voice_update, From_id@6, _, Voice, _, _} ->
            <<<<<<"voice "/utf8, (erlang:element(2, Voice))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@6))/binary>>;

        {media_group_update, From_id@7, _, Media_group_id, Messages, _} ->
            <<<<<<<<<<"media group "/utf8, Media_group_id/binary>>/binary, " with "/utf8>>/binary, (erlang:integer_to_binary(erlang:length(Messages)))/binary>>/binary, " items from "/utf8>>/binary, (erlang:integer_to_binary(From_id@7))/binary>>;

        {web_app_update, From_id@8, _, Web_app_data, _, _} ->
            <<<<<<"web app "/utf8, (erlang:element(2, Web_app_data))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@8))/binary>>;

        {callback_query_update, From_id@9, _, Query, _} ->
            <<<<<<"callback query "/utf8, (gleam@option:unwrap(erlang:element(7, Query), ~"no data"))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@9))/binary>>;

        {channel_post_update, From_id@10, _, Post, _} ->
            <<<<<<"channel post "/utf8, (erlang:integer_to_binary(erlang:element(2, Post)))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@10))/binary>>;

        {edited_message_update, From_id@11, _, Message@1, _} ->
            <<<<<<"edited message "/utf8, (erlang:integer_to_binary(erlang:element(2, Message@1)))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@11))/binary>>;

        {edited_channel_post_update, From_id@12, _, Post@1, _} ->
            <<<<<<"edited channel post "/utf8, (erlang:integer_to_binary(erlang:element(2, Post@1)))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@12))/binary>>;

        {business_connection_update, From_id@13, _, Business_connection, _} ->
            <<<<<<"business connection "/utf8, (erlang:element(2, Business_connection))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@13))/binary>>;

        {business_message_update, From_id@14, _, Message@2, _} ->
            <<<<<<"business message "/utf8, (erlang:integer_to_binary(erlang:element(2, Message@2)))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@14))/binary>>;

        {chat_join_request_update, From_id@15, _, Chat_join_request, _} ->
            <<<<<<"chat join request "/utf8, (erlang:integer_to_binary(erlang:element(2, erlang:element(2, Chat_join_request))))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@15))/binary>>;

        {chat_member_update, From_id@16, _, Chat_member_updated, _} ->
            <<<<<<"chat member update "/utf8, (erlang:integer_to_binary(erlang:element(2, erlang:element(2, Chat_member_updated))))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@16))/binary>>;

        {chosen_inline_result_update, From_id@17, _, Chosen_inline_result, _} ->
            <<<<<<"chosen inline result "/utf8, (erlang:element(2, Chosen_inline_result))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@17))/binary>>;

        {deleted_business_message_update, From_id@18, _, Business_messages_deleted, _} ->
            <<<<<<"deleted business message "/utf8, (erlang:integer_to_binary(erlang:element(2, erlang:element(3, Business_messages_deleted))))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@18))/binary>>;

        {edited_business_message_update, From_id@19, _, Message@3, _} ->
            <<<<<<"edited business message "/utf8, (erlang:integer_to_binary(erlang:element(2, Message@3)))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@19))/binary>>;

        {inline_query_update, From_id@20, _, Inline_query, _} ->
            <<<<<<"inline query "/utf8, (erlang:element(2, Inline_query))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@20))/binary>>;

        {message_reaction_count_update, From_id@21, _, Message_reaction_count_updated, _} ->
            <<<<<<"message reaction count update "/utf8, (erlang:integer_to_binary(erlang:element(2, erlang:element(2, Message_reaction_count_updated))))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@21))/binary>>;

        {message_reaction_update, From_id@22, _, Message_reaction_updated, _} ->
            <<<<<<"message reaction update "/utf8, (erlang:integer_to_binary(erlang:element(2, erlang:element(2, Message_reaction_updated))))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@22))/binary>>;

        {my_chat_member_update, From_id@23, _, Chat_member_updated@1, _} ->
            <<<<<<"my chat member update "/utf8, (erlang:integer_to_binary(erlang:element(2, erlang:element(2, Chat_member_updated@1))))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@23))/binary>>;

        {paid_media_purchase_update, From_id@24, _, _, _} ->
            <<"paid media purchase from "/utf8, (erlang:integer_to_binary(From_id@24))/binary>>;

        {poll_answer_update, From_id@25, _, Poll_answer, _} ->
            <<<<<<"poll answer "/utf8, (erlang:element(2, Poll_answer))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@25))/binary>>;

        {poll_update, From_id@26, _, Poll, _} ->
            <<<<<<"poll "/utf8, (erlang:element(2, Poll))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@26))/binary>>;

        {pre_checkout_query_update, From_id@27, _, Pre_checkout_query, _} ->
            <<<<<<"pre checkout query "/utf8, (erlang:element(2, Pre_checkout_query))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@27))/binary>>;

        {removed_chat_boost, From_id@28, _, Removed_chat_boost, _} ->
            <<<<<<"removed chat boost "/utf8, (erlang:integer_to_binary(erlang:element(2, erlang:element(2, Removed_chat_boost))))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@28))/binary>>;

        {chat_boost_update, From_id@29, _, Chat_boost, _} ->
            <<<<<<"chat boost "/utf8, (erlang:integer_to_binary(erlang:element(2, erlang:element(2, Chat_boost))))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@29))/binary>>;

        {unknown_update, _, _, Raw} ->
            <<"unknown update "/utf8, (erlang:integer_to_binary(erlang:element(2, Raw)))/binary>>;

        {shipping_query_update, From_id@30, _, Shipping_query, _} ->
            <<<<<<"shipping query "/utf8, (erlang:element(2, Shipping_query))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@30))/binary>>;

        {managed_bot_update, From_id@31, _, Managed_bot, _} ->
            <<<<<<"managed bot "/utf8, (erlang:integer_to_binary(erlang:element(2, erlang:element(3, Managed_bot))))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@31))/binary>>;

        {guest_message_update, From_id@32, _, Message@4, _} ->
            <<<<<<"guest message "/utf8, (erlang:integer_to_binary(erlang:element(2, Message@4)))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@32))/binary>>;

        {subscription_update, From_id@33, _, Subscription, _} ->
            <<<<<<"subscription "/utf8, (erlang:element(4, Subscription))/binary>>/binary, " from "/utf8>>/binary, (erlang:integer_to_binary(From_id@33))/binary>>;

        {message_generation_stopped_update, _, _, Stopped_message_generation, _} ->
            <<<<<<"message generation stopped for draft "/utf8, (erlang:integer_to_binary(erlang:element(4, Stopped_message_generation)))/binary>>/binary, " in chat "/utf8>>/binary, (erlang:integer_to_binary(erlang:element(2, erlang:element(2, Stopped_message_generation))))/binary>>
    end.

-spec type_to_string(update()) -> binary().
-doc(~" Returns a short snake_case tag for the update variant,
 e.g. `\"text\"`, `\"command\"`, `\"callback_query\"`.
 Used as the `update_type` metadata in telemetry events.").
type_to_string(Update) ->
    case Update of
        {text_update, _, _, _, _, _} ->
            ~"text";

        {command_update, _, _, _, _, _} ->
            ~"command";

        {photo_update, _, _, _, _, _} ->
            ~"photo";

        {video_update, _, _, _, _, _} ->
            ~"video";

        {audio_update, _, _, _, _, _} ->
            ~"audio";

        {voice_update, _, _, _, _, _} ->
            ~"voice";

        {media_group_update, _, _, _, _, _} ->
            ~"media_group";

        {web_app_update, _, _, _, _, _} ->
            ~"web_app";

        {message_update, _, _, _, _} ->
            ~"message";

        {channel_post_update, _, _, _, _} ->
            ~"channel_post";

        {edited_message_update, _, _, _, _} ->
            ~"edited_message";

        {edited_channel_post_update, _, _, _, _} ->
            ~"edited_channel_post";

        {business_connection_update, _, _, _, _} ->
            ~"business_connection";

        {business_message_update, _, _, _, _} ->
            ~"business_message";

        {edited_business_message_update, _, _, _, _} ->
            ~"edited_business_message";

        {deleted_business_message_update, _, _, _, _} ->
            ~"deleted_business_message";

        {message_reaction_update, _, _, _, _} ->
            ~"message_reaction";

        {message_reaction_count_update, _, _, _, _} ->
            ~"message_reaction_count";

        {inline_query_update, _, _, _, _} ->
            ~"inline_query";

        {chosen_inline_result_update, _, _, _, _} ->
            ~"chosen_inline_result";

        {callback_query_update, _, _, _, _} ->
            ~"callback_query";

        {shipping_query_update, _, _, _, _} ->
            ~"shipping_query";

        {pre_checkout_query_update, _, _, _, _} ->
            ~"pre_checkout_query";

        {paid_media_purchase_update, _, _, _, _} ->
            ~"paid_media_purchase";

        {poll_update, _, _, _, _} ->
            ~"poll";

        {poll_answer_update, _, _, _, _} ->
            ~"poll_answer";

        {my_chat_member_update, _, _, _, _} ->
            ~"my_chat_member";

        {chat_member_update, _, _, _, _} ->
            ~"chat_member";

        {chat_join_request_update, _, _, _, _} ->
            ~"chat_join_request";

        {removed_chat_boost, _, _, _, _} ->
            ~"removed_chat_boost";

        {chat_boost_update, _, _, _, _} ->
            ~"chat_boost";

        {managed_bot_update, _, _, _, _} ->
            ~"managed_bot";

        {guest_message_update, _, _, _, _} ->
            ~"guest_message";

        {subscription_update, _, _, _, _} ->
            ~"subscription";

        {message_generation_stopped_update, _, _, _, _} ->
            ~"stopped_message_generation";

        {unknown_update, _, _, _} ->
            ~"unknown"
    end.

