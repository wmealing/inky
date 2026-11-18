-module(telega@testing@factory).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([bot_user/0, user/0, user_with/2, chat/0, chat_with/2, message_with/3, message/1, raw_update_with/2, raw_update/1, text_update_with/3, text_update/1, command_with/2, command/1, command_update_with/4, command_update/1, photo_size_with/1, photo_size/0, audio_with/2, audio/0, video_with/2, video/0, voice_with/2, voice/0, photo_message/1, video_message/1, audio_message/1, voice_message/1, photo_update_with/3, photo_update/0, video_update_with/3, video_update/0, audio_update_with/3, audio_update/0, voice_update_with/3, voice_update/0, message_update_with/3, message_update/1, callback_query_update_with/3, callback_query_update/1, inline_query_update_with/2, inline_query_update/1]).
-moduledoc(~" Data factories for creating test instances of Telegram types.

 All functions return deterministic default values, making tests
 reproducible and easy to write. Use `_with` variants for customization.

 ```gleam
 import telega/testing/factory

 let update = factory.text_update(\"Hello\")
 let cmd = factory.command_update(\"start\")
 ```").

-spec bot_user() -> telega@model@types:user().
-doc(~" Creates a bot user with sensible defaults.").
bot_user() ->
    {user, 1000000, true, ~"TestBot", none, {some, ~"testbot"}, none, none, none, none, none, none, none, none, none, none, none, none, none}.

-spec user() -> telega@model@types:user().
-doc(~" Creates a regular (non-bot) user with sensible defaults.").
user() ->
    {user, 987654321, false, ~"TestUser", none, {some, ~"testuser"}, none, none, none, none, none, none, none, none, none, none, none, none, none}.

-spec user_with(integer(), binary()) -> telega@model@types:user().
-doc(~" Creates a user with custom id and first_name.").
user_with(Id, First_name) ->
    _record = user(),
    {user, Id, erlang:element(3, _record), First_name, erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record), erlang:element(12, _record), erlang:element(13, _record), erlang:element(14, _record), erlang:element(15, _record), erlang:element(16, _record), erlang:element(17, _record), erlang:element(18, _record), erlang:element(19, _record)}.

-spec chat() -> telega@model@types:chat().
-doc(~" Creates a private chat with sensible defaults.").
chat() ->
    {chat, 123456789, ~"private", none, none, {some, ~"TestUser"}, none, none, none}.

-spec chat_with(integer(), binary()) -> telega@model@types:chat().
-doc(~" Creates a chat with custom id and type.").
chat_with(Id, Type_) ->
    _record = chat(),
    {chat, Id, Type_, erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record)}.

-spec message_with(binary(), telega@model@types:user(), telega@model@types:chat()) -> telega@model@types:message().
-doc(~" Creates a message with custom text, from user, and chat.").
message_with(Text, From, Chat) ->
    {message, 1, none, none, {some, From}, none, none, none, none, none, none, 1640995200, none, none, Chat, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, {some, Text}, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none}.

-spec message(binary()) -> telega@model@types:message().
-doc(~" Creates a message with the given text, using default user and chat.").
message(Text) ->
    message_with(Text, user(), chat()).

-spec raw_update_with(telega@model@types:message(), integer()) -> telega@model@types:update().
-doc(~" Creates a raw `types.Update` with custom update_id.").
raw_update_with(Message, Update_id) ->
    {update, Update_id, {some, Message}, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none}.

-spec raw_update(telega@model@types:message()) -> telega@model@types:update().
-doc(~" Creates a raw `types.Update` wrapping a message.").
raw_update(Message) ->
    raw_update_with(Message, 1).

-spec text_update_with(binary(), integer(), integer()) -> telega@update:update().
-doc(~" Creates a typed `TextUpdate` with custom from_id and chat_id.").
text_update_with(Text, From_id, Chat_id) ->
    From = user_with(From_id, ~"TestUser"),
    Chat = chat_with(Chat_id, ~"private"),
    Msg = message_with(Text, From, Chat),
    {text_update, From_id, Chat_id, Text, Msg, raw_update(Msg)}.

-spec text_update(binary()) -> telega@update:update().
-doc(~" Creates a typed `TextUpdate` with default user/chat IDs.").
text_update(Text) ->
    text_update_with(Text, 987654321, 123456789).

-spec command_with(binary(), gleam@option:option(binary())) -> telega@update:command().
-doc(~" Creates a `Command` record with a payload.").
command_with(Cmd, Payload) ->
    {command, <<"/"/utf8, Cmd/binary>>, Cmd, Payload}.

-spec command(binary()) -> telega@update:command().
-doc(~" Creates a `Command` record.").
command(Cmd) ->
    command_with(Cmd, none).

