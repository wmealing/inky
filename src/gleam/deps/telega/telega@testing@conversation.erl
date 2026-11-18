-module(telega@testing@conversation).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([conversation_test/0, send/2, send_callback/2, send_photo/1, send_photo_with/2, send_video/1, send_video_with/2, send_audio/1, send_audio_with/2, send_voice/1, send_voice_with/2, send_message/2, expect_reply/2, expect_reply_containing/2, expect_keyboard/2, expect_reply_with_keyboard/3, expect_api_call/3, run_with_client_with_dependencies/6, run_with_client/5, run_with/3, run/3, run_with_mock_with_dependencies/6, run_with_mock/5, run_with_dependencies/4]).
-export_type([conversation_test/0, step/0]).
-moduledoc(~" Declarative conversation testing DSL for integration testing bot flows.

 ```gleam
 import telega/testing/conversation

 conversation.conversation_test()
 |> conversation.send(\"/start\")
 |> conversation.expect_reply_containing(\"Hello\")
 |> conversation.send(\"/set_name\")
 |> conversation.expect_reply(\"What's your name?\")
 |> conversation.send(\"Alice\")
 |> conversation.expect_reply_containing(\"Alice\")
 |> conversation.run(router, fn() { Nil })
 ```").

-opaque conversation_test() :: {conversation_test, list(step())}.

-type step() :: {send_text, binary()} | {send_command, binary(), gleam@option:option(binary())} | {send_callback, binary()} | {send_photo, list(telega@model@types:photo_size())} | {send_video, telega@model@types:video()} | {send_audio, telega@model@types:audio()} | {send_voice, telega@model@types:voice()} | {send_message_update, telega@model@types:message()} | {expect_reply, binary()} | {expect_reply_containing, binary()} | {expect_keyboard, list(binary())} | {expect_reply_with_keyboard, binary(), list(binary())} | {expect_api_call, binary(), binary()}.

-spec conversation_test() -> conversation_test().
-doc(~" Creates a new empty conversation test.").
conversation_test() ->
    {conversation_test, []}.

-spec send(conversation_test(), binary()) -> conversation_test().
-doc(~" Sends a message. Text starting with `/` is auto-detected as a command.
 Command payloads are supported: `/cmd payload here`.").
send(Ct, Text) ->
    Step = case gleam_stdlib:string_starts_with(Text, ~"/") of
        true ->
            Without_slash = gleam@string:drop_start(Text, 1),
            case gleam@string:split_once(Without_slash, ~" ") of
                {ok, {Cmd, Payload}} ->
                    {send_command, Cmd, {some, Payload}};

                {error, _} ->
                    {send_command, Without_slash, none}
            end;

        false ->
            {send_text, Text}
    end,
    {conversation_test, lists:append(erlang:element(2, Ct), [Step])}.

-spec send_callback(conversation_test(), binary()) -> conversation_test().
-doc(~" Sends a callback query with the given data.").
send_callback(Ct, Data) ->
    {conversation_test, lists:append(erlang:element(2, Ct), [{send_callback, Data}])}.

-spec send_photo(conversation_test()) -> conversation_test().
-doc(~" Sends a photo message with a single default photo.").
send_photo(Ct) ->
    {conversation_test, lists:append(erlang:element(2, Ct), [{send_photo, [telega@testing@factory:photo_size()]}])}.

-spec send_photo_with(conversation_test(), list(telega@model@types:photo_size())) -> conversation_test().
-doc(~" Sends a photo message with custom photos.").
send_photo_with(Ct, Photos) ->
    {conversation_test, lists:append(erlang:element(2, Ct), [{send_photo, Photos}])}.

-spec send_video(conversation_test()) -> conversation_test().
-doc(~" Sends a video message with a default video.").
send_video(Ct) ->
    {conversation_test, lists:append(erlang:element(2, Ct), [{send_video, telega@testing@factory:video()}])}.

-spec send_video_with(conversation_test(), telega@model@types:video()) -> conversation_test().
-doc(~" Sends a video message with a custom video.").
send_video_with(Ct, Video) ->
    {conversation_test, lists:append(erlang:element(2, Ct), [{send_video, Video}])}.

-spec send_audio(conversation_test()) -> conversation_test().
-doc(~" Sends an audio message with a default audio.").
send_audio(Ct) ->
    {conversation_test, lists:append(erlang:element(2, Ct), [{send_audio, telega@testing@factory:audio()}])}.

-spec send_audio_with(conversation_test(), telega@model@types:audio()) -> conversation_test().
-doc(~" Sends an audio message with custom audio.").
send_audio_with(Ct, Audio) ->
    {conversation_test, lists:append(erlang:element(2, Ct), [{send_audio, Audio}])}.

-spec send_voice(conversation_test()) -> conversation_test().
-doc(~" Sends a voice message with a default voice.").
send_voice(Ct) ->
    {conversation_test, lists:append(erlang:element(2, Ct), [{send_voice, telega@testing@factory:voice()}])}.

-spec send_voice_with(conversation_test(), telega@model@types:voice()) -> conversation_test().
-doc(~" Sends a voice message with custom voice.").
send_voice_with(Ct, Voice) ->
    {conversation_test, lists:append(erlang:element(2, Ct), [{send_voice, Voice}])}.

-spec send_message(conversation_test(), telega@model@types:message()) -> conversation_test().
-doc(~" Sends a raw message update with a user-provided message.").
send_message(Ct, Message) ->
    {conversation_test, lists:append(erlang:element(2, Ct), [{send_message_update, Message}])}.

-spec expect_reply(conversation_test(), binary()) -> conversation_test().
-doc(~" Expects the next reply to exactly match the given text.").
expect_reply(Ct, Text) ->
    {conversation_test, lists:append(erlang:element(2, Ct), [{expect_reply, Text}])}.

-spec expect_reply_containing(conversation_test(), binary()) -> conversation_test().
-doc(~" Expects the next reply to contain the given substring.").
expect_reply_containing(Ct, Substring) ->
    {conversation_test, lists:append(erlang:element(2, Ct), [{expect_reply_containing, Substring}])}.

-spec expect_keyboard(conversation_test(), list(binary())) -> conversation_test().
-doc(~" Expects the next reply to include an inline keyboard containing all specified button texts.").
expect_keyboard(Ct, Buttons) ->
    {conversation_test, lists:append(erlang:element(2, Ct), [{expect_keyboard, Buttons}])}.

-spec expect_reply_with_keyboard(conversation_test(), binary(), list(binary())) -> conversation_test().
-doc(~" Expects the next reply to contain the given substring AND include a keyboard with specified buttons.").
expect_reply_with_keyboard(Ct, Substring, Buttons) ->
    {conversation_test, lists:append(erlang:element(2, Ct), [{expect_reply_with_keyboard, Substring, Buttons}])}.

-spec expect_api_call(conversation_test(), binary(), binary()) -> conversation_test().
-doc(~" Expects the next API call to have a path containing `path_contains`
 and a body containing `body_contains`.").
expect_api_call(Ct, Path_contains, Body_contains) ->
    {conversation_test, lists:append(erlang:element(2, Ct), [{expect_api_call, Path_contains, Body_contains}])}.

-spec receive_next_call_matching(gleam@erlang@process:subject(telega@testing@mock:api_call()), binary(), integer()) -> telega@testing@mock:api_call().
receive_next_call_matching(Calls, Path_contains, Attempts) ->
    case Attempts > 20 of
        true ->
            erlang:error(#{
                gleam_error => panic,
                message => <<<<"No API call with path containing '"/utf8, Path_contains/binary>>/binary, "' received after waiting"/utf8>>,
                file => ~"src/telega/testing/conversation.gleam",
                module => ~"telega/testing/conversation",
                function => ~"receive_next_call_matching",
                line => 590
            });

        false ->
            case gleam@erlang@process:'receive'(Calls, 100) of
                {ok, Call} ->
                    case gleam_stdlib:contains_string(erlang:element(8, erlang:element(2, Call)), Path_contains) of
                        true ->
                            Call;

                        false ->
                            receive_next_call_matching(Calls, Path_contains, Attempts + 1)
                    end;

                {error, _} ->
                    receive_next_call_matching(Calls, Path_contains, Attempts + 1)
            end
    end.

-spec assert_next_api_call(gleam@erlang@process:subject(telega@testing@mock:api_call()), binary(), binary()) -> nil.
assert_next_api_call(Calls, Path_contains, Body_contains) ->
    Call = receive_next_call_matching(Calls, Path_contains, 0),
    case gleam_stdlib:contains_string(erlang:element(4, erlang:element(2, Call)), Body_contains) of
        true ->
            nil;

        false ->
            erlang:error(#{
                gleam_error => panic,
                message => <<<<<<"Expected API call body to contain '"/utf8, Body_contains/binary>>/binary, "', got: "/utf8>>/binary, (erlang:element(4, erlang:element(2, Call)))/binary>>,
                file => ~"src/telega/testing/conversation.gleam",
                module => ~"telega/testing/conversation",
                function => ~"assert_next_api_call",
                line => 574
            })
    end.

-spec assert_body_keyboard(binary(), list(binary())) -> nil.
assert_body_keyboard(Body, Expected_buttons) ->
    case gleam_stdlib:contains_string(Body, ~"inline_keyboard") of
        false ->
            erlang:error(#{
                gleam_error => panic,
                message => <<"Expected reply to contain an inline keyboard, but none found in: "/utf8, Body/binary>>,
                file => ~"src/telega/testing/conversation.gleam",
                module => ~"telega/testing/conversation",
                function => ~"assert_body_keyboard",
                line => 536
            });

        true ->
            gleam@list:each(Expected_buttons, fun(Button_text) ->
                case gleam_stdlib:contains_string(Body, Button_text) of
                    true ->
                        nil;

                    false ->
                        erlang:error(#{
                            gleam_error => panic,
                            message => <<<<<<"Expected keyboard button '"/utf8, Button_text/binary>>/binary, "' not found in reply body: "/utf8>>/binary, Body/binary>>,
                            file => ~"src/telega/testing/conversation.gleam",
                            module => ~"telega/testing/conversation",
                            function => ~"assert_body_keyboard",
                            line => 545
                        })
                end
            end)
    end.

