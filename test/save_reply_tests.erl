-module(save_reply_tests).

-include_lib("eunit/include/eunit.hrl").

p(T) -> save_reply:parse(T).

parse_test_() ->
    [?_assertEqual({save, <<"learning.md">>, false}, p(<<"can you save this entire plan to learning.md ?">>)),
     ?_assertEqual({save, <<"learning.md">>, false}, p(<<"save this to learning.md">>)),
     ?_assertEqual({save, <<"notes/Tagalog.md">>, false}, p(<<"Save that plan to notes/Tagalog.md">>)),
     ?_assertEqual({save, <<"plan.txt">>, false}, p(<<"write your last answer to plan.txt">>)),
     ?_assertEqual({save, <<"~/inky-work/todo.md">>, false}, p(<<"put that in ~/inky-work/todo.md please">>)),
     ?_assertEqual({save, <<"plan.md">>, false}, p(<<"save this as a file called plan.md">>)),
     ?_assertEqual({save, <<"learning.md">>, true}, p(<<"overwrite learning.md with that">>)),
     ?_assertEqual({save, <<"plan.txt">>, true}, p(<<"Replace plan.txt with this.">>)),
     %% Not a filename, or not about the last reply: left to others.
     ?_assertEqual(pass, p(<<"save this to my notes">>)),
     ?_assertEqual(pass, p(<<"save the date">>)),
     ?_assertEqual(pass, p(<<"write a poem to learning.md">>)),
     ?_assertEqual(pass, p(<<"save this to ../$(rm -rf).md">>)),
     ?_assertEqual(pass, p(<<"what's the weather">>))].

%% The model is offered write_file for a filename, not only the word "file"
%% (it wasn't, for the message below, and read the file instead).
write_file_offered_test() ->
    ?assert(write_file_tool:matches(<<"can you save this entire plan to learning.md ?">>)),
    ?assert(write_file_tool:matches(<<"write it to ~/inky-work/x">>)),
    ?assert(write_file_tool:matches(<<"save this text to a file">>)),
    ?assertNot(write_file_tool:matches(<<"save the date">>)),
    ?assertNot(write_file_tool:matches(<<"what's in learning.md">>)).
