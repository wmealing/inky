-module(car_history).

%% The car's 12V battery over time: every car session's reading, one line
%% each in data/car_battery.log ("Unix,Volts,p|r"; the car `history_file'
%% setting overrides the path), and /car graph's chart of it.
%%
%% The chart is text, so it goes as {reply_pre, _} and stays within the
%% 50 columns Telegram Desktop shows unwrapped. It plots parked readings
%% only: the battery at rest is what says whether it's failing, and a
%% drive's 13.5-14.5V (the DC-DC converter charging it) would squash the
%% scale. Each column is the lowest reading in its slice of time, so a dip
%% isn't averaged away. A row of `-' marks the battery_low threshold, which
%% is always in range, so a healthy battery shows its margin over it. Rows
%% are 0.1, 0.2, 0.3, 0.5 or 1V apart, the finest that fits, counted from
%% the threshold, so it sits on a row and every label is the voltage its
%% row stands for.
%%
%% A reading every 10 minutes parked is about 3KB a day, and one a minute
%% while driving. Past ?MAX_BYTES (2MB, over a year of it) the older half
%% is dropped.

-export([record/2, chart/2]).
%% Pure, or given the path, for tests.
-export([record/3, prune/2, read/1, parse/1, render/4]).

-define(WIDTH, 40).
-define(HEIGHT, 8).
-define(STEPS, [0.1, 0.2, 0.3, 0.5, 1.0, 2.0]).
-define(MAX_BYTES, 2000000).

-spec record(integer(), car:snap()) -> ok.
record(At, Snap) ->
    record(path(), At, Snap).

%% A failure to write never fails the reading.
-spec record(file:filename(), integer(), car:snap()) -> ok.
record(Path, At, #{voltage := V, running := Running}) ->
    Line = io_lib:format("~b,~.2f,~s~n", [At, float(V), case Running of true -> "r"; false -> "p" end]),
    case filelib:ensure_dir(Path) of
        ok ->
            _ = file:write_file(Path, Line, [append]),
            prune(Path, ?MAX_BYTES);
        _ ->
            ok
    end,
    ok.

%% Over `Max' bytes, keep the newer half of the lines. Written aside and
%% renamed over, so a crash part way leaves the old file whole.
-spec prune(file:filename(), pos_integer()) -> ok.
prune(Path, Max) ->
    case filelib:file_size(Path) > Max of
        false -> ok;
        true ->
            {ok, Bin} = file:read_file(Path),
            Lines = binary:split(Bin, <<"\n">>, [global, trim_all]),
            Keep = lists:nthtail(length(Lines) div 2, Lines),
            Tmp = Path ++ ".tmp",
            ok = file:write_file(Tmp, [[L, $\n] || L <- Keep]),
            ok = file:rename(Tmp, Path)
    end.

%% The last `Days' days, ending now.
-spec chart(number(), integer()) -> binary().
chart(Days, Now) ->
    render(read(path()), Now - round(Days * 86400), Now, inky_env:get([car, low_voltage], 12.2)).

path() ->
    inky_env:get([car, history_file], filename:join(track:data_dir(), "car_battery.log")).

-spec read(file:filename()) -> [{integer(), float(), boolean()}].
read(Path) ->
    case file:read_file(Path) of
        {ok, Bin} -> parse(Bin);
        {error, _} -> []
    end.

%% Lines that don't parse (a write cut short) are skipped.
-spec parse(binary()) -> [{integer(), float(), boolean()}].
parse(Bin) ->
    lists:flatmap(fun(Line) ->
                          try
                              [A, V, R] = binary:split(Line, <<",">>, [global]),
                              true = R =:= <<"p">> orelse R =:= <<"r">>,
                              [{binary_to_integer(A), binary_to_float(V), R =:= <<"r">>}]
                          catch error:_ -> []
                          end
                  end, binary:split(Bin, <<"\n">>, [global, trim_all])).

-spec render([{integer(), float(), boolean()}], integer(), integer(), number()) -> binary().
render(Samples, From, To, Low) ->
    In = [S || {At, _, _} = S <- Samples, At >= From, At =< To],
    case [{At, V} || {At, V, false} <- In] of
        [] ->
            iolist_to_binary(["No parked 12V readings in that time",
                              case In of [] -> ""; _ -> " (only while running)" end,
                              ". The car is read every 10 minutes when it's parked here."]);
        Parked ->
            Running = length(In) - length(Parked),
            iolist_to_binary([plot(Parked, From, To, Low), "\n",
                              summary(In, Parked, Running)])
    end.

plot(Parked, From, To, Low) ->
    Cols = columns(Parked, From, To),
    Vs = [V || {_, V} <- Parked],
    {Lo, Step} = scale(lists:min(Vs), lists:max(Vs), Low),
    Hi = Lo + (?HEIGHT - 1) * Step,
    Row = fun(V) -> round((Hi - V) / Step) end,
    LowRow = Row(Low),
    Lines = [[io_lib:format("~5.1f|", [Hi - R * Step]),
              [cell(maps:get(C, Cols, undefined), R, LowRow, Row) || C <- lists:seq(0, ?WIDTH - 1)]]
             || R <- lists:seq(0, ?HEIGHT - 1)],
    Left = clock(From),
    Right = clock(To),
    Gap = max(1, ?WIDTH + 1 - length(Left) - length(Right)),
    [lists:join("\n", Lines), "\n",
     "     +", lists:duplicate(?WIDTH, $-), "\n",
     "      ", Left, lists:duplicate(Gap, $\s), Right].

%% The bottom row and the finest step from ?STEPS whose ?HEIGHT rows,
%% counted in whole steps from Low, cover Min..Max and Low. The epsilons
%% keep float error (1.0 / 0.2 as 4.999...) from costing a row.
-spec scale(float(), float(), number()) -> {float(), float()}.
scale(Min, Max, Low) ->
    Fits = [{Bottom, S} || S <- ?STEPS,
                           Bottom <- [Low - max(0, ceil((Low - Min) / S - 1.0e-6)) * S],
                           Bottom + (?HEIGHT - 1) * S >= max(Max, Low) - 1.0e-6],
    case Fits of
        [Best | _] -> Best;
        [] -> {float(Min), (Max - Min) / (?HEIGHT - 1)}
    end.

cell(undefined, R, R, _Row) -> $-;
cell(undefined, _R, _LowRow, _Row) -> $\s;
cell(V, R, LowRow, Row) ->
    case Row(V) of
        R -> $*;
        _ when R =:= LowRow -> $-;
        _ -> $\s
    end.

%% Column => the lowest reading in it.
columns(Parked, From, To) ->
    Span = max(1, To - From + 1),
    lists:foldl(fun({At, V}, Acc) ->
                        C = min(?WIDTH - 1, (At - From) * ?WIDTH div Span),
                        maps:update_with(C, fun(Old) -> min(Old, V) end, V, Acc)
                end, #{}, Parked).

%% "Now" is the newest reading of all, saying so if the car was running.
summary(In, Parked, Running) ->
    {LastAt, Last, LastRunning} = lists:last(lists:keysort(1, In)),
    {MinAt, Min} = hd(lists:keysort(2, Parked)),
    io_lib:format("Now    ~.2fV  ~s~s~nLowest ~.2fV  ~s~n~b reading~s parked~s",
                  [Last, clock(LastAt), case LastRunning of true -> " running"; false -> "" end,
                   Min, clock(MinAt), length(Parked),
                   case length(Parked) of 1 -> ""; _ -> "s" end,
                   case Running of
                       0 -> "";
                       N -> io_lib:format(", ~b running (not shown)", [N])
                   end]).

%% "14 Nov 02:19"
clock(At) ->
    {{_, Mo, D}, {H, Mi, _}} = calendar:system_time_to_local_time(At, second),
    lists:flatten(io_lib:format("~b ~s ~2..0b:~2..0b",
                                [D, element(Mo, {"Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul",
                                                 "Aug", "Sep", "Oct", "Nov", "Dec"}), H, Mi])).
