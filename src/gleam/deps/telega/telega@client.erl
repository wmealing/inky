-module(telega@client).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([default_retry_policy/0, new/2, use_transformer/2, request_method/1, trace_transformer/1, cache_get_me/1, set_default_parse_mode/2, default_parse_mode_string/1, default_request_queue_config/0, set_request_queue/2, new_with_default_limits/2, new_with_queue/2, fetch/2, fetch_multipart/4, set_fetch_client/2, set_fetch_bits_client/2, get_fetch_bits_client/1, set_retry_policy/2, get_retry_policy/1, set_max_retry_attempts/2, set_max_retry_delay/2, set_tg_api_url/2, get_token/1, redact_token/2, default_per_chat_limits/0, shutdown/1, get_queue_length/1, is_queue_overheated/1, fetch_with_rule/3, get_api_url/1, request_body/1, map_request_body/2, new_post_request/3, new_get_request/3]).
-export_type([retry_on/0, retry_policy/0, telegram_client/0, request_queue_config/0, per_chat_limits/0, request_queue_rule/0, telegram_api_request/0]).
-moduledoc(~" Module provides a simple interface to the Telegram Bot API.
 If you want to use `telega` as a Telegram client, you can use only this module.

 Use an adapter package like `telega_httpc` or `telega_hackney` to create a client,
 or provide your own `FetchClient` function.

 ```gleam
 import telega/client
 import telega/api

 fn main() {
   ...
   let response = client.new(token, my_fetch_adapter) |> api.send_message(client, send_message_parameters)
   ...
 }
 ```").

-type retry_on() :: never | only_idempotent | always.

-type retry_policy() :: {retry_policy, integer(), integer(), integer(), boolean(), retry_on(), retry_on(), integer()}.

-opaque telegram_client() :: {telegram_client, binary(), retry_policy(), binary(), fun((gleam@http@request:request(binary())) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()}), gleam@option:option(fun((gleam@http@request:request(bitstring())) -> {ok, gleam@http@response:response(bitstring())} | {error, telega@error:telega_error()})), gleam@option:option(telega@internal@request_queue:request_queue()), boolean(), list(fun((telegram_api_request(), fun((telegram_api_request()) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()})) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()})), gleam@option:option(telega@format:parse_mode())}.

-type request_queue_config() :: {request_queue_config, list(request_queue_rule()), gleam@option:option(integer()), gleam@option:option(integer()), gleam@option:option(per_chat_limits())}.

-type per_chat_limits() :: {per_chat_limits, integer(), integer(), integer(), integer()}.

-type request_queue_rule() :: {request_queue_rule, binary(), integer(), integer(), integer()}.

-opaque telegram_api_request() :: {telegram_api_post_request, binary(), binary(), binary()} | {telegram_api_get_request, binary(), gleam@option:option(list({binary(), binary()})), binary()} | {telegram_api_multipart_request, binary(), bitstring(), binary(), binary()}.

-spec default_retry_policy() -> retry_policy().
-doc(~" Four attempts, one second apart and doubling, and only methods that create
 nothing are repeated on a 5xx or a transport failure.").
default_retry_policy() ->
    {retry_policy, 4, 1000, 30000, true, only_idempotent, only_idempotent, 60000}.

-spec new(binary(), fun((gleam@http@request:request(binary())) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()})) -> telegram_client().
-doc(~" Create a new Telegram client with the given fetch client adapter.").
new(Token, Fetch_client) ->
    {telegram_client, Token, default_retry_policy(), ~"https://api.telegram.org/bot", Fetch_client, none, none, false, [], none}.

