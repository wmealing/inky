-module(slash_command).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([parse/2]).
-export_type([command/0]).
-moduledoc(~" Is a message one of our slash commands, and what follows it? \"/tv\",
 \"/tv volume 20\", \"/TV@inky_bot volume 20\" (Telegram adds the bot's name
 in groups) are all /tv; \"/tvx\" and \"/tv@\" aren't. The name is matched in
 any case, the arguments are kept as they were (newlines and all).

 Written in Gleam, compiled to src/gleam/slash_command.erl. From Erlang,
 parse(Text, Names), Names lower case (<<\"/plug\">>, <<\"/plugs\">>), returns
 {ok, bare} (the command alone), {ok, {args, Args}} or {error, nil}.").

-type command() :: bare | {args, binary()}.

-spec is_space(binary()) -> boolean().
-doc(~" What a regex's \\s is; \"\\r\\n\" is one grapheme.").
is_space(G) ->
    gleam@list:contains([~" ", ~"\t", ~"\n", ~"\r", ~"\r\n", ~"\x{000B}", ~"\x{000C}"], G).

-spec parse(binary(), list(binary())) -> {ok, command()} | {error, nil}.
parse(Text, Names) ->
    {Head, Rest} = begin
        _pipe = gleam@string:trim(Text),
        _pipe@1 = gleam@string:to_graphemes(_pipe),
        gleam@list:split_while(_pipe@1, fun(G) ->
            not is_space(G)
        end)
    end,
    Name = case gleam@string:split_once(erlang:list_to_binary(Head), ~"@") of
        {ok, {_, ~""}} ->
            {error, nil};

        {ok, {Name@1, _}} ->
            {ok, Name@1};

        {error, nil} ->
            {ok, erlang:list_to_binary(Head)}
    end,
    case Name of
        {ok, Name@2} ->
            case gleam@list:contains(Names, string:lowercase(Name@2)) of
                true ->
                    case gleam@list:drop_while(Rest, fun is_space/1) of
                        [] ->
                            {ok, bare};

                        Args ->
                            {ok, {args, erlang:list_to_binary(Args)}}
                    end;

                false ->
                    {error, nil}
            end;

        {error, nil} ->
            {error, nil}
    end.

