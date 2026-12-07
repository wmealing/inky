-module(inky_remote_client).

%% The Erlang half of scripts/inky-remote.sh, run in its client node (hidden, no
%% listen port, connected straight to the NUC's fixed port). Everything goes over
%% the distribution connection: no ssh. Compiled by the script at start.
%%
%%   check         is the node reachable, and is it running inky? (the exit code says)
%%   hot [FILE..]  send the sources that differ from the node's copy (plus FILEs,
%%                 changed or not) and have reload:hot/2 compile, load, and start
%%                 or restart what they need. HOT_RESTART=no only loads.

-export([main/1]).

main(["check"]) -> check();
main(["hot" | Files]) -> hot(Files);
main(Args) -> fail("unknown command ~p", [Args]).

node_() -> list_to_atom(os:getenv("NODE")).

fail(Format, Args) ->
    io:format("FAIL: " ++ Format ++ "~n", Args),
    halt(1).

%% Says which step failed: the port (firewall, node down, vm.args not deployed),
%% the handshake (cookie, node name), or the app itself.
check() ->
    Node = node_(),
    Ip = os:getenv("NUC_IP"),
    Port = list_to_integer(os:getenv("PORT")),
    case gen_tcp:connect(Ip, Port, [], 5000) of
        {ok, S} -> gen_tcp:close(S), io:format("ok    port ~s:~b is open~n", [Ip, Port]);
        {error, E} -> fail("port ~s:~b: ~p (firewall, node down, or vm.args not deployed yet)", [Ip, Port, E])
    end,
    case net_adm:ping(Node) of
        pong -> io:format("ok    connected to ~s~n", [Node]);
        pang -> fail("~s refused the connection: wrong cookie, or the node is not named ~s "
                     "(see the NUC journal)", [Node, Node])
    end,
    case rpc:call(Node, inky_version, get, [], 10000) of
        V when is_binary(V) -> io:format("ok    version ~s~n", [V]);
        R1 -> fail("inky_version:get() -> ~p", [R1])
    end,
    case rpc:call(Node, erlang, whereis, [inky], 10000) of
        P when is_pid(P) -> io:format("ok    inky is running~n");
        R2 -> fail("inky is not registered: ~p", [R2])
    end,
    halt(0).

hot(Forced) ->
    Node = node_(),
    Src = os:getenv("SRC_DIR", "inky"),
    Restart = os:getenv("HOT_RESTART", "yes") =/= "no",
    Remote = case rpc:call(Node, reload, hashes, [#{src => Src}], 30000) of
                 H when is_map(H) -> H;
                 Other -> fail("reload:hashes/1 on ~s: ~p", [Node, Other])
             end,
    Local = filelib:wildcard("src/**/*.erl") ++ filelib:wildcard("include/**/*.hrl"),
    [fail("~s: no such file here", [F]) || F <- Forced, not filelib:is_regular(F)],
    Send = lists:usort([F || F <- Local, maps:get(F, Remote, none) =/= fingerprint(F)] ++ Forced),
    [io:format("gone      ~s (deleted here; still loaded until a make deploy)~n", [F])
     || F <- maps:keys(Remote), not lists:member(F, Local)],
    Send =:= [] andalso begin io:format("no source changes to load~n"), halt(0) end,
    Sources = [{F, element(2, {ok, _} = file:read_file(F))} || F <- Send],
    case rpc:call(Node, reload, hot, [Sources, #{src => Src, restart => Restart}], 300000) of
        {ok, #{loaded := Loaded, started := Started, restarted := Restarted}} ->
            [io:format("~-9s ~s~n~s", [Kind, M, [["          ", W, "\n"] || W <- Ws]])
             || {M, Kind, Ws} <- Loaded],
            [io:format("~-9s ~s (~s)~n", [started, M, K]) || {M, K, {ok, _}} <- Started],
            [io:format("~-9s ~s (~s): ~p~n", [skipped, M, K, W]) || {M, K, {skipped, W}} <- Started],
            [io:format("~-9s ~w (~s)~n", [How, P, M]) || {M, P, How} <- Restarted, is_atom(How)],
            Bad = [{M, E} || {M, _, E} <- Started, element(1, E) =:= error]
                ++ [{M, P, Why} || {M, P, {failed, Why}} <- Restarted],
            [io:format("FAILED    ~p~n", [B]) || B <- Bad],
            halt(case Bad of [] -> 0; _ -> 1 end);
        {error, {compile, Errors}} ->
            io:format("not loaded, nothing changed:~n"),
            [io:format("  ~s~n", [E]) || E <- Errors],
            halt(1);
        Other2 ->
            fail("reload:hot/2: ~p", [Other2])
    end.

%% reload:fingerprint/2, compiled from this tree by inky-remote.sh, so both
%% sides hash alike.
fingerprint(F) ->
    {ok, Bin} = file:read_file(F),
    reload:fingerprint(F, Bin).
