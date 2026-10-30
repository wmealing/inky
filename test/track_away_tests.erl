-module(track_away_tests).

-include_lib("eunit/include/eunit.hrl").

-define(CFG, #{after_s => 300, probe_s => 60, kinds => [phone]}).
-define(NOW, 1000000).

step(Entry, SeenAgo) -> track_away:step(Entry, ?NOW - SeenAgo, ?NOW, ?CFG).

%% First sight decides home or gone, silently.
first_sight_test() ->
    ?assertEqual({home, none}, step(undefined, 10)),
    ?assertEqual({gone, none}, step(undefined, 3600)),
    ?assertEqual({gone, none}, track_away:step(undefined, undefined, ?NOW, ?CFG)).

home_stays_home_while_seen_test() ->
    ?assertEqual({home, none}, step(home, 299)).

unseen_for_after_s_starts_a_probe_test() ->
    ?assertEqual({{probing, ?NOW}, probe}, step(home, 300)).

probing_waits_for_the_probe_test() ->
    ?assertEqual({{probing, 5}, none}, step({probing, 5}, 400)).

no_reply_means_left_test() ->
    ?assertEqual({{away, ?NOW}, left}, track_away:probed({probing, 1}, not_here, ?NOW, ?CFG)).

reply_blind_or_crash_means_still_home_test() ->
    [?assertEqual({home, none}, track_away:probed({probing, 1}, R, ?NOW, ?CFG))
     || R <- [here, blind, {error, boom}]].

stale_probe_result_is_ignored_test() ->
    ?assertEqual({gone, none}, track_away:probed(gone, not_here, ?NOW, ?CFG)),
    ?assertEqual({undefined, none}, track_away:probed(undefined, not_here, ?NOW, ?CFG)).

seen_after_leaving_is_back_test() ->
    LeftAt = ?NOW - 4320,
    ?assertEqual({home, {back, 4320}},
                 track_away:step({away, LeftAt}, LeftAt + 1, ?NOW, ?CFG)).

still_away_while_unseen_test() ->
    LeftAt = ?NOW - 600,
    ?assertEqual({{away, LeftAt}, none},
                 track_away:step({away, LeftAt}, LeftAt - 360, ?NOW, ?CFG)).

gone_then_seen_is_home_without_a_back_test() ->
    ?assertEqual({home, none}, step(gone, 5)),
    ?assertEqual({gone, none}, step(gone, 900)).

%% The whole round: home, unseen, probe fails, left, seen, back.
round_trip_test() ->
    {P, probe} = step(home, 310),
    {A, left} = track_away:probed(P, not_here, ?NOW + 60, ?CFG),
    ?assertMatch({home, {back, 1200}},
                 track_away:step(A, ?NOW + 1000, ?NOW + 1260, ?CFG)).
