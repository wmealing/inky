-module(telega@internal@registry).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([start/1, stop/1, register/3, unregister/2, get/2, unregister_owned_by/3, size/1]).
-export_type([registry/1]).
-moduledoc(false).

-opaque registry(FBL) :: {registry, telega@internal@ets_table:ets_table()} | {gleam_phantom, FBL}.

-spec start(binary()) -> {ok, registry(any())} | {error, telega@error:telega_error()}.
-doc(false).
start(_) ->
    {ok, {registry, telega@internal@ets_table:create_owned()}}.

-spec stop(registry(any())) -> boolean().
-doc(false).
stop(Registry) ->
    ets:delete(erlang:element(2, Registry)).

-spec register(registry(FBS), binary(), gleam@erlang@process:subject(FBS)) -> boolean().
-doc(false).
register(Registry, Key, Subject) ->
    ets:insert(erlang:element(2, Registry), {Key, Subject}).

-spec unregister(registry(any()), binary()) -> boolean().
-doc(false).
unregister(Registry, Key) ->
    ets:delete(erlang:element(2, Registry), Key).

-spec get(registry(FCB), binary()) -> gleam@option:option(gleam@erlang@process:subject(FCB)).
-doc(false).
get(Registry, Key) ->
    case ets:lookup(erlang:element(2, Registry), Key) of
        [] ->
            none;

        [{_, Subject} | _] ->
            {some, Subject}
    end.

-spec unregister_owned_by(registry(any()), binary(), gleam@erlang@process:pid_()) -> boolean().
-doc(false).
unregister_owned_by(Registry, Key, Pid) ->
    case get(Registry, Key) of
        {some, Subject} ->
            case gleam@erlang@process:subject_owner(Subject) of
                {ok, Owner} when Owner =:= Pid ->
                    ets:delete(erlang:element(2, Registry), Key);

                _ ->
                    false
            end;

        none ->
            false
    end.

-spec size(registry(any())) -> integer().
-doc(false).
size(Registry) ->
    _pipe = ets:info(erlang:element(2, Registry), erlang:binary_to_atom(~"size")),
    _pipe@1 = gleam@dynamic@decode:run(_pipe, {decoder, fun gleam@dynamic@decode:decode_int/1}),
    gleam@result:unwrap(_pipe@1, 0).