-spec assert_body_text(binary(), fun((binary()) -> nil)) -> nil.
assert_body_text(Body, Check) ->
    Text_result = gleam@json:parse(Body, begin
        gleam@dynamic@decode:field(~"text", {decoder, fun gleam@dynamic@decode:decode_string/1}, fun(Text) ->
            gleam@dynamic@decode:success(Text)
        end)
    end),
    case Text_result of
        {ok, Text} ->
            Check(Text);

        {error, _} ->
            erlang:error(#{
                gleam_error => panic,
                message => <<"Could not extract 'text' from API call body: "/utf8, Body/binary>>,
                file => ~"src/telega/testing/conversation.gleam",
                module => ~"telega/testing/conversation",
                function => ~"assert_body_text",
                line => 527
            })
    end.

-spec receive_next_send_message(gleam@erlang@process:subject(telega@testing@mock:api_call()), integer()) -> telega@testing@mock:api_call().
receive_next_send_message(Calls, Attempts) ->
    case Attempts > 20 of
        true ->
            erlang:error(#{
                gleam_error => panic,
                message => ~"Expected a reply but no sendMessage API call was received after waiting",
                file => ~"src/telega/testing/conversation.gleam",
                module => ~"telega/testing/conversation",
                function => ~"receive_next_send_message",
                line => 491
            });

        false ->
            case gleam@erlang@process:'receive'(Calls, 100) of
                {ok, Call} ->
                    Is_message_call = gleam_stdlib:contains_string(erlang:element(8, erlang:element(2, Call)), ~"sendMessage") orelse gleam_stdlib:contains_string(erlang:element(8, erlang:element(2, Call)), ~"editMessageText"),
                    case Is_message_call of
                        true ->
                            Call;

                        false ->
                            receive_next_send_message(Calls, Attempts + 1)
                    end;

                {error, _} ->
                    receive_next_send_message(Calls, Attempts + 1)
            end
    end.