-spec command_update_with(binary(), gleam@option:option(binary()), integer(), integer()) -> telega@update:update().
-doc(~" Creates a typed `CommandUpdate` with custom payload, from_id, and chat_id.").
command_update_with(Cmd, Payload, From_id, Chat_id) ->
    From = user_with(From_id, ~"TestUser"),
    Chat = chat_with(Chat_id, ~"private"),
    Msg = message_with(<<"/"/utf8, Cmd/binary>>, From, Chat),
    Command = command_with(Cmd, Payload),
    {command_update, From_id, Chat_id, Command, Msg, raw_update(Msg)}.

-spec command_update(binary()) -> telega@update:update().
-doc(~" Creates a typed `CommandUpdate` with default user/chat IDs.").
command_update(Cmd) ->
    command_update_with(Cmd, none, 987654321, 123456789).

-spec photo_size_with(binary()) -> telega@model@types:photo_size().
-doc(~" Creates a `PhotoSize` with a custom file_id.").
photo_size_with(File_id) ->
    {photo_size, File_id, <<File_id/binary, "_unique"/utf8>>, 640, 480, {some, 12345}}.

-spec photo_size() -> telega@model@types:photo_size().
-doc(~" Creates a `PhotoSize` with sensible defaults.").
photo_size() ->
    photo_size_with(~"test_photo").

-spec audio_with(binary(), integer()) -> telega@model@types:audio().
-doc(~" Creates an `Audio` with custom file_id and duration.").
audio_with(File_id, Duration) ->
    {audio, File_id, <<File_id/binary, "_unique"/utf8>>, Duration, none, none, none, {some, ~"audio/mpeg"}, none, none}.

-spec audio() -> telega@model@types:audio().
-doc(~" Creates an `Audio` with sensible defaults.").
audio() ->
    audio_with(~"test_audio", 30).

-spec video_with(binary(), integer()) -> telega@model@types:video().
-doc(~" Creates a `Video` with custom file_id and duration.").
video_with(File_id, Duration) ->
    {video, File_id, <<File_id/binary, "_unique"/utf8>>, 1280, 720, Duration, none, none, none, none, none, {some, ~"video/mp4"}, none}.

-spec video() -> telega@model@types:video().
-doc(~" Creates a `Video` with sensible defaults.").
video() ->
    video_with(~"test_video", 60).

-spec voice_with(binary(), integer()) -> telega@model@types:voice().
-doc(~" Creates a `Voice` with custom file_id and duration.").
voice_with(File_id, Duration) ->
    {voice, File_id, <<File_id/binary, "_unique"/utf8>>, Duration, {some, ~"audio/ogg"}, none}.

-spec voice() -> telega@model@types:voice().
-doc(~" Creates a `Voice` with sensible defaults.").
voice() ->
    voice_with(~"test_voice", 5).

-spec photo_message(list(telega@model@types:photo_size())) -> telega@model@types:message().
-doc(~" Creates a message with photos attached.").
photo_message(Photos) ->
    _record = message(~""),
    {message, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record), erlang:element(12, _record), erlang:element(13, _record), erlang:element(14, _record), erlang:element(15, _record), erlang:element(16, _record), erlang:element(17, _record), erlang:element(18, _record), erlang:element(19, _record), erlang:element(20, _record), erlang:element(21, _record), erlang:element(22, _record), erlang:element(23, _record), erlang:element(24, _record), erlang:element(25, _record), erlang:element(26, _record), erlang:element(27, _record), erlang:element(28, _record), erlang:element(29, _record), erlang:element(30, _record), erlang:element(31, _record), erlang:element(32, _record), erlang:element(33, _record), erlang:element(34, _record), none, erlang:element(36, _record), erlang:element(37, _record), erlang:element(38, _record), erlang:element(39, _record), erlang:element(40, _record), erlang:element(41, _record), erlang:element(42, _record), erlang:element(43, _record), erlang:element(44, _record), erlang:element(45, _record), {some, Photos}, erlang:element(47, _record), erlang:element(48, _record), erlang:element(49, _record), erlang:element(50, _record), erlang:element(51, _record), erlang:element(52, _record), erlang:element(53, _record), erlang:element(54, _record), erlang:element(55, _record), erlang:element(56, _record), erlang:element(57, _record), erlang:element(58, _record), erlang:element(59, _record), erlang:element(60, _record), erlang:element(61, _record), erlang:element(62, _record), erlang:element(63, _record), erlang:element(64, _record), erlang:element(65, _record), erlang:element(66, _record), erlang:element(67, _record), erlang:element(68, _record), erlang:element(69, _record), erlang:element(70, _record), erlang:element(71, _record), erlang:element(72, _record), erlang:element(73, _record), erlang:element(74, _record), erlang:element(75, _record), erlang:element(76, _record), erlang:element(77, _record), erlang:element(78, _record), erlang:element(79, _record), erlang:element(80, _record), erlang:element(81, _record), erlang:element(82, _record), erlang:element(83, _record), erlang:element(84, _record), erlang:element(85, _record), erlang:element(86, _record), erlang:element(87, _record), erlang:element(88, _record), erlang:element(89, _record), erlang:element(90, _record), erlang:element(91, _record), erlang:element(92, _record), erlang:element(93, _record), erlang:element(94, _record), erlang:element(95, _record), erlang:element(96, _record), erlang:element(97, _record), erlang:element(98, _record), erlang:element(99, _record), erlang:element(100, _record), erlang:element(101, _record), erlang:element(102, _record), erlang:element(103, _record), erlang:element(104, _record), erlang:element(105, _record), erlang:element(106, _record), erlang:element(107, _record), erlang:element(108, _record), erlang:element(109, _record), erlang:element(110, _record), erlang:element(111, _record), erlang:element(112, _record), erlang:element(113, _record), erlang:element(114, _record), erlang:element(115, _record), erlang:element(116, _record), erlang:element(117, _record), erlang:element(118, _record), erlang:element(119, _record), erlang:element(120, _record), erlang:element(121, _record)}.

