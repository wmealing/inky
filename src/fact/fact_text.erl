-module(fact_text).

%% Sentence splitting and tokenisation for the fact extractor.
%%
%% Works on lists of unicode code points internally rather than on raw bytes:
%% Telegram messages routinely carry accented names and emoji, and
%% binary:split/2 on a multi-byte character produces garbage that then gets
%% stored as a "fact" forever.

-export([sentences/1, tokens/1, join/1, span_text/3]).

-define(SENTENCE_ENDS, [$., $!, $?, $\n]).

%%--------------------------------------------------------------------
%% Sentences
%%--------------------------------------------------------------------

%% Split on . ! ? and newlines. Two things are deliberately not split:
%% abbreviations from the titles dictionary ("Dr. Nguyen") and decimals
%% ("it was 3.5 degrees"), both of which are common enough in chat to matter.
-spec sentences(binary()) -> [binary()].
sentences(Bin) when is_binary(Bin) ->
    case unicode:characters_to_list(Bin) of
        Chars when is_list(Chars) -> split_sentences(Chars, [], []);
        _ -> [Bin]   %% invalid encoding: treat the whole thing as one sentence
    end;
sentences(_) ->
    [].

split_sentences([], Cur, Acc) ->
    lists:reverse(emit(Cur, Acc));
split_sentences([C | Rest], Cur, Acc) ->
    case lists:member(C, ?SENTENCE_ENDS) of
        true ->
            case breaks_here(C, Cur, Rest) of
                true  -> split_sentences(Rest, [], emit([C | Cur], Acc));
                false -> split_sentences(Rest, [C | Cur], Acc)
            end;
        false ->
            split_sentences(Rest, [C | Cur], Acc)
    end.

%% Cur is reversed, so its head is the character immediately before C.
breaks_here($\n, _Cur, _Rest) -> true;
breaks_here($., Cur, Rest) ->
    not (is_decimal_point(Cur, Rest) orelse is_abbreviation(Cur));
breaks_here(_, _Cur, _Rest) -> true.

is_decimal_point([Prev | _], [Next | _]) ->
    is_digit(Prev) andalso is_digit(Next);
is_decimal_point(_, _) ->
    false.

is_abbreviation(Cur) ->
    Word = lists:reverse(lists:takewhile(fun is_word_char/1, Cur)),
    Word =/= [] andalso
        fact_dict:is(titles, unicode:characters_to_binary(string:lowercase(Word))).

emit(Cur, Acc) ->
    case string:trim(lists:reverse(Cur)) of
        [] -> Acc;
        Sentence -> [unicode:characters_to_binary(Sentence) | Acc]
    end.

%%--------------------------------------------------------------------
%% Tokens
%%--------------------------------------------------------------------

