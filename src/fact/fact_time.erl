-module(fact_time).

%% Turn the time phrase a rule found ("next tuesday", "3 days ago",
%% "12/03/2026") into an absolute epoch second, relative to when the message
%% was sent.
%%
%% Everything here is best-effort: `undefined' is a perfectly good answer and
%% the raw phrase is kept in #fact.when_text regardless. Guessing wrong is
%% worse than not guessing, because a wrong when_at silently corrupts every
%% "what did I say last week" query.
%%
%% Dates are read day-first (12/03 is 12 March), matching the local
%% convention. Times resolve in local time, not UTC.

-export([resolve/2, format/1]).

-define(DAY, 86400).
-define(HOUR, 3600).
-define(MINUTE, 60).

%% Nominal hours for phrases that name a part of the day rather than a time.
-define(H_MORNING, 9).
-define(H_MIDDAY, 12).
-define(H_AFTERNOON, 15).
-define(H_EVENING, 19).
-define(H_NIGHT, 21).

-spec resolve(binary(), integer()) -> integer() | undefined.
resolve(Text, SaidAt) when is_binary(Text), is_integer(SaidAt) ->
    Lower = iolist_to_binary(string:lowercase(string:trim(Text))),
    try
        first([fun() -> named_day(Lower, SaidAt) end,
               fun() -> offset(Lower, SaidAt) end,
               fun() -> weekday(Lower, SaidAt) end,
               fun() -> iso_date(Lower) end,
               fun() -> slash_date(Lower, SaidAt) end,
               fun() -> clock(Lower, SaidAt) end])
    catch
        _:_ -> undefined
    end;
resolve(_, _) ->
    undefined.

first([]) -> undefined;
first([F | Rest]) ->
    case F() of
        undefined -> first(Rest);
        V -> V
    end.

-spec format(integer() | undefined) -> binary().
format(undefined) ->
    <<"?">>;
format(Epoch) when is_integer(Epoch) ->
    {{Y, M, D}, {H, Mi, _}} = calendar:system_time_to_local_time(Epoch, second),
    iolist_to_binary(io_lib:format("~4..0b-~2..0b-~2..0b ~2..0b:~2..0b",
                                   [Y, M, D, H, Mi])).

%%--------------------------------------------------------------------
%% today / tomorrow / this morning / last night
%%--------------------------------------------------------------------

named_day(Text, SaidAt) ->
    case day_spec(Text) of
        undefined -> undefined;
        {DayOffset, Hour} -> at_hour(SaidAt + DayOffset * ?DAY, Hour)
    end.

day_spec(<<"today">>)          -> {0, ?H_MIDDAY};
day_spec(<<"now">>)            -> {0, current};
day_spec(<<"tonight">>)        -> {0, ?H_NIGHT};
day_spec(<<"this morning">>)   -> {0, ?H_MORNING};
day_spec(<<"this afternoon">>) -> {0, ?H_AFTERNOON};
day_spec(<<"this evening">>)   -> {0, ?H_EVENING};
day_spec(<<"tomorrow">>)       -> {1, ?H_MIDDAY};
day_spec(<<"tomorrow night">>) -> {1, ?H_NIGHT};
day_spec(<<"yesterday">>)      -> {-1, ?H_MIDDAY};
day_spec(<<"last night">>)     -> {-1, ?H_NIGHT};
day_spec(_)                    -> undefined.

at_hour(Epoch, current) ->
    Epoch;
at_hour(Epoch, Hour) ->
    {Date, _} = calendar:system_time_to_local_time(Epoch, second),
    to_epoch(Date, {Hour, 0, 0}).

%%--------------------------------------------------------------------
%% "3 days ago", "in 2 weeks"
%%--------------------------------------------------------------------

offset(Text, SaidAt) ->
    case re:run(Text, "^(?:in )?(\\d+) ([a-z]+?)s? ?(ago)?$",
                [{capture, all_but_first, binary}]) of
        {match, [NumBin, Unit | Tail]} ->
            case unit_seconds(Unit) of
                undefined ->
                    undefined;
                Secs ->
                    N = binary_to_integer(NumBin),
                    case Tail of
                        [<<"ago">>] -> SaidAt - N * Secs;
                        _ -> SaidAt + N * Secs
                    end
            end;
        _ ->
            undefined
    end.

unit_seconds(<<"second">>)    -> 1;
unit_seconds(<<"minute">>)    -> ?MINUTE;
unit_seconds(<<"hour">>)      -> ?HOUR;
unit_seconds(<<"day">>)       -> ?DAY;
unit_seconds(<<"week">>)      -> 7 * ?DAY;
unit_seconds(<<"fortnight">>) -> 14 * ?DAY;
unit_seconds(<<"month">>)     -> 30 * ?DAY;
unit_seconds(<<"year">>)      -> 365 * ?DAY;
unit_seconds(_)               -> undefined.

%%--------------------------------------------------------------------
%% "next tuesday", "last friday", bare "tuesday"
%%--------------------------------------------------------------------

%% A bare weekday is read as the *next* one, which is how people use it in
%% chat ("I'm going Thursday"). "last tuesday" walks backwards.
weekday(Text, SaidAt) ->
    {Dir, Name} = case binary:split(Text, <<" ">>) of
                      [<<"next">>, N] -> {forward, N};
                      [<<"last">>, N] -> {backward, N};
                      [<<"this">>, N] -> {forward, N};
                      [N] -> {forward, N};
                      _ -> {forward, <<>>}
                  end,
    case day_number(Name) of
        undefined ->
            undefined;
        Target ->
            {Date, _} = calendar:system_time_to_local_time(SaidAt, second),
            Today = calendar:day_of_the_week(Date),
            Delta = case Dir of
                        forward -> shift(Target - Today, 7);
                        backward -> -shift(Today - Target, 7)
                    end,
            at_hour(SaidAt + Delta * ?DAY, ?H_MIDDAY)
    end.

%% Never resolve to "today": a named weekday always means a different day.
shift(0, Period) -> Period;
shift(D, Period) when D < 0 -> D + Period;
shift(D, _Period) -> D.

day_number(<<"monday">>) -> 1;
day_number(<<"mon">>) -> 1;
day_number(<<"tuesday">>) -> 2;
day_number(<<"tue">>) -> 2;
day_number(<<"tues">>) -> 2;
day_number(<<"wednesday">>) -> 3;
day_number(<<"wed">>) -> 3;
day_number(<<"thursday">>) -> 4;
day_number(<<"thu">>) -> 4;
day_number(<<"thur">>) -> 4;
day_number(<<"thurs">>) -> 4;
day_number(<<"friday">>) -> 5;
day_number(<<"fri">>) -> 5;
day_number(<<"saturday">>) -> 6;
day_number(<<"sat">>) -> 6;
day_number(<<"sunday">>) -> 7;
day_number(<<"sun">>) -> 7;
day_number(_) -> undefined.

%%--------------------------------------------------------------------
%% Numeric dates and clock times
%%--------------------------------------------------------------------

iso_date(Text) ->
    case re:run(Text, "^(\\d{4})-(\\d{2})-(\\d{2})$", [{capture, all_but_first, binary}]) of
        {match, [Y, M, D]} -> maybe_date(int(Y), int(M), int(D));
        _ -> undefined
    end.

%% Day-first. A year is optional; without one, assume the year the message
%% was sent in.
slash_date(Text, SaidAt) ->
    case re:run(Text, "^(\\d{1,2})[/-](\\d{1,2})(?:[/-](\\d{2,4}))?$",
                [{capture, all_but_first, binary}]) of
        {match, [D, M]} ->
            {{Y, _, _}, _} = calendar:system_time_to_local_time(SaidAt, second),
            maybe_date(Y, int(M), int(D));
        {match, [D, M, Y]} ->
            maybe_date(full_year(int(Y)), int(M), int(D));
        _ ->
            undefined
    end.

full_year(Y) when Y < 100 -> 2000 + Y;
full_year(Y) -> Y.

maybe_date(Y, M, D) ->
    case calendar:valid_date(Y, M, D) of
        true -> to_epoch({Y, M, D}, {?H_MIDDAY, 0, 0});
        false -> undefined
    end.

%% "3pm", "7:45am", "14:30" -- on the day the message was sent.
clock(Text, SaidAt) ->
    case re:run(Text, "^(\\d{1,2})(?::(\\d{2}))?(am|pm)?$",
                [{capture, all_but_first, binary}]) of
        {match, Groups} ->
            {H0, Mi, Meridiem} = clock_parts(Groups),
            HasColon = binary:match(Text, <<":">>) =/= nomatch,
            case HasColon orelse Meridiem =/= <<>> of
                false -> undefined;   %% a bare "3" is a quantity, not a time
                true -> clock_at(H0, Mi, Meridiem, SaidAt)
            end;
        _ ->
            undefined
    end.

clock_at(H0, Mi, Meridiem, SaidAt) ->
            case to_24h(H0, Meridiem) of
                undefined ->
                    undefined;
                H ->
                    {Date, _} = calendar:system_time_to_local_time(SaidAt, second),
                    to_epoch(Date, {H, Mi, 0})
            end.

clock_parts([H]) -> {int(H), 0, <<>>};
clock_parts([H, <<>>]) -> {int(H), 0, <<>>};
clock_parts([H, M]) -> {int(H), int(M), <<>>};
clock_parts([H, <<>>, Mer]) -> {int(H), 0, Mer};
clock_parts([H, M, Mer]) -> {int(H), int(M), Mer}.

%% A bare number with no am/pm and no colon is not a time -- "3" on its own is
%% a quantity. Only accept it in 24h shape.
to_24h(H, <<"am">>) when H >= 1, H =< 12 -> H rem 12;
to_24h(H, <<"pm">>) when H >= 1, H =< 12 -> (H rem 12) + 12;
to_24h(H, <<>>) when H >= 0, H =< 23 -> H;
to_24h(_, _) -> undefined.

int(B) -> binary_to_integer(B).

%% Local wall-clock time back to epoch seconds. Ambiguous times (the hour
%% that repeats when DST ends) yield a list; take the first.
to_epoch(Date, Time) ->
    case calendar:local_time_to_universal_time_dst({Date, Time}) of
        [] -> undefined;
        [Universal | _] ->
            calendar:datetime_to_gregorian_seconds(Universal) -
                calendar:datetime_to_gregorian_seconds({{1970, 1, 1}, {0, 0, 0}})
    end.
