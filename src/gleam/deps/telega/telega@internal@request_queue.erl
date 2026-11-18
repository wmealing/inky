-module(telega@internal@request_queue).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([default_per_chat_limits/0, default_config/0, start/1, execute_with_rule/4, execute/2, execute_for_chat/3, shutdown/1, total_length/1, is_overheated/1]).
-export_type([request_queue/0, rule/0, queue_config/0, per_chat_limits/0, queued_request/0, in_flight/0, message/0, rule_state/0, state/0]).
-moduledoc(false).

-opaque request_queue() :: {request_queue, gleam@erlang@process:subject(message())}.

-type rule() :: {rule, binary(), integer(), integer(), integer()}.

-type queue_config() :: {queue_config, list(rule()), gleam@option:option(integer()), gleam@option:option(integer()), gleam@option:option(per_chat_limits())}.

-type per_chat_limits() :: {per_chat_limits, integer(), integer(), integer(), integer()}.

-type queued_request() :: {queued_request, binary(), binary(), fun(() -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()}), gleam@erlang@process:subject({ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()})}.

-type in_flight() :: {in_flight, binary(), gleam@erlang@process:pid_(), gleam@erlang@process:monitor(), gleam@erlang@process:subject({ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()})}.

-type message() :: {execute, queued_request()} | process_queue | tick | {request_completed, binary()} | {request_failed, queued_request(), telega@error:telega_error()} | {worker_down, gleam@erlang@process:down()} | {get_total_length, gleam@erlang@process:subject(integer())} | {is_overheated, gleam@erlang@process:subject(boolean())} | shutdown.

-type rule_state() :: {rule_state, rule(), integer(), integer(), list(queued_request()), boolean(), integer()}.

-type state() :: {state, queue_config(), gleam@dict:dict(binary(), rule_state()), list(integer()), integer(), integer(), gleam@dict:dict(binary(), in_flight()), gleam@erlang@process:subject(message())}.

-spec default_per_chat_limits() -> per_chat_limits().
-doc(false).
default_per_chat_limits() ->
    {per_chat_limits, 1, 1000, 20, 60000}.

-spec default_config() -> queue_config().
-doc(false).
default_config() ->
    {queue_config, [{rule, ~"default", 30, 1000, 5}], {some, 30}, {some, 100}, {some, default_per_chat_limits()}}.

-spec chat_rule(per_chat_limits(), integer(), integer()) -> rule().
-doc(false).
chat_rule(Limits, Chat_id, Priority) ->
    {Rate, Limit} = case Chat_id < 0 of
        true ->
            {erlang:element(4, Limits), erlang:element(5, Limits)};

        false ->
            {erlang:element(2, Limits), erlang:element(3, Limits)}
    end,
    {rule, <<"chat:"/utf8, (erlang:integer_to_binary(Chat_id))/binary>>, Rate, Limit, Priority}.

-spec default_priority(queue_config()) -> integer().
-doc(false).
default_priority(Config) ->
    case gleam@list:find(erlang:element(2, Config), fun(Rule) ->
        erlang:element(2, Rule) =:= ~"default"
    end) of
        {ok, Rule} ->
            erlang:element(5, Rule);

        {error, nil} ->
            5
    end.

-spec queue_unavailable() -> telega@error:telega_error().
-doc(false).
queue_unavailable() ->
    {fetch_error, ~"Request queue is not available"}.

-spec release_slot(state(), binary()) -> state().
-doc(false).
release_slot(State, Id) ->
    case gleam_stdlib:map_get(erlang:element(7, State), Id) of
        {ok, In_flight} ->
            gleam@erlang@process:demonitor_process(erlang:element(4, In_flight)),
            {state, erlang:element(2, State), erlang:element(3, State), erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), gleam@dict:delete(erlang:element(7, State), Id), erlang:element(8, State)};

        {error, nil} ->
            State
    end.

-spec prune_chat_rules(state(), integer()) -> state().
-doc(false).
prune_chat_rules(State, Now) ->
    Rule_states = gleam@dict:filter(erlang:element(3, State), fun(_, Rule_state) ->
        (not erlang:element(6, Rule_state) orelse (erlang:element(5, Rule_state) /= [])) orelse ((Now - erlang:element(7, Rule_state)) < 60000)
    end),
    {state, erlang:element(2, State), Rule_states, erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), erlang:element(7, State), erlang:element(8, State)}.

