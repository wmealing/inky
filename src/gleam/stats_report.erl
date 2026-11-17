-module(stats_report).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([is_command/1, report/3]).
-export_type([process_state/0]).
-moduledoc(~" /stats: the NUC (host_sensor's reading), inky's processes and their
 crashes (what /crashes reports, without the picture), as one monospace
 message. Only the wording; stats_command gathers the parts.

 Written in Gleam, compiled to src/gleam/stats_report.erl. From Erlang,
 is_command/1 takes the message, and report/3 takes the host text as
 {ok, Text} or {error, Why}, crash_command:status() rows ({Name, State,
 Note}, State one of up, down, failing or busy) and crash_chart's caption.").

-type process_state() :: up | down | failing | busy.

-spec is_name(binary()) -> boolean().
is_name(Name) ->
    (Name =:= ~"/stats") orelse (Name =:= ~"/stat").

-spec has_space(binary()) -> boolean().
has_space(Text) ->
    gleam@list:any([~" ", ~"\t", ~"\n", ~"\r"], fun(_capture) ->
        gleam_stdlib:contains_string(Text, _capture)
    end).

-spec is_command(binary()) -> boolean().
-doc(~" \"/stats\" (or \"/stat\"), in any case, maybe addressed to the bot by name
 (\"/stats@inky_bot\"). Nothing after it.").
is_command(Text) ->
    Text@1 = string:lowercase(gleam@string:trim(Text)),
    case gleam@string:split_once(Text@1, ~"@") of
        {ok, {Name, Bot}} ->
            (is_name(Name) andalso (Bot /= ~"")) andalso not has_space(Bot);

        {error, nil} ->
            is_name(Text@1)
    end.

-spec section(binary(), binary()) -> binary().
section(Title, Body) ->
    <<<<Title/binary, "\n"/utf8>>/binary, Body/binary>>.

-spec note(process_state(), binary()) -> binary().
note(State, Note) ->
    case {Note, State} of
        {~"", down} ->
            ~"down";

        {~"", failing} ->
            ~"failing";

        {~"", busy} ->
            ~"busy";

        {~"", up} ->
            ~"up";

        {Note@1, _} ->
            Note@1
    end.

-spec processes_line(list({binary(), process_state(), binary()})) -> binary().
-doc(~" \"26 up\", or \"25 up; not: track_bt (fail 3)\".").
processes_line(Processes) ->
    {Up, Other} = gleam@list:partition(Processes, fun(P) ->
        erlang:element(2, P) =:= up
    end),
    Up@1 = <<(erlang:integer_to_binary(erlang:length(Up)))/binary, " up"/utf8>>,
    case Other of
        [] ->
            Up@1;

        _ ->
            <<<<Up@1/binary, "; not: "/utf8>>/binary, (gleam@string:join(gleam@list:map(Other, fun(P) ->
                <<<<<<(erlang:element(1, P))/binary, " ("/utf8>>/binary, (note(erlang:element(2, P), erlang:element(3, P)))/binary>>/binary, ")"/utf8>>
            end), ~", "))/binary>>
    end.

-spec report({ok, binary()} | {error, binary()}, list({binary(), process_state(), binary()}), binary()) -> binary().
report(Host, Processes, Crashes) ->
    Host@1 = case Host of
        {ok, Text} ->
            Text;

        {error, Why} ->
            <<<<"unavailable ("/utf8, Why/binary>>/binary, ")"/utf8>>
    end,
    _pipe = [section(~"host", Host@1), section(~"processes", processes_line(Processes)), section(~"crashes", Crashes)],
    gleam@string:join(_pipe, ~"\n\n").

