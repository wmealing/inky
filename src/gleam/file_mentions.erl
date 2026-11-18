-module(file_mentions).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([candidates/1, request/1]).
-moduledoc(~" File names in the bot's replies, and requests for a file. Only the words
 are looked at here; file_send checks which are real files it may send.

 candidates(Text): the words that look like a path (\"learning.md\",
 \"src/core/inky.erl\", \"`~/inky-work/todo.md`,\"), punctuation and quotes
 around them dropped, first mention only, in order. \"1/2\", \"3.5\" and URLs
 aren't.

 request(Text): the path in \"send me learning.md\", \"can you download
 notes/plan.txt?\", \"get me the file todo.md please\", \"/get learning.md\".
 Only one word after the verb, so \"send me the weather\" isn't one.

 Written in Gleam, compiled to src/gleam/file_mentions.erl. From Erlang,
 candidates(Text) -> [binary()], request(Text) -> {ok, Path} | {error, nil}.").

-spec looks_like_file(binary()) -> boolean().
-doc(~" A path with a slash and a letter in its last part, or a name with an
 extension that has a letter; never a URL.").
looks_like_file(Word) ->
    Has_letter = fun(S) ->
        _pipe = gleam@string:to_graphemes(S),
        gleam@list:any(_pipe, fun(G) ->
            string:lowercase(G) /= string:uppercase(G)
        end)
    end,
    Base = case begin
        _pipe = gleam@string:split(Word, ~"/"),
        gleam@list:last(_pipe)
    end of
        {ok, B} ->
            B;

        {error, nil} ->
            Word
    end,
    Extension = case gleam@string:split(Base, ~".") of
        [_] ->
            false;

        Parts ->
            case gleam@list:last(Parts) of
                {ok, Ext} ->
                    ((string:length(Ext) >= 1) andalso (string:length(Ext) =< 6)) andalso Has_letter(Ext);

                {error, nil} ->
                    false
            end
    end,
    Url = gleam_stdlib:contains_string(Word, ~"://") orelse gleam_stdlib:string_starts_with(Word, ~"www."),
    ((not Url andalso Has_letter(Word)) andalso (Base /= ~"")) andalso ((gleam_stdlib:contains_string(Word, ~"/") andalso Has_letter(Base)) orelse Extension).

-spec trim_start(binary(), binary()) -> binary().
trim_start(S, Chars) ->
    case gleam_stdlib:string_pop_grapheme(S) of
        {ok, {G, Rest}} ->
            case gleam_stdlib:contains_string(Chars, G) of
                true ->
                    trim_start(Rest, Chars);

                false ->
                    S
            end;

        {error, nil} ->
            S
    end.

-spec trim_end(binary(), binary()) -> binary().
trim_end(S, Chars) ->
    gleam@string:reverse(trim_start(gleam@string:reverse(S), Chars)).

-spec strip(binary()) -> binary().
-doc(~" Quotes, brackets and sentence punctuation around a word.").
strip(Word) ->
    _pipe = Word,
    _pipe@1 = trim_start(_pipe, ~"`'\"([<*_"),
    trim_end(_pipe@1, ~"`'\")]>*_,;:!?.").

-spec words(binary()) -> list(binary()).
words(Text) ->
    _pipe = Text,
    _pipe@1 = gleam@string:replace(_pipe, ~"\r", ~" "),
    _pipe@2 = gleam@string:replace(_pipe@1, ~"\n", ~" "),
    _pipe@3 = gleam@string:replace(_pipe@2, ~"\t", ~" "),
    _pipe@4 = gleam@string:split(_pipe@3, ~" "),
    gleam@list:filter(_pipe@4, fun(W) ->
        W /= ~""
    end).

-spec candidates(binary()) -> list(binary()).
candidates(Text) ->
    _pipe = Text,
    _pipe@1 = words(_pipe),
    _pipe@2 = gleam@list:map(_pipe@1, fun strip/1),
    _pipe@3 = gleam@list:filter(_pipe@2, fun looks_like_file/1),
    gleam@list:unique(_pipe@3).

-spec one_path(list(binary())) -> {ok, binary()} | {error, nil}.
one_path(Ws) ->
    case gleam@list:map(Ws, fun strip/1) of
        [Path] ->
            case looks_like_file(Path) of
                true ->
                    {ok, Path};

                false ->
                    {error, nil}
            end;

        _ ->
            {error, nil}
    end.

-spec drop_words(list(binary()), list(list(binary()))) -> list(binary()).
-doc(~" Ws without the first of Prefixes it starts with (in any case).").
drop_words(Ws, Prefixes) ->
    case Prefixes of
        [] ->
            Ws;

        [P | Others] ->
            N = erlang:length(P),
            case gleam@list:map(gleam@list:take(Ws, N), fun string:lowercase/1) =:= P of
                true ->
                    gleam@list:drop(Ws, N);

                false ->
                    drop_words(Ws, Others)
            end
    end.

-spec spoken(binary()) -> {ok, binary()} | {error, nil}.
-doc(~" \"please send me the file x.md please?\" -> \"x.md\".").
spoken(Text) ->
    Ws = begin
        _pipe = words(trim_end(gleam@string:trim(Text), ~"?!.")),
        drop_words(_pipe, [[~"please"], [~"can", ~"you"], [~"could", ~"you"]])
    end,
    case Ws of
        [Verb | Rest] ->
            case gleam@list:contains([~"send", ~"download", ~"get", ~"give"], string:lowercase(Verb)) of
                true ->
                    _pipe@1 = Rest,
                    _pipe@2 = drop_words(_pipe@1, [[~"me"]]),
                    _pipe@3 = drop_words(_pipe@2, [[~"the", ~"file"], [~"the"], [~"file"]]),
                    _pipe@4 = lists:reverse(_pipe@3),
                    _pipe@5 = drop_words(_pipe@4, [[~"please"]]),
                    _pipe@6 = lists:reverse(_pipe@5),
                    one_path(_pipe@6);

                false ->
                    {error, nil}
            end;

        [] ->
            {error, nil}
    end.

-spec request(binary()) -> {ok, binary()} | {error, nil}.
request(Text) ->
    case slash_command:parse(Text, [~"/get"]) of
        {ok, {args, Path}} ->
            one_path(words(Path));

        {ok, bare} ->
            {error, nil};

        {error, nil} ->
            spoken(Text)
    end.

