-module(elm327).

%% An ELM327 OBD-II adapter over Bluetooth Classic, straight from Erlang's
%% socket module: an RFCOMM stream socket (AF_BLUETOOTH 31, BTPROTO_RFCOMM 3)
%% connected with a native sockaddr_rc. No `rfcomm bind', no root, and the
%% cheap clones need no pairing (some want it once: PIN 1234 or 0000).
%%
%% The ELM is a line-based modem: send a command and "\r", read until its
%% ">" prompt. command/3 does that, after throwing away anything left over
%% from a command that timed out, so a late reply isn't taken for the next
%% one's. Any stream socket works, which is how the tests fake an adapter.
%%
%% Reading an OBD reply into #{Header => Payload} is elm327_reply's
%% (gleam/src/elm327_reply.gleam).

-export([open/1, close/1, command/2, command/3, setup/2]).
%% Pure, for tests.
-export([clean/1, voltage/1, bdaddr/2]).

-define(AF_BLUETOOTH, 31).
-define(BTPROTO_RFCOMM, 3).
-define(COMMAND_MS, 5000).

-type link() :: socket:socket().
-export_type([link/0]).

%% #{mac, channel (1), connect_ms (15000)}.
-spec open(map()) -> {ok, link()} | {error, term()}.
open(#{mac := Mac} = Opts) ->
    case bdaddr(Mac, maps:get(channel, Opts, 1)) of
        {ok, Addr} ->
            case socket:open(?AF_BLUETOOTH, stream, ?BTPROTO_RFCOMM) of
                {ok, S} ->
                    case socket:connect(S, #{family => ?AF_BLUETOOTH, addr => Addr},
                                        maps:get(connect_ms, Opts, 15000)) of
                        ok -> {ok, S};
                        {error, Why} -> socket:close(S), {error, connect_error(Why)}
                    end;
                {error, _} ->
                    {error, no_bluetooth}
            end;
        {error, _} = Err ->
            Err
    end.

connect_error(econnrefused) -> refused;
connect_error(Why) when Why =:= timeout; Why =:= ehostdown; Why =:= ehostunreach;
                        Why =:= enetdown; Why =:= etimedout -> unreachable;
connect_error(Why) -> {connect, Why}.

-spec close(link()) -> ok.
close(S) ->
    _ = socket:close(S),
    ok.

-spec command(link(), binary()) -> {ok, binary()} | {error, term()}.
command(S, Cmd) ->
    command(S, Cmd, ?COMMAND_MS).

-spec command(link(), binary(), timeout()) -> {ok, binary()} | {error, term()}.
command(S, Cmd, Timeout) ->
    drain(S),
    case socket:send(S, <<Cmd/binary, "\r">>) of
        ok -> prompt(S, <<>>, erlang:monotonic_time(millisecond) + Timeout);
        {error, Why} -> {error, Why}
    end.

drain(S) ->
    case socket:recv(S, 0, 0) of
        {ok, _} -> drain(S);
        _ -> ok
    end.

prompt(S, Acc, Deadline) ->
    case binary:match(Acc, <<">">>) of
        nomatch ->
            Left = max(0, Deadline - erlang:monotonic_time(millisecond)),
            case socket:recv(S, 0, Left) of
                {ok, Data} -> prompt(S, <<Acc/binary, Data/binary>>, Deadline);
                {error, timeout} -> {error, timeout};
                {error, Why} -> {error, Why}
            end;
        _ ->
            {ok, clean(Acc)}
    end.

%% Reset and set up for reading: echo, linefeeds off; spaces and headers on;
%% the protocol ("6": ISO 15765-4 CAN, 11-bit, 500 kbit/s, what a RAV4
%% speaks; "0" searches).
-spec setup(link(), binary()) -> ok | {error, term()}.
setup(S, Protocol) ->
    Steps = [{<<"ATZ">>, 5000}, {<<"ATE0">>, ?COMMAND_MS}, {<<"ATL0">>, ?COMMAND_MS},
             {<<"ATS1">>, ?COMMAND_MS}, {<<"ATH1">>, ?COMMAND_MS},
             {<<"ATSP", Protocol/binary>>, ?COMMAND_MS}],
    lists:foldl(fun({Cmd, T}, ok) ->
                        case command(S, Cmd, T) of
                            {ok, _} -> ok;
                            {error, Why} -> {error, {Cmd, Why}}
                        end;
                   (_, Err) -> Err
                end, ok, Steps).

%%--------------------------------------------------------------------
%% Pure
%%--------------------------------------------------------------------

%% The address half of a sockaddr_rc: the MAC's bytes reversed, the channel,
%% and a byte of padding.
-spec bdaddr(binary() | string(), 1..30) -> {ok, binary()} | {error, bad_mac}.
bdaddr(Mac, Channel) ->
    case re:run(Mac, "^([0-9a-fA-F]{2}):([0-9a-fA-F]{2}):([0-9a-fA-F]{2}):"
                     "([0-9a-fA-F]{2}):([0-9a-fA-F]{2}):([0-9a-fA-F]{2})$",
                [{capture, all_but_first, binary}]) of
        {match, Octets} ->
            Bytes = << <<(binary_to_integer(O, 16))>> || O <- lists:reverse(Octets) >>,
            {ok, <<Bytes/binary, Channel, 0>>};
        nomatch ->
            {error, bad_mac}
    end.

%% A reply without its prompt, blank lines and spare whitespace; lines
%% joined by "\r".
-spec clean(binary()) -> binary().
clean(Reply) ->
    Lines = binary:split(binary:replace(Reply, <<">">>, <<>>, [global]),
                         [<<"\r">>, <<"\n">>], [global]),
    iolist_to_binary(lists:join(<<"\r">>, [L || L0 <- Lines, L <- [string:trim(L0)], L =/= <<>>])).

-spec voltage(binary()) -> {ok, float()} | {error, term()}.
voltage(Reply) ->
    case re:run(Reply, "([0-9]+(?:\\.[0-9]+)?)\\s*V", [{capture, all_but_first, list}]) of
        {match, [N]} ->
            {ok, case string:to_float(N) of
                     {F, []} -> F;
                     _ -> float(list_to_integer(N))
                 end};
        nomatch ->
            {error, {unparsed, Reply}}
    end.
