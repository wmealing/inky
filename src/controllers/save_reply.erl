-module(save_reply).

%% "Save this to learning.md": the bot's last reply, written to a file
%% exactly as it was sent. In inky:routes/0, before the model:
%%
%%   save this to learning.md            save that plan to notes/tagalog.md
%%   can you save this entire plan to learning.md?
%%   write your last answer to plan.txt  put that in ~/inky-work/todo.md
%%   overwrite learning.md with that     replace plan.txt with this
%%
%% Left to the model, a 7B one had to copy a long plan into write_file's
%% `content' argument, which small models cut short or garble; once it
%% wasn't even offered write_file, read the file instead, and said it had
%% saved it (1 Nov 2026). Here the text comes from ollama_worker's history.
%%
%% A file that already exists is only replaced when asked with
%% "overwrite"/"replace". Writes go through the write_file controller, so
%% the roots, the secrets rule and data/controllers.log all apply.

-export([handle/2]).
%% Pure, for tests.
-export([parse/1]).

-define(WHAT, "(?:this|that|it|the above|(?:this|that|the|your)"
              "(?: (?:entire|whole|full|last|previous))?"
              " (?:plan|answer|reply|response|list|text|message|output|above|one))").

-spec handle(binary(), map()) -> {reply, binary()} | pass.
handle(Text, _Ctx) ->
    case parse(Text) of
        {save, Path, Overwrite} -> {reply, save(Path, Overwrite)};
        pass -> pass
    end.

%% {save, Path, Overwrite} | pass.
-spec parse(binary()) -> {save, binary(), boolean()} | pass.
parse(Text) ->
    T = string:trim(Text, both, " \t\n?.!"),
    Opts = [caseless, unicode, {capture, all_but_first, binary}],
    Save = re:run(T, "^(?:(?:can|could|would) you |please )?(?:save|write|put|store|copy) "
                     ?WHAT "(?: (?:as a|into a|to a|in a) file)? (?:to|in|into|as|at)"
                     "(?: a file(?: called| named)?)? (\\S+)(?: please)?$", Opts),
    Over = re:run(T, "^(?:(?:can|could|would) you |please )?(?:overwrite|replace) (\\S+) with "
                     ?WHAT "(?: please)?$", Opts),
    case {Save, Over} of
        {{match, [P]}, _} -> path(P, false);
        {_, {match, [P]}} -> path(P, true);
        _ -> pass
    end.

%% Only something that looks like a file: "learning.md", "notes/plan".
path(P, Overwrite) ->
    case re:run(P, "^[\\w~./-]+$", [unicode]) =/= nomatch
         andalso binary:match(P, [<<".">>, <<"/">>]) =/= nomatch of
        true -> {save, P, Overwrite};
        false -> pass
    end.

save(Path, Overwrite) ->
    case {ollama_worker:last_reply(), inky_files:resolve(Path, write)} of
        {none, _} ->
            <<"I haven't said anything yet to save.">>;
        {{error, busy}, _} ->
            <<"I'm still answering something; ask again in a moment.">>;
        {_, {error, Why}} ->
            iolist_to_binary(Why);
        {{ok, Reply}, {ok, Full}} ->
            case filelib:is_file(Full) andalso not Overwrite of
                true ->
                    iolist_to_binary([Full, " already exists. Say \"overwrite ", Path,
                                      " with that\" to replace it."]);
                false ->
                    Args = #{<<"path">> => unicode:characters_to_binary(Full), <<"content">> => Reply},
                    Result = inky_controllers:perform({write_file_tool, <<"write">>, Args}),
                    iolist_to_binary([Result, " (", integer_to_list(byte_size(Reply)),
                                      " bytes: my last reply)."])
            end
    end.
