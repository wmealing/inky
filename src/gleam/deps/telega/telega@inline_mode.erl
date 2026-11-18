-module(telega@inline_mode).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new/0, result/2, article_described/5, article/4, photo_captioned/5, photo/4, video/5, document/5, location/5, with_cache_time/2, personal/1, with_next_offset/2, maybe_next_offset/2, with_button/2, results/1, answer/3, paginate/3]).
-export_type([inline_query_answer/0]).
-moduledoc(~" Builder for answering inline queries, in the spirit of `keyboard`.

 Covers the most common `InlineQueryResult` variants (article, photo,
 video, document, location); anything else can be added with `result`
 using the raw types from `telega/model/types`.

 ```gleam
 fn handle_inline_query(ctx, query: types.InlineQuery) {
   let #(page, next_offset) = inline_mode.paginate(items, offset: query.offset, page_size: 10)

   let assert Ok(_) =
     list.index_fold(page, inline_mode.new(), fn(builder, item, index) {
       inline_mode.article(builder, id: int.to_string(index), title: item, text: item)
     })
     |> inline_mode.with_cache_time(300)
     |> inline_mode.maybe_next_offset(next_offset)
     |> inline_mode.answer(ctx, query.id)

   Ok(ctx)
 }
 ```").

-opaque inline_query_answer() :: {inline_query_answer, list(telega@model@types:inline_query_result()), gleam@option:option(integer()), gleam@option:option(boolean()), gleam@option:option(binary()), gleam@option:option(telega@model@types:inline_query_results_button())}.

-spec new() -> inline_query_answer().
-doc(~" Create an empty inline query answer.").
new() ->
    {inline_query_answer, [], none, none, none, none}.

-spec result(inline_query_answer(), telega@model@types:inline_query_result()) -> inline_query_answer().
-doc(~" Escape hatch: add any `InlineQueryResult` built from `telega/model/types`.").
result(Builder, Result) ->
    {inline_query_answer, [Result | erlang:element(2, Builder)], erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder)}.

-spec article_described(inline_query_answer(), binary(), binary(), binary(), gleam@option:option(binary())) -> inline_query_answer().
-doc(~" Same as `article` with a short description shown under the title.").
article_described(Builder, Id, Title, Text, Description) ->
    _pipe = {inline_query_result_article, ~"article", Id, Title, {input_text_message_content_input_message_content, {input_text_message_content, Text, none, none, none}}, none, none, Description, none, none, none},
    _pipe@1 = {inline_query_result_article_inline_query_result, _pipe},
    fun(_capture) ->
        result(Builder, _capture)
    end(_pipe@1).

-spec article(inline_query_answer(), binary(), binary(), binary()) -> inline_query_answer().
-doc(~" Add an article result: shows `title` in the result list, sends `text` when chosen.").
article(Builder, Id, Title, Text) ->
    article_described(Builder, Id, Title, Text, none).

-spec photo_captioned(inline_query_answer(), binary(), binary(), binary(), gleam@option:option(binary())) -> inline_query_answer().
-doc(~" Same as `photo` with a caption sent along with the photo.").
photo_captioned(Builder, Id, Url, Thumbnail_url, Caption) ->
    _pipe = {inline_query_result_photo, ~"photo", Id, Url, Thumbnail_url, none, none, none, none, Caption, none, none, none, none, none},
    _pipe@1 = {inline_query_result_photo_inline_query_result, _pipe},
    fun(_capture) ->
        result(Builder, _capture)
    end(_pipe@1).

-spec photo(inline_query_answer(), binary(), binary(), binary()) -> inline_query_answer().
-doc(~" Add a photo result. `url` must point to a JPEG up to 5MB.").
photo(Builder, Id, Url, Thumbnail_url) ->
    photo_captioned(Builder, Id, Url, Thumbnail_url, none).