-spec video_message(telega@model@types:video()) -> telega@model@types:message().
-doc(~" Creates a message with a video attached.").
video_message(Video) ->
    _record = message(~""),
    {message, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record), erlang:element(12, _record), erlang:element(13, _record), erlang:element(14, _record), erlang:element(15, _record), erlang:element(16, _record), erlang:element(17, _record), erlang:element(18, _record), erlang:element(19, _record), erlang:element(20, _record), erlang:element(21, _record), erlang:element(22, _record), erlang:element(23, _record), erlang:element(24, _record), erlang:element(25, _record), erlang:element(26, _record), erlang:element(27, _record), erlang:element(28, _record), erlang:element(29, _record), erlang:element(30, _record), erlang:element(31, _record), erlang:element(32, _record), erlang:element(33, _record), erlang:element(34, _record), none, erlang:element(36, _record), erlang:element(37, _record), erlang:element(38, _record), erlang:element(39, _record), erlang:element(40, _record), erlang:element(41, _record), erlang:element(42, _record), erlang:element(43, _record), erlang:element(44, _record), erlang:element(45, _record), erlang:element(46, _record), erlang:element(47, _record), erlang:element(48, _record), {some, Video}, erlang:element(50, _record), erlang:element(51, _record), erlang:element(52, _record), erlang:element(53, _record), erlang:element(54, _record), erlang:element(55, _record), erlang:element(56, _record), erlang:element(57, _record), erlang:element(58, _record), erlang:element(59, _record), erlang:element(60, _record), erlang:element(61, _record), erlang:element(62, _record), erlang:element(63, _record), erlang:element(64, _record), erlang:element(65, _record), erlang:element(66, _record), erlang:element(67, _record), erlang:element(68, _record), erlang:element(69, _record), erlang:element(70, _record), erlang:element(71, _record), erlang:element(72, _record), erlang:element(73, _record), erlang:element(74, _record), erlang:element(75, _record), erlang:element(76, _record), erlang:element(77, _record), erlang:element(78, _record), erlang:element(79, _record), erlang:element(80, _record), erlang:element(81, _record), erlang:element(82, _record), erlang:element(83, _record), erlang:element(84, _record), erlang:element(85, _record), erlang:element(86, _record), erlang:element(87, _record), erlang:element(88, _record), erlang:element(89, _record), erlang:element(90, _record), erlang:element(91, _record), erlang:element(92, _record), erlang:element(93, _record), erlang:element(94, _record), erlang:element(95, _record), erlang:element(96, _record), erlang:element(97, _record), erlang:element(98, _record), erlang:element(99, _record), erlang:element(100, _record), erlang:element(101, _record), erlang:element(102, _record), erlang:element(103, _record), erlang:element(104, _record), erlang:element(105, _record), erlang:element(106, _record), erlang:element(107, _record), erlang:element(108, _record), erlang:element(109, _record), erlang:element(110, _record), erlang:element(111, _record), erlang:element(112, _record), erlang:element(113, _record), erlang:element(114, _record), erlang:element(115, _record), erlang:element(116, _record), erlang:element(117, _record), erlang:element(118, _record), erlang:element(119, _record), erlang:element(120, _record), erlang:element(121, _record)}.