-spec assert_next_reply_keyboard(gleam@erlang@process:subject(telega@testing@mock:api_call()), list(binary())) -> nil.
assert_next_reply_keyboard(Calls, Expected_buttons) ->
    Call = receive_next_send_message(Calls, 0),
    assert_body_keyboard(erlang:element(4, erlang:element(2, Call)), Expected_buttons).

-spec assert_next_reply(gleam@erlang@process:subject(telega@testing@mock:api_call()), fun((binary()) -> nil)) -> nil.
assert_next_reply(Calls, Check) ->
    Call = receive_next_send_message(Calls, 0),
    assert_body_text(erlang:element(4, erlang:element(2, Call)), Check).

-spec execute_steps(list(step()), gleam@erlang@process:subject(telega@bot:bot_message()), gleam@erlang@process:subject(telega@testing@mock:api_call())) -> nil.
execute_steps(Steps, Bot_subject, Calls) ->
    case Steps of
        [] ->
            nil;

        [Step | Rest] ->
            case Step of
                {send_text, Text} ->
                    Update = telega@testing@factory:text_update(Text),
                    telega@bot:handle_update(Bot_subject, Update),
                    nil;

                {send_command, Command, Payload} ->
                    Update@1 = telega@testing@factory:command_update_with(Command, Payload, 987654321, 123456789),
                    telega@bot:handle_update(Bot_subject, Update@1),
                    nil;

                {send_callback, Data} ->
                    Update@2 = telega@testing@factory:callback_query_update(Data),
                    telega@bot:handle_update(Bot_subject, Update@2),
                    nil;

                {send_photo, Photos} ->
                    Update@3 = telega@testing@factory:photo_update_with(Photos, 987654321, 123456789),
                    telega@bot:handle_update(Bot_subject, Update@3),
                    nil;

                {send_video, Video} ->
                    Update@4 = telega@testing@factory:video_update_with(Video, 987654321, 123456789),
                    telega@bot:handle_update(Bot_subject, Update@4),
                    nil;

                {send_audio, Audio} ->
                    Update@5 = telega@testing@factory:audio_update_with(Audio, 987654321, 123456789),
                    telega@bot:handle_update(Bot_subject, Update@5),
                    nil;

                {send_voice, Voice} ->
                    Update@6 = telega@testing@factory:voice_update_with(Voice, 987654321, 123456789),
                    telega@bot:handle_update(Bot_subject, Update@6),
                    nil;

                {send_message_update, Message} ->
                    Update@7 = telega@testing@factory:message_update(Message),
                    telega@bot:handle_update(Bot_subject, Update@7),
                    nil;

                {expect_reply, Text@1} ->
                    assert_next_reply(Calls, fun(Reply_text) ->
                        case Reply_text =:= Text@1 of
                            true ->
                                nil;

                            false ->
                                erlang:error(#{
                                    gleam_error => panic,
                                    message => <<<<<<<<"Expected reply '"/utf8, Text@1/binary>>/binary, "', got '"/utf8>>/binary, Reply_text/binary>>/binary, "'"/utf8>>,
                                    file => ~"src/telega/testing/conversation.gleam",
                                    module => ~"telega/testing/conversation",
                                    function => ~"execute_steps",
                                    line => 434
                                })
                        end
                    end);

                {expect_reply_containing, Substring} ->
                    assert_next_reply(Calls, fun(Reply_text) ->
                        case gleam_stdlib:contains_string(Reply_text, Substring) of
                            true ->
                                nil;

                            false ->
                                erlang:error(#{
                                    gleam_error => panic,
                                    message => <<<<<<<<"Expected reply containing '"/utf8, Substring/binary>>/binary, "', got '"/utf8>>/binary, Reply_text/binary>>/binary, "'"/utf8>>,
                                    file => ~"src/telega/testing/conversation.gleam",
                                    module => ~"telega/testing/conversation",
                                    function => ~"execute_steps",
                                    line => 445
                                })
                        end
                    end);

                {expect_keyboard, Buttons} ->
                    assert_next_reply_keyboard(Calls, Buttons);

                {expect_reply_with_keyboard, Substring@1, Buttons@1} ->
                    Call = receive_next_send_message(Calls, 0),
                    Body = erlang:element(4, erlang:element(2, Call)),
                    assert_body_text(Body, fun(Reply_text) ->
                        case gleam_stdlib:contains_string(Reply_text, Substring@1) of
                            true ->
                                nil;

                            false ->
                                erlang:error(#{
                                    gleam_error => panic,
                                    message => <<<<<<<<"Expected reply containing '"/utf8, Substring@1/binary>>/binary, "', got '"/utf8>>/binary, Reply_text/binary>>/binary, "'"/utf8>>,
                                    file => ~"src/telega/testing/conversation.gleam",
                                    module => ~"telega/testing/conversation",
                                    function => ~"execute_steps",
                                    line => 465
                                })
                        end
                    end),
                    assert_body_keyboard(Body, Buttons@1);

                {expect_api_call, Path_contains, Body_contains} ->
                    assert_next_api_call(Calls, Path_contains, Body_contains)
            end,
            execute_steps(Rest, Bot_subject, Calls)
    end.

