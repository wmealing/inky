-module(gleam@regexp).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([compile/2, from_string/1, check/2, split/2, scan/2, replace/3, match_map/3]).
-export_type([regexp/0, match/0, compile_error/0, options/0]).
-moduledoc(~" This package uses the regular expression engine of the underlying platform.
 Regular expressions in Erlang and JavaScript largely share the same syntax, but
 there are some differences and have different performance characteristics. Be
 sure to thoroughly test your code on all platforms that you support when using
 this library.").

-type regexp() :: any().

-type match() :: {match, binary(), list(gleam@option:option(binary()))}.

-type compile_error() :: {compile_error, binary(), integer()}.

-type options() :: {options, boolean(), boolean()}.

-spec compile(binary(), options()) -> {ok, regexp()} | {error, compile_error()}.
-doc(~" Creates a `Regexp` with some additional options.

 ## Examples

 ```gleam
 let options = Options(case_insensitive: False, multi_line: True)
 let assert Ok(re) = compile(\"^[0-9]\", with: options)
 check(re, \"abc\\n123\")
 // -> True
 ```

 ```gleam
 let options = Options(case_insensitive: True, multi_line: False)
 let assert Ok(re) = compile(\"[A-Z]\", with: options)
 check(re, \"abc123\")
 // -> True
 ```
").
compile(Pattern, Options) ->
    gleam_regexp_ffi:compile(Pattern, Options).

-spec from_string(binary()) -> {ok, regexp()} | {error, compile_error()}.
-doc(~" Creates a new `Regexp`.

 ## Examples

 ```gleam
 let assert Ok(re) = from_string(\"[0-9]\")
 check(re, \"abc123\")
 // -> True
 ```

 ```gleam
 check(re, \"abcxyz\")
 // -> False
 ```

 ```gleam
 from_string(\"[0-9\")
 // -> Error(CompileError(
 //   error: \"missing terminating ] for character class\",
 //   byte_index: 4
 // ))
 ```
").
from_string(Pattern) ->
    compile(Pattern, {options, false, false}).

-spec check(regexp(), binary()) -> boolean().
-doc(~" Returns a boolean indicating whether there was a match or not.

 ## Examples

 ```gleam
 let assert Ok(re) = from_string(\"^f.o.?\")
 check(with: re, content: \"foo\")
 // -> True
 ```

 ```gleam
 check(with: re, content: \"boo\")
 // -> False
 ```
").
check(Regexp, String) ->
    gleam_regexp_ffi:check(Regexp, String).

-spec split(regexp(), binary()) -> list(binary()).
-doc(~" Splits a string.

 ## Examples

 ```gleam
 let assert Ok(re) = from_string(\" *, *\")
 split(with: re, content: \"foo,32, 4, 9  ,0\")
 // -> [\"foo\", \"32\", \"4\", \"9\", \"0\"]
 ```
").
split(Regexp, String) ->
    gleam_regexp_ffi:split(Regexp, String).

-spec scan(regexp(), binary()) -> list(match()).
-doc(~" Collects all matches of the regular expression.

 ## Examples

 ```gleam
 let assert Ok(re) = from_string(\"[oi]n a (\\\\w+)\")
 scan(with: re, content: \"I am on a boat in a lake.\")
 // -> [
 //   Match(content: \"on a boat\", submatches: [Some(\"boat\")]),
 //   Match(content: \"in a lake\", submatches: [Some(\"lake\")]),
 // ]
 ```

 ```gleam
 let assert Ok(re) = regexp.from_string(\"([+|\\\\-])?(\\\\d+)(\\\\w+)?\")
 scan(with: re, content: \"-36\")
 // -> [
 //   Match(content: \"-36\", submatches: [Some(\"-\"), Some(\"36\")])
 // ]

 scan(with: re, content: \"36\")
 // -> [
 //   Match(content: \"36\", submatches: [None, Some(\"36\")])
 // ]
 ```

 ```gleam
 let assert Ok(re) =
   regexp.from_string(\"var\\\\s*(\\\\w+)\\\\s*(int|string)?\\\\s*=\\\\s*(.*)\")
 scan(with: re, content: \"var age = 32\")
 // -> [
 //   Match(
 //     content: \"var age = 32\",
 //     submatches: [Some(\"age\"), None, Some(\"32\")],
 //   ),
 // ]
 ```

 ```gleam
 let assert Ok(re) = regexp.from_string(\"let (\\\\w+) = (\\\\w+)\")
 scan(with: re, content: \"let age = 32\")
 // -> [
 //   Match(
 //     content: \"let age = 32\",
 //     submatches: [Some(\"age\"), Some(\"32\")],
 //   ),
 // ]

 scan(with: re, content: \"const age = 32\")
 // -> []
 ```
").
scan(Regexp, String) ->
    gleam_regexp_ffi:scan(Regexp, String).

-spec replace(regexp(), binary(), binary()) -> binary().
-doc(~" Creates a new `String` by replacing all substrings that match the regular
 expression.

 ## Examples

 ```gleam
 let assert Ok(re) = regexp.from_string(\"^https://\")
 replace(each: re, in: \"https://example.com\", with: \"www.\")
 // -> \"www.example.com\"
 ```

 ```gleam
 let assert Ok(re) = regexp.from_string(\"[, +-]\")
 replace(each: re, in: \"a,b-c d+e\", with: \"/\")
 // -> \"a/b/c/d/e\"
 ```").
replace(Pattern, String, Substitute) ->
    gleam_regexp_ffi:replace(Pattern, String, Substitute).

-spec match_map(regexp(), binary(), fun((match()) -> binary())) -> binary().
-doc(~" Creates a new `String` by replacing all substrings that match the regular
 expression with the result of applying the function to each match.

 ## Examples

 ```gleam
 let assert Ok(re) = regexp.from_string(\"\\\\w+\")
 regexp.match_map(re, \"hello, joe!\", fn(m) { string.capitalise(m.content) })
 // -> \"Hello, Joe!\"
 ```").
match_map(Pattern, String, Substitute) ->
    gleam_regexp_ffi:match_map(Pattern, String, Substitute).