-spec audio_message(telega@model@types:audio()) -> telega@model@types:message().
-doc(~" Creates a message with audio attached.").
audio_message(Audio) ->
    _record = message(~""),
    {message, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record), erlang:element(12, _record), erlang:element(13, _record), erlang:element(14, _record), erlang:element(15, _record), erlang:element(16, _record), erlang:element(17, _record), erlang:element(18, _record), erlang:element(19, _record), erlang:element(20, _record), erlang:element(21, _record), erlang:element(22, _record), erlang:element(23, _record), erlang:element(24, _record), erlang:element(25, _record), erlang:element(26, _record), erlang:element(27, _record), erlang:element(28, _record), erlang:element(29, _record), erlang:element(30, _record), erlang:element(31, _record), erlang:element(32, _record), erlang:element(33, _record), erlang:element(34, _record), none, erlang:element(36, _record), erlang:element(37, _record), erlang:element(38, _record), erlang:element(39, _record), erlang:element(40, _record), erlang:element(41, _record), {some, Audio}, erlang:element(43, _record), erlang:element(44, _record), erlang:element(45, _record), erlang:element(46, _record), erlang:element(47, _record), erlang:element(48, _record), erlang:element(49, _record), erlang:element(50, _record), erlang:element(51, _record), erlang:element(52, _record), erlang:element(53, _record), erlang:element(54, _record), erlang:element(55, _record), erlang:element(56, _record), erlang:element(57, _record), erlang:element(58, _record), erlang:element(59, _record), erlang:element(60, _record), erlang:element(61, _record), erlang:element(62, _record), erlang:element(63, _record), erlang:element(64, _record), erlang:element(65, _record), erlang:element(66, _record), erlang:element(67, _record), erlang:element(68, _record), erlang:element(69, _record), erlang:element(70, _record), erlang:element(71, _record), erlang:element(72, _record), erlang:element(73, _record), erlang:element(74, _record), erlang:element(75, _record), erlang:element(76, _record), erlang:element(77, _record), erlang:element(78, _record), erlang:element(79, _record), erlang:element(80, _record), erlang:element(81, _record), erlang:element(82, _record), erlang:element(83, _record), erlang:element(84, _record), erlang:element(85, _record), erlang:element(86, _record), erlang:element(87, _record), erlang:element(88, _record), erlang:element(89, _record), erlang:element(90, _record), erlang:element(91, _record), erlang:element(92, _record), erlang:element(93, _record), erlang:element(94, _record), erlang:element(95, _record), erlang:element(96, _record), erlang:element(97, _record), erlang:element(98, _record), erlang:element(99, _record), erlang:element(100, _record), erlang:element(101, _record), erlang:element(102, _record), erlang:element(103, _record), erlang:element(104, _record), erlang:element(105, _record), erlang:element(106, _record), erlang:element(107, _record), erlang:element(108, _record), erlang:element(109, _record), erlang:element(110, _record), erlang:element(111, _record), erlang:element(112, _record), erlang:element(113, _record), erlang:element(114, _record), erlang:element(115, _record), erlang:element(116, _record), erlang:element(117, _record), erlang:element(118, _record), erlang:element(119, _record), erlang:element(120, _record), erlang:element(121, _record)}.

-spec voice_message(telega@model@types:voice()) -> telega@model@types:message().
-doc(~" Creates a message with a voice note attached.").
voice_message(Voice) ->
    _record = message(~""),
    {message, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record), erlang:element(12, _record), erlang:element(13, _record), erlang:element(14, _record), erlang:element(15, _record), erlang:element(16, _record), erlang:element(17, _record), erlang:element(18, _record), erlang:element(19, _record), erlang:element(20, _record), erlang:element(21, _record), erlang:element(22, _record), erlang:element(23, _record), erlang:element(24, _record), erlang:element(25, _record), erlang:element(26, _record), erlang:element(27, _record), erlang:element(28, _record), erlang:element(29, _record), erlang:element(30, _record), erlang:element(31, _record), erlang:element(32, _record), erlang:element(33, _record), erlang:element(34, _record), none, erlang:element(36, _record), erlang:element(37, _record), erlang:element(38, _record), erlang:element(39, _record), erlang:element(40, _record), erlang:element(41, _record), erlang:element(42, _record), erlang:element(43, _record), erlang:element(44, _record), erlang:element(45, _record), erlang:element(46, _record), erlang:element(47, _record), erlang:element(48, _record), erlang:element(49, _record), erlang:element(50, _record), {some, Voice}, erlang:element(52, _record), erlang:element(53, _record), erlang:element(54, _record), erlang:element(55, _record), erlang:element(56, _record), erlang:element(57, _record), erlang:element(58, _record), erlang:element(59, _record), erlang:element(60, _record), erlang:element(61, _record), erlang:element(62, _record), erlang:element(63, _record), erlang:element(64, _record), erlang:element(65, _record), erlang:element(66, _record), erlang:element(67, _record), erlang:element(68, _record), erlang:element(69, _record), erlang:element(70, _record), erlang:element(71, _record), erlang:element(72, _record), erlang:element(73, _record), erlang:element(74, _record), erlang:element(75, _record), erlang:element(76, _record), erlang:element(77, _record), erlang:element(78, _record), erlang:element(79, _record), erlang:element(80, _record), erlang:element(81, _record), erlang:element(82, _record), erlang:element(83, _record), erlang:element(84, _record), erlang:element(85, _record), erlang:element(86, _record), erlang:element(87, _record), erlang:element(88, _record), erlang:element(89, _record), erlang:element(90, _record), erlang:element(91, _record), erlang:element(92, _record), erlang:element(93, _record), erlang:element(94, _record), erlang:element(95, _record), erlang:element(96, _record), erlang:element(97, _record), erlang:element(98, _record), erlang:element(99, _record), erlang:element(100, _record), erlang:element(101, _record), erlang:element(102, _record), erlang:element(103, _record), erlang:element(104, _record), erlang:element(105, _record), erlang:element(106, _record), erlang:element(107, _record), erlang:element(108, _record), erlang:element(109, _record), erlang:element(110, _record), erlang:element(111, _record), erlang:element(112, _record), erlang:element(113, _record), erlang:element(114, _record), erlang:element(115, _record), erlang:element(116, _record), erlang:element(117, _record), erlang:element(118, _record), erlang:element(119, _record), erlang:element(120, _record), erlang:element(121, _record)}.

