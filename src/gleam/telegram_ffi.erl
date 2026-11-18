-module(telegram_ffi).

%% telegram.gleam's HTTP: one request through OTP's httpc. Used instead of
%% gleam_httpc (telega_httpc's), which connects IPv6 first with the whole
%% call's timeout to connect in (where IPv6 silently goes nowhere, as on the
%% Mac, every call waited that out), and raises on any httpc error but a
%% timeout or a failed connect (socket_closed_remotely, from a kept-alive
%% connection the server dropped, among them).
%%
%% Every failure comes back as a value, timed_out or {unanswered, Description}.
%%
%% Requests go through httpc profiles of their own, sends (telegram_sends)
%% and the long poll (telegram_polls), with IPv4 set on the profile. Set per
%% request (socket_opts), httpc sends each one on a fresh connection and
%% closes it, so every send paid for TCP and TLS again: 4 to 20 s a call on
%% 18 Nov 2026, against 0.3 s on a kept connection.

-export([fetch/6]).

-define(CONNECT_TIMEOUT, 10000).

-spec fetch(sends | polls, binary(), binary(), [{binary(), binary()}], binary(), pos_integer()) ->
          {ok, {integer(), [{binary(), binary()}], binary()}}
          | {error, timed_out | {unanswered, binary()}}.
fetch(Which, Method, Url, Headers, Body, TimeoutMs) ->
    Profile = case Which of
                  sends -> telegram_sends;
                  polls -> telegram_polls
              end,
    Sent = [{string(K), string(V)} || {K, V} <- Headers, string:lowercase(K) =/= <<"content-type">>],
    Request = case Method of
                  <<"get">> -> {string(Url), Sent};
                  _ -> {string(Url), Sent, content_type(Headers), Body}
              end,
    HttpOpts = [{timeout, TimeoutMs}, {connect_timeout, ?CONNECT_TIMEOUT}, {ssl, tls()}],
    try
        profile(Profile),
        httpc:request(binary_to_existing_atom(Method), Request, HttpOpts,
                      [{body_format, binary}], Profile)
    of
        {ok, {{_Version, Status, _Phrase}, Got, Answer}} ->
            {ok, {Status, [{bin(K), bin(V)} || {K, V} <- Got], Answer}};
        {error, timeout} ->
            {error, timed_out};
        {error, Reason} ->
            {error, {unanswered, describe(Reason)}}
    catch
        %% inets not started, a malformed URL.
        Class:Reason ->
            {error, {unanswered, describe({Class, Reason})}}
    end.

%% Started under inets on first use. The option is set every time, as cheap
%% as asking whether it is, so a profile inets restarted has it too.
profile(Profile) ->
    case inets:start(httpc, [{profile, Profile}]) of
        {ok, _} -> ok;
        {error, {already_started, _}} -> ok
    end,
    ok = httpc:set_options([{ipfamily, inet}], Profile).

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
