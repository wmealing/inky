-module(inky_controllers).

%% The one way a controller (inky_controller) is run. Requests come from a
%% model's tool call (via inky_tools:dispatch/2), from a command the model
%% wrote in its reply, or from the user typing "run date". Each is either
%% carried out now or, when the controller asks for it, returned as a
%% confirmation for ollama_worker to hold until the user says yes.

-export([all/0, schemas/1, lookup/1, request/2, perform/1, describe/1]).
-ifdef(TEST).
-export([function_name/2, audit_line/3]).
-endif.

-type request() :: {module(), Action :: binary(), Args :: map()}.
-export_type([request/0]).

%% Modules of the inky application carrying -behaviour(inky_controller).
all() ->
    {ok, Modules} = application:get_key(inky, modules),
    lists:filter(fun is_controller/1, Modules).

is_controller(Module) ->
    case code:ensure_loaded(Module) of
        {module, Module} ->
            Attrs = Module:module_info(attributes),
            lists:member(inky_controller,
                         lists:flatten(proplists:get_all_values(behaviour, Attrs)));
        _ ->
            false
    end.

%% Ollama function schemas for the controllers matching this (lowercased)
%% message, one per action.
schemas(Content) ->
    [schema(M, A) || M <- all(), M:matches(Content), A <- M:actions()].

schema(Mod, #{name := Action, description := Desc, parameters := Params}) ->
    Description = case Mod:actions() of
                      [_] -> Desc;
                      _ -> <<(Mod:description())/binary, " ", Desc/binary>>
                  end,
    #{<<"type">> => <<"function">>,
      <<"function">> => #{<<"name">> => function_name(Mod, Action),
                          <<"description">> => Description,
                          <<"parameters">> => Params}}.

function_name(Mod, Action) ->
    case Mod:actions() of
        [_] -> Mod:name();
        _ -> <<(Mod:name())/binary, "_", Action/binary>>
    end.

%% {ok, Module, Action} for a function name offered by schemas/1.
lookup(FunctionName) ->
    Found = [{M, A} || M <- all(), #{name := A} <- M:actions(),
                       function_name(M, A) =:= FunctionName],
    case Found of
        [{M, A} | _] -> {ok, M, A};
        [] -> error
    end.

%% Run the named function now, or say it needs a yes first.
-spec request(binary(), map()) ->
          inky_tool:result() | {confirm, binary(), request()} | unknown.
request(FunctionName, Args) ->
    case lookup(FunctionName) of
        {ok, Mod, Action} ->
            Req = {Mod, Action, Args},
            case Mod:needs_confirm(Action, Args) of
                true ->
                    Prompt = <<"I'd like to ", (describe(Req))/binary,
                               ". Reply \"yes\" to go ahead.">>,
                    {confirm, Prompt, Req};
                false ->
                    perform(Req)
            end;
        error ->
            unknown
    end.

%% Carry out a request, already confirmed or not needing it, and log it.
-spec perform(request()) -> inky_tool:result().
perform({Mod, Action, Args} = Req) ->
    %% Described before acting: afterwards "write x" would read "overwrite x".
    Desc = describe(Req),
    io:format("CONTROLLER: ~ts~n", [Desc]),
    Result = try Mod:act(Action, Args)
             catch Class:Reason ->
                     io:format("CONTROLLER: ~p failed: ~p:~p~n", [Mod, Class, Reason]),
                     iolist_to_binary(io_lib:format("Failed: ~p", [Reason]))
             end,
    audit(Desc, Result),
    Result.

describe({Mod, Action, Args}) ->
    case erlang:function_exported(Mod, describe, 2) of
        true -> Mod:describe(Action, Args);
        false -> iolist_to_binary(io_lib:format("~ts ~ts ~0p", [Mod:name(), Action, Args]))
    end.

%% One line per action carried out, in data/controllers.log (the
%% `controller_log' app env overrides the path). A failure to log never
%% stops the action, which has already happened.
audit(Desc, Result) ->
    Path = application:get_env(inky, controller_log, "data/controllers.log"),
    Line = audit_line(calendar:system_time_to_rfc3339(erlang:system_time(second)), Desc, Result),
    case filelib:ensure_dir(Path) of
        ok -> _ = file:write_file(Path, Line, [append]);
        _ -> ok
    end,
    ok.

audit_line(When, Desc, Result) ->
    Text = case Result of
               {_, T} -> T;
               T -> T
           end,
    [First | _] = binary:split(iolist_to_binary(Text), <<"\n">>) ++ [<<>>],
    unicode:characters_to_binary(
      io_lib:format("~ts ~ts -> ~ts~n", [When, Desc, First])).
