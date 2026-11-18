-module(filepath).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([join/2, split_unix/1, split_windows/1, split/1, base_name/1, extension/1, strip_extension/1, directory_name/1, is_absolute/1, expand/1]).
-moduledoc(~" Work with file paths in Gleam!

 This library expects paths to be valid unicode. If you need to work with
 non-unicode paths you will need to convert them to unicode before using
 this library.").

-spec remove_trailing_slash(binary()) -> binary().
remove_trailing_slash(Path) ->
    case gleam_stdlib:string_ends_with(Path, ~"/") of
        true ->
            gleam@string:drop_end(Path, 1);

        false ->
            Path
    end.

-spec relative(binary()) -> binary().
relative(Path) ->
    case Path of
        <<"/"/utf8, Path@1/binary>> ->
            relative(Path@1);

        _ ->
            Path
    end.

-spec join(binary(), binary()) -> binary().
-doc(~" Join two paths together.

 This function does not expand `..` or `.` segments, use the `expand`
 function to do this.

 ## Examples

 ```gleam
 join(\"/usr/local\", \"bin\")
 // -> \"/usr/local/bin\"
 ```
").
join(Left, Right) ->
    _pipe = case {Left, Right} of
        {_, ~"/"} ->
            Left;

        {~"", _} ->
            relative(Right);

        {~"/", <<"/"/utf8, _/binary>>} ->
            Right;

        {~"/", _} ->
            <<Left/binary, Right/binary>>;

        {_, _} ->
            _pipe@1 = remove_trailing_slash(Left),
            _pipe@2 = gleam@string:append(_pipe@1, ~"/"),
            gleam@string:append(_pipe@2, relative(Right))
    end,
    remove_trailing_slash(_pipe).

-spec split_unix(binary()) -> list(binary()).
-doc(~" Split a path into its segments, using `/` as the path separator.

 Typically you would want to use `split` instead of this function, but if you
 want non-Windows path behaviour on a Windows system then you can use this
 function.

 ## Examples

 ```gleam
 split(\"/usr/local/bin\", \"bin\")
 // -> [\"/\", \"usr\", \"local\", \"bin\"]
 ```
").
split_unix(Path) ->
    _pipe = case gleam@string:split(Path, ~"/") of
        [~""] ->
            [];

        [~"" | Rest] ->
            [~"/" | Rest];

        Rest@1 ->
            Rest@1
    end,
    gleam@list:filter(_pipe, fun(X) ->
        X /= ~""
    end).

-spec pop_windows_drive_specifier(binary()) -> {gleam@option:option(binary()), binary()}.
pop_windows_drive_specifier(Path) ->
    Start = gleam@string:slice(Path, 0, 3),
    Codepoints = gleam@string:to_utf_codepoints(Start),
    case gleam@list:map(Codepoints, fun gleam_stdlib:identity/1) of
        [Drive, Colon, Slash] when (((Slash =:= 47) orelse (Slash =:= 92)) andalso (Colon =:= 58)) andalso (((Drive >= 65) andalso (Drive =< 90)) orelse ((Drive >= 97) andalso (Drive =< 122))) ->
            Drive_letter = gleam@string:slice(Path, 0, 1),
            Drive@1 = <<(string:lowercase(Drive_letter))/binary, ":/"/utf8>>,
            Path@1 = gleam@string:drop_start(Path, 3),
            {{some, Drive@1}, Path@1};

        _ ->
            {none, Path}
    end.

-spec split_windows(binary()) -> list(binary()).
-doc(~" Split a path into its segments, using `/` and `\\` as the path separators. If
 there is a drive letter at the start of the path then it is lowercased.

 Typically you would want to use `split` instead of this function, but if you
 want Windows path behaviour on a non-Windows system then you can use this
 function.

 ## Examples

 ```gleam
 split(\"/usr/local/bin\", \"bin\")
 // -> [\"/\", \"usr\", \"local\", \"bin\"]
 ```
").
split_windows(Path) ->
    {Drive, Path@1} = pop_windows_drive_specifier(Path),
    Segments = begin
        _pipe = gleam@string:split(Path@1, ~"/"),
        gleam@list:flat_map(_pipe, fun(_capture) ->
            gleam@string:split(_capture, ~"\\")
        end)
    end,
    Segments@1 = case Drive of
        {some, Drive@1} ->
            [Drive@1 | Segments];

        none ->
            Segments
    end,
    case Segments@1 of
        [~""] ->
            [];

        [~"" | Rest] ->
            [~"/" | Rest];

        Rest@1 ->
            Rest@1
    end.

-spec split(binary()) -> list(binary()).
-doc(~" Split a path into its segments.

 When running on Windows both `/` and `\\` are treated as path separators, and 
 if the path starts with a drive letter then the drive letter then it is
 lowercased.

 ## Examples

 ```gleam
 split(\"/usr/local/bin\", \"bin\")
 // -> [\"/\", \"usr\", \"local\", \"bin\"]
 ```
").
split(Path) ->
    case filepath_ffi:is_windows() of
        true ->
            split_windows(Path);

        false ->
            split_unix(Path)
    end.

-spec base_name(binary()) -> binary().
-doc(~" Get the base name of a path, that is the name of the file without the
 containing directory.

 ## Examples

 ```gleam
 base_name(\"/usr/local/bin\")
 // -> \"bin\"
 ```
").
base_name(Path) ->
    gleam@bool:guard(Path =:= ~"/", ~"", fun() ->
        _pipe = Path,
        _pipe@1 = split(_pipe),
        _pipe@2 = gleam@list:last(_pipe@1),
        gleam@result:unwrap(_pipe@2, ~"")
    end).

-spec extension(binary()) -> {ok, binary()} | {error, nil}.
-doc(~" Get the file extension of a path.

 ## Examples

 ```gleam
 extension(\"src/main.gleam\")
 // -> Ok(\"gleam\")
 ```

 ```gleam
 extension(\"package.tar.gz\")
 // -> Ok(\"gz\")
 ```
").
extension(Path) ->
    File = base_name(Path),
    case gleam@string:split(File, ~".") of
        [~"", _] ->
            {error, nil};

        [_, Extension] ->
            {ok, Extension};

        [_ | Rest] ->
            gleam@list:last(Rest);

        _ ->
            {error, nil}
    end.

-spec strip_extension(binary()) -> binary().
-doc(~" Remove the extension from a file, if it has any.
 
 ## Examples
 
 ```gleam
 strip_extension(\"src/main.gleam\")
 // -> \"src/main\"
 ```
 
 ```gleam
 strip_extension(\"package.tar.gz\")
 // -> \"package.tar\"
 ```
 
 ```gleam
 strip_extension(\"src/gleam\")
 // -> \"src/gleam\"
 ```
 ").
strip_extension(Path) ->
    case extension(Path) of
        {ok, Extension} ->
            gleam@string:drop_end(Path, string:length(Extension) + 1);

        {error, nil} ->
            Path
    end.

-spec get_directory_name(list(binary()), binary(), binary()) -> binary().
get_directory_name(Path, Acc, Segment) ->
    case Path of
        [~"/" | Rest] ->
            get_directory_name(Rest, <<Acc/binary, Segment/binary>>, ~"/");

        [First | Rest@1] ->
            get_directory_name(Rest@1, Acc, <<Segment/binary, First/binary>>);

        [] ->
            Acc
    end.

-spec directory_name(binary()) -> binary().
-doc(~" Get the directory name of a path, that is the path without the file name.

 ## Examples

 ```gleam
 directory_name(\"/usr/local/bin\")
 // -> \"/usr/local\"
 ```
").
directory_name(Path) ->
    Path@1 = remove_trailing_slash(Path),
    case Path@1 of
        <<"/"/utf8, Rest/binary>> ->
            get_directory_name(gleam@string:to_graphemes(Rest), ~"/", ~"");

        _ ->
            get_directory_name(gleam@string:to_graphemes(Path@1), ~"", ~"")
    end.

-spec is_absolute(binary()) -> boolean().
-doc(~" Check if a path is absolute.

 ## Examples

 ```gleam
 is_absolute(\"/usr/local/bin\")
 // -> True
 ```

 ```gleam
 is_absolute(\"usr/local/bin\")
 // -> False
 ```
").
is_absolute(Path) ->
    gleam_stdlib:string_starts_with(Path, ~"/").

-spec expand_segments(list(binary()), list(binary())) -> {ok, binary()} | {error, nil}.
expand_segments(Path, Base) ->
    case {Base, Path} of
        {[~""], [~".." | _]} ->
            {error, nil};

        {[], [~".." | _]} ->
            {error, nil};

        {[_ | Base@1], [~".." | Path@1]} ->
            expand_segments(Path@1, Base@1);

        {_, [~"." | Path@2]} ->
            expand_segments(Path@2, Base);

        {_, [S | Path@3]} ->
            expand_segments(Path@3, [S | Base]);

        {_, []} ->
            {ok, gleam@string:join(lists:reverse(Base), ~"/")}
    end.

-spec root_slash_to_empty(list(binary())) -> list(binary()).
root_slash_to_empty(Segments) ->
    case Segments of
        [~"/" | Rest] ->
            [~"" | Rest];

        _ ->
            Segments
    end.

-spec expand(binary()) -> {ok, binary()} | {error, nil}.
-doc(~" Expand `..` and `.` segments in a path.

 If the path has a `..` segment that would go up past the root of the path
 then an error is returned. This may be useful to example to ensure that a
 path specified by a user does not go outside of a directory.

 If the path is absolute then the result will always be absolute.

 ## Examples

 ```gleam
 expand(\"/usr/local/../bin\")
 // -> Ok(\"/usr/bin\")
 ```

 ```gleam
 expand(\"/tmp/../..\")
 // -> Error(Nil)
 ```

 ```gleam
 expand(\"src/../..\")
 // -> Error(\"..\")
 ```
").
expand(Path) ->
    Is_absolute = is_absolute(Path),
    Result = begin
        _pipe = Path,
        _pipe@1 = split(_pipe),
        _pipe@2 = root_slash_to_empty(_pipe@1),
        _pipe@3 = expand_segments(_pipe@2, []),
        gleam@result:map(_pipe@3, fun remove_trailing_slash/1)
    end,
    case Is_absolute andalso (Result =:= {ok, ~""}) of
        true ->
            {ok, ~"/"};

        false ->
            Result
    end.

