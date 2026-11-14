-module(memory_store).
-behaviour(gen_server).

%% What the user asked to be remembered ("remember that the pump was serviced
%% in March"): the exact words, never inferred from conversation. Kept in DETS
%% (data/memory.dets, the `memory' setting `file'), so it survives restarts and
%% deploys. One list for the household: the model's recall_memory tool doesn't
%% know which chat it is answering, and there is one owner.
%%
%% Private memories (private/1) are never handed to the model on their own:
%% anything with a password, code, PIN and the like in it, or saved with
%% "remember privately". memory and memory_tool hold them back; the user still
%% gets them by asking the memory route.
%%
%% Search is by words: lowercased, stopwords dropped, a plural "s" ignored, a
%% memory ranked by how many of the query's words it has. At this size (dozens,
%% not millions) every search reads the whole table.

-export([start_link/0, start_link/1, add/2, add/3, list/0, forget/1, search/1, private/1]).
-export([init/1, handle_call/3, handle_cast/2, terminate/2]).
%% Pure, for tests.
-export([rank/2, words/1]).

-define(TABLE, memory).
-define(DEFAULT_FILE, "data/memory.dets").
-define(MAX_FOUND, 10).
%% Words (after words/1) that make a memory private.
-define(SENSITIVE, [<<"password">>, <<"passwd">>, <<"passcode">>, <<"passphrase">>, <<"pin">>,
                    <<"code">>, <<"secret">>, <<"combination">>, <<"login">>]).
-define(STOPWORDS, [<<"the">>, <<"a">>, <<"an">>, <<"and">>, <<"or">>, <<"of">>, <<"to">>,
                    <<"in">>, <<"on">>, <<"at">>, <<"for">>, <<"is">>, <<"was">>, <<"are">>,
                    <<"were">>, <<"be">>, <<"it">>, <<"that">>, <<"this">>, <<"my">>,
                    <<"our">>, <<"i">>, <<"we">>, <<"you">>, <<"me">>, <<"with">>,
                    <<"about">>, <<"what">>, <<"when">>, <<"where">>, <<"did">>, <<"do">>,
                    <<"have">>, <<"has">>, <<"had">>]).

-type memory() :: #{id := pos_integer(), text := binary(), by := binary(), at := integer(),
                    private => boolean()}.
-export_type([memory/0]).

start_link() ->
    start_link(#{}).

%% Opts: file, instead of the setting (tests).
start_link(Opts) ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, Opts, []).

%% The same words again (ignoring case and spacing) give back the one kept.
-spec add(binary(), binary()) -> {ok | already, memory()} | {error, term()}.
add(By, Text) ->
    add(By, Text, false).

%% Private: true keeps it from the model even without a sensitive word.
-spec add(binary(), binary(), boolean()) -> {ok | already, memory()} | {error, term()}.
add(By, Text, Private) ->
    gen_server:call(?MODULE, {add, By, Text, Private}).

%% Marked private when saved, or about a password, code, PIN and the like.
-spec private(memory()) -> boolean().
private(#{text := Text} = M) ->
    maps:get(private, M, false) orelse
        lists:any(fun(W) -> lists:member(W, ?SENSITIVE) end, words(Text)).

%% Everything, oldest first.
-spec list() -> [memory()].
list() ->
    gen_server:call(?MODULE, list).

%% By number, or by words it contains (all of them). One match is forgotten;
%% more than one comes back to choose between.
-spec forget(pos_integer() | binary()) -> {ok, memory()} | not_found | {ambiguous, [memory()]}.
forget(Which) ->
    gen_server:call(?MODULE, {forget, Which}).

%% The best matches for some words, best first.
-spec search(binary()) -> [memory()].
search(Query) ->
    rank(Query, list()).

init(Opts) ->
    File = maps:get(file, Opts, inky_env:get([memory, file], ?DEFAULT_FILE)),
    ok = filelib:ensure_dir(File),
    {ok, ?TABLE} = dets:open_file(?TABLE, [{file, File}, {type, set}, {repair, true}]),
    {ok, File}.

handle_call({add, By, Text, Private}, _From, S) ->
    case [M || #{text := T} = M <- all(), same(T, Text)] of
        [Kept | _] ->
            {reply, {already, Kept}, S};
        [] ->
            M = #{id => next_id(), text => Text, by => By, at => erlang:system_time(second),
                  private => Private},
            case dets:insert(?TABLE, {maps:get(id, M), M}) of
                ok -> dets:sync(?TABLE), {reply, {ok, M}, S};
                Error -> {reply, Error, S}
            end
    end;
handle_call(list, _From, S) ->
    {reply, all(), S};
handle_call({forget, Which}, _From, S) ->
    case matching(all(), Which) of
        [] -> {reply, not_found, S};
        [#{id := Id} = M] ->
            dets:delete(?TABLE, Id),
            dets:sync(?TABLE),
            {reply, {ok, M}, S};
        Several -> {reply, {ambiguous, Several}, S}
    end.

handle_cast(_Msg, S) ->
    {noreply, S}.

terminate(_Reason, _S) ->
    dets:close(?TABLE).

all() ->
    lists:sort(fun(#{id := A}, #{id := B}) -> A =< B end,
               [M || {_, M} <- dets:match_object(?TABLE, '_')]).

same(A, B) ->
    Norm = fun(T) -> string:lowercase(re:replace(string:trim(T), "\\s+", " ", [global, unicode, {return, binary}])) end,
    Norm(A) =:= Norm(B).

next_id() ->
    1 + lists:max([0 | [Id || {Id, _} <- dets:match_object(?TABLE, '_')]]).

matching(All, Id) when is_integer(Id) ->
    [M || #{id := I} = M <- All, I =:= Id];
matching(All, Words) ->
    case words(Words) of
        [] -> [];
        Want -> [M || #{text := T} = M <- All, Want -- words(T) =:= []]
    end.

%%--------------------------------------------------------------------
%% Search (pure)

-spec rank(binary(), [memory()]) -> [memory()].
rank(Query, Memories) ->
    case words(Query) of
        [] -> [];
        Want ->
            Scored = [{length([W || W <- Want, lists:member(W, words(T))]), Id, M}
                      || #{id := Id, text := T} = M <- Memories],
            Hits = lists:reverse(lists:sort([{N, Id, M} || {N, Id, M} <- Scored, N > 0])),
            [M || {_, _, M} <- lists:sublist(Hits, ?MAX_FOUND)]
    end.

%% "The pumps were serviced" -> [<<"pump">>, <<"serviced">>].
-spec words(binary()) -> [binary()].
words(Text) ->
    Lower = string:lowercase(unicode:characters_to_binary(Text)),
    lists:usort([singular(W) || W <- re:split(Lower, "[^[:alnum:]]+", [unicode, ucp, trim]),
                                byte_size(W) > 1, not lists:member(W, ?STOPWORDS)]).

singular(W) when byte_size(W) > 3 ->
    case binary:last(W) of
        $s -> binary:part(W, 0, byte_size(W) - 1);
        _ -> W
    end;
singular(W) ->
    W.
