%%%-------------------------------------------------------------------
%%% @doc
%%% "/reload", with behaviour depending on where inky is running:
%%%
%%%   * Under `rebar3 shell` (rebar3 on PATH): recompile via `rebar3
%%%     compile` and hot-load every resulting beam. The dev loop.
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

-export([run/0]).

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
    {ok, Modules} = application:get_key(inky, modules),
    lists:foldr(fun(M, {Ok, Fail}) ->
        code:purge(M),
        case code:load_file(M) of
            {module, M} -> {[M | Ok], Fail};
            {error, Reason} -> {Ok, [{M, Reason} | Fail]}
        end
    end, {[], []}, Modules).