-spec photo_update_with(list(telega@model@types:photo_size()), integer(), integer()) -> telega@update:update().
-doc(~" Creates a typed `PhotoUpdate` with custom photos, from_id, and chat_id.").
photo_update_with(Photos, From_id, Chat_id) ->
    From = user_with(From_id, ~"TestUser"),
    Chat = chat_with(Chat_id, ~"private"),
    Msg = begin
        _record = message_with(~"", From, Chat),
        {message, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record), erlang:element(12, _record), erlang:element(13, _record), erlang:element(14, _record), erlang:element(15, _record), erlang:element(16, _record), erlang:element(17, _record), erlang:element(18, _record), erlang:element(19, _record), erlang:element(20, _record), erlang:element(21, _record), erlang:element(22, _record), erlang:element(23, _record), erlang:element(24, _record), erlang:element(25, _record), erlang:element(26, _record), erlang:element(27, _record), erlang:element(28, _record), erlang:element(29, _record), erlang:element(30, _record), erlang:element(31, _record), erlang:element(32, _record), erlang:element(33, _record), erlang:element(34, _record), none, erlang:element(36, _record), erlang:element(37, _record), erlang:element(38, _record), erlang:element(39, _record), erlang:element(40, _record), erlang:element(41, _record), erlang:element(42, _record), erlang:element(43, _record), erlang:element(44, _record), erlang:element(45, _record), {some, Photos}, erlang:element(47, _record), erlang:element(48, _record), erlang:element(49, _record), erlang:element(50, _record), erlang:element(51, _record), erlang:element(52, _record), erlang:element(53, _record), erlang:element(54, _record), erlang:element(55, _record), erlang:element(56, _record), erlang:element(57, _record), erlang:element(58, _record), erlang:element(59, _record), erlang:element(60, _record), erlang:element(61, _record), erlang:element(62, _record), erlang:element(63, _record), erlang:element(64, _record), erlang:element(65, _record), erlang:element(66, _record), erlang:element(67, _record), erlang:element(68, _record), erlang:element(69, _record), erlang:element(70, _record), erlang:element(71, _record), erlang:element(72, _record), erlang:element(73, _record), erlang:element(74, _record), erlang:element(75, _record), erlang:element(76, _record), erlang:element(77, _record), erlang:element(78, _record), erlang:element(79, _record), erlang:element(80, _record), erlang:element(81, _record), erlang:element(82, _record), erlang:element(83, _record), erlang:element(84, _record), erlang:element(85, _record), erlang:element(86, _record), erlang:element(87, _record), erlang:element(88, _record), erlang:element(89, _record), erlang:element(90, _record), erlang:element(91, _record), erlang:element(92, _record), erlang:element(93, _record), erlang:element(94, _record), erlang:element(95, _record), erlang:element(96, _record), erlang:element(97, _record), erlang:element(98, _record), erlang:element(99, _record), erlang:element(100, _record), erlang:element(101, _record), erlang:element(102, _record), erlang:element(103, _record), erlang:element(104, _record), erlang:element(105, _record), erlang:element(106, _record), erlang:element(107, _record), erlang:element(108, _record), erlang:element(109, _record), erlang:element(110, _record), erlang:element(111, _record), erlang:element(112, _record), erlang:element(113, _record), erlang:element(114, _record), erlang:element(115, _record), erlang:element(116, _record), erlang:element(117, _record), erlang:element(118, _record), erlang:element(119, _record), erlang:element(120, _record), erlang:element(121, _record)}
    end,
    {photo_update, From_id, Chat_id, Photos, Msg, raw_update(Msg)}.

-spec photo_update() -> telega@update:update().
-doc(~" Creates a typed `PhotoUpdate` with default user/chat IDs.").
photo_update() ->
    photo_update_with([photo_size()], 987654321, 123456789).

