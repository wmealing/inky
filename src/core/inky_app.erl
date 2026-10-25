%%%-------------------------------------------------------------------
%% @doc inky public API
%% @end
%%%-------------------------------------------------------------------

-module(inky_app).

-behaviour(application).

-export([start/2, prep_stop/1, stop/1]).

-include("bot.hrl").

start(_StartType, _StartArgs) ->
    {ok, Name} = application:get_env(inky, name),
    {ok, Token} = application:get_env(inky, token),
    BotName = unicode:characters_to_binary(Name),
    BotToken = unicode:characters_to_binary(Token),
    State = #auth_state{name = BotName, token = BotToken},
    pe4kin:launch_bot(State#auth_state.name, State#auth_state.token, #{receiver => true}),
    case inky_sup:start_link(State) of
        {ok, Pid} ->
            inky_lifecycle:started(),
            {ok, Pid};
        Other ->
            Other
    end.

%% Runs before the supervision tree stops, while message_user and pe4kin
%% are still up -- the last moment a goodbye can be sent.
prep_stop(State) ->
    inky_lifecycle:stopping(),
    State.

stop(_State) ->
    ok.

%% internal functions
