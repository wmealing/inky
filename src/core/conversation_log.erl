-module(conversation_log).

%% Every query and the final answer sent for it, one Markdown file each, for
%% reviewing and improving how the bot answers:
%%
%%   ~/conversations/2026-11-01/01-43-46.512.md
%%
%%   # 2026-11-01 01:43:46 wmealing
%%
%%   - answered by: model (qwen2.5:7b)
%%   - took: 23.4s
%%   - steps: 1. read_file (/home/bot/inky/learning.md)
%%
%%   ## Question
%%   ...
%%   ## Answer
%%   ...
%%
%% Written by inky for the fixed handlers in inky:routes/0 and by
%% ollama_worker for the model, once the answer is complete. Messages the
%% bot starts itself (reminders, sensor alerts, "X has left", start/stop
%% notices) are logged too, by reminder_server and message_user, with no
%% question: "started by" says what sent it, and the text is under
%% "## Message". The answer is
%% what was sent to Telegram for that message (exact tool output, the
%% model's text), not the status message. The folder is the `conversations'
%% app env `dir', default ~/conversations (on the NUC /home/bot/conversations):
%% the bot user's home, outside both the release and the rsync'd source, so
%% no deploy touches it. "~" is expanded; a relative dir is taken from the
%% run directory.
%%
%% Logging never fails the caller: a write error is printed and dropped.

-export([record/1, record/2, dir/0]).
%% Pure, for tests.
-export([render/1, file_name/2]).

-define(DEFAULT_DIR, "~/conversations").

-type entry() :: #{question => binary(),         %% absent: the bot started it
                   answer := binary(),
                   by := binary(),               %% "model (qwen2.5:7b)", "reminder", ...
                   user => binary(),
                   chat => integer(),
                   asked_at => integer(),        %% erlang:system_time(millisecond)
                   took_ms => non_neg_integer(),
                   steps => [binary()],          %% one per tool round
                   parts => [binary()],          %% inky_split's parts, if it split
                   error => binary()}.
-export_type([entry/0]).

-spec record(entry()) -> ok.
record(Entry) ->
    record(Entry, dir()).

%% Into Dir rather than the configured one (tests, and message_user's).
-spec record(entry(), file:filename()) -> ok.
record(Entry0, Dir) ->
    Entry = maps:merge(#{asked_at => erlang:system_time(millisecond)}, Entry0),
    try write(Entry, Dir)
    catch C:R -> io:format("CONVERSATION_LOG: not saved: ~p:~p~n", [C, R])
    end,
    ok.

%% The configured folder, "~" expanded.
-spec dir() -> string().
dir() ->
    inky_files:expand(unicode:characters_to_list(inky_env:get([conversations, dir], ?DEFAULT_DIR))).

write(#{asked_at := At} = Entry, Dir) ->
    Name = file_name(Dir, At),
    ok = filelib:ensure_dir(Name),
    Text = render(Entry),
    case file:write_file(Name, Text, [exclusive]) of
        ok -> ok;
        %% Two answers in the same millisecond.
        {error, eexist} -> ok = file:write_file(filename:rootname(Name) ++ "-2.md", Text, [exclusive])
    end.

%% conversations/2026-11-01/01-43-46.512.md, in local time.
-spec file_name(file:filename(), integer()) -> string().
file_name(Dir, AtMs) ->
    {{Y, Mo, D}, {H, Mi, S}} = calendar:system_time_to_local_time(AtMs div 1000, second),
    filename:join([Dir, io_lib:format("~4..0b-~2..0b-~2..0b", [Y, Mo, D]),
                   lists:flatten(io_lib:format("~2..0b-~2..0b-~2..0b.~3..0b.md",
                                               [H, Mi, S, AtMs rem 1000]))]).

-spec render(entry()) -> binary().
render(#{answer := A, by := By, asked_at := At} = E) ->
    {{Y, Mo, D}, {H, Mi, S}} = calendar:system_time_to_local_time(At div 1000, second),
    Q = maps:get(question, E, undefined),
    Facts = [case Q of
                 undefined -> ["- started by: inky (", By, ")"];
                 _ -> ["- answered by: ", By]
             end]
            ++ [["- took: ", took(Ms)] || Ms <- [maps:get(took_ms, E, undefined)], is_integer(Ms)]
            ++ [["- steps: ", lists:join("; ", numbered(Steps))]
                || Steps <- [maps:get(steps, E, [])], Steps =/= []]
            ++ [["- split into: ", lists:join(" | ", Parts)]
                || Parts <- [maps:get(parts, E, [])], length(Parts) > 1]
            ++ [["- error: ", Err] || Err <- [maps:get(error, E, undefined)], is_binary(Err)]
            ++ [["- chat: ", integer_to_list(C)] || C <- [maps:get(chat, E, undefined)], is_integer(C)],
    unicode:characters_to_binary(
      [io_lib:format("# ~4..0b-~2..0b-~2..0b ~2..0b:~2..0b:~2..0b", [Y, Mo, D, H, Mi, S]),
       case maps:get(user, E, undefined) of
           U when is_binary(U), U =/= <<>> -> [" ", U];
           _ -> []
       end, "\n\n",
       lists:join("\n", Facts), "\n\n",
       case Q of
           undefined -> ["## Message\n\n", A, "\n"];
           _ -> ["## Question\n\n", Q, "\n\n",
                 "## Answer\n\n", case A of <<>> -> "(nothing was sent)"; _ -> A end, "\n"]
       end]).

numbered(Steps) ->
    [[integer_to_list(I), ". ", S] || {I, S} <- lists:zip(lists:seq(1, length(Steps)), Steps)].

took(Ms) when Ms < 1000 -> [integer_to_list(Ms), "ms"];
took(Ms) -> io_lib:format("~.1fs", [Ms / 1000]).
