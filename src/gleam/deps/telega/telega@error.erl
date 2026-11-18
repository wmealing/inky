-module(telega@error).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([to_string/1, classify/1, is_message_not_modified/1, is_message_not_found/1, is_message_cant_be_edited/1, is_message_too_long/1, retry_after/1, migrate_to_chat_id/1, is_bot_blocked/1, is_user_deactivated/1, is_chat_not_found/1, is_bot_kicked/1, is_chat_unreachable/1, 'try'/3]).
-export_type([telega_error/0, api_error_kind/0]).

-type telega_error() :: {telegram_api_error, integer(), binary(), gleam@option:option(telega@model@types:response_parameters())} | {fetch_error, binary()} | fetch_timeout_error | {json_decode_error, gleam@json:decode_error()} | {bot_handle_update_error, binary()} | api_to_request_convert_error | set_webhook_error | {registry_start_error, binary()} | {bot_start_error, gleam@otp@actor:start_error()} | {chat_instance_start_error, gleam@otp@actor:start_error()} | file_not_found_error | {decode_update_error, binary()} | {unknown_update_error, telega@model@types:update()} | {actor_error, binary()} | {router_error, binary()} | {supervisor_start_error, gleam@otp@actor:start_error()} | {shutdown_error, binary()}.

-type api_error_kind() :: bot_blocked | bot_kicked | user_deactivated | chat_not_found | chat_write_forbidden | message_not_modified | message_not_found | message_cant_be_edited | message_too_long | {too_many_requests, integer()} | {chat_migrated, integer()} | unauthorized | forbidden | bad_request | server_error | other.

-spec to_string(telega_error()) -> binary().
to_string(Error) ->
    case Error of
        {telegram_api_error, Error_code, Description, _} ->
            <<<<<<"Telegram API error: "/utf8, (erlang:integer_to_binary(Error_code))/binary>>/binary, " "/utf8>>/binary, Description/binary>>;

        {json_decode_error, Error@1} ->
            <<"Decode JSON error: "/utf8, (gleam@string:inspect(Error@1))/binary>>;

        api_to_request_convert_error ->
            ~"Failed to convert API request to HTTP request";

        {fetch_error, Error@2} ->
            <<"Failed to send request: "/utf8, Error@2/binary>>;

        fetch_timeout_error ->
            ~"Request timed out";

        set_webhook_error ->
            ~"Failed to set webhook";

        {registry_start_error, Reason} ->
            <<"Failed to start registry: "/utf8, Reason/binary>>;

        {bot_start_error, Reason@1} ->
            <<"Failed to start bot: "/utf8, (gleam@string:inspect(Reason@1))/binary>>;

        {chat_instance_start_error, Reason@2} ->
            <<"Failed to start chat instance: "/utf8, (gleam@string:inspect(Reason@2))/binary>>;

        file_not_found_error ->
            ~"File not found";

        {decode_update_error, Reason@3} ->
            <<"Failed to decode update: "/utf8, Reason@3/binary>>;

        {bot_handle_update_error, Reason@4} ->
            <<"Failed to handle update: "/utf8, Reason@4/binary>>;

        {unknown_update_error, Update} ->
            <<"Unknown update: "/utf8, (gleam@string:inspect(Update))/binary>>;

        {actor_error, Reason@5} ->
            <<"Actor error: "/utf8, Reason@5/binary>>;

        {router_error, Reason@6} ->
            <<"Router error: "/utf8, Reason@6/binary>>;

        {supervisor_start_error, Reason@7} ->
            <<"Failed to start supervisor: "/utf8, (gleam@string:inspect(Reason@7))/binary>>;

        {shutdown_error, Reason@8} ->
            <<"Shutdown error: "/utf8, Reason@8/binary>>
    end.

-spec contains(binary(), binary()) -> boolean().
contains(Description, Needle) ->
    gleam_stdlib:contains_string(Description, Needle).

-spec write_forbidden(binary()) -> boolean().
write_forbidden(Description) ->
    ((contains(Description, ~"chat_write_forbidden") orelse contains(Description, ~"have no rights to send a message")) orelse contains(Description, ~"not enough rights to send")) orelse contains(Description, ~"can't send messages to bots").

-spec first_kind(list({boolean(), api_error_kind()}), api_error_kind()) -> api_error_kind().
first_kind(Candidates, Otherwise) ->
    case gleam@list:find(Candidates, fun(Candidate) ->
        erlang:element(1, Candidate)
    end) of
        {ok, {_, Kind}} ->
            Kind;

        {error, nil} ->
            Otherwise
    end.

-spec classify_description(integer(), binary()) -> api_error_kind().
-doc(~" Telegram describes the reason in prose; the status alone cannot tell a
 blocked user from a bot that was kicked. Both halves have to agree, so a
 400 that merely mentions \"blocked\" is not read as a 403.").
classify_description(Code, Description) ->
    case Code of
        401 ->
            unauthorized;

        403 ->
            first_kind([{contains(Description, ~"bot was blocked by the user"), bot_blocked}, {contains(Description, ~"user is deactivated"), user_deactivated}, {contains(Description, ~"bot was kicked"), bot_kicked}, {contains(Description, ~"bot is not a member"), bot_kicked}, {write_forbidden(Description), chat_write_forbidden}], forbidden);

        400 ->
            first_kind([{contains(Description, ~"chat not found"), chat_not_found}, {contains(Description, ~"message is not modified"), message_not_modified}, {contains(Description, ~"message to edit not found"), message_not_found}, {contains(Description, ~"message can't be edited"), message_cant_be_edited}, {contains(Description, ~"message is too long"), message_too_long}, {write_forbidden(Description), chat_write_forbidden}], bad_request);

        _ when Code >= 500 ->
            server_error;

        _ ->
            other
    end.

