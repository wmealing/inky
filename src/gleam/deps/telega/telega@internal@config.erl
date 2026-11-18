-module(telega@internal@config).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new/4]).
-export_type([config/0]).
-moduledoc(false).

-type config() :: {config, binary(), binary(), binary(), telega@client:telegram_client()}.

-spec new(telega@client:telegram_client(), binary(), binary(), gleam@option:option(binary())) -> config().
-doc(false).
new(Api_client, Server_url, Webhook_path, Secret_token) ->
    Secret_token@1 = gleam@option:lazy_unwrap(Secret_token, fun() ->
        telega@internal@utils:random_string(64)
    end),
    {config, Server_url, Webhook_path, Secret_token@1, Api_client}.

