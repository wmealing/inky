-module(remote_dist_tests).

%% Connecting to inky over the network (scripts/inky-remote.sh): the node listens on
%% the fixed port in config/vm.args, and the client goes straight to that port
%% without asking epmd, naming the host through its own inetrc. The connect test
%% runs both ends as real nodes on this machine, the server with config/vm.args'
%% port flags (on a free port, so a local release on the real one doesn't clash) and
%% the client with the script's flags.

-include_lib("eunit/include/eunit.hrl").

vm_args() ->
    {ok, Bin} = file:read_file("config/vm.args"),
    [string:split(L, " ", all) || L <- string:split(binary_to_list(Bin), "\n", all),
                                  L =/= "", hd(L) =/= $#].

kernel(Key) ->
    [V] = [V || ["-kernel", K, V] <- vm_args(), K =:= atom_to_list(Key)],
    list_to_integer(V).

%% The Mnesia directory is named after the node, so the name must not change.
node_name_test() ->
    ?assert(lists:member(["-sname", "inky"], vm_args())).

%% A cookie line is what both deploys rewrite with the NUC's random cookie.
cookie_line_test() ->
    ?assertMatch([_], [C || ["-setcookie", C] <- vm_args()]).

fixed_port_test() ->
    Port = kernel(inet_dist_listen_min),
    ?assertEqual(Port, kernel(inet_dist_listen_max)),
    %% Inside the 1025-65535 the NUC's firewall zone allows; epmd's 4369 is not.
    ?assert(Port >= 1025 andalso Port =< 65535).

%% The script reads the port from config/vm.args with awk, one flag per line.
script_reads_the_same_port_test() ->
    Out = os:cmd("awk '$1 == \"-kernel\" && $2 == \"inet_dist_listen_min\" {print $3}' "
                 "config/vm.args"),
    ?assertEqual(integer_to_list(kernel(inet_dist_listen_min)), string:trim(Out)).

connect_test_() ->
    {timeout, 60, fun connect/0}.

connect() ->
    Port = free_port(),
    Cookie = "remotetest" ++ integer_to_list(erlang:unique_integer([positive])),
    Host = short_host(),
    {ok, Server, _} = peer:start(#{connection => standard_io,
                                   args => ["-sname", "inkytest" ++ os:getpid(), "-setcookie", Cookie,
                                            "-kernel", "inet_dist_listen_min", integer_to_list(Port),
                                            "-kernel", "inet_dist_listen_max", integer_to_list(Port)]}),
    Inetrc = filename:join(temp_dir(), "inetrc"),
    ok = file:write_file(Inetrc, io_lib:format("{host, {127,0,0,1}, [~p]}.~n{lookup, [file, native]}.~n",
                                               [Host])),
    try
        Node = peer:call(Server, erlang, node, []),
        ?assertEqual(Host, lists:last(string:split(atom_to_list(Node), "@"))),
        {ok, Client, _} = peer:start(#{connection => standard_io,
                                       args => ["-sname", "remote" ++ os:getpid(), "-hidden",
                                                "-setcookie", Cookie, "-start_epmd", "false",
                                                "-erl_epmd_port", integer_to_list(Port),
                                                "-dist_listen", "false",
                                                "-kernel", "inetrc", "\"" ++ Inetrc ++ "\""]}),
        try
            ?assertEqual(pong, peer:call(Client, net_adm, ping, [Node])),
            ?assertEqual(Node, peer:call(Client, rpc, call, [Node, erlang, node, []])),
            %% Hidden, so it never shows up among the bot's nodes.
            ?assertEqual([], peer:call(Server, erlang, nodes, [])),
            %% And the wrong cookie is turned away.
            true = peer:call(Client, erlang, disconnect_node, [Node]),
            true = peer:call(Client, erlang, set_cookie, [Node, wrong]),
            ?assertEqual(pang, peer:call(Client, net_adm, ping, [Node]))
        after
            peer:stop(Client)
        end
    after
        peer:stop(Server),
        file:delete(Inetrc)
    end.

free_port() ->
    {ok, S} = gen_tcp:listen(0, []),
    {ok, Port} = inet:port(S),
    gen_tcp:close(S),
    Port.

short_host() ->
    {ok, H} = inet:gethostname(),
    hd(string:split(H, ".")).

temp_dir() ->
    Dir = filename:join(filename:basedir(user_cache, "inky"),
                        "remote_dist_" ++ integer_to_list(erlang:unique_integer([positive]))),
    ok = filelib:ensure_path(Dir),
    Dir.
