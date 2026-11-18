-module(tuya_ffi).

%% What tuya.gleam can't do itself: the socket, AES and HMAC from crypto,
%% one request per host at a time (global:trans) and the version each
%% device answered (persistent_term, {tuya, version, Host, Id}).
%%
%% Socket failures come back as tuya.gleam's Error: {connect, Description},
%% timed_out or {socket, Description}.

-export([connect/3, send/2, recv/3, close/1]).
-export([exclusive/2, remembered/2, remember/3]).
-export([aes_ecb/3, gcm_encrypt/4, gcm_decrypt/5, hmac/2, monotonic_ms/0, unix_seconds/0]).

connect(Host, Port, TimeoutMs) ->
    Opts = [binary, {active, false}, {packet, raw}, {nodelay, true}],
    case gen_tcp:connect(unicode:characters_to_list(Host), Port, Opts, TimeoutMs) of
        {ok, S} -> {ok, S};
        {error, Reason} -> {error, {connect, describe(Reason)}}
    end.

send(S, Data) ->
    case gen_tcp:send(S, Data) of
        ok -> {ok, nil};
        {error, Reason} -> {error, failed(Reason)}
    end.

recv(S, N, TimeoutMs) ->
    case gen_tcp:recv(S, N, TimeoutMs) of
        {ok, Data} -> {ok, Data};
        {error, Reason} -> {error, failed(Reason)}
    end.

close(S) ->
    gen_tcp:close(S),
    nil.

failed(timeout) -> timed_out;
failed(Reason) -> {socket, describe(Reason)}.

exclusive(Host, Fun) ->
    case global:trans({tuya, Host}, fun() -> {ok, Fun()} end, [node()], 10) of
        aborted -> {error, nil};
        Result -> Result
    end.

remembered(Host, Id) ->
    case persistent_term:get({tuya, version, Host, Id}, undefined) of
        undefined -> none;
        V -> {some, V}
    end.

remember(Host, Id, V) ->
    persistent_term:put({tuya, version, Host, Id}, V),
    nil.

aes_ecb(Key, Data, Encrypt) ->
    crypto:crypto_one_time(aes_128_ecb, Key, Data, Encrypt).

gcm_encrypt(Key, Iv, Plain, Aad) ->
    crypto:crypto_one_time_aead(aes_128_gcm, Key, Iv, Plain, Aad, true).

gcm_decrypt(Key, Iv, Cipher, Aad, Tag) ->
    case crypto:crypto_one_time_aead(aes_128_gcm, Key, Iv, Cipher, Aad, Tag, false) of
        error -> {error, nil};
        Plain -> {ok, Plain}
    end.

hmac(Key, Data) ->
    crypto:mac(hmac, sha256, Key, Data).

monotonic_ms() ->
    erlang:monotonic_time(millisecond).

unix_seconds() ->
    erlang:system_time(second).

describe(Term) ->
    unicode:characters_to_binary(io_lib:format("~0p", [Term])).
