%%%-------------------------------------------------------------------
%%% @author Wade Mealing <wmealing@gmail.com>
%%% @copyright (C) 2026, Wade Mealing
%%% @doc
%%%
%%% @end
%%% Created : 31 Jan 2026 by Wade Mealing <wmealing@gmail.com>
%%%-------------------------------------------------------------------
-module(inky).

-behaviour(gen_server).

-include("bot.hrl").

%% API
-export([start_link/1]).

%% gen_server callbacks
-export([init/1, handle_call/3, handle_cast/2, handle_info/2,
         terminate/2, code_change/3]).

-define(SERVER, ?MODULE).
-define(POLL_RESTART_DELAY, 5000).  % 5 seconds before retrying
-define(POLL_HEARTBEAT_INTERVAL, 30000).  % Check polling health every 30 seconds
-define(POLL_TIMEOUT, 60000).  % Consider polling dead if no message in 60 seconds

-record(inky_state, {bot_name, poll_ref, poll_timer, last_update_time, heartbeat_timer}).

%%%===================================================================
%%% API
%%%===================================================================

%%--------------------------------------------------------------------
%% @doc
%% Starts the server
%% @end
%%--------------------------------------------------------------------
-spec start_link(State :: #inky_state{}) -> {ok, Pid :: pid()} |
          {error, Error :: {already_started, pid()}} |
          {error, Error :: term()} |
          ignore.
start_link(State) ->
    io:format("INKY START LINK~n"),
    io:format("MODULE: ~p~n", [?MODULE]),
    gen_server:start_link({local, ?SERVER}, ?MODULE, [State], []).

%%%===================================================================
%%% gen_server callbacks
%%%===================================================================

%%--------------------------------------------------------------------
%% @private
%% @doc
%% Initializes the server
%% @end
%%--------------------------------------------------------------------
-spec init(Args :: term()) -> {ok, State :: term()} |
          {ok, State :: term(), Timeout :: timeout()} |
          {ok, State :: term(), hibernate} |
          {stop, Reason :: term()} |
          ignore.

init([State]) ->
    % Start polling
    process_flag(trap_exit, true),
    {auth_state,BotName, _Key} = State,
    io:format("INIT: subscribing self ~p to bot ~p~n", [self(), BotName]),
    SubResult = pe4kin_receiver:subscribe(BotName, self()),
    io:format("INIT: subscribe result ~p~n", [SubResult]),
    ok = SubResult,
    {PollRef, Timer} = start_polling(BotName),
    HeartbeatTimer = erlang:send_after(?POLL_HEARTBEAT_INTERVAL, self(), check_polling_health),

    {ok, #inky_state{
        bot_name = BotName,
        poll_ref = PollRef,
        poll_timer = Timer,
        last_update_time = erlang:system_time(millisecond),
        heartbeat_timer = HeartbeatTimer}}.


%%--------------------------------------------------------------------
%% @private
%% @doc
%% Handling call messages
%% @end
%%--------------------------------------------------------------------
-spec handle_call(Request :: term(), From :: {pid(), term()}, State :: term()) ->
          {reply, Reply :: term(), NewState :: term()} |
          {reply, Reply :: term(), NewState :: term(), Timeout :: timeout()} |
          {reply, Reply :: term(), NewState :: term(), hibernate} |
          {noreply, NewState :: term()} |
          {noreply, NewState :: term(), Timeout :: timeout()} |
          {noreply, NewState :: term(), hibernate} |
          {stop, Reason :: term(), Reply :: term(), NewState :: term()} |
          {stop, Reason :: term(), NewState :: term()}.
handle_call(_Request, _From, State) ->
    io:format("HANDLING CALL~n"),
    Reply = ok,
    {reply, Reply, State}.

%%--------------------------------------------------------------------
%% @private
%% @doc
%% Handling cast messages
%% @end
%%--------------------------------------------------------------------
-spec handle_cast(Request :: term(), State :: term()) ->
          {noreply, NewState :: term()} |
          {noreply, NewState :: term(), Timeout :: timeout()} |
          {noreply, NewState :: term(), hibernate} |
          {stop, Reason :: term(), NewState :: term()}.
