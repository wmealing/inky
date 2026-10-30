-module(message_user).
-behaviour(gen_server).

%% Messages inky sends unprompted (alerts, "X has left", start/stop
%% notices) to the owner's chat (inky_telegram:owner/0). A gen_server so
%% callers never wait on Telegram and the messages go out in order.

-export([start_link/0, send/1, send_sync/2]).
-export([init/1, handle_call/3, handle_cast/2]).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

-spec send(unicode:chardata()) -> ok.
send(Message) ->
    gen_server:cast(?MODULE, {send, Message}).

%% Waits until Telegram has the message, or Timeout ms. For the shutdown
%% notice: a cast could still be queued when the VM exits.
-spec send_sync(unicode:chardata(), timeout()) -> ok | {error, term()}.
send_sync(Message, Timeout) ->
    try gen_server:call(?MODULE, {send, Message}, Timeout)
    catch exit:Reason -> {error, Reason}
    end.

init([]) ->
    {ok, no_state}.

handle_call({send, Message}, _From, State) ->
    {reply, inky_telegram:send(inky_telegram:owner(), Message), State}.

handle_cast({send, Message}, State) ->
    inky_telegram:send(inky_telegram:owner(), Message),
    {noreply, State}.
