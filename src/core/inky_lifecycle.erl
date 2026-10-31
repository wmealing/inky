-module(inky_lifecycle).

%% Tells the user when inky starts and stops.
%%
%% Stopping: inky_app:prep_stop/1 calls stopping/0 before the supervision tree
%% is torn down, so message_user and pe4kin are still up. It waits for the
%% send (bounded), because the VM is about to exit. That covers systemd
%% stop/restart, `make deploy', `bin/inky stop' and SIGTERM -- everything that
%% goes through init:stop/0.
%%
%% A killed VM, a power cut or a crash can't say goodbye. So a small state
%% file records whether the last run ended cleanly, and the next start says
%% which it was:
%%   {running, StartedAt}    written at start
%%   {stopped, StoppedAt}    written after the goodbye
-export([started/0, stopping/0, start_text/2]).

-define(STATE_FILE, "lifecycle.term").
-define(STOP_SEND_MS, 5000).

%% Called once the supervision tree is up.
started() ->
    Now = erlang:system_time(second),
    inky_version:load(),
    Prev = read(),
    write({running, Now}),
    message_user:send(start_text(Prev, Now), <<"lifecycle">>).

stopping() ->
    Text = ["inky (", host(), ") is shutting down.\nVersion: ", inky_version:get()],
    case message_user:send_sync(Text, <<"lifecycle">>, ?STOP_SEND_MS) of
        ok -> ok;
        Err -> io:format("LIFECYCLE: goodbye not sent: ~p~n", [Err])
    end,
    write({stopped, erlang:system_time(second)}).

%% Pure, for tests: what to say at start given the previous run's record.
start_text(Prev, Now) ->
    Who = ["inky (", host(), ")"],
    unicode:characters_to_binary(
      case Prev of
          {stopped, At} when is_integer(At) ->
              [Who, " is back up. It was down for ", inky_fmt:duration(Now - At), "."];
          {running, Since} when is_integer(Since) ->
              [Who, " started after an UNEXPECTED stop (crash, kill or power loss): no "
               "shutdown was recorded. The previous run started ", ago(Now, Since), "."];
          _ ->
              [Who, " started."]
      end ++ ["\nVersion: ", inky_version:get()]).

%%--------------------------------------------------------------------

ago(Now, T) -> [inky_fmt:duration(Now - T), " ago"].

host() ->
    {ok, H} = inet:gethostname(),
    H.

path() ->
    filename:join(track:data_dir(), ?STATE_FILE).

read() ->
    case file:consult(path()) of
        {ok, [Term]} -> Term;
        _ -> none
    end.

%% Written via a temp file and rename, so a crash mid-write can't leave a
%% half-written term that reads as "no previous run".
write(Term) ->
    P = path(),
    Tmp = P ++ ".tmp",
    ok = filelib:ensure_dir(P),
    case file:write_file(Tmp, io_lib:format("~p.~n", [Term]), [sync]) of
        ok -> file:rename(Tmp, P);
        Err -> io:format("LIFECYCLE: can't write ~s: ~p~n", [P, Err])
    end.
