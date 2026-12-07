-module(help).

%% The text behind "/help": what the user can ask for and what inky can do.
%% Built from the live registries (sensors, tools, controllers) so a new
%% module shows up here the moment it is added -- nothing to keep in sync.
%% Answered in inky.erl before the model, like /version.

-export([text/0]).

text() ->
    unicode:characters_to_binary(
      ["I take plain-language questions and commands -- just say what you want. "
       "Some of what I know:\n",
       section("Ask me about", ask_lines()),
       section("I can do this (I may ask you to confirm first)", controller_lines()),
       section("Commands", command_lines()),
       "\nI'll also message you on my own when something changes -- e.g. when "
       "a laundry cycle starts or finishes, or a disk fills up."]).

section(_Title, []) -> [];
section(Title, Lines) ->
    ["\n", Title, ":\n", [["  \x{2022} ", L, "\n"] || L <- Lines]].

%% Sensors (polled, cached) plus the read-only tools, minus read_sensor
%% itself, which is just the front end to the sensors already listed.
ask_lines() ->
    Sensors = [sensor_line(M) || M <- safe(fun inky_sensor_sup:sensors/0)],
    Tools = [tool_line(M) || M <- safe(fun inky_tools:all/0), M =/= sensor_tool],
    Sensors ++ Tools.

controller_lines() ->
    [controller_line(M) || M <- safe(fun inky_controllers:all/0)].

command_lines() ->
    [<<"/version -- the build I'm running">>,
     <<"/reload -- re-read configuration">>,
     <<"/clear (or /new) -- forget our conversation and start fresh">>,
     <<"\"remember that X\", \"memories\", \"what do you remember about X\", "
       "\"forget memory 3\" -- things to keep">>,
     <<"\"remind me to X at 7pm\" (or in 20 minutes, tomorrow, on friday at 9am), "
       "\"reminders\", \"cancel reminder 3\" -- reminders">>,
     <<"\"good morning\" (or /morning) -- weather, today's reminders, what happened "
       "while you were away; it also comes by itself each morning">>,
     <<"/todo <what to do> (or \"todo: ...\") -- add to the todo list">>,
     <<"/todo (or \"todos\") -- list what's waiting, numbered">>,
     <<"/todo show 2 (or \"todo 2\") -- one todo in full">>,
     <<"/todo edit 2 <text> (or \"change todo 2 to ...\") -- rewrite a todo">>,
     <<"/todo delete 2 (or /todo rm 2) -- drop a todo">>,
     <<"/todo run -- work through the list; I'll message you the results">>,
     <<"\"list all devices\" (or /devices) -- everything on the network, online or not">>,
     <<"/tv -- the Sony TV: status, setup, on/off, volume, inputs, apps">>,
     <<"/hub -- the Nest Hub: status, setup, say something, volume, play a link">>,
     <<"/car -- the car: 12V battery, last drive, fault codes; /car now, /car graph, /car setup">>,
     <<"/crashes -- how often my processes crashed, as a picture; /crashes 7 for a week">>,
     <<"/stats -- the NUC's uptime, load, memory and disk, my processes, and crashes">>,
     <<"/plug -- the smart plugs: status and power draw, /plug <name> on|off "
       "(or \"turn off the <name>\")">>,
     <<"/remote -- buttons for everything I can switch: TV, Nest Hub, plugs, washer/dryer">>,
     <<"/esp -- the ESP32 nodes: what they hear (/esp heard, /esp scan), GATT reads, probes">>,
     <<"/grill -- the iGrill thermometer: status, setup, set a probe's target (/grill 63)">>,
     <<"/owners -- who owns which device">>,
     <<"\"where is X\", \"X belongs to Y\", \"I am <name>\" -- device ownership">>,
     <<"\"call <device> Sony TV\", \"rename X to Y\" -- name a device">>,
     <<"\"forget device X\" (or /forget X) -- remove a device that's gone for good">>,
     <<"/get <file> (or \"send me learning.md\") -- a file from the NUC to download; "
       "files my answers name get a download button">>,
     <<"/help -- this message">>].

%% Sensors carry name/0 + description/0 directly.
sensor_line(M) ->
    try unicode:characters_to_binary([M:name(), " -- ", M:description()])
    catch _:_ -> atom_to_binary(M) end.

%% Tools keep their description inside the function schema, not a callback.
tool_line(M) ->
    try
        Fn = maps:get(<<"function">>, M:schema(), #{}),
        Name = maps:get(<<"name">>, Fn, atom_to_binary(M)),
        Desc = maps:get(<<"description">>, Fn, <<>>),
        unicode:characters_to_binary([Name, " -- ", Desc])
    catch _:_ -> atom_to_binary(M) end.

controller_line(M) ->
    try
        Acts = [maps:get(name, A) || A <- M:actions()],
        unicode:characters_to_binary([M:name(), " -- ", M:description(),
                                      " (", lists:join(", ", Acts), ")"])
    catch _:_ -> atom_to_binary(M) end.

safe(F) ->
    try F() catch _:_ -> [] end.
