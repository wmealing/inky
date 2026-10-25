-module(inky_controller).

%% Behaviour for something that changes the world: runs a command, writes
%% a file, and later switches a light or moves a motor. Tools (inky_tool)
%% only look; a controller acts, so every action goes through
%% inky_controllers, which:
%%
%%   - offers each action to the model as its own function,
%%   - asks the user first when needs_confirm/2 says so, holding the
%%     request until a yes (ollama_worker keeps it as `pending'),
%%   - writes every action carried out to the audit log.
%%
%% Implement this in its own module and it is picked up automatically,
%% the same way tools and sensors are. See execute_tool.erl.

%% Function name offered to the model. With one action that is the name
%% itself (<<"write_file">>); with several, each becomes Name_Action
%% (<<"lights_on">>, <<"lights_off">>).
-callback name() -> binary().

%% What the controller is for, in a sentence. Prefixes each action's own
%% description when there are several.
-callback description() -> binary().

%% The actions it offers. parameters is the JSON schema of the arguments,
%% as in an Ollama tool schema.
-callback actions() -> [action()].

%% As inky_tool:matches/1: whether to offer this controller for a user
%% message (already lowercased). Keep it narrow.
-callback matches(Content :: binary()) -> boolean().

%% Whether this action, with these arguments, must wait for the user's
%% yes. Decide from what it would do: overwriting a file does, writing a
%% new one doesn't.
-callback needs_confirm(Action :: binary(), Args :: map()) -> boolean().

%% Carry the action out. The result is shown to the user as a tool result
%% is (see inky_tool:result()).
-callback act(Action :: binary(), Args :: map()) -> inky_tool:result().

%% A short phrase for the confirmation prompt and the audit log: "run
%% `rm -rf _build`". Defaults to the action name and its arguments.
-callback describe(Action :: binary(), Args :: map()) -> binary().

-optional_callbacks([describe/2]).

-type action() :: #{name := binary(),
                    description := binary(),
                    parameters := map()}.
-export_type([action/0]).
