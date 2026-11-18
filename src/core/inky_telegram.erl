-module(inky_telegram).

%% The one way inky sends to Telegram.
%%
%%   send(ChatId, Text)       a plain message, split under Telegram's cap
%%   send_pre(ChatId, Text)   monospace (<pre>), split under Telegram's cap
%%   owner()                  the chat that unprompted messages go to
%%   send_keyboard(ChatId, Text, Rows)
%%                            a message with inline buttons under it: Rows
%%                            of {Label, CallbackData}
%%   edit_keyboard(ChatId, MessageId, Rows)
%%                            swap that message's buttons
%%   answer_callback(Id, Text) the small notice a button press shows
%%   send_force_reply(ChatId, Text)
%%                            a question with the reply box already open
%%   send_status(ChatId, Text) -> {ok, MessageId}
%%   edit_text(ChatId, MessageId, Text)
%%                            a message updated in place (progress)
%%   typing(ChatId)           "typing..." in the chat for a few seconds
%%   send_photo(ChatId, Png, Caption)
%%                            a PNG, with a caption under it
%%   send_document(ChatId, Name, Bytes)
%%                            a file to download, called Name
%%
%% Sends never raise: a failure is logged and returned as {error, _}, so a
%% flaky network can't crash whatever was replying. Unprompted messages go
%% through message_user (send/1), which also sends them one at a time.
%%
%% A send that fails on the connection, not with an answer from Telegram,
%% rebuilds pe4kin's send pool and is tried once more (request/2). pe4kin
%% sends over one pooled HTTP/2 connection with no keepalive pings, and
%% after 20 minutes or so idle it is dead: every send then failed with
%% {stream_error, closed} until a restart (Oct 22 to Nov 1 2026). Polling
%% has its own connection, so messages kept arriving and went unanswered.

-export([bot/0, owner/0, send/2, send_pre/2]).
-export([send_keyboard/3, edit_keyboard/3, answer_callback/2, send_force_reply/2]).
-export([send_status/2, edit_text/3, typing/1, send_photo/3, send_document/3]).
-ifdef(TEST).
-export([pre_parts/1, html_escape/1, markup/1, connection_lost/1]).
-endif.

%% Telegram's cap is 4096 characters a message (longer is refused outright,
%% "message is too long"); leave room for the tags.
-define(PRE_MAX, 4000).
%% Where unprompted messages went before `owner_chat_id' was a setting.
-define(DEFAULT_OWNER, 118403883).

%% The bot's name, as pe4kin knows it (the `name' setting).
-spec bot() -> binary().
bot() ->
    unicode:characters_to_binary(inky_env:get([name], "inkybot")).

-spec owner() -> integer().
owner() ->
    inky_env:get([owner_chat_id], ?DEFAULT_OWNER).

-spec send(integer(), unicode:chardata()) -> ok | {error, term()}.
send(ChatId, Text) ->
    deliver_parts(pre_parts(unicode:characters_to_binary(Text)),
                  fun(Part) -> #{chat_id => ChatId, text => Part} end).

-spec send_pre(integer(), unicode:chardata()) -> ok | {error, term()}.
send_pre(ChatId, Text) ->
    deliver_parts(pre_parts(html_escape(unicode:characters_to_binary(Text))),
                  fun(Part) -> #{chat_id => ChatId, parse_mode => <<"HTML">>,
                                 text => <<"<pre>", Part/binary, "</pre>">>}
                  end).

%% Every part is sent, in order; the first failure is the answer.
deliver_parts(Parts, Msg) ->
    lists:foldl(fun(Part, Acc) ->
                        R = deliver(Msg(Part)),
                        case Acc of ok -> R; _ -> Acc end
                end, ok, Parts).

-type rows() :: [[{unicode:chardata(), binary()}]].

-spec send_keyboard(integer(), unicode:chardata(), rows()) -> ok | {error, term()}.
send_keyboard(ChatId, Text, Rows) ->
    deliver(#{chat_id => ChatId, text => unicode:characters_to_binary(Text),
              reply_markup => markup(Rows)}).

