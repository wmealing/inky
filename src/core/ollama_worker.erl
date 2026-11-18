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
%% Tools run in rounds (rounds/5): after each, the model sees the results
%% and either calls another tool or answers, for up to ?MAX_ROUNDS. One
%% status message in the chat is edited as the rounds go ("Step 2 of up to
%% 4: where_is..."), and "typing..." shows while the model thinks.
%%
%% Resilience: everything that can fail while answering is contained, so
%% this process (and with it the conversation) survives it --
%%   - each tool call runs under inky_task, so a crashing or hanging tool
%%     is reported as a failed tool, not a dead worker;
%%   - anything else that goes wrong answering one message is logged and
%%     apologised for, and the history stays as it was before the message.

-export([start_link/0, ask/2, ask/3, last_reply/0, clear/0]).
-export([init/1, handle_call/3, handle_cast/2]).
-ifdef(TEST).
-export([trim/2, new_calls/2, call_summary/1, status_text/4, answer_text/1, adds_to/2]).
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
%% Tool rounds per message: the model may look at results and call another
%% tool this many times in all, then has to answer.
-define(MAX_ROUNDS, 4).

-record(state, {
    history = [],
    %% {ChatId, inky_controllers:request()}: an action from the last reply
    %% waiting for the user's yes.
    pending
}).

%% One message's tool rounds.
-record(loop, {
    round = 1,
    status,             %% Telegram message id of the progress message
    steps = [],         %% one summary per round, oldest first
    done = [],          %% {Name, Args} of every call made, never repeated
    shown = [],         %% texts already sent, newest first
    unrelayed = []      %% {interpret, ToolMsg, Name} the model must still relay
}).

%% --- API ---
start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

-spec ask(integer(), binary()) -> ok.
ask(ChatId, Question) ->
    ask(ChatId, Question, #{}).

%% Meta: user, asked_at (ms), for conversation_log, which gets the question
%% and the answer once it is complete.
-spec ask(integer(), binary(), map()) -> ok.
ask(ChatId, Question, Meta) ->
    gen_server:cast(?MODULE, {ask, ChatId, Question, Meta}).

%% The newest thing the bot said in the conversation, for "save this to
%% learning.md" (save_reply), which must write exactly that, not the
%% model's copy of it. The conversation is shared, so it's the last reply
%% to anyone. Waits behind a message being answered, up to 5s.
-spec last_reply() -> {ok, binary()} | none | {error, busy}.
last_reply() ->
    try gen_server:call(?MODULE, last_reply, 5000)
    catch exit:_ -> {error, busy}
    end.

%% Forget the conversation (/clear, /new): back to the system prompt alone,
%% and any action held for a yes dropped. {ok, MessagesDropped}. Waits
%% behind a message being answered, up to 5s.
-spec clear() -> {ok, non_neg_integer()} | {error, busy}.
clear() ->
    try gen_server:call(?MODULE, clear, 5000)
    catch exit:_ -> {error, busy}
    end.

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
                          "You cannot set reminders, timers or alarms, and must "
                          "never say you have. If asked for one, tell the user to "
                          "say \"remind me to <what> <when>\", e.g. \"remind me to "
                          "call mum in 20 minutes\".\n"
                          "You cannot remember things between conversations yourself, "
                          "and must never say you will. To keep something, the user "
                          "says \"remember that <what>\".\n"
                          "You may be offered tools for this message. Only call "
                          "a tool when the user's request clearly needs it. For "
                          "every other question, answer directly yourself "
                          "without calling any tool.">>),
    {ok, #state{history = [SystemMsg]}}.

handle_call(clear, _From, #state{history = [System | Rest]} = State) ->
    io:format("OLLAMA: conversation cleared (~p messages)~n", [length(Rest)]),
    {reply, {ok, length(Rest)}, State#state{history = [System], pending = undefined}};
handle_call(last_reply, _From, #state{history = History} = State) ->
    Said = [C || #{<<"role">> := <<"assistant">>, <<"content">> := C} <- History, C =/= <<>>],
    {reply, case Said of [] -> none; _ -> {ok, lists:last(Said)} end, State};
handle_call(_Request, _From, State) ->
    {reply, {error, unknown_call}, State}.

handle_cast({ask, ChatId, Question, Meta}, State) ->
    At = maps:get(asked_at, Meta, erlang:system_time(millisecond)),
    Log = fun(Entry) ->
                  conversation_log:record(
                    maps:merge(#{question => Question, chat => ChatId, asked_at => At,
                                 by => iolist_to_binary(["model (", ollama:model(), ")"]),
                                 took_ms => erlang:system_time(millisecond) - At},
                               maps:merge(maps:with([user], Meta), Entry)))
          end,
    try answer_message(ChatId, Question, State) of
        {#state{history = History} = New, Entry} ->
            Log(Entry),
            %% Buttons to download the files the answer names.
            file_send:offer(ChatId, maps:get(answer, Entry, <<>>)),
            {noreply, New#state{history = trim(History, ?HISTORY_MAX)}}
    catch
        Class:Reason:Stack ->
            io:format("OLLAMA: answering ~p failed: ~p:~p~n~p~n",
                      [Question, Class, Reason, Stack]),
            Sorry = <<"Sorry, that failed on my side (it's in the log).">>,
            send(ChatId, Sorry),
            Log(#{answer => Sorry, error => iolist_to_binary(io_lib:format("~p:~p", [Class, Reason]))}),
            {noreply, State#state{pending = undefined}}
    end.

%% A yes carries out the held action; anything else drops it and is
%% answered as usual. A compound message is answered a part at a time.
%% Returns {NewState, LogEntry}: what conversation_log records beyond the
%% question (answer, steps, parts, error).
answer_message(ChatId, Question, #state{pending = {ChatId, Req}} = State) ->
    case is_yes(Question) of
        true ->
            Output = show_result(ChatId, inky_controllers:perform(Req)),
            {remember(State#state{pending = undefined}, Question, Output, undefined),
             #{answer => Output, steps => [<<"the action held for a yes">>]}};
        false ->
            answer_message(ChatId, Question, State#state{pending = undefined})
    end;
answer_message(ChatId, Question, State) ->
    Parts = inky_split:parts(Question),
    {Said, Pending, Steps, Errors} =
        lists:foldl(fun(Part, Acc) -> answer_part(ChatId, Part, State, Acc) end,
                    {[], undefined, [], []}, Parts),
    Reply = iolist_to_binary(lists:join(<<"\n\n">>, lists:reverse(Said))),
    New = remember(State#state{pending = undefined}, Question, Reply, Pending),
    Sent = iolist_to_binary(lists:join(<<"\n\n">>, [R || R <- [Reply | Errors], R =/= <<>>])),
    {New, maps:merge(#{answer => Sent, steps => Steps, parts => Parts},
                     case Errors of
                         [] -> #{};
                         _ -> #{error => iolist_to_binary(lists:join(<<"; ">>, Errors))}
                     end)}.

%% Each part is answered as if asked alone, against the history as it stood
%% before the message, so it gets its own tools and the model one thing to
%% do. The first action held for a yes wins.
answer_part(ChatId, Part, #state{history = History}, {Said, Held, Steps, Errors}) ->
    case process_interaction(ChatId, History ++ notes(Part) ++ [message(<<"user">>, Part)]) of
        {ok, Text, Pending, PartSteps} ->
            {[Text | Said], first_held(Held, Pending), Steps ++ PartSteps, Errors};
        {error, Reason} ->
            Error = iolist_to_binary(io_lib:format("Ollama error: ~p", [Reason])),
            send(ChatId, Error),
            {Said, Held, Steps, Errors ++ [Error]}
    end.

%% Memories that may answer the question, beside it for this turn only
%% (history keeps the question as asked): the model needn't call a tool.
notes(Part) ->
    case memory:notes(Part) of
        [] -> [];
        Lines -> [message(<<"system">>,
                          iolist_to_binary(["The user asked you to remember these, and they "
                                            "may answer the next message:\n",
                                            lists:join("\n", [["- ", L] || L <- Lines])]))]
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

%% --- Interaction logic ---
%% Streams a response; if the model asks for a tool call, run it locally
%% and go round (rounds/5). What happens to each result depends on the
%% tool: most send their output to the user verbatim, because it is
%% already exact and must not be paraphrased. Tools whose
%% inky_tool:interpret/0 returns true (today, sensor_tool) are relayed by
%% the model instead, so their dense columns of numbers arrive as a
%% sentence -- unless that result came back as {formatted, _} or
%% {preformatted, _}, which are always sent as-is. Either way the model
%% sees every result, and may call another tool before it answers.
%%
%% Returns {ok, WhatWasSaid, Pending, Steps}: the text to keep in history, an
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
                    {ok, <<>>, undefined, []};
                _ ->
                    after_answer(ChatId, FullText)
            end;
        {tool_call, ToolCalls, AssistantMsg} ->
            rounds(ChatId, Messages, ToolCalls, AssistantMsg, #loop{});
        {error, Reason} ->
            {error, Reason}
    end.

%% One round: run the calls the model asked for (none it already made),
%% send the exact results, then show the model everything and let it call
%% again or answer. The last round gets no tools, so it must answer.
%% Returns {ok, WhatWasSaid, Pending, Steps} like process_interaction/3.
rounds(ChatId, Messages, Calls, AssistantMsg, L0) ->
    case new_calls(Calls, L0#loop.done) of
        [] ->
            %% Only repeats: the model is going round in circles.
            wrap_up(ChatId, L0, <<>>, done);
        New ->
            L = progress(ChatId, L0#loop{steps = L0#loop.steps ++ [call_summary(New)]}),
            Done = L#loop.done ++ [call_key(C) || C <- New],
            Results = execute_tools(New),
            case lists:partition(fun({Mode, _, _}) -> is_tuple(Mode) end, Results) of
                {[{{confirm, Req}, #{<<"content">> := Prompt}, _} | _], Finished} ->
                    %% An action waiting for a yes. Results that did come
                    %% back go out as-is; only the first held action is kept.
                    Shown = show_results(ChatId, Finished),
                    send(ChatId, Prompt),
                    status(ChatId, L, waiting),
                    {ok, join(lists:reverse(L#loop.shown) ++ [Shown, Prompt]), {ChatId, Req},
                     L#loop.steps};
                {[], _} ->
                    {Interp, Exact} = lists:partition(fun({M, _, _}) -> M =:= interpret end, Results),
                    Shown = show_results(ChatId, Exact),
                    Context = Messages ++ [AssistantMsg] ++ [Msg || {_, Msg, _} <- Results],
                    next_round(ChatId, Context,
                               L#loop{done = Done, shown = [Shown | L#loop.shown],
                                      unrelayed = L#loop.unrelayed ++ Interp})
            end
    end.

%% Hand the model the results. Quiet: nothing streams to the chat until we
%% know it is an answer, not another call or a bare DONE.
next_round(ChatId, Context, #loop{round = Round} = L) ->
    Mode = case Round >= ?MAX_ROUNDS of
               true -> no_tools;
               false -> offer_tools
           end,
    inky_telegram:typing(ChatId),
    case stream(quiet, Context ++ continue_instruction(L, Mode), Mode) of
        {tool_call, Calls, AssistantMsg} when Mode =:= offer_tools ->
            rounds(ChatId, Context, Calls, AssistantMsg, L#loop{round = Round + 1});
        {tool_call, _, _} ->
            wrap_up(ChatId, L, <<>>, limit);
        {ok, Text} ->
            case {answer_text(Text), adds_to(L#loop.unrelayed, L#loop.done)} of
                {<<>>, _} -> wrap_up(ChatId, L, <<>>, end_state(Mode));
                {Answer, false} ->
                    io:format("OLLAMA: dropped a retelling of the one exact result: ~ts~n",
                              [string:slice(Answer, 0, 80)]),
                    wrap_up(ChatId, L, <<>>, end_state(Mode));
                {Answer, true} ->
                    send(ChatId, Answer),
                    wrap_up(ChatId, L#loop{unrelayed = []}, Answer, end_state(Mode))
            end;
        {error, Reason} ->
            io:format("OLLAMA: round ~p failed: ~p~n", [Round, Reason]),
            wrap_up(ChatId, L, <<>>, failed)
    end.

%% Whether the model's closing text is worth sending. Not after a single
%% call whose exact result is already in the chat: the model only retells
%% it (qwen2.5 did so for the weather, ignoring "reply DONE"), and the
%% user gets it twice. After several calls the text ties them together;
%% a reading to interpret has to be put into words.
-spec adds_to(Unrelayed :: list(), Done :: list()) -> boolean().
adds_to([_ | _], _Done) -> true;
adds_to([], Done) -> length(Done) > 1.

end_state(no_tools) -> limit;
end_state(offer_tools) -> done.

%% Readings the model never put into words go out as they are: a
%% wrong-looking answer beats silence.
wrap_up(ChatId, #loop{unrelayed = Unrelayed} = L, Said, End) ->
    Unrelayed =/= [] andalso io:format("OLLAMA: readings not relayed, sending raw~n"),
    Raw = join([show_result(ChatId, C) || {_, #{<<"content">> := C}, _} <- Unrelayed]),
    status(ChatId, L, End),
    {ok, join(lists:reverse(L#loop.shown) ++ [Raw, Said]), undefined, L#loop.steps}.

%% What the model is told after each round. Results it must relay get that
%% tool's instruction (quote figures exactly); results already sent as
%% they are must not be repeated, and DONE says there's nothing to add.
continue_instruction(#loop{unrelayed = Unrelayed}, Mode) ->
    Next = case Mode of
               offer_tools ->
                   <<"The results of the tools you called are above. If the user's "
                     "latest message still needs another tool -- to find something out, "
                     "or to do what they asked, such as writing a file or running a "
                     "command -- call that tool now; never repeat a call you have "
                     "already made. Never say you have done something unless a tool "
                     "result above shows it was done. Otherwise answer the user now, "
                     "using these results.">>;
               no_tools ->
                   <<"The results of the tools you called are above. Answer the user "
                     "now, using these results.">>
           end,
    Relay = case Unrelayed of
                [] -> [message(<<"system">>,
                               <<"The user has already been shown every result above exactly "
                                 "as written. Do not repeat or summarise them. If they already "
                                 "answer the message, reply with only the word DONE.">>)];
                _ -> [instruction(Unrelayed)]
            end,
    [message(<<"system">>, Next) | Relay].

%% The model's final text, or <<>> for nothing to send (empty, or DONE).
-spec answer_text(binary()) -> binary().
answer_text(Text) ->
    T = string:trim(Text),
    case string:lowercase(string:trim(T, both, " .!*`\"'")) of
        <<"done">> -> <<>>;
        _ -> T
    end.

%% Calls not made before (nor twice in this round), in order.
-spec new_calls([map()], [{binary(), map()}]) -> [map()].
new_calls(Calls, Done) ->
    {New, _} = lists:foldl(fun(C, {Acc, Seen}) ->
                                   K = call_key(C),
                                   case lists:member(K, Seen) of
                                       true -> {Acc, Seen};
                                       false -> {[C | Acc], [K | Seen]}
                                   end
                           end, {[], Done}, Calls),
    lists:reverse(New).

call_key(#{<<"function">> := Fn}) -> {maps:get(<<"name">>, Fn, <<"?">>), arguments(Fn)};
call_key(Other) -> {<<"?">>, Other}.

%% "read_sensor (appliances), where_is" -- the values, not the keys, short.
-spec call_summary([map()]) -> binary().
call_summary(Calls) ->
    iolist_to_binary(lists:join(", ", [one_call(call_key(C)) || C <- Calls])).

one_call({Name, Args}) ->
    case [arg_text(V) || V <- maps:values(Args), arg_text(V) =/= <<>>] of
        [] -> Name;
        Vs -> [Name, " (", cut(iolist_to_binary(lists:join(", ", Vs)), 30), ")"]
    end.

arg_text(V) when is_binary(V) -> V;
arg_text(V) when is_number(V); is_atom(V) -> iolist_to_binary(io_lib:format("~p", [V]));
arg_text(_) -> <<>>.

cut(B, Max) ->
    case string:length(B) =< Max of
        true -> B;
        false -> [string:slice(B, 0, Max - 1), <<"\x{2026}"/utf8>>]
    end.

%% The progress message: sent at the first round, edited after.
progress(ChatId, #loop{status = undefined} = L) ->
    case inky_telegram:send_status(ChatId, status_text(running, L#loop.steps, L#loop.round, ?MAX_ROUNDS)) of
        {ok, Id} -> L#loop{status = Id};
        {error, _} -> L
    end;
progress(ChatId, L) ->
    status(ChatId, L, running),
    L.

status(_ChatId, #loop{status = undefined}, _State) -> ok;
status(ChatId, #loop{status = Id, steps = Steps, round = Round}, State) ->
    inky_telegram:edit_text(ChatId, Id, status_text(State, Steps, Round, ?MAX_ROUNDS)).

%% State: running | done | limit | waiting | failed.
-spec status_text(atom(), [binary()], pos_integer(), pos_integer()) -> binary().
status_text(State, Steps, Round, Max) ->
    N = length(Steps),
    Head = case State of
               running -> ["\x{1F527} Working: step ", integer_to_list(Round), " of up to ",
                           integer_to_list(Max)];
               done -> ["\x{2705} Done in ", plural(N, "step")];
               limit -> ["\x{26A0}\x{FE0F} Stopped at the ", integer_to_list(Max), "-step limit"];
               waiting -> ["\x{23F8}\x{FE0F} Waiting for your yes, after ", plural(N, "step")];
               failed -> ["\x{26A0}\x{FE0F} The model failed after ", plural(N, "step")]
           end,
    Lines = [[integer_to_list(I), ". ", S,
              case State =:= running andalso I =:= N of true -> "\x{2026}"; false -> "" end]
             || {I, S} <- lists:zip(lists:seq(1, N), Steps)],
    unicode:characters_to_binary(lists:join("\n", [Head | Lines])).

plural(1, Word) -> ["1 ", Word];
plural(N, Word) -> [integer_to_list(N), " ", Word, "s"].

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
            {ok, FullText, undefined, []};
        {ok, Script} ->
            case inky_controllers:request(execute_tool:name(), execute_tool:script_args(Script)) of
                {confirm, Prompt, Req} ->
                    send(ChatId, Prompt),
                    {ok, FullText, {ChatId, Req}, [<<"execute_file (from the reply)">>]};
                Result ->
                    {ok, join([FullText, show_result(ChatId, Result)]), undefined,
                     [<<"execute_file (from the reply)">>]}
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

%% `quiet' collects a round's text without sending it (see next_round/3).
send(quiet, _Text) -> ok;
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
