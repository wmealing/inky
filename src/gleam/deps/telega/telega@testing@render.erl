-module(telega@testing@render).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([canonical_json/1, calls_transcript/1, keyboard_grid/1, formatted_frame/1, entities_frame/1, window_frame/1]).
-export_type([json_value/0]).
-moduledoc(~" Pure canonicalizers for snapshot testing.

 Turns API-call recordings and keyboard markup into stable, human-readable
 strings suitable for snapshot libraries like `birdie`. Nothing here depends
 on a snapshot library — the functions just build strings, so bot authors
 can use them with any testing setup.

 ```gleam
 import birdie
 import telega/testing/mock
 import telega/testing/render

 let #(client, calls) = mock.message_client()
 // ... drive your bot ...
 mock.get_calls(calls)
 |> render.calls_transcript
 |> birdie.snap(title: \"greeting:start_command\")
 ```").

-type json_value() :: j_null | {j_bool, boolean()} | {j_int, integer()} | {j_float, float()} | {j_string, binary()} | {j_array, list(json_value())} | {j_object, list({binary(), json_value()})}.

-spec pad(integer()) -> binary().
pad(Level) ->
    gleam@string:repeat(~"  ", Level).

-spec render_json(json_value(), integer()) -> binary().
render_json(Value, Level) ->
    case Value of
        j_null ->
            ~"null";

        {j_bool, true} ->
            ~"true";

        {j_bool, false} ->
            ~"false";

        {j_int, I} ->
            erlang:integer_to_binary(I);

        {j_float, F} ->
            gleam_stdlib:float_to_string(F);

        {j_string, S} ->
            gleam@json:to_string(gleam@json:string(S));

        {j_array, []} ->
            ~"[]";

        {j_array, Items} ->
            Inner = begin
                _pipe = Items,
                _pipe@1 = gleam@list:map(_pipe, fun(Item) ->
                    <<(pad(Level + 1))/binary, (render_json(Item, Level + 1))/binary>>
                end),
                gleam@string:join(_pipe@1, ~",\n")
            end,
            <<<<<<<<"[\n"/utf8, Inner/binary>>/binary, "\n"/utf8>>/binary, (pad(Level))/binary>>/binary, "]"/utf8>>;

        {j_object, []} ->
            ~"{}";

        {j_object, Fields} ->
            Inner@1 = begin
                _pipe@2 = Fields,
                _pipe@3 = gleam@list:map(_pipe@2, fun(Field) ->
                    <<<<<<(pad(Level + 1))/binary, (gleam@json:to_string(gleam@json:string(erlang:element(1, Field))))/binary>>/binary, ": "/utf8>>/binary, (render_json(erlang:element(2, Field), Level + 1))/binary>>
                end),
                gleam@string:join(_pipe@3, ~",\n")
            end,
            <<<<<<<<"{\n"/utf8, Inner@1/binary>>/binary, "\n"/utf8>>/binary, (pad(Level))/binary>>/binary, "}"/utf8>>
    end.

-spec json_value_decoder() -> gleam@dynamic@decode:decoder(json_value()).
json_value_decoder() ->
    gleam@dynamic@decode:recursive(fun() ->
        gleam@dynamic@decode:one_of(gleam@dynamic@decode:map({decoder, fun gleam@dynamic@decode:decode_bool/1}, fun(_value) ->
            {j_bool, _value}
        end), [gleam@dynamic@decode:map({decoder, fun gleam@dynamic@decode:decode_int/1}, fun(_value@1) ->
            {j_int, _value@1}
        end), gleam@dynamic@decode:map({decoder, fun gleam@dynamic@decode:decode_float/1}, fun(_value@2) ->
            {j_float, _value@2}
        end), gleam@dynamic@decode:map({decoder, fun gleam@dynamic@decode:decode_string/1}, fun(_value@3) ->
            {j_string, _value@3}
        end), gleam@dynamic@decode:map(gleam@dynamic@decode:list(json_value_decoder()), fun(_value@4) ->
            {j_array, _value@4}
        end), gleam@dynamic@decode:map(gleam@dynamic@decode:dict({decoder, fun gleam@dynamic@decode:decode_string/1}, json_value_decoder()), fun(Fields) ->
            _pipe = Fields,
            _pipe@1 = maps:to_list(_pipe),
            _pipe@2 = gleam@list:sort(_pipe@1, fun(A, B) ->
                gleam@string:compare(erlang:element(1, A), erlang:element(1, B))
            end),
            {j_object, _pipe@2}
        end), gleam@dynamic@decode:map(gleam@dynamic@decode:optional({decoder, fun gleam@dynamic@decode:decode_bool/1}), fun(_) ->
            j_null
        end)])
    end).

-spec canonical_json(binary()) -> {ok, binary()} | {error, nil}.
-doc(~" Parse a JSON string and re-serialize it canonically: object keys sorted,
 two-space indentation. Produces stable diffs regardless of encoder key
 order. Returns `Error(Nil)` if the input is not valid JSON.").
canonical_json(Input) ->
    case gleam@json:parse(Input, json_value_decoder()) of
        {ok, Value} ->
            {ok, render_json(Value, 0)};

        {error, _} ->
            {error, nil}
    end.

-spec method_from_path(binary()) -> binary().
method_from_path(Path) ->
    _pipe = Path,
    _pipe@1 = gleam@string:split(_pipe, ~"/"),
    _pipe@2 = gleam@list:last(_pipe@1),
    _pipe@3 = gleam@option:from_result(_pipe@2),
    gleam@option:unwrap(_pipe@3, Path).

-spec calls_transcript(list(telega@testing@mock:api_call())) -> binary().
-doc(~" Render a transcript of recorded API calls: one entry per call with the
 method name and the canonical JSON body. The bot token never appears in
 the output. Non-JSON bodies are included verbatim.").
calls_transcript(Calls) ->
    _pipe = Calls,
    _pipe@1 = gleam@list:index_map(_pipe, fun(Call, Index) ->
        Method = method_from_path(erlang:element(8, erlang:element(2, Call))),
        Header = <<<<(erlang:integer_to_binary(Index + 1))/binary, ". "/utf8>>/binary, Method/binary>>,
        case erlang:element(4, erlang:element(2, Call)) of
            ~"" ->
                Header;

            Body ->
                case canonical_json(Body) of
                    {ok, Canonical} ->
                        <<<<Header/binary, "\n"/utf8>>/binary, Canonical/binary>>;

                    {error, _} ->
                        <<<<Header/binary, "\n"/utf8>>/binary, Body/binary>>
                end
        end
    end),
    gleam@string:join(_pipe@1, ~"\n\n").

-spec button_payload(telega@model@types:inline_keyboard_button()) -> binary().
button_payload(Button) ->
    case Button of
        {inline_keyboard_button, _, _, _, _, {some, Data}, _, _, _, _, _, _, _, _, _} ->
            Data;

        {inline_keyboard_button, _, _, _, {some, Url}, _, _, _, _, _, _, _, _, _, _} ->
            <<"url:"/utf8, Url/binary>>;

        {inline_keyboard_button, _, _, _, _, _, {some, Web_app}, _, _, _, _, _, _, _, _} ->
            <<"web_app:"/utf8, (erlang:element(2, Web_app))/binary>>;

        {inline_keyboard_button, _, _, _, _, _, _, _, _, _, _, {some, Copy_text}, _, _, _} ->
            <<"copy:"/utf8, (erlang:element(2, Copy_text))/binary>>;

        {inline_keyboard_button, _, _, _, _, _, _, _, {some, Query}, _, _, _, _, _, _} ->
            <<"switch:"/utf8, Query/binary>>;

        {inline_keyboard_button, _, _, _, _, _, _, _, _, {some, Query@1}, _, _, _, _, _} ->
            <<"switch_current:"/utf8, Query@1/binary>>;

        {inline_keyboard_button, _, _, _, _, _, _, {some, Login_url}, _, _, _, _, _, _, _} ->
            <<"login:"/utf8, (erlang:element(2, Login_url))/binary>>;

        {inline_keyboard_button, _, _, _, _, _, _, _, _, _, _, _, _, {some, true}, _} ->
            ~"pay";

        {inline_keyboard_button, _, _, _, _, _, _, _, _, _, _, _, {some, _}, _, _} ->
            ~"game";

        _ ->
            ~"-"
    end.

-spec button_cell(telega@model@types:inline_keyboard_button()) -> binary().
button_cell(Button) ->
    <<<<<<<<"[ "/utf8, (erlang:element(2, Button))/binary>>/binary, " ]("/utf8>>/binary, (button_payload(Button))/binary>>/binary, ")"/utf8>>.

-spec grid(list(list(CALB)), fun((CALB) -> binary())) -> binary().
grid(Rows, Cell) ->
    _pipe = Rows,
    _pipe@1 = gleam@list:map(_pipe, fun(Row) ->
        _pipe@2 = Row,
        _pipe@3 = gleam@list:map(_pipe@2, Cell),
        gleam@string:join(_pipe@3, ~" | ")
    end),
    gleam@string:join(_pipe@1, ~"\n").

-spec keyboard_grid(telega@model@types:inline_keyboard_markup()) -> binary().
-doc(~" Render an inline keyboard as an ASCII grid, one row per line:

 ```text
 [ ○ English ](lang:en) | [ ● Русский ](lang:ru)
 [ Docs ](url:https://example.com)
 ```").
keyboard_grid(Markup) ->
    grid(erlang:element(2, Markup), fun button_cell/1).

-spec formatted_frame(telega@format:formatted_text()) -> binary().
-doc(~" Render formatted text as a \"frame\": the parse mode header followed by the
 rendered text. Snapshot one frame per parse mode to pin down escaping.").
formatted_frame(Formatted) ->
    {Text, Parse_mode} = telega@format:render(Formatted),
    <<<<<<"parse_mode: "/utf8, (telega@format:parse_mode_to_string(Parse_mode))/binary>>/binary, "\n---\n"/utf8>>/binary, Text/binary>>.

-spec entity_row(telega@model@types:message_entity()) -> binary().
entity_row(Entity) ->
    Details = begin
        _pipe = [{~"url", erlang:element(5, Entity)}, {~"language", erlang:element(7, Entity)}, {~"custom_emoji_id", erlang:element(8, Entity)}],
        _pipe@1 = gleam@list:filter_map(_pipe, fun(Detail) ->
            case erlang:element(2, Detail) of
                {some, Value} ->
                    {ok, <<<<(erlang:element(1, Detail))/binary, "="/utf8>>/binary, Value/binary>>};

                none ->
                    {error, nil}
            end
        end),
        _pipe@2 = gleam@list:map(_pipe@1, fun(Detail) ->
            <<" "/utf8, Detail/binary>>
        end),
        gleam@string:join(_pipe@2, ~"")
    end,
    <<<<<<<<<<<<"["/utf8, (erlang:integer_to_binary(erlang:element(3, Entity)))/binary>>/binary, ".."/utf8>>/binary, (erlang:integer_to_binary(erlang:element(3, Entity) + erlang:element(4, Entity)))/binary>>/binary, ") "/utf8>>/binary, (erlang:element(2, Entity))/binary>>/binary, Details/binary>>.

-spec entities_frame(telega@format:formatted_text()) -> binary().
-doc(~" Render formatted text the way `format.entities` sends it: the plain text,
 then one line per entity with its half-open UTF-16 range.

 ```
 text: Total: 42
 ---
 [0..6) bold
 [7..9) code
 ```").
entities_frame(Formatted) ->
    {Text, Entities} = telega@format:entities(Formatted),
    <<<<<<"text: "/utf8, Text/binary>>/binary, "\n---\n"/utf8>>/binary, (begin
        _pipe = Entities,
        _pipe@1 = gleam@list:map(_pipe, fun entity_row/1),
        gleam@string:join(_pipe@1, ~"\n")
    end)/binary>>.

-spec dialog_button_cell(telega@dialog@types:dialog_button()) -> binary().
dialog_button_cell(Button) ->
    Payload = case Button of
        {action_button, _, Action_id} ->
            Action_id;

        {action_arg_button, _, Action_id@1, Arg} ->
            <<<<Action_id@1/binary, ":"/utf8>>/binary, Arg/binary>>;

        {url_button, _, Url} ->
            <<"url:"/utf8, Url/binary>>;

        {web_app_button, _, Url@1} ->
            <<"web_app:"/utf8, Url@1/binary>>;

        {noop_button, _} ->
            ~"noop"
    end,
    <<<<<<<<"[ "/utf8, (erlang:element(2, Button))/binary>>/binary, " ]("/utf8>>/binary, Payload/binary>>/binary, ")"/utf8>>.

-spec spoiler_suffix(boolean()) -> binary().
spoiler_suffix(Has_spoiler) ->
    case Has_spoiler of
        true ->
            ~" (spoiler)";

        false ->
            ~""
    end.

-spec media_cell(telega@dialog@types:dialog_media()) -> binary().
media_cell(Media) ->
    case Media of
        {photo_media, Media@1, Has_spoiler} ->
            <<<<"photo "/utf8, Media@1/binary>>/binary, (spoiler_suffix(Has_spoiler))/binary>>;

        {video_media, Media@2, Has_spoiler@1} ->
            <<<<"video "/utf8, Media@2/binary>>/binary, (spoiler_suffix(Has_spoiler@1))/binary>>;

        {animation_media, Media@3} ->
            <<"animation "/utf8, Media@3/binary>>;

        {document_media, Media@4} ->
            <<"document "/utf8, Media@4/binary>>
    end.

-spec window_frame(telega@dialog@types:rendered_window()) -> binary().
-doc(~" Render the full visible \"frame\" of a dialog window: parse mode, media,
 text, and button grid. This is the level-1 dialog snapshot —
 `window.render(state, ctx)` is pure, so no network or actors are involved.").
window_frame(Window) ->
    Frame = case erlang:element(4, Window) of
        {some, Media} ->
            {Text, Parse_mode} = telega@format:render(erlang:element(2, Window)),
            <<<<<<<<<<"parse_mode: "/utf8, (telega@format:parse_mode_to_string(Parse_mode))/binary>>/binary, "\nmedia: "/utf8>>/binary, (media_cell(Media))/binary>>/binary, "\n---\n"/utf8>>/binary, Text/binary>>;

        none ->
            formatted_frame(erlang:element(2, Window))
    end,
    case erlang:element(3, Window) of
        [] ->
            Frame;

        Buttons ->
            <<<<Frame/binary, "\n---\n"/utf8>>/binary, (grid(Buttons, fun dialog_button_cell/1))/binary>>
    end.

