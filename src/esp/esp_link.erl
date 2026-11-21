-module(esp_link).

%% The ESP32 nodes (esp/ in this repo: Gleam on AtomVM): Bluetooth ears in
%% rooms the NUC can't hear, and a place to run probes from.
%%
%% Each node connects here over TCP (`port', default 4380: Fedora's zone
%% allows 1025-65535). Frames are {packet, 4} Erlang terms, decoded with
%% [safe]; the shapes are esp_link.gleam's types on the ESP (a Gleam Option
%% is {some, X} | none):
%%
%%   ESP -> inky   {hello, Token, Name, Version}        first, within 10s
%%                 {sighting, [{advert, Mac, Random, Rssi, Name, Company}]}
%%                 {reply, Ref, {ok, Answer} | {error, Why}}
%%                 {status, UptimeS, FreeHeap, WifiRssi}  each minute
%%   inky -> ESP   {welcome, ScanEveryMs, ScanMs}       once the token checks
%%                 {request, Ref, Req}
%%
%% Req and Answer are esp_command.gleam's (a scan, a GATT read or listing, a
%% TCP or HTTP probe, loading a module, calling a function). request/3 sends
%% one and waits for its reply.
%%
%% When a node connects it is sent every ESP job (esp_job: modules in
%% src/esp/jobs/) for /esp call to run. A call's result comes back as
%% term_to_binary inside the reply, decoded by esp_command without [safe]:
%% a job may well return atoms inky has never seen, and the node is trusted
%% (it holds the token). Nothing else from a node is decoded that way.
%%
%% A sighting goes to the tracker as track_bt's do, under source
%% {bt, {esp, Name}} (so discovery treats it as bt): {bt, up} for each address
%% configured as a {bt, _} identifier, or, with bt discovery on, each stable
%% one heard at discover_rssi or louder. A node with a room in `rooms' also
%% reports {room, Room, Metres} for those heard at room_rssi or louder, from
%% a rough path-loss estimate. The ESP can't resolve rotating addresses (only
%% a paired host can), so phones are tracked by the NUC's paired scan, not
%% here.
%%
%% Settings, under track: {esp, [{token, <<"at least 16 bytes">>},
%%   {port, 4380}, {scan_every_ms, 30000}, {scan_ms, 8000},
%%   {rooms, #{<<"inky-esp">> => <<"lounge">>}}, {room_rssi, -75}]}.
%% Without a token the source doesn't start.

-behaviour(gen_server).
-behaviour(track_source).

-export([name/0, enabled/0, start_link/0, stats/0]).
-export([nodes/0, request/3, ask/3, last_sighting/1]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2]).
%% Pure, for tests.
-export([check_advert/1, check_answer/1, distance/1]).

-define(DEFAULT_PORT, 4380).
-define(HELLO_TIMEOUT_MS, 10000).
-define(MAX_FRAME, 65536).
-define(MAX_NAME, 32).

-record(node, {name, pid, ip, version, since,
               status,            %% {At, UptimeS, FreeHeap, WifiRssi} | undefined
               sighting}).        %% {At, [Advert]} | undefined

-record(state, {listen,
                nodes = #{},       %% Name => #node{}
                pending = #{},     %% Ref => {From, TimerRef}
                next_ref = 1,
                rejected = 0}).

name() -> <<"esp">>.

enabled() ->
    case proplists:get_value(token, cfg()) of
        T when is_binary(T), byte_size(T) >= 16 -> true;
        _ -> false
    end.

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

stats() ->
    try gen_server:call(?MODULE, stats, 5000)
    catch exit:_ -> #{error => not_running}
    end.

%% Each connected node: #{name, ip, version, since, status, heard, heard_at}.
-spec nodes() -> [map()].
nodes() ->
    try gen_server:call(?MODULE, nodes, 5000)
    catch exit:_ -> []
    end.

%% {ok, At, [Advert]} from a node's last scan (any node for `any').
last_sighting(Node) ->
    try gen_server:call(?MODULE, {last_sighting, Node}, 5000)
    catch exit:_ -> {error, not_running}
    end.

%% Send Req to Node (a name, or `any' for the first connected) and wait up to
%% TimeoutMs for the answer.
%% An error is always a sentence, as the ESP's are.
-spec request(binary() | any, tuple(), pos_integer()) -> {ok, term()} | {error, binary()}.
request(Node, Req, TimeoutMs) ->
    try gen_server:call(?MODULE, {request, Node, Req, TimeoutMs}, TimeoutMs + 5000) of
        {error, not_connected} -> {error, <<"no ESP is connected">>};
        {error, timeout} -> {error, <<"the ESP didn't answer in time">>};
        Result -> Result
    catch exit:_ -> {error, <<"the ESP link isn't running">>}
    end.

%% For esp_command: run request/3 in its own process, so inky's process
%% never waits on the radio, and send Format(Result) -> {Pre, Text} to the
%% chat in Ctx.
ask(#{chat := Chat}, {Req, TimeoutMs}, Format) ->
    spawn(fun() ->
                  {Pre, Text} = Format(request(any, Req, TimeoutMs)),
                  case Pre of
                      true -> inky_telegram:send_pre(Chat, Text);
                      false -> inky_telegram:send(Chat, Text)
                  end
          end),
    nil.

%%--------------------------------------------------------------------

init([]) ->
    Port = proplists:get_value(port, cfg(), ?DEFAULT_PORT),
    case gen_tcp:listen(Port, [binary, {packet, 4}, {packet_size, ?MAX_FRAME},
                               {active, false}, {reuseaddr, true}]) of
        {ok, L} ->
            Self = self(),
            spawn_link(fun() -> accept(Self, L) end),
            {ok, #state{listen = L}};
        {error, Reason} ->
            {stop, {listen, Port, Reason}}
    end.

handle_call(stats, _From, S) ->
    {reply, #{nodes => maps:keys(S#state.nodes), pending => map_size(S#state.pending),
              rejected => S#state.rejected}, S};
handle_call(nodes, _From, S) ->
    {reply, [node_map(N) || N <- maps:values(S#state.nodes)], S};
handle_call({last_sighting, Name}, _From, S) ->
    Reply = case pick(Name, S) of
                {ok, #node{sighting = {At, Adverts}}} -> {ok, At, Adverts};
                {ok, _} -> {error, no_scan_yet};
                error -> {error, not_connected}
            end,
    {reply, Reply, S};
handle_call({request, Name, Req, TimeoutMs}, From, S) ->
    case pick(Name, S) of
        {ok, #node{pid = Pid}} ->
            Ref = S#state.next_ref,
            Pid ! {send, {request, Ref, Req}},
            T = erlang:send_after(TimeoutMs, self(), {request_timeout, Ref}),
            {noreply, S#state{next_ref = Ref + 1,
                              pending = (S#state.pending)#{Ref => {From, T}}}};
        error ->
            {reply, {error, not_connected}, S}
    end;
%% From a connection whose token checked.
handle_call({hello, Name, Version, Ip}, {Pid, _}, S) ->
    case maps:find(Name, S#state.nodes) of
        {ok, #node{pid = Old}} when Old =/= Pid -> exit(Old, replaced);
        _ -> ok
    end,
    erlang:monitor(process, Pid),
    io:format("ESP_LINK: ~s (~s) connected from ~s~n", [Name, Version, Ip]),
    spawn(fun() -> send_jobs(Name) end),
    N = #node{name = Name, pid = Pid, ip = Ip, version = Version,
              since = erlang:system_time(second)},
    {reply, ok, S#state{nodes = (S#state.nodes)#{Name => N}}};
handle_call(_Req, _From, S) ->
    {reply, {error, unknown_request}, S}.

handle_cast({reply, Ref, Result}, S) ->
    {noreply, answer(Ref, Result, S)};
handle_cast({sighting, Name, Adverts}, S) ->
    {noreply, update(Name, fun(N) -> N#node{sighting = {erlang:system_time(second), Adverts}} end, S)};
handle_cast({status, Name, Up, Heap, Rssi}, S) ->
    {noreply, update(Name, fun(N) -> N#node{status = {erlang:system_time(second), Up, Heap, Rssi}} end, S)};
handle_cast(rejected, S) ->
    {noreply, S#state{rejected = S#state.rejected + 1}};
handle_cast(_Msg, S) ->
    {noreply, S}.

handle_info({request_timeout, Ref}, S) ->
    {noreply, answer(Ref, {error, timeout}, S)};
handle_info({'DOWN', _, process, Pid, _}, S) ->
    Nodes = maps:filter(fun(_, #node{pid = P}) -> P =/= Pid end, S#state.nodes),
    [io:format("ESP_LINK: ~s disconnected~n", [N]) || N <- maps:keys(S#state.nodes),
                                                       not maps:is_key(N, Nodes)],
    {noreply, S#state{nodes = Nodes}};
handle_info(_Info, S) ->
    {noreply, S}.

terminate(_Reason, S) ->
    try gen_tcp:close(S#state.listen) catch error:badarg -> ok end,
    ok.

answer(Ref, Result, S) ->
    case maps:take(Ref, S#state.pending) of
        {{From, T}, Pending} ->
            erlang:cancel_timer(T),
            gen_server:reply(From, Result),
            S#state{pending = Pending};
        error ->
            S
    end.

update(Name, Fun, S) ->
    case maps:find(Name, S#state.nodes) of
        {ok, N} -> S#state{nodes = (S#state.nodes)#{Name => Fun(N)}};
        error -> S
    end.

pick(any, S) ->
    case lists:sort(maps:keys(S#state.nodes)) of
        [First | _] -> {ok, maps:get(First, S#state.nodes)};
        [] -> error
    end;
pick(Name, S) ->
    maps:find(Name, S#state.nodes).

node_map(#node{sighting = Sighting, status = Status} = N) ->
    {HeardAt, Heard} = case Sighting of
                           {At, Adverts} -> {At, length(Adverts)};
                           undefined -> {undefined, undefined}
                       end,
    #{name => N#node.name, ip => N#node.ip, version => N#node.version,
      since => N#node.since, room => room(N#node.name), heard => Heard, heard_at => HeardAt,
      status => case Status of
                    {SAt, Up, Heap, Rssi} -> #{at => SAt, uptime_s => Up, free_heap => Heap,
                                              wifi_rssi => Rssi};
                    undefined -> undefined
                end}.

%%--------------------------------------------------------------------
%% Connections: an acceptor, and a process per node
%%--------------------------------------------------------------------

accept(Server, L) ->
    case gen_tcp:accept(L) of
        {ok, Sock} ->
            Pid = spawn(fun() -> receive go -> connection(Server, Sock) end end),
            ok = gen_tcp:controlling_process(Sock, Pid),
            Pid ! go,
            accept(Server, L);
        {error, closed} ->
            ok;
        {error, Reason} ->
            io:format("ESP_LINK: accept failed: ~p~n", [Reason]),
            timer:sleep(1000),
            accept(Server, L)
    end.

connection(Server, Sock) ->
    Ip = case inet:peername(Sock) of
             {ok, {Addr, _}} -> list_to_binary(inet:ntoa(Addr));
             _ -> <<"?">>
         end,
    Token = proplists:get_value(token, cfg()),
    case gen_tcp:recv(Sock, 0, ?HELLO_TIMEOUT_MS) of
        {ok, Bin} ->
            case decode(Bin) of
                {hello, Token, Name, Version} when is_binary(Name), byte_size(Name) > 0,
                                                   byte_size(Name) =< ?MAX_NAME,
                                                   is_binary(Version) ->
                    ok = gen_server:call(Server, {hello, Name, Version, Ip}),
                    send(Sock, {welcome, proplists:get_value(scan_every_ms, cfg(), 30000),
                                proplists:get_value(scan_ms, cfg(), 8000)}),
                    ok = inet:setopts(Sock, [{active, once}]),
                    serve(Server, Sock, Name);
                _ ->
                    io:format("ESP_LINK: refused ~s: bad hello~n", [Ip]),
                    gen_server:cast(Server, rejected),
                    gen_tcp:close(Sock)
            end;
        {error, _} ->
            gen_tcp:close(Sock)
    end.

serve(Server, Sock, Name) ->
    receive
        {tcp, Sock, Bin} ->
            from_node(Server, Name, decode(Bin)),
            ok = inet:setopts(Sock, [{active, once}]),
            serve(Server, Sock, Name);
        {send, Term} ->
            send(Sock, Term),
            serve(Server, Sock, Name);
        {tcp_closed, Sock} ->
            ok;
        {tcp_error, Sock, _} ->
            gen_tcp:close(Sock)
    end.

from_node(Server, Name, {sighting, Adverts0}) when is_list(Adverts0) ->
    Adverts = [A || A0 <- Adverts0, {ok, A} <- [check_advert(A0)]],
    gen_server:cast(Server, {sighting, Name, Adverts}),
    observe(Name, Adverts);
from_node(Server, _Name, {reply, Ref, Result}) when is_integer(Ref) ->
    gen_server:cast(Server, {reply, Ref, check_answer(Result)});
from_node(Server, Name, {status, Up, Heap, Rssi})
  when is_integer(Up), is_integer(Heap), is_integer(Rssi) ->
    gen_server:cast(Server, {status, Name, Up, Heap, Rssi});
from_node(_Server, Name, Other) ->
    io:format("ESP_LINK: ~s sent ~P~n", [Name, Other, 8]).

decode(Bin) ->
    try binary_to_term(Bin, [safe])
    catch error:badarg -> bad_term
    end.

send(Sock, Term) ->
    gen_tcp:send(Sock, term_to_binary(Term)).

%%--------------------------------------------------------------------
%% Checking what a node sends (pure)
%%--------------------------------------------------------------------

check_advert({advert, Mac, Random, Rssi, Name, Company} = A)
  when is_binary(Mac), byte_size(Mac) =:= 17, is_boolean(Random), is_integer(Rssi) ->
    Ok = re:run(Mac, "^([0-9a-f]{2}:){5}[0-9a-f]{2}$") =/= nomatch
        andalso option(Name, fun is_binary/1) andalso option(Company, fun is_integer/1),
    case Ok of
        true -> {ok, A};
        false -> error
    end;
check_advert(_) ->
    error.

option(none, _) -> true;
option({some, X}, Is) -> Is(X);
option(_, _) -> false.

%% A reply's result, as esp_command.gleam's Result(Answer, String); anything
%% else becomes an error rather than reach the Gleam side.
check_answer({ok, {heard, Adverts}}) when is_list(Adverts) ->
    {ok, {heard, [A || A0 <- Adverts, {ok, A} <- [check_advert(A0)]]}};
check_answer({ok, {value, B}} = R) when is_binary(B) -> R;
check_answer({ok, {characteristics, Cs}}) when is_list(Cs) ->
    {ok, {characteristics, [C || {characteristic, U, P, H} = C <- Cs,
                                 is_binary(U), is_integer(P), is_integer(H)]}};
check_answer({ok, {reached, Ms}} = R) when is_integer(Ms) -> R;
check_answer({ok, {http_status, St, Ms}} = R) when is_integer(St), is_integer(Ms) -> R;
check_answer({ok, {loaded, M, Fresh}} = R) when is_binary(M), is_boolean(Fresh) -> R;
check_answer({ok, {returned, B}} = R) when is_binary(B) -> R;
check_answer({error, Why} = R) when is_binary(Why) -> R;
check_answer({error, timeout}) -> {error, <<"no answer in time">>};
check_answer(_) -> {error, <<"a reply I couldn't read">>}.

%%--------------------------------------------------------------------
%% Jobs
%%--------------------------------------------------------------------

%% Once the node's hello is through (this runs after the call returns).
send_jobs(Name) ->
    Results = [{Mod, load(Name, Mod)} || Mod <- esp_job:jobs()],
    [io:format("ESP_LINK: ~s: couldn't load ~s: ~s~n", [Name, Mod, Why])
     || {Mod, {error, Why}} <- Results],
    ok.

load(Name, Mod) ->
    case esp_job:beam(Mod) of
        {ok, Beam} -> request(Name, {load, atom_to_binary(Mod), Beam}, 15000);
        {error, _} = E -> E
    end.

%%--------------------------------------------------------------------
%% The tracker
%%--------------------------------------------------------------------

observe(Node, Adverts) ->
    Now = erlang:system_time(second),
    Configured = track_bt:configured(),
    Discover = lists:member(bt, maps:get(sources, track:discovery())),
    MinRssi = proplists:get_value(discover_rssi, bt_cfg(), -80),
    Room = room(Node),
    RoomRssi = proplists:get_value(room_rssi, cfg(), -75),
    Meta = #{source => {bt, {esp, Node}}, observed_at => Now},
    [begin
         Ident = {bt, Mac},
         M = Meta#{hint => hint(Name)},
         track_engine:observe(Ident, {bt, up}, M),
         Room =/= undefined andalso Rssi >= RoomRssi
             andalso track_engine:observe(Ident, {room, Room, distance(Rssi)}, M)
     end
     || {advert, Mac, Random, Rssi, Name, _} <- Adverts,
        lists:member({bt, Mac}, Configured)
            orelse (Discover andalso Rssi >= MinRssi
                    andalso track_bt:stable(Mac, address_type(Random)))],
    ok.

address_type(true) -> random;
address_type(false) -> public.

hint({some, Name}) -> #{bt_name => Name};
hint(none) -> #{}.

%% Metres from RSSI, log-distance path loss: -59 dBm at 1m, exponent 2.5.
%% Walls make it a guess; track_infer only compares rooms by it.
distance(Rssi) ->
    round(math:pow(10, (-59 - Rssi) / 25) * 10) / 10.

room(Node) ->
    case proplists:get_value(rooms, cfg(), #{}) of
        Rooms when is_map(Rooms) -> maps:get(Node, Rooms, undefined);
        _ -> undefined
    end.

cfg() ->
    case track:cfg(esp, []) of
        L when is_list(L) -> L;
        _ -> []
    end.

bt_cfg() ->
    case track:cfg(bt, []) of
        L when is_list(L) -> L;
        _ -> []
    end.