-spec emit_queue_depth(rule(), integer()) -> nil.
-doc(false).
emit_queue_depth(Rule, Depth) ->
    telega@telemetry:execute([~"telega", ~"request_queue", ~"depth"], [{~"depth", Depth}], [{~"rule_id", {string_value, erlang:element(2, Rule)}}, {~"priority", {int_value, erlang:element(5, Rule)}}]).

-spec execute_request(queued_request(), gleam@erlang@process:subject(message())) -> gleam@erlang@process:pid_().
-doc(false).
execute_request(Request, Self) ->
    proc_lib:spawn(fun() ->
        case (erlang:element(4, Request))() of
            {ok, Value} ->
                gleam@erlang@process:send(erlang:element(5, Request), {ok, Value}),
                gleam@erlang@process:send(Self, {request_completed, erlang:element(2, Request)});

            {error, Error} ->
                gleam@erlang@process:send(Self, {request_failed, Request, Error})
        end
    end).

-spec budget_for(integer(), integer(), rule(), integer()) -> integer().
-doc(false).
budget_for(Limit, Reserve, Rule, Top_priority) ->
    case erlang:element(5, Rule) =< Top_priority of
        true ->
            Limit;

        false ->
            gleam@int:max(1, Limit - Reserve)
    end.

-spec can_process(state(), rule_state(), integer()) -> boolean().
-doc(false).
can_process(State, Rule_state, _) ->
    Rule_ok = erlang:element(3, Rule_state) < erlang:element(3, erlang:element(2, Rule_state)),
    Overall_ok = case erlang:element(3, erlang:element(2, State)) of
        {some, Limit} ->
            erlang:length(erlang:element(4, State)) < budget_for(Limit, erlang:element(6, State), erlang:element(2, Rule_state), erlang:element(5, State));

        none ->
            true
    end,
    Concurrent_ok = case erlang:element(4, erlang:element(2, State)) of
        {some, Limit@1} ->
            maps:size(erlang:element(7, State)) < Limit@1;

        none ->
            true
    end,
    (Rule_ok andalso Overall_ok) andalso Concurrent_ok.

-spec process_rule_queue(state(), binary(), integer()) -> state().
-doc(false).
process_rule_queue(State, Rule_id, Now) ->
    case gleam_stdlib:map_get(erlang:element(3, State), Rule_id) of
        {error, nil} ->
            State;

        {ok, Rule_state} ->
            case erlang:element(5, Rule_state) of
                [] ->
                    State;

                [Request | Rest] ->
                    case can_process(State, Rule_state, Now) of
                        false ->
                            State;

                        true ->
                            Worker = execute_request(Request, erlang:element(8, State)),
                            emit_queue_depth(erlang:element(2, Rule_state), erlang:length(Rest)),
                            New_rule_state = {rule_state, erlang:element(2, Rule_state), erlang:element(3, Rule_state) + 1, erlang:element(4, Rule_state), Rest, erlang:element(6, Rule_state), Now},
                            In_flight = gleam@dict:insert(erlang:element(7, State), erlang:element(2, Request), {in_flight, Rule_id, Worker, gleam@erlang@process:monitor(Worker), erlang:element(5, Request)}),
                            _pipe = {state, erlang:element(2, State), gleam@dict:insert(erlang:element(3, State), Rule_id, New_rule_state), [Now | erlang:element(4, State)], erlang:element(5, State), erlang:element(6, State), In_flight, erlang:element(8, State)},
                            process_rule_queue(_pipe, Rule_id, Now)
                    end
            end
    end.

-spec reset_windows(state(), integer()) -> state().
-doc(false).
reset_windows(State, Now) ->
    State@1 = {state, erlang:element(2, State), erlang:element(3, State), gleam@list:filter(erlang:element(4, State), fun(At) ->
        (Now - At) < 1000
    end), erlang:element(5, State), erlang:element(6, State), erlang:element(7, State), erlang:element(8, State)},
    New_rule_states = gleam@dict:map_values(erlang:element(3, State@1), fun(_, Rule_state) ->
        case (Now - erlang:element(4, Rule_state)) > erlang:element(4, erlang:element(2, Rule_state)) of
            true ->
                {rule_state, erlang:element(2, Rule_state), 0, Now, erlang:element(5, Rule_state), erlang:element(6, Rule_state), erlang:element(7, Rule_state)};

            false ->
                Rule_state
        end
    end),
    {state, erlang:element(2, State@1), New_rule_states, erlang:element(4, State@1), erlang:element(5, State@1), erlang:element(6, State@1), erlang:element(7, State@1), erlang:element(8, State@1)}.

