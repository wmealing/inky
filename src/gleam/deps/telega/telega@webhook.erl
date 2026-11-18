-module(telega@webhook).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([admit/3, health_probe/4]).
-export_type([admission/0]).
-moduledoc(~" What every webhook adapter checks before an update reaches the bot.

 `telega_wisp` and `telega_mist` are thin: they read the request and answer
 it. The decisions — is this the bot's path, does the secret match, is the
 bot in a state to take an update, is this a health probe — live here, so
 an adapter for another server is a few lines over `admit` and
 `health_probe`, and all adapters reject and report alike.").

-type admission() :: not_webhook | {rejected, integer()} | admitted.

-spec admit(telega:telega(any(), any(), any()), list(binary()), {ok, binary()} | {error, nil}) -> admission().
-doc(~" Decide what to do with a request, from its path segments and the value of
 [`secret_header`](#secret_header) (`Error(Nil)` when absent).

 The checks run in this order, so a request that is not ours costs nothing
 and a wrong secret is turned away before the body is read.").
admit(Telega, Path_segments, Secret_token) ->
    case telega:is_webhook_path(Telega, gleam@string:join(Path_segments, ~"/")) of
        false ->
            not_webhook;

        true ->
            case telega:is_secret_token_valid(Telega, gleam@result:unwrap(Secret_token, ~"")) of
                false ->
                    {rejected, 401};

                true ->
                    case telega:is_healthy(telega:health(Telega)) of
                        false ->
                            {rejected, 503};

                        true ->
                            admitted
                    end
            end
    end.

-spec list_drop_empty(list(binary())) -> list(binary()).
list_drop_empty(Segments) ->
    case Segments of
        [] ->
            [];

        [~"" | Rest] ->
            list_drop_empty(Rest);

        [Segment | Rest@1] ->
            [Segment | list_drop_empty(Rest@1)]
    end.

-spec segments(binary()) -> list(binary()).
segments(Path) ->
    _pipe = Path,
    _pipe@1 = gleam@string:trim(_pipe),
    _pipe@2 = gleam@string:split(_pipe@1, ~"/"),
    list_drop_empty(_pipe@2).

-spec health_probe(telega:telega(any(), any(), any()), gleam@http:method(), list(binary()), binary()) -> {ok, {integer(), binary()}} | {error, nil}.
-doc(~" `Ok(#(status, json))` when the request is a health probe — a `GET` on
 `path` (leading and trailing slashes ignored) — and `Error(Nil)` for any
 other request.

 The status is `200` while the bot actor is alive, accepting updates and
 below the cap set by `telega.with_max_in_flight`, `503` otherwise; the body
 is `telega.health_to_json`. That is what a load balancer, a Kubernetes
 readiness probe or a fly.io health check wants: a deploy drains out of
 rotation instead of black-holing updates.").
health_probe(Telega, Method, Path_segments, Path) ->
    case (Method =:= get) andalso (Path_segments =:= segments(Path)) of
        false ->
            {error, nil};

        true ->
            Health = telega:health(Telega),
            {ok, {telega:health_status_code(Health), telega:health_to_json(Health)}}
    end.

