-module(telega@internal@signal).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([init/1, install/1, handle_event/2, handle_call/2, handle_info/2, terminate/2, code_change/3]).
-moduledoc(false).

-spec init(list(fun((gleam@erlang@atom:atom_()) -> nil))) -> {gleam@erlang@atom:atom_(), fun((gleam@erlang@atom:atom_()) -> nil)}.
-doc(false).
init(Args) ->
    case Args of
        [Callback | _] ->
            {erlang:binary_to_atom(~"ok"), Callback};

        _value ->
            erlang:error(#{
                gleam_error => let_assert,
                message => ~"Pattern match failed, no pattern matched the value.",
                file => ~"src/telega/internal/signal.gleam",
                module => ~"telega/internal/signal",
                function => ~"init",
                line => 50,
                value => _value,
                start => 2075,
                'end' => 2107,
                pattern_start => 2086,
                pattern_end => 2100
            })
    end.

-spec this_module() -> gleam@erlang@atom:atom_().
-doc(false).
this_module() ->
    {_, Module} = erlang:fun_info(fun init/1, erlang:binary_to_atom(~"module")),
    Module.

-spec signal_server() -> gleam@erlang@atom:atom_().
-doc(false).
signal_server() ->
    erlang:binary_to_atom(~"erl_signal_server").

-spec install(fun((gleam@erlang@atom:atom_()) -> nil)) -> nil.
-doc(false).
install(Callback) ->
    os:set_signal(erlang:binary_to_atom(~"sigterm"), erlang:binary_to_atom(~"handle")),
    _ = gen_event:delete_handler(signal_server(), erlang:binary_to_atom(~"erl_signal_handler"), []),
    _ = gen_event:add_handler(signal_server(), this_module(), [Callback]),
    nil.

-spec handle_event(gleam@erlang@atom:atom_(), fun((gleam@erlang@atom:atom_()) -> nil)) -> {gleam@erlang@atom:atom_(), fun((gleam@erlang@atom:atom_()) -> nil)}.
-doc(false).
handle_event(Signal, Callback) ->
    Callback(Signal),
    {erlang:binary_to_atom(~"ok"), Callback}.

-spec handle_call(gleam@dynamic:dynamic_(), fun((gleam@erlang@atom:atom_()) -> nil)) -> {gleam@erlang@atom:atom_(), gleam@erlang@atom:atom_(), fun((gleam@erlang@atom:atom_()) -> nil)}.
-doc(false).
handle_call(_, Callback) ->
    {erlang:binary_to_atom(~"ok"), erlang:binary_to_atom(~"ok"), Callback}.

-spec handle_info(gleam@dynamic:dynamic_(), fun((gleam@erlang@atom:atom_()) -> nil)) -> {gleam@erlang@atom:atom_(), fun((gleam@erlang@atom:atom_()) -> nil)}.
-doc(false).
handle_info(_, Callback) ->
    {erlang:binary_to_atom(~"ok"), Callback}.

-spec terminate(gleam@dynamic:dynamic_(), fun((gleam@erlang@atom:atom_()) -> nil)) -> gleam@erlang@atom:atom_().
-doc(false).
terminate(_, _) ->
    erlang:binary_to_atom(~"ok").

-spec code_change(gleam@dynamic:dynamic_(), fun((gleam@erlang@atom:atom_()) -> nil), gleam@dynamic:dynamic_()) -> {gleam@erlang@atom:atom_(), fun((gleam@erlang@atom:atom_()) -> nil)}.
-doc(false).
code_change(_, Callback, _) ->
    {erlang:binary_to_atom(~"ok"), Callback}.

