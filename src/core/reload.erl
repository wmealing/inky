%%%-------------------------------------------------------------------
%%% @doc
%%% "/reload", with behaviour depending on where inky is running:
%%%
%%%   * Under `rebar3 shell` (rebar3 on PATH): recompile via `rebar3
%%%     compile` and hot-load every resulting beam. The dev loop.
%%%
%%%   * `hashes/1` and `hot/2`, called over Erlang distribution by
%%%     scripts/inky-remote.sh (make hot): which sources differ from this
%%%     node's copy, then take the changed ones as binaries, compile them here
%%%     and hot-load them. The fast test loop on the NUC, with no ssh and no
%%%     deploy's rebuild and restart. Built from `compile/2` (compile and
%%%     load), `start_new/1` (new sensors and track sources) and `restart/1`
%%%     (the reloaded modules' processes, and only those).
%%%
%%%   * As a packaged relx release (no rebar3, e.g. on the NUC): there is
%%%     nothing to compile, and beams only ever change via `make deploy`,
%%%     which restarts the service. So instead re-read sys.config and push
%%%     it back into the application environment, which is how live-tunable
%%%     settings (e.g. host_sensor thresholds, read fresh each poll) are
%%%     retuned without a restart. Settings a process reads once at init
%%%     (e.g. the SmartThings token, held by smartthings_auth) still need a
%%%     restart to take effect.
%%% @end
%%%-------------------------------------------------------------------
-module(reload).

-export([run/0, hashes/1, hot/2, compile/2, restart/1, start_new/1]).

-define(EXIT_MARKER, "INKY_RELOAD_EXIT:").

-spec run() -> {ok, binary()} | {error, binary()}.
run() ->
    case os:find_executable("rebar3") of
        false -> reload_release();
        _Rebar -> reload_dev()
    end.

%%--------------------------------------------------------------------
%% Release: re-read sys.config into the application environment.

reload_release() ->
    case read_config() of
        {ok, Config} ->
            Apps = apply_config(Config),
            Msg = io_lib:format(
                "Re-read configuration for ~p app(s): ~p.~n"
                "(No recompile -- this is a packaged release; code changes "
                "come from a deploy. Settings read only at startup need a "
                "restart.)",
                [length(Apps), Apps]),
            {ok, iolist_to_binary(Msg)};
        {error, Reason} ->
            {error, iolist_to_binary(
                      io_lib:format("Couldn't re-read configuration: ~p", [Reason]))}
    end.

read_config() ->
    case config_path() of
        {ok, Path} ->
            case file:consult(Path) of
                {ok, [Config]} when is_list(Config) -> {ok, Config};
                {ok, _} -> {error, unexpected_config_shape};
                {error, Reason} -> {error, Reason}
            end;
        error ->
            {error, config_path_unknown}
    end.

%% The VM was booted with `-config <path>`; init records it, sometimes
%% without the .config suffix the loader adds.
config_path() ->
    case init:get_argument(config) of
        {ok, [[Path | _] | _]} ->
            case filelib:is_regular(Path) of
                true -> {ok, Path};
                false ->
                    WithExt = Path ++ ".config",
                    case filelib:is_regular(WithExt) of
                        true -> {ok, WithExt};
                        false -> error
                    end
            end;
        _ ->
            error
    end.

apply_config(Config) ->
    [begin
         [application:set_env(App, Key, Val) || {Key, Val} <- Pairs],
         App
     end || {App, Pairs} <- Config, is_list(Pairs)].

%%--------------------------------------------------------------------
%% Dev: recompile and hot-load.

reload_dev() ->
    Output = os:cmd("rebar3 compile 2>&1; echo " ?EXIT_MARKER "$?"),
    case split_exit(Output) of
        {0, Log} ->
            {Reloaded, Failed} = reload_modules(),
            Msg = io_lib:format(
                "Recompiled OK.~nReloaded ~p module(s): ~p~s",
                [length(Reloaded), Reloaded, failed_suffix(Failed)]),
            io:format("RELOAD: ~s~n", [Log]),
            {ok, iolist_to_binary(Msg)};
        {_, Log} ->
            {error, iolist_to_binary(["Compile failed:\n", Log])}
    end.

failed_suffix([]) -> <<"">>;
failed_suffix(Failed) -> io_lib:format("~nFailed to reload: ~p", [Failed]).

%% `rebar3 compile` gives no exit code back through os:cmd/1 directly, so
%% we append a marker with $? and split on it.
split_exit(Output) ->
    case string:split(Output, ?EXIT_MARKER, trailing) of
        [Log, ExitStr] ->
            case string:to_integer(string:trim(ExitStr)) of
                {Code, _} when is_integer(Code) -> {Code, Log};
                _ -> {1, Output}
            end;
        _ -> {1, Output}
    end.

%% code:load_file/1 on a module that's already current is a cheap no-op,
%% so it's safe to sweep every module in the app rather than track which
%% ones actually changed on disk.
reload_modules() ->
    Modules = inky_plugins:modules(),
    lists:foldr(fun(M, {Ok, Fail}) ->
        code:purge(M),
        case code:load_file(M) of
            {module, M} -> {[M | Ok], Fail};
            {error, Reason} -> {Ok, [{M, Reason} | Fail]}
        end
    end, {[], []}, Modules).

%%--------------------------------------------------------------------
%% Hot: compile sources on this node and load them.
%%
%% The release has no compiler app, so one is borrowed from an OTP install on the
%% same machine (`compiler`, or found: see find_compiler/0). It must be that
%% install's own runtime version: the check is that its root holds erts-<this
%% VM's version>. In embedded mode nothing is loaded on demand, so all of the
%% compiler's modules are loaded up front.
%%
%% Everything is compiled before anything is loaded, so one bad file loads
%% nothing. Each beam is also written next to the running one (or into inky's
%% ebin when the module is new), so a restart keeps it until the next deploy
%% replaces them all. A new module isn't in the boot script or inky.app, so
%% inky_plugins finds modules by inky's ebin instead, and loads them at start.
%%
%% Opts: includes (dirs for -include, in order), compiler (the compiler app's
%% dir), outdir (where to write beams instead of beside the old ones).

-spec compile([file:filename()], map()) ->
          {ok, [{module(), loaded | new, [binary()]}]} | {error, term()}.
compile(Files, Opts) ->
    case ensure_compiler(maps:get(compiler, Opts, undefined)) of
        ok ->
            CompileOpts = [binary, return, debug_info, warn_deprecated_catch
                           | [{i, I} || I <- maps:get(includes, Opts, [])]],
            Results = [compile:file(F, CompileOpts) || F <- Files],
            case [E || {error, Errs, _} <- Results, E <- messages(Errs)] of
                [] ->
                    {ok, [load(M, Bin, messages(Warns), Opts) || {ok, M, Bin, Warns} <- Results]};
                Errors ->
                    {error, {compile, Errors}}
            end;
        Error ->
            Error
    end.

load(Mod, Bin, Warnings, Opts) ->
    Old = code:which(Mod),
    Kind = case is_list(Old) of true -> loaded; false -> new end,
    Dir = case {maps:get(outdir, Opts, undefined), Kind} of
              {undefined, loaded} -> filename:dirname(Old);
              {undefined, new} -> filename:join(code:lib_dir(inky), "ebin");
              {Out, _} -> Out
          end,
    File = filename:join(Dir, atom_to_list(Mod) ++ ".beam"),
    ok = file:write_file(File, Bin),
    code:purge(Mod),
    {module, Mod} = code:load_binary(Mod, File, Bin),
    {Mod, Kind, Warnings}.

%% compile's {File, [{Location, Module, Descriptor}]} as "file:line: text".
messages(PerFile) ->
    [iolist_to_binary(io_lib:format("~s:~s: ~s", [filename:basename(F), location(L), M:format_error(D)]))
     || {F, Ms} <- PerFile, {L, M, D} <- Ms].

location({Line, _Col}) -> integer_to_list(Line);
location(Line) when is_integer(Line) -> integer_to_list(Line);
location(_) -> "-".

ensure_compiler(Dir) ->
    case {code:which(compile), Dir} of
        {Path, _} when is_list(Path) -> ok;
        {non_existing, undefined} ->
            case find_compiler() of
                {ok, Found} -> ensure_compiler(Found);
                error -> {error, no_compiler}
            end;
        {non_existing, _} ->
            Erts = "erts-" ++ erlang:system_info(version),
            Root = filename:dirname(filename:dirname(Dir)),
            case filelib:is_dir(filename:join(Root, Erts)) of
                false -> {error, {compiler_not_for, Erts, Dir}};
                true ->
                    Ebin = filename:join(Dir, "ebin"),
                    true = code:add_pathz(Ebin),
                    [{module, _} = code:load_abs(filename:rootname(B))
                     || B <- filelib:wildcard(filename:join(Ebin, "*.beam"))],
                    ok
            end
    end.

%% An OTP install on this machine whose runtime is this VM's: asdf's (how the
%% NUC builds the release), or a system one.
find_compiler() ->
    Erts = "erts-" ++ erlang:system_info(version),
    Roots = filelib:wildcard(filename:join(home(), ".asdf/installs/erlang/*"))
        ++ ["/usr/lib64/erlang", "/usr/lib/erlang", "/usr/local/lib/erlang"],
    case [C || R <- Roots, filelib:is_dir(filename:join(R, Erts)),
               C <- lists:reverse(lists:sort(filelib:wildcard(filename:join(R, "lib/compiler-*"))))] of
        [C | _] -> {ok, C};
        [] -> error
    end.

home() ->
    case os:getenv("HOME") of
        false -> "/";
        H -> H
    end.

%%--------------------------------------------------------------------
%% Hot, over distribution: the client compares hashes/1 with its own tree and
%% sends hot/2 the files that differ, as {RelPath, Binary}.
%%
%% The node's copy of the source is `src` (default "inky", relative to $HOME:
%% the tree make deploy builds from, and the todo runner reads). The files are
%% staged first and compiled from there, with the staged include/ ahead of the
%% node's, and written into the tree only once everything compiled. So a failed
%% run changes nothing, and the next one still sees the same differences. A
%% changed .hrl recompiles every module.
%%
%% Opts: src, restart (default true: start_new/1 and restart/1 after loading),
%% compiler. Returns what was loaded, started and restarted.