-spec run_with_client_with_dependencies(conversation_test(), telega@client:telegram_client(), gleam@erlang@process:subject(telega@testing@mock:api_call()), fun((telega@context:context(BXWT, BXWU, BXWV), telega@update:update()) -> {ok, telega@context:context(BXWT, BXWU, BXWV)} | {error, BXWU}), telega@bot:session_settings(BXWT, BXWU), BXWV) -> nil.
-doc(~" Lowest-level dependencies-aware runner: custom client, calls subject, router handler,
 session settings, and injected `dependencies`. All the other `run_*` helpers funnel
 through this — use it directly when you need full control over every input.").
run_with_client_with_dependencies(Ct, Client, Calls, Router_handler, Session_settings, Dependencies) ->
    Config = telega@testing@context:config_with_client(Client),
    case telega@internal@registry:start(~"test_conversation") of
        {ok, Reg} ->
            case begin
                _pipe = gleam@otp@factory_supervisor:worker_child(fun telega@bot:start_chat_instance/1),
                _pipe@1 = gleam@otp@factory_supervisor:restart_strategy(_pipe, transient),
                gleam@otp@factory_supervisor:start(_pipe@1)
            end of
                {ok, Chat_factory_started} ->
                    case telega@bot:start(Reg, Config, telega@testing@factory:bot_user(), Router_handler, [], Session_settings, fun(_, _) ->
                        {ok, nil}
                    end, Dependencies, erlang:element(3, Chat_factory_started), begin
                        _record = telega@bot:default_chat_settings(),
                        {chat_settings, none, 5000, none, erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), erlang:element(8, _record)}
                    end, none, none) of
                        {ok, Started} ->
                            execute_steps(erlang:element(2, Ct), erlang:element(3, Started), Calls),
                            _ = telega@internal@registry:stop(Reg),
                            nil;

                        _value ->
                            erlang:error(#{
                                gleam_error => let_assert,
                                message => ~"Pattern match failed, no pattern matched the value.",
                                file => ~"src/telega/testing/conversation.gleam",
                                module => ~"telega/testing/conversation",
                                function => ~"run_with_client_with_dependencies",
                                line => 328,
                                value => _value,
                                start => 10333,
                                'end' => 10868,
                                pattern_start => 10344,
                                pattern_end => 10355
                            })
                    end;

                _value@1 ->
                    erlang:error(#{
                        gleam_error => let_assert,
                        message => ~"Pattern match failed, no pattern matched the value.",
                        file => ~"src/telega/testing/conversation.gleam",
                        module => ~"telega/testing/conversation",
                        function => ~"run_with_client_with_dependencies",
                        line => 323,
                        value => _value@1,
                        start => 10175,
                        'end' => 10329,
                        pattern_start => 10186,
                        pattern_end => 10210
                    })
            end;

        _value@2 ->
            erlang:error(#{
                gleam_error => let_assert,
                message => ~"Pattern match failed, no pattern matched the value.",
                file => ~"src/telega/testing/conversation.gleam",
                module => ~"telega/testing/conversation",
                function => ~"run_with_client_with_dependencies",
                line => 322,
                value => _value@2,
                start => 10116,
                'end' => 10172,
                pattern_start => 10127,
                pattern_end => 10134
            })
    end.