-spec process_all_queues(state()) -> state().
-doc(false).
process_all_queues(State) ->
    Now = telega@internal@utils:current_time_ms(),
    State@1 = reset_windows(State, Now),
    Sorted_rules = begin
        _pipe = maps:to_list(erlang:element(3, State@1)),
        gleam@list:sort(_pipe, fun(A, B) ->
            {_, Rule_state_a} = A,
            {_, Rule_state_b} = B,
            gleam@int:compare(erlang:element(5, erlang:element(2, Rule_state_a)), erlang:element(5, erlang:element(2, Rule_state_b)))
        end)
    end,
    gleam@list:fold(Sorted_rules, State@1, fun(State@2, Rule_entry) ->
        {Rule_id, _} = Rule_entry,
        process_rule_queue(State@2, Rule_id, Now)
    end).

-spec chat_id_of_rule(binary()) -> {ok, integer()} | {error, nil}.
-doc(false).
chat_id_of_rule(Rule_id) ->
    case gleam@string:split_once(Rule_id, ~"chat:") of
        {ok, {~"", Chat_id}} ->
            gleam_stdlib:parse_int(Chat_id);

        _ ->
            {error, nil}
    end.

-spec resolve_rule(state(), binary()) -> {ok, {state(), binary()}} | {error, nil}.
-doc(false).
resolve_rule(State, Rule_id) ->
    case gleam@dict:has_key(erlang:element(3, State), Rule_id) of
        true ->
            {ok, {State, Rule_id}};

        false ->
            case {chat_id_of_rule(Rule_id), erlang:element(5, erlang:element(2, State))} of
                {{ok, Chat_id}, {some, Limits}} ->
                    Rule = chat_rule(Limits, Chat_id, default_priority(erlang:element(2, State))),
                    Now = telega@internal@utils:current_time_ms(),
                    Rule_states = gleam@dict:insert(erlang:element(3, State), Rule_id, {rule_state, Rule, 0, Now, [], true, Now}),
                    {ok, {{state, erlang:element(2, State), Rule_states, erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), erlang:element(7, State), erlang:element(8, State)}, Rule_id}};

                {_, _} ->
                    case gleam@dict:has_key(erlang:element(3, State), ~"default") of
                        true ->
                            {ok, {State, ~"default"}};

                        false ->
                            {error, nil}
                    end
            end
    end.

-spec add_to_queue(state(), queued_request()) -> state().
-doc(false).
add_to_queue(State, Request) ->
    Reject = fun() ->
        gleam@erlang@process:send(erlang:element(5, Request), {error, {fetch_error, ~"Invalid rule ID"}}),
        State
    end,
    case resolve_rule(State, erlang:element(3, Request)) of
        {error, nil} ->
            Reject();

        {ok, {State@1, Rule_id}} ->
            case gleam_stdlib:map_get(erlang:element(3, State@1), Rule_id) of
                {error, nil} ->
                    Reject();

                {ok, Rule_state} ->
                    Request@1 = {queued_request, erlang:element(2, Request), Rule_id, erlang:element(4, Request), erlang:element(5, Request)},
                    New_queue = lists:append(erlang:element(5, Rule_state), [Request@1]),
                    New_rule_state = {rule_state, erlang:element(2, Rule_state), erlang:element(3, Rule_state), erlang:element(4, Rule_state), New_queue, erlang:element(6, Rule_state), telega@internal@utils:current_time_ms()},
                    emit_queue_depth(erlang:element(2, Rule_state), erlang:length(New_queue)),
                    {state, erlang:element(2, State@1), gleam@dict:insert(erlang:element(3, State@1), Rule_id, New_rule_state), erlang:element(4, State@1), erlang:element(5, State@1), erlang:element(6, State@1), erlang:element(7, State@1), erlang:element(8, State@1)}
            end
    end.

