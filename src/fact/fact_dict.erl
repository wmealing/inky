-module(fact_dict).

%% Word lists from priv/dict, loaded once into persistent_term.
%%
%% persistent_term rather than ETS or a gen_server because these are written
%% once at startup and then read from whichever process happens to be running
%% -- fact_extractor, but also anything calling fact_rules:extract/2 directly
%% from the shell. Reads are zero-copy and need no process to be alive.
%%
%% Each list is split into single words (an O(1) map lookup) and multi-word
%% phrases like "next tuesday" or "as a result of" (matched longest-first, so
%% "as a result of" wins over "as a result").

-export([load/0, load/1, loaded/0, is/2, words/1, phrases/1, dicts/0]).

-define(PT_KEY(Name), {?MODULE, Name}).

dicts() ->
    [stopwords, pronouns, titles, place_preps, places,
     time_words, time_relatives, causal, manner, verbs].

-spec loaded() -> boolean().
loaded() ->
    persistent_term:get(?PT_KEY(stopwords), undefined) =/= undefined.

-spec load() -> ok | {error, term()}.
load() ->
    case dict_dir() of
        {ok, Dir} -> load(Dir);
        Error -> Error
    end.

-spec load(file:filename()) -> ok.
load(Dir) ->
    lists:foreach(fun(Name) -> load_one(Dir, Name) end, dicts()),
    ok.

load_one(Dir, Name) ->
    File = filename:join(Dir, atom_to_list(Name) ++ ".txt"),
    Entries = read_entries(File),
    {Words, Phrases} = partition(Entries),
    persistent_term:put(?PT_KEY(Name), {Words, Phrases}).

read_entries(File) ->
    case file:read_file(File) of
        {ok, Bin} ->
            Lines = binary:split(Bin, [<<"\n">>, <<"\r\n">>], [global]),
            [normalise(L) || L <- Lines, normalise(L) =/= <<>>];
        {error, Reason} ->
            io:format("FACT_DICT: cannot read ~s (~p)~n", [File, Reason]),
            []
    end.

normalise(Line) ->
    iolist_to_binary(string:lowercase(string:trim(Line))).

%% Phrases are kept as token lists and sorted longest-first so the greedy
%% matcher in fact_rules tries "as a result of" before "as a result".
partition(Entries) ->
    {Single, Multi} =
        lists:foldl(fun(E, {S, M}) ->
                        case binary:split(E, <<" ">>, [global]) of
                            [_] -> {S#{E => true}, M};
                            Parts -> {S, [Parts | M]}
                        end
                    end, {#{}, []}, Entries),
    Sorted = lists:sort(fun(A, B) -> length(A) >= length(B) end, Multi),
    {Single, Sorted}.

%% is(places, <<"adelaide">>) -> true. Word must already be lowercased.
-spec is(atom(), binary()) -> boolean().
is(Name, Word) ->
    maps:is_key(Word, words(Name)).

-spec words(atom()) -> #{binary() => true}.
words(Name) ->
    element(1, get_dict(Name)).

-spec phrases(atom()) -> [[binary()]].
phrases(Name) ->
    element(2, get_dict(Name)).

%% Load lazily if nobody called load/0 first -- keeps fact_rules usable from a
%% bare shell without the application running.
get_dict(Name) ->
    case persistent_term:get(?PT_KEY(Name), undefined) of
        undefined ->
            load(),
            persistent_term:get(?PT_KEY(Name), {#{}, []});
        Dict ->
            Dict
    end.

%%--------------------------------------------------------------------
%% Locating priv/dict
%%--------------------------------------------------------------------

%% code:priv_dir/1 only works once inky is loaded as an application. Falling
%% back to the beam's own location keeps `erl -pa ebin' working, which is how
%% the rules get poked at during tuning.
dict_dir() ->
    Candidates = [from_priv_dir(), from_beam_path()],
    case [D || D <- Candidates, D =/= undefined, filelib:is_dir(D)] of
        [Found | _] -> {ok, Found};
        [] -> {error, dict_dir_not_found}
    end.

from_priv_dir() ->
    case code:priv_dir(inky) of
        {error, _} -> undefined;
        Dir -> filename:join(Dir, "dict")
    end.

from_beam_path() ->
    case code:which(?MODULE) of
        Beam when is_list(Beam) ->
            filename:join([filename:dirname(Beam), "..", "priv", "dict"]);
        _ ->
            undefined
    end.
