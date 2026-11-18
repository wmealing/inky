-module(telega@payments).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([price/2, stars_invoice/4, invoice/6, with_photo/2, with_tips/3, with_flexible_shipping/1, with_provider_data/2, with_start_parameter/2, with_reply_markup/2, require_name/1, require_phone_number/1, require_email/1, send/2, create_link/2, answer_pre_checkout_ok/2, answer_pre_checkout_error/3, shipping_option/3, answer_shipping_ok/3, answer_shipping_error/3, wait_successful_payment/4]).
-export_type([invoice/0]).
-moduledoc(~" Helpers for sending invoices and answering payment queries, on top of
 the raw Bot API methods in `telega/api`.

 ## Telegram Stars

 [Telegram Stars](https://core.telegram.org/bots/payments-stars) (`XTR`)
 are the first-class case: digital goods and services must be sold in
 Stars, no payment provider is required, and the invoice has a single
 price.

 ```gleam
 import telega/payments

 fn buy_handler(ctx, _command) {
   let assert Ok(_) =
     payments.stars_invoice(
       title: \"Premium\",
       description: \"Premium access for a month\",
       payload: \"premium:1m\",
       amount: 100,
     )
     |> payments.send(ctx)
   Ok(ctx)
 }
 ```

 `payload` is not shown to the user — it comes back in the pre-checkout
 query and in the successful payment message, so put your order identifier
 there.

 ## Regular currencies

 For physical goods, pass an ISO 4217 currency, a provider token from
 [@BotFather](https://t.me/BotFather), and a price breakdown in the
 smallest units of the currency:

 ```gleam
 payments.invoice(
   title: \"Order #42\",
   description: \"2 pizzas\",
   payload: \"order:42\",
   currency: \"USD\",
   provider_token: provider_token,
   prices: [
     payments.price(\"2x Pepperoni\", 2490),
     payments.price(\"Delivery\", 500),
   ],
 )
 |> payments.with_photo(\"https://example.com/pizza.jpg\")
 |> payments.require_email()
 |> payments.send(ctx)
 ```

 Other builder options: `with_tips`, `with_flexible_shipping`,
 `with_provider_data`, `with_start_parameter`, `with_reply_markup`,
 `require_name`, `require_phone_number`. `create_link` builds a shareable
 payment URL instead of sending a message.

 ## Answering the pre-checkout query

 After the user confirms the payment, Telegram sends a pre-checkout query
 that **must be answered within 10 seconds**, otherwise the payment fails:

 ```gleam
 import telega/router

 router.new(\"shop\")
 |> router.on_pre_checkout_query(fn(ctx, query) {
   let assert Ok(_) = case in_stock(query.invoice_payload) {
     True -> payments.answer_pre_checkout_ok(ctx, query)
     False -> payments.answer_pre_checkout_error(ctx, query, \"Out of stock\")
   }
   Ok(ctx)
 })
 ```

 ## Shipping queries

 For invoices created with `with_flexible_shipping`, Telegram asks the bot
 for shipping options once the user fills in an address:

 ```gleam
 router.on_shipping_query(router, fn(ctx, query) {
   let assert Ok(_) = case ships_to(query.shipping_address) {
     True ->
       payments.answer_shipping_ok(ctx, query, [
         payments.shipping_option(id: \"dhl\", title: \"DHL\", prices: [
           payments.price(\"Shipping\", 500),
         ]),
       ])
     False -> payments.answer_shipping_error(ctx, query, \"No delivery there\")
   }
   Ok(ctx)
 })
 ```

 ## Waiting for the payment in a conversation

 `wait_successful_payment` pauses the handler until the successful payment
 service message arrives, so the whole purchase reads top-to-bottom (see
 the [conversation guide](/docs/conversation.html)):

 > **Register `on_pre_checkout_query` on the router anyway.** The wait does
 > not answer it, and Telegram fails the payment if nothing does within 10
 > seconds. A pre-checkout (or shipping) query that arrives while a `wait_*`
 > is armed is handed to the router rather than swallowed, precisely so the
 > two can run side by side — the wait stays armed through it.

 ```gleam
 fn buy_handler(ctx, _command) {
   let assert Ok(_) =
     payments.stars_invoice(
       title: \"Premium\",
       description: \"Premium access for a month\",
       payload: \"premium:1m\",
       amount: 100,
     )
     |> payments.send(ctx)

   use ctx, payment <- payments.wait_successful_payment(
     ctx,
     or: None,
     timeout: Some(600_000),
   )

   // Store payment.telegram_payment_charge_id — it is needed for refunds
   reply.with_text(ctx, \"Thanks! Your order: \" <> payment.invoice_payload)
 }
 ```

 ## Refunds

 For Telegram Stars, refund through the raw API method with the charge id
 from the successful payment:

 ```gleam
 import telega/api
 import telega/model/types

 api.refund_star_payment(
   ctx.config.api_client,
   parameters: types.RefundStarPaymentParameters(
     user_id: user_id,
     telegram_payment_charge_id: charge_id,
   ),
 )
 ```").

-opaque invoice() :: {invoice, binary(), binary(), binary(), binary(), list(telega@model@types:labeled_price()), gleam@option:option(binary()), gleam@option:option(binary()), gleam@option:option(binary()), gleam@option:option(binary()), gleam@option:option(integer()), gleam@option:option(list(integer())), gleam@option:option(boolean()), gleam@option:option(boolean()), gleam@option:option(boolean()), gleam@option:option(boolean()), gleam@option:option(boolean()), gleam@option:option(telega@model@types:inline_keyboard_markup())}.

-spec price(binary(), integer()) -> telega@model@types:labeled_price().
-doc(~" A labeled portion of the invoice price. `amount` is in the smallest units
 of the currency (cents for USD, stars for XTR).").
price(Label, Amount) ->
    {labeled_price, Label, Amount}.

-spec new_invoice(binary(), binary(), binary(), binary(), gleam@option:option(binary()), list(telega@model@types:labeled_price())) -> invoice().
new_invoice(Title, Description, Payload, Currency, Provider_token, Prices) ->
    {invoice, Title, Description, Payload, Currency, Prices, Provider_token, none, none, none, none, none, none, none, none, none, none, none}.

-spec stars_invoice(binary(), binary(), binary(), integer()) -> invoice().
-doc(~" Invoice in Telegram Stars: no provider token, single price portion.").
stars_invoice(Title, Description, Payload, Amount) ->
    new_invoice(Title, Description, Payload, ~"XTR", none, [price(Title, Amount)]).

-spec invoice(binary(), binary(), binary(), binary(), binary(), list(telega@model@types:labeled_price())) -> invoice().
-doc(~" Invoice in a regular currency through a payment provider.").
invoice(Title, Description, Payload, Currency, Provider_token, Prices) ->
    new_invoice(Title, Description, Payload, Currency, {some, Provider_token}, Prices).

-spec with_photo(invoice(), binary()) -> invoice().
-doc(~" Product photo shown in the invoice.").
with_photo(Invoice, Url) ->
    {invoice, erlang:element(2, Invoice), erlang:element(3, Invoice), erlang:element(4, Invoice), erlang:element(5, Invoice), erlang:element(6, Invoice), erlang:element(7, Invoice), {some, Url}, erlang:element(9, Invoice), erlang:element(10, Invoice), erlang:element(11, Invoice), erlang:element(12, Invoice), erlang:element(13, Invoice), erlang:element(14, Invoice), erlang:element(15, Invoice), erlang:element(16, Invoice), erlang:element(17, Invoice), erlang:element(18, Invoice)}.

-spec with_tips(invoice(), integer(), list(integer())) -> invoice().
-doc(~" Allow tips up to `max` with suggested amounts (smallest currency units).
 Not supported for Telegram Stars.").
with_tips(Invoice, Max, Suggested) ->
    {invoice, erlang:element(2, Invoice), erlang:element(3, Invoice), erlang:element(4, Invoice), erlang:element(5, Invoice), erlang:element(6, Invoice), erlang:element(7, Invoice), erlang:element(8, Invoice), erlang:element(9, Invoice), erlang:element(10, Invoice), {some, Max}, {some, Suggested}, erlang:element(13, Invoice), erlang:element(14, Invoice), erlang:element(15, Invoice), erlang:element(16, Invoice), erlang:element(17, Invoice), erlang:element(18, Invoice)}.

-spec with_flexible_shipping(invoice()) -> invoice().
-doc(~" Request a shipping address and make the final price depend on the chosen
 shipping option — the bot will receive shipping queries, handle them with
 `router.on_shipping_query` and `answer_shipping_ok`/`answer_shipping_error`.").
with_flexible_shipping(Invoice) ->
    {invoice, erlang:element(2, Invoice), erlang:element(3, Invoice), erlang:element(4, Invoice), erlang:element(5, Invoice), erlang:element(6, Invoice), erlang:element(7, Invoice), erlang:element(8, Invoice), erlang:element(9, Invoice), erlang:element(10, Invoice), erlang:element(11, Invoice), erlang:element(12, Invoice), erlang:element(13, Invoice), erlang:element(14, Invoice), erlang:element(15, Invoice), {some, true}, {some, true}, erlang:element(18, Invoice)}.

-spec with_provider_data(invoice(), binary()) -> invoice().
-doc(~" JSON-serialized data for the payment provider.").
with_provider_data(Invoice, Data) ->
    {invoice, erlang:element(2, Invoice), erlang:element(3, Invoice), erlang:element(4, Invoice), erlang:element(5, Invoice), erlang:element(6, Invoice), erlang:element(7, Invoice), erlang:element(8, Invoice), erlang:element(9, Invoice), {some, Data}, erlang:element(11, Invoice), erlang:element(12, Invoice), erlang:element(13, Invoice), erlang:element(14, Invoice), erlang:element(15, Invoice), erlang:element(16, Invoice), erlang:element(17, Invoice), erlang:element(18, Invoice)}.

-spec with_start_parameter(invoice(), binary()) -> invoice().
-doc(~" Deep-linking parameter to recreate the invoice via a `/start` link.").
with_start_parameter(Invoice, Parameter) ->
    {invoice, erlang:element(2, Invoice), erlang:element(3, Invoice), erlang:element(4, Invoice), erlang:element(5, Invoice), erlang:element(6, Invoice), erlang:element(7, Invoice), erlang:element(8, Invoice), {some, Parameter}, erlang:element(10, Invoice), erlang:element(11, Invoice), erlang:element(12, Invoice), erlang:element(13, Invoice), erlang:element(14, Invoice), erlang:element(15, Invoice), erlang:element(16, Invoice), erlang:element(17, Invoice), erlang:element(18, Invoice)}.

-spec with_reply_markup(invoice(), telega@model@types:inline_keyboard_markup()) -> invoice().
-doc(~" Inline keyboard for the invoice message. The first button must be a Pay
 button, otherwise Telegram inserts one.").
with_reply_markup(Invoice, Markup) ->
    {invoice, erlang:element(2, Invoice), erlang:element(3, Invoice), erlang:element(4, Invoice), erlang:element(5, Invoice), erlang:element(6, Invoice), erlang:element(7, Invoice), erlang:element(8, Invoice), erlang:element(9, Invoice), erlang:element(10, Invoice), erlang:element(11, Invoice), erlang:element(12, Invoice), erlang:element(13, Invoice), erlang:element(14, Invoice), erlang:element(15, Invoice), erlang:element(16, Invoice), erlang:element(17, Invoice), {some, Markup}}.

-spec require_name(invoice()) -> invoice().
-doc(~" Require the user's full name to complete the order.").
require_name(Invoice) ->
    {invoice, erlang:element(2, Invoice), erlang:element(3, Invoice), erlang:element(4, Invoice), erlang:element(5, Invoice), erlang:element(6, Invoice), erlang:element(7, Invoice), erlang:element(8, Invoice), erlang:element(9, Invoice), erlang:element(10, Invoice), erlang:element(11, Invoice), erlang:element(12, Invoice), {some, true}, erlang:element(14, Invoice), erlang:element(15, Invoice), erlang:element(16, Invoice), erlang:element(17, Invoice), erlang:element(18, Invoice)}.

-spec require_phone_number(invoice()) -> invoice().
-doc(~" Require the user's phone number to complete the order.").
require_phone_number(Invoice) ->
    {invoice, erlang:element(2, Invoice), erlang:element(3, Invoice), erlang:element(4, Invoice), erlang:element(5, Invoice), erlang:element(6, Invoice), erlang:element(7, Invoice), erlang:element(8, Invoice), erlang:element(9, Invoice), erlang:element(10, Invoice), erlang:element(11, Invoice), erlang:element(12, Invoice), erlang:element(13, Invoice), {some, true}, erlang:element(15, Invoice), erlang:element(16, Invoice), erlang:element(17, Invoice), erlang:element(18, Invoice)}.

-spec require_email(invoice()) -> invoice().
-doc(~" Require the user's email to complete the order.").
require_email(Invoice) ->
    {invoice, erlang:element(2, Invoice), erlang:element(3, Invoice), erlang:element(4, Invoice), erlang:element(5, Invoice), erlang:element(6, Invoice), erlang:element(7, Invoice), erlang:element(8, Invoice), erlang:element(9, Invoice), erlang:element(10, Invoice), erlang:element(11, Invoice), erlang:element(12, Invoice), erlang:element(13, Invoice), erlang:element(14, Invoice), {some, true}, erlang:element(16, Invoice), erlang:element(17, Invoice), erlang:element(18, Invoice)}.

-spec send(invoice(), telega@context:context(any(), any(), any())) -> {ok, telega@model@types:message()} | {error, telega@error:telega_error()}.
-doc(~" Send the invoice to the current chat.").
send(Invoice, Ctx) ->
    telega@api:send_invoice(erlang:element(5, erlang:element(4, Ctx)), {send_invoice_parameters, {int, erlang:element(3, erlang:element(3, Ctx))}, telega@update:message_thread_id(erlang:element(3, Ctx)), erlang:element(2, Invoice), erlang:element(3, Invoice), erlang:element(4, Invoice), erlang:element(7, Invoice), erlang:element(5, Invoice), erlang:element(6, Invoice), erlang:element(11, Invoice), erlang:element(12, Invoice), erlang:element(9, Invoice), erlang:element(10, Invoice), erlang:element(8, Invoice), none, none, none, erlang:element(13, Invoice), erlang:element(14, Invoice), erlang:element(15, Invoice), erlang:element(16, Invoice), none, none, erlang:element(17, Invoice), none, none, none, none, none, erlang:element(18, Invoice), telega@update:direct_messages_topic_id(erlang:element(3, Ctx)), none}).

-spec create_link(invoice(), telega@context:context(any(), any(), any())) -> {ok, binary()} | {error, telega@error:telega_error()}.
-doc(~" Create a shareable payment link for the invoice.").
create_link(Invoice, Ctx) ->
    telega@api:create_invoice_link(erlang:element(5, erlang:element(4, Ctx)), {create_invoice_link_parameters, telega@update:business_connection_id(erlang:element(3, Ctx)), erlang:element(2, Invoice), erlang:element(3, Invoice), erlang:element(4, Invoice), erlang:element(7, Invoice), erlang:element(5, Invoice), erlang:element(6, Invoice), none, erlang:element(11, Invoice), erlang:element(12, Invoice), erlang:element(10, Invoice), erlang:element(8, Invoice), none, none, none, erlang:element(13, Invoice), erlang:element(14, Invoice), erlang:element(15, Invoice), erlang:element(16, Invoice), none, none, erlang:element(17, Invoice)}).

-spec answer_pre_checkout_ok(telega@context:context(any(), any(), any()), telega@model@types:pre_checkout_query()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Confirm a pre-checkout query: the order can proceed.
 Must be sent within 10 seconds after the query arrives.").
answer_pre_checkout_ok(Ctx, Query) ->
    telega@api:answer_pre_checkout_query(erlang:element(5, erlang:element(4, Ctx)), {answer_pre_checkout_query_parameters, erlang:element(2, Query), true, none}).

-spec answer_pre_checkout_error(telega@context:context(any(), any(), any()), telega@model@types:pre_checkout_query(), binary()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Reject a pre-checkout query with a human-readable reason shown to the user.").
answer_pre_checkout_error(Ctx, Query, Message) ->
    telega@api:answer_pre_checkout_query(erlang:element(5, erlang:element(4, Ctx)), {answer_pre_checkout_query_parameters, erlang:element(2, Query), false, {some, Message}}).

-spec shipping_option(binary(), binary(), list(telega@model@types:labeled_price())) -> telega@model@types:shipping_option().
-doc(~" A shipping option offered in response to a shipping query.").
shipping_option(Id, Title, Prices) ->
    {shipping_option, Id, Title, Prices}.

-spec answer_shipping_ok(telega@context:context(any(), any(), any()), telega@model@types:shipping_query(), list(telega@model@types:shipping_option())) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Confirm delivery to the queried address with the available options.").
answer_shipping_ok(Ctx, Query, Options) ->
    telega@api:answer_shipping_query(erlang:element(5, erlang:element(4, Ctx)), {answer_shipping_query_parameters, erlang:element(2, Query), true, {some, Options}, none}).

-spec answer_shipping_error(telega@context:context(any(), any(), any()), telega@model@types:shipping_query(), binary()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Reject a shipping query with a human-readable reason shown to the user.").
answer_shipping_error(Ctx, Query, Message) ->
    telega@api:answer_shipping_query(erlang:element(5, erlang:element(4, Ctx)), {answer_shipping_query_parameters, erlang:element(2, Query), false, none, {some, Message}}).

-spec wait_successful_payment(telega@context:context(BVXO, BVXP, BVXQ), gleam@option:option(telega@bot:handler(BVXO, BVXP, BVXQ)), gleam@option:option(integer()), fun((telega@context:context(BVXO, BVXP, BVXQ), telega@model@types:successful_payment()) -> {ok, telega@context:context(BVXO, BVXP, BVXQ)} | {error, BVXP})) -> {ok, telega@context:context(BVXO, BVXP, BVXQ)} | {error, BVXP}.
-doc(~" Pauses the current chat actor's handler and waits for a successful payment
 service message. Other (non-payment) messages keep the conversation
 waiting, or go to the `or` handler if one is given.

 This does **not** answer the pre-checkout query — register
 `router.on_pre_checkout_query` for that. It reaches the router even while
 this wait is armed, which is what makes the two work together.

 ```gleam
 let assert Ok(_) = payments.stars_invoice(...) |> payments.send(ctx)
 use ctx, payment <- payments.wait_successful_payment(ctx, or: None, timeout: None)
 reply.with_text(ctx, \"Thanks! Charge id: \" <> payment.telegram_payment_charge_id)
 ```

 See [conversation](/docs/conversation)").
wait_successful_payment(Ctx, Handle_else, Timeout, Continue) ->
    Payment_handler = {handle_message, fun(Ctx@1, Message) ->
        case erlang:element(78, Message) of
            {some, Payment} ->
                Continue(Ctx@1, Payment);

            none ->
                wait_successful_payment(Ctx@1, Handle_else, Timeout, Continue)
        end
    end},
    telega@bot:wait_handler(Ctx, Payment_handler, Handle_else, Timeout).