-spec use_transformer(telegram_client(), fun((telegram_api_request(), fun((telegram_api_request()) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()})) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()})) -> telegram_client().
-doc(~" Add a transformer to the client's middleware chain.
 Transformers run in the order they were added: the first added
 is the outermost (sees the request first, the result last).").
use_transformer(Client, Transformer) ->
    {telegram_client, erlang:element(2, Client), erlang:element(3, Client), erlang:element(4, Client), erlang:element(5, Client), erlang:element(6, Client), erlang:element(7, Client), erlang:element(8, Client), lists:append(erlang:element(9, Client), [Transformer]), erlang:element(10, Client)}.

-spec redact_tokens(binary()) -> binary().
-doc(~" A trace has no client to ask for the token, so it matches the shape
 Telegram tokens have: digits, a colon, then 30+ token characters.").
redact_tokens(Text) ->
    case gleam@regexp:from_string(~"[0-9]{5,}:[A-Za-z0-9_-]{30,}") of
        {ok, Token} ->
            gleam_regexp_ffi:replace(Token, Text, ~"<token>");

        {error, _} ->
            Text
    end.

-spec traced_text(binary()) -> binary().
traced_text(Text) ->
    Text@1 = redact_tokens(Text),
    case string:length(Text@1) > 500 of
        true ->
            <<<<" "/utf8, (gleam@string:slice(Text@1, 0, 500))/binary>>/binary, "…"/utf8>>;

        false ->
            <<" "/utf8, Text@1/binary>>
    end.

-spec native_to_millisecond(integer()) -> integer().
native_to_millisecond(Time) ->
    erlang:convert_time_unit(Time, erlang:binary_to_atom(~"native"), erlang:binary_to_atom(~"millisecond")).

-spec elapsed_ms(integer()) -> binary().
elapsed_ms(Started_at) ->
    Elapsed = erlang:monotonic_time() - Started_at,
    <<(erlang:integer_to_binary(native_to_millisecond(Elapsed)))/binary, "ms"/utf8>>.

-spec traced_body(telegram_api_request()) -> binary().
traced_body(Api_request) ->
    case Api_request of
        {telegram_api_post_request, _, Body, _} ->
            traced_text(Body);

        {telegram_api_get_request, _, {some, Query}, _} ->
            traced_text(gleam@string:inspect(Query));

        {telegram_api_get_request, _, _, _} ->
            ~"";

        {telegram_api_multipart_request, _, Body@1, _, _} ->
            <<<<" <"/utf8, (erlang:integer_to_binary(erlang:byte_size(Body@1)))/binary>>/binary, " bytes>"/utf8>>
    end.

-spec request_method(telegram_api_request()) -> binary().
-doc(~" Get the Telegram API method name of a request (e.g. \"sendMessage\").").
request_method(Request) ->
    erlang:element(4, Request).

-spec trace_transformer(logging:log_level()) -> fun((telegram_api_request(), fun((telegram_api_request()) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()})) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()}).
-doc(~" A transformer that logs every API call at `level`: the method and request
 body on the way out, the status and elapsed time on the way back, the
 description on a failure.

 ```gleam
 let client =
   client.new(token:, fetch_client:)
   |> client.use_transformer(client.trace_transformer(logging.Debug))
 ```

 Add it first if you want it to time the whole chain, last to see the
 request as it actually goes out. Bodies are truncated and anything shaped
 like a bot token is replaced with `<token>` — a fetch error carries the
 request URL, and the URL carries the token. Everything else in a body is
 logged verbatim, so this is a debugging tool, not something to leave on in
 production with user data flowing through it.").
trace_transformer(Level) ->
    fun(Api_request, Next) ->
        Method = request_method(Api_request),
        Started_at = erlang:monotonic_time(),
        logging:log(Level, <<<<"telega -> "/utf8, Method/binary>>/binary, (traced_body(Api_request))/binary>>),
        Result = Next(Api_request),
        Took = elapsed_ms(Started_at),
        case Result of
            {ok, {response, Status, _, Body}} ->
                logging:log(Level, <<<<<<<<<<<<"telega <- "/utf8, Method/binary>>/binary, " "/utf8>>/binary, (erlang:integer_to_binary(Status))/binary>>/binary, " in "/utf8>>/binary, Took/binary>>/binary, (traced_text(Body))/binary>>);

            {error, Reason} ->
                logging:log(Level, <<<<<<<<<<"telega <- "/utf8, Method/binary>>/binary, " failed in "/utf8>>/binary, Took/binary>>/binary, ": "/utf8>>/binary, (redact_tokens(telega@error:to_string(Reason)))/binary>>)
        end,
        Result
    end.

-spec cache_get_me(telegram_client()) -> telegram_client().
-doc(~" Answer `getMe` from a cache instead of the network after the first call.

 `getMe` is asked once at startup by `telega` itself and then again by
 anything that wants `bot_info`; the answer only changes when you rename the
 bot. The cache lives in an ETS table of its own, so it survives whichever
 process happened to make the first call — and it is never invalidated, so a
 bot renamed through `setMyName` keeps reporting the old name until the node
 restarts.

 Only a successful response is cached; a failure is retried the next time.").
cache_get_me(Client) ->
    Table = telega@internal@ets_table:create_owned(),
    use_transformer(Client, fun(Api_request, Next) ->
        case request_method(Api_request) of
            ~"getMe" ->
                case ets:lookup(Table, ~"getMe") of
                    [{_, Status, Body}] ->
                        {ok, {response, Status, [], Body}};

                    _ ->
                        Result = Next(Api_request),
                        case Result of
                            {ok, {response, 200, _, Body@1}} ->
                                ets:insert(Table, {~"getMe", 200, Body@1}),
                                nil;

                            _ ->
                                nil
                        end,
                        Result
                end;

            _ ->
                Next(Api_request)
        end
    end).

-spec set_default_parse_mode(telegram_client(), telega@format:parse_mode()) -> telegram_client().
-doc(~" Set the default parse mode for `telega/reply` text helpers
 (`with_text`, `with_markup`, `edit_text`, ...). Explicit helpers like
 `with_html` and parameters with a parse mode already set are not affected.").
set_default_parse_mode(Client, Parse_mode) ->
    {telegram_client, erlang:element(2, Client), erlang:element(3, Client), erlang:element(4, Client), erlang:element(5, Client), erlang:element(6, Client), erlang:element(7, Client), erlang:element(8, Client), erlang:element(9, Client), {some, Parse_mode}}.

-spec default_parse_mode_string(telegram_client()) -> gleam@option:option(binary()).
-doc(~" Get the default parse mode as an API string (e.g. `Some(\"HTML\")`),
 or `None` if no default is configured.").
default_parse_mode_string(Client) ->
    gleam@option:map(erlang:element(10, Client), fun telega@format:parse_mode_to_string/1).

-spec default_request_queue_config() -> request_queue_config().
default_request_queue_config() ->
    Default_config = telega@internal@request_queue:default_config(),
    Rules = gleam@list:map(erlang:element(2, Default_config), fun(Rule) ->
        {request_queue_rule, erlang:element(2, Rule), erlang:element(3, Rule), erlang:element(4, Rule), erlang:element(5, Rule)}
    end),
    {request_queue_config, Rules, erlang:element(3, Default_config), erlang:element(4, Default_config), gleam@option:map(erlang:element(5, Default_config), fun(Limits) ->
        {per_chat_limits, erlang:element(2, Limits), erlang:element(3, Limits), erlang:element(4, Limits), erlang:element(5, Limits)}
    end)}.

-spec set_request_queue(telegram_client(), request_queue_config()) -> {ok, telegram_client()} | {error, telega@error:telega_error()}.
-doc(~" Enable request queue with custom configuration for rate limiting

 The request queue helps prevent hitting Telegram's rate limits by:
 - Queuing requests when limits are reached
 - Automatically retrying failed requests with exponential backoff
 - Supporting different rate limits for different types of requests

 ## Example

 ```gleam
 import telega/client

 // Start from the defaults and change what you need, so a new field in a
 // later version does not turn into a compile error here.
 let config = client.RequestQueueConfig(
   ..client.default_request_queue_config(),
   rules: [
     // Default rule for most requests
     client.RequestQueueRule(
       id: \"default\",
       rate: 30,        // 30 requests
       limit: 1000,     // per 1 second
       priority: 5,
     ),
     // Slower rate for sending messages
     client.RequestQueueRule(
       id: \"send_message\",
       rate: 1,         // 1 request
       limit: 1000,     // per 1 second
       priority: 10,
     ),
     // Higher priority for important requests
     client.RequestQueueRule(
       id: \"important\",
       rate: 5,
       limit: 1000,
       priority: 1,     // Lower number = higher priority
     ),
   ],
   overall_rate: Some(30),    // Global limit across all rules
   overall_limit: Some(100),  // Max concurrent requests
   // 1/s per private chat, 20/min per group; `None` to pace by the global
   // rules only.
   per_chat: Some(client.default_per_chat_limits()),
 )

 let assert Ok(client) =
   client.new(token)
   |> client.set_request_queue(config)

 // Use specific rule for rate-limited operations
 client.fetch_with_rule(request, client, \"send_message\")

 // Check queue status
 let queue_length = client.get_queue_length(client)
 let is_busy = client.is_queue_overheated(client)
 ```").
set_request_queue(Client, Config) ->
    case erlang:element(7, Client) of
        {some, Queue} ->
            telega@internal@request_queue:shutdown(Queue);

        none ->
            nil
    end,
    gleam@result:'try'(begin
        _pipe = telega@internal@request_queue:start({queue_config, gleam@list:map(erlang:element(2, Config), fun(Rule) ->
            {rule, erlang:element(2, Rule), erlang:element(3, Rule), erlang:element(4, Rule), erlang:element(5, Rule)}
        end), erlang:element(3, Config), erlang:element(4, Config), gleam@option:map(erlang:element(5, Config), fun(Limits) ->
            {per_chat_limits, erlang:element(2, Limits), erlang:element(3, Limits), erlang:element(4, Limits), erlang:element(5, Limits)}
        end)}),
        gleam@result:map_error(_pipe, fun(_) ->
            {fetch_error, ~"Failed to start request queue"}
        end)
    end, fun(Queue@1) ->
        {ok, {telegram_client, erlang:element(2, Client), erlang:element(3, Client), erlang:element(4, Client), erlang:element(5, Client), erlang:element(6, Client), {some, Queue@1}, erlang:element(5, Config) /= none, erlang:element(9, Client), erlang:element(10, Client)}}
    end).

-spec new_with_default_limits(binary(), fun((gleam@http@request:request(binary())) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()})) -> {ok, telegram_client()} | {error, telega@error:telega_error()}.
-doc(~" Create a client that paces itself by Telegram's documented limits.

 That is 30 requests per second overall, 1 per second to any one private
 chat and 20 per minute to any one group, supergroup or channel — see
 `default_request_queue_config`. Requests over the limit wait in the queue
 instead of coming back as a 429.

 ```gleam
 let assert Ok(api_client) =
   client.new_with_default_limits(token:, fetch_client:)
 ```").
new_with_default_limits(Token, Fetch_client) ->
    _pipe = new(Token, Fetch_client),
    set_request_queue(_pipe, default_request_queue_config()).

-spec new_with_queue(binary(), fun((gleam@http@request:request(binary())) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()})) -> {ok, telegram_client()} | {error, telega@error:telega_error()}.
-doc(~" Create a new Telegram client with default request queue configuration.

 The older name for `new_with_default_limits`; the two are the same call.").
new_with_queue(Token, Fetch_client) ->
    new_with_default_limits(Token, Fetch_client).

-spec queue_for(telegram_client(), binary()) -> gleam@option:option(telega@internal@request_queue:request_queue()).
-doc(~" The queue a call to `method` goes through, if any.

 `getUpdates` never does. It is a long poll that holds its slot for the whole
 polling timeout (30 s by default) while Telegram rate-limits nothing about
 it, so queueing it would spend a concurrency slot the bot needs for its
 replies. Only the polling worker calls it, one call at a time, so it needs
 no pacing of its own.").
queue_for(Client, Method) ->
    case Method of
        ~"getUpdates" ->
            none;

        _ ->
            erlang:element(7, Client)
    end.

-spec retry_delay_from_response(retry_policy(), gleam@http@response:response(binary())) -> integer().
-doc(~" Extract the delay in milliseconds from a 429 response's
 `parameters.retry_after` (seconds), falling back to the policy's base delay.").
retry_delay_from_response(Policy, Response) ->
    _pipe = gleam@json:parse(erlang:element(4, Response), gleam@dynamic@decode:at([~"parameters", ~"retry_after"], {decoder, fun gleam@dynamic@decode:decode_int/1})),
    _pipe@1 = gleam@result:map(_pipe, fun(Retry_after) ->
        Retry_after * 1000
    end),
    gleam@result:unwrap(_pipe@1, erlang:element(3, Policy)).

-spec backoff_delay(retry_policy(), integer()) -> integer().
-doc(~" Exponential backoff for the `attempt`-th failed try (1-based), capped by
 `max_delay_ms` and optionally spread over the lower half of the window.").
backoff_delay(Policy, Attempt) ->
    Doublings = gleam@int:min(gleam@int:max(Attempt - 1, 0), 30),
    Delay = gleam@int:min(erlang:element(3, Policy) * erlang:'bsl'(1, Doublings), erlang:element(4, Policy)),
    case erlang:element(5, Policy) andalso (Delay > 1) of
        false ->
            Delay;

        true ->
            Half = Delay div 2,
            Half + gleam@int:random((Delay - Half) + 1)
    end.

-spec may_retry(retry_on(), binary()) -> boolean().
-doc(~" Whether a failure of this kind, for this method, may be repeated.").
may_retry(On, Method) ->
    case On of
        never ->
            false;

        always ->
            true;

        only_idempotent ->
            telega@internal@method_info:is_idempotent(Method)
    end.

-spec emit_api_retry(binary(), integer(), integer()) -> nil.
emit_api_retry(Method, Attempt, Retry_delay) ->
    telega@telemetry:execute([~"telega", ~"api_call", ~"retry"], [{~"retry_after", Retry_delay}], [{~"method", {string_value, Method}}, {~"attempt", {int_value, Attempt}}]).

-spec do_send_with_retry(telegram_client(), binary(), fun(() -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()}), integer()) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()}.
do_send_with_retry(Client, Method, Send, Attempt) ->
    Policy = erlang:element(3, Client),
    Response = Send(),
    gleam@bool:guard(Attempt >= erlang:element(2, Policy), Response, fun() ->
        Again = fun(Delay) ->
            emit_api_retry(Method, Attempt, Delay),
            gleam_erlang_ffi:sleep(Delay),
            do_send_with_retry(Client, Method, Send, Attempt + 1)
        end,
        Retry_if_allowed = fun(On, Give_up) ->
            case may_retry(On, Method) of
                true ->
                    Again(backoff_delay(Policy, Attempt));

                false ->
                    Give_up
            end
        end,
        case Response of
            {ok, Res} ->
                case erlang:element(2, Res) of
                    429 ->
                        Retry_delay = retry_delay_from_response(Policy, Res),
                        case Retry_delay > erlang:element(8, Policy) of
                            true ->
                                {ok, Res};

                            false ->
                                Again(Retry_delay)
                        end;

                    Status when Status >= 500 ->
                        Retry_if_allowed(erlang:element(6, Policy), {ok, Res});

                    _ ->
                        {ok, Res}
                end;

            {error, E} ->
                Retry_if_allowed(erlang:element(7, Policy), {error, E})
        end
    end).

-spec send_with_retry(telegram_client(), binary(), gleam@http@request:request(binary())) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()}.
send_with_retry(Client, Method, Api_request) ->
    do_send_with_retry(Client, Method, fun() ->
        (erlang:element(5, Client))(Api_request)
    end, 1).

-spec set_query(gleam@http@request:request(EUV), gleam@option:option(list({binary(), binary()}))) -> gleam@http@request:request(EUV).
set_query(Api_request, Query) ->
    case Query of
        none ->
            Api_request;

        {some, Query@1} ->
            gleam@http@request:set_query(Api_request, Query@1)
    end.

-spec api_to_request(telegram_api_request()) -> {ok, gleam@http@request:request(binary())} | {error, telega@error:telega_error()}.
api_to_request(Api_request) ->
    _pipe = case Api_request of
        {telegram_api_get_request, Url, Query, _} ->
            _pipe@1 = gleam@http@request:to(Url),
            gleam@result:map(_pipe@1, fun(Req) ->
                _pipe@2 = Req,
                _pipe@3 = gleam@http@request:set_method(_pipe@2, get),
                set_query(_pipe@3, Query)
            end);

        {telegram_api_post_request, Url@1, Body, _} ->
            _pipe@2 = gleam@http@request:to(Url@1),
            gleam@result:map(_pipe@2, fun(Req) ->
                _pipe@3 = Req,
                _pipe@4 = gleam@http@request:set_body(_pipe@3, Body),
                _pipe@5 = gleam@http@request:set_method(_pipe@4, post),
                gleam@http@request:set_header(_pipe@5, ~"Content-Type", ~"application/json")
            end);

        {telegram_api_multipart_request, _, _, _, _} ->
            {error, nil}
    end,
    gleam@result:map_error(_pipe, fun(_) ->
        api_to_request_convert_error
    end).

-spec chat_id_of(telegram_client(), telegram_api_request()) -> gleam@option:option(integer()).
-doc(~" The `chat_id` a request is addressed to, when the queue paces per chat.

 Read straight off the outgoing request — the JSON body for a POST, the query
 string for a GET — so no call site has to thread it through. A `@username`
 chat has no numeric id and is paced by the global rules only, and so is a
 raw upload, whose body is binary rather than JSON.").
chat_id_of(Client, Api_request) ->
    gleam@bool:guard(not erlang:element(8, Client), none, fun() ->
        case Api_request of
            {telegram_api_post_request, _, Body, _} ->
                _pipe = gleam@json:parse(Body, gleam@dynamic@decode:at([~"chat_id"], {decoder, fun gleam@dynamic@decode:decode_int/1})),
                gleam@option:from_result(_pipe);

            {telegram_api_get_request, _, {some, Query}, _} ->
                _pipe@1 = gleam@list:key_find(Query, ~"chat_id"),
                _pipe@2 = gleam@result:'try'(_pipe@1, fun gleam_stdlib:parse_int/1),
                gleam@option:from_result(_pipe@2);

            {telegram_api_get_request, _, _, _} ->
                none;

            {telegram_api_multipart_request, _, _, _, _} ->
                none
        end
    end).

-spec apply_transformers(list(fun((telegram_api_request(), fun((telegram_api_request()) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()})) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()})), telegram_api_request(), fun((telegram_api_request()) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()})) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()}.
apply_transformers(Transformers, Request, Terminal) ->
    case Transformers of
        [] ->
            Terminal(Request);

        [Transformer | Rest] ->
            Transformer(Request, fun(Request@1) ->
                apply_transformers(Rest, Request@1, Terminal)
            end)
    end.

-spec fetch_with_telemetry(binary(), fun(() -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()})) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()}.
-doc(~" Wraps a request execution in `telega.api_call` start/stop/exception events.").
fetch_with_telemetry(Method, Run) ->
    Metadata = [{~"method", {string_value, Method}}],
    Started_at = erlang:monotonic_time(),
    telega@telemetry:execute([~"telega", ~"api_call", ~"start"], [{~"system_time", erlang:system_time()}], Metadata),
    Result = Run(),
    Duration = erlang:monotonic_time() - Started_at,
    case Result of
        {ok, Response} ->
            telega@telemetry:execute([~"telega", ~"api_call", ~"stop"], [{~"duration", Duration}], [{~"status", {int_value, erlang:element(2, Response)}} | Metadata]);

        {error, Error} ->
            telega@telemetry:execute([~"telega", ~"api_call", ~"exception"], [{~"duration", Duration}], [{~"error", {string_value, gleam@string:inspect(Error)}} | Metadata])
    end,
    Result.

