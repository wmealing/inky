-module(weather_tool).
-behaviour(inky_tool).

%% Current weather and the 7-day forecast, from Open-Meteo (no API key).
%%
%% "Home" is the `city' in the `weather' app env (default Brisbane). Other
%% places are looked up by name, preferring the home country and, within
%% it, the match nearest home: suburb names repeat ("Richlands" is in NSW,
%% Queensland and four US states), and the one meant is almost always the
%% local one. "Greenbank, Richlands" is tried whole, then a part at a time.
%%
%% The answer is plain text sent as-is (interpret/0 is false): it is
%% already a sentence, and small models re-word numbers.

-export([name/0, schema/0, matches/1, dispatch/1]).
%% Pure, for tests.
-export([day_offset/2, describe/1, report/4, nearest/2, choose/4]).

-define(GEO_URL, "https://geocoding-api.open-meteo.com/v1/search").
-define(FORECAST_URL, "https://api.open-meteo.com/v1/forecast").
%% No pool: hackney 3 can hand back a pooled connection that has since
%% died, and then exits (noproc) rather than returning an error.
-define(HTTP_OPTS, [with_body, {connect_timeout, 5000}, {recv_timeout, 8000}, {pool, false}]).
-define(DAYS, 7).

name() -> <<"get_weather">>.

matches(Content) ->
    Keywords = [<<"weather">>, <<"temperature">>, <<"forecast">>, <<"rain">>,
                <<"raining">>, <<"sunny">>, <<"humidity">>, <<"hot ">>, <<"cold ">>,
                <<"storm">>, <<"umbrella">>],
    lists:any(fun(K) -> binary:match(Content, K) =/= nomatch end, Keywords).

schema() ->
    #{<<"type">> => <<"function">>,
      <<"function">> => #{
        <<"name">> => name(),
        <<"description">> => <<"Weather now, or the forecast for a day in the next week.">>,
        <<"parameters">> => #{
            <<"type">> => <<"object">>,
            <<"properties">> => #{
                <<"location">> => #{<<"type">> => <<"string">>,
                                    <<"description">> => <<"Town or suburb. Leave out for home.">>},
                <<"day">> => #{<<"type">> => <<"string">>,
                               <<"description">> => <<"today, tomorrow, a weekday such as "
                                                      "saturday, or week for the next 7 days.">>}
            }
        }
      }}.

dispatch(Args) when is_map(Args) ->
    Location = text_arg(Args, [<<"location">>, <<"city">>, <<"city_name">>, <<"place">>]),
    Day = text_arg(Args, [<<"day">>, <<"date">>, <<"when">>]),
    case place(Location) of
        {ok, Place} ->
            case forecast(Place) of
                {ok, Forecast} -> report(Place, Forecast, Day, today());
                {error, Reason} -> failed("the forecast", Reason)
            end;
        {error, not_found} ->
            iolist_to_binary(["I couldn't find a place called \"", Location, "\"."]);
        {error, Reason} ->
            failed("that place", Reason)
    end;
