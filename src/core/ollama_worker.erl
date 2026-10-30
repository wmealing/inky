-module(ollama_worker).
-behaviour(gen_server).

%% The conversation with the model: one shared history for the bot, the
%% tool-calling round, and the action held for a yes.
%%
%% ask/2 is a cast. The answer goes straight to Telegram, so the caller --
%% inky, the Telegram handler -- never waits on a model that may take a
%% minute, and keeps polling and watching its connection meanwhile.
%% Questions are answered one at a time, in the order asked.
%%
%% Resilience: everything that can fail while answering is contained, so
%% this process (and with it the conversation) survives it --
%%   - each tool call runs under inky_task, so a crashing or hanging tool
%%     is reported as a failed tool, not a dead worker;
%%   - anything else that goes wrong answering one message is logged and
%%     apologised for, and the history stays as it was before the message.

-export([start_link/0, ask/2]).
-export([init/1, handle_call/3, handle_cast/2]).
-ifdef(TEST).
-export([trim/2]).
-endif.

%% Extra attempts when Ollama returns neither text nor a tool call.
-define(EMPTY_RETRIES, 2).
%% Messages kept besides the system prompt. Everything is resent each turn,
%% and past the model's context window Ollama silently drops the *oldest*
%% -- the system prompt first.
-define(HISTORY_MAX, 40).
%% One tool call may take this long before it counts as failed.
-define(TOOL_TIMEOUT, 60000).
-define(STREAM_TIMEOUT, 280000).

-record(state, {
    history = [],
    %% {ChatId, inky_controllers:request()}: an action from the last reply
    %% waiting for the user's yes.
    pending
}).

%% --- API ---
start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

-spec ask(integer(), binary()) -> ok.
ask(ChatId, Question) ->
    gen_server:cast(?MODULE, {ask, ChatId, Question}).

