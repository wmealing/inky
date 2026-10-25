-module(help_tests).

-include_lib("eunit/include/eunit.hrl").

%% text/0 is built from the live registries, which may or may not be
%% populated under eunit; either way it must come back a usable binary that
%% still lists the fixed commands and never crashes on the Unicode bullet.
text_test() ->
    T = help:text(),
    ?assert(is_binary(T)),
    ?assert(byte_size(T) > 0),
    ?assertNotEqual(nomatch, binary:match(T, <<"/help">>)),
    ?assertNotEqual(nomatch, binary:match(T, <<"/version">>)).