-spec video_update_with(telega@model@types:video(), integer(), integer()) -> telega@update:update().
-doc(~" Creates a typed `VideoUpdate` with custom video, from_id, and chat_id.").
video_update_with(Video, From_id, Chat_id) ->
    From = user_with(From_id, ~"TestUser"),
    Chat = chat_with(Chat_id, ~"private"),
    Msg = begin
        _record = message_with(~"", From, Chat),
        {message, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record), erlang:element(12, _record), erlang:element(13, _record), erlang:element(14, _record), erlang:element(15, _record), erlang:element(16, _record), erlang:element(17, _record), erlang:element(18, _record), erlang:element(19, _record), erlang:element(20, _record), erlang:element(21, _record), erlang:element(22, _record), erlang:element(23, _record), erlang:element(24, _record), erlang:element(25, _record), erlang:element(26, _record), erlang:element(27, _record), erlang:element(28, _record), erlang:element(29, _record), erlang:element(30, _record), erlang:element(31, _record), erlang:element(32, _record), erlang:element(33, _record), erlang:element(34, _record), none, erlang:element(36, _record), erlang:element(37, _record), erlang:element(38, _record), erlang:element(39, _record), erlang:element(40, _record), erlang:element(41, _record), erlang:element(42, _record), erlang:element(43, _record), erlang:element(44, _record), erlang:element(45, _record), erlang:element(46, _record), erlang:element(47, _record), erlang:element(48, _record), {some, Video}, erlang:element(50, _record), erlang:element(51, _record), erlang:element(52, _record), erlang:element(53, _record), erlang:element(54, _record), erlang:element(55, _record), erlang:element(56, _record), erlang:element(57, _record), erlang:element(58, _record), erlang:element(59, _record), erlang:element(60, _record), erlang:element(61, _record), erlang:element(62, _record), erlang:element(63, _record), erlang:element(64, _record), erlang:element(65, _record), erlang:element(66, _record), erlang:element(67, _record), erlang:element(68, _record), erlang:element(69, _record), erlang:element(70, _record), erlang:element(71, _record), erlang:element(72, _record), erlang:element(73, _record), erlang:element(74, _record), erlang:element(75, _record), erlang:element(76, _record), erlang:element(77, _record), erlang:element(78, _record), erlang:element(79, _record), erlang:element(80, _record), erlang:element(81, _record), erlang:element(82, _record), erlang:element(83, _record), erlang:element(84, _record), erlang:element(85, _record), erlang:element(86, _record), erlang:element(87, _record), erlang:element(88, _record), erlang:element(89, _record), erlang:element(90, _record), erlang:element(91, _record), erlang:element(92, _record), erlang:element(93, _record), erlang:element(94, _record), erlang:element(95, _record), erlang:element(96, _record), erlang:element(97, _record), erlang:element(98, _record), erlang:element(99, _record), erlang:element(100, _record), erlang:element(101, _record), erlang:element(102, _record), erlang:element(103, _record), erlang:element(104, _record), erlang:element(105, _record), erlang:element(106, _record), erlang:element(107, _record), erlang:element(108, _record), erlang:element(109, _record), erlang:element(110, _record), erlang:element(111, _record), erlang:element(112, _record), erlang:element(113, _record), erlang:element(114, _record), erlang:element(115, _record), erlang:element(116, _record), erlang:element(117, _record), erlang:element(118, _record), erlang:element(119, _record), erlang:element(120, _record), erlang:element(121, _record)}
    end,
    {video_update, From_id, Chat_id, Video, Msg, raw_update(Msg)}.

-spec video_update() -> telega@update:update().
-doc(~" Creates a typed `VideoUpdate` with default user/chat IDs.").
video_update() ->
    video_update_with(video(), 987654321, 123456789).

