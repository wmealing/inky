-module(inky_test_suite).

%% What `rebar3 eunit` runs (eunit_tests in rebar.config): every test module, with
%% the modules in parallel, at most one per scheduler, and each module's own
%% tests in order (setup/foreach fixtures and the tests within a module rely on
%% it). `rebar3 eunit --module=M` still runs just M.
%%
%% ?SERIAL modules change state other modules would see, so they run one after
%% another once the parallel ones are done: application or OS env (HOME!),
%% registered names, loaded code, files at fixed paths. A new test module that
%% does any of that belongs in the list; anything else runs in parallel.

-include_lib("eunit/include/eunit.hrl").

%% Empty: every module is parallel-safe today. Rather than add one, give the test
%% its settings without changing what others see: inky_env:set_local/1 with
%% {setup, local, ...}, or pass the value in (conversation_log:record/2,
%% message_user:start_link/1, inky_plugins:modules/1). Changing app env or a
%% registered name that only its own module uses is fine too.
-define(SERIAL, []).

all_test_() ->
    Mods = test_modules(),
    {inorder,
     [{inparallel, erlang:system_info(schedulers_online),
       [{inorder, {module, M}} || M <- Mods, not lists:member(M, ?SERIAL)]},
      [{inorder, {module, M}} || M <- Mods, lists:member(M, ?SERIAL)]]}.

%% The *_tests modules compiled beside this one. Run as {module, M}, so tests
%% written inside a source module (none today) aren't picked up: add those here.
test_modules() ->
    Dir = filename:dirname(code:which(?MODULE)),
    lists:sort([list_to_atom(filename:basename(F, ".beam"))
                || F <- filelib:wildcard(filename:join(Dir, "*_tests.beam"))]).
