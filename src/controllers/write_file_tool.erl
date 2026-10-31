-module(write_file_tool).
-behaviour(inky_controller).

-export([name/0, description/0, actions/0, matches/1, needs_confirm/2, act/2,
         describe/2]).

%% Writes are confined to inky_files' write roots (default ~/inky and
%% ~/inky-work; secrets always refused). Parent directories are created as
%% needed.

name() -> <<"write_file">>.

%% Match on intent (a write-ish verb plus "file", a filename or a path)
%% rather than fixed phrases -- real messages don't stick to one word
%% order, e.g. "can you make file X with content Y", "save this text to a
%% file", "save this plan to learning.md".
matches(Content) ->
    Verbs = [<<"write">>, <<"save">>, <<"create">>, <<"make">>, <<"store">>,
             <<"put">>, <<"new file">>],
    inky_tool:mentions(Content, Verbs) andalso
        (inky_tool:mentions(Content, [<<"file">>, <<"~/">>])
         orelse re:run(Content, "\\b[\\w-]+\\.[a-z0-9]{1,5}\\b", [unicode]) =/= nomatch).


description() -> <<"Writes files on this machine.">>.

actions() ->
    [#{name => <<"write">>,
       description =>
            iolist_to_binary(["Write content to a file on disk. Relative paths are inside ",
                              hd(inky_files:roots(write) ++ ["?"]), ". Allowed directories: ",
                              lists:join(", ", inky_files:roots(write)), "."]),
       parameters => #{
            <<"type">> => <<"object">>,
            <<"properties">> => #{
                <<"path">> => #{<<"type">> => <<"string">>,
                                <<"description">> => <<"Path of the file to write">>},
                <<"content">> => #{<<"type">> => <<"string">>,
                                    <<"description">> => <<"Content to write to the file">>}
            },
            <<"required">> => [<<"path">>, <<"content">>]
        }}].

%% A new file is written straight away; replacing one that exists waits
%% for a yes, since the old contents are gone afterwards.
needs_confirm(<<"write">>, #{<<"path">> := Path}) ->
    case inky_files:resolve(Path, write) of
        {ok, Full} -> filelib:is_file(Full);
        {error, _} -> false
    end.

describe(<<"write">>, #{<<"path">> := Path} = Args) ->
    Verb = case needs_confirm(<<"write">>, Args) of
               true -> <<"overwrite ">>;
               false -> <<"write ">>
           end,
    <<Verb/binary, Path/binary>>.

act(<<"write">>, #{<<"path">> := Path, <<"content">> := Content}) ->
    case inky_files:resolve(Path, write) of
        {ok, FullPath} ->
            ok = filelib:ensure_dir(FullPath),
            case file:write_file(FullPath, unescape_literal_sequences(Content)) of
                ok -> iolist_to_binary(io_lib:format("Wrote ~ts", [FullPath]));
                {error, Reason} ->
                    iolist_to_binary(io_lib:format("Write failed for ~ts: ~p", [FullPath, Reason]))
            end;
        {error, Why} ->
            iolist_to_binary(Why)
    end.

%% The model's JSON decode already turns a properly-escaped "\n" into a
%% real newline byte -- but small models are inconsistent and sometimes
%% double-escape, emitting the literal two characters backslash+n instead
%% of an actual line break (observed on llama3.1:8b in roughly 1 in 5
%% multi-line write requests). Since we can't control the model's
%% escaping, normalize the common literal sequences here.
unescape_literal_sequences(Content) ->
    Step1 = binary:replace(Content, <<"\\r\\n">>, <<"\r\n">>, [global]),
    Step2 = binary:replace(Step1, <<"\\n">>, <<"\n">>, [global]),
    binary:replace(Step2, <<"\\t">>, <<"\t">>, [global]).
