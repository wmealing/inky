-module(tuya_command).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([problem/1, describe/2, switch/3, spoken/1, parse/1, lines/1, overview/0, handle/2, report/1]).
-export_type([answer/0, command/0]).
-moduledoc(~" /plug: the smart plugs (tuya_plug) from chat, answered in inky:routes/0
 before the model.

   /plug (or /plugs)          each plug: on or off, its power draw
   /plug <name> on | off      /plug <name> usb on | off

 Also \"turn off the bedroom light\", \"switch the heater on\", \"fan off\",
 when the name is a plug's (anything else goes on to the model): on and off
 are what's said most, and a small model answers \"done!\" without calling
 anything often enough that these don't go to it. Typed explicitly, so
 they act at once.

 Written in Gleam, compiled to src/gleam/tuya_command.erl. switch/3,
 describe/2, problem/1, overview/0, lines/1 and report/1 are for
 tuya_sensor, tuya_controller and home_remote too, so all word things
 alike. From Erlang, handle/2 returns {reply, Text} or pass.").

-type answer() :: {reply, binary()} | pass.

-type command() :: status | help | {switch, binary(), tuya_plug:outlet(), boolean()} | {unknown, binary()}.

-spec problem(tuya_plug:problem()) -> binary().
problem(Why) ->
    case Why of
        {device, {connect, _}} ->
            ~"not answering: is it plugged in and on the Wi-Fi?";

        no_usb ->
            ~"it has no USB ports.";

        no_address ->
            ~"I don't know its address yet: the tracker hasn't seen it.";

        {device, no_version_answered} ->
            ~"it refused every protocol version: check its id and key.";

        {device, wrong_key} ->
            ~"it refused the local key: check it (re-pairing changes it).";

        {device, bad_key_length} ->
            ~"its local key must be 16 characters.";

        {device, busy} ->
            ~"busy with another request; try again.";

        {unknown, Name} ->
            <<<<<<<<"There's no plug called \""/utf8, Name/binary>>/binary, "\". There's: "/utf8>>/binary, (gleam@string:join(tuya_plug:names(), ~", "))/binary>>/binary, "."/utf8>>;

        {ambiguous, Names} ->
            <<<<"Which one? "/utf8, (gleam@string:join(Names, ~", "))/binary>>/binary, "."/utf8>>;

        {unexpected_dps, Dps} ->
            <<"didn't answer properly: "/utf8, Dps/binary>>;

        {not_answered, Why@1} ->
            <<"didn't answer properly: "/utf8, Why@1/binary>>;

        {device, Why@2} ->
            <<"didn't answer properly: "/utf8, (gleam@string:inspect(Why@2))/binary>>
    end.

-spec on_off_word(boolean()) -> binary().
on_off_word(On) ->
    case On of
        true ->
            ~"on";

        false ->
            ~"off"
    end.

-spec tenths(integer()) -> binary().
tenths(N) ->
    <<<<(erlang:integer_to_binary(N div 10))/binary, "."/utf8>>/binary, (erlang:integer_to_binary(N rem 10))/binary>>.

-spec describe(binary(), tuya_plug:status()) -> binary().
describe(Name, Status) ->
    Usb = case erlang:element(3, Status) of
        {some, On} ->
            <<", USB "/utf8, (on_off_word(On))/binary>>;

        none ->
            ~""
    end,
    Watts = case {erlang:element(4, Status), erlang:element(2, Status)} of
        {{some, Energy}, true} ->
            <<<<", "/utf8, (tenths(erlang:element(2, Energy)))/binary>>/binary, " W"/utf8>>;

        {_, _} ->
            ~""
    end,
    <<<<<<<<<<Name/binary, ": "/utf8>>/binary, (on_off_word(erlang:element(2, Status)))/binary>>/binary, Usb/binary>>/binary, Watts/binary>>/binary, "."/utf8>>.

-spec switch(binary(), tuya_plug:outlet(), boolean()) -> binary().
switch(Name, Outlet, On) ->
    case tuya_plug:find(Name) of
        {ok, Plug} ->
            Reply = case tuya_plug:set(Plug, Outlet, On) of
                {ok, Status} ->
                    describe(erlang:element(2, Plug), Status);

                {error, Why} ->
                    <<<<(erlang:element(2, Plug))/binary, ": "/utf8>>/binary, (problem(Why))/binary>>
            end,
            tuya_plug_ffi:poll_sensor(),
            Reply;

        {error, Why@1} ->
            problem(Why@1)
    end.

-spec trim_end(binary()) -> binary().
trim_end(Text) ->
    case gleam_stdlib:string_ends_with(Text, ~".") orelse gleam_stdlib:string_ends_with(Text, ~"!") of
        true ->
            trim_end(gleam@string:drop_end(Text, 1));

        false ->
            Text
    end.

-spec spoken(binary()) -> {ok, {binary(), boolean()}} | {error, nil}.
-doc(~" \"turn off the bedroom light\", \"switch the heater on\", \"fan off\": the
 name and whether on.").
spoken(Text) ->
    Text@1 = trim_end(gleam@string:trim(Text)),
    Options = {options, true, false},
    gleam@list:find_map([{~"^(?:please\\s+)?(?:turn|switch)\\s+(on|off)\\s+(?:the\\s+)?(.+?)(?:\\s+please)?$", true}, {~"^(?:please\\s+)?(?:turn|switch)\\s+(?:the\\s+)?(.+?)\\s+(on|off)(?:\\s+please)?$", false}, {~"^(?:the\\s+)?(.+?)\\s+(on|off)$", false}], fun(Pattern) ->
        {Source, On_first} = Pattern,
        case gleam@regexp:compile(Source, Options) of
            {ok, Re} ->
                case gleam@regexp:scan(Re, Text@1) of
                    [{match, _, [{some, A}, {some, B}]} | _] ->
                        {On_off, Name} = case On_first of
                            true ->
                                {A, B};

                            false ->
                                {B, A}
                        end,
                        {ok, {Name, string:lowercase(On_off) =:= ~"on"}};

                    _ ->
                        {error, nil}
                end;

            _value ->
                erlang:error(#{
                    gleam_error => let_assert,
                    message => ~"Pattern match failed, no pattern matched the value.",
                    file => ~"src/tuya_command.gleam",
                    module => ~"tuya_command",
                    function => ~"spoken",
                    line => 102,
                    value => _value,
                    start => 3190,
                    'end' => 3241,
                    pattern_start => 3201,
                    pattern_end => 3207
                })
        end
    end).

-spec name(list(binary()), integer()) -> binary().
-doc(~" The words before the last n, as typed.").
name(Words, N) ->
    _pipe = gleam@list:take(Words, erlang:length(Words) - N),
    gleam@string:join(_pipe, ~" ").

-spec on_off(binary(), tuya_plug:outlet(), binary()) -> command().
on_off(Word, Outlet, Name) ->
    case Word of
        ~"on" ->
            {switch, Name, Outlet, true};

        ~"off" ->
            {switch, Name, Outlet, false};

        _ ->
            {unknown, Name}
    end.

-spec parse(binary()) -> command().
parse(Args) ->
    Words = begin
        _pipe = gleam@string:split(gleam@string:trim(Args), ~" "),
        gleam@list:filter(_pipe, fun(W) ->
            W /= ~""
        end)
    end,
    case lists:reverse(gleam@list:map(Words, fun string:lowercase/1)) of
        [] ->
            status;

        [~"status"] ->
            status;

        [~"list"] ->
            status;

        [~"help"] ->
            help;

        [~"setup"] ->
            help;

        [Word, ~"usb", _ | _] ->
            on_off(Word, usb, name(Words, 2));

        [Word@1, _ | _] ->
            on_off(Word@1, main, name(Words, 1));

        _ ->
            {unknown, gleam@string:trim(Args)}
    end.

-spec line({binary(), {ok, tuya_plug:status()} | {error, tuya_plug:problem()}}) -> binary().
line(Status) ->
    case Status of
        {Name, {ok, Status@1}} ->
            describe(Name, Status@1);

        {Name@1, {error, Why}} ->
            <<<<Name@1/binary, ": "/utf8>>/binary, (problem(Why))/binary>>
    end.

-spec lines(list({binary(), {ok, tuya_plug:status()} | {error, tuya_plug:problem()}})) -> binary().
-doc(~" One line per plug, from tuya_plug.statuses/0.").
lines(Statuses) ->
    _pipe = gleam@list:map(Statuses, fun line/1),
    gleam@string:join(_pipe, ~"\n").

-spec overview() -> binary().
overview() ->
    case tuya_plug:statuses() of
        [] ->
            ~"No smart plugs are set up. Each needs its device id and local key, which only Tuya's cloud has (`uvx --from tinytuya python -m tinytuya wizard` fetches them), set as {tuya, [{devices, [#{name => ..., mac => ..., id => ..., key => ...}]}]} in the inky settings.";

        Statuses ->
            lines(Statuses)
    end.

-spec run(command()) -> binary().
run(Command) ->
    case Command of
        status ->
            overview();

        help ->
            ~"/plug -- every plug, on or off and its power draw
/plug <name> on | off
/plug <name> usb on | off -- the USB ports, where it has them
Or just \"turn off the <name>\". Rename one as in /devices: \"call <name> <new name>\".";

        {switch, Name, Outlet, On} ->
            switch(Name, Outlet, On);

        {unknown, What} ->
            <<<<<<"I don't know \""/utf8, What/binary>>/binary, "\" for the plugs.\n\n"/utf8>>/binary, "/plug -- every plug, on or off and its power draw
/plug <name> on | off
/plug <name> usb on | off -- the USB ports, where it has them
Or just \"turn off the <name>\". Rename one as in /devices: \"call <name> <new name>\"."/utf8>>
    end.

-spec handle(binary(), gleam@dynamic:dynamic_()) -> answer().
handle(Text, _) ->
    case slash_command:parse(Text, [~"/plug", ~"/plugs"]) of
        {ok, bare} ->
            {reply, overview()};

        {ok, {args, Args}} ->
            {reply, run(parse(Args))};

        {error, nil} ->
            case spoken(Text) of
                {ok, {Name, On}} ->
                    case tuya_plug:find(Name) of
                        {error, {unknown, _}} ->
                            pass;

                        _ ->
                            {reply, switch(Name, main, On)}
                    end;

                {error, nil} ->
                    pass
            end
    end.

-spec report(binary()) -> binary().
-doc(~" One plug, as a line of overview/0.").
report(Name) ->
    case tuya_plug:find(Name) of
        {ok, Plug} ->
            line({erlang:element(2, Plug), tuya_plug:status(Plug)});

        {error, Why} ->
            problem(Why)
    end.