-spec fetch(telegram_api_request(), telegram_client()) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()}.
-doc(~" Send a request to the Telegram Bot API.

 With a request [queue](#set_request_queue) configured, the call is paced by
 the rule for the chat it addresses when the queue has per-chat limits, and
 by the `default` rule otherwise. `getUpdates` never goes through the queue.").
fetch(Api_request, Client) ->
    fetch_with_telemetry(erlang:element(4, Api_request), fun() ->
        apply_transformers(erlang:element(9, Client), Api_request, fun(Api_request@1) ->
            Method = erlang:element(4, Api_request@1),
            Chat_id = chat_id_of(Client, Api_request@1),
            gleam@result:'try'(api_to_request(Api_request@1), fun(Api_request@2) ->
                Send = fun() ->
                    send_with_retry(Client, Method, Api_request@2)
                end,
                case queue_for(Client, Method) of
                    {some, Queue} ->
                        telega@internal@request_queue:execute_for_chat(Queue, Chat_id, Send);

                    none ->
                        Send()
                end
            end)
        end)
    end).

-spec stringify_response({ok, gleam@http@response:response(bitstring())} | {error, telega@error:telega_error()}) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()}.
stringify_response(Response) ->
    gleam@result:'try'(Response, fun(Response@1) ->
        _pipe = gleam@bit_array:to_string(erlang:element(4, Response@1)),
        _pipe@1 = gleam@result:replace_error(_pipe, {fetch_error, ~"upload response body was not valid UTF-8"}),
        gleam@result:map(_pipe@1, fun(_capture) ->
            gleam@http@response:set_body(Response@1, _capture)
        end)
    end).

-spec build_url(telegram_client(), binary()) -> binary().
build_url(Client, Path) ->
    <<<<<<(erlang:element(4, Client))/binary, (erlang:element(2, Client))/binary>>/binary, "/"/utf8>>/binary, Path/binary>>.

-spec fetch_multipart(telegram_client(), binary(), binary(), bitstring()) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()}.
-doc(~" Send a `multipart/form-data` POST (a `BitArray` body) to `method`, routed
 through the SAME transformer chain, request queue and 429-retry path as
 JSON calls, using the configured `FetchBitsClient`. This is how raw file
 uploads (e.g. sending a photo by bytes) honor the one-queue rate-limit
 invariant — there is no second HTTP client. Errors if no `FetchBitsClient`
 is configured.").
fetch_multipart(Client, Method, Content_type, Body) ->
    fetch_with_telemetry(Method, fun() ->
        apply_transformers(erlang:element(9, Client), {telegram_api_multipart_request, build_url(Client, Method), Body, Method, Content_type}, fun(Api_request) ->
            gleam@result:'try'(case erlang:element(6, Client) of
                {some, F} ->
                    {ok, F};

                none ->
                    {error, {fetch_error, <<"No FetchBitsClient configured for multipart upload. Use "/utf8, "client.set_fetch_bits_client or an adapter like telega_httpc."/utf8>>}}
            end, fun(Fetch_bits) ->
                gleam@result:'try'(case Api_request of
                    {telegram_api_multipart_request, Url, Body@1, Method@1, Content_type@1} ->
                        {ok, {Url, Body@1, Method@1, Content_type@1}};

                    {telegram_api_post_request, _, _, _} ->
                        {error, {fetch_error, <<<<"A transformer replaced the multipart upload for "/utf8, Method/binary>>/binary, " with a non-multipart request; uploads must stay multipart."/utf8>>}};

                    {telegram_api_get_request, _, _, _} ->
                        {error, {fetch_error, <<<<"A transformer replaced the multipart upload for "/utf8, Method/binary>>/binary, " with a non-multipart request; uploads must stay multipart."/utf8>>}}
                end, fun(_use0) ->
                    {Url@1, Body@2, Method@2, Content_type@2} = _use0,
                    gleam@result:'try'(begin
                        _pipe = gleam@http@request:to(Url@1),
                        gleam@result:map_error(_pipe, fun(_) ->
                            api_to_request_convert_error
                        end)
                    end, fun(Req) ->
                        Bits_req = begin
                            _pipe@1 = Req,
                            _pipe@2 = gleam@http@request:set_body(_pipe@1, Body@2),
                            _pipe@3 = gleam@http@request:set_method(_pipe@2, post),
                            gleam@http@request:set_header(_pipe@3, ~"content-type", Content_type@2)
                        end,
                        Send = fun() ->
                            _pipe@4 = Fetch_bits(Bits_req),
                            stringify_response(_pipe@4)
                        end,
                        Send_with_retries = fun() ->
                            do_send_with_retry(Client, Method@2, Send, 1)
                        end,
                        case queue_for(Client, Method@2) of
                            {some, Queue} ->
                                telega@internal@request_queue:execute_for_chat(Queue, chat_id_of(Client, Api_request), Send_with_retries);

                            none ->
                                Send_with_retries()
                        end
                    end)
                end)
            end)
        end)
    end).

-spec set_fetch_client(telegram_client(), fun((gleam@http@request:request(binary())) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()})) -> telegram_client().
-doc(~" Set the HTTP client to use.").
set_fetch_client(Client, Fetch_client) ->
    {telegram_client, erlang:element(2, Client), erlang:element(3, Client), erlang:element(4, Client), Fetch_client, erlang:element(6, Client), erlang:element(7, Client), erlang:element(8, Client), erlang:element(9, Client), erlang:element(10, Client)}.

