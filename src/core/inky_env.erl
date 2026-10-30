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

-export([get/2, get/3, section/1]).

-spec get([atom()], term()) -> term().
get([Top | Path], Default) ->
    get(inky, [Top | Path], Default).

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
