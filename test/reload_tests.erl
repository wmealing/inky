-module(reload_tests).

%% reload:compile/2, what scripts/inky-hot.sh calls on the NUC: compile sources on
%% the node, write the beams, hot-load them. Here the compiler is already loaded,
%% so the borrowed-compiler path isn't exercised.

-include_lib("eunit/include/eunit.hrl").

compile_test_() ->
    {foreach, fun setup/0, fun cleanup/1,
     [fun new_module_is_loaded_and_written/1,
      fun changed_module_replaces_the_running_one/1,
      fun include_dir_is_used/1,
      fun one_bad_file_loads_nothing/1,
      fun warnings_are_returned_as_text/1]}.

setup() ->
    Dir = filename:join(filename:basedir(user_cache, "inky"),
                        "reload_" ++ integer_to_list(erlang:unique_integer([positive]))),
    ok = filelib:ensure_path(Dir),
    Dir.

cleanup(Dir) ->
    [begin code:purge(M), code:delete(M), code:purge(M) end
     || M <- [reload_hot_a, reload_hot_b, reload_hot_srv, reload_hot_other, reload_hot_sup]],
    file:del_dir_r(Dir).

src(Dir, Mod, Body) ->
    File = filename:join(Dir, atom_to_list(Mod) ++ ".erl"),
    ok = file:write_file(File, ["-module(", atom_to_list(Mod), ").\n-export([v/0]).\n", Body]),
    File.

opts(Dir) -> #{outdir => Dir}.

new_module_is_loaded_and_written(Dir) ->
    F = src(Dir, reload_hot_a, "v() -> 1.\n"),
    R = reload:compile([F], opts(Dir)),
    [?_assertEqual({ok, [{reload_hot_a, new, []}]}, R),
     ?_assertEqual(1, reload_hot_a:v()),
     ?_assert(filelib:is_regular(filename:join(Dir, "reload_hot_a.beam")))].

changed_module_replaces_the_running_one(Dir) ->
    F = src(Dir, reload_hot_a, "v() -> 1.\n"),
    {ok, _} = reload:compile([F], opts(Dir)),
    src(Dir, reload_hot_a, "v() -> 2.\n"),
    R = reload:compile([F], opts(Dir)),
    [?_assertMatch({ok, [{reload_hot_a, loaded, []}]}, R),
     ?_assertEqual(2, reload_hot_a:v())].