-spec audio_update_with(telega@model@types:audio(), integer(), integer()) -> telega@update:update().
-doc(~" Creates a typed `AudioUpdate` with custom audio, from_id, and chat_id.").
audio_update_with(Audio, From_id, Chat_id) ->
    From = user_with(From_id, ~"TestUser"),
    Chat = chat_with(Chat_id, ~"private"),
    Msg = begin
        _record = message_with(~"", From, Chat),
        {message, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record), erlang:element(12, _record), erlang:element(13, _record), erlang:element(14, _record), erlang:element(15, _record), erlang:element(16, _record), erlang:element(17, _record), erlang:element(18, _record), erlang:element(19, _record), erlang:element(20, _record), erlang:element(21, _record), erlang:element(22, _record), erlang:element(23, _record), erlang:element(24, _record), erlang:element(25, _record), erlang:element(26, _record), erlang:element(27, _record), erlang:element(28, _record), erlang:element(29, _record), erlang:element(30, _record), erlang:element(31, _record), erlang:element(32, _record), erlang:element(33, _record), erlang:element(34, _record), none, erlang:element(36, _record), erlang:element(37, _record), erlang:element(38, _record), erlang:element(39, _record), erlang:element(40, _record), erlang:element(41, _record), {some, Audio}, erlang:element(43, _record), erlang:element(44, _record), erlang:element(45, _record), erlang:element(46, _record), erlang:element(47, _record), erlang:element(48, _record), erlang:element(49, _record), erlang:element(50, _record), erlang:element(51, _record), erlang:element(52, _record), erlang:element(53, _record), erlang:element(54, _record), erlang:element(55, _record), erlang:element(56, _record), erlang:element(57, _record), erlang:element(58, _record), erlang:element(59, _record), erlang:element(60, _record), erlang:element(61, _record), erlang:element(62, _record), erlang:element(63, _record), erlang:element(64, _record), erlang:element(65, _record), erlang:element(66, _record), erlang:element(67, _record), erlang:element(68, _record), erlang:element(69, _record), erlang:element(70, _record), erlang:element(71, _record), erlang:element(72, _record), erlang:element(73, _record), erlang:element(74, _record), erlang:element(75, _record), erlang:element(76, _record), erlang:element(77, _record), erlang:element(78, _record), erlang:element(79, _record), erlang:element(80, _record), erlang:element(81, _record), erlang:element(82, _record), erlang:element(83, _record), erlang:element(84, _record), erlang:element(85, _record), erlang:element(86, _record), erlang:element(87, _record), erlang:element(88, _record), erlang:element(89, _record), erlang:element(90, _record), erlang:element(91, _record), erlang:element(92, _record), erlang:element(93, _record), erlang:element(94, _record), erlang:element(95, _record), erlang:element(96, _record), erlang:element(97, _record), erlang:element(98, _record), erlang:element(99, _record), erlang:element(100, _record), erlang:element(101, _record), erlang:element(102, _record), erlang:element(103, _record), erlang:element(104, _record), erlang:element(105, _record), erlang:element(106, _record), erlang:element(107, _record), erlang:element(108, _record), erlang:element(109, _record), erlang:element(110, _record), erlang:element(111, _record), erlang:element(112, _record), erlang:element(113, _record), erlang:element(114, _record), erlang:element(115, _record), erlang:element(116, _record), erlang:element(117, _record), erlang:element(118, _record), erlang:element(119, _record), erlang:element(120, _record), erlang:element(121, _record)}
    end,
    {audio_update, From_id, Chat_id, Audio, Msg, raw_update(Msg)}.

-spec audio_update() -> telega@update:update().
-doc(~" Creates a typed `AudioUpdate` with default user/chat IDs.").
audio_update() ->
    audio_update_with(audio(), 987654321, 123456789).

-spec voice_update_with(telega@model@types:voice(), integer(), integer()) -> telega@update:update().
-doc(~" Creates a typed `VoiceUpdate` with custom voice, from_id, and chat_id.").
voice_update_with(Voice, From_id, Chat_id) ->
    From = user_with(From_id, ~"TestUser"),
    Chat = chat_with(Chat_id, ~"private"),
    Msg = begin
        _record = message_with(~"", From, Chat),
        {message, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record), erlang:element(12, _record), erlang:element(13, _record), erlang:element(14, _record), erlang:element(15, _record), erlang:element(16, _record), erlang:element(17, _record), erlang:element(18, _record), erlang:element(19, _record), erlang:element(20, _record), erlang:element(21, _record), erlang:element(22, _record), erlang:element(23, _record), erlang:element(24, _record), erlang:element(25, _record), erlang:element(26, _record), erlang:element(27, _record), erlang:element(28, _record), erlang:element(29, _record), erlang:element(30, _record), erlang:element(31, _record), erlang:element(32, _record), erlang:element(33, _record), erlang:element(34, _record), none, erlang:element(36, _record), erlang:element(37, _record), erlang:element(38, _record), erlang:element(39, _record), erlang:element(40, _record), erlang:element(41, _record), erlang:element(42, _record), erlang:element(43, _record), erlang:element(44, _record), erlang:element(45, _record), erlang:element(46, _record), erlang:element(47, _record), erlang:element(48, _record), erlang:element(49, _record), erlang:element(50, _record), {some, Voice}, erlang:element(52, _record), erlang:element(53, _record), erlang:element(54, _record), erlang:element(55, _record), erlang:element(56, _record), erlang:element(57, _record), erlang:element(58, _record), erlang:element(59, _record), erlang:element(60, _record), erlang:element(61, _record), erlang:element(62, _record), erlang:element(63, _record), erlang:element(64, _record), erlang:element(65, _record), erlang:element(66, _record), erlang:element(67, _record), erlang:element(68, _record), erlang:element(69, _record), erlang:element(70, _record), erlang:element(71, _record), erlang:element(72, _record), erlang:element(73, _record), erlang:element(74, _record), erlang:element(75, _record), erlang:element(76, _record), erlang:element(77, _record), erlang:element(78, _record), erlang:element(79, _record), erlang:element(80, _record), erlang:element(81, _record), erlang:element(82, _record), erlang:element(83, _record), erlang:element(84, _record), erlang:element(85, _record), erlang:element(86, _record), erlang:element(87, _record), erlang:element(88, _record), erlang:element(89, _record), erlang:element(90, _record), erlang:element(91, _record), erlang:element(92, _record), erlang:element(93, _record), erlang:element(94, _record), erlang:element(95, _record), erlang:element(96, _record), erlang:element(97, _record), erlang:element(98, _record), erlang:element(99, _record), erlang:element(100, _record), erlang:element(101, _record), erlang:element(102, _record), erlang:element(103, _record), erlang:element(104, _record), erlang:element(105, _record), erlang:element(106, _record), erlang:element(107, _record), erlang:element(108, _record), erlang:element(109, _record), erlang:element(110, _record), erlang:element(111, _record), erlang:element(112, _record), erlang:element(113, _record), erlang:element(114, _record), erlang:element(115, _record), erlang:element(116, _record), erlang:element(117, _record), erlang:element(118, _record), erlang:element(119, _record), erlang:element(120, _record), erlang:element(121, _record)}
    end,
    {voice_update, From_id, Chat_id, Voice, Msg, raw_update(Msg)}.

