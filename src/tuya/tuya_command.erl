-module(tuya_command).

%% /plug: the smart plugs (tuya_plug) from chat, answered in inky:routes/0
%% before the model.
%%
%%   /plug (or /plugs)          each plug: on or off, its power draw
%%   /plug <name> on | off      /plug <name> usb on | off
%%
%% Also "turn off the bedroom light", "switch the heater on", "fan off",
%% when the name is a plug's (anything else goes on to the model): on and off
%% are what's said most, and a small model answers "done!" without calling
%% anything often enough that these don't go to it. Typed explicitly, so
%% they act at once.

-export([handle/2]).
%% For tuya_sensor and tuya_controller, so all three word things alike.
-export([switch/3, describe/2, problem/1, overview/0, lines/1]).
%% Pure, for tests.
-export([parse/1, spoken/1]).

handle(Text, _Ctx) ->
    case re:run(string:trim(Text), "^/plugs?(?:@\\S+)?(?:\\s+(.*))?$",
                [caseless, unicode, {capture, all_but_first, binary}]) of
        {match, []} -> {reply, overview()};
        {match, [Args]} -> {reply, run(parse(Args))};
        nomatch ->
            case spoken(Text) of
                {switch, Name, On} ->
                    case tuya_plug:find(Name) of
                        {error, {unknown, _}} -> pass;
                        _ -> {reply, switch(Name, main, On)}
                    end;
                none ->
                    pass
            end
    end.

%%--------------------------------------------------------------------
%% Parsing (pure)
%%--------------------------------------------------------------------

-spec parse(binary()) -> term().
parse(Args) ->
    Words = string:lexemes(string:trim(Args), " "),
    case lists:reverse([string:lowercase(W) || W <- Words]) of
        [] -> status;
        [W] when W =:= <<"status">>; W =:= <<"list">> -> status;
        [W] when W =:= <<"help">>; W =:= <<"setup">> -> help;
        [OnOff, <<"usb">> | Rest] when Rest =/= [] -> onoff(OnOff, usb, name(Words, 2));
        [OnOff | Rest] when Rest =/= [] -> onoff(OnOff, main, name(Words, 1));
        _ -> {unknown, string:trim(Args)}
    end.

onoff(<<"on">>, Outlet, Name) -> {switch, Name, Outlet, true};
onoff(<<"off">>, Outlet, Name) -> {switch, Name, Outlet, false};
onoff(_, _, Name) -> {unknown, Name}.

%% The words before the last N, as typed.
name(Words, N) ->
    iolist_to_binary(lists:join(" ", lists:sublist(Words, length(Words) - N))).

%% "turn off the bedroom light", "switch the heater on", "fan off".
-spec spoken(binary()) -> {switch, binary(), boolean()} | none.
spoken(Text) ->
    T = string:trim(string:trim(Text), trailing, ".!"),
    Res = [{"^(?:please\\s+)?(?:turn|switch)\\s+(on|off)\\s+(?:the\\s+)?(.+?)(?:\\s+please)?$", 1, 2},
           {"^(?:please\\s+)?(?:turn|switch)\\s+(?:the\\s+)?(.+?)\\s+(on|off)(?:\\s+please)?$", 2, 1},
           {"^(?:the\\s+)?(.+?)\\s+(on|off)$", 2, 1}],
    Found = [{lists:nth(OnAt, M), lists:nth(NameAt, M)}
             || {Re, OnAt, NameAt} <- Res,
                {match, M} <- [re:run(T, Re, [caseless, unicode, {capture, all_but_first, binary}])]],
    case Found of
        [{OnOff, Name} | _] -> {switch, Name, string:lowercase(OnOff) =:= <<"on">>};
        [] -> none
    end.

%%--------------------------------------------------------------------
%% Acting
%%--------------------------------------------------------------------

run(status) -> overview();
run(help) -> commands();
run({switch, Name, Outlet, On}) -> switch(Name, Outlet, On);
run({unknown, What}) ->
    iolist_to_binary(["I don't know \"", What, "\" for the plugs.\n\n", commands()]).

-spec switch(binary(), main | usb, boolean()) -> binary().
switch(Name, Outlet, On) ->
    case tuya_plug:find(Name) of
        {ok, #{name := N} = Plug} ->
            Reply = case tuya_plug:set(Plug, Outlet, On) of
                        {ok, S} -> describe(N, S);
                        {error, Why} -> iolist_to_binary([N, ": ", problem(Why)])
                    end,
            %% So a question straight after sees it.
            try inky_sensor_server:poll_now(tuya_sensor) catch exit:_ -> ok end,
            Reply;
        {error, Why} ->
            problem(Why)
    end.

-spec overview() -> binary().
overview() ->
    case tuya_plug:statuses() of
        [] -> setup();
        Statuses -> lines(Statuses)
    end.

%% One line per plug, from tuya_plug:statuses/0.
-spec lines([{binary(), {ok, tuya_plug:status()} | {error, term()}}]) -> binary().
lines(Statuses) ->
    iolist_to_binary(lists:join("\n", [case R of
                                           {ok, S} -> describe(N, S);
                                           {error, Why} -> iolist_to_binary([N, ": ", problem(Why)])
                                       end || {N, R} <- Statuses])).

-spec describe(binary(), tuya_plug:status()) -> binary().
describe(Name, #{on := On} = S) ->
    Usb = case S of
              #{usb := U} -> [", USB ", on_off(U)];
              _ -> ""
          end,
    Watts = case S of
                #{watts := W} when On -> [", ", float_to_list(W, [{decimals, 1}, compact]), " W"];
                _ -> ""
            end,
    iolist_to_binary([Name, ": ", on_off(On), Usb, Watts, "."]).

on_off(true) -> "on";
on_off(false) -> "off".

-spec problem(term()) -> binary().
problem({connect, _}) -> <<"not answering: is it plugged in and on the Wi-Fi?">>;
problem(no_address) -> <<"I don't know its address yet: the tracker hasn't seen it.">>;
problem(no_version_answered) -> <<"it refused every protocol version: check its id and key.">>;
problem(wrong_key) -> <<"it refused the local key: check it (re-pairing changes it).">>;
problem(bad_key_length) -> <<"its local key must be 16 characters.">>;
problem(busy) -> <<"busy with another request; try again.">>;
problem({unknown, Name}) ->
    iolist_to_binary(["There's no plug called \"", Name, "\". There's: ", names(), "."]);
problem({ambiguous, Names}) ->
    iolist_to_binary(["Which one? ", lists:join(", ", Names), "."]);
problem(Why) ->
    iolist_to_binary(io_lib:format("didn't answer properly: ~0p", [Why])).

names() ->
    lists:join(", ", [N || #{name := N} <- tuya_plug:all()]).

commands() ->
    <<"/plug -- every plug, on or off and its power draw\n"
      "/plug <name> on | off\n"
      "/plug <name> usb on | off -- the USB ports, where it has them\n"
      "Or just \"turn off the <name>\". Rename one as in /devices: "
      "\"call <name> <new name>\".">>.

setup() ->
    <<"No smart plugs are set up. Each needs its device id and local key, which only "
      "Tuya's cloud has (`uvx --from tinytuya python -m tinytuya wizard` fetches them), "
      "set as {tuya, [{devices, [#{name => ..., mac => ..., id => ..., key => ...}]}]} "
      "in the inky settings.">>.
