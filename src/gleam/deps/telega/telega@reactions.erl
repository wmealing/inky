-module(telega@reactions).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([emoji/1, custom_emoji/1, paid/0, react/2, react_emoji/2, react_many/2, react_big/2, clear_reaction/1, react_to_message/3, react_to_chat_message/4, reaction_equals/2, get_changes/1, get_emoji/1, was_added/2, was_removed/2, has_added/1, has_removed/1, get_counts/1, get_total_count/1, get_emoji_count/2, get_top_reactions/2, get_custom_emoji_id/1, is_paid/1, is_emoji/1, is_custom_emoji/1, matches_emoji/2]).
-export_type([reaction_changes/0, reaction_count_info/0]).
-moduledoc(~" `reactions` provides convenient helpers for working with Telegram reactions.

 ## Sending reactions

 ```gleam
 import telega/reactions

 // React to current message with emoji
 reactions.react(ctx, reactions.thumbs_up)

 // React with custom emoji string
 reactions.react_emoji(ctx, \"👍\")

 // React with big animation
 reactions.react_big(ctx, reactions.heart)
 ```

 ## Handling reaction updates

 ```gleam
 import telega/router
 import telega/reactions

 router.new()
 |> router.on_reaction(fn(ctx, update) {
   let changes = reactions.get_changes(update)
   // Process added/removed reactions
   Ok(ctx)
 })
 ```").

-type reaction_changes() :: {reaction_changes, list(telega@model@types:reaction_type()), list(telega@model@types:reaction_type()), list(telega@model@types:reaction_type())}.

-type reaction_count_info() :: {reaction_count_info, telega@model@types:reaction_type(), integer()}.

-spec emoji(binary()) -> telega@model@types:reaction_type().
-doc(~" Create an emoji reaction").
emoji(Emoji_str) ->
    {reaction_type_emoji_reaction_type, {reaction_type_emoji, ~"emoji", Emoji_str}}.

-spec custom_emoji(binary()) -> telega@model@types:reaction_type().
-doc(~" Create a custom emoji reaction").
custom_emoji(Custom_emoji_id) ->
    {reaction_type_custom_emoji_reaction_type, {reaction_type_custom_emoji, ~"custom_emoji", Custom_emoji_id}}.

-spec paid() -> telega@model@types:reaction_type().
-doc(~" Create a paid reaction (stars)").
paid() ->
    {reaction_type_paid_reaction_type, {reaction_type_paid, ~"paid"}}.

-spec set_reaction(telega@context:context(any(), any(), any()), integer(), integer(), gleam@option:option(list(telega@model@types:reaction_type())), gleam@option:option(boolean())) -> {ok, boolean()} | {error, telega@error:telega_error()}.
set_reaction(Ctx, Chat_id, Message_id, Reaction, Is_big) ->
    telega@api:set_message_reaction(erlang:element(5, erlang:element(4, Ctx)), {set_message_reaction_parameters, {int, Chat_id}, Message_id, Reaction, Is_big}).

-spec get_message_id(telega@update:update()) -> gleam@option:option(integer()).
get_message_id(Update) ->
    case Update of
        {text_update, _, _, _, Message, _} ->
            {some, erlang:element(2, Message)};

        {command_update, _, _, _, Message@1, _} ->
            {some, erlang:element(2, Message@1)};

        {photo_update, _, _, _, Message@2, _} ->
            {some, erlang:element(2, Message@2)};

        {video_update, _, _, _, Message@3, _} ->
            {some, erlang:element(2, Message@3)};

        {audio_update, _, _, _, Message@4, _} ->
            {some, erlang:element(2, Message@4)};

        {voice_update, _, _, _, Message@5, _} ->
            {some, erlang:element(2, Message@5)};

        {media_group_update, _, _, _, _, _} ->
            none;

        {web_app_update, _, _, _, Message@6, _} ->
            {some, erlang:element(2, Message@6)};

        {message_update, _, _, Message@7, _} ->
            {some, erlang:element(2, Message@7)};

        {channel_post_update, _, _, Post, _} ->
            {some, erlang:element(2, Post)};

        {edited_message_update, _, _, Message@8, _} ->
            {some, erlang:element(2, Message@8)};

        {edited_channel_post_update, _, _, Post@1, _} ->
            {some, erlang:element(2, Post@1)};

        {business_message_update, _, _, Message@9, _} ->
            {some, erlang:element(2, Message@9)};

        {edited_business_message_update, _, _, Message@10, _} ->
            {some, erlang:element(2, Message@10)};

        {message_reaction_update, _, _, Message_reaction_updated, _} ->
            {some, erlang:element(3, Message_reaction_updated)};

        {message_reaction_count_update, _, _, Message_reaction_count_updated, _} ->
            {some, erlang:element(3, Message_reaction_count_updated)};

        {callback_query_update, _, _, Query, _} ->
            case erlang:element(4, Query) of
                {some, {message_maybe_inaccessible_message, Msg}} ->
                    {some, erlang:element(2, Msg)};

                {some, {inaccessible_message_maybe_inaccessible_message, Msg@1}} ->
                    {some, erlang:element(3, Msg@1)};

                none ->
                    none
            end;

        {business_connection_update, _, _, _, _} ->
            none;

        {deleted_business_message_update, _, _, _, _} ->
            none;

        {inline_query_update, _, _, _, _} ->
            none;

        {chosen_inline_result_update, _, _, _, _} ->
            none;

        {shipping_query_update, _, _, _, _} ->
            none;

        {pre_checkout_query_update, _, _, _, _} ->
            none;

        {paid_media_purchase_update, _, _, _, _} ->
            none;

        {poll_update, _, _, _, _} ->
            none;

        {poll_answer_update, _, _, _, _} ->
            none;

        {my_chat_member_update, _, _, _, _} ->
            none;

        {chat_member_update, _, _, _, _} ->
            none;

        {chat_join_request_update, _, _, _, _} ->
            none;

        {removed_chat_boost, _, _, _, _} ->
            none;

        {managed_bot_update, _, _, _, _} ->
            none;

        {guest_message_update, _, _, Message@11, _} ->
            {some, erlang:element(2, Message@11)};

        {subscription_update, _, _, _, _} ->
            none;

        {message_generation_stopped_update, _, _, _, _} ->
            none;

        {chat_boost_update, _, _, _, _} ->
            none;

        {unknown_update, _, _, _} ->
            none
    end.

-spec react(telega@context:context(any(), any(), any()), telega@model@types:reaction_type()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" React to the current message with a reaction

 ## Example
 ```gleam
 reactions.react(ctx, reactions.thumbs_up)
 ```").
react(Ctx, Reaction) ->
    case get_message_id(erlang:element(3, Ctx)) of
        {some, Message_id} ->
            set_reaction(Ctx, erlang:element(3, erlang:element(3, Ctx)), Message_id, {some, [Reaction]}, none);

        none ->
            {error, {router_error, ~"No message_id available in current update"}}
    end.

-spec react_emoji(telega@context:context(any(), any(), any()), binary()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" React to the current message with an emoji string

 ## Example
 ```gleam
 reactions.react_emoji(ctx, \"👍\")
 ```").
react_emoji(Ctx, Emoji_str) ->
    react(Ctx, emoji(Emoji_str)).

-spec react_many(telega@context:context(any(), any(), any()), list(telega@model@types:reaction_type())) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" React to the current message with multiple reactions

 ## Example
 ```gleam
 reactions.react_many(ctx, [reactions.thumbs_up, reactions.heart])
 ```").
react_many(Ctx, Reactions) ->
    case get_message_id(erlang:element(3, Ctx)) of
        {some, Message_id} ->
            set_reaction(Ctx, erlang:element(3, erlang:element(3, Ctx)), Message_id, {some, Reactions}, none);

        none ->
            {error, {router_error, ~"No message_id available in current update"}}
    end.

-spec react_big(telega@context:context(any(), any(), any()), telega@model@types:reaction_type()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" React to the current message with a big animation

 ## Example
 ```gleam
 reactions.react_big(ctx, reactions.party)
 ```").
react_big(Ctx, Reaction) ->
    case get_message_id(erlang:element(3, Ctx)) of
        {some, Message_id} ->
            set_reaction(Ctx, erlang:element(3, erlang:element(3, Ctx)), Message_id, {some, [Reaction]}, {some, true});

        none ->
            {error, {router_error, ~"No message_id available in current update"}}
    end.

-spec clear_reaction(telega@context:context(any(), any(), any())) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Clear all bot's reactions from the current message

 ## Example
 ```gleam
 reactions.clear_reaction(ctx)
 ```").
clear_reaction(Ctx) ->
    case get_message_id(erlang:element(3, Ctx)) of
        {some, Message_id} ->
            set_reaction(Ctx, erlang:element(3, erlang:element(3, Ctx)), Message_id, {some, []}, none);

        none ->
            {error, {router_error, ~"No message_id available in current update"}}
    end.

-spec react_to_message(telega@context:context(any(), any(), any()), integer(), telega@model@types:reaction_type()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" React to a specific message by ID

 ## Example
 ```gleam
 reactions.react_to_message(ctx, message_id: 123, reaction: reactions.heart)
 ```").
react_to_message(Ctx, Message_id, Reaction) ->
    set_reaction(Ctx, erlang:element(3, erlang:element(3, Ctx)), Message_id, {some, [Reaction]}, none).

-spec react_to_chat_message(telega@context:context(any(), any(), any()), integer(), integer(), telega@model@types:reaction_type()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" React to a specific message in a specific chat

 ## Example
 ```gleam
 reactions.react_to_chat_message(ctx, chat_id: -100123, message_id: 456, reaction: reactions.fire)
 ```").
react_to_chat_message(Ctx, Chat_id, Message_id, Reaction) ->
    set_reaction(Ctx, Chat_id, Message_id, {some, [Reaction]}, none).

-spec reaction_equals(telega@model@types:reaction_type(), telega@model@types:reaction_type()) -> boolean().
-doc(~" Check if two reactions are equal").
reaction_equals(A, B) ->
    case {A, B} of
        {{reaction_type_emoji_reaction_type, A_inner}, {reaction_type_emoji_reaction_type, B_inner}} ->
            erlang:element(3, A_inner) =:= erlang:element(3, B_inner);

        {{reaction_type_custom_emoji_reaction_type, A_inner@1}, {reaction_type_custom_emoji_reaction_type, B_inner@1}} ->
            erlang:element(3, A_inner@1) =:= erlang:element(3, B_inner@1);

        {{reaction_type_paid_reaction_type, _}, {reaction_type_paid_reaction_type, _}} ->
            true;

        {_, _} ->
            false
    end.

-spec get_changes(telega@model@types:message_reaction_updated()) -> reaction_changes().
-doc(~" Get detailed information about reaction changes

 ## Example
 ```gleam
 let changes = reactions.get_changes(update)
 list.each(changes.added, fn(r) {
   case reactions.get_emoji(r) {
     Some(e) -> io.println(\"Added: \" <> e)
     None -> Nil
   }
 })
 ```").
get_changes(Update) ->
    Old = erlang:element(7, Update),
    New = erlang:element(8, Update),
    Added = gleam@list:filter(New, fun(R) ->
        not gleam@list:any(Old, fun(O) ->
            reaction_equals(R, O)
        end)
    end),
    Removed = gleam@list:filter(Old, fun(R) ->
        not gleam@list:any(New, fun(N) ->
            reaction_equals(R, N)
        end)
    end),
    Kept = gleam@list:filter(New, fun(R) ->
        gleam@list:any(Old, fun(O) ->
            reaction_equals(R, O)
        end)
    end),
    {reaction_changes, Added, Removed, Kept}.

-spec get_emoji(telega@model@types:reaction_type()) -> gleam@option:option(binary()).
-doc(~" Get emoji string from a ReactionType (if it's an emoji reaction)

 ## Example
 ```gleam
 case reactions.get_emoji(reaction) {
   Some(emoji) -> io.println(\"Emoji: \" <> emoji)
   None -> io.println(\"Not an emoji reaction\")
 }
 ```").
get_emoji(Reaction) ->
    case Reaction of
        {reaction_type_emoji_reaction_type, Inner} ->
            {some, erlang:element(3, Inner)};

        _ ->
            none
    end.

-spec was_added(telega@model@types:message_reaction_updated(), binary()) -> boolean().
-doc(~" Check if a specific emoji was added

 ## Example
 ```gleam
 if reactions.was_added(update, \"👍\") {
   // Handle like
 }
 ```").
was_added(Update, Emoji_str) ->
    Changes = get_changes(Update),
    gleam@list:any(erlang:element(2, Changes), fun(R) ->
        case get_emoji(R) of
            {some, E} ->
                E =:= Emoji_str;

            none ->
                false
        end
    end).

-spec was_removed(telega@model@types:message_reaction_updated(), binary()) -> boolean().
-doc(~" Check if a specific emoji was removed

 ## Example
 ```gleam
 if reactions.was_removed(update, \"👍\") {
   // Handle unlike
 }
 ```").
was_removed(Update, Emoji_str) ->
    Changes = get_changes(Update),
    gleam@list:any(erlang:element(3, Changes), fun(R) ->
        case get_emoji(R) of
            {some, E} ->
                E =:= Emoji_str;

            none ->
                false
        end
    end).

-spec has_added(telega@model@types:message_reaction_updated()) -> boolean().
-doc(~" Check if there are any added reactions").
has_added(Update) ->
    Changes = get_changes(Update),
    not gleam@list:is_empty(erlang:element(2, Changes)).

-spec has_removed(telega@model@types:message_reaction_updated()) -> boolean().
-doc(~" Check if there are any removed reactions").
has_removed(Update) ->
    Changes = get_changes(Update),
    not gleam@list:is_empty(erlang:element(3, Changes)).

-spec get_counts(telega@model@types:message_reaction_count_updated()) -> list(reaction_count_info()).
-doc(~" Get all reaction counts from a MessageReactionCountUpdated").
get_counts(Update) ->
    gleam@list:map(erlang:element(5, Update), fun(Rc) ->
        {reaction_count_info, erlang:element(2, Rc), erlang:element(3, Rc)}
    end).

-spec get_total_count(telega@model@types:message_reaction_count_updated()) -> integer().
-doc(~" Get total count across all reactions").
get_total_count(Update) ->
    gleam@list:fold(erlang:element(5, Update), 0, fun(Acc, Rc) ->
        Acc + erlang:element(3, Rc)
    end).

-spec get_emoji_count(telega@model@types:message_reaction_count_updated(), binary()) -> integer().
-doc(~" Get count for a specific emoji").
get_emoji_count(Update, Emoji_str) ->
    gleam@list:fold(erlang:element(5, Update), 0, fun(Acc, Rc) ->
        case get_emoji(erlang:element(2, Rc)) of
            {some, E} when E =:= Emoji_str ->
                Acc + erlang:element(3, Rc);

            _ ->
                Acc
        end
    end).

-spec get_top_reactions(telega@model@types:message_reaction_count_updated(), integer()) -> list(reaction_count_info()).
-doc(~" Get top reactions sorted by count").
get_top_reactions(Update, Limit) ->
    _pipe = erlang:element(5, Update),
    _pipe@1 = gleam@list:map(_pipe, fun(Rc) ->
        {reaction_count_info, erlang:element(2, Rc), erlang:element(3, Rc)}
    end),
    _pipe@2 = gleam@list:sort(_pipe@1, fun(A, B) ->
        gleam@int:compare(erlang:element(3, B), erlang:element(3, A))
    end),
    gleam@list:take(_pipe@2, Limit).

-spec get_custom_emoji_id(telega@model@types:reaction_type()) -> gleam@option:option(binary()).
-doc(~" Get custom emoji ID from a ReactionType (if it's a custom emoji reaction)").
get_custom_emoji_id(Reaction) ->
    case Reaction of
        {reaction_type_custom_emoji_reaction_type, Inner} ->
            {some, erlang:element(3, Inner)};

        _ ->
            none
    end.

-spec is_paid(telega@model@types:reaction_type()) -> boolean().
-doc(~" Check if a reaction is a paid reaction (stars)").
is_paid(Reaction) ->
    case Reaction of
        {reaction_type_paid_reaction_type, _} ->
            true;

        _ ->
            false
    end.

-spec is_emoji(telega@model@types:reaction_type()) -> boolean().
-doc(~" Check if a reaction is an emoji reaction").
is_emoji(Reaction) ->
    case Reaction of
        {reaction_type_emoji_reaction_type, _} ->
            true;

        _ ->
            false
    end.

-spec is_custom_emoji(telega@model@types:reaction_type()) -> boolean().
-doc(~" Check if a reaction is a custom emoji reaction").
is_custom_emoji(Reaction) ->
    case Reaction of
        {reaction_type_custom_emoji_reaction_type, _} ->
            true;

        _ ->
            false
    end.

-spec matches_emoji(telega@model@types:reaction_type(), binary()) -> boolean().
-doc(~" Check if a reaction matches a specific emoji").
matches_emoji(Reaction, Emoji_str) ->
    case get_emoji(Reaction) of
        {some, E} ->
            E =:= Emoji_str;

        none ->
            false
    end.

