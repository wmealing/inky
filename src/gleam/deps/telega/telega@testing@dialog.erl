-module(telega@testing@dialog).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([driver/3, driver_with/5, with_chat/2, with_user/2, instance_id_for/3, instance_id/1, instance/1, start/2, press/2, press_on_message/3, send_text/2, send_photo/2, text_client/0, media_client/0]).
-export_type([driver/3]).
-moduledoc(~" Drive a compiled dialog in tests, without a bot or a network.

 This is the \"level 2\" harness from `docs/dialogs.md`: it stands in for the
 flow registry's auto-resume, loading the waiting instance from storage and
 resuming it with the same payloads the registry's callback/text/photo
 handlers would build. Pair it with `telega/testing/mock` and
 `telega/testing/render.calls_transcript` to snapshot everything the user
 would see.

 ```gleam
 let assert Ok(storage) = flow_storage.create_ets_storage()
 let assert Ok(built) = my_dialog(storage)
 let flow = dialog_engine.compile(dialog.compiled(built))
 let #(client, calls) = testing_dialog.text_client()

 let driver =
   testing_dialog.driver(flow:, client:, dialog_id: \"settings\")
   |> testing_dialog.with_chat(chat_id: 42)

 testing_dialog.start(driver, command: \"/settings\")
 testing_dialog.press(driver, data: \"dlg:settings:menu:lang:ru\")
 testing_dialog.send_text(driver, text: \"Alice\")

 mock.get_calls(calls)
 |> render.calls_transcript
 |> birdie.snap(title: \"settings:happy_path\")
 ```").

-opaque driver(BYEI, BYEJ, BYEK) :: {driver, telega@flow@types:flow(binary(), BYEI, BYEJ, BYEK), telega@client:telegram_client(), binary(), integer(), integer(), BYEI, BYEK}.

-spec driver(telega@flow@types:flow(binary(), nil, BYEL, nil), telega@client:telegram_client(), binary()) -> driver(nil, BYEL, nil).
-doc(~" A driver for a `Nil`-session, `Nil`-dependencies dialog — the common case.
 Chat 1 and user 1 unless `with_chat`/`with_user` say otherwise.").
driver(Flow, Client, Dialog_id) ->
    {driver, Flow, Client, Dialog_id, 1, 1, nil, nil}.

-spec driver_with(telega@flow@types:flow(binary(), BYET, BYEU, BYEV), telega@client:telegram_client(), binary(), BYET, BYEV) -> driver(BYET, BYEU, BYEV).
-doc(~" `driver` for a dialog with its own session and injected dependencies.").
driver_with(Flow, Client, Dialog_id, Session, Dependencies) ->
    {driver, Flow, Client, Dialog_id, 1, 1, Session, Dependencies}.

-spec with_chat(driver(BYFD, BYFE, BYFF), integer()) -> driver(BYFD, BYFE, BYFF).
-doc(~" Drive the dialog in a different chat — one driver per chat keeps
 concurrent-dialog tests apart.").
with_chat(Driver, Chat_id) ->
    {driver, erlang:element(2, Driver), erlang:element(3, Driver), erlang:element(4, Driver), Chat_id, erlang:element(6, Driver), erlang:element(7, Driver), erlang:element(8, Driver)}.

-spec with_user(driver(BYFM, BYFN, BYFO), integer()) -> driver(BYFM, BYFN, BYFO).
-doc(~" Drive the dialog as a different user.").
with_user(Driver, User_id) ->
    {driver, erlang:element(2, Driver), erlang:element(3, Driver), erlang:element(4, Driver), erlang:element(5, Driver), User_id, erlang:element(7, Driver), erlang:element(8, Driver)}.

-spec instance_id_for(binary(), integer(), integer()) -> binary().
-doc(~" The flow instance id a dialog persists under, without a driver.").
instance_id_for(Dialog_id, Chat_id, User_id) ->
    telega@flow@storage:generate_id(User_id, Chat_id, <<"__dialog:"/utf8, Dialog_id/binary>>).

-spec instance_id(driver(any(), any(), any())) -> binary().
-doc(~" The flow instance id this driver reads and writes — useful for asserting
 on the persisted state directly.").
instance_id(Driver) ->
    instance_id_for(erlang:element(4, Driver), erlang:element(5, Driver), erlang:element(6, Driver)).

-spec instance(driver(any(), any(), any())) -> gleam@option:option(telega@flow@types:flow_instance()).
-doc(~" The persisted instance, or `None` once the dialog has finished.").
instance(Driver) ->
    case (erlang:element(3, erlang:element(7, erlang:element(2, Driver))))(instance_id(Driver)) of
        {ok, Found} ->
            Found;

        {error, _} ->
            none
    end.

-spec int_key(driver(any(), any(), any())) -> binary().
int_key(Driver) ->
    <<<<(gleam@string:inspect(erlang:element(5, Driver)))/binary, ":"/utf8>>/binary, (gleam@string:inspect(erlang:element(6, Driver)))/binary>>.

-spec context_for(driver(BYHP, BYHQ, BYHR), telega@update:update()) -> telega@context:context(BYHP, BYHQ, BYHR).
context_for(Driver, Upd) ->
    Ctx = telega@testing@context:context_with_all(erlang:element(7, Driver), Upd, int_key(Driver), telega@testing@factory:bot_user(), erlang:element(8, Driver)),
    {context, erlang:element(2, Ctx), erlang:element(3, Ctx), telega@testing@context:config_with_client(erlang:element(3, Driver)), erlang:element(5, Ctx), erlang:element(6, Ctx), erlang:element(7, Ctx), erlang:element(8, Ctx), erlang:element(9, Ctx)}.

-spec start(driver(any(), any(), any()), binary()) -> nil.
-doc(~" Start (or resume) the dialog the way its start command would.").
start(Driver, Command) ->
    Ctx = context_for(Driver, telega@testing@factory:text_update_with(Command, erlang:element(6, Driver), erlang:element(5, Driver))),
    case telega@flow@engine:start_or_resume(erlang:element(2, Driver), Ctx, erlang:element(6, Driver), erlang:element(5, Driver), maps:new()) of
        {ok, _} ->
            nil;

        _value ->
            erlang:error(#{
                gleam_error => let_assert,
                message => ~"Pattern match failed, no pattern matched the value.",
                file => ~"src/telega/testing/dialog.gleam",
                module => ~"telega/testing/dialog",
                function => ~"start",
                line => 164,
                value => _value,
                start => 4821,
                'end' => 5002,
                pattern_start => 4832,
                pattern_end => 4837
            })
    end.

-spec resume(driver(BYIK, BYIL, BYIM), telega@context:context(BYIK, BYIL, BYIM), list({binary(), binary()})) -> nil.
resume(Driver, Ctx, Data) ->
    case (erlang:element(3, erlang:element(7, erlang:element(2, Driver))))(instance_id(Driver)) of
        {ok, {some, Inst}} ->
            case telega@flow@engine:resume_with_instance(erlang:element(2, Driver), Ctx, Inst, {some, maps:from_list(Data)}) of
                {ok, _} ->
                    nil;

                _value ->
                    erlang:error(#{
                        gleam_error => let_assert,
                        message => ~"Pattern match failed, no pattern matched the value.",
                        file => ~"src/telega/testing/dialog.gleam",
                        module => ~"telega/testing/dialog",
                        function => ~"resume",
                        line => 317,
                        value => _value,
                        start => 8992,
                        'end' => 9130,
                        pattern_start => 9003,
                        pattern_end => 9008
                    })
            end;

        _value@1 ->
            erlang:error(#{
                gleam_error => let_assert,
                message => ~"Pattern match failed, no pattern matched the value.",
                file => ~"src/telega/testing/dialog.gleam",
                module => ~"telega/testing/dialog",
                function => ~"resume",
                line => 316,
                value => _value@1,
                start => 8916,
                'end' => 8989,
                pattern_start => 8927,
                pattern_end => 8941
            })
    end.

-spec resume_with_callback(driver(any(), any(), any()), binary(), telega@update:update()) -> nil.
resume_with_callback(Driver, Data, Upd) ->
    resume(Driver, context_for(Driver, Upd), [{~"callback_data", Data}, {~"__wait_result", telega@flow@instance:encode_callback_wait_result(Data)}]).

-spec press(driver(any(), any(), any()), binary()) -> nil.
-doc(~" Deliver a button press to the waiting dialog.").
press(Driver, Data) ->
    _pipe = telega@testing@factory:callback_query_update_with(Data, erlang:element(6, Driver), erlang:element(5, Driver)),
    fun(_capture) ->
        resume_with_callback(Driver, Data, _capture)
    end(_pipe).

-spec callback_update_on_message(binary(), integer(), integer(), integer()) -> telega@update:update().
callback_update_on_message(Data, User_id, Chat_id, Message_id) ->
    From = telega@testing@factory:user_with(User_id, ~"TestUser"),
    Chat = telega@testing@factory:chat_with(Chat_id, ~"private"),
    Msg = begin
        _record = telega@testing@factory:message_with(~"", From, Chat),
        {message, Message_id, erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record), erlang:element(12, _record), erlang:element(13, _record), erlang:element(14, _record), erlang:element(15, _record), erlang:element(16, _record), erlang:element(17, _record), erlang:element(18, _record), erlang:element(19, _record), erlang:element(20, _record), erlang:element(21, _record), erlang:element(22, _record), erlang:element(23, _record), erlang:element(24, _record), erlang:element(25, _record), erlang:element(26, _record), erlang:element(27, _record), erlang:element(28, _record), erlang:element(29, _record), erlang:element(30, _record), erlang:element(31, _record), erlang:element(32, _record), erlang:element(33, _record), erlang:element(34, _record), erlang:element(35, _record), erlang:element(36, _record), erlang:element(37, _record), erlang:element(38, _record), erlang:element(39, _record), erlang:element(40, _record), erlang:element(41, _record), erlang:element(42, _record), erlang:element(43, _record), erlang:element(44, _record), erlang:element(45, _record), erlang:element(46, _record), erlang:element(47, _record), erlang:element(48, _record), erlang:element(49, _record), erlang:element(50, _record), erlang:element(51, _record), erlang:element(52, _record), erlang:element(53, _record), erlang:element(54, _record), erlang:element(55, _record), erlang:element(56, _record), erlang:element(57, _record), erlang:element(58, _record), erlang:element(59, _record), erlang:element(60, _record), erlang:element(61, _record), erlang:element(62, _record), erlang:element(63, _record), erlang:element(64, _record), erlang:element(65, _record), erlang:element(66, _record), erlang:element(67, _record), erlang:element(68, _record), erlang:element(69, _record), erlang:element(70, _record), erlang:element(71, _record), erlang:element(72, _record), erlang:element(73, _record), erlang:element(74, _record), erlang:element(75, _record), erlang:element(76, _record), erlang:element(77, _record), erlang:element(78, _record), erlang:element(79, _record), erlang:element(80, _record), erlang:element(81, _record), erlang:element(82, _record), erlang:element(83, _record), erlang:element(84, _record), erlang:element(85, _record), erlang:element(86, _record), erlang:element(87, _record), erlang:element(88, _record), erlang:element(89, _record), erlang:element(90, _record), erlang:element(91, _record), erlang:element(92, _record), erlang:element(93, _record), erlang:element(94, _record), erlang:element(95, _record), erlang:element(96, _record), erlang:element(97, _record), erlang:element(98, _record), erlang:element(99, _record), erlang:element(100, _record), erlang:element(101, _record), erlang:element(102, _record), erlang:element(103, _record), erlang:element(104, _record), erlang:element(105, _record), erlang:element(106, _record), erlang:element(107, _record), erlang:element(108, _record), erlang:element(109, _record), erlang:element(110, _record), erlang:element(111, _record), erlang:element(112, _record), erlang:element(113, _record), erlang:element(114, _record), erlang:element(115, _record), erlang:element(116, _record), erlang:element(117, _record), erlang:element(118, _record), erlang:element(119, _record), erlang:element(120, _record), erlang:element(121, _record)}
    end,
    Query = {callback_query, ~"test_callback_query", From, {some, {message_maybe_inaccessible_message, Msg}}, none, ~"test_chat_instance", {some, Data}, none},
    Raw = begin
        _record@1 = telega@testing@factory:raw_update(Msg),
        {update, erlang:element(2, _record@1), none, erlang:element(4, _record@1), erlang:element(5, _record@1), erlang:element(6, _record@1), erlang:element(7, _record@1), erlang:element(8, _record@1), erlang:element(9, _record@1), erlang:element(10, _record@1), erlang:element(11, _record@1), erlang:element(12, _record@1), erlang:element(13, _record@1), erlang:element(14, _record@1), erlang:element(15, _record@1), {some, Query}, erlang:element(17, _record@1), erlang:element(18, _record@1), erlang:element(19, _record@1), erlang:element(20, _record@1), erlang:element(21, _record@1), erlang:element(22, _record@1), erlang:element(23, _record@1), erlang:element(24, _record@1), erlang:element(25, _record@1), erlang:element(26, _record@1), erlang:element(27, _record@1), erlang:element(28, _record@1), erlang:element(29, _record@1)}
    end,
    {callback_query_update, User_id, Chat_id, Query, Raw}.

