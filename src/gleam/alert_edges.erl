-module(alert_edges).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([changes/3]).
-moduledoc(~" Which of a sensor's alerts to announce, given the ones active now, the
 ones active at its last reading, and the ones saved from before a
 restart (inky_sensor_server keeps them in data/alerts/, so a restart
 doesn't announce again what the user has already heard).

 An alert is announced when it starts: active now, and neither active
 last time nor restored. One active last time and not now has ended,
 and its resolution is announced.

 A restored alert is held, quietly, until the sensor reports it again:
 then it carries on as if there had been no restart. One not reported
 isn't taken to have ended, since many sensors know little just after
 they start (the car's battery and fault codes wait for the next
 session or drive, the iGrill's cook is forgotten), so it is never
 resolved aloud; the server stops holding it after a while
 (?RESTORE_GRACE in inky_sensor_server) and it is dropped without a word.

 Written in Gleam, compiled to src/gleam/alert_edges.erl. Keys are any
 term. From Erlang, changes(Active, Was, Restored), Active being
 [{Key, Message}], returns {Announce, Resolved, Keys, StillRestored}: the
 messages to send, the keys whose resolution to send, every key active
 now, and the restored keys not seen again yet.").

-spec changes(list({DYK, DYL}), list(DYK), list(DYK)) -> {list(DYL), list(DYK), list(DYK), list(DYK)}.
changes(Active, Was, Restored) ->
    Keys = gleam@list:map(Active, fun(Alert) ->
        erlang:element(1, Alert)
    end),
    Announce = gleam@list:filter_map(Active, fun(Alert) ->
        {Key, Message} = Alert,
        case gleam@list:contains(Was, Key) orelse gleam@list:contains(Restored, Key) of
            true ->
                {error, nil};

            false ->
                {ok, Message}
        end
    end),
    Resolved = gleam@list:filter(Was, fun(Key) ->
        not gleam@list:contains(Keys, Key)
    end),
    Still_restored = gleam@list:filter(Restored, fun(Key) ->
        not gleam@list:contains(Keys, Key)
    end),
    {Announce, Resolved, Keys, Still_restored}.

