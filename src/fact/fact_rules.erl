-module(fact_rules).

%% The deterministic half of extraction: turn one sentence into one #fact{}.
%%
%% Rules run in a fixed order and each one *claims* the token indices it
%% consumed, so no two slots can quote the same words. The order is not
%% arbitrary:
%%
%%   why, how  first  -- they are clause-level and marker-anchored, running to
%%                       the end of a clause. If a later rule took words out
%%                       of the middle of "because the sheep got out", the
%%                       clause would come back with holes in it.
%%   when, where       -- phrase-level and highly distinctive.
%%   who               -- usually a single leading noun phrase.
%%   what        last  -- the only rule allowed to fall back to "whatever is
%%                       left", so it must see the leftovers.
%%
%% Every slot is allowed to come back undefined. A sentence that fills nothing
%% is not a failure, it just scores low, and min_confidence decides whether it
%% is worth storing.

-include("fact.hrl").

-export([extract/2, extract_all/2, stem/1, stems/1]).

%% Slot weights, summed into #fact.confidence. `what' is worth most because a
%% fact with no predicate is barely a fact; `how' least because the manner
%% markers ("with", "by") are the ones most likely to misfire.
-define(W_WHAT,  25).
-define(W_WHEN,  20).
-define(W_WHERE, 18).
-define(W_WHY,   17).
-define(W_WHO,   15).
-define(W_HOW,   10).

%% `what' claimed nothing but leftovers -- worth a fraction of a real
%% verb-anchored predicate.
-define(W_WHAT_FALLBACK, 8).

-define(MAX_SLOT_BYTES, 300).

