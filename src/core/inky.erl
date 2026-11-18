-module(inky).

%% The Telegram side: owns the subscription to pe4kin's updates, watches the
%% long poll (see check_polling/1), and routes each message from an allowed
%% user to the first handler that answers it (see route/3).

-behaviour(gen_server).

%% API
-export([start_link/0]).
-export([poll_check/3, text_message/1, callback_query/1, is_clear_command/1]).  % pure, for tests

%% gen_server callbacks
-export([init/1, handle_call/3, handle_cast/2, handle_info/2,
         terminate/2, code_change/3]).

-define(SERVER, ?MODULE).
%% What conversation_log gets for both sides of a {reply_private, _}.
-define(PRIVATE_LOGGED, <<"(private memory: not logged)">>).

-define(POLL_RESTART_DELAY, 5000).  % 5 seconds before retrying
-define(POLL_HEARTBEAT_INTERVAL, 30000).  % Look at the long poll every 30 seconds
%% Telegram answers a long poll within its `timeout' (60s, below) even when
%% there is nothing to say, so one still outstanding after this is dead.
-define(POLL_LONGPOLL_TIMEOUT, 60).
-define(POLL_STALL, 90000).

%% poll_seen: {Key, SinceMs}, the long poll last seen and since when; see
%% poll_check/3.
-record(inky_state, {bot_name, poll_timer, poll_seen}).

start_link() ->
    gen_server:start_link({local, ?SERVER}, ?MODULE, [], []).

%% Subscribing and starting the poll both happen here, with self(): split
%% across inky_app and start_link they once caused two silent failures (a
%% second start_http_poll refused, and the module name subscribed instead of
%% the pid).
init([]) ->
    BotName = inky_telegram:bot(),
    ok = pe4kin_receiver:subscribe(BotName, self()),
    Timer = start_polling(BotName),
    erlang:send_after(?POLL_HEARTBEAT_INTERVAL, self(), check_polling_health),
    {ok, #inky_state{bot_name = BotName, poll_timer = Timer}}.

handle_call(_Request, _From, State) ->
    {reply, {error, unknown_call}, State}.

handle_cast(restart_polling_now, State) ->
    io:format("INFO: Restarting polling now (health check triggered)~n"),
    {noreply, do_restart_polling(State)};

handle_cast(_Request, State) ->
    {noreply, State}.

%% Watch pe4kin's long poll. No updates is no evidence of anything (nobody
%% may have written); a getUpdates request outstanding for longer than
%% Telegram ever takes to answer one is. That is how the bot went deaf for
%% four days in October 2026: the TCP connection died silently, gun never
%% pings an HTTP/2 connection by default (and pe4kin gives no way to ask),
%% so pe4kin waited forever on a reply that could not come.
handle_info(check_polling_health, State) ->
    erlang:send_after(?POLL_HEARTBEAT_INTERVAL, self(), check_polling_health),
    {noreply, check_polling(State)};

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
                handle_message(ChatId, Text, Username, Message)
            catch
                Class:Reason:Stack ->
                    io:format("ERROR: handling ~p from ~p: ~p:~p~n~p~n",
                              [Text, Username, Class, Reason, Stack]),
                    validate:for(Username) andalso
                        inky_telegram:send(ChatId, <<"Sorry, that failed on my side (it's in the log).">>)
            end;
        ignore ->
            case callback_query(Update) of
                {ok, Id, Data, Username, Where} ->
                    try
                        handle_callback(Id, Data, Username, Where)
                    catch
                        Class:Reason:Stack ->
                            io:format("ERROR: handling button ~p from ~p: ~p:~p~n~p~n",
                                      [Data, Username, Class, Reason, Stack]),
                            inky_telegram:answer_callback(Id, <<"That failed on my side (it's in the log).">>)
                    end;
                ignore ->
                    io:format("INFO: ignoring update that isn't a text message~n")
            end
    end,
    {noreply, State};

handle_info(Info, State) ->
    io:format("UNHANDLED INFO: ~p~n", [Info]),
    {noreply, State}.

handle_message(ChatId, Text, Username, Message) ->
    io:format("TEXT: ~p from ~p~n", [Text, Username]),
    Ctx = #{chat => ChatId, user => Username, reply_to => reply_to(Message)},
    case validate:for(Username) of
        true ->
            route(Text, Ctx);
        false ->
            inky_telegram:send(ChatId, <<"NOT VALID USER - STOP SENDING MESSAGES HERE">>)
    end.

%% A button under one of our messages was pressed (the TV remote, /remote).
%% Telegram wants an answer to every press, even a stale or unknown one, or
%% the button spins.
handle_callback(Id, Data, Username, Where) ->
    io:format("BUTTON: ~p from ~p~n", [Data, Username]),
    case {validate:for(Username), Where} of
        {false, _} ->
            inky_telegram:answer_callback(Id, <<"Not allowed.">>);
        {true, undefined} ->
            inky_telegram:answer_callback(Id, <<>>);
        {true, {ChatId, MessageId}} ->
            case button(Data, #{chat => ChatId, user => Username}) of
                {answer, Notice} ->
                    notice(Id, ChatId, Notice);
                {answer, Notice, Rows} ->
                    inky_telegram:edit_keyboard(ChatId, MessageId, Rows),
                    notice(Id, ChatId, Notice);
                {ask, Notice, Prompt} ->
                    notice(Id, ChatId, Notice),
                    inky_telegram:send_force_reply(ChatId, Prompt);
                pass ->
                    inky_telegram:answer_callback(Id, <<>>)
            end
    end.

%% Telegram's notice holds 200 characters; anything longer (setup advice)
%% goes to the chat instead.
notice(Id, ChatId, Text) ->
    case string:length(Text) > 200 of
        true ->
            inky_telegram:answer_callback(Id, <<>>),
            inky_telegram:send(ChatId, Text);
        false ->
            inky_telegram:answer_callback(Id, Text)
    end.

%% The first that knows the button: the TV's (tv:*), /remote's (r:*), or a
%% file to download (f:*).
button(Data, Ctx) ->
    lists:foldl(fun(Remote, pass) -> Remote(Data, Ctx);
                   (_Remote, Answer) -> Answer
                end, pass, [fun bravia_remote:callback/2, fun home_remote:callback/2,
                         fun file_send:callback/2]).

%% The handlers a message is offered to, in order; the first that doesn't
%% `pass' answers it, and the model gets whatever none of them take. Fixed
%% commands come first, then anything that changes state (which must not be
%% left to the model: small models drop tool calls).
%%
%% A handler is fun(Text, Ctx) -> {reply, Text} | {reply_pre, Text}
%% | {reply_keyboard, Text, Rows} | {reply_private, Text}
%% | {reply_photo, Png, Caption} | {reply_document, Path} | pass,
%% reply_private being sent like reply, but logged with neither the question
%% nor the answer (a private memory: conversation_log is plain files),
%% reply_document a file to download (file_send has checked it),
%% where Ctx is #{chat := ChatId, user := Username, reply_to := Text | undefined},
%% reply_to being the text of the message this one replies to.
%% Each is {Name, Handler}; the name is what conversation_log records as
%% having answered.
routes() ->
    [{<<"tv text">>, fun bravia_remote:reply/2},              %% text for the TV
     {<<"hub text">>, fun home_remote:reply/2},               %% text for the Hub to say
     {<<"command">>, fun command/2},
     {<<"reminder">>, fun reminder:handle/2},                  %% "remind me to ..."
     {<<"memory">>, fun memory:handle/2},                      %% "remember that ...", "memories"
     {<<"todo">>, fun todo:handle/2},                          %% "todo: ...", "todo run"
     {<<"file">>, fun file_send:handle/2},                     %% "send me learning.md", "/get x"
     {<<"save_reply">>, fun save_reply:handle/2},              %% "save this to learning.md"
     {<<"devices">>, fun device_tool:handle/2},                %% "list all devices"
     {<<"bluetooth">>, fun bt_tool:handle/2},                  %% "what bluetooth devices..."
     {<<"/remote">>, fun home_remote:handle/2},                %% every remote, as buttons
     {<<"/tv">>, fun bravia_command:handle/2},
     {<<"/hub">>, fun cast_command:handle/2},
     {<<"/grill">>, fun igrill_command:handle/2},
     {<<"/car">>, fun car_command:handle/2},
     {<<"/crashes">>, fun crash_command:handle/2},
     {<<"/stats">>, fun stats_command:handle/2},                %% host, processes, crashes
     {<<"/plug">>, fun tuya_command:handle/2},                 %% also "turn off the <plug>"
     {<<"track_chat">>, fun(T, #{user := U}) -> track_chat:handle(T, U) end},  %% "graviton belongs to athene"
     {<<"run">>, fun run_command/2}].   %% "run date -u", so the model can't invent output

%% The model answers what no handler takes, and logs it itself, once its
%% answer is complete.
route(Text, #{chat := ChatId, user := User} = Ctx) ->
    At = erlang:system_time(millisecond),
    case first_answer(routes(), Text, Ctx) of
        {Name, Answer} ->
            {Question, Reply} =
                case Answer of
                    {reply, R} -> inky_telegram:send(ChatId, R), file_send:offer(ChatId, R), {Text, R};
                    {reply_pre, R} -> inky_telegram:send_pre(ChatId, R), file_send:offer(ChatId, R), {Text, R};
                    {reply_document, Path} ->
                        file_send:send(ChatId, Path), {Text, ["(the file ", Path, ")"]};
                    {reply_keyboard, R, Rows} -> inky_telegram:send_keyboard(ChatId, R, Rows), {Text, R};
                    {reply_photo, Png, R} -> inky_telegram:send_photo(ChatId, Png, R), {Text, R};
                    {reply_private, R} ->
                        inky_telegram:send(ChatId, R),
                        {?PRIVATE_LOGGED, ?PRIVATE_LOGGED}
                end,
            conversation_log:record(#{question => Question, answer => unicode:characters_to_binary(Reply),
                                      by => Name, user => User, chat => ChatId, asked_at => At,
                                      took_ms => erlang:system_time(millisecond) - At});
        pass ->
            ollama_worker:ask(ChatId, Text, #{user => User, asked_at => At})
    end.

first_answer([], _Text, _Ctx) -> pass;
first_answer([{Name, Handler} | Rest], Text, Ctx) ->
    case Handler(Text, Ctx) of
        pass -> first_answer(Rest, Text, Ctx);
        Answer -> {Name, Answer}
    end.

command(Text, _Ctx) ->
    case [Answer || {Is, Answer} <- commands(), Is(Text)] of
        [Answer | _] -> {reply, Answer()};
        [] -> pass
    end.

%% Each fixed command: how to recognise it, and its answer.
commands() ->
    [{fun is_help_command/1, fun help:text/0},
     {fun is_version_command/1, fun() -> iolist_to_binary(["Version: ", inky_version:get()]) end},
     {fun is_reload_command/1, fun() -> element(2, reload:run()) end},
     {fun is_clear_command/1, fun() -> clear_text(ollama_worker:clear()) end}].

run_command(Text, _Ctx) ->
    case execute_tool:chat(Text) of
        {reply, Result} -> {reply_pre, Result};
        pass -> pass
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

%% The text of the message this one replies to, if any.
reply_to(#{<<"reply_to_message">> := #{<<"text">> := T}}) when is_binary(T) -> T;
reply_to(_) -> undefined.

%% A button press: the callback's id (to answer it), its data, who pressed
%% it, and {ChatId, MessageId} of the message it was under (undefined if
%% Telegram left that out, as it does for very old messages).
callback_query(#{<<"callback_query">> := #{<<"id">> := Id, <<"data">> := Data} = Q})
  when is_binary(Id), is_binary(Data) ->
    Username = case Q of
                   #{<<"from">> := #{<<"username">> := U}} when is_binary(U) -> U;
                   _ -> <<>>
               end,
    Where = case Q of
                #{<<"message">> := #{<<"chat">> := #{<<"id">> := C}, <<"message_id">> := M}} -> {C, M};
                _ -> undefined
            end,
    {ok, Id, Data, Username, Where};
callback_query(_) ->
    ignore.
terminate(_Reason, _State) ->
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%%===================================================================
%%% Internal functions
%%%===================================================================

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

%% /clear, /new, /reset, or asking in words: "clear the context", "new
%% conversation", "start over".
-spec is_clear_command(binary()) -> boolean().
is_clear_command(Text) ->
    re:run(string:trim(Text, both, " \t\n.!?"),
           "^(?:/(?:clear|new|reset)(?:@\\S+)?"
           "|(?:please )?(?:clear|reset|wipe)(?: the| your| our)? (?:context|conversation|chat history|history)"
           "|(?:new|fresh) (?:conversation|chat|context)"
           "|start (?:over|again|fresh|a new conversation))$",
           [caseless, unicode]) =/= nomatch.

clear_text({ok, 0}) ->
    <<"Already starting fresh: there was nothing to forget.">>;
clear_text({ok, N}) ->
    iolist_to_binary(["Starting fresh: I've forgotten our last ", integer_to_list(N),
                      " messages. Memories, reminders and devices are kept."]);
clear_text({error, busy}) ->
    <<"I'm still answering something; send /clear again in a moment.">>.

is_reload_command(Text) ->
    Trimmed = string:lowercase(string:trim(Text)),
    case string:split(Trimmed, "@") of
        [Cmd | _] -> Cmd =:= <<"/reload">>;
        _ -> false
    end.

%% For the watchdog and the retry after a failed start: stopping cancels
%% the stuck request and closes its connection; the start opens a new one.
do_restart_polling(State) ->
    case State#inky_state.poll_timer of
        undefined -> ok;
        Timer -> erlang:cancel_timer(Timer)
    end,
    State#inky_state{poll_timer = start_polling(State#inky_state.bot_name), poll_seen = undefined}.

%% (Re)start the long poll; returns a retry timer if that failed. Any poll
%% already running is stopped first -- pe4kin refuses to start one while it
%% thinks it is polling (`{error, bad_request, _}'), which is the case when
%% only this process restarted -- and it resumes after the last update seen.
start_polling(BotName) ->
    try pe4kin_receiver:stop_http_poll(BotName) catch _:_ -> ok end,
    io:format("INFO: Starting HTTP polling for ~p~n", [BotName]),
    Opts = maps:merge(#{limit => 100, timeout => ?POLL_LONGPOLL_TIMEOUT}, next_offset()),
    case try pe4kin_receiver:start_http_poll(BotName, Opts) catch C:R -> {C, R} end of
        ok ->
            io:format("INFO: Polling started~n"),
            undefined;
        Other ->
            io:format("ERROR: Failed to start polling: ~p~n", [Other]),
            erlang:send_after(?POLL_RESTART_DELAY, self(), restart_polling)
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

