%%%-------------------------------------------------------------------
%% @doc inky top level supervisor.
%% @end
%%%-------------------------------------------------------------------

-module(inky_sup).

-behaviour(supervisor).

-include("records.hrl").

-export([start_link/1]).

-export([init/1]).

-define(SERVER, ?MODULE).


start_link(State) ->
    supervisor:start_link({local, ?SERVER}, ?MODULE, [State]).


%% sup_flags() = #{strategy => strategy(),         % optional
%%                 intensity => non_neg_integer(), % optional
%%                 period => pos_integer()}        % optional
%% child_spec() = #{id => child_id(),       % mandatory
%%                  start => mfargs(),      % mandatory
%%                  restart => restart(),   % optional
%%                  shutdown => shutdown(), % optional
%%                  type => worker(),       % optional
%%                  modules => modules()}   % optional


init([]) ->
    io:format("EMPTY BRACKET INIT~n"),
    {ok, {{one_for_one, 3, 5}, []}};


init([State]) ->
    io:format("INKY SUP STATE BRACKET~n"),
    ChildSpecs = [#{id => inky,
                    start => {inky, start_link, [State]},
                    restart => permanent,
                    shutdown => brutal_kill,
                    type => worker,
                    modules => [inky]},
		  #{id => ollama_client,
                    start => {ollama_worker, start_link, [State#auth_state.name]},
                    restart => permanent,
                    shutdown => brutal_kill,
                    type => worker,
                    modules => [ollama_worker]},
		  #{id => message_user,
                    start => {message_user, start_link, [State#auth_state.name]},
                    restart => permanent,
                    shutdown => brutal_kill,
                    type => worker,
                    modules => [message_user]},
		  %% Owns the SmartThings access token (OAuth refresh +
		  %% rotating-token persistence). Idle when SmartThings isn't
		  %% configured. It never does I/O at init, so it can't stall
		  %% boot; refresh failures come back as errors, not crashes.
		  #{id => smartthings_auth,
                    start => {smartthings_auth, start_link, []},
                    restart => permanent,
                    shutdown => brutal_kill,
                    type => worker,
                    modules => [smartthings_auth]},
		  %% Same reasoning as the sensor supervisor below: the fact
		  %% pipeline gets its own restart budget so a wedged parser
		  %% or an unwritable DETS file can't take the bot with it.
		  %% Started before the sensors so fact_sensor has something
		  %% to read on its very first poll.
		  #{id => fact_sup,
                    start => {fact_sup, start_link, []},
                    restart => permanent,
                    shutdown => infinity,
                    type => supervisor,
                    modules => [fact_sup]},
		  %% Device tracking, likewise on its own restart budget: an
		  %% unwritable Mnesia dir or a crash-looping source must not
		  %% take the bot down. Before the sensors so track_sensor's
		  %% first poll finds it up.
		  #{id => track_sup,
                    start => {track_sup, start_link, []},
                    restart => permanent,
                    shutdown => infinity,
                    type => supervisor,
                    modules => [track_sup]},
		  %% Sensors get their own supervisor so a crash-looping one
		  %% (unplugged hardware, missing device) burns its own restart
		  %% intensity instead of this one's, which would take the bot
		  %% and ollama_worker down with it.
		  #{id => inky_sensor_sup,
                    start => {inky_sensor_sup, start_link, []},
                    restart => permanent,
                    shutdown => infinity,
                    type => supervisor,
                    modules => [inky_sensor_sup]}
	],
    {ok, {{one_for_one, 3, 5}, ChildSpecs}}.