-spec edit_keyboard(integer(), integer(), rows()) -> ok | {error, term()}.
edit_keyboard(ChatId, MessageId, Rows) ->
    api(<<"editMessageReplyMarkup">>,
        #{chat_id => ChatId, message_id => MessageId, reply_markup => markup(Rows)}).

%% Telegram shows Text briefly over the chat, and wants an answer to every
%% press (the button spins until it gets one), so Text may be empty.
-spec answer_callback(binary(), unicode:chardata()) -> ok | {error, term()}.
answer_callback(Id, Text) ->
    api(<<"answerCallbackQuery">>,
        #{callback_query_id => Id, text => unicode:characters_to_binary(Text)}).

%% The answer comes back as an ordinary message whose reply_to_message is
%% this one.
-spec send_force_reply(integer(), unicode:chardata()) -> ok | {error, term()}.
send_force_reply(ChatId, Text) ->
    deliver(#{chat_id => ChatId, text => unicode:characters_to_binary(Text),
              reply_markup => #{force_reply => true}}).

%% A message to be edited later: its id comes back.
-spec send_status(integer(), unicode:chardata()) -> {ok, integer()} | {error, term()}.
send_status(ChatId, Text) ->
    case request(<<"sendMessage">>, #{chat_id => ChatId, text => unicode:characters_to_binary(Text)}) of
        {ok, #{<<"message_id">> := Id}} -> {ok, Id};
        Error -> failed(Error)
    end.

%% Telegram refuses an edit that changes nothing; that's not worth a log line.
-spec edit_text(integer(), integer(), unicode:chardata()) -> ok | {error, term()}.
edit_text(ChatId, MessageId, Text) ->
    case request(<<"editMessageText">>, #{chat_id => ChatId, message_id => MessageId,
                                         text => unicode:characters_to_binary(Text)}) of
        {ok, _} -> ok;
        {error, telegram, {400, _, <<"Bad Request: message is not modified", _/binary>>}} -> ok;
        Error -> failed(Error)
    end.

%% Shows "typing..." until the next message is sent, or about 5 seconds.
-spec typing(integer()) -> ok | {error, term()}.
typing(ChatId) ->
    api(<<"sendChatAction">>, #{chat_id => ChatId, action => <<"typing">>}).

%% Telegram caps a caption at 1024 characters.
-spec send_photo(integer(), binary(), unicode:chardata()) -> ok | {error, term()}.
send_photo(ChatId, Png, Caption) ->
    api(<<"sendPhoto">>,
        {multipart, [{<<"chat_id">>, integer_to_binary(ChatId)},
                     {<<"caption">>, string:slice(unicode:characters_to_binary(Caption), 0, 1024)},
                     {<<"photo">>, Png,
                      {<<"form-data">>, [{<<"name">>, <<"photo">>}, {<<"filename">>, <<"chart.png">>}]},
                      [{<<"content-type">>, <<"image/png">>}]}]}).

%% Bots may send files up to 50 MB; the caller checks the size.
-spec send_document(integer(), unicode:chardata(), binary()) -> ok | {error, term()}.
send_document(ChatId, Name, Bytes) ->
    api(<<"sendDocument">>,
        {multipart, [{<<"chat_id">>, integer_to_binary(ChatId)},
                     {<<"document">>, Bytes,
                      {<<"form-data">>, [{<<"name">>, <<"document">>},
                                         {<<"filename">>, unicode:characters_to_binary(Name)}]},
                      [{<<"content-type">>, <<"application/octet-stream">>}]}]}).

markup(Rows) ->
    #{inline_keyboard => [[#{text => unicode:characters_to_binary(Label), callback_data => Data}
                           || {Label, Data} <- Row] || Row <- Rows]}.

deliver(Msg) ->
    api(<<"sendMessage">>, Msg).

api(Method, Payload) ->
    case request(Method, Payload) of
        {ok, _} -> ok;
        ok -> ok;
        Error -> failed(Error)
    end.

%% pe4kin's answer, with one retry on a fresh pool if the connection failed.
request(Method, Payload) ->
    Result = call(Method, Payload),
    case connection_lost(Result) of
        true ->
            io:format("TELEGRAM: ~s failed on the connection (~p), reconnecting~n",
                      [Method, Result]),
            reset_pool(),
            call(Method, Payload);
        false ->
            Result
    end.

%% Payload is a map for JSON, or {multipart, Parts} as pe4kin_http takes it.
call(Method, Payload) ->
    Body = case Payload of
               {multipart, _} -> Payload;
               _ -> {json, Payload}
           end,
    try pe4kin:api_call(bot(), Method, Body)
    catch Class:Reason -> {error, crashed, {Class, Reason}}
    end.

%% A transport failure (or pe4kin crashing on gun_pool's no_connection_available),
%% not an error Telegram answered with: those would only fail again.
-spec connection_lost(term()) -> boolean().
connection_lost({error, http, _}) -> true;
connection_lost({error, crashed, _}) -> true;
connection_lost(_) -> false.

%% One at a time: several processes may find the pool dead at once. (The
%% lock id's second element is the holder, so it must be self().)
reset_pool() ->
    global:trans({{?MODULE, pool}, self()},
                 fun() ->
                         %% stop_pool/0 badmatches when there is no pool left to stop.
                         try pe4kin_http:stop_pool() catch error:_ -> ok end,
                         try pe4kin_http:start_pool()
                         catch C:R -> io:format("TELEGRAM: pool restart failed: ~p:~p~n", [C, R])
                         end
                 end).

failed(Error) ->
    io:format("TELEGRAM: send failed: ~p~n", [Error]),
    {error, Error}.

%% Split between lines so each part fits one message.
pre_parts(Escaped) ->
    Lines = binary:split(Escaped, <<"\n">>, [global]),
    {Parts, Last} = lists:foldl(
                      fun(Line, {Done, Cur}) when byte_size(Cur) + byte_size(Line) > ?PRE_MAX,
                                                    Cur =/= <<>> ->
                              {[Cur | Done], Line};
                         (Line, {Done, <<>>}) ->
                              {Done, Line};
                         (Line, {Done, Cur}) ->
                              {Done, <<Cur/binary, "\n", Line/binary>>}
                      end, {[], <<>>}, Lines),
    lists:reverse([Last | Parts]).

html_escape(Text) ->
    lists:foldl(fun({From, To}, T) -> binary:replace(T, From, To, [global]) end,
                Text, [{<<"&">>, <<"&amp;">>}, {<<"<">>, <<"&lt;">>}, {<<">">>, <<"&gt;">>}]).