-spec handle_message(state(), message()) -> gleam@otp@actor:next(state(), message()).
-doc(false).
handle_message(State, Message) ->
    case Message of
        {execute, Request} ->
            New_state = add_to_queue(State, Request),
            gleam@erlang@process:send(erlang:element(8, New_state), process_queue),
            gleam@otp@actor:continue(New_state);

        process_queue ->
            gleam@otp@actor:continue(process_all_queues(State));

        tick ->
            New_state@1 = begin
                _pipe = process_all_queues(State),
                prune_chat_rules(_pipe, telega@internal@utils:current_time_ms())
            end,
            gleam@erlang@process:send_after(erlang:element(8, State), 100, tick),
            gleam@otp@actor:continue(New_state@1);

        {request_completed, Id} ->
            New_state@2 = release_slot(State, Id),
            gleam@erlang@process:send(erlang:element(8, New_state@2), process_queue),
            gleam@otp@actor:continue(New_state@2);

        {request_failed, Request@1, Error} ->
            New_state@3 = release_slot(State, erlang:element(2, Request@1)),
            gleam@erlang@process:send(erlang:element(5, Request@1), {error, Error}),
            gleam@erlang@process:send(erlang:element(8, New_state@3), process_queue),
            gleam@otp@actor:continue(New_state@3);

        {worker_down, {process_down, _, Pid, _}} ->
            Orphans = gleam@dict:filter(erlang:element(7, State), fun(_, In_flight) ->
                erlang:element(3, In_flight) =:= Pid
            end),
            gleam@dict:each(Orphans, fun(_, In_flight) ->
                gleam@erlang@process:send(erlang:element(5, In_flight), {error, {fetch_error, ~"Request worker exited unexpectedly"}})
            end),
            New_state@4 = {state, erlang:element(2, State), erlang:element(3, State), erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), gleam@dict:drop(erlang:element(7, State), maps:keys(Orphans)), erlang:element(8, State)},
            gleam@erlang@process:send(erlang:element(8, New_state@4), process_queue),
            gleam@otp@actor:continue(New_state@4);

        {worker_down, {port_down, _, _, _}} ->
            gleam@otp@actor:continue(State);

        {get_total_length, Reply_to} ->
            Total = gleam@dict:fold(erlang:element(3, State), 0, fun(Acc, _, Rule_state) ->
                Acc + erlang:length(erlang:element(5, Rule_state))
            end),
            gleam@erlang@process:send(Reply_to, Total),
            gleam@otp@actor:continue(State);

        {is_overheated, Reply_to@1} ->
            Overheated = begin
                _pipe@1 = maps:to_list(erlang:element(3, State)),
                gleam@list:any(_pipe@1, fun(Pair) ->
                    {_, Rule_state} = Pair,
                    erlang:element(3, Rule_state) >= erlang:element(3, erlang:element(2, Rule_state))
                end)
            end,
            gleam@erlang@process:send(Reply_to@1, Overheated),
            gleam@otp@actor:continue(State);

        shutdown ->
            gleam@otp@actor:stop()
    end.

-spec reserve_of(queue_config(), integer()) -> integer().
-doc(false).
reserve_of(Config, Top_priority) ->
    Has_lower_lane = gleam@list:any(erlang:element(2, Config), fun(Rule) ->
        erlang:element(5, Rule) > Top_priority
    end),
    case {erlang:element(3, Config), Has_lower_lane} of
        {{some, Rate}, true} ->
            gleam@int:max(1, case 5 of
                0 ->
                    0;

                _value ->
                    Rate div _value
            end);

        {_, _} ->
            0
    end.

-spec top_priority_of(queue_config()) -> integer().
-doc(false).
top_priority_of(Config) ->
    case erlang:element(2, Config) of
        [] ->
            0;

        [First | Rest] ->
            gleam@list:fold(Rest, erlang:element(5, First), fun(Best, Rule) ->
                gleam@int:min(Best, erlang:element(5, Rule))
            end)
    end.