-spec voice_update() -> telega@update:update().
-doc(~" Creates a typed `VoiceUpdate` with default user/chat IDs.").
voice_update() ->
    voice_update_with(voice(), 987654321, 123456789).

-spec message_update_with(telega@model@types:message(), integer(), integer()) -> telega@update:update().
-doc(~" Creates a typed `MessageUpdate` with custom from_id and chat_id.").
message_update_with(Message, From_id, Chat_id) ->
    {message_update, From_id, Chat_id, Message, raw_update(Message)}.

-spec message_update(telega@model@types:message()) -> telega@update:update().
-doc(~" Creates a typed `MessageUpdate` with default user/chat IDs.").
message_update(Message) ->
    message_update_with(Message, 987654321, 123456789).

-spec callback_query_update_with(binary(), integer(), integer()) -> telega@update:update().
-doc(~" Creates a typed `CallbackQueryUpdate` with custom from_id and chat_id.").
callback_query_update_with(Data, From_id, Chat_id) ->
    From = user_with(From_id, ~"TestUser"),
    Chat = chat_with(Chat_id, ~"private"),
    Msg = message_with(~"", From, Chat),
    Query = {callback_query, ~"test_callback_query", From, {some, {message_maybe_inaccessible_message, Msg}}, none, ~"test_chat_instance", {some, Data}, none},
    Raw = begin
        _record = raw_update(Msg),
        {update, erlang:element(2, _record), none, erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record), erlang:element(12, _record), erlang:element(13, _record), erlang:element(14, _record), erlang:element(15, _record), {some, Query}, erlang:element(17, _record), erlang:element(18, _record), erlang:element(19, _record), erlang:element(20, _record), erlang:element(21, _record), erlang:element(22, _record), erlang:element(23, _record), erlang:element(24, _record), erlang:element(25, _record), erlang:element(26, _record), erlang:element(27, _record), erlang:element(28, _record), erlang:element(29, _record)}
    end,
    {callback_query_update, From_id, Chat_id, Query, Raw}.

-spec callback_query_update(binary()) -> telega@update:update().
-doc(~" Creates a typed `CallbackQueryUpdate` with default user/chat IDs.").
callback_query_update(Data) ->
    callback_query_update_with(Data, 987654321, 123456789).

-spec inline_query_update_with(binary(), integer()) -> telega@update:update().
-doc(~" Creates a typed `InlineQueryUpdate` with a custom sender.").
inline_query_update_with(Query, From_id) ->
    From = user_with(From_id, ~"TestUser"),
    Inline_query = {inline_query, ~"test_inline_query", From, Query, ~"", none, none},
    Raw = begin
        _record = raw_update(message(~"")),
        {update, erlang:element(2, _record), none, erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record), erlang:element(12, _record), erlang:element(13, _record), {some, Inline_query}, erlang:element(15, _record), erlang:element(16, _record), erlang:element(17, _record), erlang:element(18, _record), erlang:element(19, _record), erlang:element(20, _record), erlang:element(21, _record), erlang:element(22, _record), erlang:element(23, _record), erlang:element(24, _record), erlang:element(25, _record), erlang:element(26, _record), erlang:element(27, _record), erlang:element(28, _record), erlang:element(29, _record)}
    end,
    {inline_query_update, From_id, From_id, Inline_query, Raw}.

-spec inline_query_update(binary()) -> telega@update:update().
-doc(~" Creates a typed `InlineQueryUpdate`. Inline queries happen in no chat, so
 `chat_id` mirrors the sender the way `update` keys them.").
inline_query_update(Query) ->
    inline_query_update_with(Query, 987654321).

