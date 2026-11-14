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
%% parse/1 turns an OBD reply into #{Header => Payload}: one entry per ECU
%% that answered (7E8 the engine, 7EA the hybrid system...), CAN frames
%% reassembled (ISO 15765-2 single, first and consecutive frames) and the
%% padding dropped. Headers on (ATH1) so replies can be told apart, 11-bit
%% (7E8) or 29-bit (18DAF110).

-export([open/1, close/1, command/2, command/3, setup/2]).
%% Pure, for tests.
-export([parse/1, clean/1, voltage/1, bdaddr/2]).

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

-spec parse(binary()) -> {ok, #{binary() => binary()}} | {error, term()}.
parse(Reply) ->
    Lines = [L || L <- binary:split(Reply, [<<"\r">>, <<"\n">>], [global]),
                  L =/= <<>>, not progress(L)],
    case [E || L <- Lines, E <- [reply_error(L)], E =/= none] of
        [Err | _] -> {error, Err};
        [] -> frames(Lines, #{})
    end.

progress(L) ->
    lists:member(string:trim(L), [<<"SEARCHING...">>, <<"BUS INIT...">>, <<"OK">>]).

reply_error(L) ->
    T = string:trim(L),
    case T of
        <<"?">> -> unknown_command;
        _ ->
            Known = [{<<"NO DATA">>, no_data}, {<<"UNABLE TO CONNECT">>, unable_to_connect},
                     {<<"CAN ERROR">>, can_error}, {<<"BUS ERROR">>, bus_error},
                     {<<"BUFFER FULL">>, buffer_full}, {<<"STOPPED">>, stopped}],
            case [E || {S, E} <- Known, binary:match(T, S) =/= nomatch] of
                [E | _] -> E;
                [] -> none
            end
    end.

%% Each line is a header and a CAN frame. An odd number of hex digits means
%% an 11-bit header (three digits), even a 29-bit one (eight).
frames([], Acc) ->
    {ok, maps:map(fun(_, {Len, Data}) -> binary:part(Data, 0, min(Len, byte_size(Data))) end,
                  maps:filter(fun(_, {Len, _}) -> is_integer(Len) end, Acc))};
frames([Line | Rest], Acc) ->
    Hex = binary:replace(string:trim(Line), <<" ">>, <<>>, [global]),
    HLen = case byte_size(Hex) rem 2 of 1 -> 3; 0 -> 8 end,
    case byte_size(Hex) > HLen andalso hex(binary:part(Hex, HLen, byte_size(Hex) - HLen)) of
        {ok, Frame} -> frames(Rest, frame(binary:part(Hex, 0, HLen), Frame, Acc));
        _ -> {error, {unparsed, Line}}
    end.

frame(H, <<0:4, Len:4, Data/binary>>, Acc) ->
    Acc#{H => {Len, Data}};
frame(H, <<1:4, Len:12, Data/binary>>, Acc) ->
    Acc#{H => {Len, Data}};
frame(H, <<2:4, _Seq:4, Data/binary>>, Acc) ->
    case Acc of
        #{H := {Len, Sofar}} -> Acc#{H => {Len, <<Sofar/binary, Data/binary>>}};
        _ -> Acc
    end;
frame(_H, _Frame, Acc) ->
    Acc.

hex(Hex) ->
    try {ok, binary:decode_hex(Hex)}
    catch error:badarg -> error
    end.