-spec video(inline_query_answer(), binary(), binary(), binary(), binary()) -> inline_query_answer().
-doc(~" Add an MP4 video result. For embedded players (`text/html`) build
 `InlineQueryResultVideo` manually and add it with `result` — Telegram
 requires `input_message_content` for those.").
video(Builder, Id, Url, Thumbnail_url, Title) ->
    _pipe = {inline_query_result_video, ~"video", Id, Url, ~"video/mp4", Thumbnail_url, Title, none, none, none, none, none, none, none, none, none, none},
    _pipe@1 = {inline_query_result_video_inline_query_result, _pipe},
    fun(_capture) ->
        result(Builder, _capture)
    end(_pipe@1).

-spec document(inline_query_answer(), binary(), binary(), binary(), binary()) -> inline_query_answer().
-doc(~" Add a document result. `mime_type` must be `\"application/pdf\"` or `\"application/zip\"`.").
document(Builder, Id, Title, Url, Mime_type) ->
    _pipe = {inline_query_result_document, ~"document", Id, Title, none, none, none, Url, Mime_type, none, none, none, none, none, none},
    _pipe@1 = {inline_query_result_document_inline_query_result, _pipe},
    fun(_capture) ->
        result(Builder, _capture)
    end(_pipe@1).

-spec location(inline_query_answer(), binary(), float(), float(), binary()) -> inline_query_answer().
-doc(~" Add a location result.").
location(Builder, Id, Latitude, Longitude, Title) ->
    _pipe = {inline_query_result_location, ~"location", Id, Latitude, Longitude, Title, none, none, none, none, none, none, none, none, none},
    _pipe@1 = {inline_query_result_location_inline_query_result, _pipe},
    fun(_capture) ->
        result(Builder, _capture)
    end(_pipe@1).

-spec with_cache_time(inline_query_answer(), integer()) -> inline_query_answer().
-doc(~" Maximum time in seconds the result may be cached on Telegram servers (default 300).").
with_cache_time(Builder, Seconds) ->
    {inline_query_answer, erlang:element(2, Builder), {some, Seconds}, erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder)}.

-spec personal(inline_query_answer()) -> inline_query_answer().
-doc(~" Cache results only for the user that sent the query.").
personal(Builder) ->
    {inline_query_answer, erlang:element(2, Builder), erlang:element(3, Builder), {some, true}, erlang:element(5, Builder), erlang:element(6, Builder)}.

-spec with_next_offset(inline_query_answer(), binary()) -> inline_query_answer().
-doc(~" Offset the client sends in the next query to fetch more results.").
with_next_offset(Builder, Offset) ->
    {inline_query_answer, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), {some, Offset}, erlang:element(6, Builder)}.

-spec maybe_next_offset(inline_query_answer(), gleam@option:option(binary())) -> inline_query_answer().
-doc(~" Set the next offset when there are more pages — pairs with `paginate`.").
maybe_next_offset(Builder, Offset) ->
    case Offset of
        {some, Offset@1} ->
            with_next_offset(Builder, Offset@1);

        none ->
            Builder
    end.

-spec with_button(inline_query_answer(), telega@model@types:inline_query_results_button()) -> inline_query_answer().
-doc(~" Button shown above the inline results.").
with_button(Builder, Button) ->
    {inline_query_answer, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), {some, Button}}.

-spec results(inline_query_answer()) -> list(telega@model@types:inline_query_result()).
-doc(~" Added results in the order they were added.").
results(Builder) ->
    lists:reverse(erlang:element(2, Builder)).

-spec answer(inline_query_answer(), telega@context:context(any(), any(), any()), binary()) -> {ok, boolean()} | {error, telega@error:telega_error()}.
-doc(~" Send the accumulated results as the answer to an inline query.
 No more than 50 results per query are allowed.").
answer(Builder, Ctx, Query_id) ->
    telega@api:answer_inline_query(erlang:element(5, erlang:element(4, Ctx)), {answer_inline_query_parameters, Query_id, results(Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder)}).

-spec paginate(list(BTJW), binary(), integer()) -> {list(BTJW), gleam@option:option(binary())}.
-doc(~" Slice `items` for the page requested by `offset` (the raw
 `InlineQuery.offset` string, empty on the first query) and compute the
 offset of the next page, `None` when this page is the last one.").
paginate(Items, Offset, Page_size) ->
    Start = case gleam_stdlib:parse_int(Offset) of
        {ok, Parsed} when Parsed >= 0 ->
            Parsed;

        _ ->
            0
    end,
    Rest = gleam@list:drop(Items, Start),
    Page = gleam@list:take(Rest, Page_size),
    Next_offset = case erlang:length(Rest) > Page_size of
        true ->
            {some, erlang:integer_to_binary(Start + Page_size)};

        false ->
            none
    end,
    {Page, Next_offset}.