-spec set_fetch_bits_client(telegram_client(), fun((gleam@http@request:request(bitstring())) -> {ok, gleam@http@response:response(bitstring())} | {error, telega@error:telega_error()})) -> telegram_client().
-doc(~" Set the binary HTTP client for file downloads.").
set_fetch_bits_client(Client, Fetch_bits_client) ->
    {telegram_client, erlang:element(2, Client), erlang:element(3, Client), erlang:element(4, Client), erlang:element(5, Client), {some, Fetch_bits_client}, erlang:element(7, Client), erlang:element(8, Client), erlang:element(9, Client), erlang:element(10, Client)}.

-spec get_fetch_bits_client(telegram_client()) -> gleam@option:option(fun((gleam@http@request:request(bitstring())) -> {ok, gleam@http@response:response(bitstring())} | {error, telega@error:telega_error()})).
-doc(~" Get the binary HTTP client, if configured.").
get_fetch_bits_client(Client) ->
    erlang:element(6, Client).

-spec set_retry_policy(telegram_client(), retry_policy()) -> telegram_client().
-doc(~" Replace the whole retry policy.

 ```gleam
 client.new(token:, fetch_client:)
 |> client.set_retry_policy(
   client.RetryPolicy(
     ..client.default_retry_policy(),
     max_attempts: 6,
     base_delay_ms: 250,
     retry_on_transport_errors: client.Always,
   ),
 )
 ```").
set_retry_policy(Client, Retry_policy) ->
    {telegram_client, erlang:element(2, Client), Retry_policy, erlang:element(4, Client), erlang:element(5, Client), erlang:element(6, Client), erlang:element(7, Client), erlang:element(8, Client), erlang:element(9, Client), erlang:element(10, Client)}.

-spec get_retry_policy(telegram_client()) -> retry_policy().
-doc(~" The retry policy this client uses.").
get_retry_policy(Client) ->
    erlang:element(3, Client).

-spec set_max_retry_attempts(telegram_client(), integer()) -> telegram_client().
-doc(~" Set the maximum number of *retries* after the first attempt.

 A shorthand for `RetryPolicy.max_attempts`, which counts the first attempt
 too: `set_max_retry_attempts(0)` means one attempt and no retry.").
set_max_retry_attempts(Client, Max_retry_attempts) ->
    {telegram_client, erlang:element(2, Client), begin
        _record = erlang:element(3, Client),
        {retry_policy, gleam@int:max(Max_retry_attempts + 1, 1), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), erlang:element(8, _record)}
    end, erlang:element(4, Client), erlang:element(5, Client), erlang:element(6, Client), erlang:element(7, Client), erlang:element(8, Client), erlang:element(9, Client), erlang:element(10, Client)}.

-spec set_max_retry_delay(telegram_client(), integer()) -> telegram_client().
-doc(~" Set the longest 429 `retry_after` the client will wait out.

 Telegram can ask for minutes; sleeping that off blocks the process that made
 the call (a chat instance, the broadcast actor). Beyond this the 429
 response is returned to the caller instead. Default is 60_000 ms.

 A shorthand for `RetryPolicy.max_retry_after_ms`.").
set_max_retry_delay(Client, Max_retry_delay) ->
    {telegram_client, erlang:element(2, Client), begin
        _record = erlang:element(3, Client),
        {retry_policy, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), Max_retry_delay}
    end, erlang:element(4, Client), erlang:element(5, Client), erlang:element(6, Client), erlang:element(7, Client), erlang:element(8, Client), erlang:element(9, Client), erlang:element(10, Client)}.

-spec set_tg_api_url(telegram_client(), binary()) -> telegram_client().
-doc(~" Set the Telegram Bot API URL.").
set_tg_api_url(Client, Tg_api_url) ->
    {telegram_client, erlang:element(2, Client), erlang:element(3, Client), Tg_api_url, erlang:element(5, Client), erlang:element(6, Client), erlang:element(7, Client), erlang:element(8, Client), erlang:element(9, Client), erlang:element(10, Client)}.

-spec get_token(telegram_client()) -> binary().
-doc(~" Get the bot token from the client").
get_token(Client) ->
    erlang:element(2, Client).

-spec redact_token(telegram_client(), binary()) -> binary().
-doc(~" Replaces every occurrence of the bot token in `text` with `<token>`.

 Telegram puts the token in the URL of every request, so any message built
 from a URL — an error, a log line, a link shown to a user — leaks it unless
 it goes through this function first.").
redact_token(Client, Text) ->
    case erlang:element(2, Client) of
        ~"" ->
            Text;

        Token ->
            gleam@string:replace(Text, Token, ~"<token>")
    end.

-spec default_per_chat_limits() -> per_chat_limits().
-doc(~" 1 request per second per private chat, 20 per minute per group.").
default_per_chat_limits() ->
    Limits = telega@internal@request_queue:default_per_chat_limits(),
    {per_chat_limits, erlang:element(2, Limits), erlang:element(3, Limits), erlang:element(4, Limits), erlang:element(5, Limits)}.

-spec shutdown(telegram_client()) -> nil.
-doc(~" Shutdown the client and its request queue

 Only recommended if request queue is enabled.").
shutdown(Client) ->
    case erlang:element(7, Client) of
        {some, Queue} ->
            telega@internal@request_queue:shutdown(Queue);

        none ->
            nil
    end.

-spec get_queue_length(telegram_client()) -> integer().
-doc(~" Get the total number of requests waiting in the queue

 Returns 0 if no queue is configured").
get_queue_length(Client) ->
    case erlang:element(7, Client) of
        {some, Queue} ->
            telega@internal@request_queue:total_length(Queue);

        none ->
            0
    end.

-spec is_queue_overheated(telegram_client()) -> boolean().
-doc(~" Check if the queue is overheated (any rule is at its rate limit)

 Returns False if no queue is configured").
is_queue_overheated(Client) ->
    case erlang:element(7, Client) of
        {some, Queue} ->
            telega@internal@request_queue:is_overheated(Queue);

        none ->
            false
    end.

-spec fetch_with_rule(telegram_api_request(), telegram_client(), binary()) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()}.
fetch_with_rule(Api_request, Client, Rule_id) ->
    fetch_with_telemetry(erlang:element(4, Api_request), fun() ->
        apply_transformers(erlang:element(9, Client), Api_request, fun(Api_request@1) ->
            Method = erlang:element(4, Api_request@1),
            gleam@result:'try'(api_to_request(Api_request@1), fun(Api_request@2) ->
                Request_id = telega@internal@utils:random_string(32),
                Send = fun() ->
                    send_with_retry(Client, Method, Api_request@2)
                end,
                case erlang:element(7, Client) of
                    {some, Queue} ->
                        telega@internal@request_queue:execute_with_rule(Queue, Request_id, Rule_id, Send);

                    none ->
                        Send()
                end
            end)
        end)
    end).

-spec get_api_url(telegram_client()) -> binary().
get_api_url(Client) ->
    erlang:element(4, Client).

-spec request_body(telegram_api_request()) -> gleam@option:option(binary()).
-doc(~" Get the JSON body of a request. Returns `None` for GET requests.").
request_body(Request) ->
    case Request of
        {telegram_api_post_request, _, Body, _} ->
            {some, Body};

        {telegram_api_get_request, _, _, _} ->
            none;

        {telegram_api_multipart_request, _, _, _, _} ->
            none
    end.

-spec map_request_body(telegram_api_request(), fun((binary()) -> binary())) -> telegram_api_request().
-doc(~" Transform the JSON body of a POST request. GET requests are returned unchanged.").
map_request_body(Request, Mapper) ->
    case Request of
        {telegram_api_post_request, Url, Body, Method} ->
            {telegram_api_post_request, Url, Mapper(Body), Method};

        {telegram_api_get_request, _, _, _} ->
            Request;

        {telegram_api_multipart_request, _, _, _, _} ->
            Request
    end.

-spec new_post_request(telegram_client(), binary(), binary()) -> telegram_api_request().
new_post_request(Client, Path, Body) ->
    {telegram_api_post_request, build_url(Client, Path), Body, Path}.

-spec new_get_request(telegram_client(), binary(), gleam@option:option(list({binary(), binary()}))) -> telegram_api_request().
new_get_request(Client, Path, Query) ->
    {telegram_api_get_request, build_url(Client, Path), Query, Path}.

