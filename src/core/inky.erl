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
-export([poll_check/3, text_message/1]).  % pure, for tests

%% gen_server callbacks
-export([init/1, handle_call/3, handle_cast/2, handle_info/2,
         terminate/2, code_change/3]).

-define(SERVER, ?MODULE).

-define(POLL_RESTART_DELAY, 5000).  % 5 seconds before retrying
-define(POLL_HEARTBEAT_INTERVAL, 30000).  % Look at the long poll every 30 seconds
%% Telegram answers a long poll within its `timeout' (60s, below) even when
%% there is nothing to say, so one still outstanding after this is dead.
-define(POLL_LONGPOLL_TIMEOUT, 60).
-define(POLL_STALL, 90000).

%% poll_seen: {Key, SinceMs}, the long poll last seen and since when; see
%% poll_check/3.
-record(inky_state, {bot_name, poll_ref, poll_timer, poll_seen, heartbeat_timer}).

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

%% Watch pe4kin's long poll. No updates is no evidence of anything (nobody
%% may have written); a getUpdates request outstanding for longer than
%% Telegram ever takes to answer one is. That is how the bot went deaf for
%% four days in October 2026: the TCP connection died silently, gun never
%% pings an HTTP/2 connection by default (and pe4kin gives no way to ask),
%% so pe4kin waited forever on a reply that could not come.
handle_info(check_polling_health, State) ->
    HeartbeatTimer = erlang:send_after(?POLL_HEARTBEAT_INTERVAL, self(), check_polling_health),
    State1 = State#inky_state{heartbeat_timer = HeartbeatTimer},
    {noreply, check_polling(State1)};

handle_info(restart_polling, State) ->
    io:format("INFO: Retrying polling start after earlier failure~n"),
    {noreply, do_restart_polling(State)};

%% Never let one update crash this process: pe4kin has already delivered
%% the ones behind it to our mailbox, and Telegram counts them as read, so a
%% crash loses them for good. On 30 Oct 2026 a `my_chat_member' update (a
%% stranger blocking the bot) did exactly that to two real messages.
handle_info({pe4kin_update, _, Update}, State) ->
    io:format("RAW UPDATE: ~p~n", [Update]),
    case text_message(Update) of
        {ok, ChatId, Text, Username, Message} ->
            try
                handle_message(ChatId, Text, Username, Message, State)
            catch
                Class:Reason:Stack ->
                    io:format("ERROR: handling ~p from ~p: ~p:~p~n~p~n",
                              [Text, Username, Class, Reason, Stack]),
                    case validate:for(Username) of
                        true ->
                            try pe4kin:send_message(State#inky_state.bot_name,
                                    #{chat_id => ChatId,
                                      text => <<"Sorry, that failed on my side (it's in the log).">>})
                            catch _:_ -> ok
                            end;
                        _ ->
                            ok
                    end
            end;
        ignore ->
            io:format("INFO: ignoring update that isn't a text message~n")
    end,
    {noreply, State};

handle_info(Info, State) ->
    io:format("UNHANDLED INFO: ~p~n", [Info]),
    {noreply, State}.

handle_message(ChatId, Text, Username, Message, State) ->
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
    end.

%% A plain text message, or `ignore' for everything else Telegram sends
%% (my_chat_member, edits, photos, stickers...). Someone with no Telegram
%% username gets <<>>, which validate:for/1 turns away like any stranger.
text_message(#{<<"message">> := #{<<"chat">> := #{<<"id">> := ChatId},
                                  <<"text">> := Text} = Message}) when is_binary(Text) ->
    Username = case Message of
                   #{<<"from">> := #{<<"username">> := U}} when is_binary(U) -> U;
                   _ -> <<>>
               end,
    {ok, ChatId, Text, Username, Message};
text_message(_) ->
    ignore.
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
%%
%% pe4kin refuses start_http_poll while it thinks it is already polling
%% (`{error, bad_request, _}'), so stop first: that also cancels the stuck
%% request and closes its connection, and the next start opens a new one.
do_restart_polling(State) ->
    case State#inky_state.poll_timer of
        undefined -> ok;
        Timer -> erlang:cancel_timer(Timer)
    end,
    BotName = State#inky_state.bot_name,
    try pe4kin_receiver:stop_http_poll(BotName) catch _:_ -> ok end,
    {PollRef, NewTimer} = start_polling(BotName, next_offset()),
    State#inky_state{poll_ref = PollRef, poll_timer = NewTimer, poll_seen = undefined}.