include_dir_is_used(Dir) ->
    Inc = filename:join(Dir, "include"),
    ok = filelib:ensure_path(Inc),
    ok = file:write_file(filename:join(Inc, "reload_hot.hrl"), "-define(V, 7).\n"),
    F = src(Dir, reload_hot_a, "-include(\"reload_hot.hrl\").\nv() -> ?V.\n"),
    R = reload:compile([F], (opts(Dir))#{includes => [Inc]}),
    [?_assertMatch({ok, [_]}, R),
     ?_assertEqual(7, reload_hot_a:v())].

one_bad_file_loads_nothing(Dir) ->
    Good = src(Dir, reload_hot_a, "v() -> 1.\n"),
    Bad = src(Dir, reload_hot_b, "v() -> oops(.\n"),
    R = reload:compile([Good, Bad], opts(Dir)),
    [?_assertMatch({error, {compile, [<<"reload_hot_b.erl:3: syntax error", _/binary>> | _]}}, R),
     ?_assertNot(erlang:module_loaded(reload_hot_a))].

warnings_are_returned_as_text(Dir) ->
    F = src(Dir, reload_hot_a, "v() -> X = 1, 2.\n"),
    R = reload:compile([F], opts(Dir)),
    [?_assertMatch({ok, [{reload_hot_a, new, [<<"reload_hot_a.erl:3: variable 'X' is unused">>]}]}, R)].

%% restart/1: only the reloaded module's processes start afresh.

restart_test_() ->
    {foreach, fun setup/0, fun cleanup_sup/1,
     [fun supervised_server_is_restarted_on_the_new_code/1,
      fun top_supervisor_is_left_alone/1,
      fun unsupervised_process_on_old_code_is_killed/1]}.

cleanup_sup(Dir) ->
    case whereis(reload_hot_sup) of
        undefined -> ok;
        Sup -> exit(Sup, shutdown), wait_down(Sup)
    end,
    cleanup(Dir).

wait_down(Pid) ->
    Ref = monitor(process, Pid),
    receive {'DOWN', Ref, _, _, _} -> ok after 5000 -> ok end.

server(Dir, Mod, State) ->
    File = filename:join(Dir, atom_to_list(Mod) ++ ".erl"),
    ok = file:write_file(File, io_lib:format(
        "-module(~s).~n-behaviour(gen_server).~n"
        "-export([start_link/0, init/1, handle_call/3, handle_cast/2]).~n"
        "start_link() -> gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).~n"
        "init([]) -> {ok, ~p}.~n"
        "handle_call(get, _, S) -> {reply, S, S}.~n"
        "handle_cast(_, S) -> {noreply, S}.~n", [Mod, State])),
    File.

%% Intensity 0: one restart counted as a crash would take this supervisor down.
sup(Dir) ->
    File = filename:join(Dir, "reload_hot_sup.erl"),
    ok = file:write_file(File,
        "-module(reload_hot_sup).\n-behaviour(supervisor).\n-export([start_link/0, init/1]).\n"
        "start_link() -> supervisor:start_link({local, ?MODULE}, ?MODULE, []).\n"
        "init([]) -> {ok, {#{strategy => one_for_one, intensity => 0, period => 5},\n"
        "  [#{id => srv, start => {reload_hot_srv, start_link, []}},\n"
        "   #{id => other, start => {reload_hot_other, start_link, []}}]}}.\n"),
    File.

supervised_server_is_restarted_on_the_new_code(Dir) ->
    {ok, _} = reload:compile([server(Dir, reload_hot_srv, old), server(Dir, reload_hot_other, other),
                              sup(Dir)], opts(Dir)),
    {ok, Sup} = reload_hot_sup:start_link(),
    unlink(Sup),
    Srv = whereis(reload_hot_srv),
    Other = whereis(reload_hot_other),
    {ok, _} = reload:compile([server(Dir, reload_hot_srv, new)], opts(Dir)),
    %% Before the restart the server still holds the state the old init/1 made.
    Before = gen_server:call(reload_hot_srv, get),
    R = reload:restart([reload_hot_srv]),
    [?_assertEqual(old, Before),
     ?_assertEqual([{reload_hot_srv, reload_hot_srv, restarted}], R),
     ?_assertNotEqual(Srv, whereis(reload_hot_srv)),
     ?_assertEqual(new, gen_server:call(reload_hot_srv, get)),
     ?_assertEqual(Other, whereis(reload_hot_other)),
     ?_assertEqual(Sup, whereis(reload_hot_sup))].

%% inky_sup's parent is the application master: killing it would stop inky.
top_supervisor_is_left_alone(Dir) ->
    {ok, _} = reload:compile([server(Dir, reload_hot_srv, old), server(Dir, reload_hot_other, other),
                              sup(Dir)], opts(Dir)),
    {ok, Sup} = reload_hot_sup:start_link(),
    unlink(Sup),
    {ok, _} = reload:compile([sup(Dir)], opts(Dir)),
    R = reload:restart([reload_hot_sup]),
    [?_assertEqual([{reload_hot_sup, reload_hot_sup, {failed, top_supervisor_needs_deploy}}], R),
     ?_assertEqual(Sup, whereis(reload_hot_sup))].

unsupervised_process_on_old_code_is_killed(Dir) ->
    F = src(Dir, reload_hot_a, "-export([loop/0]).\nv() -> 1.\nloop() -> receive _ -> loop() end.\n"),
    {ok, _} = reload:compile([F], opts(Dir)),
    Pid = spawn(reload_hot_a, loop, []),
    Bystander = spawn(fun() -> receive _ -> ok end end),
    {ok, _} = reload:compile([F], opts(Dir)),
    R = reload:restart([reload_hot_a]),
    [?_assertEqual([{reload_hot_a, Pid, killed}], R),
     ?_assertNot(is_process_alive(Pid)),
     ?_assert(is_process_alive(Bystander))].

%% hashes/1 and hot/2: what make hot uses over distribution. A node-side source
%% tree (src/, include/) stands in for ~/inky.

hot_test_() ->
    {foreach,
     fun() ->
         Dir = setup(),
         Root = filename:join(Dir, "tree"),
         ok = filelib:ensure_path(filename:join(Root, "src/core")),
         ok = filelib:ensure_path(filename:join(Root, "include")),
         ok = file:write_file(filename:join(Root, "include/reload_hot.hrl"), "-define(V, 1).\n"),
         ok = file:write_file(filename:join(Root, "src/core/reload_hot_a.erl"),
                              "-module(reload_hot_a).\n-export([v/0]).\n-include(\"reload_hot.hrl\").\nv() -> ?V.\n"),
         {Dir, Root}
     end,
     fun({Dir, _}) -> cleanup(Dir) end,
     [fun hashes_cover_sources_and_headers/1,
      fun sent_file_is_compiled_loaded_and_written/1,
      fun compile_error_changes_nothing/1,
      fun changed_header_recompiles_modules_not_sent/1]}.

hot_opts(Dir, Root) -> #{src => Root, outdir => Dir, restart => false}.

hashes_cover_sources_and_headers({_, Root}) ->
    H = reload:hashes(#{src => Root}),
    {ok, Bin} = file:read_file(filename:join(Root, "src/core/reload_hot_a.erl")),
    [?_assertEqual(["include/reload_hot.hrl", "src/core/reload_hot_a.erl"], lists:sort(maps:keys(H))),
     ?_assertEqual(erlang:md5(Bin), maps:get("src/core/reload_hot_a.erl", H))].

sent_file_is_compiled_loaded_and_written({Dir, Root}) ->
    New = <<"-module(reload_hot_b).\n-export([v/0]).\nv() -> b.\n">>,
    R = reload:hot([{"src/core/reload_hot_b.erl", New}], hot_opts(Dir, Root)),
    [?_assertMatch({ok, #{loaded := [{reload_hot_b, new, []}], started := [], restarted := []}}, R),
     ?_assertEqual(b, reload_hot_b:v()),
     ?_assertEqual({ok, New}, file:read_file(filename:join(Root, "src/core/reload_hot_b.erl")))].

compile_error_changes_nothing({Dir, Root}) ->
    Before = reload:hashes(#{src => Root}),
    R = reload:hot([{"src/core/reload_hot_a.erl", <<"-module(reload_hot_a).\nv( -> .\n">>}],
                   hot_opts(Dir, Root)),
    [?_assertMatch({error, {compile, [_ | _]}}, R),
     ?_assertEqual(Before, reload:hashes(#{src => Root})),
     ?_assertNot(erlang:module_loaded(reload_hot_a))].

changed_header_recompiles_modules_not_sent({Dir, Root}) ->
    R = reload:hot([{"include/reload_hot.hrl", <<"-define(V, 2).\n">>}], hot_opts(Dir, Root)),
    [?_assertMatch({ok, #{loaded := [{reload_hot_a, _, _}]}}, R),
     ?_assertEqual(2, reload_hot_a:v()),
     ?_assertEqual({ok, <<"-define(V, 2).\n">>}, file:read_file(filename:join(Root, "include/reload_hot.hrl")))].

%% fingerprint/2: in the Erlang generated from Gleam, type variable names in
%% specs and types don't count as a change; code does, and so does any change
%% elsewhere.
fingerprint_test_() ->
    Gen = fun(Var, Body) ->
                  iolist_to_binary(["-module(g).\n-type t(", Var, ") :: {t, ", Var, "}.\n",
                                    "-spec f(list(", Var, ")) -> list(", Var, ").\n",
                                    "f(", Body, ") ->\n    ", Body, ".\n"])
          end,
    G = "src/gleam/deps/x/g.erl",
    [?_assertEqual(reload:fingerprint(G, Gen("WF", "X")), reload:fingerprint(G, Gen("WD", "X"))),
     ?_assertNotEqual(reload:fingerprint(G, Gen("WF", "X")), reload:fingerprint(G, Gen("WF", "Y"))),
     ?_assertNotEqual(reload:fingerprint("src/core/g.erl", Gen("WF", "X")),
                      reload:fingerprint("src/core/g.erl", Gen("WD", "X"))),
     ?_assertEqual(erlang:md5(<<"\"unterminated">>),
                   reload:fingerprint(G, <<"\"unterminated">>))].
