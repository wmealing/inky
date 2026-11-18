-module(telegram_poller).
-behaviour(gen_server).

%% Long-polls Telegram for messages and button presses, and hands each to
%% `inky' as {telegram, Incoming} (telegram.gleam's Incoming), in order.
%%
%% One getUpdates at a time, in a process linked to this one, so this one
%% answers status/0 and stops at once while a poll waits. Telegram answers
%% within ?POLL_TIMEOUT seconds even when there's nothing, and
%% telegram:get_updates/3 gives up 30s after that, so a poll can't hang. That is what pe4kin's did
%% (Oct 2026: the connection died silently and the bot was deaf for four
%% days), and why inky had a watchdog over it. A failed poll is retried
%% after a pause that doubles up to ?MAX_BACKOFF, never given up on.
%%
%% The offset (the update after the last one handed over) is kept here, and
%% the next poll tells Telegram everything before it is read. A restart
%% starts from 0, whatever Telegram still has: messages sent while the bot
%% was down arrive then, and a batch handed over just before the restart
%% (not yet confirmed) arrives twice.
%%
%% status/0 -> #{offset, last_ok_ms, failures}, for a look from the shell.

-export([start_link/0, status/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2]).
-export([backoff/1]).   %% pure, for tests

-define(POLL_TIMEOUT, 50).
-define(MAX_BACKOFF, 60000).

-record(state, {offset = 0, last_ok, failures = 0}).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

-spec status() -> map().
status() ->
    gen_server:call(?MODULE, status).

init([]) ->
    self() ! poll,
    io:format("INFO: Telegram polling started~n"),
    {ok, #state{}}.

handle_call(status, _From, #state{offset = O, last_ok = L, failures = F} = State) ->
    {reply, #{offset => O, last_ok_ms => L, failures => F}, State};
handle_call(_Request, _From, State) ->
    {reply, {error, unknown_call}, State}.

handle_cast(_Request, State) ->
    {noreply, State}.

handle_info(poll, #state{offset = Offset} = State) ->
    Self = self(),
    spawn_link(fun() -> Self ! {polled, poll_once(Offset)} end),
    {noreply, State};
handle_info({polled, Result}, State) ->
    {noreply, polled(Result, State)};
handle_info(_Info, State) ->
    {noreply, State}.

polled(Result, #state{offset = Offset, failures = Failures} = State) ->
    case Result of
        {ok, Updates} ->
            [hand_over(Incoming) || {_Id, Incoming} <- Updates],
            self() ! poll,
            Failures > 0 andalso io:format("INFO: Telegram polling working again~n"),
            State#state{offset = next_offset(Updates, Offset), failures = 0,
                        last_ok = erlang:system_time(millisecond)};
        {error, Reason} ->
            Wait = backoff(Failures + 1),
            io:format("WARNING: Telegram poll failed (~p), next in ~ps~n", [Reason, Wait div 1000]),
            erlang:send_after(Wait, self(), poll),
            State#state{failures = Failures + 1}
    end.

poll_once(Offset) ->
    case unicode:characters_to_binary(inky_env:get([token], "")) of
        <<>> -> {error, no_token};
        Token ->
            try telegram:get_updates(Token, Offset, ?POLL_TIMEOUT)
            catch Class:Reason -> {error, {crashed, {Class, Reason}}}
            end
    end.

%% inky may be between restarts; the update is logged, and Telegram has
%% it until the next poll confirms it.
hand_over(Incoming) ->
    try inky ! {telegram, Incoming}
    catch error:badarg -> io:format("WARNING: inky isn't running, update lost: ~p~n", [Incoming])
    end.

next_offset([], Offset) -> Offset;
next_offset(Updates, _Offset) -> element(1, lists:last(Updates)) + 1.

%% 1s, 2s, 4s ... up to ?MAX_BACKOFF.
-spec backoff(pos_integer()) -> pos_integer().
backoff(Failures) ->
    min(?MAX_BACKOFF, 1000 bsl min(Failures - 1, 16)).
