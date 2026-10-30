-module(reminder_time).

%% When a reminder is for: a time phrase read forwards from now.
%%
%%   in 20 minutes / in an hour / in half an hour / in 1 hour 30 minutes
%%   at 7pm / 7:30am / 19:30 / at 8         (the next one: tomorrow if past)
%%   tomorrow / tonight / friday / next monday / 3/11 / 2026-11-03
%%   tomorrow at 7pm / at 9am on friday / tomorrow morning / friday evening
%%
%% fact_time reads phrases about the past, where a bare "7pm" means that
%% day even if it has gone; a reminder always means the next 7pm, so it has
%% its own reader. Anything not understood is an error rather than a guess:
%% a reminder at the wrong time is worse than being asked again.
%%
%% Defaults: a day with no time is 9am; morning 9, afternoon 3pm, evening
%% 7pm, tonight 9pm. A bare hour ("at 8") is the next 8 o'clock, or with a
%% day, before 7 means pm ("tomorrow at 3" is 3pm).

-export([parse/2]).

-define(MINUTE, 60).
-define(HOUR, 3600).
-define(DAY, 86400).
-define(DEFAULT_HOUR, 9).

-spec parse(binary(), integer()) -> {ok, integer()} | {error, unknown | past}.
parse(Text, Now) ->
    Words = words(Text),
    try
        case Words of
            [<<"in">> | Rest] when Rest =/= [] ->
                %% "in 20 minutes", but also "in the morning".
                try {ok, Now + duration(Rest)}
                catch _:_ -> moment(collect(Words, #{}), Now)
                end;
            [_ | _] -> moment(collect(Words, #{}), Now);
            [] -> {error, unknown}
        end
    catch
        throw:past -> {error, past};
        _:_ -> {error, unknown}
    end.

words(Text) ->
    Clean = re:replace(string:lowercase(Text), "[^a-z0-9:/\\- ]", " ", [global, {return, binary}]),
    [W || W <- binary:split(Clean, <<" ">>, [global, trim_all]), W =/= <<"the">>].

%%--------------------------------------------------------------------
%% "in ..."
%%--------------------------------------------------------------------

duration([<<"half">>, <<"an">>, <<"hour">>]) -> 30 * ?MINUTE;
duration([<<"half">>, <<"a">>, <<"day">>]) -> 12 * ?HOUR;
duration([<<"a">>, <<"few">> | Rest]) -> duration([<<"few">> | Rest]);
duration(Words) -> duration(Words, 0).

duration([], Total) when Total > 0 -> Total;
duration([<<"and">> | Rest], Total) -> duration(Rest, Total);
duration([N, Unit | Rest], Total) ->
    duration(Rest, Total + amount(N) * unit(Unit)).

amount(<<"a">>) -> 1;
amount(<<"an">>) -> 1;
amount(<<"one">>) -> 1;
amount(<<"two">>) -> 2;
amount(<<"few">>) -> 3;
amount(N) -> binary_to_integer(N).

unit(U) when U =:= <<"sec">>; U =:= <<"secs">>; U =:= <<"second">>; U =:= <<"seconds">> -> 1;
unit(U) when U =:= <<"min">>; U =:= <<"mins">>; U =:= <<"minute">>; U =:= <<"minutes">> -> ?MINUTE;
unit(U) when U =:= <<"hr">>; U =:= <<"hrs">>; U =:= <<"hour">>; U =:= <<"hours">> -> ?HOUR;
unit(U) when U =:= <<"day">>; U =:= <<"days">> -> ?DAY;
unit(U) when U =:= <<"week">>; U =:= <<"weeks">> -> 7 * ?DAY.

%%--------------------------------------------------------------------
%% A day and/or a time, in either order
%%--------------------------------------------------------------------

%% Every word must be understood; collects #{day, time, part}.
collect([], Acc) -> Acc;
collect([W | Rest], Acc) when W =:= <<"at">>; W =:= <<"on">>; W =:= <<"by">>;
                              W =:= <<"this">>; W =:= <<"next">>; W =:= <<"in">> ->
    collect(Rest, Acc);
collect([<<"today">> | Rest], Acc) -> collect(Rest, Acc#{day => {offset, 0}});
collect([<<"tomorrow">> | Rest], Acc) -> collect(Rest, Acc#{day => {offset, 1}});
collect([<<"tonight">> | Rest], Acc) -> collect(Rest, Acc#{day => {offset, 0}, part => night});
collect([P | Rest], Acc) when P =:= <<"morning">>; P =:= <<"afternoon">>;
                              P =:= <<"evening">>; P =:= <<"night">> ->
    collect(Rest, Acc#{part => binary_to_atom(P)});
collect([N | Rest], Acc) when N =:= <<"noon">>; N =:= <<"midday">> ->
    collect(Rest, Acc#{time => {12, 0}});
collect([<<"midnight">> | Rest], Acc) ->
    collect(Rest, Acc#{time => {0, 0}, day => maps:get(day, Acc, {offset, 1})});
collect([W | Rest], Acc) ->
    case {weekday(W), date(W), clock(W)} of
        {D, _, _} when is_integer(D) -> collect(Rest, Acc#{day => {weekday, D}});
        {_, {_, _, _} = Date, _} -> collect(Rest, Acc#{day => {date, Date}});
        {_, _, {H, M, Exact}} -> collect(Rest, Acc#{time => {H, M}, exact => Exact});
        _ -> throw(unknown)
    end.

%% 7pm, 7:30am, 19:30, or a bare hour ("at 8"). Exact = it said am/pm or
%% used 24h; a bare 1..12 is resolved later.
clock(W) ->
    case re:run(W, "^(\\d{1,2})(?::(\\d{2}))?(am|pm)?$", [{capture, all_but_first, binary}]) of
        {match, [H | More]} ->
            Hour = binary_to_integer(H),
            {Min, Mer} = case More of
                             [] -> {0, <<>>};
                             [<<>>] -> {0, <<>>};
                             [M] -> {binary_to_integer(M), <<>>};
                             [<<>>, X] -> {0, X};
                             [M, X] -> {binary_to_integer(M), X}
                         end,
            true = Min < 60,
            case Mer of
                <<"am">> when Hour >= 1, Hour =< 12 -> {Hour rem 12, Min, true};
                <<"pm">> when Hour >= 1, Hour =< 12 -> {Hour rem 12 + 12, Min, true};
                <<>> when Hour >= 13, Hour =< 23; Hour =:= 0 -> {Hour, Min, true};
                <<>> when Hour >= 1, Hour =< 12 -> {Hour, Min, false}
            end;
        nomatch ->
            undefined
    end.

%% 2026-11-03, or day first: 3/11, 3/11/2026.
date(<<Y:4/binary, "-", M:2/binary, "-", D:2/binary>>) ->
    {binary_to_integer(Y), binary_to_integer(M), binary_to_integer(D)};
date(W) ->
    case re:run(W, "^(\\d{1,2})/(\\d{1,2})(?:/(\\d{2,4}))?$", [{capture, all_but_first, binary}]) of
        {match, [D, M]} -> {year, binary_to_integer(M), binary_to_integer(D)};
        {match, [D, M, Y]} ->
            Year = case binary_to_integer(Y) of Yr when Yr < 100 -> 2000 + Yr; Yr -> Yr end,
            {Year, binary_to_integer(M), binary_to_integer(D)};
        nomatch -> undefined
    end.

weekday(W) ->
    Days = [{<<"mon">>, 1}, {<<"tue">>, 2}, {<<"wed">>, 3}, {<<"thu">>, 4},
            {<<"fri">>, 5}, {<<"sat">>, 6}, {<<"sun">>, 7}],
    Names = [<<"monday">>, <<"tuesday">>, <<"wednesday">>, <<"thursday">>, <<"friday">>,
             <<"saturday">>, <<"sunday">>, <<"mon">>, <<"tue">>, <<"tues">>, <<"wed">>,
             <<"thu">>, <<"thur">>, <<"thurs">>, <<"fri">>, <<"sat">>, <<"sun">>],
    case lists:member(W, Names) of
        true -> proplists:get_value(binary:part(W, 0, 3), Days);
        false -> undefined
    end.

%%--------------------------------------------------------------------
%% Putting it together
%%--------------------------------------------------------------------

moment(Spec, _Now) when map_size(Spec) =:= 0 ->
    {error, unknown};
moment(Spec, Now) ->
    {Today, _} = calendar:system_time_to_local_time(Now, second),
    Part = maps:get(part, Spec, undefined),
    case maps:find(day, Spec) of
        error ->
            %% No day: the next time it comes round.
            Candidates = [at(Today, T) || T <- times(Spec, Part, none)]
                         ++ [at(next_day(Today, 1), T) || T <- times(Spec, Part, none)],
            case [E || E <- Candidates, E > Now] of
                [] -> {error, past};
                Future -> {ok, lists:min(Future)}
            end;
        {ok, Day} ->
            Date = day(Day, Today),
            [T | _] = times(Spec, Part, day),
            Epoch = at(Date, T),
            case Epoch > Now of
                true -> {ok, Epoch};
                false -> throw(past)
            end
    end.

%% The candidate times of day, earliest-meant first.
times(#{time := {H, M}, exact := true}, _Part, _) -> [{H, M}];
times(#{time := {H, M}}, Part, _) when Part =:= afternoon; Part =:= evening; Part =:= night ->
    [{H rem 12 + 12, M}];
times(#{time := {H, M}}, morning, _) -> [{H rem 12, M}];
times(#{time := {H, M}}, _Part, day) when H < 7 -> [{H + 12, M}];   %% "tomorrow at 3"
times(#{time := {H, M}}, _Part, day) -> [{H, M}];
times(#{time := {12, M}}, _Part, none) -> [{12, M}, {0, M}];
times(#{time := {H, M}}, _Part, none) -> [{H, M}, {H + 12, M}];       %% "at 8": next 8 o'clock
times(#{time := {H, M}}, _Part, _) -> [{H, M}];
times(_Spec, Part, _) -> [{part_hour(Part), 0}].

part_hour(morning) -> 9;
part_hour(afternoon) -> 15;
part_hour(evening) -> 19;
part_hour(night) -> 21;
part_hour(undefined) -> ?DEFAULT_HOUR.

day({offset, N}, Today) -> next_day(Today, N);
day({weekday, D}, Today) ->
    %% The next one, never today: "friday" said on a Friday means next week.
    Ahead = case (D - calendar:day_of_the_week(Today) + 7) rem 7 of 0 -> 7; A -> A end,
    next_day(Today, Ahead);
day({date, {year, M, D}}, {Y, _, _} = Today) ->
    %% No year: this year's, or next year's if that has passed.
    case calendar:valid_date(Y, M, D) andalso {Y, M, D} >= Today of
        true -> {Y, M, D};
        false -> valid({Y + 1, M, D})
    end;
day({date, Date}, _Today) ->
    valid(Date).

valid(Date) ->
    true = calendar:valid_date(Date),
    Date.

next_day(Date, N) ->
    calendar:gregorian_days_to_date(calendar:date_to_gregorian_days(Date) + N).

%% Local wall-clock time to epoch seconds.
at(Date, {H, M}) ->
    [Universal | _] = calendar:local_time_to_universal_time_dst({Date, {H, M, 0}}),
    calendar:datetime_to_gregorian_seconds(Universal) - 62167219200.
