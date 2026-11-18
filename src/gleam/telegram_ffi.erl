-module(telegram_ffi).

%% telegram.gleam's HTTP: one request through OTP's httpc. Used instead of
%% gleam_httpc (telega_httpc's), which connects IPv6 first with the whole
%% call's timeout to connect in (where IPv6 silently goes nowhere, as on the
%% Mac, every call waited that out), and raises on any httpc error but a
%% timeout or a failed connect (socket_closed_remotely, from a kept-alive
%% connection the server dropped, among them).
%%
%% Every failure comes back as a value, timeout or {other, Description}.
%%
%% Requests go through httpc's own profile, `telegram', with IPv4 set on the
%% profile. Set per request (socket_opts), httpc sends each one on a fresh
%% connection and closes it, so every send paid for TCP and TLS again: 4 to
%% 20 s a call on 18 Nov 2026, against 0.3 s on a kept connection.

-export([fetch/5]).

-define(CONNECT_TIMEOUT, 10000).
-define(PROFILE, telegram).

-spec fetch(binary(), binary(), [{binary(), binary()}], binary(), pos_integer()) ->
          {ok, {integer(), [{binary(), binary()}], binary()}} | {error, timeout | {other, binary()}}.
fetch(Method, Url, Headers, Body, TimeoutMs) ->
    Sent = [{string(K), string(V)} || {K, V} <- Headers, string:lowercase(K) =/= <<"content-type">>],
    Request = case Method of
                  <<"get">> -> {string(Url), Sent};
                  _ -> {string(Url), Sent, content_type(Headers), Body}
              end,
    HttpOpts = [{timeout, TimeoutMs}, {connect_timeout, ?CONNECT_TIMEOUT}, {ssl, tls()}],
    try
        profile(),
        httpc:request(binary_to_existing_atom(Method), Request, HttpOpts,
                      [{body_format, binary}], ?PROFILE)
    of
        {ok, {{_Version, Status, _Phrase}, Got, Answer}} ->
            {ok, {Status, [{bin(K), bin(V)} || {K, V} <- Got], Answer}};
        {error, timeout} ->
            {error, timeout};
        {error, Reason} ->
            {error, {other, describe(Reason)}}
    catch
        %% inets not started, a malformed URL.
        Class:Reason ->
            {error, {other, describe({Class, Reason})}}
    end.

%% Started under inets on first use. The option is set every time, as cheap
%% as asking whether it is, so a profile inets restarted has it too.
profile() ->
    case inets:start(httpc, [{profile, ?PROFILE}]) of
        {ok, _} -> ok;
        {error, {already_started, _}} -> ok
    end,
    ok = httpc:set_options([{ipfamily, inet}], ?PROFILE).

content_type(Headers) ->
    case [V || {K, V} <- Headers, string:lowercase(K) =:= <<"content-type">>] of
        [V | _] -> string(V);
        [] -> "application/octet-stream"
    end.

tls() ->
    [{verify, verify_peer},
     {cacerts, public_key:cacerts_get()},
     {depth, 10},
     {customize_hostname_check, [{match_fun, public_key:pkix_verify_hostname_match_fun(https)}]}].

describe(Term) ->
    unicode:characters_to_binary(io_lib:format("~0p", [Term])).

string(B) -> unicode:characters_to_list(B).
bin(S) -> unicode:characters_to_binary(S).
