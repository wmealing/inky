-module(inky_env).

%% Settings from the `inky' application env, reached by a path of keys
%% through nested proplists or maps:
%%
%%   inky_env:get([host_sensor, mounts], ["/"])
%%   inky_env:get([track, away, after_s], 300)
%%
%% sys.config is read fresh on every call, so application:set_env/3 (and
%% /reload) retunes a running system. A missing key, a value of `undefined'
%% (how inky.app.src declares settings without a default), or a path running
%% into something that isn't a proplist or map, gives the default.
%%
%% set_local/1 lays settings over the `inky' env for the calling process only:
%% code running in that process sees them, nothing else does (not even a
%% gen_server it calls). For tests, so they don't change the one env every
%% test running alongside reads; with eunit's {setup, local, ...} the tests run
%% in the process that called it.

-export([get/2, get/3, section/1, set_local/1, unset_local/0]).

-define(LOCAL, {?MODULE, local}).

-spec get([atom()], term()) -> term().
get([Top | Path], Default) ->
    case erlang:get(?LOCAL) of
        #{Top := Value} -> walk(Path, Value, Default);
        _ -> get(inky, [Top | Path], Default)
    end.

-spec set_local(#{atom() => term()}) -> ok.
set_local(Settings) when is_map(Settings) ->
    Old = case erlang:get(?LOCAL) of undefined -> #{}; M -> M end,
    put(?LOCAL, maps:merge(Old, Settings)),
    ok.

-spec unset_local() -> ok.
unset_local() ->
    erase(?LOCAL),
    ok.

%% The same, from another application's env: get(weather, [city], <<"Brisbane">>).
-spec get(atom(), [atom()], term()) -> term().
get(App, [Top | Path], Default) ->
    case application:get_env(App, Top) of
        {ok, Value} -> walk(Path, Value, Default);
        undefined -> Default
    end.

%% A whole section as a proplist ([] if unset), for code that reads several
%% keys from it.
-spec section(atom()) -> [{atom(), term()}].
section(Name) ->
    case get([Name], []) of
        L when is_list(L) -> L;
        M when is_map(M) -> maps:to_list(M);
        _ -> []
    end.

walk([], undefined, Default) -> Default;
walk([], Value, _Default) -> Value;
walk([Key | Rest], Props, Default) when is_list(Props) ->
    case lists:keyfind(Key, 1, Props) of
        {Key, Value} -> walk(Rest, Value, Default);
        false -> Default
    end;
walk([Key | Rest], Map, Default) when is_map(Map) ->
    case maps:find(Key, Map) of
        {ok, Value} -> walk(Rest, Value, Default);
        error -> Default
    end;
walk(_, _, Default) ->
    Default.
