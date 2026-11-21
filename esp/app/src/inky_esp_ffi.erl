-module(inky_esp_ffi).

%% The Erlang under esp_link and inky_esp: AtomVM's network, gen_tcp and
%% esp modules, and the `ble' NIFs (esp/avm_ble/avm_ble.c), turned into the
%% Gleam types esp_link declares. A Gleam constructor is a tagged tuple (or a
%% bare atom), so these build them directly: Advert(..) is
%% {advert, Mac, Random, Rssi, Name, Company}, Some(X) is {some, X}, Nil is
%% nil, Ok/Error are {ok, _}/{error, _}.
%%
%% Only what AtomVM has: no re, no inet:parse_address, no {packet, 4}
%% (frames are split here instead).

-export([wifi/3, ble_start/0, connect/2]).
-export([next_event/1, send_after/2, send_frame/2, split_frames/1, decode_down/1]).
-export([status/0, scan/1, scan_results/0, gatt/3, gatt_result/0, gatt_cancel/0]).
-export([uuid_bytes/1, load/2, probe/2]).

-define(MAX_FRAME, 65536).
-define(PROBE_TIMEOUT_MS, 5000).
-define(MAX_CALL_MS, 120000).
%% A call's heap, in words (256KB): enough for a job, not for the VM's last
%% free memory.
-define(CALL_HEAP_WORDS, 65536).

%%--------------------------------------------------------------------
%% Boot
%%--------------------------------------------------------------------

wifi(Ssid, Psk, Hostname) ->
    Config = [{ssid, Ssid}, {psk, Psk}, {dhcp_hostname, Hostname}],
    case network:wait_for_sta(Config, 30000) of
        {ok, {Ip, _Mask, _Gw}} -> {ok, ntoa(Ip)};
        {error, Reason} -> {error, describe(Reason)}
    end.

ble_start() ->
    case ble:start() of
        ok -> {ok, nil};
        {error, Reason} -> {error, describe(Reason)}
    end.

connect(Host, Port) ->
    case gen_tcp:connect(binary_to_list(Host), Port, [binary, {active, true}]) of
        {ok, Socket} -> {ok, Socket};
        {error, Reason} -> {error, describe(Reason)}
    end.

%%--------------------------------------------------------------------
%% The session's mailbox and the link
%%--------------------------------------------------------------------

next_event(Timeout) ->
    receive
        {tcp, _Socket, Data} -> {data, Data};
        {tcp_closed, _Socket} -> closed;
        {tcp_error, _Socket, _Reason} -> closed;
        scan_tick -> scan_tick;
        status_tick -> status_tick;
        {gatt_timeout, _} = E -> E;
        {probe_done, _, _} = E -> E;
        {ble_scan_done, Reason} -> {scan_done, Reason};
        {ble_gatt_done, Status} -> {gatt_done, Status}
    after Timeout ->
        timeout
    end.

send_after(Ms, Event) ->
    erlang:send_after(Ms, self(), Event),
    nil.

send_frame(Socket, Term) ->
    Bin = term_to_binary(Term),
    _ = gen_tcp:send(Socket, <<(byte_size(Bin)):32, Bin/binary>>),
    nil.

%% {[Frame], Rest}. A length past ?MAX_FRAME can't be ours: drop the lot.
split_frames(Buffer) ->
    split_frames(Buffer, []).

split_frames(<<Len:32, _/binary>>, Acc) when Len > ?MAX_FRAME ->
    {lists:reverse(Acc), <<>>};
split_frames(<<Len:32, Frame:Len/binary, Rest/binary>>, Acc) ->
    split_frames(Rest, [Frame | Acc]);
split_frames(Rest, Acc) ->
    {lists:reverse(Acc), Rest}.

%% A Down, checked field by field: inky is trusted, but a bad term must not
%% crash the session.
decode_down(Frame) ->
    try binary_to_term(Frame) of
        {welcome, Every, Ms} = W when is_integer(Every), Every >= 5000,
                                      is_integer(Ms), Ms >= 1000, Ms < Every ->
            {ok, W};
        {request, Ref, Req} when is_integer(Ref) ->
            case valid_req(Req) of
                true -> {ok, {request, Ref, Req}};
                false -> {error, nil}
            end;
        _ ->
            {error, nil}
    catch
        _:_ -> {error, nil}
    end.

valid_req({scan, Ms}) -> is_integer(Ms);
valid_req({gatt_read, Mac, Uuid}) -> is_binary(Mac) andalso is_binary(Uuid);
valid_req({gatt_list, Mac}) -> is_binary(Mac);
valid_req({tcp_probe, Host, Port}) -> is_binary(Host) andalso is_port_number(Port);
valid_req({http_probe, Host, Port, Path}) ->
    is_binary(Host) andalso is_port_number(Port) andalso is_binary(Path);
valid_req({load, Mod, Beam}) -> is_binary(Mod) andalso is_binary(Beam);
valid_req({call, Mod, Fun, Args, Ms}) ->
    is_binary(Mod) andalso is_binary(Fun) andalso is_binary(Args)
        andalso is_integer(Ms) andalso Ms > 0;
valid_req(_) -> false.

is_port_number(P) -> is_integer(P) andalso P > 0 andalso P < 65536.

%% {UptimeS, FreeHeap, WifiRssi}; 0 for an RSSI it can't read.
status() ->
    Rssi = case network:sta_rssi() of
               {ok, R} -> R;
               _ -> 0
           end,
    {erlang:monotonic_time(millisecond) div 1000,
     erlang:system_info(esp32_free_heap_size), Rssi}.

%%--------------------------------------------------------------------
%% The radio
%%--------------------------------------------------------------------

scan(Ms) ->
    case ble:scan(Ms, self()) of
        ok -> {ok, nil};
        {error, Reason} -> {error, describe(Reason)}
    end.

scan_results() ->
    [{advert, Mac, Type =:= random, Rssi, option(Name), option(Company)}
     || {Mac, Type, Rssi, Name, Company} <- ble:scan_results()].

gatt(Mac, Random, Op0) ->
    Op = case Op0 of
             list_chars -> list;
             {read, Uuid} -> {read, Uuid}
         end,
    try ble:gatt(self(), lower(Mac), Random, Op) of
        ok -> {ok, nil};
        {error, Reason} -> {error, describe(Reason)}
    catch
        error:badarg -> {error, <<"not a Bluetooth address: ", Mac/binary>>}
    end.

gatt_result() ->
    case ble:gatt_result() of
        {ok, Value} when is_binary(Value) -> {ok, {value, Value}};
        {ok, Chrs} -> {ok, {characteristics, [{characteristic, U, P, H} || {U, P, H} <- Chrs]}};
        {error, Reason} -> {error, describe(Reason)}
    end.

gatt_cancel() ->
    ble:gatt_cancel(),
    nil.

%% "180f", "0x180F" or "0000180f-0000-1000-8000-00805f9b34fb" -> the bytes.
uuid_bytes(Uuid) ->
    Hex = << <<C>> || <<C>> <= lower(Uuid), C =/= $- >>,
    Digits = case Hex of
                 <<"0x", H/binary>> -> H;
                 H -> H
             end,
    case byte_size(Digits) of
        N when N =:= 4; N =:= 32 ->
            try {ok, binary:decode_hex(Digits)}
            catch _:_ -> {error, nil}
            end;
        _ ->
            {error, nil}
    end.

%%--------------------------------------------------------------------
%% inky's code
%%--------------------------------------------------------------------

%% Already loaded counts as loaded: the session reconnected without a
%% restart, and inky sends its jobs again.
load(Mod, Beam) ->
    Name = binary_to_atom(Mod, utf8),
    case erlang:module_loaded(Name) of
        true ->
            {ok, {loaded, Mod, false}};
        false ->
            try code:load_binary(Name, "inky", Beam) of
                {module, Name} -> {ok, {loaded, Mod, true}};
                Other -> {error, iolist_to_binary(["couldn't load: ", describe(Other)])}
            catch
                error:Reason -> {error, iolist_to_binary(["couldn't load: ", describe(Reason)])}
            end
    end.

call(Mod, Fun, ArgsBin) ->
    case binary_to_term(ArgsBin) of
        Args when is_list(Args) ->
            M = binary_to_atom(Mod, utf8),
            F = binary_to_atom(Fun, utf8),
            try apply(M, F, Args) of
                Result -> {ok, {returned, term_to_binary(Result)}}
            catch
                Class:Reason:Stack ->
                    {error, iolist_to_binary([atom_to_binary(Class, utf8), ": ", describe(Reason),
                                              " in ", where(Stack, M, F, length(Args))])}
            end;
        _ ->
            {error, <<"the arguments aren't a list">>}
    end.

%% Where it failed: the top of the stacktrace (for undef, the function that
%% isn't there), else the function called.
where([{M, F, A, _} | _], _, _, _) -> mfa(M, F, A);
where(_, M, F, Arity) -> mfa(M, F, Arity).

mfa(M, F, A) when is_list(A) -> mfa(M, F, length(A));
mfa(M, F, A) -> [atom_to_binary(M, utf8), ":", atom_to_binary(F, utf8), "/", integer_to_list(A)].

%%--------------------------------------------------------------------
%% Probes and calls: each in its own process, answering
%% {probe_done, Ref, Result}
%%--------------------------------------------------------------------

probe(Ref, Req) ->
    Session = self(),
    spawn(fun() -> Session ! {probe_done, Ref, timed(Req)} end),
    nil.

%% The work in yet another process, so one that hangs is cut off, and one
%% that dies is reported rather than lost.
timed(Req) ->
    Self = self(),
    Ms = timeout(Req),
    {Pid, Mon} = spawn_opt(fun() -> Self ! {self(), run_probe(Req)} end,
                           [monitor, {max_heap_size, ?CALL_HEAP_WORDS}]),
    receive
        {Pid, Result} ->
            erlang:demonitor(Mon, [flush]),
            Result;
        {'DOWN', Mon, process, Pid, Reason} ->
            {error, iolist_to_binary(["it died: ", describe(Reason)])}
    after Ms ->
        exit(Pid, kill),
        {error, iolist_to_binary(["no answer in ", integer_to_list(Ms div 1000), "s"])}
    end.

timeout({call, _, _, _, Ms}) -> min(Ms, ?MAX_CALL_MS);
timeout(_) -> ?PROBE_TIMEOUT_MS.

run_probe({call, Mod, Fun, Args, _Ms}) ->
    call(Mod, Fun, Args);
run_probe({tcp_probe, Host, Port}) ->
    T0 = erlang:monotonic_time(millisecond),
    case gen_tcp:connect(binary_to_list(Host), Port, [binary, {active, false}]) of
        {ok, S} ->
            gen_tcp:close(S),
            {ok, {reached, erlang:monotonic_time(millisecond) - T0}};
        {error, Reason} ->
            {error, describe(Reason)}
    end;
run_probe({http_probe, Host, Port, Path}) ->
    T0 = erlang:monotonic_time(millisecond),
    case gen_tcp:connect(binary_to_list(Host), Port, [binary, {active, true}]) of
        {ok, S} ->
            Req = <<"GET ", Path/binary, " HTTP/1.0\r\nHost: ", Host/binary,
                    "\r\nConnection: close\r\n\r\n">>,
            ok = gen_tcp:send(S, Req),
            Result = status_line(S, <<>>, T0),
            gen_tcp:close(S),
            Result;
        {error, Reason} ->
            {error, describe(Reason)}
    end.

status_line(S, Acc, T0) ->
    receive
        {tcp, S, Data} ->
            Got = <<Acc/binary, Data/binary>>,
            case binary:split(Got, <<"\r\n">>) of
                [<<"HTTP/", _:3/binary, " ", Code:3/binary, _/binary>>, _] ->
                    {ok, {http_status, binary_to_integer(Code),
                          erlang:monotonic_time(millisecond) - T0}};
                [_, _] -> {error, <<"not HTTP">>};
                [_] when byte_size(Got) > 512 -> {error, <<"not HTTP">>};
                [_] -> status_line(S, Got, T0)
            end;
        {tcp_closed, S} -> {error, <<"closed before answering">>}
    end.

%%--------------------------------------------------------------------
%% Wording
%%--------------------------------------------------------------------

option(undefined) -> none;
option(X) -> {some, X}.

lower(B) -> << <<(lower_char(C))>> || <<C>> <= B >>.

lower_char(C) when C >= $A, C =< $Z -> C + 32;
lower_char(C) -> C.

ntoa({A, B, C, D}) ->
    iolist_to_binary(lists:join(".", [integer_to_list(X) || X <- [A, B, C, D]])).

%% NimBLE status codes (ble_hs.h): host errors, then ATT (0x100+) and
%% HCI (0x200+) errors, the ones a GATT job meets.
describe(busy) -> <<"the radio is busy">>;
describe(not_ready) -> <<"the radio isn't ready">>;
describe(5) -> <<"no such characteristic">>;
describe(7) -> <<"not connected">>;
describe(9) -> <<"cancelled">>;
describe(13) -> <<"timed out">>;
describe(16#105) -> <<"the device wants pairing (insufficient authentication)">>;
describe(16#10a) -> <<"no such characteristic">>;
describe(16#10f) -> <<"the device wants encryption">>;
describe(16#208) -> <<"the connection timed out">>;
describe(16#213) -> <<"the device disconnected">>;
describe(16#23e) -> <<"couldn't connect (out of range?)">>;
describe(N) when is_integer(N) -> iolist_to_binary(["error ", integer_to_list(N)]);
describe(A) when is_atom(A) -> atom_to_binary(A, utf8);
describe(B) when is_binary(B) -> B;
describe(T) -> iolist_to_binary(io_lib:format("~p", [T])).