dispatch(_) ->
    dispatch(#{}).

text_arg(Args, Keys) ->
    case [V || K <- Keys, V <- [maps:get(K, Args, undefined)], is_binary(V), V =/= <<>>] of
        [V | _] -> string:trim(V);
        [] -> undefined
    end.

failed(What, Reason) ->
    io:format("WEATHER: ~s failed: ~p~n", [What, Reason]),
    iolist_to_binary(["Sorry, I couldn't get ", What, " just now."]).

%%--------------------------------------------------------------------
%% Places
%%--------------------------------------------------------------------

%% #{name, lat, lon, country}
place(undefined) -> home();
place(Name) ->
    case is_home(Name) of
        true -> home();
        false -> lookup(Name)
    end.

is_home(Name) ->
    lists:member(string:lowercase(Name), [<<"home">>, <<"here">>, <<"my place">>]).

home() ->
    case persistent_term:get({?MODULE, home}, undefined) of
        undefined ->
            City = home_city(),
            case search(City, undefined) of
                {ok, [R | _]} ->
                    Home = place_of(R),
                    persistent_term:put({?MODULE, home}, Home),
                    {ok, Home};
                {ok, []} -> {error, {home_not_found, City}};
                Err -> Err
            end;
        Home ->
            {ok, Home}
    end.

home_city() ->
    case application:get_env(weather, city) of
        {ok, C} when is_binary(C) -> C;
        {ok, C} when is_list(C) -> list_to_binary(C);
        _ -> <<"Brisbane">>
    end.

%% The whole name first, then each comma-separated part.
lookup(Name) ->
    Parts = [P || P0 <- string:split(Name, ",", all), P <- [string:trim(P0)], P =/= <<>>],
    try_names(dedupe([Name | Parts])).

dedupe([]) -> [];
dedupe([H | T]) -> [H | dedupe([X || X <- T, X =/= H])].

try_names([]) ->
    {error, not_found};
try_names([N | Rest]) ->
    case near_home(N) of
        {ok, P} -> {ok, P};
        {error, not_found} -> try_names(Rest);
        Err -> Err
    end.

%% The search matches prefixes ("London" finds Londonderry, NSW), so an
%% exact name wins: in the home country first (nearest home), then
%% anywhere. A local prefix match is only the fallback.
near_home(Name) ->
    case home() of
        {ok, #{country := Country} = Home} ->
            case {search(Name, Country), search(Name, undefined)} of
                {{ok, Local}, {ok, World}} -> choose(Name, Local, World, Home);
                {{error, _} = Err, _} -> Err;
                {_, Err} -> Err
            end;
        Err ->
            Err
    end.

%% Pure: pick from the raw geocoding results.
choose(Name, Local, World, Home) ->
    Exact = fun(Rs) -> [R || R <- Rs, string:equal(maps:get(<<"name">>, R), Name, true)] end,
    case {Exact(Local), Exact(World), Local, World} of
        {[_ | _] = L, _, _, _} -> {ok, nearest([place_of(R) || R <- L], Home)};
        {[], [R | _], _, _} -> {ok, place_of(R)};
        {[], [], [_ | _], _} -> {ok, nearest([place_of(R) || R <- Local], Home)};
        {[], [], [], [R | _]} -> {ok, place_of(R)};
        _ -> {error, not_found}
    end.

search(Name, Country) ->
    Query = [{"name", Name}, {"count", "10"}, {"language", "en"}, {"format", "json"}]
            ++ [{"countryCode", Country} || Country =/= undefined],
    case http_get(?GEO_URL, Query) of
        {ok, #{<<"results">> := Rs}} when is_list(Rs) -> {ok, Rs};
        {ok, _} -> {ok, []};
        Err -> Err
    end.

place_of(R) ->
    Name = maps:get(<<"name">>, R),
    Label = case maps:get(<<"admin1">>, R, null) of
                A when is_binary(A), A =/= Name -> <<Name/binary, ", ", A/binary>>;
                _ -> Name
            end,
    #{name => Label, lat => maps:get(<<"latitude">>, R), lon => maps:get(<<"longitude">>, R),
      country => maps:get(<<"country_code">>, R, undefined)}.

%% The candidate closest to home (flat-earth distance is plenty here).
nearest(Places, #{lat := HLat, lon := HLon}) ->
    D = fun(#{lat := La, lon := Lo}) -> (La - HLat) * (La - HLat) + (Lo - HLon) * (Lo - HLon) end,
    hd(lists:sort(fun(A, B) -> D(A) =< D(B) end, Places)).

%%--------------------------------------------------------------------
%% Forecast
%%--------------------------------------------------------------------

forecast(#{lat := Lat, lon := Lon}) ->
    http_get(?FORECAST_URL,
        [{"latitude", num(Lat)}, {"longitude", num(Lon)},
         {"current", "temperature_2m,apparent_temperature,weather_code"},
         {"daily", "weather_code,temperature_2m_max,temperature_2m_min,"
                   "precipitation_probability_max"},
         {"timezone", "auto"}, {"forecast_days", integer_to_list(?DAYS)}]).

num(N) -> float_to_list(float(N), [{decimals, 4}, compact]).

http_get(Url, Query) ->
    Full = iolist_to_binary([Url, "?", uri_string:compose_query(Query)]),
    try hackney:request(get, Full, [], <<>>, ?HTTP_OPTS) of
        {ok, 200, _, Body} -> {ok, json:decode(Body)};
        {ok, Status, _, _} -> {error, {http, Status}};
        {error, Reason} -> {error, Reason}
    catch
        Class:Reason -> {error, {Class, Reason}}
    end.

today() ->
    {Date, _} = calendar:local_time(),
    Date.

%%--------------------------------------------------------------------
%% Wording (pure)
%%--------------------------------------------------------------------

%% Which day of the forecast is meant: 0 = today, or `week'.
-spec day_offset(binary() | undefined, calendar:date()) -> non_neg_integer() | week.
day_offset(undefined, _Today) -> 0;
day_offset(Day, Today) ->
    D = string:lowercase(string:trim(Day)),
    Weekdays = [<<"monday">>, <<"tuesday">>, <<"wednesday">>, <<"thursday">>,
                <<"friday">>, <<"saturday">>, <<"sunday">>],
    case D of
        <<"today">> -> 0;
        <<"now">> -> 0;
        <<"tonight">> -> 0;
        <<"tomorrow">> -> 1;
        <<"day after tomorrow">> -> 2;
        <<"week">> -> week;
        <<"this week">> -> week;
        <<"next week">> -> week;
        _ ->
            case [N || {W, N} <- lists:zip(Weekdays, lists:seq(1, 7)),
                       binary:match(D, binary:part(W, 0, 3)) =/= nomatch] of
                [Wanted | _] -> (Wanted - calendar:day_of_the_week(Today) + 7) rem 7;
                [] ->
                    case parse_date(D) of
                        none ->
                            0;
                        Date ->
                            Ahead = calendar:date_to_gregorian_days(Date)
                                    - calendar:date_to_gregorian_days(Today),
                            case Ahead >= 0 andalso Ahead < ?DAYS of
                                true -> Ahead;
                                false -> 0
                            end
                    end
            end
    end.

parse_date(<<Y:4/binary, "-", M:2/binary, "-", D:2/binary, _/binary>>) ->
    try {binary_to_integer(Y), binary_to_integer(M), binary_to_integer(D)} of
        Date -> case calendar:valid_date(Date) of true -> Date; false -> none end
    catch error:badarg -> none
    end;
parse_date(_) ->
    none.

%% The reply, from the decoded forecast.
-spec report(map(), map(), binary() | undefined, calendar:date()) -> binary().
%% Offsets count from the forecast's own first day, which is "today" where
%% the place is: late on Saturday in Brisbane it is still Friday in London.
report(#{name := Name}, Forecast, Day, Today) ->
    Daily = maps:get(<<"daily">>, Forecast),
    Days = length(maps:get(<<"time">>, Daily)),
    LocalToday = case date_at(Daily, 0) of
                     none -> Today;
                     D -> D
                 end,
    case day_offset(Day, LocalToday) of
        week ->
            Lines = [["  ", day_line(Daily, I)] || I <- lists:seq(0, Days - 1)],
            iolist_to_binary([Name, ", the next ", integer_to_list(Days), " days:\n",
                              lists:join("\n", Lines)]);
        0 ->
            Now = case maps:get(<<"current">>, Forecast, undefined) of
                      #{<<"temperature_2m">> := T, <<"weather_code">> := C} = Cur ->
                          ["Now ", deg(T), feels(T, maps:get(<<"apparent_temperature">>, Cur, T)),
                           ", ", describe(C), ". "];
                      _ -> []
                  end,
            iolist_to_binary([Name, ": ", Now, "Today ", summary(Daily, 0), "."]);
        N when N < Days ->
            iolist_to_binary([Name, ", ", when_(N, Daily), ": ", summary(Daily, N), "."]);
        _ ->
            iolist_to_binary([Name, ": the forecast only goes ", integer_to_list(Days),
                              " days ahead."])
    end.

day_line(Daily, I) ->
    [weekday(date_at(Daily, I)), " ", short_date(date_at(Daily, I)), ": ", summary(Daily, I)].

summary(Daily, I) ->
    [describe(at(Daily, <<"weather_code">>, I)), ", ",
     deg(at(Daily, <<"temperature_2m_min">>, I)), " to ", deg(at(Daily, <<"temperature_2m_max">>, I)),
     rain(at(Daily, <<"precipitation_probability_max">>, I))].

when_(1, Daily) -> ["tomorrow (", weekday(date_at(Daily, 1)), " ", short_date(date_at(Daily, 1)), ")"];
when_(N, Daily) -> [weekday(date_at(Daily, N)), " ", short_date(date_at(Daily, N))].

rain(P) when is_number(P), P > 0 -> [", ", integer_to_list(round(P)), "% chance of rain"];
rain(_) -> [].

feels(T, A) when is_number(A), abs(A - T) >= 2 -> [" (feels like ", deg(A), ")"];
feels(_, _) -> [].

deg(T) when is_number(T) -> [integer_to_list(round(T)), <<"°C"/utf8>>];
deg(_) -> "?".

at(Daily, Key, I) ->
    case maps:get(Key, Daily, undefined) of
        L when is_list(L), length(L) > I -> lists:nth(I + 1, L);
        _ -> null
    end.

date_at(Daily, I) -> parse_date(at(Daily, <<"time">>, I)).

weekday(none) -> "";
weekday(Date) ->
    element(calendar:day_of_the_week(Date),
            {"Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"}).

short_date(none) -> "";
short_date({_, M, D}) ->
    [integer_to_list(D), " ",
     element(M, {"Jan", "Feb", "Mar", "Apr", "May", "Jun",
                 "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"})].

%% WMO weather interpretation codes, as Open-Meteo reports them.
describe(0) -> "clear";
describe(1) -> "mostly clear";
describe(2) -> "partly cloudy";
describe(3) -> "overcast";
describe(C) when C =:= 45; C =:= 48 -> "foggy";
describe(C) when C >= 51, C =< 57 -> "drizzle";
describe(61) -> "light rain";
describe(63) -> "rain";
describe(65) -> "heavy rain";
describe(C) when C =:= 66; C =:= 67 -> "freezing rain";
describe(C) when C >= 71, C =< 77 -> "snow";
describe(80) -> "light showers";
describe(81) -> "showers";
describe(82) -> "heavy showers";
describe(C) when C =:= 85; C =:= 86 -> "snow showers";
describe(95) -> "thunderstorms";
describe(C) when C =:= 96; C =:= 99 -> "thunderstorms with hail";
describe(_) -> "unsettled".
