-module(car_command).

%% /car: the car from chat, answered in inky:routes/0 before the model.
%%
%%   /car          what the car sensor last read, and setup help if needed
%%   /car now      read it now rather than at the next due time
%%   /car setup    how to set it up, with the OBD dongles /bluetooth has heard
%%   /car graph    the 12V battery over the last 2 days; /car graph 7 for a week

-export([handle/2]).
%% Pure, for tests.
-export([dongle_name/1, graph_days/1]).

handle(Text, _Ctx) ->
    case re:run(string:trim(Text), "^/car(?:@\\S+)?(?:\\s+(.*))?$",
                [caseless, unicode, dotall, {capture, all_but_first, binary}]) of
        {match, []} -> {reply, status()};
        {match, [Args]} ->
            case string:lowercase(string:trim(Args)) of
                W when W =:= <<"status">>; W =:= <<>> -> {reply, status()};
                W when W =:= <<"now">>; W =:= <<"read">> -> {reply, read_now()};
                W when W =:= <<"setup">>; W =:= <<"help">> -> {reply, setup()};
                W ->
                    case graph_days(W) of
                        {ok, Days} -> graph(Days);
                        error -> {reply, iolist_to_binary(["I don't know \"/car ", Args,
                                                           "\". Try /car, /car now, /car graph or /car setup."])}
                    end
            end;
        nomatch -> pass
    end.

status() ->
    case car:configured() of
        false -> setup();
        true ->
            case inky_sensor_server:read(car_sensor) of
                #{error := not_running} -> <<"The car sensor isn't running.">>;
                #{text := T} -> iolist_to_binary([T, schedule()]);
                _ -> <<"The car hasn't been read yet.">>
            end
    end.

%% A session can take most of a minute; the answer comes on the next /car.
read_now() ->
    case car:configured() of
        false -> setup();
        true ->
            car_sensor:read_now(),
            <<"Reading the car now; it takes up to a minute. Ask /car again shortly.">>
    end.

%% A text chart, so monospace (car_history).
graph(Days) ->
    case car:configured() of
        false -> {reply, setup()};
        true -> {reply_pre, car_history:chart(Days, erlang:system_time(second))}
    end.

%% "graph", "graph 7", "chart 7 days": the days to show (2 if not said, 365 at most).
-spec graph_days(binary()) -> {ok, pos_integer()} | error.
graph_days(W) ->
    case re:run(W, "^(?:graph|chart|history)(?:\\s+(\\d{1,3})\\s*(?:d|days?)?)?$",
                [{capture, all_but_first, binary}]) of
        {match, []} -> {ok, 2};
        {match, [N]} -> {ok, min(365, max(1, binary_to_integer(N)))};
        nomatch -> error
    end.

schedule() ->
    "\n\nThe car is read every minute while it's running, every 10 minutes parked, and as "
    "soon as the dongle is heard again after being away.".

setup() ->
    Heard = case track_bt:last_scan() of
                {ok, _At, Rows} ->
                    [{N, M} || #{mac := M, name := N} <- Rows, is_binary(N), dongle_name(N)];
                _ -> []
            end,
    Found = case Heard of
                [] -> "Turn the car on (READY) near the NUC; /bluetooth then lists the dongle "
                      "(often named OBDII, V-LINK, Vgate or OBDLink). ";
                _ -> ["Heard ", lists:join(", ", [[N, " (", M, ")"] || {N, M} <- Heard]), ". "]
            end,
    Mac = case Heard of
              [{_, M} | _] -> M;
              [] -> "<its MAC>"
          end,
    iolist_to_binary(["To set up the car:\n", Found,
                      "In config/sys.config, in the inky section, add\n  {car, [{mac, \"", Mac,
                      "\"}]}\nand deploy. If it then refuses connections, pair it once with the car "
                      "on: bluetoothctl, then \"pair ", Mac, "\" (PIN 1234 or 0000) and \"trust ",
                      Mac, "\"."]).

%% Names OBD-II Bluetooth dongles go by.
-spec dongle_name(binary()) -> boolean().
dongle_name(Name) ->
    re:run(Name, "obd|odb|elm ?327|v-?link|vgate|icar|veepeak|konnwei|carista|vlinker|kiwi|bafx",
           [caseless]) =/= nomatch.