%% A token is #{i, raw, lower, flags}. Indices are 1-based and dense, so the
%% rules can claim spans by index and later rules can skip claimed ground.
%%
%% Internal punctuation is kept -- "12/03", "10:30", "wmealing@example.com",
%% "https://..." must survive as single tokens or the date and URL rules have
%% nothing to match. Only leading and trailing punctuation is trimmed, except
%% a leading @ which is what marks a mention.
%%
%% Punctuation between tokens is thrown away except for one bit that matters:
%% a token followed by a comma, semicolon, colon or dash gets the `break'
%% flag. The why/how rules run to the end of a *clause*, and without this
%% "I stayed home, the car is dead" would put the whole rest of the sentence
%% into one slot.
-spec tokens(binary()) -> [map()].
tokens(Bin) when is_binary(Bin) ->
    case unicode:characters_to_list(Bin) of
        Chars when is_list(Chars) -> index(split_tokens(Chars, [], []), 1, []);
        _ -> []
    end;
tokens(_) ->
    [].

split_tokens([], Cur, Acc) ->
    lists:reverse(push(Cur, false, Acc));
split_tokens([C | Rest], Cur, Acc) ->
    case is_token_char(C) of
        true ->
            split_tokens(Rest, [C | Cur], Acc);
        false ->
            {Seps, Tail} = lists:splitwith(fun(X) -> not is_token_char(X) end, Rest),
            Break = lists:any(fun is_break_char/1, [C | Seps]),
            split_tokens(Tail, [], push(Cur, Break, Acc))
    end.

push([], Break, Acc) ->
    mark_break(Break, Acc);
push(Cur, Break, Acc) ->
    case trim_edges(lists:reverse(Cur)) of
        %% A run that trims away to nothing was pure punctuation -- a bare
        %% "-" used as a dash. It is a clause boundary, but there is no token
        %% to hang the flag on, so it goes on the preceding one.
        [] -> mark_break(true, Acc);
        Word -> [{Word, Break} | Acc]
    end.

mark_break(false, Acc) -> Acc;
mark_break(true, [{Word, _} | Rest]) -> [{Word, true} | Rest];
mark_break(true, []) -> [].

%% Trailing punctuation always goes; leading punctuation goes unless it is the
%% @ of a mention.
trim_edges(Word) ->
    Front = case Word of
                [$@ | _] -> Word;
                _ -> lists:dropwhile(fun(C) -> not is_word_char(C) end, Word)
            end,
    lists:reverse(lists:dropwhile(fun(C) -> not is_word_char(C) end,
                                  lists:reverse(Front))).

index([], _I, Acc) ->
    lists:reverse(Acc);
index([{Word, Break} | Rest], I, Acc) ->
    Raw = unicode:characters_to_binary(Word),
    Lower = unicode:characters_to_binary(string:lowercase(Word)),
    index(Rest, I + 1, [#{i => I, raw => Raw, lower => Lower,
                          flags => flags(Word, Break)} | Acc]).

flags(Word, Break) ->
    Lower = string:lowercase(Word),
    lists:flatten([
        case Word of
            [C | _] -> case is_upper(C) of true -> [cap]; false -> [] end;
            _ -> []
        end,
        case lists:any(fun is_digit/1, Word) of true -> [num]; false -> [] end,
        case Word of [$@ | _] -> [mention]; _ -> [] end,
        case Break of true -> [break]; false -> [] end,
        case string:find(Lower, "://") =/= nomatch orelse
             lists:prefix("www.", Lower) of
            true -> [url];
            false -> []
        end
    ]).

%%--------------------------------------------------------------------
%% Helpers used by fact_rules
%%--------------------------------------------------------------------

%% Rebuild readable text from a run of tokens. This loses the original
%% whitespace, which is fine -- slot values are for reading, and the verbatim
%% sentence is kept separately in #fact.text.
-spec join([map()]) -> binary().
join(Toks) ->
    iolist_to_binary(lists:join(<<" ">>, [maps:get(raw, T) || T <- Toks])).

%% Text of tokens whose index falls in [From, To].
-spec span_text([map()], integer(), integer()) -> binary().
span_text(Toks, From, To) ->
    join([T || #{i := I} = T <- Toks, I >= From, I =< To]).

%%--------------------------------------------------------------------
%% Character classes
%%--------------------------------------------------------------------

is_token_char(C) ->
    is_word_char(C) orelse lists:member(C, "'@:/-_.&+").

is_word_char(C) ->
    is_digit(C) orelse is_letter(C).

is_digit(C) -> C >= $0 andalso C =< $9.

%% Clause boundaries. The em/en dashes are here because Telegram clients
%% helpfully substitute them for a typed "--".
is_break_char(C) ->
    lists:member(C, [$,, $;, $:, $-, 8211, 8212]).

%% Anything Unicode considers a letter, not just a-z -- names carry accents.
is_letter(C) when is_integer(C) ->
    string:lowercase([C]) =/= string:uppercase([C]) orelse
        (C >= $a andalso C =< $z) orelse (C >= $A andalso C =< $Z);
is_letter(_) ->
    false.

is_upper(C) when is_integer(C) ->
    is_letter(C) andalso string:uppercase([C]) =:= [C] andalso
        string:lowercase([C]) =/= [C];
is_upper(_) ->
    false.
