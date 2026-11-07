-module(reminder_time_tests).

-include_lib("eunit/include/eunit.hrl").

%% Local wall-clock time to epoch seconds, the way reminder_time does it.
at(Date, {H, M}) ->
    [U | _] = calendar:local_time_to_universal_time_dst({Date, {H, M, 0}}),
    calendar:datetime_to_gregorian_seconds(U) - 62167219200.

%% Saturday 31 Oct 2026, 10:00 local.
-define(SAT, {2026, 10, 31}).
-define(SUN, {2026, 11, 1}).
sat_10am() -> at(?SAT, {10, 0}).

p(Text) -> reminder_time:parse(Text, sat_10am()).

durations_test_() ->
    N = sat_10am(),
    [?_assertEqual({ok, N + 20 * 60}, p(<<"in 20 minutes">>)),
     ?_assertEqual({ok, N + 20 * 60}, p(<<"in 20 mins">>)),
     ?_assertEqual({ok, N + 3600}, p(<<"in an hour">>)),
     ?_assertEqual({ok, N + 1800}, p(<<"in half an hour">>)),
     ?_assertEqual({ok, N + 5400}, p(<<"in 1 hour and 30 minutes">>)),
     ?_assertEqual({ok, N + 180}, p(<<"in a few minutes">>)),
     ?_assertEqual({ok, N + 2 * 86400}, p(<<"in 2 days">>))].

clock_test_() ->
    [?_assertEqual({ok, at(?SAT, {19, 0})}, p(<<"at 7pm">>)),
     ?_assertEqual({ok, at(?SAT, {19, 30})}, p(<<"19:30">>)),
     ?_assertEqual({ok, at(?SUN, {7, 30})}, p(<<"at 7:30am">>)),   %% gone today: tomorrow
     ?_assertEqual({ok, at(?SAT, {20, 0})}, p(<<"at 8">>)),        %% the next 8 o'clock
     ?_assertEqual({ok, at(?SAT, {12, 0})}, p(<<"at noon">>))].

days_test_() ->
    [?_assertEqual({ok, at(?SUN, {9, 0})}, p(<<"tomorrow">>)),
     ?_assertEqual({ok, at(?SUN, {19, 0})}, p(<<"tomorrow at 7pm">>)),
     ?_assertEqual({ok, at(?SUN, {19, 0})}, p(<<"at 7pm tomorrow">>)),
     ?_assertEqual({ok, at(?SUN, {15, 0})}, p(<<"tomorrow at 3">>)),       %% before 7: pm
     ?_assertEqual({ok, at(?SUN, {9, 0})}, p(<<"tomorrow morning">>)),
     ?_assertEqual({ok, at(?SAT, {21, 0})}, p(<<"tonight">>)),
     ?_assertEqual({ok, at(?SAT, {20, 0})}, p(<<"tonight at 8">>)),
     ?_assertEqual({ok, at({2026, 11, 6}, {9, 0})}, p(<<"on friday at 9am">>)),
     ?_assertEqual({ok, at({2026, 11, 7}, {9, 0})}, p(<<"saturday">>)),   %% never today
     ?_assertEqual({ok, at({2026, 11, 2}, {19, 0})}, p(<<"next monday evening">>)),
     ?_assertEqual({ok, at({2026, 11, 3}, {9, 0})}, p(<<"3/11">>)),
     ?_assertEqual({ok, at({2026, 11, 3}, {14, 0})}, p(<<"2026-11-03 at 2pm">>)),
     ?_assertEqual({ok, at({2027, 1, 5}, {9, 0})}, p(<<"5/1">>))].          %% next year's

errors_test_() ->
    [?_assertEqual({error, past}, p(<<"today at 7am">>)),
     ?_assertEqual({error, unknown}, p(<<"whenever">>)),
     ?_assertEqual({error, unknown}, p(<<"at 7pm sharp-ish">>)),
     ?_assertEqual({error, unknown}, p(<<"at 25:00">>)),
     ?_assertEqual({error, unknown}, p(<<"31/2">>)),
     ?_assertEqual({error, unknown}, p(<<>>))].
