-module(inky).

%% The Telegram side: takes each message and button press telegram_poller
%% hands over, and routes each message from an allowed user to the first
%% handler that answers it (see route/3).

-behaviour(gen_server).

%% API
-export([start_link/0]).
-export([is_clear_command/1]).  % pure, for tests

%% gen_server callbacks
-export([init/1, handle_call/3, handle_cast/2, handle_info/2,
         terminate/2, code_change/3]).

-define(SERVER, ?MODULE).
%% What conversation_log gets for both sides of a {reply_private, _}.
-define(PRIVATE_LOGGED, <<"(private memory: not logged)">>).

start_link() ->
    gen_server:start_link({local, ?SERVER}, ?MODULE, [], []).

init([]) ->
    {ok, #{}}.

handle_call(_Request, _From, State) ->
    {reply, {error, unknown_call}, State}.

handle_cast(_Request, State) ->
    {noreply, State}.

%% Never let one update crash this process: telegram_poller has handed over
%% the ones behind it already, and Telegram counts them as read, so a crash
%% loses them for good. On 30 Oct 2026 a `my_chat_member' update (a stranger
%% blocking the bot) did exactly that to two real messages.
handle_info({telegram, Incoming}, State) ->
    io:format("UPDATE: ~p~n", [Incoming]),
    case Incoming of
        {text, ChatId, Text, Username, ReplyTo} ->
            try
                handle_message(ChatId, Text, Username, option(ReplyTo))
            catch
                Class:Reason:Stack ->
                    io:format("ERROR: handling ~p from ~p: ~p:~p~n~p~n",
                              [Text, Username, Class, Reason, Stack]),
                    validate:for(Username) andalso
                        inky_telegram:send(ChatId, <<"Sorry, that failed on my side (it's in the log).">>)
            end;
        {button, Id, Data, Username, Where} ->
            try
                handle_callback(Id, Data, Username, option(Where))
            catch
                Class:Reason:Stack ->
                    io:format("ERROR: handling button ~p from ~p: ~p:~p~n~p~n",
                              [Data, Username, Class, Reason, Stack]),
                    inky_telegram:answer_callback(Id, <<"That failed on my side (it's in the log).">>)
            end;
        other ->
            ok
    end,
    {noreply, State};

handle_info(Info, State) ->
    io:format("UNHANDLED INFO: ~p~n", [Info]),
    {noreply, State}.

%% ReplyTo: the text of the message this one replies to, or undefined.
handle_message(ChatId, Text, Username, ReplyTo) ->
    io:format("TEXT: ~p from ~p~n", [Text, Username]),
    Ctx = #{chat => ChatId, user => Username, reply_to => ReplyTo},
    case validate:for(Username) of
        true ->
            morning:seen(ChatId, Text),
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
     {<<"morning">>, fun morning:handle/2},                    %% "good morning", "/morning"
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
     {<<"/esp">>, fun esp_command:handle/2},                   %% the ESP32 nodes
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

%% Gleam's Option.
option({some, V}) -> V;
option(none) -> undefined.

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
