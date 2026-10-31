-module(reminder_tests).

-include_lib("eunit/include/eunit.hrl").

at(Date, {H, M}) ->
    [U | _] = calendar:local_time_to_universal_time_dst({Date, {H, M, 0}}),
    calendar:datetime_to_gregorian_seconds(U) - 62167219200.

%% Saturday 31 Oct 2026, 10:00 local.
now() -> at({2026, 10, 31}, {10, 0}).

req(T) -> reminder:request(T, now()).

request_test_() ->
    Sun7pm = at({2026, 11, 1}, {19, 0}),
    [?_assertEqual({ok, <<"call mum">>, Sun7pm}, req(<<"remind me to call mum tomorrow at 7pm">>)),
     ?_assertEqual({ok, <<"call mum">>, Sun7pm}, req(<<"Remind me tomorrow at 7pm to call mum">>)),
     ?_assertEqual({ok, <<"check the oven">>, now() + 1200},
                   req(<<"remind me in 20 minutes to check the oven">>)),
     ?_assertEqual({ok, <<"check the oven">>, now() + 1200},
                   req(<<"remind me to check the oven in 20 minutes">>)),
     %% Words in the task that look like times don't confuse it.
     ?_assertEqual({ok, <<"ring the friday club">>, at({2026, 10, 31}, {17, 0})},
                   req(<<"remind me to ring the friday club at 5pm">>)),
     ?_assertEqual({ok, <<"put the bins out">>, at({2026, 10, 31}, {19, 0})},
                   req(<<"remind me to put the bins out at 7pm">>)),
     ?_assertEqual({ok, <<"I need to put the bins out">>, at({2026, 10, 31}, {19, 0})},
                   req(<<"remind me that I need to put the bins out at 7pm.">>)),
     ?_assertEqual({error, no_time}, req(<<"remind me to call mum">>)),
     ?_assertEqual({error, no_what}, req(<<"remind me tomorrow">>)),
     ?_assertEqual({error, past}, req(<<"remind me to call mum today at 7am">>))].

when_text_test_() ->
    N = now(),
    [?_assertEqual(<<"today at 7:00pm">>, reminder:when_text(at({2026, 10, 31}, {19, 0}), N)),
     ?_assertEqual(<<"tomorrow (Sun 1 Nov) at 9:30am">>, reminder:when_text(at({2026, 11, 1}, {9, 30}), N)),
     ?_assertEqual(<<"Fri 6 Nov at 12:00pm">>, reminder:when_text(at({2026, 11, 6}, {12, 0}), N)),
     ?_assertEqual(<<"today at 10:20am (in 20 min)">>, reminder:when_text(N + 1200, N))].

due_text_test_() ->
    N = now(),
    [?_assertEqual(<<"Reminder: call mum">>, reminder_server:due_text(<<"call mum">>, N - 30, N)),
     ?_assertEqual(<<"Reminder (late, was due today at 7:00am): call mum">>,
                   reminder_server:due_text(<<"call mum">>, at({2026, 10, 31}, {7, 0}), N))].

%% The real server, on a scratch DETS file. Telegram isn't running here, so
%% every send fails -- which is the retry path: nothing is lost.
server_test_() ->
    File = filename:join(os:getenv("TMPDIR", "/tmp"), "inky_reminders_test.dets"),
    {setup,
     fun() ->
         file:delete(File),
         application:load(inky),
         application:set_env(inky, reminders, [{file, File}]),
         {ok, Pid} = reminder_server:start_link(),
         unlink(Pid),
         Pid
     end,
     fun(_) ->
         try gen_server:stop(reminder_server) catch exit:_ -> ok end,
         application:unset_env(inky, reminders),
         file:delete(File)
     end,
     fun(_) ->
         Later = erlang:system_time(second) + 3600,
         {ok, #{id := 1}} = reminder_server:add(42, <<"call mum">>, Later),
         {ok, #{id := 2}} = reminder_server:add(42, <<"check the oven">>, Later + 60),
         {ok, #{id := 3}} = reminder_server:add(7, <<"someone else's">>, Later),
         Mine = [W || #{what := W} <- reminder_server:list(42)],
         Cancelled = reminder_server:cancel(42, <<"oven">>),
         NotFound = reminder_server:cancel(42, 99),
         Theirs = reminder_server:cancel(42, 3),           %% another chat's: not visible
         %% Due now: the send fails (no Telegram), so it must still be there.
         {ok, _} = reminder_server:add(42, <<"overdue">>, erlang:system_time(second) - 5),
         timer:sleep(200),
         Kept = [W || #{what := W} <- reminder_server:list(42)],
         %% Survives a restart.
         ok = gen_server:stop(reminder_server),
         {ok, P2} = reminder_server:start_link(), unlink(P2),
         AfterRestart = [W || #{what := W} <- reminder_server:list(42)],
         [?_assertEqual([<<"call mum">>, <<"check the oven">>], Mine),
          ?_assertMatch({ok, #{id := 2}}, Cancelled),
          ?_assertEqual(not_found, NotFound),
          ?_assertEqual(not_found, Theirs),
          ?_assertEqual([<<"overdue">>, <<"call mum">>], Kept),
          ?_assertEqual([<<"overdue">>, <<"call mum">>], AfterRestart)]
     end}.
