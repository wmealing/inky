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
%% The calls themselves are the Gleam module telegram (telega over httpc),
%% which also retries a call that got no answer. The error is
%% {refused, Code, Description} when Telegram said no, {failed, Reason} when
%% it didn't answer, {crashed, {Class, Reason}} if the call raised,
%% no_token without the `token' setting.
%% Receiving is still pe4kin's (inky).

-export([bot/0, owner/0, send/2, send_pre/2]).
-export([send_keyboard/3, edit_keyboard/3, answer_callback/2, send_force_reply/2]).
-export([send_status/2, edit_text/3, typing/1, send_photo/3, send_document/3]).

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
    each_part(telegram:parts(bin(Text)),
              fun(Part) -> message(ChatId, Part, false, no_markup) end).

-spec send_pre(integer(), unicode:chardata()) -> ok | {error, term()}.
send_pre(ChatId, Text) ->
    each_part(telegram:parts(telegram:html_escape(bin(Text))),
              fun(Part) -> message(ChatId, <<"<pre>", Part/binary, "</pre>">>, true, no_markup) end).

%% Every part is sent, in order; the first failure is the answer.
each_part(Parts, Send) ->
    lists:foldl(fun(Part, Acc) ->
                        R = Send(Part),
                        case Acc of ok -> R; _ -> Acc end
                end, ok, Parts).

-type rows() :: [[{unicode:chardata(), binary()}]].

-spec send_keyboard(integer(), unicode:chardata(), rows()) -> ok | {error, term()}.
send_keyboard(ChatId, Text, Rows) ->
    message(ChatId, bin(Text), false, {buttons, rows(Rows)}).

-spec edit_keyboard(integer(), integer(), rows()) -> ok | {error, term()}.
edit_keyboard(ChatId, MessageId, Rows) ->
    call(edit_markup, fun(T) -> telegram:edit_keyboard(T, ChatId, MessageId, rows(Rows)) end).

%% Telegram shows Text briefly over the chat, and wants an answer to every
%% press (the button spins until it gets one), so Text may be empty.
-spec answer_callback(binary(), unicode:chardata()) -> ok | {error, term()}.
answer_callback(Id, Text) ->
    call(answer_callback, fun(T) -> telegram:answer_callback(T, Id, bin(Text)) end).

%% The answer comes back as an ordinary message whose reply_to_message is
%% this one.
-spec send_force_reply(integer(), unicode:chardata()) -> ok | {error, term()}.
send_force_reply(ChatId, Text) ->
    message(ChatId, bin(Text), false, force_reply).

%% A message to be edited later: its id comes back.
-spec send_status(integer(), unicode:chardata()) -> {ok, integer()} | {error, term()}.
send_status(ChatId, Text) ->
    case request(fun(T) -> telegram:send_message(T, ChatId, bin(Text), false, no_markup) end) of
        {ok, Id} -> {ok, Id};
        Error -> failed(send_message, Error)
    end.

%% An edit that changes nothing counts as done (telegram:edit_text/4).
-spec edit_text(integer(), integer(), unicode:chardata()) -> ok | {error, term()}.
edit_text(ChatId, MessageId, Text) ->
    call(edit_text, fun(T) -> telegram:edit_text(T, ChatId, MessageId, bin(Text)) end).

%% Shows "typing..." until the next message is sent, or about 5 seconds.
-spec typing(integer()) -> ok | {error, term()}.
typing(ChatId) ->
    call(typing, fun(T) -> telegram:typing(T, ChatId) end).

%% Telegram caps a caption at 1024 characters (cut by telegram:send_photo/4).
-spec send_photo(integer(), binary(), unicode:chardata()) -> ok | {error, term()}.
send_photo(ChatId, Png, Caption) ->
    call(send_photo, fun(T) -> telegram:send_photo(T, ChatId, Png, bin(Caption)) end).

%% Bots may send files up to 50 MB; the caller checks the size.
-spec send_document(integer(), unicode:chardata(), binary()) -> ok | {error, term()}.
send_document(ChatId, Name, Bytes) ->
    call(send_document, fun(T) -> telegram:send_document(T, ChatId, bin(Name), Bytes) end).

message(ChatId, Text, Html, Markup) ->
    call(send_message, fun(T) -> telegram:send_message(T, ChatId, Text, Html, Markup) end).

%% Labels as binaries, as the Gleam side takes them.
rows(Rows) ->
    [[{bin(Label), Data} || {Label, Data} <- Row] || Row <- Rows].

call(What, Fun) ->
    case request(Fun) of
        {ok, _} -> ok;
        Error -> failed(What, Error)
    end.

%% No token (tests, a bare shell) fails at once, rather than asking
%% Telegram and waiting out its answer.
request(Fun) ->
    case bin(inky_env:get([token], "")) of
        <<>> -> {error, no_token};
        Token ->
            try Fun(Token)
            catch Class:Reason -> {error, {crashed, {Class, Reason}}}
            end
    end.

failed(What, Error) ->
    io:format("TELEGRAM: ~p failed: ~p~n", [What, Error]),
    Error.

bin(Chars) ->
    unicode:characters_to_binary(Chars).
