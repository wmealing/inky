-module(message_user).
-behaviour(gen_server).

%% Messages inky sends unprompted (alerts, "X has left", start/stop
%% notices) to the owner's chat (inky_telegram:owner/0). A gen_server so
%% callers never wait on Telegram and the messages go out in order.
%%
%% Each is recorded by conversation_log as started by the bot, under From
%% ("alert (appliances)", "presence", "lifecycle"), with the error if
%% Telegram didn't take it.

-export([start_link/0, send/1, send/2, send_sync/2, send_sync/3]).
-export([init/1, handle_call/3, handle_cast/2]).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

-spec send(unicode:chardata()) -> ok.
send(Message) ->
    send(Message, <<"message">>).

%% From: what is sending it, for the conversation log.
-spec send(unicode:chardata(), unicode:chardata()) -> ok.
send(Message, From) ->
    gen_server:cast(?MODULE, {send, Message, From}).

%% Waits until Telegram has the message, or Timeout ms. For the shutdown
%% notice: a cast could still be queued when the VM exits.
-spec send_sync(unicode:chardata(), timeout()) -> ok | {error, term()}.
send_sync(Message, Timeout) ->
    send_sync(Message, <<"message">>, Timeout).

-spec send_sync(unicode:chardata(), unicode:chardata(), timeout()) -> ok | {error, term()}.
send_sync(Message, From, Timeout) ->
    try gen_server:call(?MODULE, {send, Message, From}, Timeout)
    catch exit:Reason -> {error, Reason}
    end.

init([]) ->
    {ok, no_state}.

handle_call({send, Message, From}, _From, State) ->
    {reply, deliver(Message, From), State}.

handle_cast({send, Message, From}, State) ->
    deliver(Message, From),
    {noreply, State}.

deliver(Message, From) ->
    Chat = inky_telegram:owner(),
    Result = inky_telegram:send(Chat, Message),
    Error = case Result of
                ok -> #{};
                {error, Reason} -> #{error => iolist_to_binary(io_lib:format("not sent: ~p", [Reason]))}
            end,
    conversation_log:record(Error#{answer => unicode:characters_to_binary(Message),
                                   by => unicode:characters_to_binary(From), chat => Chat}),
    Result.
