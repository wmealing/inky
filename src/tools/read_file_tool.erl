-module(read_file_tool).
-behaviour(inky_tool).

%% Reads files, lists directories, and expands globs ("src/track*"), within
%% the read roots of inky_files (default ~/inky and ~/inky-work; secrets are
%% always refused).
%%
%% Two uses, chosen by the model with `show':
%%   show = true   "show me rebar.config" -- sent to the chat as-is, in
%%                 monospace, never paraphrased.
%%   otherwise     "look at src/track* and tell me if it needs a refactor"
%%                 -- handed back to the model to answer from.

-include_lib("kernel/include/file.hrl").

-export([name/0, schema/0, matches/1, interpret/0, interpret_instruction/0, dispatch/1]).

%% Bytes of file content per call. A 7B model with Ollama's default context
%% can't usefully take much more than this anyway.
-define(MAX_BYTES, 12000).
-define(MAX_LIST, 200).

name() -> <<"read_file">>.

%% A read-ish verb plus something file-like, or just a path ("src/x.erl").
matches(Content) ->
    Verbs = [<<"read">>, <<"open">>, <<"show">>, <<"cat ">>, <<"view">>, <<"print">>,
             <<"display">>, <<"what's in">>, <<"whats in">>, <<"look at">>, <<"review">>,
             <<"check">>, <<"list">>, <<"ls ">>, <<"refactor">>, <<"explain">>],
    Nouns = [<<"file">>, <<"contents">>, <<"code">>, <<"source">>, <<"directory">>,
             <<"folder">>, <<"src">>, <<".erl">>, <<".md">>, <<".config">>, <<"module">>],
    (has_any(Content, Verbs) andalso has_any(Content, Nouns)) orelse looks_like_path(Content).

has_any(Content, Words) ->
    lists:any(fun(W) -> binary:match(Content, W) =/= nomatch end, Words).

%% A token with a slash and a letter on each side, or a known extension:
%% "src/track_tool.erl", "~/inky-work/notes". Not "1/2 cup".
looks_like_path(Content) ->
    re:run(Content, "[a-z_~.-]/[a-z_*.-]|\\b[\\w-]+\\.(erl|hrl|md|config|src|txt|sh|json)\\b",
           [caseless]) =/= nomatch.

interpret() -> true.

interpret_instruction() ->
    <<"The tool output above is the content of files read from disk just now. Use it "
      "to answer the user's request directly. When you refer to code, quote it exactly "
      "as it appears; never invent functions or lines that aren't there. If the output "
      "says files were left out or cut short, say that your answer only covers what "
      "you were shown.">>.

schema() ->
    #{<<"type">> => <<"function">>,
      <<"function">> => #{
        <<"name">> => name(),
        <<"description">> =>
            iolist_to_binary(
              ["Read a file, list a directory, or read every file matching a glob like "
               "src/track*. Relative paths are inside ", hd(inky_files:roots(read) ++ ["?"]),
               ". Allowed directories: ", lists:join(", ", inky_files:roots(read)), "."]),
        <<"parameters">> => #{
            <<"type">> => <<"object">>,
            <<"properties">> => #{
                <<"path">> => #{<<"type">> => <<"string">>,
                                <<"description">> => <<"File, directory or glob">>},
                <<"show">> => #{<<"type">> => <<"boolean">>,
                                <<"description">> =>
                                    <<"true to show the user the file exactly as it is. "
                                      "false (default) when you need to read it to answer "
                                      "a question about it.">>}
            },
            <<"required">> => [<<"path">>]
        }
      }}.

dispatch(#{<<"path">> := Path} = Args) ->
    Text = iolist_to_binary(read(Path)),
    case maps:get(<<"show">>, Args, false) of
        true -> {preformatted, Text};
        _ -> Text
    end.

read(Path) ->
    case has_glob(Path) of
        true -> glob(Path);
        false ->
            case inky_files:resolve(Path, read) of
                {error, Why} -> Why;
                {ok, Full} ->
                    case filelib:is_dir(Full) of
                        true -> listing(Full);
                        false -> files([Full])
                    end
            end
    end.

has_glob(Path) -> binary:match(Path, [<<"*">>, <<"?">>, <<"[">>]) =/= nomatch.

%% The directory part is checked like any path; each match is checked too,
%% since a glob can reach a symlink or a secret.
glob(Path) ->
    Dir = filename:dirname(Path),
    case inky_files:resolve(Dir, read) of
        {error, Why} -> Why;
        {ok, FullDir} ->
            Matches = [M || F <- filelib:wildcard(binary_to_list(filename:basename(Path)), FullDir),
                            {ok, M} <- [inky_files:resolve(filename:join(FullDir, F), read)],
                            filelib:is_regular(M)],
            case Matches of
                [] -> ["Nothing matches ", Path, "."];
                _ -> files(Matches)
            end
    end.

listing(Dir) ->
    {ok, Names} = file:list_dir(Dir),
    Sorted = lists:sort(Names),
    Rows = [case filelib:is_dir(filename:join(Dir, N)) of
                true -> [N, "/"];
                false -> [N, "  (", size_text(filename:join(Dir, N)), ")"]
            end || N <- lists:sublist(Sorted, ?MAX_LIST)],
    [inky_files:relative(Dir, read), "/ -- ", integer_to_list(length(Names)), " entries:\n",
     lists:join("\n", Rows),
     case length(Names) > ?MAX_LIST of
         true -> ["\n... (", integer_to_list(length(Names) - ?MAX_LIST), " more)"];
         false -> ""
     end].

size_text(F) ->
    case file:read_file_info(F) of
        {ok, #file_info{size = S}} -> inky_fmt:bytes(S);
        _ -> "?"
    end.

%% One file: just its content. Several: each under a header. Stops at
%% ?MAX_BYTES and says what was left out, so the model can't claim to have
%% read it all.
files([One]) ->
    content(One, ?MAX_BYTES);
files(Many) ->
    {Parts, _Left} = lists:foldl(
                      fun(F, {Acc, Budget}) when Budget > 200 ->
                              C = iolist_to_binary(content(F, Budget)),
                              {[["==> ", inky_files:relative(F, read), " <==\n", C, "\n"] | Acc],
                               Budget - byte_size(C)};
                         (F, {Acc, Budget}) ->
                              {[{skipped, F} | Acc], Budget}
                      end, {[], ?MAX_BYTES}, Many),
    Read = [P || P <- lists:reverse(Parts), not is_tuple(P)],
    Skipped = [inky_files:relative(F, read) || {skipped, F} <- lists:reverse(Parts)],
    [Read,
     case Skipped of
         [] -> "";
         _ -> ["\n(Left out, over the size limit: ", lists:join(", ", Skipped), ")"]
     end].

content(File, Max) ->
    case file:read_file(File) of
        {ok, Bin} ->
            case binary:match(Bin, <<0>>) =:= nomatch andalso unicode:characters_to_binary(Bin) =:= Bin of
                false -> ["(binary file, ", inky_fmt:bytes(byte_size(Bin)), ")"];
                true when byte_size(Bin) > Max ->
                    [binary:part(Bin, 0, Max), "\n... (cut short at ", inky_fmt:bytes(Max), " of ",
                     inky_fmt:bytes(byte_size(Bin)), ")"];
                true -> Bin
            end;
        {error, Reason} ->
            io_lib:format("Could not read ~ts: ~p", [inky_files:relative(File, read), Reason])
    end.