handle_cast(restart_polling_now, State) ->
    io:format("INFO: Restarting polling now (health check triggered)~n"),
    {noreply, do_restart_polling(State)};

handle_cast(Request, State) ->
    io:format("GOT MSG ~p~n",[Request]),
    {noreply, State}.

%%--------------------------------------------------------------------
%% @private
%% @doc
%% Handling all non call/cast messages
%% @end
%%--------------------------------------------------------------------
-spec handle_info(Info :: timeout() | term(), State :: term()) ->
          {noreply, NewState :: term()} |
          {noreply, NewState :: term(), Timeout :: timeout()} |
          {noreply, NewState :: term(), hibernate} |
          {stop, Reason :: normal | term(), NewState :: term()}.

% Check if polling is still healthy
handle_info(check_polling_health, State) ->
    CurrentTime = erlang:system_time(millisecond),
    TimeSinceLastUpdate = CurrentTime - State#inky_state.last_update_time,

    io:format("INFO: Checking polling health. Time since last update: ~p ms~n", [TimeSinceLastUpdate]),

    case TimeSinceLastUpdate > ?POLL_TIMEOUT of
        true ->
            io:format("WARNING: Polling appears to be dead (no updates in ~p ms). Attempting restart...~n", [?POLL_TIMEOUT]),
            % Schedule immediate restart
            gen_server:cast(self(), restart_polling_now);
        false ->
            io:format("INFO: Polling is healthy~n")
    end,

    % Schedule next health check
    HeartbeatTimer = erlang:send_after(?POLL_HEARTBEAT_INTERVAL, self(), check_polling_health),


    {noreply, State#inky_state{heartbeat_timer = HeartbeatTimer}};

handle_info(restart_polling, State) ->
    io:format("INFO: Retrying polling start after earlier failure~n"),
    {noreply, do_restart_polling(State)};

handle_info({pe4kin_update, _, Update}, State) ->
    io:format("RAW UPDATE: ~p~n", [Update]),
    #{<<"message">> := #{<<"chat">> := #{<<"id">> := ChatId}} = Message} = Update,
    #{<<"text">> :=  Text} = Message,
    #{<<"from">> := #{<<"username">> := Username}} = Message,
    io:format("TEXT: ~p~n", [Text]),
    io:format("USERNAME: ~p~n", [Username]),

    IsValid = validate:for(Username),

    case IsValid of
        true ->
            %% Record what was said before acting on it. A cast, so it adds
            %% nothing to the latency of a process that already blocks for
            %% minutes inside ollama_worker:ask/2. Inside the `true' branch
            %% deliberately: only allowlisted traffic is worth remembering.
            fact_extractor:observe(
                #{speaker => user,
                  username => Username,
                  chat_id => ChatId,
                  text => Text,
                  said_at => maps:get(<<"date">>, Message,
                                      erlang:system_time(second))}),
            case {is_help_command(Text), is_version_command(Text), is_reload_command(Text)} of
                {true, _, _} ->
                    {ok, _} = pe4kin:send_message(State#inky_state.bot_name,
                        #{chat_id => ChatId, text => help:text()});
                {_, true, _} ->
                    {ok, _} = pe4kin:send_message(State#inky_state.bot_name,
                        #{chat_id => ChatId,
                          text => iolist_to_binary(["Version: ", inky_version:get()])});
                {_, _, true} ->
                    ReplyText = case reload:run() of
                        {ok, Msg} -> Msg;
                        {error, Msg} -> Msg
                    end,
                    {ok, _} = pe4kin:send_message(State#inky_state.bot_name,
                        #{chat_id => ChatId, text => ReplyText});
                _ ->
                    %% Device ownership ("graviton belongs to athene") is
                    %% matched here, not by the model: it writes state.
                    case track_chat:handle(Text, Username) of
                        {reply, OwnText} ->
                            {ok, _} = pe4kin:send_message(State#inky_state.bot_name,
                                #{chat_id => ChatId, text => OwnText});
                        pass ->
                            %% "run date -u": run it here, so the model
                            %% can't skip the tool and invent output.
                            case execute_tool:chat(Text) of
                                {reply, Result} ->
                                    ollama_worker:send_pre(State#inky_state.bot_name,
                                                           ChatId, Result);
                                pass ->
                                    ok = ollama_worker:ask(ChatId, Text)
                            end
                    end
            end;
        _ ->
            {ok, _} = pe4kin:send_message(State#inky_state.bot_name,
                #{chat_id => ChatId, text => <<"NOT VALID USER - STOP SENDING MESSAGES HERE">>})
    end,

    {noreply, State#inky_state{last_update_time = erlang:system_time(millisecond)}};

handle_info(Info, State) ->
    io:format("UNHANDLED INFO: ~p~n", [Info]),
    {noreply, State}.
%%--------------------------------------------------------------------
%% @private
%% @doc
%% This function is called by a gen_server when it is about to
%% terminate. It should be the opposite of Module:init/1 and do any
%% necessary cleaning up. When it returns, the gen_server terminates
%% with Reason. The return value is ignored.
%% @end
%%--------------------------------------------------------------------
-spec terminate(Reason :: normal | shutdown | {shutdown, term()} | term(),
                State :: term()) -> any().
terminate(_Reason, _State) ->
    ok.

%%--------------------------------------------------------------------
%% @private
%% @doc
%% Convert process state when code is changed
%% @end
%%--------------------------------------------------------------------
-spec code_change(OldVsn :: term() | {down, term()},
                  State :: term(),
                  Extra :: term()) -> {ok, NewState :: term()} |
          {error, Reason :: term()}.
code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% Recognizes an explicit "execute: <path> [args...]" message and pulls
%% out the file to run plus its whitespace-separated arguments. Handled
%% here (before the message ever reaches Ollama) rather than left to the
%% model's tool-calling, since small local models are unreliable at
%% translating free text into exact tool arguments -- this gives a
%% deterministic, directly-invoked path that's still gated by the same
%% username allowlist as everything else.
%% Recognizes "/reload" (with or without a trailing "@botname" as
%% Telegram appends in group chats), ignoring surrounding whitespace and
%% case.
%% "/version", "version", "what version are you running?" -- answered
%% here, not by the model, which would guess.
is_version_command(Text) ->
    re:run(string:trim(Text),
           "^(/version(@\\S+)?|version\\??|(what|which) version( are you( running)?| is (this|running))?\\??)$",
           [caseless, unicode]) =/= nomatch.

%% "/help", "help", Telegram's "/start", or "what can you do?" -- the menu,
%% answered here rather than by the model (which would make one up).
is_help_command(Text) ->
    re:run(string:trim(Text),
           "^(/?help|/start|/commands|what can (you|i) do)(@\\S+)?\\??$",
           [caseless, unicode]) =/= nomatch.

is_reload_command(Text) ->
    Trimmed = string:lowercase(string:trim(Text)),
    case string:split(Trimmed, "@") of
        [Cmd | _] -> Cmd =:= <<"/reload">>;
        _ -> false
    end.

%% Cancel any pending retry timer, then attempt to (re)start polling.
%% Used both by the health-check-triggered restart and by the
%% retry-after-failure path, so a dead connection actually recovers
%% instead of just being logged.
do_restart_polling(State) ->
    case State#inky_state.poll_timer of
        undefined -> ok;
        Timer -> erlang:cancel_timer(Timer)
    end,
    {PollRef, NewTimer} = start_polling(State#inky_state.bot_name),
    State#inky_state{
        poll_ref = PollRef,
        poll_timer = NewTimer,
        last_update_time = erlang:system_time(millisecond)}.

%% Start polling and return reference + timer
%% The timer will trigger a restart if polling fails
start_polling(BotName) ->
    io:format("INFO: Starting HTTP polling for ~p~n", [BotName]),

    % Try to start the polling
    case catch pe4kin_receiver:start_http_poll(BotName, #{limit=>100, timeout=>60}) of
        {'EXIT', Reason} ->
            io:format("ERROR: Failed to start polling: ~p~n", [Reason]),
            % Schedule a retry in POLL_RESTART_DELAY ms
            Timer = erlang:send_after(?POLL_RESTART_DELAY, self(), restart_polling),
            {undefined, Timer};
        Result ->
            io:format("INFO: Polling started successfully: ~p~n", [Result]),
            % No timer needed if successful
            {Result, undefined}
    end.

