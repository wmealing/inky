-module(crash_chart).

%% The picture /crashes sends: crash_log's entries and the processes' state
%% now, drawn with inky_png as one PNG of three panels.
%%
%%   over time    crashes (red) and sensor read failures (amber) in 48
%%                slices of the window, stacked
%%   by process   the ten that went down most in the window, with their
%%                count and how long ago the last one was
%%   now          every process under inky_sup: green running, amber a
%%                sensor whose reads are failing (or too busy to say),
%%                red not running
%%
%% render/4 is pure: the caller gathers the entries and the status rows.

-export([render/4, caption/3]).

-define(W, 800).
-define(MARGIN, 20).
-define(SLICES, 48).
-define(PLOT_H, 180).
-define(TOP, 10).
-define(ROW, 26).
-define(S, 2).            %% text scale: 12px a character

-define(BG, {250, 250, 250}).
-define(INK, {33, 33, 33}).
-define(DIM, {120, 120, 120}).
-define(GRID, {222, 222, 222}).
-define(RED, {214, 69, 65}).
-define(AMBER, {232, 160, 20}).
-define(GREEN, {46, 160, 67}).

-type status() :: {Name :: binary(), up | failing | busy | down, Note :: binary()}.
-export_type([status/0]).

%% Entries for the window From..To (others are ignored), and the status rows.
-spec render([crash_log:entry()], integer(), integer(), [status()]) -> binary().
render(Entries0, From, To, Status) ->
    Entries = [E || #{at := At} = E <- Entries0, At >= From, At =< To],
    Crashes = [E || E <- Entries, crash_log:is_crash(E)],
    Top = lists:sublist(crash_log:by_child(Entries), ?TOP),
    StatusRows = (length(Status) + 1) div 2,
    H = ?MARGIN + 60                                  %% title
        + 40 + ?PLOT_H + 40                           %% over time
        + 40 + max(1, length(Top)) * ?ROW + 10        %% by process
        + 40 + max(1, StatusRows) * ?ROW + ?MARGIN,   %% now
    C0 = inky_png:new(?W, H, ?BG),
    C1 = title(C0, From, To, length(Crashes), length(Entries) - length(Crashes)),
    {C2, Y2} = over_time(C1, ?MARGIN + 60, Entries, From, To),
    {C3, Y3} = by_process(C2, Y2, Top, To),
    C4 = now_panel(C3, Y3, Status),
    inky_png:encode(C4).

%% The message under the picture: the totals and the newest crash.
-spec caption([crash_log:entry()], integer(), integer()) -> binary().
caption(Entries0, From, To) ->
    Entries = [E || #{at := At} = E <- Entries0, At >= From, At =< To],
    Crashes = [E || E <- Entries, crash_log:is_crash(E)],
    Totals = io_lib:format("~b crash~s and ~b sensor read failure~s in the last ~s.",
                           [length(Crashes), plural(length(Crashes), "es"),
                            length(Entries) - length(Crashes),
                            plural(length(Entries) - length(Crashes), "s"),
                            span(To - From)]),
    Last = case lists:reverse(lists:keysort(1, [{At, E} || #{at := At} = E <- Crashes])) of
               [] -> [];
               [{At, #{child := C, sup := S, kind := K, reason := R}} | _] ->
                   ["\nLast: ", C, " (", K, " under ", S, ") ", inky_fmt:duration(To - At),
                    " ago: ", R]
           end,
    string:slice(unicode:characters_to_binary([Totals, Last]), 0, 1000).

plural(1, _) -> "";
plural(_, S) -> S.

%% "2 days", "1 hour", "30 minutes": whole units, the largest that fits.
span(Secs) ->
    case [{N, U} || {Size, U} <- [{86400, "day"}, {3600, "hour"}, {60, "minute"}],
                    Secs >= Size, Secs rem Size =:= 0, N <- [Secs div Size]] of
        [{1, U} | _] -> ["1 ", U];
        [{N, U} | _] -> [integer_to_list(N), " ", U, "s"];
        [] -> inky_fmt:duration(Secs)
    end.

%%--------------------------------------------------------------------

title(C, From, To, Crashes, Fails) ->
    C1 = inky_png:text(C, ?MARGIN, ?MARGIN, 3, ?INK,
                       ["inky processes, last ", span(To - From)]),
    inky_png:text(C1, ?MARGIN, ?MARGIN + 34, ?S, ?DIM,
                  io_lib:format("~s to ~s: ~b crashes, ~b read failures",
                                [clock(From), clock(To), Crashes, Fails])).

over_time(C, Y, Entries, From, To) ->
    Slice = (To - From) div ?SLICES,
    C1 = heading(C, Y, ["Over time, per ", span(Slice)]),
    C2 = legend(C1, Y),
    Counts = crash_log:buckets(Entries, From, To, ?SLICES),
    Max = lists:max([1 | [A + B || {A, B} <- Counts]]),
    Top = Y + 40,
    Left = ?MARGIN + 50,
    PlotW = ?W - ?MARGIN - Left,
    Base = Top + ?PLOT_H,
    Step = PlotW div ?SLICES,
    %% Axis labels and gridlines at 0, half and the most.
    Ticks = lists:usort([0, Max div 2, Max]),
    C3 = lists:foldl(fun(T, A) ->
                             Ty = Base - T * ?PLOT_H div Max,
                             A1 = inky_png:rect(A, Left, Ty, PlotW, 1, ?GRID),
                             Label = integer_to_list(T),
                             inky_png:text(A1, Left - 8 - inky_png:text_width(Label, ?S), Ty - 7,
                                           ?S, ?DIM, Label)
                     end, C2, Ticks),
    C4 = lists:foldl(fun({I, {Crash, Fail}}, A) ->
                             X = Left + I * Step + 1,
                             Hc = Crash * ?PLOT_H div Max,
                             Hf = Fail * ?PLOT_H div Max,
                             A1 = inky_png:rect(A, X, Base - Hc, Step - 2, Hc, ?RED),
                             inky_png:rect(A1, X, Base - Hc - Hf, Step - 2, Hf, ?AMBER)
                     end, C3, lists:zip(lists:seq(0, ?SLICES - 1), Counts)),
    C5 = inky_png:rect(C4, Left, Base, PlotW, 2, ?INK),
    LabelY = Base + 10,
    Mid = From + (To - From) div 2,
    C6 = inky_png:text(C5, Left, LabelY, ?S, ?DIM, clock(From)),
    MidL = clock(Mid),
    C7 = inky_png:text(C6, Left + (PlotW - inky_png:text_width(MidL, ?S)) div 2, LabelY,
                       ?S, ?DIM, MidL),
    EndL = clock(To),
    C8 = inky_png:text(C7, Left + PlotW - inky_png:text_width(EndL, ?S), LabelY, ?S, ?DIM, EndL),
    {C8, Base + 40}.

legend(C, Y) ->
    X1 = ?W - ?MARGIN - inky_png:text_width("crash  read failed", ?S) - 32,
    C1 = inky_png:rect(C, X1, Y + 1, 12, 12, ?RED),
    C2 = inky_png:text(C1, X1 + 18, Y, ?S, ?INK, "crash"),
    X2 = X1 + 18 + inky_png:text_width("crash  ", ?S),
    C3 = inky_png:rect(C2, X2, Y + 1, 12, 12, ?AMBER),
    inky_png:text(C3, X2 + 18, Y, ?S, ?INK, "read failed").

by_process(C, Y, Top, Now) ->
    C1 = heading(C, Y, "By process"),
    Y0 = Y + 40,
    case Top of
        [] ->
            {inky_png:text(C1, ?MARGIN, Y0, ?S, ?GREEN, "Nothing went down."), Y0 + ?ROW + 10};
        _ ->
            Max = lists:max([N || {_, _, N, _} <- Top]),
            BarX = ?MARGIN + 17 * 6 * ?S,
            BarMax = 260,
            C2 = lists:foldl(
                   fun({I, {Child, _Sup, N, #{at := At} = Last}}, A) ->
                           Ry = Y0 + I * ?ROW,
                           A1 = inky_png:text(A, ?MARGIN, Ry, ?S, ?INK, fit(Child, 16)),
                           Colour = case crash_log:is_crash(Last) of
                                        true -> ?RED;
                                        false -> ?AMBER
                                    end,
                           Bw = max(2, N * BarMax div Max),
                           A2 = inky_png:rect(A1, BarX, Ry - 2, Bw, 18, Colour),
                           Note = io_lib:format("~b, last ~s ago", [N, inky_fmt:duration(Now - At)]),
                           inky_png:text(A2, BarX + Bw + 10, Ry, ?S, ?DIM, Note)
                   end, C1, lists:zip(lists:seq(0, length(Top) - 1), Top)),
            {C2, Y0 + length(Top) * ?ROW + 10}
    end.

%% Two columns of a dot and the name, with a note when it isn't simply up.
now_panel(C, Y, Status) ->
    C1 = heading(C, Y, "Now"),
    Y0 = Y + 40,
    ColW = (?W - 2 * ?MARGIN) div 2,
    Rows = (length(Status) + 1) div 2,
    lists:foldl(fun({I, {Name, State, Note}}, A) ->
                        X = ?MARGIN + (I div max(1, Rows)) * ColW,
                        Ry = Y0 + (I rem max(1, Rows)) * ?ROW,
                        A1 = inky_png:rect(A, X, Ry, 14, 14, state_colour(State)),
                        Label = case Note of
                                    <<>> -> fit(Name, 26);
                                    _ -> [fit(Name, 16), " ", fit(Note, 9)]
                                end,
                        inky_png:text(A1, X + 22, Ry, ?S, ?INK, Label)
                end, C1, lists:zip(lists:seq(0, length(Status) - 1), Status)).

state_colour(up) -> ?GREEN;
state_colour(down) -> ?RED;
state_colour(_) -> ?AMBER.

heading(C, Y, Text) ->
    C1 = inky_png:text(C, ?MARGIN, Y, ?S, ?INK, Text),
    inky_png:rect(C1, ?MARGIN, Y + 22, ?W - 2 * ?MARGIN, 1, ?GRID).

%% At most N characters, the last one `~' when cut.
fit(Text, N) ->
    T = unicode:characters_to_binary(Text),
    case string:length(T) > N of
        true -> [string:slice(T, 0, N - 1), "~"];
        false -> T
    end.

%% "14 Nov 02:19"
clock(At) ->
    {{_, Mo, D}, {H, Mi, _}} = calendar:system_time_to_local_time(At, second),
    io_lib:format("~b ~s ~2..0b:~2..0b",
                  [D, element(Mo, {"Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul",
                                   "Aug", "Sep", "Oct", "Nov", "Dec"}), H, Mi]).
