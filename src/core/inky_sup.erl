-module(inky_sup).

%% The top of the tree. Children start in order and stop in reverse, so
%% each is started after everything it calls: `inky', which takes input
%% from Telegram and hands it to the rest, comes after all it uses. The
%% sensors come last of all: beam_sensor watches inky (and would alert that
%% it's down on every boot otherwise), and track_sensor reads its
%% subsystem.
%%
%% Each subsystem that touches hardware, disks or the network (tracking,
%% sensors) is a supervisor with its own restart budget, so one
%% crash-looping there exhausts its own intensity, never this one -- which
%% would take the bot down with it.
%%
%% The Telegram side is a group of its own, rest_for_one: `inky', then
%% telegram_poller (which long-polls Telegram and hands updates to inky), so
%% inky is there before the first update. If inky dies, the poller is
%% restarted after it and asks Telegram again from what it still has; if
%% only the poller dies, inky is left alone.

-behaviour(supervisor).

-export([start_link/0, init/1]).

start_link() ->
    supervisor:start_link({local, ?MODULE}, ?MODULE, top).

init(top) ->
    Children =
        [worker(message_user),       %% unprompted messages to the owner
         worker(ollama_worker),      %% the conversation with the model
         worker(speech),             %% speaks on the Nest Hub (serves clips over HTTP)
         worker(reminder_server),    %% "remind me to ...": stores and sends them
         worker(memory_store),       %% "remember that ...": what the user asked to keep
         worker(todo_runner),        %% "todo run": works through ~/inky-work/todo.md
         worker(morning),            %% the daily brief: weather, reminders, while you were away
         %% Owns the SmartThings token (OAuth refresh + rotating-token
         %% persistence); idle when not configured, no I/O at init.
         worker(smartthings_auth),
         supervisor(track_sup),
         #{id => telegram, start => {supervisor, start_link, [?MODULE, telegram]},
           restart => permanent, shutdown => infinity, type => supervisor,
           modules => [?MODULE]},
         supervisor(inky_sensor_sup)],
    {ok, {#{strategy => one_for_one, intensity => 5, period => 10}, Children}};
init(telegram) ->
    {ok, {#{strategy => rest_for_one, intensity => 5, period => 60},
          [worker(inky), worker(telegram_poller)]}}.

worker(Mod) ->
    #{id => Mod, start => {Mod, start_link, []}, restart => permanent,
      shutdown => 5000, type => worker, modules => [Mod]}.

supervisor(Mod) ->
    #{id => Mod, start => {Mod, start_link, []}, restart => permanent,
      shutdown => infinity, type => supervisor, modules => [Mod]}.