%% --- Callbacks ---
init([]) ->
    %% The identity line is load-bearing: with nothing asserting who it is,
    %% the model answers "who made you?" from whatever is most likely in its
    %% weights, and qwen2.5:7b reliably claims it was developed by Anthropic
    %% (phi3.5 claims Microsoft-via-OpenAI). Nothing in inky talks to any of
    %% them -- it's trained-in confabulation, and the system prompt is the
    %% only place it can be overridden.
    SystemMsg = message(<<"system">>,
                        <<"You are inky, a Telegram bot running on Wade's "
                          "machine, backed by a local Ollama model. If asked "
                          "what you are, say that. Never claim to be made by "
                          "Anthropic, OpenAI, or Microsoft.\n"
                          "You may be offered tools for this message. Only call "
                          "a tool when the user's request clearly needs it. For "
                          "every other question, answer directly yourself "
                          "without calling any tool.">>),
    {ok, #state{history = [SystemMsg]}}.

handle_call(_Request, _From, State) ->
    {reply, {error, unknown_call}, State}.

handle_cast({ask, ChatId, Question}, State) ->
    try answer_message(ChatId, Question, State) of
        #state{history = History} = New -> {noreply, New#state{history = trim(History, ?HISTORY_MAX)}}
    catch
        Class:Reason:Stack ->
            io:format("OLLAMA: answering ~p failed: ~p:~p~n~p~n",
                      [Question, Class, Reason, Stack]),
            send(ChatId, <<"Sorry, that failed on my side (it's in the log).">>),
            {noreply, State#state{pending = undefined}}
    end.

%% A yes carries out the held action; anything else drops it and is
%% answered as usual. A compound message is answered a part at a time.
answer_message(ChatId, Question, #state{pending = {ChatId, Req}} = State) ->
    case is_yes(Question) of
        true ->
            Output = show_result(ChatId, inky_controllers:perform(Req)),
            remember(State#state{pending = undefined}, Question, Output, undefined);
        false ->
            answer_message(ChatId, Question, State#state{pending = undefined})
    end;
answer_message(ChatId, Question, State) ->
    Parts = inky_split:parts(Question),
    {Said, Pending} = lists:foldl(fun(Part, Acc) -> answer_part(ChatId, Part, State, Acc) end,
                                  {[], undefined}, Parts),
    Reply = iolist_to_binary(lists:join(<<"\n\n">>, lists:reverse(Said))),
    New = remember(State#state{pending = undefined}, Question, Reply, Pending),
    observe_reply(ChatId, Reply),
    New.

%% Each part is answered as if asked alone, against the history as it stood
%% before the message, so it gets its own tools and the model one thing to
%% do. The first action held for a yes wins.
answer_part(ChatId, Part, #state{history = History}, {Said, Held}) ->
    case process_interaction(ChatId, History ++ [message(<<"user">>, Part)]) of
        {ok, Text, Pending} -> {[Text | Said], first_held(Held, Pending)};
        {error, Reason} ->
            send(ChatId, iolist_to_binary(io_lib:format("Ollama error: ~p", [Reason]))),
            {Said, Held}
    end.

%% History records the message as asked and everything said back -- but
%% not an empty reply, which only primes the model to repeat it.
remember(State, Question, Reply, Pending) ->
    Said = [message(<<"assistant">>, Reply) || Reply =/= <<>>],
    History = State#state.history ++ [message(<<"user">>, Question) | Said],
    State#state{history = History, pending = Pending}.

first_held(undefined, P) -> P;
first_held(Held, _) -> Held.

%% The system prompt plus the newest Max messages.
trim([System | Rest], Max) when length(Rest) > Max ->
    [System | lists:nthtail(length(Rest) - Max, Rest)];
trim(History, _Max) ->
    History.

%% Hand the bot's own reply to the fact extractor. A cast: fact_extractor
%% must never call back into this process.
observe_reply(_ChatId, <<>>) ->
    ok;
observe_reply(ChatId, Text) ->
    fact_extractor:observe(#{speaker => bot, username => <<"inky">>, chat_id => ChatId,
                             text => Text, said_at => erlang:system_time(second)}).

%% --- Interaction logic ---
%% Streams a response; if the model asks for a tool call, run it locally.
%% What happens to the result then depends on the tool: most send their
%% output to the user verbatim, because it is already exact and must not
%% be paraphrased. Tools whose inky_tool:interpret/0 returns true (today,
%% sensor_tool) get a second round-trip through the model so their dense
%% columns of numbers arrive as a sentence -- unless that result came back
%% as {formatted, _} or {preformatted, _}, which are always sent as-is.
%%
%% Returns {ok, WhatWasSaid, Pending}: the text to keep in history, and an
%% action held for a yes (or undefined).
process_interaction(ChatId, Messages) ->
    process_interaction(ChatId, Messages, ?EMPTY_RETRIES).

process_interaction(ChatId, Messages, Retries) ->
    case stream(ChatId, Messages, offer_tools) of
        {ok, FullText} ->
            case string:trim(FullText) of
                %% Ollama sometimes drops a tool call it failed to parse and
                %% returns nothing at all (qwen2.5:7b on "who's home?", about
                %% one run in four). Nothing has been sent yet, so ask again.
                <<>> when Retries > 0 ->
                    io:format("OLLAMA: empty reply, retrying (~p left)~n", [Retries]),
                    process_interaction(ChatId, Messages, Retries - 1);
                <<>> ->
                    %% Not kept in history: a blank or apologetic turn there
                    %% only primes the model to repeat it.
                    send(ChatId, <<"(The model gave an empty reply. Try asking again.)">>),
                    {ok, <<>>, undefined};
                _ ->
                    after_answer(ChatId, FullText)
            end;
        {tool_call, ToolCalls, AssistantMsg} ->
            case lists:partition(fun({Mode, _, _}) -> is_tuple(Mode) end,
                                 execute_tools(ToolCalls)) of
                {[], Results} ->
                    tool_results(ChatId, Messages, AssistantMsg, Results);
                {[{{confirm, Req}, #{<<"content">> := Prompt}, _} | _], Done} ->
                    %% An action waiting for a yes. Results that did come
                    %% back go out as-is; only the first held action is kept.
                    Shown = show_results(ChatId, Done),
                    send(ChatId, Prompt),
                    {ok, join([Shown, Prompt]), {ChatId, Req}}
            end;
        {error, Reason} ->
            {error, Reason}
    end.

%% Every tool result came back (none waiting for a yes).
tool_results(ChatId, Messages, AssistantMsg, Results) ->
    case lists:partition(fun({Mode, _, _}) -> Mode =:= interpret end, Results) of
        {[], _} ->
            %% Only the text sent is kept, not the tool_calls/tool-role
            %% messages: keeping those primes the model to re-invoke the
            %% tool on later, unrelated messages.
            {ok, show_results(ChatId, Results), undefined};
        {ToInterpret, ToShow} ->
            %% Mixed calls: the exact output goes out first, then the
            %% model's account of the rest.
            Shown = show_results(ChatId, ToShow),
            Said = interpret_result(ChatId, Messages, AssistantMsg,
                                    [Msg || {_, Msg, _} <- ToInterpret], instruction(ToInterpret)),
            {ok, join([Shown, Said]), undefined}
    end.

join(Texts) ->
    iolist_to_binary(lists:join(<<"\n\n">>, [T || T <- Texts, T =/= <<>>])).

%% The model's plain answer, already streamed to the chat. If it wrote a
%% shell command instead of calling execute_file ("I'll run a scan ...
%% ```bash nmap -sn ...```"), nothing would ever run it, so hand it to the
%% execute_file controller, which runs it or holds it for a yes. Only this
%% path is checked: tool output (a README shown by read_file, say) is
%% never run. The output is kept with the reply, so the model sees what
%% really happened rather than inventing a result next turn.
after_answer(ChatId, FullText) ->
    case execute_tool:fenced(FullText) of
        none ->
            {ok, FullText, undefined};
        {ok, Script} ->
            case inky_controllers:request(execute_tool:name(), execute_tool:script_args(Script)) of
                {confirm, Prompt, Req} ->
                    send(ChatId, Prompt),
                    {ok, FullText, {ChatId, Req}};
                Result ->
                    {ok, join([FullText, show_result(ChatId, Result)]), undefined}
            end
    end.

%% Send one tool or controller result; returns its text, for history.
show_result(ChatId, {preformatted, Text}) -> inky_telegram:send_pre(ChatId, Text), Text;
show_result(ChatId, {formatted, Text}) -> send(ChatId, Text), Text;
show_result(ChatId, Text) -> send(ChatId, Text), Text.

is_yes(Text) ->
    re:run(string:trim(Text), "^(yes|y|yep|yeah|ok|okay|sure|go ahead|do it|run it)[.!]*$",
           [caseless, unicode]) =/= nomatch.

%% One Telegram message per result; returns the text sent, for history.
show_results(ChatId, Results) ->
    join([show_result(ChatId, case Mode of
                                  preformatted -> {preformatted, Text};
                                  _ -> Text
                              end)
          || {Mode, #{<<"content">> := Text}, _Name} <- Results]).

%% Feed the tool output back for a second pass, streamed to the user as
%% prose. Tools are NOT offered on this call: handing the model the same
%% tool list while it looks at that tool's output invites it to call it
%% again. If the pass fails, comes back empty, or still wants a tool, the
%% raw reading is sent instead: a wrong-looking answer beats silence.
interpret_result(ChatId, Messages, AssistantMsg, ToolResults, Instruction) ->
    Raw = fun(Why) ->
              io:format("OLLAMA: interpretation ~s, sending raw~n", [Why]),
              join([show_result(ChatId, C) || #{<<"content">> := C} <- ToolResults])
          end,
    case stream(ChatId, Messages ++ [AssistantMsg] ++ ToolResults ++ [Instruction], no_tools) of
        {ok, FullText} ->
            case string:trim(FullText) of
                <<>> -> Raw("came back empty");
                Trimmed -> Trimmed
            end;
        {tool_call, _Calls, _Msg} -> Raw("asked for another tool");
        {error, Reason} -> Raw(io_lib:format("failed (~p)", [Reason]))
    end.

%% The first interpreted tool's own instruction if it has one (read_file
%% asks for an answer about code, not a reading of numbers).
instruction(ToInterpret) ->
    case [I || {_, _, Name} <- ToInterpret,
               I <- [inky_tools:interpret_instruction(Name)], is_binary(I)] of
        [I | _] -> message(<<"system">>, I);
        [] -> interpret_instruction()
    end.

%% Small models will happily round, re-unit or invent numbers when asked to
%% "summarise" -- hence the blunt instruction to quote figures as given.
interpret_instruction() ->
    message(<<"system">>,
            <<"The tool output above is a live reading taken just now "
              "from this machine. Relay it to the user in plain language, "
              "in two or three short sentences. Quote the figures exactly "
              "as they appear -- never invent, rescale or round a number "
              "that is not there. Point out anything that looks unhealthy; "
              "if it all looks normal, say so briefly.">>).

message(Role, Content) ->
    #{<<"role">> => Role, <<"content">> => Content}.

send(ChatId, Text) ->
    inky_telegram:send(ChatId, Text).

%% --- Streaming ---
%% Ollama's /api/chat with "stream":true returns newline-delimited JSON
%% objects, one per token/fragment. Fragments are buffered until a
%% paragraph break ("\n\n") and each completed paragraph goes to Telegram
%% at once, instead of waiting for the whole response. A tool call's
%% arguments arrive complete in one chunk (usually the last), so we just
%% watch for a "tool_calls" field.
stream(ChatId, Messages, ToolMode) ->
    %% Only advertise tools whose keywords match the latest user message:
    %% offering a tool on every request tempts small models into calling
    %% it (or leaking tool-call-shaped JSON) on unrelated questions.
    Tools = case ToolMode of
                no_tools -> [];
                offer_tools -> inky_tools:relevant_schemas(Messages)
            end,
    case ollama:stream(Messages, Tools) of
        {ok, Ref} -> stream_loop(Ref, ChatId, undefined, <<>>, <<>>, <<>>, undefined);
        {error, Reason} -> {error, Reason}
    end.

stream_loop(Ref, ChatId, Status, LineBuf, ParaBuf, FullText, ToolAcc) ->
    receive
        {hackney_response, Ref, {status, StatusInt, _Reason}} ->
            stream_loop(Ref, ChatId, StatusInt, LineBuf, ParaBuf, FullText, ToolAcc);
        {hackney_response, Ref, {headers, _Headers}} ->
            stream_loop(Ref, ChatId, Status, LineBuf, ParaBuf, FullText, ToolAcc);
        {hackney_response, Ref, done} when Status =:= 200 ->
            case ToolAcc of
                undefined ->
                    case string:trim(ParaBuf) of
                        <<>> -> ok;
                        Trimmed -> send(ChatId, Trimmed)
                    end,
                    {ok, FullText};
                {Calls, AssistantMsg} ->
                    {tool_call, Calls, AssistantMsg}
            end;
        {hackney_response, Ref, done} ->
            {error, {ollama_http_error, Status, ParaBuf}};
        {hackney_response, Ref, {error, Reason}} ->
            {error, {ollama_stream_error, Reason}};
        {hackney_response, Ref, Bin} when is_binary(Bin), Status =:= 200 ->
            {Lines, Rest} = split_lines(<<LineBuf/binary, Bin/binary>>),
            {NewPara, NewFull, NewTool} =
                lists:foldl(fun(Line, {P, F, T}) -> handle_line(Line, ChatId, P, F, T) end,
                            {ParaBuf, FullText, ToolAcc}, Lines),
            stream_loop(Ref, ChatId, Status, Rest, NewPara, NewFull, NewTool);
        {hackney_response, Ref, Bin} when is_binary(Bin) ->
            %% Non-200: the body is an error payload; keep it for the report.
            stream_loop(Ref, ChatId, Status, LineBuf, <<ParaBuf/binary, Bin/binary>>, FullText, ToolAcc)
    after ?STREAM_TIMEOUT ->
        {error, ollama_stream_timeout}
    end.

handle_line(<<>>, _ChatId, ParaBuf, FullText, ToolAcc) ->
    {ParaBuf, FullText, ToolAcc};
handle_line(Line, ChatId, ParaBuf, FullText, ToolAcc) ->
    #{<<"message">> := Msg} = json:decode(Line),
    case maps:get(<<"tool_calls">>, Msg, undefined) of
        Calls when Calls =:= undefined; Calls =:= [] ->
            Piece = maps:get(<<"content">>, Msg, <<>>),
            {flush_paragraphs(ChatId, <<ParaBuf/binary, Piece/binary>>),
             <<FullText/binary, Piece/binary>>, ToolAcc};
        Calls ->
            %% Tool-call chunks carry no user-facing text; don't flush.
            {ParaBuf, FullText, {Calls, Msg}}
    end.

flush_paragraphs(ChatId, Buf) ->
    case binary:split(Buf, <<"\n\n">>) of
        [Buf] -> Buf;
        [Para, Rest] ->
            case string:trim(Para) of
                <<>> -> ok;
                Trimmed -> send(ChatId, Trimmed)
            end,
            flush_paragraphs(ChatId, Rest)
    end.

split_lines(Bin) ->
    Parts = binary:split(Bin, <<"\n">>, [global]),
    {Lines, [Rest]} = lists:split(length(Parts) - 1, Parts),
    {Lines, Rest}.

%% --- Tool dispatch ---
%% Each call runs under inky_task: a tool that crashes or hangs is reported
%% to the model and the user as failed, and this process carries on.
execute_tools(Calls) ->
    [execute_tool(Fn) || #{<<"function">> := Fn} <- Calls].

execute_tool(Fn) ->
    Name = maps:get(<<"name">>, Fn, <<"?">>),
    Run = fun() -> inky_tools:dispatch(Name, arguments(Fn)) end,
    Result = case inky_task:run(Run, ?TOOL_TIMEOUT) of
                 {ok, R} -> R;
                 {error, Reason} ->
                     io:format("OLLAMA: tool ~s failed: ~p~n", [Name, Reason]),
                     {formatted, iolist_to_binary(["The ", Name, " tool failed",
                                                   case Reason of timeout -> " (it took too long)";
                                                                  _ -> "" end, "."])}
             end,
    {Mode, Text} = result_mode(Name, Result),
    {Mode, #{<<"role">> => <<"tool">>, <<"content">> => Text}, Name}.

%% Some models send the arguments as a JSON string rather than an object.
arguments(Fn) ->
    case maps:get(<<"arguments">>, Fn, #{}) of
        B when is_binary(B) -> json:decode(B);
        M when is_map(M) -> M;
        _ -> #{}
    end.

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