-spec hashes(map()) -> #{string() => binary()}.
hashes(Opts) ->
    Root = src_root(Opts),
    maps:from_list([{F, erlang:md5(Bin)}
                    || F <- source_files(Root), {ok, Bin} <- [file:read_file(filename:join(Root, F))]]).

source_files(Root) ->
    filelib:wildcard("src/**/*.erl", Root) ++ filelib:wildcard("include/**/*.hrl", Root).

src_root(Opts) ->
    filename:absname(maps:get(src, Opts, "inky"), home()).

-spec hot([{string(), binary()}], map()) -> {ok, map()} | {error, term()}.
hot(Sources, Opts) ->
    Root = src_root(Opts),
    Stage = filename:join(filename:basedir(user_cache, "inky"),
                          "hot-" ++ integer_to_list(erlang:unique_integer([positive]))),
    try
        [begin
             ok = filelib:ensure_dir(filename:join(Stage, F)),
             ok = file:write_file(filename:join(Stage, F), Bin)
         end || {F, Bin} <- Sources],
        Staged = [F || {F, _} <- Sources, filename:extension(F) =:= ".erl"],
        Others = case [F || {F, _} <- Sources, filename:extension(F) =:= ".hrl"] of
                     [] -> [];
                     _ -> [filename:join(Root, F) || F <- filelib:wildcard("src/**/*.erl", Root),
                                                       not lists:member(F, Staged)]
                 end,
        Files = [filename:join(Stage, F) || F <- Staged] ++ Others,
        Includes = [filename:join(Stage, "include"), filename:join(Root, "include")],
        case compile(Files, (maps:with([compiler, outdir], Opts))#{includes => Includes}) of
            {ok, Loaded} ->
                [begin
                     ok = filelib:ensure_dir(filename:join(Root, F)),
                     ok = file:write_file(filename:join(Root, F), Bin)
                 end || {F, Bin} <- Sources],
                {Started, Restarted} =
                    case maps:get(restart, Opts, true) of
                        true -> {start_new([M || {M, new, _} <- Loaded]),
                                 restart([M || {M, loaded, _} <- Loaded])};
                        false -> {[], []}
                    end,
                {ok, #{loaded => Loaded, started => Started, restarted => Restarted}};
            Error ->
                Error
        end
    after
        file:del_dir_r(Stage)
    end.

%%--------------------------------------------------------------------
%% Restart: the processes of the given modules, so the next instance starts
%% (init/1 and all) on the new code. A gen_server already calls its callbacks on
%% the new code, but keeps the state its old init/1 built.
%%
%% A process belongs to Mod if it was started from it (gen_server or supervisor
%% initial call), is registered as Mod (a sensor's server), or is still running
%% Mod's old code. A supervised one is restarted with terminate_child then
%% restart_child: a clean shutdown that doesn't count towards the supervisor's
%% restart intensity (inky_sup's is 3 in 5s, so killing a few at once would take
%% the whole tree down). Restarting a supervisor restarts everything under it. A
%% process with no supervisor, or under a simple_one_for_one, is killed.

-spec restart([module()]) -> [{module(), atom() | pid(), restarted | killed | {failed, term()}}].
restart(Mods) ->
    Owned = [{Mod, Pid} || Pid <- processes(), Pid =/= self(), Mod <- Mods, belongs(Pid, Mod)],
    restart_each(lists:ukeysort(2, Owned)).

restart_each([]) -> [];
restart_each([{Mod, Pid} | Rest]) ->
    %% An earlier restart (its supervisor) may have taken this one with it.
    case is_process_alive(Pid) of
        false -> restart_each(Rest);
        true ->
            Label = label(Pid),
            [{Mod, Label, restart_one(Pid)} | restart_each(Rest)]
    end.

belongs(Pid, Mod) ->
    case process_info(Pid, registered_name) of
        {registered_name, Mod} -> true;
        undefined -> false;
        _ ->
            case proc_lib:translate_initial_call(Pid) of
                {Mod, init, 1} -> true;
                {supervisor, Mod, 1} -> true;
                _ -> erlang:check_process_code(Pid, Mod)
            end
    end.

restart_one(Pid) ->
    case child_of(Pid) of
        {Sup, Id} ->
            case supervisor:terminate_child(Sup, Id) of
                ok ->
                    case supervisor:restart_child(Sup, Id) of
                        {ok, _} -> restarted;
                        {ok, _, _} -> restarted;
                        Error -> {failed, Error}
                    end;
                Error -> {failed, Error}
            end;
        none ->
            exit(Pid, kill),
            killed
    end.

%% The supervisor and child id, found through the parent in '$ancestors'. The
%% parent is asked only once it is known to be a supervisor: which_children sent
%% to any other gen_server is an unknown call, and a plain process never answers.
child_of(Pid) ->
    case process_info(Pid, dictionary) of
        {dictionary, Dict} ->
            case proplists:get_value('$ancestors', Dict) of
                [Parent | _] when is_atom(Parent) -> child_of(Pid, whereis(Parent));
                [Parent | _] -> child_of(Pid, Parent);
                _ -> none
            end;
        undefined -> none
    end.

child_of(Pid, Sup) when is_pid(Sup) ->
    case proc_lib:translate_initial_call(Sup) of
        {supervisor, _, _} ->
            try supervisor:which_children(Sup) of
                Children ->
                    case [Id || {Id, P, _, _} <- Children, P =:= Pid, Id =/= undefined] of
                        [Id] -> {Sup, Id};
                        [] -> none
                    end
            catch exit:_ -> none
            end;
        _ -> none
    end;
child_of(_, _) -> none.

label(Pid) ->
    case process_info(Pid, registered_name) of
        {registered_name, Name} -> Name;
        _ -> Pid
    end.

%%--------------------------------------------------------------------
%% Start new: tools and controllers are discovered on every message, so a new
%% one is offered at once; sensors and track sources run under a supervisor
%% that discovered its children at start, so a new one is added to it.

-spec start_new([module()]) -> [{module(), sensor | track_source, term()}].
start_new(Mods) ->
    [{M, Kind, start_plugin(Kind, M)}
     || M <- Mods, {Behaviour, Kind} <- [{inky_sensor, sensor}, {track_source, track_source}],
        lists:member(Behaviour, lists:append(proplists:get_all_values(behaviour, M:module_info(attributes))))].

start_plugin(sensor, M) -> inky_sensor_sup:add(M);
start_plugin(track_source, M) -> track_source_sup:add(M).