-spec start(queue_config()) -> {ok, request_queue()} | {error, gleam@otp@actor:start_error()}.
-doc(false).
start(Config) ->
    gleam@result:'try'(begin
        _pipe = gleam@otp@actor:new_with_initialiser(1000, fun(Self) ->
            Rule_states = gleam@list:fold(erlang:element(2, Config), maps:new(), fun(Acc, Rule) ->
                gleam@dict:insert(Acc, erlang:element(2, Rule), {rule_state, Rule, 0, 0, [], false, 0})
            end),
            Top_priority = top_priority_of(Config),
            Initial_state = {state, Config, Rule_states, [], Top_priority, reserve_of(Config, Top_priority), maps:new(), Self},
            gleam@erlang@process:send_after(Self, 100, tick),
            Selector = begin
                _pipe@1 = gleam_erlang_ffi:new_selector(),
                _pipe@2 = gleam@erlang@process:select(_pipe@1, Self),
                gleam@erlang@process:select_monitors(_pipe@2, fun(_value) ->
                    {worker_down, _value}
                end)
            end,
            _pipe@3 = gleam@otp@actor:initialised(Initial_state),
            _pipe@4 = gleam@otp@actor:selecting(_pipe@3, Selector),
            _pipe@5 = gleam@otp@actor:returning(_pipe@4, Self),
            {ok, _pipe@5}
        end),
        _pipe@1 = gleam@otp@actor:on_message(_pipe, fun handle_message/2),
        _pipe@2 = gleam@otp@actor:start(_pipe@1),
        gleam@result:map_error(_pipe@2, fun(_) ->
            init_timeout
        end)
    end, fun(Started) ->
        {ok, {request_queue, erlang:element(3, Started)}}
    end).

-spec execute_with_rule(request_queue(), binary(), binary(), fun(() -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()})) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()}.
-doc(false).
execute_with_rule(Queue, Request_id, Rule_id, Execute) ->
    case gleam@erlang@process:subject_owner(erlang:element(2, Queue)) of
        {error, nil} ->
            {error, queue_unavailable()};

        {ok, Queue_pid} ->
            Reply_subject = gleam@erlang@process:new_subject(),
            Monitor = gleam@erlang@process:monitor(Queue_pid),
            Selector = begin
                _pipe = gleam_erlang_ffi:new_selector(),
                _pipe@1 = gleam@erlang@process:select(_pipe, Reply_subject),
                gleam@erlang@process:select_specific_monitor(_pipe@1, Monitor, fun(_) ->
                    {error, queue_unavailable()}
                end)
            end,
            gleam@erlang@process:send(erlang:element(2, Queue), {execute, {queued_request, Request_id, Rule_id, Execute, Reply_subject}}),
            Result = gleam_erlang_ffi:select(Selector),
            gleam@erlang@process:demonitor_process(Monitor),
            Result
    end.

-spec execute(request_queue(), fun(() -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()})) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()}.
-doc(false).
execute(Queue, Execute) ->
    execute_with_rule(Queue, telega@internal@utils:random_string(32), ~"default", Execute).

-spec execute_for_chat(request_queue(), gleam@option:option(integer()), fun(() -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()})) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()}.
-doc(false).
execute_for_chat(Queue, Chat_id, Run) ->
    case Chat_id of
        none ->
            execute(Queue, Run);

        {some, Chat_id@1} ->
            execute_with_rule(Queue, telega@internal@utils:random_string(32), <<"chat:"/utf8, (erlang:integer_to_binary(Chat_id@1))/binary>>, Run)
    end.

-spec shutdown(request_queue()) -> nil.
-doc(false).
shutdown(Queue) ->
    gleam@erlang@process:send(erlang:element(2, Queue), shutdown).

-spec total_length(request_queue()) -> integer().
-doc(false).
total_length(Queue) ->
    Reply_subject = gleam@erlang@process:new_subject(),
    gleam@erlang@process:send(erlang:element(2, Queue), {get_total_length, Reply_subject}),
    case gleam@erlang@process:'receive'(Reply_subject, 1000) of
        {ok, Length} ->
            Length;

        {error, _} ->
            0
    end.

-spec is_overheated(request_queue()) -> boolean().
-doc(false).
is_overheated(Queue) ->
    Reply_subject = gleam@erlang@process:new_subject(),
    gleam@erlang@process:send(erlang:element(2, Queue), {is_overheated, Reply_subject}),
    case gleam@erlang@process:'receive'(Reply_subject, 1000) of
        {ok, Overheated} ->
            Overheated;

        {error, _} ->
            false
    end.

