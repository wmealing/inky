-module(telega@media_group).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new/0, add_photo/3, add_video/3, add_audio/3, add_document/3, add_animation/3, build/1, validate_and_build/1, default_photo_options/0, default_video_options/0, default_audio_options/0, default_document_options/0, default_animation_options/0, photo_with_caption/2, video_with_caption/2, add_photo_file/3, add_photo_url/3, add_photo_with_caption/3, add_photo_url_with_caption/3, add_video_file/3, add_video_url/3, add_video_with_caption/3, add_video_url_with_caption/3, add_document_file/3, add_document_with_caption/3, add_audio_with_caption/3, send_with/3, send/3, attachments/1, requires_multipart/1, from_photo_urls/1, from_photos_with_captions/1, from_video_urls/1, count/1, is_empty/1, first/1, last/1]).
-export_type([media_group_builder/0, media_group_error/0, photo_options/0, video_options/0, audio_options/0, document_options/0, animation_options/0]).
-moduledoc(~" Media Group Builder module for creating and sending groups of photos, videos, documents, and audio files.

 This module provides a fluent builder API for constructing media groups (albums) that can be sent
 via the Telegram Bot API. Media groups allow you to send multiple media files as a single message,
 appearing as an album in the Telegram client.

 ## Features

 - **Builder Pattern**: Chain method calls to construct complex media groups
 - **Type Safety**: Validates media compatibility at compile time
 - **Flexible Input**: Supports URLs, file IDs, local files, and raw bytes
 - **Rich Formatting**: Add captions with HTML/Markdown formatting
 - **Validation**: Ensures media groups meet Telegram's requirements

 ## Telegram API Constraints

 - Media groups must contain 2-10 items
 - Documents and audio files can only be grouped with media of the same type
 - Photos and videos can be mixed in the same group
 - Only the first media item's caption is prominently displayed

 ## Examples

 ### Simple Photo Album
 ```gleam
 let album = media_group.new()
   |> media_group.add_photo_url(\"https://example.com/photo1.jpg\", None)
   |> media_group.add_photo_url_with_caption(
        \"https://example.com/photo2.jpg\",
        \"Beautiful sunset\"
      )
   |> media_group.validate_and_build()
 ```

 ### Mixed Media (Photos + Videos)
 ```gleam
 let mixed = media_group.new()
   |> media_group.add_photo_url(\"https://example.com/photo.jpg\", None)
   |> media_group.add_video_url_with_caption(
        \"https://example.com/video.mp4\",
        \"Amazing video\"
      )
   |> media_group.validate_and_build()
 ```

 ### Sending an Album
 ```gleam
 // URLs and file_ids go out as JSON; add one local file or byte array and
 // `send` switches the whole album to multipart automatically.
 let assert Ok(messages) =
   media_group.new()
   |> media_group.add_photo(file.from_bytes(bytes, \"cat.png\"), None)
   |> media_group.add_photo_url(\"https://example.com/dog.jpg\", None)
   |> media_group.send(client:, chat_id: \"12345\", group: _)
 ```

 ### Document Group
 ```gleam
 let docs = media_group.new()
   |> media_group.add_document(file.Url(\"https://example.com/doc1.pdf\"), None)
   |> media_group.add_document_with_caption(
        file.Url(\"https://example.com/doc2.pdf\"),
        \"Important document\"
      )
   |> media_group.validate_and_build()
 ```

 ## Error Handling

 The `validate_and_build` function returns a `Result` with possible errors:
 - `InvalidMediaCount`: Less than 2 or more than 10 items
 - `IncompatibleMediaTypes`: Mixing incompatible media types
 - `EmptyMediaGroup`: No media items added

 ## See Also

 - [Telegram Bot API - sendMediaGroup](https://core.telegram.org/bots/api#sendmediagroup)
 - [InputMedia types](https://core.telegram.org/bots/api#inputmedia)").

-type media_group_builder() :: {media_group_builder, list(telega@model@types:input_media()), list(telega@file:media_input())}.

-type media_group_error() :: {invalid_media_count, integer()} | incompatible_media_types | empty_media_group.

-type photo_options() :: {photo_options, gleam@option:option(binary()), gleam@option:option(binary()), gleam@option:option(list(telega@model@types:message_entity())), gleam@option:option(boolean()), gleam@option:option(boolean())}.

-type video_options() :: {video_options, gleam@option:option(binary()), gleam@option:option(binary()), gleam@option:option(list(telega@model@types:message_entity())), gleam@option:option(boolean()), gleam@option:option(boolean()), gleam@option:option(binary()), gleam@option:option(integer()), gleam@option:option(integer()), gleam@option:option(integer()), gleam@option:option(boolean())}.

-type audio_options() :: {audio_options, gleam@option:option(binary()), gleam@option:option(binary()), gleam@option:option(list(telega@model@types:message_entity())), gleam@option:option(integer()), gleam@option:option(binary()), gleam@option:option(binary()), gleam@option:option(binary())}.

-type document_options() :: {document_options, gleam@option:option(binary()), gleam@option:option(binary()), gleam@option:option(list(telega@model@types:message_entity())), gleam@option:option(boolean()), gleam@option:option(binary())}.

-type animation_options() :: {animation_options, gleam@option:option(binary()), gleam@option:option(binary()), gleam@option:option(list(telega@model@types:message_entity())), gleam@option:option(boolean()), gleam@option:option(boolean()), gleam@option:option(binary()), gleam@option:option(integer()), gleam@option:option(integer()), gleam@option:option(integer())}.

-spec new() -> media_group_builder().
-doc(~" Creates a new empty media group builder.

 This is the starting point for building a media group. Chain other methods
 to add media items, then call `validate_and_build()` to get the final result.").
new() ->
    {media_group_builder, [], []}.

-spec push(media_group_builder(), telega@file:media_input(), telega@model@types:input_media()) -> media_group_builder().
-doc(~" Append one item, remembering the input when it needs to be uploaded.").
push(Builder, Media, Item) ->
    {media_group_builder, lists:append(erlang:element(2, Builder), [Item]), case telega@file:requires_multipart(Media) of
        true ->
            lists:append(erlang:element(3, Builder), [Media]);

        false ->
            erlang:element(3, Builder)
    end}.

-spec add_photo(media_group_builder(), telega@file:media_input(), gleam@option:option(photo_options())) -> media_group_builder().
-doc(~" Adds a photo to the media group with optional formatting options.

 ## Parameters
 - `media`: The photo to add (URL, file ID, local file, or bytes)
 - `options`: Optional formatting settings (caption, parse mode, spoiler, etc.)

 ## Example
 ```gleam
 media_group.new()
 |> media_group.add_photo(
      file.Url(\"https://example.com/photo.jpg\"),
      Some(PhotoOptions(
        caption: Some(\"Beautiful landscape\"),
        parse_mode: Some(\"HTML\"),
        has_spoiler: Some(False),
        ..default_photo_options()
      ))
    )
 ```").
add_photo(Builder, Media, Options) ->
    Photo = case Options of
        none ->
            {input_media_photo, ~"photo", telega@file:to_json_value(Media), none, none, none, none, none};

        {some, Opts} ->
            {input_media_photo, ~"photo", telega@file:to_json_value(Media), erlang:element(2, Opts), erlang:element(3, Opts), erlang:element(4, Opts), erlang:element(5, Opts), erlang:element(6, Opts)}
    end,
    push(Builder, Media, {input_media_photo_input_media, Photo}).

-spec add_video(media_group_builder(), telega@file:media_input(), gleam@option:option(video_options())) -> media_group_builder().
-doc(~" Adds a video to the media group with optional formatting options.

 Videos can be mixed with photos in the same media group.

 ## Parameters
 - `media`: The video to add (URL, file ID, local file, or bytes)
 - `options`: Optional video settings (caption, dimensions, duration, etc.)").
add_video(Builder, Media, Options) ->
    Video = case Options of
        none ->
            {input_media_video, ~"video", telega@file:to_json_value(Media), none, none, none, none, none, none, none, none, none, none, none, none};

        {some, Opts} ->
            {input_media_video, ~"video", telega@file:to_json_value(Media), erlang:element(7, Opts), none, none, erlang:element(2, Opts), erlang:element(3, Opts), erlang:element(4, Opts), erlang:element(5, Opts), erlang:element(8, Opts), erlang:element(9, Opts), erlang:element(10, Opts), erlang:element(11, Opts), erlang:element(6, Opts)}
    end,
    push(Builder, Media, {input_media_video_input_media, Video}).

-spec add_audio(media_group_builder(), telega@file:media_input(), gleam@option:option(audio_options())) -> media_group_builder().
-doc(~" Adds an audio file to the media group").
add_audio(Builder, Media, Options) ->
    Audio = case Options of
        none ->
            {input_media_audio, ~"audio", telega@file:to_json_value(Media), none, none, none, none, none, none, none};

        {some, Opts} ->
            {input_media_audio, ~"audio", telega@file:to_json_value(Media), erlang:element(8, Opts), erlang:element(2, Opts), erlang:element(3, Opts), erlang:element(4, Opts), erlang:element(5, Opts), erlang:element(6, Opts), erlang:element(7, Opts)}
    end,
    push(Builder, Media, {input_media_audio_input_media, Audio}).

-spec add_document(media_group_builder(), telega@file:media_input(), gleam@option:option(document_options())) -> media_group_builder().
-doc(~" Adds a document to the media group").
add_document(Builder, Media, Options) ->
    Document = case Options of
        none ->
            {input_media_document, ~"document", telega@file:to_json_value(Media), none, none, none, none, none};

        {some, Opts} ->
            {input_media_document, ~"document", telega@file:to_json_value(Media), erlang:element(6, Opts), erlang:element(2, Opts), erlang:element(3, Opts), erlang:element(4, Opts), erlang:element(5, Opts)}
    end,
    push(Builder, Media, {input_media_document_input_media, Document}).

-spec add_animation(media_group_builder(), telega@file:media_input(), gleam@option:option(animation_options())) -> media_group_builder().
-doc(~" Adds an animation to the media group").
add_animation(Builder, Media, Options) ->
    Animation = case Options of
        none ->
            {input_media_animation, ~"animation", telega@file:to_json_value(Media), none, none, none, none, none, none, none, none, none};

        {some, Opts} ->
            {input_media_animation, ~"animation", telega@file:to_json_value(Media), erlang:element(7, Opts), erlang:element(2, Opts), erlang:element(3, Opts), erlang:element(4, Opts), erlang:element(5, Opts), erlang:element(8, Opts), erlang:element(9, Opts), erlang:element(10, Opts), erlang:element(6, Opts)}
    end,
    push(Builder, Media, {input_media_animation_input_media, Animation}).

-spec build(media_group_builder()) -> list(telega@model@types:input_media()).
-doc(~" Builds the media group and returns the list of InputMedia").
build(Builder) ->
    erlang:element(2, Builder).

-spec get_media_type(telega@model@types:input_media()) -> binary().
-doc(~" Gets the type of an InputMedia item").
get_media_type(Media) ->
    case Media of
        {input_media_photo_input_media, _} ->
            ~"photo";

        {input_media_video_input_media, _} ->
            ~"video";

        {input_media_audio_input_media, _} ->
            ~"audio";

        {input_media_document_input_media, _} ->
            ~"document";

        {input_media_animation_input_media, _} ->
            ~"animation";

        {input_media_live_photo_input_media, _} ->
            ~"live_photo";

        {input_media_location_input_media, _} ->
            ~"location";

        {input_media_sticker_input_media, _} ->
            ~"sticker";

        {input_media_venue_input_media, _} ->
            ~"venue"
    end.

-spec is_compatible_media_types(list(telega@model@types:input_media())) -> boolean().
-doc(~" Checks if media types in the group are compatible
 Photos and videos can be mixed, but audio and documents must be grouped separately").
is_compatible_media_types(Media) ->
    Types = gleam@list:map(Media, fun get_media_type/1),
    Unique_types = gleam@list:unique(Types),
    case Unique_types of
        [_] ->
            true;

        [~"photo", ~"video"] ->
            true;

        [~"video", ~"photo"] ->
            true;

        _ ->
            false
    end.

-spec validate_and_build(media_group_builder()) -> {ok, list(telega@model@types:input_media())} | {error, media_group_error()}.
-doc(~" Validates and builds the final media group.

 This function checks that the media group meets Telegram's requirements:
 - Contains 2-10 items
 - Uses compatible media types
 - Is not empty").
validate_and_build(Builder) ->
    Count = erlang:length(erlang:element(2, Builder)),
    case Count of
        0 ->
            {error, empty_media_group};

        1 ->
            {error, {invalid_media_count, Count}};

        N when N > 10 ->
            {error, {invalid_media_count, Count}};

        _ ->
            case is_compatible_media_types(erlang:element(2, Builder)) of
                true ->
                    {ok, erlang:element(2, Builder)};

                false ->
                    {error, incompatible_media_types}
            end
    end.

-spec default_photo_options() -> photo_options().
-doc(~" Helper function to create default photo options").
default_photo_options() ->
    {photo_options, none, none, none, none, none}.

-spec default_video_options() -> video_options().
-doc(~" Helper function to create default video options").
default_video_options() ->
    {video_options, none, none, none, none, none, none, none, none, none, none}.

-spec default_audio_options() -> audio_options().
-doc(~" Helper function to create default audio options").
default_audio_options() ->
    {audio_options, none, none, none, none, none, none, none}.

-spec default_document_options() -> document_options().
-doc(~" Helper function to create default document options").
default_document_options() ->
    {document_options, none, none, none, none, none}.

-spec default_animation_options() -> animation_options().
-doc(~" Helper function to create default animation options").
default_animation_options() ->
    {animation_options, none, none, none, none, none, none, none, none, none}.

-spec photo_with_caption(telega@file:media_input(), binary()) -> telega@model@types:input_media().
-doc(~" Creates a standalone photo InputMedia with a caption.

 Useful when you need to create a single photo for direct use
 without the builder pattern.").
photo_with_caption(Media, Caption) ->
    {input_media_photo_input_media, {input_media_photo, ~"photo", telega@file:to_json_value(Media), {some, Caption}, none, none, none, none}}.

-spec video_with_caption(telega@file:media_input(), binary()) -> telega@model@types:input_media().
-doc(~" Creates a video with caption").
video_with_caption(Media, Caption) ->
    {input_media_video_input_media, {input_media_video, ~"video", telega@file:to_json_value(Media), none, none, none, {some, Caption}, none, none, none, none, none, none, none, none}}.

-spec add_photo_file(media_group_builder(), binary(), gleam@option:option(photo_options())) -> media_group_builder().
-doc(~" Add a photo from a file path").
add_photo_file(Builder, Path, Options) ->
    add_photo(Builder, telega@file:from_file(Path), Options).

-spec add_photo_url(media_group_builder(), binary(), gleam@option:option(photo_options())) -> media_group_builder().
-doc(~" Convenience function to add a photo from a URL.

 This is a shorthand for `add_photo(builder, file.Url(url), options)`.").
add_photo_url(Builder, Url, Options) ->
    add_photo(Builder, {url, Url}, Options).

-spec add_photo_with_caption(media_group_builder(), telega@file:media_input(), binary()) -> media_group_builder().
-doc(~" Convenience function to add a photo with just a caption.

 Use this when you only need to set a caption without other formatting options.").
add_photo_with_caption(Builder, Media, Caption) ->
    add_photo(Builder, Media, {some, {photo_options, {some, Caption}, none, none, none, none}}).

-spec add_photo_url_with_caption(media_group_builder(), binary(), binary()) -> media_group_builder().
-doc(~" Convenience function to add a photo from URL with a caption.

 Combines URL input and caption setting in a single call.").
add_photo_url_with_caption(Builder, Url, Caption) ->
    add_photo_with_caption(Builder, {url, Url}, Caption).

-spec add_video_file(media_group_builder(), binary(), gleam@option:option(video_options())) -> media_group_builder().
-doc(~" Add a video from a file path").
add_video_file(Builder, Path, Options) ->
    add_video(Builder, telega@file:from_file(Path), Options).

-spec add_video_url(media_group_builder(), binary(), gleam@option:option(video_options())) -> media_group_builder().
-doc(~" Add a video from a URL").
add_video_url(Builder, Url, Options) ->
    add_video(Builder, {url, Url}, Options).

-spec add_video_with_caption(media_group_builder(), telega@file:media_input(), binary()) -> media_group_builder().
-doc(~" Add a video with caption (convenience function)").
add_video_with_caption(Builder, Media, Caption) ->
    add_video(Builder, Media, {some, {video_options, {some, Caption}, none, none, none, none, none, none, none, none, none}}).

-spec add_video_url_with_caption(media_group_builder(), binary(), binary()) -> media_group_builder().
-doc(~" Add a video URL with caption (convenience function)").
add_video_url_with_caption(Builder, Url, Caption) ->
    add_video_with_caption(Builder, {url, Url}, Caption).

-spec add_document_file(media_group_builder(), binary(), gleam@option:option(document_options())) -> media_group_builder().
-doc(~" Add a document from a file path").
add_document_file(Builder, Path, Options) ->
    add_document(Builder, telega@file:from_file(Path), Options).

-spec add_document_with_caption(media_group_builder(), telega@file:media_input(), binary()) -> media_group_builder().
-doc(~" Add a document with caption (convenience function)").
add_document_with_caption(Builder, Media, Caption) ->
    add_document(Builder, Media, {some, {document_options, {some, Caption}, none, none, none, none}}).

-spec add_audio_with_caption(media_group_builder(), telega@file:media_input(), binary()) -> media_group_builder().
-doc(~" Add an audio file with caption (convenience function)").
add_audio_with_caption(Builder, Media, Caption) ->
    add_audio(Builder, Media, {some, {audio_options, {some, Caption}, none, none, none, none, none, none}}).

-spec parameters(binary(), media_group_builder()) -> telega@model@types:send_media_group_parameters().
parameters(Chat_id, Group) ->
    {send_media_group_parameters, {str, Chat_id}, none, none, erlang:element(2, Group), none, none, none, none, none, none}.

-spec to_attachment(telega@file:media_input()) -> {ok, list(telega@api:attachment())} | {error, binary()}.
to_attachment(Input) ->
    case telega@file:to_multipart_file(Input) of
        {ok, {some, F}} ->
            {ok, [{attachment, erlang:element(2, F), erlang:element(3, F), gleam@option:unwrap(erlang:element(5, F), ~"application/octet-stream"), erlang:element(4, F)}]};

        {ok, none} ->
            {ok, []};

        {error, Err} ->
            {error, gleam@string:inspect(Err)}
    end.

-spec send_with(telega@client:telegram_client(), telega@model@types:send_media_group_parameters(), media_group_builder()) -> {ok, list(telega@model@types:message())} | {error, telega@error:telega_error()}.
-doc(~" `send` with the full `sendMediaGroup` parameter record — silent sends,
 topics, reply parameters. `parameters.media` is taken from `group`.").
send_with(Client, Parameters, Group) ->
    Parameters@1 = {send_media_group_parameters, erlang:element(2, Parameters), erlang:element(3, Parameters), erlang:element(4, Parameters), erlang:element(2, Group), erlang:element(6, Parameters), erlang:element(7, Parameters), erlang:element(8, Parameters), erlang:element(9, Parameters), erlang:element(10, Parameters), erlang:element(11, Parameters)},
    case erlang:element(3, Group) of
        [] ->
            telega@api:send_media_group(Client, Parameters@1);

        Attachments ->
            gleam@result:'try'(begin
                _pipe = gleam@list:try_map(Attachments, fun to_attachment/1),
                gleam@result:map_error(_pipe, fun(Err) ->
                    {fetch_error, <<"Failed to read album attachment: "/utf8, Err/binary>>}
                end)
            end, fun(Files) ->
                telega@api:send_media_group_files(Client, Parameters@1, lists:append(Files))
            end)
    end.

-spec send(telega@client:telegram_client(), binary(), media_group_builder()) -> {ok, list(telega@model@types:message())} | {error, telega@error:telega_error()}.
-doc(~" Send this album to `chat_id`, picking the transport it needs.

 A group of URLs and `file_id`s goes out as JSON; as soon as one item is a
 local file or raw bytes the whole album has to be `multipart/form-data`,
 with the bytes attached under the `attach://` names the JSON refers to.
 Local files are read here — that is the only IO this module does.").
send(Client, Chat_id, Group) ->
    send_with(Client, parameters(Chat_id, Group), Group).

-spec attachments(media_group_builder()) -> list(telega@file:media_input()).
-doc(~" The inputs in this group that have to be uploaded as multipart parts:
 local files and raw bytes. URLs and `file_id`s are not attachments.").
attachments(Builder) ->
    erlang:element(3, Builder).

-spec requires_multipart(media_group_builder()) -> boolean().
-doc(~" Whether this group has to go out as `multipart/form-data`.

 True as soon as one item is a local file or raw bytes — those are only
 referenced by `attach://` in the album JSON, and the bytes must ride along
 in the same request.").
requires_multipart(Builder) ->
    erlang:element(3, Builder) /= [].

-spec from_photo_urls(list(binary())) -> media_group_builder().
-doc(~" Creates a media group from a list of photo URLs.

 Convenient helper for quickly creating a photo album from URLs.").
from_photo_urls(Urls) ->
    gleam@list:fold(Urls, new(), fun(Builder, Url) ->
        add_photo_url(Builder, Url, none)
    end).

-spec from_photos_with_captions(list({binary(), binary()})) -> media_group_builder().
-doc(~" Creates a media group from a list of photo URLs with captions").
from_photos_with_captions(Photos) ->
    gleam@list:fold(Photos, new(), fun(Builder, Photo) ->
        {Url, Caption} = Photo,
        add_photo_url(Builder, Url, {some, {photo_options, {some, Caption}, none, none, none, none}})
    end).

-spec from_video_urls(list(binary())) -> media_group_builder().
-doc(~" Creates a media group from a list of video URLs").
from_video_urls(Urls) ->
    gleam@list:fold(Urls, new(), fun(Builder, Url) ->
        add_video_url(Builder, Url, none)
    end).

-spec count(media_group_builder()) -> integer().
-doc(~" Gets the count of media items in the builder.

 Useful for checking if you're within the 2-10 item limit.").
count(Builder) ->
    erlang:length(erlang:element(2, Builder)).

-spec is_empty(media_group_builder()) -> boolean().
-doc(~" Checks if the builder is empty").
is_empty(Builder) ->
    gleam@list:is_empty(erlang:element(2, Builder)).

-spec first(media_group_builder()) -> gleam@option:option(telega@model@types:input_media()).
-doc(~" Gets the first media item if it exists").
first(Builder) ->
    _pipe = gleam@list:first(erlang:element(2, Builder)),
    gleam@option:from_result(_pipe).

-spec last(media_group_builder()) -> gleam@option:option(telega@model@types:input_media()).
-doc(~" Gets the last media item if it exists").
last(Builder) ->
    _pipe = gleam@list:last(erlang:element(2, Builder)),
    gleam@option:from_result(_pipe).

