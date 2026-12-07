-module(message_user).
-behaviour(gen_server).

%% Messages inky sends unprompted (alerts, "X has left", start/stop
%% notices) to the owner's chat (inky_telegram:owner/0). A gen_server so
%% callers never wait on Telegram and the messages go out in order.
%%
%% Each is recorded by conversation_log as started by the bot, under From
%% ("alert (appliances)", "presence", "lifecycle"), with the error if
%% Telegram didn't take it. The last ?KEEP are kept in memory too, for
%% recent/1 (the morning brief's "while you were away").

-export([start_link/0, start_link/1, send/1, send/2, send_sync/2, send_sync/3, recent/1]).
-export([init/1, handle_call/3, handle_cast/2]).

-define(KEEP, 50).

start_link() ->
    start_link(#{}).

%% Opts: log_dir, to record into that folder instead of the configured one.
start_link(Opts) ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, Opts, []).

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

%% What was sent from Since (erlang:system_time(millisecond)) on, oldest
%% first, as {At, From, Text}. Only since this process started.
-spec recent(integer()) -> [{integer(), binary(), binary()}].
recent(Since) ->
    gen_server:call(?MODULE, {recent, Since}).

init(Opts) ->
    {ok, Opts}.

handle_call({send, Message, From}, _From, Opts) ->
    {reply, deliver(Message, From, Opts), kept(Message, From, Opts)};
handle_call({recent, Since}, _From, Opts) ->
    {reply, lists:reverse([E || {At, _, _} = E <- maps:get(sent, Opts, []), At >= Since]), Opts}.

handle_cast({send, Message, From}, Opts) ->
    deliver(Message, From, Opts),
    {noreply, kept(Message, From, Opts)}.

kept(Message, From, Opts) ->
    Entry = {erlang:system_time(millisecond), unicode:characters_to_binary(From),
             unicode:characters_to_binary(Message)},
    Opts#{sent => lists:sublist([Entry | maps:get(sent, Opts, [])], ?KEEP)}.

deliver(Message, From, Opts) ->
    Chat = inky_telegram:owner(),
    Result = inky_telegram:send(Chat, Message),
    Error = case Result of
                ok -> #{};
                {error, Reason} -> #{error => iolist_to_binary(io_lib:format("not sent: ~p", [Reason]))}
            end,
    Entry = Error#{answer => unicode:characters_to_binary(Message),
                   by => unicode:characters_to_binary(From), chat => Chat},
    case Opts of
        #{log_dir := Dir} -> conversation_log:record(Entry, Dir);
        _ -> conversation_log:record(Entry)
    end,
    Result.
