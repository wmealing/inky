-module(telega@webhook_reply).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([transformer/2, without_claim/2, to_response_body/1]).
-export_type([webhook_reply/0, envelope_message/0, atomics_ref/0]).
-moduledoc(~" Webhook reply optimization: answer an update by embedding a bot API call
 into the webhook HTTP response body instead of making a separate HTTP
 request to Telegram.

 Telegram allows the webhook HTTP response to carry one API call as JSON
 (`{\"method\": \"sendMessage\", ...}`) — it is executed as if it were a normal
 request, saving one HTTP round-trip and not counting against the request
 quota. This module implements the claim protocol between a handler's API
 call and the webhook HTTP process that is still holding the connection.

 > ⚠️ Telegram does **not** return the result of an embedded call. A claimed
 > call resolves to a synthetic stub: `True` for boolean methods, and for
 > `sendMessage` a fake `Message` with `message_id: -1` and `date: 0`. If
 > your handler needs the real `message_id`, do not use webhook reply for
 > that call.

 This is opt-in: adapters expose it as `handle_bot_with_reply`, built on
 `telega.handle_update_webhook`. Regular `handle_bot` behavior is unchanged.

 ## Usage

 ```gleam
 import telega_wisp

 fn handle_request(bot, req) {
   use <- telega_wisp.handle_bot_with_reply(bot, req, timeout: 5000)
   // other routes...
 }
 ```

 `telega_mist.handle_bot_with_reply` works the same way. For a custom
 adapter, call `telega.handle_update_webhook(telega:, update:, timeout:)`
 and map the result yourself:

 ```gleam
 case telega.handle_update_webhook(telega:, update:, timeout: 5000) {
   // Answer 200 with this JSON body, Content-Type: application/json.
   telega.JsonResponse(body:) -> todo
   // Answer an empty 200.
   telega.EmptyResponse -> todo
 }
 ```

 With `handle_bot_with_reply`, a bot answering a callback button makes
 **zero** outgoing HTTP calls for that update.

 ## Eligible methods

 Only the first eligible **POST** call per update is claimed:

 - `answerCallbackQuery`, `deleteMessage`, `setMessageReaction`,
   `sendChatAction` — boolean methods, the stub is honest;
 - `sendMessage` — with the documented fake `Message` above (the chat id is
   copied from your request when numeric, `-1` otherwise).

 Everything else — GET requests included — always goes over HTTP. If a
 handler needs the real `message_id` (to edit or reply to the message
 later), that call must go over regular HTTP — do not use webhook reply
 for it.

 ## Latency semantics

 Unlike `handle_bot`, the request process **waits** — up to `timeout` ms —
 for the handler to either claim a call or finish. Telegram serializes
 updates per webhook connection slot, so pick a `timeout` well below
 Telegram's own webhook timeout; 5000 ms is a sensible default. When the
 timeout fires the adapter answers an empty `200 OK`, the handler keeps
 running in the background, and all of its API calls go over regular HTTP.

 ## Claim protocol

 - `telega.handle_update_webhook` creates a per-update `Envelope` and
   dispatches the update, then waits on the envelope and on handler
   completion, whichever comes first.
 - The chat instance wraps that update's API client with `transformer`,
   which serializes the *first* eligible call into a `Claim` and waits for
   a grant for at most 100 ms.
 - First-wins, race-free: only an HTTP process that is still waiting grants
   a claim. If it already answered (or timed out), the grant wait expires
   and the call falls back to a regular HTTP request. At most one claim is
   attempted per update, so the 100 ms window is paid at most once, and
   only when the HTTP process is already gone.
 - On a grant, `handle_update_webhook` splices `\"method\"` into the request
   params and returns `JsonResponse`.

 The claimed call resolves inside your handler *immediately* on grant —
 the handler does not wait for Telegram to execute it.

 ## Testing

 Use a routed mock and assert on the response body — see
 `test/webhook_reply_test.gleam` for full examples:

 ```gleam
 let assert telega.JsonResponse(body:) =
   telega.handle_update_webhook(telega: bot, update: raw, timeout: 5000)
 string.contains(body, \"\\\"method\\\":\\\"answerCallbackQuery\\\"\")
 ```").

-type webhook_reply() :: {webhook_reply, binary(), binary()}.

-type envelope_message() :: {claim, webhook_reply(), gleam@erlang@process:subject(boolean())}.

-type atomics_ref() :: any().

-spec stub_message_json(binary()) -> binary().
-doc(~" Minimal `Message` JSON that satisfies `message_decoder()`. The fake fields
 are intentional and documented: `message_id: -1`, `date: 0`. The chat id is
 copied from the request params when it is numeric, `-1` otherwise.").
stub_message_json(Params_json) ->
    Chat_id = begin
        _pipe = gleam@json:parse(Params_json, gleam@dynamic@decode:at([~"chat_id"], {decoder, fun gleam@dynamic@decode:decode_int/1})),
        gleam@result:unwrap(_pipe, -1)
    end,
    <<<<"{\"message_id\":-1,\"date\":0,\"chat\":{\"id\":"/utf8, (erlang:integer_to_binary(Chat_id))/binary>>/binary, ",\"type\":\"private\"}}"/utf8>>.

-spec synthetic_response(binary(), binary()) -> gleam@http@response:response(binary()).
-doc(~" The response a claimed call resolves to locally. Telegram never returns
 the result of an embedded call, so boolean methods get an honest `true`
 and `sendMessage` gets the documented fake `Message`.").
synthetic_response(Method, Params_json) ->
    Result = case Method of
        ~"sendMessage" ->
            stub_message_json(Params_json);

        _ ->
            ~"true"
    end,
    _pipe = gleam@http@response:new(200),
    gleam@http@response:set_body(_pipe, <<<<"{\"ok\":true,\"result\":"/utf8, Result/binary>>/binary, "}"/utf8>>).

-spec claim_suppressed(telega@scope:scope()) -> boolean().
claim_suppressed(Update_scope) ->
    _pipe = telega@scope:get(Update_scope, {key, ~"webhook_reply/suppress"}),
    gleam@result:unwrap(_pipe, false).

-spec is_claimable(binary()) -> boolean().
-doc(~" Whether a method may be answered in the webhook response body.
 Only methods whose synthetic result is honest (`True` for boolean methods)
 or explicitly documented as fake (`sendMessage`) are eligible.").
is_claimable(Method) ->
    case Method of
        ~"answerCallbackQuery" ->
            true;

        ~"deleteMessage" ->
            true;

        ~"setMessageReaction" ->
            true;

        ~"sendChatAction" ->
            true;

        ~"sendMessage" ->
            true;

        _ ->
            false
    end.

-spec transformer(gleam@erlang@process:subject(envelope_message()), telega@scope:scope()) -> fun((telega@client:telegram_api_request(), fun((telega@client:telegram_api_request()) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()})) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()}).
-doc(~" Build the API-call transformer that implements the handler side of the
 claim protocol for one update. Installed automatically by the chat
 instance when the update was dispatched with an envelope — not meant to be
 added manually.").
transformer(Envelope, Update_scope) ->
    Claimed = atomics:new(1, []),
    fun(Request, Next) ->
        Method = telega@client:request_method(Request),
        case {is_claimable(Method) andalso not claim_suppressed(Update_scope), telega@client:request_body(Request)} of
            {true, {some, Params_json}} ->
                case atomics:add_get(Claimed, 1, 1) of
                    1 ->
                        Granted = gleam@erlang@process:new_subject(),
                        gleam@erlang@process:send(Envelope, {claim, {webhook_reply, Method, Params_json}, Granted}),
                        case gleam@erlang@process:'receive'(Granted, 100) of
                            {ok, true} ->
                                {ok, synthetic_response(Method, Params_json)};

                            _ ->
                                Next(Request)
                        end;

                    _ ->
                        Next(Request)
                end;

            {_, _} ->
                Next(Request)
        end
    end.

-spec without_claim(telega@scope:scope(), fun(() -> ACTV)) -> ACTV.
-doc(~" Run `work` with webhook-reply claiming disabled for this update. Use it
 around API calls whose real result you need — a claimed call would resolve
 to a synthetic stub instead (see the module doc):

 ```gleam
 use <- webhook_reply.without_claim(ctx.scope)
 api.send_message(ctx.config.api_client, parameters)
 ```").
without_claim(Update_scope, Work) ->
    telega@scope:put(Update_scope, {key, ~"webhook_reply/suppress"}, true),
    Result = Work(),
    telega@scope:erase(Update_scope, {key, ~"webhook_reply/suppress"}),
    Result.

-spec to_response_body(webhook_reply()) -> binary().
-doc(~" Render a granted claim as the webhook HTTP response body:
 the request params with `\"method\"` spliced in front.").
to_response_body(Reply) ->
    Method_field = <<<<"{\"method\":\""/utf8, (erlang:element(2, Reply))/binary>>/binary, "\""/utf8>>,
    case erlang:element(3, Reply) of
        ~"{}" ->
            <<Method_field/binary, "}"/utf8>>;

        Params ->
            case gleam_stdlib:string_starts_with(Params, ~"{") of
                true ->
                    <<<<Method_field/binary, ","/utf8>>/binary, (gleam@string:drop_start(Params, 1))/binary>>;

                false ->
                    <<Method_field/binary, "}"/utf8>>
            end
    end.

