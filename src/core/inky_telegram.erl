-module(inky_telegram).

%% The one way inky sends to Telegram.
%%
%%   send(ChatId, Text)       a plain message
%%   send_pre(ChatId, Text)   monospace (<pre>), split under Telegram's cap
%%   owner()                  the chat that unprompted messages go to
%%
%% Sends never raise: a failure is logged and returned as {error, _}, so a
%% flaky network can't crash whatever was replying. Unprompted messages go
%% through message_user (send/1), which also sends them one at a time.

-export([bot/0, owner/0, send/2, send_pre/2]).
-ifdef(TEST).
-export([pre_parts/1, html_escape/1]).
-endif.

%% Telegram's cap is 4096 characters a message; leave room for the tags.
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
    deliver(#{chat_id => ChatId, text => unicode:characters_to_binary(Text)}).

-spec send_pre(integer(), unicode:chardata()) -> ok | {error, term()}.
send_pre(ChatId, Text) ->
    Parts = pre_parts(html_escape(unicode:characters_to_binary(Text))),
    lists:foldl(fun(Part, Acc) ->
                        R = deliver(#{chat_id => ChatId, parse_mode => <<"HTML">>,
                                      text => <<"<pre>", Part/binary, "</pre>">>}),
                        case Acc of ok -> R; _ -> Acc end
                end, ok, Parts).

deliver(Msg) ->
    try pe4kin:send_message(bot(), Msg) of
        {ok, _} -> ok;
        Error -> failed(Error)
    catch
        Class:Reason -> failed({Class, Reason})
    end.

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
