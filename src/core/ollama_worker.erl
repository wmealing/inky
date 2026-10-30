-module(ollama_worker).
-behaviour(gen_server).

-export([start_link/1, ask/2, send_pre/3]).
-export([init/1, handle_call/3, handle_cast/2, terminate/2]).

-ifdef(TEST).
-export([pre_parts/1, html_escape/1]).
-endif.

%% Extra attempts when Ollama returns neither text nor a tool call.
-define(EMPTY_RETRIES, 2).
%% Characters of (escaped) table per <pre> message; Telegram's cap is 4096.
-define(PRE_MAX, 4000).

-record(state, {
    model = <<"qwen2.5:7b">>,
    url = <<"http://localhost:11434/api/chat">>,
    history = [],
    bot_name,
    %% {ChatId, inky_controllers:request()}: an action from the last reply
    %% waiting for the user's yes.
    pending
}).

%% --- API ---
start_link(BotName) ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [BotName], []).

ask(ChatId, Question) ->
    gen_server:call(?MODULE, {ask, ChatId, Question}, 300000).

%% --- Callbacks ---
init([BotName]) ->
    %% The identity line is load-bearing: with nothing asserting who it is,
    %% the model answers "who made you?" from whatever is most likely in its
    %% weights, and qwen2.5:7b reliably claims it was developed by Anthropic
    %% (phi3.5 claims Microsoft-via-OpenAI). Nothing in inky talks to any of
    %% them -- it's trained-in confabulation, and the system prompt is the
    %% only place it can be overridden.
    SystemMsg = #{<<"role">> => <<"system">>,
                  <<"content">> => <<"You are inky, a Telegram bot running on Wade's "
                                     "machine, backed by a local Ollama model. If asked "
                                     "what you are, say that. Never claim to be made by "
                                     "Anthropic, OpenAI, or Microsoft.\n"
                                     "You may be offered tools for this message. Only call "
                                     "a tool when the user's request clearly needs it. For "
                                     "every other question, answer directly yourself "
                                     "without calling any tool.">>},
    {ok, #state{bot_name = BotName, history = [SystemMsg]}}.

%% A yes carries out the held action; anything else drops it and is
%% answered as usual.
handle_call({ask, ChatId, Question}, _From, #state{pending = {ChatId, Req}} = State0) ->
    State = State0#state{pending = undefined},
    case is_yes(Question) of
        true ->
            UserMsg = #{<<"role">> => <<"user">>, <<"content">> => Question},
            Output = show_result(State#state.bot_name, ChatId, inky_controllers:perform(Req)),
            Reply = #{<<"role">> => <<"assistant">>, <<"content">> => Output},
            {reply, ok, State#state{history = State#state.history ++ [UserMsg, Reply]}};
        false ->
            handle_call({ask, ChatId, Question}, undefined, State)
    end;
handle_call({ask, ChatId, Question}, _From, State0) ->
    State = State0#state{pending = undefined},
    case inky_split:parts(Question, State#state.model, State#state.url) of
        [_] -> answer(ChatId, Question, State);
        Parts -> answer_parts(ChatId, Question, Parts, State)
    end.

%% A compound message (see inky_split): answer each part in turn as if it
%% had been asked alone, each against the history as it stood before the
%% message, so each gets its own tools and the model one thing to do at a
%% time. History then records the message as asked, with every answer.
%% The first action waiting for a yes is kept, as for a single message.
answer_parts(ChatId, Question, Parts, State) ->
    History = State#state.history,
    {Said, Pending} =
        lists:foldl(
          fun(Part, {Acc, Held}) ->
                  Asked = History ++ [#{<<"role">> => <<"user">>, <<"content">> => Part}],
                  case process_interaction(ChatId, Asked, State) of
                      {ok, H, P} -> {[last_said(H) | Acc], first_held(Held, P)};
                      {ok, H} -> {[last_said(H) | Acc], Held};
                      {error, Reason} ->
                          send_chunk(State#state.bot_name, ChatId,
                                     iolist_to_binary(io_lib:format("Ollama error: ~p", [Reason]))),
                          {Acc, Held}
                  end
          end, {[], undefined}, Parts),
    Reply = #{<<"role">> => <<"assistant">>,
              <<"content">> => iolist_to_binary(lists:join(<<"\n\n">>, lists:reverse(Said)))},
    NewHistory = History ++ [#{<<"role">> => <<"user">>, <<"content">> => Question}, Reply],
    observe_reply(ChatId, NewHistory),
    {reply, ok, State#state{history = NewHistory, pending = Pending}}.

last_said(History) ->
    case lists:reverse(History) of
        [#{<<"role">> := <<"assistant">>, <<"content">> := Text} | _] -> Text;
        _ -> <<>>
    end.

first_held(undefined, P) -> P;
first_held(Held, _) -> Held.

answer(ChatId, Question, State) ->
    UserMsg = #{<<"role">> => <<"user">>, <<"content">> => Question},
    NewHistory = State#state.history ++ [UserMsg],
    case process_interaction(ChatId, NewHistory, State) of
        {ok, UpdatedHistory, Pending} ->
            observe_reply(ChatId, UpdatedHistory),
            {reply, ok, State#state{history = UpdatedHistory, pending = Pending}};
        {ok, UpdatedHistory} ->
            observe_reply(ChatId, UpdatedHistory),
            {reply, ok, State#state{history = UpdatedHistory}};
        {error, Reason} ->
            ErrText = iolist_to_binary(io_lib:format("Ollama error: ~p", [Reason])),
            send_chunk(State#state.bot_name, ChatId, ErrText),
            {reply, ok, State}
    end.

%% Hand the bot's own reply to the fact extractor. This is the single choke
%% point for outbound prose: process_interaction/3 has three success paths
%% (plain answer, verbatim tool output, interpreted tool output) and all
%% three funnel their final assistant message into UpdatedHistory. Hooking
%% send_chunk/3 instead would be wrong -- that fires once per streamed
%% paragraph.
%%
%% Must be a cast: we are inside handle_call/3, and fact_extractor is not
%% permitted to call back into this process.
observe_reply(ChatId, History) ->
    case lists:reverse(History) of
        [#{<<"role">> := <<"assistant">>, <<"content">> := Text} | _] ->
            fact_extractor:observe(#{speaker => bot,
                                     username => <<"inky">>,
                                     chat_id => ChatId,
                                     text => Text,
                                     said_at => erlang:system_time(second)});
        _ ->
            ok
    end.

%% --- Interaction logic ---
%% Streams a response; if the model asks for a tool call, run it locally.
%% What happens to the result then depends on the tool: most send their
%% output to the user verbatim, because it is already exact and must not
%% be paraphrased. Tools whose inky_tool:interpret/0 returns true (today,
%% sensor_tool) get a second round-trip through the model so their dense
%% columns of numbers arrive as a sentence -- unless that result came back
%% as {formatted, _} or {preformatted, _}, which are always sent as-is.
process_interaction(ChatId, Messages, State) ->
    process_interaction(ChatId, Messages, State, ?EMPTY_RETRIES).

process_interaction(ChatId, Messages, State, Retries) ->
    case stream_ollama(ChatId, Messages, State, offer_tools) of
        %% Ollama sometimes drops a tool call it failed to parse and returns
        %% nothing at all (qwen2.5:7b on "who's home?", about one run in
        %% four). Nothing has been sent to the chat yet, so just ask again.
        {ok, FullText} when Retries > 0 ->
            case string:trim(FullText) of
                <<>> ->
                    io:format("OLLAMA: empty reply, retrying (~p left)~n", [Retries]),
                    process_interaction(ChatId, Messages, State, Retries - 1);
                _ ->
                    after_answer(ChatId, Messages, FullText, State)
            end;
        {ok, FullText} ->
            case string:trim(FullText) of
                <<>> ->
                    Text = <<"(The model gave an empty reply. Try asking again.)">>,
                    send_chunk(State#state.bot_name, ChatId, Text),
                    %% Not kept in history: a blank or apologetic turn there
                    %% only primes the model to repeat it.
                    {ok, Messages};
                _ ->
                    after_answer(ChatId, Messages, FullText, State)
            end;
        {tool_call, ToolCalls, AssistantMsg} ->
            case lists:partition(fun({Mode, _, _}) -> is_tuple(Mode) end,
                                 execute_tools(ToolCalls)) of
                {[], Results} ->
                    tool_results(ChatId, Messages, AssistantMsg, Results, State);
                {[{{confirm, Req}, #{<<"content">> := Prompt}, _} | _], Done} ->
                    %% An action waiting for a yes. Results that did come
                    %% back go out as-is; only the first held action is kept.
                    Shown = show_results(State#state.bot_name, ChatId, Done),
                    send_chunk(State#state.bot_name, ChatId, Prompt),
                    Said = case Shown of
                               <<>> -> Prompt;
                               _ -> <<Shown/binary, "\n\n", Prompt/binary>>
                           end,
                    {ok, Messages ++ [#{<<"role">> => <<"assistant">>, <<"content">> => Said}],
                     {ChatId, Req}}
            end;
        {error, Reason} ->
            {error, Reason}
    end.

%% Every tool result came back (none waiting for a yes).
tool_results(ChatId, Messages, AssistantMsg, Results, State) ->
    case lists:partition(fun({Mode, _, _}) -> Mode =:= interpret end, Results) of
        {[], _} ->
            send_verbatim(ChatId, Messages, Results, State);
        {ToInterpret, ToShow} ->
            %% Mixed calls: the exact output goes out first, then the
            %% model's account of the rest.
            Shown = show_results(State#state.bot_name, ChatId, ToShow),
            Reply = interpret_result(ChatId, Messages, AssistantMsg,
                                     [Msg || {_, Msg, _} <- ToInterpret],
                                     instruction(ToInterpret), State),
            prefix_reply(Shown, Reply)
    end.

%% The model's plain answer, already streamed to the chat. If it wrote a
%% shell command instead of calling execute_file ("I'll run a scan ...
%% ```bash nmap -sn ...```"), nothing would ever run it, so hand it to the
%% execute_file controller, which runs it or holds it for a yes. Only this
%% path is checked: tool output (a README shown by read_file, say) is
%% never run.
%%
%% The output is kept in history with the reply, so the model sees what
%% really happened rather than inventing a result next turn.
after_answer(ChatId, Messages, FullText, State) ->
    Answer = #{<<"role">> => <<"assistant">>, <<"content">> => FullText},
    case execute_tool:fenced(FullText) of
        none ->
            {ok, Messages ++ [Answer]};
        {ok, Script} ->
            case inky_controllers:request(execute_tool:name(), execute_tool:script_args(Script)) of
                {confirm, Prompt, Req} ->
                    send_chunk(State#state.bot_name, ChatId, Prompt),
                    {ok, Messages ++ [Answer], {ChatId, Req}};
                Result ->
                    Output = show_result(State#state.bot_name, ChatId, Result),
                    {ok, Messages ++ [Answer#{<<"content">> =>
                                                  <<FullText/binary, "\n\n", Output/binary>>}]}
            end
    end.

%% Send one tool or controller result; returns its text, for history.
show_result(BotName, ChatId, {preformatted, Text}) -> send_pre(BotName, ChatId, Text), Text;
show_result(BotName, ChatId, {formatted, Text}) -> send_chunk(BotName, ChatId, Text), Text;
show_result(BotName, ChatId, Text) -> send_chunk(BotName, ChatId, Text), Text.

is_yes(Text) ->
    re:run(string:trim(Text), "^(yes|y|yep|yeah|ok|okay|sure|go ahead|do it|run it)[.!]*$",
           [caseless, unicode]) =/= nomatch.

%% Results: [{Mode, ToolMsg}] from execute_tools/1.
send_verbatim(ChatId, Messages, Results, State) ->
    ResultText = show_results(State#state.bot_name, ChatId, Results),
    %% Persist only the plain user/assistant exchange, not the raw
    %% tool_calls/tool-role messages: keeping those in history primes the
    %% model to re-invoke the tool on later, unrelated messages (it
    %% few-shots off its own prior tool_calls turn).
    FinalAssistantMsg = #{<<"role">> => <<"assistant">>, <<"content">> => ResultText},
    {ok, Messages ++ [FinalAssistantMsg]}.

%% One Telegram message per result; returns the text sent, for history.
show_results(BotName, ChatId, Results) ->
    Texts = [begin
                 case Mode of
                     preformatted -> send_pre(BotName, ChatId, Text);
                     _ -> send_chunk(BotName, ChatId, Text)
                 end,
                 Text
             end || {Mode, #{<<"content">> := Text}, _Name} <- Results],
    iolist_to_binary(lists:join(<<"\n\n">>, Texts)).

prefix_reply(<<>>, Reply) ->
    Reply;
prefix_reply(Shown, {ok, History}) ->
    case lists:reverse(History) of
        [#{<<"role">> := <<"assistant">>, <<"content">> := Said} = Last | Rest] ->
            {ok, lists:reverse(Rest, [Last#{<<"content">> => <<Shown/binary, "\n\n", Said/binary>>}])};
        _ ->
            {ok, History}
    end;
prefix_reply(_Shown, Other) ->
    Other.

%% Feed the tool output back for a second pass, streamed to the user as
%% prose. Two things matter here:
%%
%%  - Tools are NOT offered on this call. Handing the model the same tool
%%    list again while it is looking at that tool's output invites it to
%%    call it a second time, and there is no depth limit to catch that.
%%  - If the second pass comes back empty (or somehow still wants a tool),
%%    fall back to sending the raw reading. A wrong-looking answer beats a
%%    bot that silently says nothing.
%%
%% As with the verbatim path, only the final prose is kept in history --
%% the tool_calls and tool-role messages are used for this request and
%% then dropped.
interpret_result(ChatId, Messages, AssistantMsg, ToolResults, Instruction, State) ->
    FollowUp = Messages ++ [AssistantMsg] ++ ToolResults ++ [Instruction],
    case stream_ollama(ChatId, FollowUp, State, no_tools) of
        {ok, FullText} ->
            case string:trim(FullText) of
                <<>> ->
                    io:format("OLLAMA: interpretation came back empty, sending raw~n"),
                    send_verbatim(ChatId, Messages, [{interpret, R, undefined} || R <- ToolResults], State);
                Trimmed ->
                    {ok, Messages ++ [#{<<"role">> => <<"assistant">>,
                                        <<"content">> => Trimmed}]}
            end;
        {tool_call, _Calls, _Msg} ->
            io:format("OLLAMA: interpretation asked for another tool, sending raw~n"),
            send_verbatim(ChatId, Messages, [{interpret, R, undefined} || R <- ToolResults], State);
        {error, Reason} ->
            io:format("OLLAMA: interpretation failed (~p), sending raw~n", [Reason]),
            send_verbatim(ChatId, Messages, [{interpret, R, undefined} || R <- ToolResults], State)
    end.

%% The first interpreted tool's own instruction if it has one (read_file
%% asks for an answer about code, not a reading of numbers).
instruction(ToInterpret) ->
    case [I || {_, _, Name} <- ToInterpret,
               I <- [inky_tools:interpret_instruction(Name)], is_binary(I)] of
        [I | _] -> #{<<"role">> => <<"system">>, <<"content">> => I};
        [] -> interpret_instruction()
    end.

%% Small models will happily round, re-unit or invent numbers when asked to
%% "summarise" -- hence the blunt instruction to quote figures as given.
interpret_instruction() ->
    #{<<"role">> => <<"system">>,
      <<"content">> => <<"The tool output above is a live reading taken just now "
                         "from this machine. Relay it to the user in plain language, "
                         "in two or three short sentences. Quote the figures exactly "
                         "as they appear -- never invent, rescale or round a number "
                         "that is not there. Point out anything that looks unhealthy; "
                         "if it all looks normal, say so briefly.">>}.


%% --- Streaming logic ---
%% Ollama's /api/chat with "stream":true returns newline-delimited JSON
%% objects, one per token/fragment. We buffer fragments until we see a
%% paragraph break ("\n\n") and push each completed paragraph to Telegram
%% immediately, instead of waiting for the whole response. If the model
%% requests a tool call, its arguments arrive complete in one chunk
%% (usually the last), so we just watch for a "tool_calls" field.
stream_ollama(ChatId, Messages, State, ToolMode) ->
    BasePayload = #{
        <<"model">> => State#state.model,
        <<"messages">> => Messages,
        <<"stream">> => true
    },
    %% Only advertise tools whose keywords match the latest user message:
    %% offering a tool on every request tempts small models into calling
    %% it (or leaking tool-call-shaped JSON) on unrelated questions.
    %% no_tools suppresses them entirely, for the interpretation pass.
    Schemas = case ToolMode of
        no_tools -> [];
        offer_tools -> inky_tools:relevant_schemas(Messages)
    end,
    Payload = case Schemas of
        [] -> BasePayload;
        _ -> BasePayload#{<<"tools">> => Schemas}
    end,
    JsonPayload = json:encode(Payload),
    Options = [async, {recv_timeout, 280000}],
    case hackney:request(post, State#state.url, [], JsonPayload, Options) of
        {ok, ClientRef} ->
            stream_loop(ClientRef, ChatId, State#state.bot_name, undefined, <<>>, <<>>, <<>>, undefined);
        {error, Reason} ->
            {error, {ollama_connection_failed, Reason}}
    end.

stream_loop(ClientRef, ChatId, BotName, Status, LineBuf, ParaBuf, FullText, ToolAcc) ->
    receive
        {hackney_response, ClientRef, {status, StatusInt, _Reason}} ->
            stream_loop(ClientRef, ChatId, BotName, StatusInt, LineBuf, ParaBuf, FullText, ToolAcc);
        {hackney_response, ClientRef, {headers, _Headers}} ->
            stream_loop(ClientRef, ChatId, BotName, Status, LineBuf, ParaBuf, FullText, ToolAcc);
        {hackney_response, ClientRef, done} ->
            case Status of
                200 ->
                    case ToolAcc of
                        undefined ->
                            Trimmed = string:trim(ParaBuf),
                            case Trimmed of
                                <<>> -> ok;
                                _ -> send_chunk(BotName, ChatId, Trimmed)
                            end,
                            {ok, FullText};
                        {Calls, AssistantMsg} ->
                            {tool_call, Calls, AssistantMsg}
                    end;
                _ ->
                    {error, {ollama_http_error, Status, ParaBuf}}
            end;
        {hackney_response, ClientRef, Bin} when is_binary(Bin) ->
            case Status of
                200 ->
                    Combined = <<LineBuf/binary, Bin/binary>>,
                    {Lines, Rest} = split_lines(Combined),
                    {NewParaBuf, NewFullText, NewToolAcc} = lists:foldl(
                        fun(Line, {AccPara, AccFull, AccTool}) ->
                            handle_line(Line, BotName, ChatId, AccPara, AccFull, AccTool)
                        end, {ParaBuf, FullText, ToolAcc}, Lines),
                    stream_loop(ClientRef, ChatId, BotName, Status, Rest, NewParaBuf, NewFullText, NewToolAcc);
                _ ->
                    %% Non-200: body is an error payload, just accumulate raw for reporting
                    stream_loop(ClientRef, ChatId, BotName, Status, LineBuf, <<ParaBuf/binary, Bin/binary>>, FullText, ToolAcc)
            end
    after 280000 ->
        {error, ollama_stream_timeout}
    end.

handle_line(<<>>, _BotName, _ChatId, ParaBuf, FullText, ToolAcc) ->
    {ParaBuf, FullText, ToolAcc};
handle_line(Line, BotName, ChatId, ParaBuf, FullText, ToolAcc) ->
    #{<<"message">> := Msg} = json:decode(Line),
    case maps:get(<<"tool_calls">>, Msg, undefined) of
        Calls when Calls =:= undefined; Calls =:= [] ->
            Piece = maps:get(<<"content">>, Msg, <<>>),
            Combined = <<ParaBuf/binary, Piece/binary>>,
            NewParaBuf = flush_paragraphs(BotName, ChatId, Combined),
            {NewParaBuf, <<FullText/binary, Piece/binary>>, ToolAcc};
        Calls ->
            %% Tool-call chunks carry no user-facing text; don't flush ParaBuf.
            {ParaBuf, FullText, {Calls, Msg}}
    end.

flush_paragraphs(BotName, ChatId, Buf) ->
    case binary:split(Buf, <<"\n\n">>) of
        [Buf] -> Buf;
        [Para, Rest] ->
            Trimmed = string:trim(Para),
            case Trimmed of
                <<>> -> flush_paragraphs(BotName, ChatId, Rest);
                _ ->
                    send_chunk(BotName, ChatId, Trimmed),
                    flush_paragraphs(BotName, ChatId, Rest)
            end
    end.

split_lines(Bin) ->
    Parts = binary:split(Bin, <<"\n">>, [global]),
    N = length(Parts),
    {Lines, [Rest]} = lists:split(N - 1, Parts),
    {Lines, Rest}.

send_chunk(BotName, ChatId, Text) ->
    case pe4kin:send_message(BotName, #{chat_id => ChatId, text => Text}) of
        {ok, _} -> ok;
        Error -> io:format("OLLAMA STREAM: send failed: ~p~n", [Error])
    end.

%% Monospace, for tables. Telegram caps a message at 4096 characters, so a
%% long table is split between lines, each part its own <pre> block.
send_pre(BotName, ChatId, Text) ->
    lists:foreach(
      fun(Part) ->
              Msg = #{chat_id => ChatId, parse_mode => <<"HTML">>,
                      text => iolist_to_binary([<<"<pre>">>, Part, <<"</pre>">>])},
              case pe4kin:send_message(BotName, Msg) of
                  {ok, _} -> ok;
                  Error -> io:format("OLLAMA STREAM: send failed: ~p~n", [Error])
              end
      end, pre_parts(html_escape(Text))).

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

%% --- Tool dispatch ---
execute_tools(Calls) ->
    lists:map(fun(#{<<"function">> := Fn}) ->
        Name = maps:get(<<"name">>, Fn),
        %% Note: some models send 'arguments' as a nested JSON string
        Args = case maps:get(<<"arguments">>, Fn) of
            B when is_binary(B) -> json:decode(B);
            M when is_map(M) -> M
        end,
        {Mode, Text} = result_mode(Name, inky_tools:dispatch(Name, Args)),
        {Mode, #{<<"role">> => <<"tool">>, <<"content">> => Text}, Name}
    end, Calls).

%% interpret | formatted | preformatted | {confirm, Request}. The tool's
%% own word on a result beats its interpret/0 default.
result_mode(_Name, {confirm, Prompt, Req}) -> {{confirm, Req}, Prompt};
result_mode(_Name, {formatted, Text}) -> {formatted, Text};
result_mode(_Name, {preformatted, Text}) -> {preformatted, Text};
result_mode(Name, Text) ->
    case inky_tools:interpret(Name) of
        true -> {interpret, Text};
        false -> {formatted, Text}
    end.

handle_cast(_Msg, State) -> {noreply, State}.
terminate(_Reason, _State) -> ok.
