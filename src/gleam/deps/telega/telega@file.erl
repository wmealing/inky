-module(telega@file).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([from_string/1, from_file/1, from_file_with_name/2, from_bytes/2, read_file/1, to_json_value/1, requires_multipart/1, get_attach_name/1, to_multipart_file/1, file_url/2, download_by_path/2, download_file/2, download_to_file/3, get_file_info/2]).
-export_type([media_input/0, multipart_file/0]).
-moduledoc(~" File handling utilities for Telegram Bot API
 Provides types and functions for working with files in media uploads").

-type media_input() :: {url, binary()} | {file_id, binary()} | {local_file, binary(), binary()} | {bytes, bitstring(), binary(), binary()}.

-type multipart_file() :: {multipart_file, binary(), binary(), bitstring(), gleam@option:option(binary())}.

-spec from_string(binary()) -> media_input().
-doc(~" Creates a MediaInput from a string that could be URL or file ID").
from_string(Value) ->
    case {gleam_stdlib:string_starts_with(Value, ~"http://"), gleam_stdlib:string_starts_with(Value, ~"https://")} of
        {true, _} ->
            {url, Value};

        {_, true} ->
            {url, Value};

        {_, _} ->
            {file_id, Value}
    end.

-spec from_file(binary()) -> media_input().
-doc(~" Creates a MediaInput from a local file path").
from_file(Path) ->
    Attach_name = <<"file_"/utf8, (gleam@string:replace(Path, ~"/", ~"_"))/binary>>,
    {local_file, Path, Attach_name}.

-spec from_file_with_name(binary(), binary()) -> media_input().
-doc(~" Creates a MediaInput from a local file path with custom attach name").
from_file_with_name(Path, Attach_name) ->
    {local_file, Path, Attach_name}.

-spec from_bytes(bitstring(), binary()) -> media_input().
-doc(~" Creates a MediaInput from bytes").
from_bytes(Data, Filename) ->
    Attach_name = <<"bytes_"/utf8, Filename/binary>>,
    {bytes, Data, Filename, Attach_name}.

-spec read_file(binary()) -> {ok, media_input()} | {error, simplifile:file_error()}.
-doc(~" Reads a file and creates a MediaInput with its contents").
read_file(Path) ->
    gleam@result:'try'(simplifile_erl:read_bits(Path), fun(Data) ->
        Filename = case gleam@string:split(Path, ~"/") of
            [] ->
                ~"file";

            Parts ->
                case gleam@list:last(Parts) of
                    {ok, Name} ->
                        Name;

                    {error, _} ->
                        ~"file"
                end
        end,
        {ok, from_bytes(Data, Filename)}
    end).

-spec to_json_value(media_input()) -> binary().
-doc(~" Gets the string representation for JSON encoding
 For local files and bytes, returns the attach:// reference").
to_json_value(Input) ->
    case Input of
        {url, Url} ->
            Url;

        {file_id, Id} ->
            Id;

        {local_file, _, Attach_name} ->
            <<"attach://"/utf8, Attach_name/binary>>;

        {bytes, _, _, Attach_name@1} ->
            <<"attach://"/utf8, Attach_name@1/binary>>
    end.

-spec requires_multipart(media_input()) -> boolean().
-doc(~" Checks if this MediaInput requires multipart upload").
requires_multipart(Input) ->
    case Input of
        {local_file, _, _} ->
            true;

        {bytes, _, _, _} ->
            true;

        {url, _} ->
            false;

        {file_id, _} ->
            false
    end.

-spec get_attach_name(media_input()) -> gleam@option:option(binary()).
-doc(~" Gets the attach name if this is a local file or bytes").
get_attach_name(Input) ->
    case Input of
        {local_file, _, Name} ->
            {some, Name};

        {bytes, _, _, Name} ->
            {some, Name};

        _ ->
            none
    end.

-spec detect_mime_type(binary()) -> gleam@option:option(binary()).
-doc(~" Simple MIME type detection based on file extension").
detect_mime_type(Filename) ->
    Extension = case gleam@string:split(Filename, ~".") of
        [] ->
            ~"";

        Parts ->
            case gleam@list:last(Parts) of
                {ok, Ext} ->
                    string:lowercase(Ext);

                {error, _} ->
                    ~""
            end
    end,
    case Extension of
        ~"jpg" ->
            {some, ~"image/jpeg"};

        ~"jpeg" ->
            {some, ~"image/jpeg"};

        ~"png" ->
            {some, ~"image/png"};

        ~"gif" ->
            {some, ~"image/gif"};

        ~"webp" ->
            {some, ~"image/webp"};

        ~"mp4" ->
            {some, ~"video/mp4"};

        ~"avi" ->
            {some, ~"video/x-msvideo"};

        ~"mkv" ->
            {some, ~"video/x-matroska"};

        ~"webm" ->
            {some, ~"video/webm"};

        ~"mp3" ->
            {some, ~"audio/mpeg"};

        ~"ogg" ->
            {some, ~"audio/ogg"};

        ~"wav" ->
            {some, ~"audio/wav"};

        ~"pdf" ->
            {some, ~"application/pdf"};

        ~"zip" ->
            {some, ~"application/zip"};

        ~"json" ->
            {some, ~"application/json"};

        ~"xml" ->
            {some, ~"application/xml"};

        _ ->
            none
    end.

-spec to_multipart_file(media_input()) -> {ok, gleam@option:option(multipart_file())} | {error, simplifile:file_error()}.
-doc(~" Converts MediaInput to MultipartFile for upload").
to_multipart_file(Input) ->
    case Input of
        {url, _} ->
            {ok, none};

        {file_id, _} ->
            {ok, none};

        {local_file, Path, Attach_name} ->
            gleam@result:'try'(simplifile_erl:read_bits(Path), fun(Content) ->
                Filename = case gleam@string:split(Path, ~"/") of
                    [] ->
                        ~"file";

                    Parts ->
                        case gleam@list:last(Parts) of
                            {ok, Name} ->
                                Name;

                            {error, _} ->
                                ~"file"
                        end
                end,
                {ok, {some, {multipart_file, Attach_name, Filename, Content, detect_mime_type(Filename)}}}
            end);

        {bytes, Data, Filename, Attach_name@1} ->
            {ok, {some, {multipart_file, Attach_name@1, Filename, Data, detect_mime_type(Filename)}}}
    end.

-spec file_url(telega@client:telegram_client(), binary()) -> binary().
-doc(~" Builds the full download URL for a `file_path` returned by `getFile`.

 The URL embeds the bot token, so it is a secret: do not log it or hand it
 to a user.").
file_url(Client, File_path) ->
    Api_url = telega@client:get_api_url(Client),
    Base_url = case Api_url of
        ~"https://api.telegram.org/bot" ->
            ~"https://api.telegram.org/file";

        Custom ->
            case gleam_stdlib:string_ends_with(Custom, ~"/bot") of
                true ->
                    <<(gleam@string:drop_end(Custom, 4))/binary, "/file"/utf8>>;

                false ->
                    <<Custom/binary, "/file"/utf8>>
            end
    end,
    <<<<<<<<Base_url/binary, "/bot"/utf8>>/binary, (telega@client:get_token(Client))/binary>>/binary, "/"/utf8>>/binary, File_path/binary>>.

-spec download_by_path(telega@client:telegram_client(), binary()) -> {ok, bitstring()} | {error, binary()}.
-doc(~" Downloads a file using its file_path from the File object.

 Requires a `FetchBitsClient` to be configured on the client
 (via `client.set_fetch_bits_client`). Adapter packages like
 `telega_httpc` configure this automatically.").
download_by_path(Client, File_path) ->
    Url = file_url(Client, File_path),
    Safe_url = telega@client:redact_token(Client, Url),
    gleam@result:'try'(case telega@client:get_fetch_bits_client(Client) of
        {some, F} ->
            {ok, F};

        none ->
            {error, ~"No FetchBitsClient configured. Use client.set_fetch_bits_client or an adapter like telega_httpc that provides one."}
    end, fun(Fetch_bits) ->
        gleam@result:'try'(begin
            _pipe = gleam@http@request:to(Url),
            gleam@result:map_error(_pipe, fun(_) ->
                <<"Failed to build request for: "/utf8, Safe_url/binary>>
            end)
        end, fun(Req) ->
            Bits_req = gleam@http@request:set_body(Req, <<>>),
            gleam@result:'try'(begin
                _pipe@1 = Fetch_bits(Bits_req),
                gleam@result:map_error(_pipe@1, fun(E) ->
                    <<<<<<"Failed to download file from: "/utf8, Safe_url/binary>>/binary, " — "/utf8>>/binary, (telega@client:redact_token(Client, gleam@string:inspect(E)))/binary>>
                end)
            end, fun(Resp) ->
                case erlang:element(2, Resp) of
                    200 ->
                        {ok, erlang:element(4, Resp)};

                    Status ->
                        {error, <<"Download failed with status: "/utf8, (erlang:integer_to_binary(Status))/binary>>}
                end
            end)
        end)
    end).

-spec download_file(telega@client:telegram_client(), binary()) -> {ok, bitstring()} | {error, binary()}.
-doc(~" Downloads a file from Telegram servers
 First gets the file path using getFile API, then downloads the actual file").
download_file(Client, File_id) ->
    gleam@result:'try'(begin
        _pipe = telega@api:get_file(Client, File_id),
        gleam@result:map_error(_pipe, fun(E) ->
            <<"Failed to get file info: "/utf8, (gleam@string:inspect(E))/binary>>
        end)
    end, fun(File_info) ->
        case erlang:element(5, File_info) of
            none ->
                {error, ~"File path not available"};

            {some, Path} ->
                download_by_path(Client, Path)
        end
    end).

-spec download_to_file(telega@client:telegram_client(), binary(), binary()) -> {ok, nil} | {error, binary()}.
-doc(~" Downloads a file and saves it to disk").
download_to_file(Client, File_id, Save_path) ->
    gleam@result:'try'(download_file(Client, File_id), fun(Content) ->
        _pipe = simplifile_erl:write_bits(Save_path, Content),
        gleam@result:map_error(_pipe, fun(E) ->
            <<"Failed to save file: "/utf8, (gleam@string:inspect(E))/binary>>
        end)
    end).

-spec get_file_info(telega@client:telegram_client(), binary()) -> {ok, telega@model@types:file()} | {error, binary()}.
-doc(~" Gets file information without downloading").
get_file_info(Client, File_id) ->
    _pipe = telega@api:get_file(Client, File_id),
    gleam@result:map_error(_pipe, fun(E) ->
        <<"Failed to get file info: "/utf8, (gleam@string:inspect(E))/binary>>
    end).

