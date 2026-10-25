-module(fact_sup).

%% Separate supervisor for the fact pipeline, for the same reason
%% inky_sensor_sup is separate (see inky_sup.erl): a crash-looping extractor
%% must burn its own restart intensity rather than inky_sup's {one_for_one,
%% 3, 5}, which would take the bot and ollama_worker down with it.
%%
%% one_for_all, because fact_extractor writes through fact_store and has
%% nothing useful to do without it.

-behaviour(supervisor).

-export([start_link/0, init/1]).

start_link() ->
    supervisor:start_link({local, ?MODULE}, ?MODULE, []).

init([]) ->
    ChildSpecs = [#{id => fact_store,
                    start => {fact_store, start_link, []},
                    restart => permanent,
                    shutdown => 10000,   %% let DETS flush and close cleanly
                    type => worker,
                    modules => [fact_store]},
                  #{id => fact_extractor,
                    start => {fact_extractor, start_link, []},
                    restart => permanent,
                    shutdown => 5000,
                    type => worker,
                    modules => [fact_extractor]}],
    {ok, {{one_for_all, 10, 60}, ChildSpecs}}.
