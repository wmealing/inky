-module(esp_command).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([parse/1, value_text/1, uuid_name/1, chr_table/2, scan_table/2, describe/2, timeout_ms/1, jobs_text/1, overview/1, handle/2]).
-export_type([response/0, advert/0, characteristic/0, answer/0, req/0, node_/0, command/0]).
-moduledoc(~" /esp: the ESP32 nodes (esp_link) from chat, answered in inky:routes/0
 before the model.

   /esp                      each node: room, uptime, Wi-Fi, last scan
   /esp heard                what the last background scan heard
   /esp scan [secs]          scan now (default 10s) and list what's heard
   /esp gatt <mac>           a device's GATT characteristics
   /esp read <mac> <uuid>    read one (\"2a19\", or a full 128-bit UUID)
   /esp tcp <host> <port>    can the ESP reach it, and how fast
   /esp http <host> [port] [path]   the status line of a GET
   /esp jobs                 the ESP jobs (esp_job) inky sends each node
   /esp load <job>           send one again (each node gets all on connect)
   /esp call <module> <function> [args]   run it there; args are Erlang
                             terms, \"/esp call esp_job_sys gpio_read 9\"
   /esp restart              reboot the node (to take a changed job)

 Anything that waits on the ESP is asked through esp_link:ask/3, which
 sends the answer itself when it comes, so inky's process never waits;
 the immediate reply only says what's happening.

 Req, Answer, Advert and Characteristic are the ESP's own types
 (esp/app/src/esp_link.gleam): what it sends decodes straight into them,
 once esp_link:check_answer/1 has checked the shape. Keep them in step.
 Tables stay within 50 characters, for Telegram's code blocks.").

-type response() :: {reply, binary()} | {reply_pre, binary()} | pass.

-type advert() :: {advert, binary(), boolean(), integer(), gleam@option:option(binary()), gleam@option:option(integer())}.

-type characteristic() :: {characteristic, binary(), integer(), integer()}.

-type answer() :: {heard, list(advert())} | {value, bitstring()} | {characteristics, list(characteristic())} | {reached, integer()} | {http_status, integer(), integer()} | {loaded, binary(), boolean()} | {returned, bitstring()}.

-type req() :: {scan, integer()} | {gatt_read, binary(), binary()} | {gatt_list, binary()} | {tcp_probe, binary(), integer()} | {http_probe, binary(), integer(), binary()} | {load, binary(), bitstring()} | {call, binary(), binary(), bitstring(), integer()}.

-type node_() :: {node, binary(), binary(), binary(), integer(), gleam@option:option(binary()), gleam@option:option(integer()), gleam@option:option(integer()), gleam@option:option(integer()), gleam@option:option(integer()), gleam@option:option(integer())}.

-type command() :: overview | help | last_heard | jobs | {load_job, binary()} | {call_function, binary(), binary(), binary()} | {ask, req()} | {unknown, binary()}.

-spec port_number(binary()) -> {ok, integer()} | {error, nil}.
port_number(S) ->
    case gleam_stdlib:parse_int(S) of
        {ok, P} when (P > 0) andalso (P < 65536) ->
            {ok, P};

        _ ->
            {error, nil}
    end.

-spec http(binary(), binary(), binary(), binary()) -> command().
http(Host, Port, Path, Args) ->
    case port_number(Port) of
        {ok, P} ->
            {ask, {http_probe, Host, P, Path}};

        {error, nil} ->
            {unknown, Args}
    end.

-spec with_mac(binary(), binary(), fun((binary()) -> req())) -> command().
with_mac(Mac, Args, Make) ->
    case gleam@regexp:from_string(~"^([0-9a-f]{2}:){5}[0-9a-f]{2}$") of
        {ok, Re} ->
            case gleam@regexp:check(Re, Mac) of
                true ->
                    {ask, Make(Mac)};

                false ->
                    {unknown, Args}
            end;

        _value ->
            erlang:error(#{
                gleam_error => let_assert,
                message => ~"Pattern match failed, no pattern matched the value.",
                file => ~"src/esp_command.gleam",
                module => ~"esp_command",
                function => ~"with_mac",
                line => 203,
                value => _value,
                start => 6263,
                'end' => 6335,
                pattern_start => 6274,
                pattern_end => 6280
            })
    end.

-spec parse(binary()) -> command().
parse(Args) ->
    Words = begin
        _pipe = gleam@string:split(gleam@string:trim(Args), ~" "),
        gleam@list:filter(_pipe, fun(W) ->
            W /= ~""
        end)
    end,
    case gleam@list:map(Words, fun string:lowercase/1) of
        [] ->
            overview;

        [~"status"] ->
            overview;

        [~"help"] ->
            help;

        [~"heard"] ->
            last_heard;

        [~"last"] ->
            last_heard;

        [~"scan"] ->
            {ask, {scan, 10 * 1000}};

        [~"scan", Secs] ->
            case gleam_stdlib:parse_int(gleam@string:replace(Secs, ~"s", ~"")) of
                {ok, S} when (S >= 1) andalso (S =< 30) ->
                    {ask, {scan, S * 1000}};

                _ ->
                    {unknown, Args}
            end;

        [~"gatt", Mac] ->
            with_mac(Mac, Args, fun(_value) ->
                {gatt_list, _value}
            end);

        [~"list", Mac] ->
            with_mac(Mac, Args, fun(_value@1) ->
                {gatt_list, _value@1}
            end);

        [~"read", Mac@1, Uuid] ->
            with_mac(Mac@1, Args, fun(_capture) ->
                {gatt_read, _capture, Uuid}
            end);

        [~"tcp", Host, Port] ->
            case port_number(Port) of
                {ok, P} ->
                    {ask, {tcp_probe, Host, P}};

                {error, nil} ->
                    {unknown, Args}
            end;

        [~"http", Host@1] ->
            {ask, {http_probe, Host@1, 80, ~"/"}};

        [~"http", Host@2, Port@1] ->
            http(Host@2, Port@1, ~"/", Args);

        [~"http", Host@3, Port@2 | _] ->
            http(Host@3, Port@2, begin
                _pipe@1 = gleam@list:drop(Words, 3),
                gleam@string:join(_pipe@1, ~" ")
            end, Args);

        [~"jobs"] ->
            jobs;

        [~"load", _] ->
            case Words of
                [_, Module] ->
                    {load_job, Module};

                _ ->
                    {unknown, Args}
            end;

        [~"call", _, _ | _] ->
            case Words of
                [_, Module@1, Function | Rest] ->
                    {call_function, Module@1, Function, gleam@string:join(Rest, ~" ")};

                _ ->
                    {unknown, Args}
            end;

        [~"restart"] ->
            {ask, {call, ~"esp", ~"restart", <<131, 106>>, 1000}};

        _ ->
            {unknown, gleam@string:trim(Args)}
    end.

-spec help() -> binary().
help() ->
    ~"/esp: the ESP nodes and what they hear
/esp heard: the last background scan
/esp scan [secs]: scan now
/esp gatt <mac>: list a device's characteristics
/esp read <mac> <uuid>: read one
/esp tcp <host> <port>, /esp http <host> [port] [path]: probes
/esp jobs, /esp load <job>: inky's code on the ESP
/esp call <module> <function> [args]: run a function there
/esp restart: reboot it".

-spec asking(req()) -> binary().
asking(Req) ->
    case Req of
        {scan, Ms} ->
            <<<<"Scanning from the ESP for "/utf8, (erlang:integer_to_binary(Ms div 1000))/binary>>/binary, "s…"/utf8>>;

        {gatt_list, Mac} ->
            <<<<"Connecting to "/utf8, Mac/binary>>/binary, " from the ESP…"/utf8>>;

        {gatt_read, Mac@1, Uuid} ->
            <<<<<<<<"Reading "/utf8, Uuid/binary>>/binary, " on "/utf8>>/binary, Mac@1/binary>>/binary, "…"/utf8>>;

        {tcp_probe, Host, Port} ->
            <<<<<<<<"Trying "/utf8, Host/binary>>/binary, ":"/utf8>>/binary, (erlang:integer_to_binary(Port))/binary>>/binary, " from the ESP…"/utf8>>;

        {http_probe, Host@1, Port@1, Path} ->
            <<<<<<<<<<"Fetching http://"/utf8, Host@1/binary>>/binary, ":"/utf8>>/binary, (erlang:integer_to_binary(Port@1))/binary>>/binary, Path/binary>>/binary, "…"/utf8>>;

        {load, Module, _} ->
            <<<<"Loading "/utf8, Module/binary>>/binary, " on the ESP…"/utf8>>;

        {call, ~"esp", ~"restart", _, _} ->
            ~"Restarting the ESP…";

        {call, Module@1, Function, _, _} ->
            <<<<<<<<"Running "/utf8, Module@1/binary>>/binary, ":"/utf8>>/binary, Function/binary>>/binary, " on the ESP…"/utf8>>
    end.

-spec little_endian(bitstring()) -> integer().
little_endian(Bytes) ->
    case Bytes of
        <<B, Rest/bitstring>> ->
            B + (256 * little_endian(Rest));

        _ ->
            0
    end.

-spec printable(integer()) -> boolean().
printable(C) ->
    gleam_stdlib:identity(C) >= 32.

-spec value_text(bitstring()) -> binary().
-doc(~" Text if it reads as text; the bytes in hex; and up to 4 bytes as the
 little-endian number they usually are.").
value_text(Bytes) ->
    Hex = string:lowercase(gleam_stdlib:base16_encode(Bytes)),
    Text = case gleam@bit_array:to_string(Bytes) of
        {ok, S} ->
            case (S /= ~"") andalso gleam@list:all(gleam@string:to_utf_codepoints(S), fun printable/1) of
                true ->
                    {some, <<<<"\""/utf8, S/binary>>/binary, "\""/utf8>>};

                false ->
                    none
            end;

        {error, nil} ->
            none
    end,
    Number = case erlang:byte_size(Bytes) of
        N when (N >= 1) andalso (N =< 4) ->
            {some, erlang:integer_to_binary(little_endian(Bytes))};

        _ ->
            none
    end,
    _pipe = [Text, {some, <<"hex "/utf8, Hex/binary>>}, Number],
    _pipe@1 = gleam@option:values(_pipe),
    gleam@string:join(_pipe@1, ~", ").

-spec uuid_name(binary()) -> binary().
-doc(~" The common SIG characteristics by name; others as NimBLE prints them.").
uuid_name(Uuid) ->
    Short = begin
        _pipe = string:lowercase(Uuid),
        gleam@string:replace(_pipe, ~"0x", ~"")
    end,
    case Short of
        ~"2a00" ->
            ~"Device Name (2a00)";

        ~"2a19" ->
            ~"Battery Level (2a19)";

        ~"2a24" ->
            ~"Model (2a24)";

        ~"2a25" ->
            ~"Serial Number (2a25)";

        ~"2a26" ->
            ~"Firmware (2a26)";

        ~"2a29" ->
            ~"Manufacturer (2a29)";

        ~"2a6e" ->
            ~"Temperature (2a6e)";

        ~"2a6f" ->
            ~"Humidity (2a6f)";

        _ ->
            Uuid
    end.

-spec props(integer()) -> binary().
props(P) ->
    _pipe = [{2, ~"r"}, {8, ~"w"}, {4, ~"w"}, {16, ~"n"}, {32, ~"i"}],
    _pipe@1 = gleam@list:filter(_pipe, fun(Bit) ->
        erlang:'band'(P, erlang:element(1, Bit)) /= 0
    end),
    _pipe@2 = gleam@list:map(_pipe@1, fun(Bit) ->
        erlang:element(2, Bit)
    end),
    _pipe@3 = gleam@list:unique(_pipe@2),
    erlang:list_to_binary(_pipe@3).

-spec chr_table(binary(), list(characteristic())) -> binary().
chr_table(Mac, Chrs) ->
    case Chrs of
        [] ->
            <<Mac/binary, " has no characteristics I can see."/utf8>>;

        _ ->
            <<<<<<Mac/binary, ":\n"/utf8>>/binary, (begin
                _pipe = Chrs,
                _pipe@1 = gleam@list:map(_pipe, fun(C) ->
                    <<<<(gleam@string:pad_end(props(erlang:element(3, C)), 5, ~" "))/binary, " "/utf8>>/binary, (uuid_name(erlang:element(2, C)))/binary>>
                end),
                gleam@string:join(_pipe@1, ~"\n")
            end)/binary>>/binary, "\n(r read, w write, n notify, i indicate)"/utf8>>
    end.

-spec scan_table(list(advert()), fun((gleam@option:option(integer())) -> binary())) -> binary().
-doc(~" Strongest first: mac, RSSI, maker, name.").
scan_table(Adverts, Maker) ->
    case Adverts of
        [] ->
            ~"nothing";

        _ ->
            _pipe = Adverts,
            _pipe@1 = gleam@list:sort(_pipe, fun(A, B) ->
                gleam@int:compare(erlang:element(4, B), erlang:element(4, A))
            end),
            _pipe@2 = gleam@list:map(_pipe@1, fun(A) ->
                Name = gleam@option:unwrap(erlang:element(5, A), ~""),
                gleam@string:trim_end(<<<<<<<<<<<<(erlang:element(2, A))/binary, " "/utf8>>/binary, (gleam@string:pad_start(erlang:integer_to_binary(erlang:element(4, A)), 4, ~" "))/binary>>/binary, " "/utf8>>/binary, (gleam@string:pad_end(gleam@string:slice(Maker(erlang:element(6, A)), 0, 9), 9, ~" "))/binary>>/binary, " "/utf8>>/binary, (gleam@string:slice(Name, 0, 17))/binary>>)
            end),
            gleam@string:join(_pipe@2, ~"\n")
    end.

-spec describe(req(), {ok, answer()} | {error, binary()}) -> {boolean(), binary()}.
-doc(~" The answer's message: #(monospace?, text).").
describe(Req, Result) ->
    case {Req, Result} of
        {{call, ~"esp", ~"restart", _, _}, _} ->
            {false, ~"The ESP is restarting. It reconnects in a few seconds and is sent its jobs again."};

        {_, {error, Why}} ->
            {false, <<<<"The ESP couldn't: "/utf8, Why/binary>>/binary, "."/utf8>>};

        {{load, Module, _}, {ok, {loaded, _, true}}} ->
            {false, <<<<"Loaded "/utf8, Module/binary>>/binary, " on the ESP."/utf8>>};

        {{load, Module@1, _}, {ok, {loaded, _, false}}} ->
            {false, <<Module@1/binary, " was already loaded on the ESP, and AtomVM can't replace it: /esp restart to load a changed one."/utf8>>};

        {{call, Module@2, Function, _, _}, {ok, {returned, Term}}} ->
            {true, <<<<<<<<Module@2/binary, ":"/utf8>>/binary, Function/binary>>/binary, " returned:\n"/utf8>>/binary, (esp_command_ffi:show_term(Term))/binary>>};

        {{scan, Ms}, {ok, {heard, Adverts}}} ->
            {true, <<<<<<"Heard in "/utf8, (erlang:integer_to_binary(Ms div 1000))/binary>>/binary, "s:\n"/utf8>>/binary, (scan_table(Adverts, fun esp_command_ffi:maker/1))/binary>>};

        {{gatt_list, Mac}, {ok, {characteristics, Chrs}}} ->
            {true, chr_table(Mac, Chrs)};

        {{gatt_read, Mac@1, Uuid}, {ok, {value, Bytes}}} ->
            {false, <<<<<<<<(uuid_name(Uuid))/binary, " on "/utf8>>/binary, Mac@1/binary>>/binary, ": "/utf8>>/binary, (value_text(Bytes))/binary>>};

        {{tcp_probe, Host, Port}, {ok, {reached, Ms@1}}} ->
            {false, <<<<<<<<<<Host/binary, ":"/utf8>>/binary, (erlang:integer_to_binary(Port))/binary>>/binary, " answered in "/utf8>>/binary, (erlang:integer_to_binary(Ms@1))/binary>>/binary, "ms."/utf8>>};

        {{http_probe, Host@1, _, Path}, {ok, {http_status, Status, Ms@2}}} ->
            {false, <<<<<<<<<<<<<<"http://"/utf8, Host@1/binary>>/binary, Path/binary>>/binary, " answered "/utf8>>/binary, (erlang:integer_to_binary(Status))/binary>>/binary, " in "/utf8>>/binary, (erlang:integer_to_binary(Ms@2))/binary>>/binary, "ms."/utf8>>};

        {_, {ok, _}} ->
            {false, ~"The ESP answered something else."}
    end.

-spec timeout_ms(req()) -> integer().
-doc(~" How long to wait: a background scan may hold the radio first (scan_ms,
 8s by default), and a connection the ESP gives up on after 25s.").
timeout_ms(Req) ->
    case Req of
        {scan, Ms} ->
            Ms + 15000;

        {gatt_read, _, _} ->
            45000;

        {gatt_list, _} ->
            45000;

        {tcp_probe, _, _} ->
            15000;

        {http_probe, _, _, _} ->
            15000;

        {load, _, _} ->
            20000;

        {call, _, _, _, Timeout_ms} ->
            Timeout_ms + 5000
    end.

-spec jobs_text(list({binary(), binary()})) -> binary().
jobs_text(Jobs) ->
    case Jobs of
        [] ->
            ~"There are no ESP jobs: they're modules in src/esp/jobs/ with -behaviour(esp_job).";

        _ ->
            <<"Each node is sent these when it connects:\n"/utf8, (begin
                _pipe = gleam@list:map(Jobs, fun(J) ->
                    <<<<(erlang:element(1, J))/binary, ": "/utf8>>/binary, (erlang:element(2, J))/binary>>
                end),
                gleam@string:join(_pipe, ~"\n")
            end)/binary>>
    end.

-spec ago(integer()) -> binary().
ago(S) ->
    case S of
        S@1 when S@1 < 60 ->
            <<(erlang:integer_to_binary(S@1))/binary, "s"/utf8>>;

        S@2 when S@2 < 3600 ->
            <<(erlang:integer_to_binary(S@2 div 60))/binary, "m"/utf8>>;

        S@3 when S@3 < 86400 ->
            <<(erlang:integer_to_binary(S@3 div 3600))/binary, "h"/utf8>>;

        S@4 ->
            <<(erlang:integer_to_binary(S@4 div 86400))/binary, "d"/utf8>>
    end.

-spec node_line(node_()) -> binary().
node_line(N) ->
    Room = case erlang:element(6, N) of
        {some, R} ->
            <<" in "/utf8, R/binary>>;

        none ->
            ~""
    end,
    Health = case {erlang:element(9, N), erlang:element(10, N), erlang:element(11, N)} of
        {{some, Up}, {some, Heap}, {some, Rssi}} ->
            <<<<<<<<<<<<"\nup "/utf8, (ago(Up))/binary>>/binary, ", "/utf8>>/binary, (erlang:integer_to_binary(Heap div 1024))/binary>>/binary, "KB free, Wi-Fi "/utf8>>/binary, (erlang:integer_to_binary(Rssi))/binary>>/binary, " dBm"/utf8>>;

        {_, _, _} ->
            ~""
    end,
    Heard = case {erlang:element(7, N), erlang:element(8, N)} of
        {{some, Count}, {some, S}} ->
            <<<<<<<<"\nlast scan "/utf8, (ago(S))/binary>>/binary, " ago heard "/utf8>>/binary, (erlang:integer_to_binary(Count))/binary>>/binary, " devices (/esp heard)"/utf8>>;

        {_, _} ->
            ~"\nno scan yet"
    end,
    <<<<<<<<<<<<<<<<<<(erlang:element(2, N))/binary, Room/binary>>/binary, " ("/utf8>>/binary, (erlang:element(3, N))/binary>>/binary, ", "/utf8>>/binary, (erlang:element(4, N))/binary>>/binary, "), connected "/utf8>>/binary, (ago(erlang:element(5, N)))/binary>>/binary, Health/binary>>/binary, Heard/binary>>.

-spec overview(list(node_())) -> binary().
overview(Nodes) ->
    case Nodes of
        [] ->
            ~"No ESP is connected. Its firmware and setup are in esp/ in inky's source.";

        _ ->
            _pipe = gleam@list:map(Nodes, fun node_line/1),
            gleam@string:join(_pipe, ~"\n\n")
    end.

-spec run(command(), gleam@dynamic:dynamic_()) -> response().
run(Command, Context) ->
    case Command of
        overview ->
            {reply, overview(esp_command_ffi:nodes())};

        help ->
            {reply, help()};

        last_heard ->
            case esp_command_ffi:last_sighting() of
                {ok, {Ago_s, Adverts}} ->
                    {reply_pre, <<<<<<"Heard "/utf8, (ago(Ago_s))/binary>>/binary, " ago:\n"/utf8>>/binary, (scan_table(Adverts, fun esp_command_ffi:maker/1))/binary>>};

                {error, Why} ->
                    {reply, Why}
            end;

        jobs ->
            {reply, jobs_text(esp_command_ffi:jobs())};

        {load_job, Module} ->
            case esp_command_ffi:job_beam(Module) of
                {ok, Beam} ->
                    run({ask, {load, Module, Beam}}, Context);

                {error, Why@1} ->
                    {reply, <<Why@1/binary, ". /esp jobs lists them."/utf8>>}
            end;

        {call_function, Module@1, Function, Args} ->
            case esp_command_ffi:encode_args(Args) of
                {ok, Bin} ->
                    run({ask, {call, Module@1, Function, Bin, 30000}}, Context);

                {error, Why@2} ->
                    {reply, <<"I couldn't read the arguments: "/utf8, Why@2/binary>>}
            end;

        {ask, Req} ->
            esp_link:ask(Context, {Req, timeout_ms(Req)}, fun(Result) ->
                describe(Req, Result)
            end),
            {reply, asking(Req)};

        {unknown, Args@1} ->
            {reply, <<<<<<"I don't know \"/esp "/utf8, Args@1/binary>>/binary, "\".\n\n"/utf8>>/binary, (help())/binary>>}
    end.

-spec handle(binary(), gleam@dynamic:dynamic_()) -> response().
handle(Text, Context) ->
    case slash_command:parse(Text, [~"/esp"]) of
        {ok, bare} ->
            {reply, overview(esp_command_ffi:nodes())};

        {ok, {args, Args}} ->
            run(parse(Args), Context);

        {error, nil} ->
            pass
    end.

