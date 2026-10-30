-module(inky_task).

%% Run a function in its own monitored process under a time limit, so a
%% crash or a hang in it comes back as {error, _} instead of crashing or
%% stalling the caller -- a gen_server whose state (a conversation, a
%% sensor's cache) would otherwise be lost to a bug in code it calls.
%%
%%   {ok, Rows} = inky_task:run(fun() -> slow_query() end, 5000)
%%
%% The result travels in the worker's exit reason, so nothing is left in
%% the caller's mailbox when the worker is late or killed.

-export([run/2]).

-type error() :: {error, timeout | {crashed, term()}}.
-export_type([error/0]).

-spec run(fun(() -> T), timeout()) -> {ok, T} | error().
run(Fun, Timeout) ->
    {Pid, Ref} = spawn_monitor(
                   fun() ->
                       exit({?MODULE, try {ok, Fun()}
                                      catch Class:Reason:Stack ->
                                          {error, {crashed, {Class, Reason, Stack}}}
                                      end})
                   end),
    receive
        {'DOWN', Ref, process, Pid, {?MODULE, Result}} -> Result;
        {'DOWN', Ref, process, Pid, Reason} -> {error, {crashed, Reason}}
    after Timeout ->
        exit(Pid, kill),
        erlang:demonitor(Ref, [flush]),
        {error, timeout}
    end.