-spec retry_after_of(gleam@option:option(telega@model@types:response_parameters())) -> integer().
retry_after_of(Parameters) ->
    case Parameters of
        {some, Parameters@1} ->
            gleam@option:unwrap(erlang:element(3, Parameters@1), 0);

        none ->
            0
    end.

-spec migrate_to(gleam@option:option(telega@model@types:response_parameters())) -> gleam@option:option(integer()).
migrate_to(Parameters) ->
    case Parameters of
        {some, Parameters@1} ->
            erlang:element(2, Parameters@1);

        none ->
            none
    end.

-spec classify_api(integer(), binary(), gleam@option:option(telega@model@types:response_parameters())) -> api_error_kind().
classify_api(Code, Description, Parameters) ->
    case {migrate_to(Parameters), Code} of
        {{some, New_chat_id}, _} ->
            {chat_migrated, New_chat_id};

        {none, 429} ->
            {too_many_requests, retry_after_of(Parameters)};

        {none, _} ->
            classify_description(Code, Description)
    end.

-spec classify(telega_error()) -> api_error_kind().
-doc(~" Read a Bot API failure into an `ApiErrorKind`.

 Non-API errors — transport, decoding, startup — classify as `Other`: they
 carry no Telegram status to read.").
classify(Error) ->
    case Error of
        {telegram_api_error, Error_code, Description, Parameters} ->
            classify_api(Error_code, string:lowercase(Description), Parameters);

        _ ->
            other
    end.

-spec is_message_not_modified(telega_error()) -> boolean().
-doc(~" The edit was a no-op: new content equals the current one. Safe to treat
 as success.").
is_message_not_modified(Error) ->
    classify(Error) =:= message_not_modified.

-spec is_message_not_found(telega_error()) -> boolean().
-doc(~" The message to edit no longer exists (deleted by the user or too old).").
is_message_not_found(Error) ->
    classify(Error) =:= message_not_found.

-spec is_message_cant_be_edited(telega_error()) -> boolean().
-doc(~" The message exists but cannot be edited (e.g. not sent by the bot).").
is_message_cant_be_edited(Error) ->
    classify(Error) =:= message_cant_be_edited.

-spec is_message_too_long(telega_error()) -> boolean().
-doc(~" The text or caption was longer than Telegram accepts (400 \"message is too
 long\").").
is_message_too_long(Error) ->
    classify(Error) =:= message_too_long.

-spec retry_after(telega_error()) -> gleam@option:option(integer()).
-doc(~" Seconds to wait before repeating the request, as Telegram reported them in
 `parameters.retry_after` (flood control). `None` for every other error.").
retry_after(Error) ->
    case Error of
        {telegram_api_error, _, _, {some, Parameters}} ->
            erlang:element(3, Parameters);

        _ ->
            none
    end.

-spec migrate_to_chat_id(telega_error()) -> gleam@option:option(integer()).
-doc(~" The supergroup id this chat was migrated to, as Telegram reported it in
 `parameters.migrate_to_chat_id`. Resend to this id instead.").
migrate_to_chat_id(Error) ->
    case Error of
        {telegram_api_error, _, _, {some, Parameters}} ->
            erlang:element(2, Parameters);

        _ ->
            none
    end.

-spec is_bot_blocked(telega_error()) -> boolean().
-doc(~" The user blocked the bot (403). They can unblock it later, so the chat id
 stays valid.").
is_bot_blocked(Error) ->
    classify(Error) =:= bot_blocked.

-spec is_user_deactivated(telega_error()) -> boolean().
-doc(~" The account is gone for good (403 \"user is deactivated\").").
is_user_deactivated(Error) ->
    classify(Error) =:= user_deactivated.

-spec is_chat_not_found(telega_error()) -> boolean().
-doc(~" Telegram does not know this chat (400 \"chat not found\") — a wrong id, or a
 user who never started the bot.").
is_chat_not_found(Error) ->
    classify(Error) =:= chat_not_found.

-spec is_bot_kicked(telega_error()) -> boolean().
-doc(~" The bot was removed from the chat (403 \"bot was kicked\" / \"bot is not a
 member\").").
is_bot_kicked(Error) ->
    classify(Error) =:= bot_kicked.

-spec is_chat_unreachable(telega_error()) -> boolean().
-doc(~" This chat cannot be delivered to right now: blocked, deactivated, kicked,
 unknown to Telegram, or one the bot may not write in. Retrying the same
 call will not help, which is what separates it from a flood wait or a 5xx.").
is_chat_unreachable(Error) ->
    case classify(Error) of
        bot_blocked ->
            true;

        bot_kicked ->
            true;

        user_deactivated ->
            true;

        chat_not_found ->
            true;

        chat_write_forbidden ->
            true;

        _ ->
            false
    end.

-spec 'try'({ok, DAE} | {error, telega_error()}, fun((telega_error()) -> DAH), fun((DAE) -> {ok, DAI} | {error, DAH})) -> {ok, DAI} | {error, DAH}.
-doc(~" Helper to replace `result.try` for api call and error mapping.").
'try'(Result, To_error, Fun) ->
    case Result of
        {ok, X} ->
            Fun(X);

        {error, E} ->
            {error, To_error(E)}
    end.