-spec run_with_client(conversation_test(), telega@client:telegram_client(), gleam@erlang@process:subject(telega@testing@mock:api_call()), fun((telega@context:context(BXWA, BXWB, nil), telega@update:update()) -> {ok, telega@context:context(BXWA, BXWB, nil)} | {error, BXWB}), telega@bot:session_settings(BXWA, BXWB)) -> nil.
-doc(~" Runs the test with a custom client, calls subject, router handler, and session settings.").
run_with_client(Ct, Client, Calls, Router_handler, Session_settings) ->
    run_with_client_with_dependencies(Ct, Client, Calls, Router_handler, Session_settings, nil).

-spec run_with(conversation_test(), fun((telega@context:context(BXVA, BXVB, nil), telega@update:update()) -> {ok, telega@context:context(BXVA, BXVB, nil)} | {error, BXVB}), telega@bot:session_settings(BXVA, BXVB)) -> nil.
-doc(~" Lower-level variant: runs the test with a custom router handler and session settings.").
run_with(Ct, Router_handler, Session_settings) ->
    {Client, Calls} = telega@testing@mock:message_client(),
    run_with_client(Ct, Client, Calls, Router_handler, Session_settings).

-spec run(conversation_test(), telega@router:router(BXUV, any(), nil), fun(() -> BXUV)) -> nil.
-doc(~" Runs the conversation test against a router with the given default session factory.").
run(Ct, Router, Default_session) ->
    run_with(Ct, fun(Ctx, Update) ->
        telega@router:handle(Router, Ctx, Update)
    end, telega@testing@context:session_settings(Default_session)).