-record(s, {toks = [], ctx = #{}, claimed = #{}, slots = #{}, score = 0}).

%%--------------------------------------------------------------------
%% API
%%--------------------------------------------------------------------

%% Ctx: #{speaker, username, chat_id, said_at, created_at}
-spec extract_all(binary(), map()) -> [#fact{}].
extract_all(Text, Ctx) ->
    [F || S <- fact_text:sentences(Text),
          F <- [extract(S, Ctx)],
          F =/= none].

-spec extract(binary(), map()) -> #fact{} | none.
extract(Sentence, Ctx) ->
    case fact_text:tokens(Sentence) of
        [] ->
            none;
        Toks ->
            S = lists:foldl(fun(Rule, Acc) -> apply_rule(Rule, Acc) end,
                            #s{toks = Toks, ctx = Ctx},
                            [fun why_rule/1, fun how_rule/1, fun when_rule/1,
                             fun where_rule/1, fun who_rule/1, fun what_rule/1]),
            build(Sentence, Toks, S, Ctx)
    end.

apply_rule(Rule, S) ->
    case Rule(S) of
        none ->
            S;
        {Slots, Weight, Indices} ->
            S#s{slots = maps:merge(S#s.slots, Slots),
                score = S#s.score + Weight,
                claimed = claim(Indices, S#s.claimed)}
    end.

build(Sentence, Toks, S, Ctx) ->
    Slots = S#s.slots,
    #fact{id = new_id(),
          created_at = maps:get(created_at, Ctx, erlang:system_time(second)),
          said_at = maps:get(said_at, Ctx, erlang:system_time(second)),
          speaker = maps:get(speaker, Ctx, user),
          username = maps:get(username, Ctx, <<"unknown">>),
          chat_id = maps:get(chat_id, Ctx, undefined),
          source = rule,
          who = slot(who, Slots),
          what = slot(what, Slots),
          when_text = slot(when_text, Slots),
          when_at = maps:get(when_at, Slots, undefined),
          where = slot(where, Slots),
          how = slot(how, Slots),
          why = slot(why, Slots),
          text = Sentence,
          keywords = keywords(Toks),
          confidence = min(100, S#s.score)}.

slot(Key, Slots) ->
    case maps:get(Key, Slots, undefined) of
        undefined -> undefined;
        <<>> -> undefined;
        V -> trunc_slot(V)
    end.

trunc_slot(V) when byte_size(V) =< ?MAX_SLOT_BYTES -> V;
trunc_slot(V) -> <<(binary:part(V, 0, ?MAX_SLOT_BYTES))/binary, "...">>.

new_id() ->
    {erlang:system_time(microsecond), erlang:unique_integer([monotonic])}.

%%--------------------------------------------------------------------
%% why: <causal marker> <clause>
%%--------------------------------------------------------------------

why_rule(S) ->
    case find_marker(causal, unclaimed(S)) of
        none ->
            none;
        {MarkerIdxs, Rest} ->
            case clause(Rest) of
                [] -> none;
                Clause -> {#{why => fact_text:join(Clause)}, ?W_WHY,
                           MarkerIdxs ++ idxs(Clause)}
            end
    end.

%%--------------------------------------------------------------------
%% how: <manner marker> <phrase>
%%--------------------------------------------------------------------

how_rule(S) ->
    case find_manner(unclaimed(S)) of
        none ->
            none;
        {MarkerIdxs, Rest} ->
            case clause(Rest) of
                [] -> none;
                Clause -> {#{how => fact_text:join(Clause)}, ?W_HOW,
                           MarkerIdxs ++ idxs(Clause)}
            end
    end.

%% "by" is the problem child: "fixed by Wade" is an agent, not a manner. If
%% what follows looks like a person, leave the whole thing for who_rule.
find_manner(Toks) ->
    case find_marker(manner, Toks) of
        none ->
            none;
        {MarkerIdxs, Rest} = Hit ->
            case is_agentive(MarkerIdxs, Toks, Rest) of
                true ->
                    %% Skip past it and try again further along.
                    case drop_through(MarkerIdxs, Toks) of
                        [] -> none;
                        Tail -> find_manner(Tail)
                    end;
                false ->
                    Hit
            end
    end.

is_agentive(MarkerIdxs, Toks, Rest) ->
    Marker = [maps:get(lower, T) || T <- Toks, lists:member(maps:get(i, T), MarkerIdxs)],
    Marker =:= [<<"by">>] andalso
        case Rest of
            [#{lower := L, flags := F} | _] ->
                lists:member(cap, F) orelse fact_dict:is(pronouns, L);
            _ ->
                false
        end.

drop_through(Idxs, Toks) ->
    Last = lists:max(Idxs),
    [T || #{i := I} = T <- Toks, I > Last].

%%--------------------------------------------------------------------
%% when
%%--------------------------------------------------------------------

when_rule(S) ->
    Toks = unclaimed(S),
    case first_hit([fun explicit_datetime/1,
                    fun relative_phrase/1,
                    fun time_phrase/1,
                    fun bare_time_word/1], Toks) of
        none ->
            none;
        {Text, Matched} ->
            SaidAt = maps:get(said_at, S#s.ctx, erlang:system_time(second)),
            Slots = case fact_time:resolve(Text, SaidAt) of
                        undefined -> #{when_text => Text};
                        At -> #{when_text => Text, when_at => At}
                    end,
            %% Swallow a leading "at"/"on"/"by" too. It belongs to the time
            %% phrase, and leaving it behind strands it in the middle of
            %% `what' ("called at about the car").
            {Slots, ?W_WHEN, idxs(Matched) ++ temporal_prep(Toks, Matched)}
    end.

temporal_prep(Toks, Matched) ->
    Before = lists:min(idxs(Matched)) - 1,
    case [T || #{i := I} = T <- Toks, I =:= Before] of
        [#{lower := L}] ->
            case lists:member(L, [<<"at">>, <<"on">>, <<"by">>, <<"in">>,
                                  <<"since">>, <<"until">>, <<"till">>]) of
                true -> [Before];
                false -> []
            end;
        _ ->
            []
    end.

%% 12/03/2026, 2026-08-28, 10:30, 3pm, 7:45am
explicit_datetime(Toks) ->
    case [T || T <- Toks, is_datetime_token(maps:get(lower, T))] of
        [] -> none;
        [T | _] -> {maps:get(raw, T), [T]}
    end.

is_datetime_token(L) ->
    re:run(L, "^\\d{1,2}[/-]\\d{1,2}([/-]\\d{2,4})?$", [{capture, none}]) =:= match
        orelse re:run(L, "^\\d{4}-\\d{2}-\\d{2}$", [{capture, none}]) =:= match
        orelse re:run(L, "^\\d{1,2}(:\\d{2})?(am|pm)$", [{capture, none}]) =:= match
        orelse re:run(L, "^\\d{1,2}:\\d{2}$", [{capture, none}]) =:= match.

%% "3 days ago", "in 2 weeks"
relative_phrase(Toks) ->
    scan(Toks, fun(Window) ->
        case Window of
            [#{lower := N, flags := F}, #{lower := U}, #{lower := <<"ago">>}] = W ->
                case lists:member(num, F) andalso is_unit(U) of
                    true -> {join_lower([N, U, <<"ago">>]), W};
                    false -> none
                end;
            [#{lower := <<"in">>}, #{lower := N, flags := F}, #{lower := U}] = W ->
                case lists:member(num, F) andalso is_unit(U) of
                    true -> {join_lower([<<"in">>, N, U]), W};
                    false -> none
                end;
            _ ->
                none
        end
    end, 3).

is_unit(U) ->
    lists:member(U, [<<"second">>, <<"seconds">>, <<"minute">>, <<"minutes">>,
                     <<"hour">>, <<"hours">>, <<"day">>, <<"days">>,
                     <<"week">>, <<"weeks">>, <<"fortnight">>, <<"fortnights">>,
                     <<"month">>, <<"months">>, <<"year">>, <<"years">>]).

%% "next tuesday", "last night", "this morning"
relative_bigram([#{lower := R} = A, #{lower := W} = B]) ->
    case fact_dict:is(time_relatives, R) andalso fact_dict:is(time_words, W) of
        true -> {join_lower([R, W]), [A, B]};
        false -> none
    end;
relative_bigram(_) ->
    none.

%% Multi-word entries straight out of time_words.txt ("tomorrow night"), then
%% relative bigrams ("next week"). Both must be tried before bare_time_word/1,
%% or "next week" comes back as the far less useful "week".
time_phrase(Toks) ->
    case match_phrase_only(time_words, Toks) of
        none -> scan(Toks, fun relative_bigram/1, 2);
        Hit -> Hit
    end.

bare_time_word(Toks) ->
    case [T || T <- Toks, fact_dict:is(time_words, maps:get(lower, T))] of
        [] -> none;
        [T | _] -> {maps:get(lower, T), [T]}
    end.

%%--------------------------------------------------------------------
%% where
%%--------------------------------------------------------------------

where_rule(S) ->
    Toks = unclaimed(S),
    case first_hit([fun prepositional_place/1, fun bare_place/1], Toks) of
        none -> none;
        {Text, Matched} -> {#{where => Text}, ?W_WHERE, idxs(Matched)}
    end.

%% "at the back paddock", "in Adelaide", "near the dam"
prepositional_place(Toks) ->
    case lists:splitwith(fun(T) -> not is_place_prep(T) end, Toks) of
        {_, []} ->
            none;
        {_, [Prep | Rest]} ->
            case place_phrase(Rest) of
                [] ->
                    %% This preposition led nowhere; look past it.
                    prepositional_place(Rest);
                Phrase ->
                    {fact_text:join(Phrase), [Prep | Phrase]}
            end
    end.

is_place_prep(#{lower := L, flags := F}) ->
    fact_dict:is(place_preps, L) andalso not lists:member(cap, F).

%% After the preposition, accept either a gazetteer hit or a capitalised run,
%% optionally introduced by a determiner. Anything else means the preposition
%% was temporal ("at 3pm") or idiomatic ("in fact"), not locative.
place_phrase(Toks) ->
    {Det, Rest} = take_determiner(Toks),
    case match_phrase(places, Rest) of
        {_Text, Matched} ->
            Det ++ Matched;
        none ->
            case lists:takewhile(fun(T) -> lists:member(cap, maps:get(flags, T)) end, Rest) of
                [] -> [];
                Caps -> case is_time_ish(Caps) of
                            true -> [];
                            false -> Det ++ Caps
                        end
            end
    end.

take_determiner([#{lower := L} = T | Rest]) ->
    case lists:member(L, [<<"the">>, <<"a">>, <<"an">>, <<"my">>, <<"our">>,
                          <<"his">>, <<"her">>, <<"their">>, <<"your">>]) of
        true -> {[T], Rest};
        false -> {[], [T | Rest]}
    end;
take_determiner([]) ->
    {[], []}.

%% "on Monday" is capitalised but is a date, not a place.
is_time_ish(Toks) ->
    lists:any(fun(#{lower := L}) -> fact_dict:is(time_words, L) end, Toks).

%% A gazetteer place standing on its own: "Adelaide was stinking hot".
bare_place(Toks) ->
    case match_phrase(places, Toks) of
        none -> none;
        {Text, Matched} -> {Text, Matched}
    end.

%%--------------------------------------------------------------------
%% who
%%--------------------------------------------------------------------

who_rule(S) ->
    Toks = unclaimed(S),
    case first_hit([fun mention/1, fun titled_name/1,
                    fun proper_name/1, fun leading_name/1], Toks) of
        {Text, Matched} ->
            {#{who => Text}, ?W_WHO, idxs(Matched)};
        none ->
            %% Fall back to resolving a first-person pronoun against whoever
            %% is speaking: "I" from the user is the user, "I" from the bot is
            %% the bot. This is exactly why #fact.speaker has to be stored.
            case pronoun_subject(Toks, S#s.ctx) of
                none -> none;
                {Text, Matched} -> {#{who => Text}, ?W_WHO, idxs(Matched)}
            end
    end.

mention(Toks) ->
    case [T || T <- Toks, lists:member(mention, maps:get(flags, T))] of
        [] -> none;
        [T | _] -> {strip_at(maps:get(raw, T)), [T]}
    end.

strip_at(<<"@", Rest/binary>>) -> Rest;
strip_at(B) -> B.

%% "Dr Nguyen", "Aunt Marge"
titled_name(Toks) ->
    scan(Toks, fun([#{lower := L} = A, #{flags := F} = B]) ->
                   case fact_dict:is(titles, L) andalso lists:member(cap, F) of
                       true -> {fact_text:join([A, B]), [A, B]};
                       false -> none
                   end;
                  (_) -> none
               end, 2).

%% A capitalised run that is not sentence-initial. Mid-sentence capitals are
%% a strong name signal; sentence-initial ones are just how sentences start.
proper_name(Toks) ->
    case capitalised_runs([T || #{i := I} = T <- Toks, I > 1]) of
        [] -> none;
        [Run | _] -> {fact_text:join(Run), Run}
    end.

%% A sentence-initial capital *is* a name if the word is not ordinary English
%% and a verb follows it -- "Wade fixed the fence" yes, "The fence broke" no
%% (stopword), "Good to hear" no (nothing it could be the subject of).
%%
%% The subject-verb shape is the part that earns its keep: without it every
%% capitalised opener the dictionaries happen not to contain becomes a
%% person, and chat is full of them.
leading_name([#{i := 1, lower := L, flags := F} = T | Rest]) ->
    case lists:member(cap, F) andalso is_unknown_word(L)
         andalso verb_follows(Rest) of
        true -> {maps:get(raw, T), [T]};
        false -> none
    end;
leading_name(_) ->
    none.

%% Allow a word or two in between, for "Wade and Sarah fixed it" and
%% "Bazza finally showed up", but stop at "to": the verb in "Good to hear" is
%% an infinitive with no subject, and counting it would let every capitalised
%% adjective through as a name.
verb_follows(Toks) ->
    Before = lists:takewhile(fun(#{lower := L}) -> L =/= <<"to">> end, Toks),
    lists:any(fun is_verb/1, lists:sublist(Before, 3)).

is_unknown_word(L0) ->
    L = base(L0),
    byte_size(L) > 1
        andalso not fact_dict:is(stopwords, L)
        andalso not lists:any(fun(C) -> fact_dict:is(verbs, C) end, stems(L))
        andalso not fact_dict:is(places, L)
        andalso not fact_dict:is(time_words, L)
        andalso not fact_dict:is(pronouns, L).

capitalised_runs(Toks) ->
    Runs = split_runs(Toks, [], []),
    [R || R <- Runs, R =/= [], not is_time_ish(R)].

split_runs([], Cur, Acc) ->
    lists:reverse(add_run(Cur, Acc));
split_runs([#{flags := F} = T | Rest], Cur, Acc) ->
    case lists:member(cap, F) of
        true  -> split_runs(Rest, [T | Cur], Acc);
        false -> split_runs(Rest, [], add_run(Cur, Acc))
    end.

add_run([], Acc) -> Acc;
add_run(Cur, Acc) -> [lists:reverse(Cur) | Acc].

pronoun_subject(Toks, Ctx) ->
    Firsts = [<<"i">>, <<"we">>, <<"my">>, <<"our">>, <<"me">>, <<"us">>],
    case [T || #{lower := L} = T <- Toks, lists:member(base(L), Firsts)] of
        [] -> none;
        [T | _] -> {maps:get(username, Ctx, <<"unknown">>), [T]}
    end.

%%--------------------------------------------------------------------
%% what
%%--------------------------------------------------------------------

what_rule(S) ->
    Toks = unclaimed(S),
    case lists:splitwith(fun(T) -> not is_verb(T) end, Toks) of
        {_, []} ->
            %% No verb anywhere. Keep the leftovers rather than nothing --
            %% "back from the shops" is still worth recording -- but score it
            %% as the guess it is.
            case clause(Toks) of
                [] -> none;
                Rest -> {#{what => fact_text:join(Rest)}, ?W_WHAT_FALLBACK, idxs(Rest)}
            end;
        {Before, [Verb | After]} ->
            %% Normally `what' is just the predicate, because who_rule has
            %% already taken the subject. When it hasn't -- "The fence broke"
            %% has no name in it -- keep the words in front of the verb, or
            %% the fact records a break with nothing that broke.
            Lead = case maps:is_key(who, S#s.slots) of
                       true -> [];
                       false -> Before
                   end,
            Predicate = Lead ++ [Verb | clause(After)],
            {#{what => fact_text:join(Predicate)}, ?W_WHAT, idxs(Predicate)}
    end.

is_verb(#{lower := L}) ->
    lists:any(fun(C) -> fact_dict:is(verbs, C) end, stems(L)).

%% All the base forms a surface word might reduce to, cheapest first. "moved"
%% needs both the plain strip ("mov") and the silent-e restore ("move"); only
%% trying one of them was letting every regular -e verb through as a non-verb.
-spec stems(binary()) -> [binary()].
stems(W) ->
    Base = base(W),
    lists:usort([Base | suffix_stems(Base)]).

suffix_stems(W) when byte_size(W) < 4 ->
    [];
suffix_stems(W) ->
    case W of
        <<B:(byte_size(W) - 3)/binary, "ies">> -> [<<B/binary, "y">>, <<B/binary, "ie">>];
        <<B:(byte_size(W) - 3)/binary, "ing">> -> [B, <<B/binary, "e">>, undouble(B)];
        <<B:(byte_size(W) - 2)/binary, "ed">> -> [B, <<B/binary, "e">>, undouble(B)];
        <<B:(byte_size(W) - 2)/binary, "es">> -> [B, <<B/binary, "e">>];
        <<B:(byte_size(W) - 1)/binary, "s">> -> [B];
        _ -> []
    end.

%% Drop a contraction tail: "i'll" -> "i", "don't" -> "don". Without this the
%% pronoun and name rules both misfire on the most common words in chat.
-spec base(binary()) -> binary().
base(W) ->
    case binary:split(W, <<"'">>) of
        [Head, _Tail] when byte_size(Head) > 0 -> Head;
        _ -> W
    end.

%% Crude morphology: enough to get "fixed"/"fixing"/"fixes" back to "fix".
%% Irregular forms ("went", "brought") are listed in verbs.txt outright
%% because no suffix rule recovers them.
-spec stem(binary()) -> binary().
stem(W) ->
    case suffix_stems(base(W)) of
        [] -> base(W);
        [First | _] -> First
    end.

%% "stopped" -> "stopp" -> "stop". Only when the doubled letter is a
%% consonant, so "seed" is left alone.
undouble(Base) when byte_size(Base) >= 3 ->
    Size = byte_size(Base),
    case Base of
        <<Head:(Size - 2)/binary, C:8, C:8>> ->
            case lists:member(C, "bdfglmnprst") of
                true -> <<Head/binary, C:8>>;
                false -> Base
            end;
        _ ->
            Base
    end;
undouble(Base) ->
    Base.

%%--------------------------------------------------------------------
%% Keywords (the recall index)
%%--------------------------------------------------------------------

keywords(Toks) ->
    Words = [strip_at(maps:get(lower, T)) || T <- Toks],
    lists:usort([W || W <- Words, keyword_worthy(W)]).

keyword_worthy(W0) ->
    W = base(W0),
    byte_size(W) >= 3
        andalso not fact_dict:is(stopwords, W)
        andalso not fact_dict:is(pronouns, W).

%%--------------------------------------------------------------------
%% Token plumbing
%%--------------------------------------------------------------------

unclaimed(#s{toks = Toks, claimed = Claimed}) ->
    [T || #{i := I} = T <- Toks, not maps:is_key(I, Claimed)].

idxs(Toks) -> [maps:get(i, T) || T <- Toks].

claim(Idxs, Claimed) ->
    lists:foldl(fun(I, Acc) -> Acc#{I => true} end, Claimed, Idxs).

%% Tokens up to and including the first one flagged as ending a clause.
clause(Toks) ->
    clause(Toks, []).

clause([], Acc) ->
    lists:reverse(Acc);
clause([#{flags := F} = T | Rest], Acc) ->
    case lists:member(break, F) of
        true -> lists:reverse([T | Acc]);
        false -> clause(Rest, [T | Acc])
    end.

first_hit([], _Toks) -> none;
first_hit([F | Rest], Toks) ->
    case F(Toks) of
        none -> first_hit(Rest, Toks);
        Hit -> Hit
    end.

%% Slide a window of N tokens along, returning the first hit. Windows are
%% built from consecutive *indices*, so a claimed gap breaks the window
%% instead of silently splicing across it.
scan(Toks, Fun, N) ->
    scan_(Toks, Fun, N).

scan_(Toks, _Fun, N) when length(Toks) < N ->
    none;
scan_(Toks, Fun, N) ->
    Window = lists:sublist(Toks, N),
    case contiguous(Window) andalso Fun(Window) of
        false -> scan_(tl(Toks), Fun, N);
        none -> scan_(tl(Toks), Fun, N);
        Hit -> Hit
    end.

contiguous([_]) -> true;
contiguous([#{i := A}, #{i := B} = T | Rest]) ->
    B =:= A + 1 andalso contiguous([T | Rest]);
contiguous([]) -> true.

%% Longest-first match of a multi-word dictionary entry, falling back to a
%% single word. Matched text is returned in its original casing -- the
%% dictionaries are lowercased for lookup, but "Brisbane" should come back out
%% of a slot looking like a place name.
match_phrase(Dict, Toks) ->
    case match_phrase_only(Dict, Toks) of
        none ->
            case [T || T <- Toks, fact_dict:is(Dict, maps:get(lower, T))] of
                [] -> none;
                [T | _] -> {maps:get(raw, T), [T]}
            end;
        Hit ->
            Hit
    end.

%% Multi-word entries only. Separate from match_phrase/2 because the time
%% rules need "is there a phrase here" answered without a single-word
%% consolation prize.
match_phrase_only(Dict, Toks) ->
    first_phrase(fact_dict:phrases(Dict), Toks).

first_phrase([], _Toks) ->
    none;
first_phrase([Phrase | Rest], Toks) ->
    case scan(Toks, fun(Window) -> phrase_eq(Phrase, Window) end, length(Phrase)) of
        none -> first_phrase(Rest, Toks);
        Hit -> Hit
    end.

phrase_eq(Phrase, Window) ->
    case [maps:get(lower, T) || T <- Window] of
        Phrase -> {fact_text:join(Window), Window};
        _ -> none
    end.

%% Find the first occurrence of any marker from Dict; return the marker's
%% indices and the tokens after it.
find_marker(Dict, Toks) ->
    case match_phrase(Dict, Toks) of
        none ->
            none;
        {_Text, Matched} ->
            Last = lists:max(idxs(Matched)),
            {idxs(Matched), [T || #{i := I} = T <- Toks, I > Last]}
    end.

join_lower(Words) ->
    iolist_to_binary(lists:join(<<" ">>, Words)).
