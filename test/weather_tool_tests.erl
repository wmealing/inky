-module(weather_tool_tests).

-include_lib("eunit/include/eunit.hrl").

%% Saturday 31 Oct 2026.
-define(TODAY, {2026, 10, 31}).

day_offset_test_() ->
    [?_assertEqual(0, weather_tool:day_offset(undefined, ?TODAY)),
     ?_assertEqual(0, weather_tool:day_offset(<<"today">>, ?TODAY)),
     ?_assertEqual(1, weather_tool:day_offset(<<"Tomorrow">>, ?TODAY)),
     ?_assertEqual(0, weather_tool:day_offset(<<"saturday">>, ?TODAY)),
     ?_assertEqual(1, weather_tool:day_offset(<<"Sun">>, ?TODAY)),
     ?_assertEqual(6, weather_tool:day_offset(<<"friday">>, ?TODAY)),
     ?_assertEqual(2, weather_tool:day_offset(<<"monday">>, ?TODAY)),
     ?_assertEqual(2, weather_tool:day_offset(<<"2026-11-02">>, ?TODAY)),
     ?_assertEqual(0, weather_tool:day_offset(<<"2026-12-25">>, ?TODAY)),   %% past the forecast
     ?_assertEqual(0, weather_tool:day_offset(<<"2026-13-45">>, ?TODAY)),
     ?_assertEqual(week, weather_tool:day_offset(<<"this week">>, ?TODAY))].

forecast() ->
    #{<<"current">> => #{<<"temperature_2m">> => 18.5, <<"apparent_temperature">> => 21.0,
                         <<"weather_code">> => 3},
      <<"daily">> => #{<<"time">> => [<<"2026-10-31">>, <<"2026-11-01">>, <<"2026-11-02">>],
                       <<"weather_code">> => [3, 80, 95],
                       <<"temperature_2m_min">> => [16.2, 17.0, 18.4],
                       <<"temperature_2m_max">> => [24.6, 27.4, 30.1],
                       <<"precipitation_probability_max">> => [0, 45, 80]}}.

place() -> #{name => <<"Brisbane, Queensland">>, lat => -27.47, lon => 153.02, country => <<"AU">>}.

today_report_test() ->
    ?assertEqual(<<"Brisbane, Queensland: Now 19°C (feels like 21°C), overcast. "
                   "Today overcast, 16°C to 25°C."/utf8>>,
                 weather_tool:report(place(), forecast(), undefined, ?TODAY)).

tomorrow_report_test() ->
    ?assertEqual(<<"Brisbane, Queensland, tomorrow (Sun 1 Nov): light showers, "
                   "17°C to 27°C, 45% chance of rain."/utf8>>,
                 weather_tool:report(place(), forecast(), <<"tomorrow">>, ?TODAY)).

week_report_test() ->
    R = weather_tool:report(place(), forecast(), <<"week">>, ?TODAY),
    ?assertMatch({match, _}, re:run(R, "Mon 2 Nov: thunderstorms, 18°C to 30°C, 80% chance of rain",
                                    [unicode])).

beyond_the_forecast_test() ->
    ?assertMatch(<<"Brisbane, Queensland: the forecast only goes 3 days ahead.">>,
                 weather_tool:report(place(), forecast(), <<"thursday">>, ?TODAY)).

nearest_prefers_the_local_one_test() ->
    Home = place(),
    NSW = #{name => <<"Richlands, New South Wales">>, lat => -34.3, lon => 149.8},
    QLD = #{name => <<"Richlands, Queensland">>, lat => -27.6, lon => 152.95},
    ?assertEqual(QLD, weather_tool:nearest([NSW, QLD], Home)).

describe_test() ->
    ?assertEqual("clear", weather_tool:describe(0)),
    ?assertEqual("thunderstorms with hail", weather_tool:describe(99)),
    ?assertEqual("unsettled", weather_tool:describe(1234)).

geo(Name, Admin, Cc, Lat, Lon) ->
    #{<<"name">> => Name, <<"admin1">> => Admin, <<"country_code">> => Cc,
      <<"latitude">> => Lat, <<"longitude">> => Lon}.

exact_name_beats_a_local_prefix_match_test() ->
    Londonderry = geo(<<"Londonderry">>, <<"New South Wales">>, <<"AU">>, -33.6, 150.7),
    London = geo(<<"London">>, <<"England">>, <<"GB">>, 51.5, -0.13),
    ?assertMatch({ok, #{name := <<"London, England">>}},
                 weather_tool:choose(<<"london">>, [Londonderry], [London, Londonderry], place())).

local_exact_match_wins_test() ->
    NSW = geo(<<"Richlands">>, <<"New South Wales">>, <<"AU">>, -34.3, 149.8),
    QLD = geo(<<"Richlands">>, <<"Queensland">>, <<"AU">>, -27.6, 152.95),
    US = geo(<<"Richlands">>, <<"Virginia">>, <<"US">>, 37.1, -81.8),
    ?assertMatch({ok, #{name := <<"Richlands, Queensland">>}},
                 weather_tool:choose(<<"Richlands">>, [NSW, QLD], [US, NSW, QLD], place())).

prefix_only_falls_back_to_local_test() ->
    Greenbanks = geo(<<"Greenbanks">>, <<"South Australia">>, <<"AU">>, -35.0, 139.3),
    ?assertMatch({ok, #{name := <<"Greenbanks, South Australia">>}},
                 weather_tool:choose(<<"Greenban">>, [Greenbanks], [], place())).

nothing_found_test() ->
    ?assertEqual({error, not_found}, weather_tool:choose(<<"Xyzzy">>, [], [], place())).

%% Brisbane's Saturday is still Friday in London: "monday" is 3 days on there.
days_count_from_the_places_own_today_test() ->
    London = #{<<"daily">> => #{<<"time">> => [<<"2026-10-30">>, <<"2026-10-31">>,
                                               <<"2026-11-01">>, <<"2026-11-02">>],
                                <<"weather_code">> => [0, 0, 0, 61],
                                <<"temperature_2m_min">> => [5, 5, 5, 6],
                                <<"temperature_2m_max">> => [10, 10, 10, 11],
                                <<"precipitation_probability_max">> => [0, 0, 0, 30]}},
    ?assertMatch({match, _}, re:run(weather_tool:report(#{name => <<"London">>}, London,
                                                        <<"monday">>, ?TODAY),
                                    "^London, Mon 2 Nov: light rain")).