-spec run_with_mock_with_dependencies(conversation_test(), telega@router:router(BXVS, any(), BXVU), fun(() -> BXVS), telega@client:telegram_client(), gleam@erlang@process:subject(telega@testing@mock:api_call()), BXVU) -> nil.
-doc(~" Like `run_with_mock`, but for a router whose handlers read services from
 `ctx.dependencies`. Combines a custom mock client with injected `dependencies`.").
run_with_mock_with_dependencies(Ct, Router, Default_session, Client, Calls, Dependencies) ->
    run_with_client_with_dependencies(Ct, Client, Calls, fun(Ctx, Update) ->
        telega@router:handle(Router, Ctx, Update)
    end, telega@testing@context:session_settings(Default_session), Dependencies).

-spec run_with_mock(conversation_test(), telega@router:router(BXVM, any(), nil), fun(() -> BXVM), telega@client:telegram_client(), gleam@erlang@process:subject(telega@testing@mock:api_call())) -> nil.
-doc(~" Runs the test with a custom mock client (e.g. from `mock.routed_client`).").
run_with_mock(Ct, Router, Default_session, Client, Calls) ->
    run_with_mock_with_dependencies(Ct, Router, Default_session, Client, Calls, nil).

-spec run_with_dependencies(conversation_test(), telega@router:router(BXWM, any(), BXWO), fun(() -> BXWM), BXWO) -> nil.
-doc(~" Runs the conversation test against a router that needs injected dependencies
 (`dependencies`). Use this to drive a bot whose handlers read services from
 `ctx.dependencies` through the conversation DSL.

 ```gleam
 conversation.conversation_test()
 |> conversation.send(\"/my_bookings\")
 |> conversation.expect_reply_containing(\"No bookings\")
 |> conversation.run_with_dependencies(build_router(), fn() { Nil }, Dependencies(db:, catalog:))
 ```").
run_with_dependencies(Ct, Router, Default_session, Dependencies) ->
    {Client, Calls} = telega@testing@mock:message_client(),
    run_with_client_with_dependencies(Ct, Client, Calls, fun(Ctx, Update) ->
        telega@router:handle(Router, Ctx, Update)
    end, telega@testing@context:session_settings(Default_session), Dependencies).

