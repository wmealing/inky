-module(igrill_command).

%% /grill: the iGrill thermometer from chat, answered in inky:routes/0
%% before the model.
%%
%%   /grill                status, what's set up (and how to set up the
%%                         rest), and the commands
%%   /grill 63             set the probe's target (the device's unit)
%%   /grill 145f, 63c      a target in that unit, converted if need be
%%   /grill 2 63           probe 2's target (an iGrill with several)
%%   /grill off, /grill 2 off    clear a target
%%
%% A target is written to the iGrill itself, so its beeper and the Weber
%% app see it too. Typed explicitly, so it acts at once. It only uses the
%% connection the sensor holds: a connect could keep inky waiting 30s.

-export([handle/2]).
%% Pure, for tests.
-export([parse/1]).

handle(Text, _Ctx) ->
    case re:run(string:trim(Text), "^/grill(?:@\\S+)?(?:\\s+(.*))?$",
                [caseless, unicode, dotall, {capture, all_but_first, binary}]) of
        {match, []} -> {reply, overview()};
        {match, [Args]} -> {reply, unicode:characters_to_binary(run(parse(Args)))};
        nomatch -> pass
    end.

%%--------------------------------------------------------------------
%% Parsing (pure)
%%--------------------------------------------------------------------

%% "63" | "target 63" | "2 63" | "probe 2 to 63c" | "off" | "2 off"
%% -> {target, Probe, {Value, c | f | undefined} | off}.
-spec parse(binary()) -> term().
parse(Args) ->
    Words = [W || W <- string:lexemes(string:lowercase(string:trim(Args)), " "),
                  not lists:member(W, [<<"target">>, <<"set">>, <<"probe">>, <<"to">>])],
    case Words of
        [] -> help;
        [W] when W =:= <<"help">>; W =:= <<"setup">> -> help;
        [<<"status">>] -> status;
        [T] -> target(1, T, Args);
        [P, T] ->
            try binary_to_integer(P) of
                N when N >= 1, N =< 4 -> target(N, T, Args);
                _ -> {unknown, Args}
            catch error:badarg -> {unknown, Args}
            end;
        _ -> {unknown, Args}
    end.

target(P, <<"off">>, _Args) -> {target, P, off};
target(P, <<"clear">>, _Args) -> {target, P, off};
target(P, T, Args) ->
    case re:run(T, "^([0-9]{1,3})\\s*(?:\x{b0})?\\s*([cf])?$", [unicode, {capture, all_but_first, binary}]) of
        {match, [V]} -> {target, P, {binary_to_integer(V), undefined}};
        {match, [V, <<>>]} -> {target, P, {binary_to_integer(V), undefined}};
        {match, [V, U]} -> {target, P, {binary_to_integer(V), binary_to_atom(U)}};
        nomatch -> {unknown, Args}
    end.

%%--------------------------------------------------------------------
%% Running
%%--------------------------------------------------------------------

run(help) -> overview();
run(status) -> status_line();
run({unknown, Args}) -> ["I don't know \"/grill ", Args, "\".\n\n", commands()];
run({target, P, Target}) ->
    case inky_task:run(fun() -> igrill:set_target(P, Target) end, 10000) of
        {ok, {ok, #{target := T, unit := U}}} ->
            inky_sensor_server:poll_now(igrill_sensor),
            case T of
                undefined -> ["Cleared ", probe(P), "'s target."];
                _ -> ["Set ", probe(P), "'s target to ", integer_to_list(T), [176], string:uppercase(atom_to_list(U)),
                      ". I'll tell you when it gets there."]
            end;
        {ok, Err} -> problem(Err);
        Err -> problem(Err)
    end.

probe(1) -> "the probe";
probe(P) -> ["probe ", integer_to_list(P)].

problem({error, not_configured}) -> address_steps();
problem({error, no_busctl}) -> "This machine has no busctl (systemd), which inky uses to talk to Bluetooth.";
problem({error, not_connected}) ->
    "The iGrill isn't connected: it's off, or out of range of the NUC. Once it's on, "
    "inky connects within a minute or so; try again then.";
problem({error, no_probe}) -> "This iGrill has no probe with that number.";
problem({error, {out_of_range, Max, U}}) ->
    ["A target has to be between 1 and ", integer_to_list(Max), [176], string:uppercase(atom_to_list(U)), "."];
problem({error, timeout}) -> "The iGrill didn't answer in time.";
problem({error, {busctl, Text}}) -> ["Bluetooth said: ", Text];
problem({error, Reason}) -> io_lib:format("That didn't work: ~p", [Reason]).

%%--------------------------------------------------------------------
%% /grill on its own
%%--------------------------------------------------------------------

overview() ->
    Address = igrill:configured(),
    Busctl = os:find_executable("busctl") =/= false,
    unicode:characters_to_binary(
      [status_line(),
       "\n\nSetup:\n",
       tick(Busctl), " busctl (systemd), to talk to BlueZ", case Busctl of true -> ""; false -> " -- the NUC has it" end, "\n",
       tick(Address), " the iGrill's address",
       case Address of
           true -> ["\n\nWhile inky is connected the Weber app can't be: the iGrill takes one "
                    "connection at a time."];
           false -> ["\n\nTo set it up:\n", address_steps()]
       end,
       "\n\n", commands()]).

status_line() ->
    case inky_sensor_server:read(igrill_sensor) of
        #{text := T} -> T;
        #{error := no_reading_yet} -> "The iGrill hasn't been read yet.";
        #{error := not_running} -> "The iGrill sensor isn't running.";
        #{error := E} -> io_lib:format("The iGrill couldn't be read: ~p", [E])
    end.

tick(true) -> "[x]";
tick(false) -> "[ ]".

%% Offer the MAC of anything named iGrill the last Bluetooth scan heard.
address_steps() ->
    Found = case track_bt:last_scan() of
                {ok, _, Rows} -> [R || #{name := N} = R <- Rows, is_binary(N),
                                       string:prefix(string:lowercase(N), <<"igrill">>) =/= nomatch];
                {error, _} -> []
            end,
    case Found of
        [] ->
            "Turn the iGrill on near the NUC; /bluetooth then lists it (named iGrill...). "
            "In config/sys.config, in the inky section, add\n"
            "  {igrill, [{mac, \"<its MAC>\"}]}\n"
            "and deploy.";
        [#{mac := Mac, name := N} | _] ->
            ["Heard ", N, " (", Mac, "). In config/sys.config, in the inky section, add\n"
             "  {igrill, [{mac, \"", Mac, "\"}]}\nand deploy."]
    end.

commands() ->
    "Commands:\n"
    "/grill status\n"
    "/grill 63 (a target in the iGrill's unit), /grill 145f, /grill 63c\n"
    "/grill 2 63 (probe 2, on an iGrill with several)\n"
    "/grill off (clear the target)".
