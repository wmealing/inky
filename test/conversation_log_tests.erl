-module(conversation_log_tests).

-include_lib("eunit/include/eunit.hrl").

-define(AT, 1793459026512).   %% 2026-11-01, some time in the small hours

file_name_test() ->
    Name = conversation_log:file_name("conversations", ?AT),
    ?assertMatch({match, _}, re:run(Name, "^conversations/\\d{4}-\\d\\d-\\d\\d/\\d\\d-\\d\\d-\\d\\d\\.512\\.md$")).

render_test() ->
    T = conversation_log:render(#{question => <<"can you save this entire plan to learning.md ?">>,
                                  answer => <<"Wrote /home/bot/inky-work/learning.md">>,
                                  by => <<"model (qwen2.5:7b)">>, user => <<"wmealing">>,
                                  asked_at => ?AT, took_ms => 23412,
                                  steps => [<<"read_file (learning.md)">>, <<"write_file (learning.md)">>],
                                  parts => [<<"only one">>]}),
    ?assertMatch({match, _}, re:run(T, "^# \\d{4}-\\d\\d-\\d\\d \\d\\d:\\d\\d:\\d\\d wmealing\\n")),
    ?assertMatch({match, _}, re:run(T, "\\n- answered by: model \\(qwen2.5:7b\\)\\n- took: 23.4s\\n"
                                       "- steps: 1. read_file \\(learning.md\\); 2. write_file")),
    ?assertMatch({match, _}, re:run(T, "## Question\\n\\ncan you save this entire plan to learning.md \\?\\n\\n"
                                       "## Answer\\n\\nWrote /home/bot/inky-work/learning.md\\n$")),
    %% One part means it wasn't split: not worth a line.
    ?assertEqual(nomatch, re:run(T, "split into")).

render_minimal_test() ->
    T = conversation_log:render(#{question => <<"/version">>, answer => <<>>, by => <<"command">>,
                                  asked_at => ?AT, took_ms => 3}),
    ?assertMatch({match, _}, re:run(T, "- took: 3ms\\n")),
    ?assertMatch({match, _}, re:run(T, "## Answer\\n\\n\\(nothing was sent\\)")).

%% A real write into a temporary folder, twice in the same millisecond.
record_test() ->
    Dir = string:trim(os:cmd("mktemp -d")),
    application:set_env(inky, conversations, [{dir, Dir}]),
    try
        E = #{question => <<"hi">>, answer => <<"Hello!">>, by => <<"model (x)">>, asked_at => ?AT},
        ok = conversation_log:record(E),
        ok = conversation_log:record(E),
        [Day] = filelib:wildcard(filename:join(Dir, "*")),
        ?assertEqual(2, length(filelib:wildcard(filename:join(Day, "*.md")))),
        %% An unwritable folder costs the entry, never the caller.
        application:set_env(inky, conversations, [{dir, "/proc/nope"}]),
        ?assertEqual(ok, conversation_log:record(E))
    after
        application:unset_env(inky, conversations),
        os:cmd("rm -rf " ++ Dir)
    end.

%% The default and any "~/..." dir land in the home directory.
home_dir_test() ->
    Home = string:trim(os:cmd("mktemp -d")),
    Old = os:getenv("HOME"),
    os:putenv("HOME", Home),
    application:set_env(inky, conversations, [{dir, "~/convos"}]),
    try
        ok = conversation_log:record(#{question => <<"hi">>, answer => <<"Hello!">>,
                                       by => <<"command">>, asked_at => ?AT}),
        ?assertMatch([_], filelib:wildcard(filename:join([Home, "convos", "*", "*.md"])))
    after
        application:unset_env(inky, conversations),
        os:putenv("HOME", Old),
        os:cmd("rm -rf " ++ Home)
    end.

%% A message the bot started: no question, "started by", under "## Message".
render_unprompted_test() ->
    T = conversation_log:render(#{answer => <<"Reminder: go to sleep">>, by => <<"reminder">>,
                                  asked_at => ?AT, chat => 42}),
    ?assertMatch({match, _}, re:run(T, "\\n- started by: inky \\(reminder\\)\\n")),
    ?assertMatch({match, _}, re:run(T, "## Message\\n\\nReminder: go to sleep\\n$")),
    ?assertEqual(nomatch, re:run(T, "## Question|## Answer|answered by")).

%% message_user logs what it sends, with its label; here Telegram isn't
%% running, so the entry also carries why it wasn't sent.
message_user_logged_test() ->
    Dir = string:trim(os:cmd("mktemp -d")),
    application:set_env(inky, conversations, [{dir, Dir}]),
    {ok, Pid} = message_user:start_link(),
    unlink(Pid),
    try
        {error, _} = message_user:send_sync(<<"Dryer has finished.">>, ["alert (", <<"appliances">>, ")"], 20000),
        [File] = filelib:wildcard(filename:join([Dir, "*", "*.md"])),
        {ok, Text} = file:read_file(File),
        ?assertMatch({match, _}, re:run(Text, "- started by: inky \\(alert \\(appliances\\)\\)")),
        ?assertMatch({match, _}, re:run(Text, "- error: not sent: ")),
        ?assertMatch({match, _}, re:run(Text, "## Message\\n\\nDryer has finished.\\n$"))
    after
        gen_server:stop(Pid),
        application:unset_env(inky, conversations),
        os:cmd("rm -rf " ++ Dir)
    end.
