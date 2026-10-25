-module(track_erl).

%% Erlang-native tracking input: plain messages, from this node or any node in
%% the cluster. The in-BEAM counterpart of an MQTT topic.
%%
%% Registered as `track_inbox', and a member of pg group `track_inputs' in
%% scope `track', so a remote node needn't know which node runs inky:
%%
%%   %% on the remote node (same cookie):
%%   pg:start(track),                      %% join the scope once
%%   net_adm:ping('inky@nuc'),
%%   [Inbox | _] = pg:get_members(track, track_inputs),
%%   Inbox ! {observe, {ble, <<"tile:abcd">>}, {room, <<"lounge">>, 2.1}}.
%%
%% Accepted messages:
%%   {observe, Ident, Obs}
%%   {observe, Ident, Obs, ObservedAtSeconds}
%%   {observe, Ident, Obs, #{observed_at => Seconds, from => node()}}   %% both optional
%%
%% A bare `!' doesn't say who sent it; pass `from' to have history attribute
%% the observation to a node (track:observe/2,3 does this for you).
%%
%% Everything is validated before it reaches the engine. A bad message is
%% counted and logged (once per reason, then every ?LOG_EVERY), never crashes
%% anything. Distributed Erlang is full trust -- any node with the cookie can
%% do far worse than send a bad message -- so validation here is about bugs in
%% senders, not about security.

-behaviour(gen_server).
-behaviour(track_source).

-export([name/0, enabled/0, start_link/0, stats/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2]).

-define(FUTURE_SLACK_S, 60).
-define(LOG_EVERY, 100).

-record(state, {accepted = 0,
                rejected = #{},     %% Reason => Count
                by_node = #{}}).    %% From => {Count, LastSeen}

name() -> <<"erl">>.

%% Always on: it costs one idle process and is the test path for everything.
enabled() -> true.

start_link() ->
    gen_server:start_link({local, track_inbox}, ?MODULE, [], []).

stats() ->
    try gen_server:call(track_inbox, stats, 5000)
    catch exit:_ -> #{error => not_running}
    end.

init([]) ->
    Group = proplists:get_value(pg_group, track:cfg(erl, []), track_inputs),
    ok = pg:join(track, Group, self()),
    {ok, #state{}}.

handle_call(stats, _From, S) ->
    {reply, #{accepted => S#state.accepted,
              rejected => S#state.rejected,
              by_node => S#state.by_node}, S};
handle_call(_Req, _From, S) ->
    {reply, {error, unknown_request}, S}.

handle_cast(_Msg, S) ->
    {noreply, S}.

handle_info({observe, Ident, Obs}, S) ->
    {noreply, accept(Ident, Obs, #{}, S)};
handle_info({observe, Ident, Obs, At}, S) when is_integer(At) ->
    {noreply, accept(Ident, Obs, #{observed_at => At}, S)};
handle_info({observe, Ident, Obs, Meta}, S) when is_map(Meta) ->
    {noreply, accept(Ident, Obs, Meta, S)};
handle_info(Other, S) ->
    {noreply, reject(bad_message, Other, S)}.

terminate(_Reason, _S) ->
    ok.

%%--------------------------------------------------------------------

accept(Ident0, Obs0, Meta, S) ->
    Now = erlang:system_time(second),
    case validate(Ident0, Obs0, Meta, Now) of
        {ok, Ident, Obs, At} ->
            From = maps:get(from, Meta, unknown),
            track_engine:observe(Ident, Obs, #{source => {erl, From}, observed_at => At}),
            ByNode = maps:update_with(From, fun({C, _}) -> {C + 1, Now} end, {1, Now},
                                      S#state.by_node),
            S#state{accepted = S#state.accepted + 1, by_node = ByNode};
        {error, Reason} ->
            reject(Reason, {Ident0, Obs0, Meta}, S)
    end.

validate(Ident0, Obs0, Meta, Now) ->
    At = maps:get(observed_at, Meta, Now),
    maybe
        {ok, Ident} ?= track:validate_ident(Ident0),
        {ok, Obs} ?= track:validate_obs(Obs0),
        ok ?= check_time(At, Now),
        {ok, Ident, Obs, At}
    end.

check_time(At, Now) when is_integer(At), At > 0, At =< Now + ?FUTURE_SLACK_S -> ok;
check_time(At, _Now) when is_integer(At) -> {error, bad_timestamp};
check_time(_, _Now) -> {error, bad_timestamp}.

reject(Reason, What, S) ->
    N = maps:get(Reason, S#state.rejected, 0) + 1,
    case N rem ?LOG_EVERY of
        1 -> io:format("TRACK_ERL: rejected (~p, ~p so far): ~P~n", [Reason, N, What, 12]);
        _ -> ok
    end,
    S#state{rejected = (S#state.rejected)#{Reason => N}}.
