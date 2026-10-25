Architecture Plan: samsung_ctl (Erlang/OTP)
Phase 1: Project Structure & Tooling (rebar.config)
Using Rebar3 to manage dependencies and package the CLI into a standalone executable (escript).

Dependencies:

getopt — Robust command-line option parser for Erlang.

hackney or inets — HTTP client for REST requests (using built-in httpc or hackney).

cbor or erased — For local CoAP/CBOR decoding if interacting directly with OCF nodes.

rebar.config
Erlang
{deps, [
    {getopt, "1.0.2"},
    {hackney, "1.20.1"}
]}.

{escript_incl_apps, [samsung_ctl, getopt, hackney, ssl, public_key, asn1, crypto, idna, certifi, mimerl]}.
{escript_main_app, samsung_ctl}.
{escript_name, "samsung_ctl"}.
{escript_emu_args, "%%! +sbtu +A1\n"}.
Phase 2: Module Breakdown
samsung_ctl_app.erl / samsung_ctl.erl (Entry Point): Parses CLI options via getopt and routes commands.

samsung_ctl_cloud.erl: Manages REST communication with the SmartThings Cloud API ([https://api.smartthings.com/v1](https://api.smartthings.com/v1)).

samsung_ctl_local.erl: Manages local UDP CoAP/DTLS sockets and OCF/CBOR payload parsing.

Phase 3: Code Skeleton
1. Main Entry Point (src/samsung_ctl.erl)
Erlang
-module(samsung_ctl).
-export([main/1]).

-define(CLI_OPTIONS, [
    {help,     $h, "help",     undefined, "Show help message"},
    {command,  $c, "command",  {string, "discover"}, "Command to run: discover, status, cmd"},
    {device,   $d, "device",   {string, ""}, "SmartThings Device ID"},
    {token,    $t, "token",    {string, ""}, "SmartThings Personal Access Token"}
]).

main(Args) ->
    application:ensure_all_started(hackney),
    case getopt:parse(?CLI_OPTIONS, Args) of
        {ok, {ParsedArgs, ExtraArgs}} ->
            case proplists:get_value(help, ParsedArgs, false) of
                true -> print_help();
                false -> route_command(ParsedArgs, ExtraArgs)
            end;
        {error, {Reason, Data}} ->
            io:format("Error: ~p (~p)~n", [Reason, Data]),
            print_help()
    end.

print_help() ->
    getopt:usage(?CLI_OPTIONS, "samsung_ctl", "[options]").

route_command(Args, _Extra) ->
    Command = proplists:get_value(command, Args),
    Token = get_token(Args),
    DeviceId = proplists:get_value(device, Args),
    
    case Command of
        "discover" -> samsung_ctl_cloud:list_devices(Token);
        "status"   -> samsung_ctl_cloud:get_status(Token, DeviceId);
        Other      -> io:format("Unknown command: ~s~n", [Other])
    end.

get_token(Args) ->
    case proplists:get_value(token, Args) of
        [] -> os:getenv("SMARTTHINGS_TOKEN", "");
        T  -> T
    end.
2. Cloud REST Client (src/samsung_ctl_cloud.erl)
Erlang
-module(samsung_ctl_cloud).
-export([list_devices/1, get_status/2]).

-define(BASE_URL, "https://api.smartthings.com/v1").

list_devices(Token) ->
    Url = ?BASE_URL ++ "/devices",
    Headers = auth_header(Token),
    case hackney:get(Url, Headers, <<>>, [{follow_redirect, true}]) of
        {ok, 200, _RespHeaders, ClientRef} ->
            {ok, Body} = hackney:body(ClientRef),
            format_devices(Body);
        {ok, Status, _, ClientRef} ->
            {ok, Body} = hackney:body(ClientRef),
            io:format("API Error (~p): ~s~n", [Status, Body]);
        {error, Reason} ->
            io:format("Connection failed: ~p~n", [Reason])
    end.

get_status(Token, DeviceId) when DeviceId =/= "" ->
    Url = ?BASE_URL ++ "/devices/" ++ DeviceId ++ "/status",
    Headers = auth_header(Token),
    case hackney:get(Url, Headers, <<>>, []) of
        {ok, 200, _, ClientRef} ->
            {ok, Body} = hackney:body(ClientRef),
            io:format("~s~n", [Body]);
        {ok, Status, _, ClientRef} ->
            {ok, Body} = hackney:body(ClientRef),
            io:format("Failed to fetch status (~p): ~s~n", [Status, Body]);
        {error, Reason} ->
            io:format("Error: ~p~n", [Reason])
    end;
get_status(_Token, "") ->
    io:format("Error: --device ID is required for status check.~n").

auth_header(Token) ->
    [{"Authorization", "Bearer " ++ Token}, {"Accept", "application/json"}].

format_devices(JsonBody) ->
    % Using OTP's built-in json module (OTP 27+) or jsx/jsone
    Data = json:decode(JsonBody),
    % Parse and print items list
    io:format("~p~n", [Data]).