-spec press_on_message(driver(any(), any(), any()), binary(), integer()) -> nil.
-doc(~" Deliver a press coming from a message other than the live one — a button
 on an outdated copy of the dialog.").
press_on_message(Driver, Data, Message_id) ->
    _pipe = callback_update_on_message(Data, erlang:element(6, Driver), erlang:element(5, Driver), Message_id),
    fun(_capture) ->
        resume_with_callback(Driver, Data, _capture)
    end(_pipe).

-spec send_text(driver(any(), any(), any()), binary()) -> nil.
-doc(~" Deliver a text message to the waiting dialog.").
send_text(Driver, Text) ->
    Ctx = context_for(Driver, telega@testing@factory:text_update_with(Text, erlang:element(6, Driver), erlang:element(5, Driver))),
    resume(Driver, Ctx, [{~"user_input", Text}, {~"__wait_result", telega@flow@instance:encode_text_wait_result(Text)}]).

-spec send_photo(driver(any(), any(), any()), list(binary())) -> nil.
-doc(~" Deliver a photo to the waiting dialog, the way the flow registry's photo
 auto-resume does.").
send_photo(Driver, File_ids) ->
    Joined = gleam@string:join(File_ids, ~","),
    Ctx = context_for(Driver, telega@testing@factory:photo_update_with(gleam@list:map(File_ids, fun(Id) ->
        telega@testing@factory:photo_size_with(Id)
    end), erlang:element(6, Driver), erlang:element(5, Driver))),
    resume(Driver, Ctx, [{~"__photo_file_ids", Joined}, {~"__wait_result", <<"photo:"/utf8, Joined/binary>>}]).

-spec text_client() -> {telega@client:telegram_client(), gleam@erlang@process:subject(telega@testing@mock:api_call())}.
-doc(~" Mock client for text-only dialogs: `answerCallbackQuery` → `true`,
 everything else → a valid `Message`.").
text_client() ->
    telega@testing@mock:routed_client([telega@testing@mock:route_with_response(~"answerCallbackQuery", telega@testing@mock:bool_response())]).

-spec media_client() -> {telega@client:telegram_client(), gleam@erlang@process:subject(telega@testing@mock:api_call())}.
-doc(~" Mock client for dialogs that recreate the live message (media windows,
 sub-dialogs): additionally answers `deleteMessage` with `true`.").
media_client() ->
    telega@testing@mock:routed_client([telega@testing@mock:route_with_response(~"answerCallbackQuery", telega@testing@mock:bool_response()), telega@testing@mock:route_with_response(~"deleteMessage", telega@testing@mock:bool_response())]).