start_polling(BotName) ->
    start_polling(BotName, #{}).

%% Start polling and return reference + timer
%% The timer will trigger a restart if polling fails
start_polling(BotName, Offset) ->
    io:format("INFO: Starting HTTP polling for ~p~n", [BotName]),
    Opts = maps:merge(#{limit => 100, timeout => ?POLL_LONGPOLL_TIMEOUT}, Offset),
    case try pe4kin_receiver:start_http_poll(BotName, Opts) catch C:R -> {C, R} end of
        ok ->
            io:format("INFO: Polling started~n"),
            {ok, undefined};
        Other ->
            io:format("ERROR: Failed to start polling: ~p~n", [Other]),
            Timer = erlang:send_after(?POLL_RESTART_DELAY, self(), restart_polling),
            {undefined, Timer}
    end.

%% Carry on after the last update pe4kin already has: Telegram would resend
%% it otherwise, and pe4kin crashes on an update id that doesn't increase.
next_offset() ->
    case receiver_state() of
        {ok, #{last_update_id := Last}} when is_integer(Last) -> #{offset => Last + 1};
        _ -> #{}
    end.

check_polling(State) ->
    case receiver_state() of
        {ok, Receiver} ->
            ensure_subscribed(State#inky_state.bot_name, Receiver),
            Now = erlang:monotonic_time(millisecond),
            case poll_check(Receiver, State#inky_state.poll_seen, Now) of
                {ok, Seen} ->
                    State#inky_state{poll_seen = Seen};
                {stalled, Ms} ->
                    io:format("WARNING: Telegram long poll stuck for ~ps, restarting it~n",
                              [Ms div 1000]),
                    do_restart_polling(State)
            end;
        {error, Reason} ->
            io:format("WARNING: can't read pe4kin_receiver's state: ~p~n", [Reason]),
            State
    end.

%% Pure: whether the long poll has moved on since it was last seen. Each
%% getUpdates request gets a new gun ref, so while polling works the ref
%% changes at least every ?POLL_LONGPOLL_TIMEOUT seconds; the same one for
%% ?POLL_STALL means it is stuck. Not polling at all (`idle': pe4kin gave up
%% after an HTTP error, say) for that long is stuck too.
-spec poll_check(#{atom() => term()}, undefined | {term(), integer()}, integer()) ->
          {ok, {term(), integer()}} | {stalled, non_neg_integer()}.
poll_check(Receiver, Seen, Now) ->
    Key = case Receiver of
              #{method := longpoll, active := true, ref := Ref} -> {polling, Ref};
              _ -> idle
          end,
    case Seen of
        {Key, Since} when Now - Since > ?POLL_STALL -> {stalled, Now - Since};
        {Key, Since} -> {ok, {Key, Since}};
        _ -> {ok, {Key, Now}}
    end.

%% pe4kin forgets its subscribers when it restarts (an assertion in
%% push_updates/2 can crash it), and then nothing reaches us at all.
ensure_subscribed(BotName, #{subscribers := Subs}) ->
    case maps:is_key(self(), Subs) of
        true ->
            ok;
        false ->
            io:format("WARNING: no longer subscribed to pe4kin, resubscribing~n"),
            pe4kin_receiver:subscribe(BotName, self())
    end.

%% pe4kin_receiver has no status call, so read its #state{} (pe4kin 0.2.5).
%% A shape we don't know is reported rather than guessed at.
receiver_state() ->
    case try sys:get_state(pe4kin_receiver, 5000) catch _:Crash -> {crashed, Crash} end of
        {state, _Name, _Token, _Edge, Method, _MOpts, MState, Active, LastId,
         Subs, _Mons, _ULen, _Updates} when is_map(Subs) ->
            Ref = case MState of
                      #{ref := R} -> R;
                      _ -> undefined
                  end,
            {ok, #{method => Method, active => Active, ref => Ref,
                   last_update_id => LastId, subscribers => Subs}};
        {crashed, Reason} ->
            {error, Reason};
        Other when is_tuple(Other) ->
            {error, {unknown_state_shape, element(1, Other), tuple_size(Other)}};
        Other ->
            {error, {unknown_state_shape, Other}}
    end.

