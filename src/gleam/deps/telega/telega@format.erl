-module(telega@format).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([parse_mode_to_string/1, build/0, with_mode/2, text/2, bold_text/2, italic_text/2, underline_text/2, strikethrough_text/2, spoiler_text/2, code_text/2, pre_text/3, link_text/3, mention_text/2, custom_emoji_text/3, line_break/1, escape_html/1, to_html/1, escape_markdown/1, escape_markdown_url/1, escape_markdown_code/1, to_markdown/1, escape_markdown_v2/1, to_markdown_v2/1, to_formatted/1, render/1, bold/1, italic/1, underline/1, strikethrough/1, spoiler/1, code/1, pre/2, link/2, mention/1, entities/1]).
-export_type([parse_mode/0, formatted_text/0, segment/0, format_builder/0]).
-moduledoc(~" Provides utilities for text formatting in Telegram messages.
 Supports HTML, Markdown, and MarkdownV2 parse modes.

 ## Quick Start
 ```gleam
 import telega/format as fmt

 // Simple formatting
 let text = fmt.bold(\"Important!\") <> \" \" <> fmt.italic(\"Read this\")

 // Complex formatting with builder
 let message = fmt.build()
   |> fmt.text(\"Hello \")
   |> fmt.bold_text(\"World\")
   |> fmt.line_break()
   |> fmt.link_text(\"Click here\", \"https://example.com\")
   |> fmt.to_html()
 ```").

-type parse_mode() :: h_t_m_l | markdown | markdown_v2.

-opaque formatted_text() :: {formatted_text, list(segment()), parse_mode()}.

-type segment() :: {plain, binary()} | {bold, binary()} | {italic, binary()} | {underline, binary()} | {strikethrough, binary()} | {spoiler, binary()} | {code, binary()} | {pre, binary(), gleam@option:option(binary())} | {link, binary(), binary()} | {mention, binary()} | {custom_emoji, binary(), binary()} | {nested, list(segment())}.

-opaque format_builder() :: {format_builder, list(segment()), parse_mode()}.

-spec parse_mode_to_string(parse_mode()) -> binary().
-doc(~" Convert ParseMode to string for API").
parse_mode_to_string(Mode) ->
    case Mode of
        h_t_m_l ->
            ~"HTML";

        markdown ->
            ~"Markdown";

        markdown_v2 ->
            ~"MarkdownV2"
    end.

-spec build() -> format_builder().
-doc(~" Create a new format builder with HTML as default").
build() ->
    {format_builder, [], h_t_m_l}.

-spec with_mode(format_builder(), parse_mode()) -> format_builder().
-doc(~" Set parse mode for builder").
with_mode(Builder, Mode) ->
    {format_builder, erlang:element(2, Builder), Mode}.

-spec text(format_builder(), binary()) -> format_builder().
-doc(~" Add plain text").
text(Builder, Text) ->
    {format_builder, [{plain, Text} | erlang:element(2, Builder)], erlang:element(3, Builder)}.

-spec bold_text(format_builder(), binary()) -> format_builder().
-doc(~" Add bold text using builder").
bold_text(Builder, Text) ->
    {format_builder, [{bold, Text} | erlang:element(2, Builder)], erlang:element(3, Builder)}.

-spec italic_text(format_builder(), binary()) -> format_builder().
-doc(~" Add italic text using builder").
italic_text(Builder, Text) ->
    {format_builder, [{italic, Text} | erlang:element(2, Builder)], erlang:element(3, Builder)}.

-spec underline_text(format_builder(), binary()) -> format_builder().
-doc(~" Add underlined text using builder").
underline_text(Builder, Text) ->
    {format_builder, [{underline, Text} | erlang:element(2, Builder)], erlang:element(3, Builder)}.

-spec strikethrough_text(format_builder(), binary()) -> format_builder().
-doc(~" Add strikethrough text using builder").
strikethrough_text(Builder, Text) ->
    {format_builder, [{strikethrough, Text} | erlang:element(2, Builder)], erlang:element(3, Builder)}.

-spec spoiler_text(format_builder(), binary()) -> format_builder().
-doc(~" Add spoiler text using builder").
spoiler_text(Builder, Text) ->
    {format_builder, [{spoiler, Text} | erlang:element(2, Builder)], erlang:element(3, Builder)}.

-spec code_text(format_builder(), binary()) -> format_builder().
-doc(~" Add inline code using builder").
code_text(Builder, Text) ->
    {format_builder, [{code, Text} | erlang:element(2, Builder)], erlang:element(3, Builder)}.

-spec pre_text(format_builder(), binary(), gleam@option:option(binary())) -> format_builder().
-doc(~" Add code block using builder").
pre_text(Builder, Code, Language) ->
    {format_builder, [{pre, Code, Language} | erlang:element(2, Builder)], erlang:element(3, Builder)}.

-spec link_text(format_builder(), binary(), binary()) -> format_builder().
-doc(~" Add hyperlink using builder").
link_text(Builder, Text, Url) ->
    {format_builder, [{link, Text, Url} | erlang:element(2, Builder)], erlang:element(3, Builder)}.

-spec mention_text(format_builder(), binary()) -> format_builder().
-doc(~" Add mention using builder").
mention_text(Builder, Username) ->
    {format_builder, [{mention, Username} | erlang:element(2, Builder)], erlang:element(3, Builder)}.

-spec custom_emoji_text(format_builder(), binary(), binary()) -> format_builder().
-doc(~" Add custom emoji using builder").
custom_emoji_text(Builder, Emoji, Id) ->
    {format_builder, [{custom_emoji, Emoji, Id} | erlang:element(2, Builder)], erlang:element(3, Builder)}.

-spec line_break(format_builder()) -> format_builder().
-doc(~" Add line break").
line_break(Builder) ->
    {format_builder, [{plain, ~"\n"} | erlang:element(2, Builder)], erlang:element(3, Builder)}.

-spec escape_html(binary()) -> binary().
-doc(~" Escape special characters for HTML").
escape_html(Text) ->
    _pipe = Text,
    _pipe@1 = gleam@string:replace(_pipe, ~"&", ~"&amp;"),
    _pipe@2 = gleam@string:replace(_pipe@1, ~"<", ~"&lt;"),
    _pipe@3 = gleam@string:replace(_pipe@2, ~">", ~"&gt;"),
    gleam@string:replace(_pipe@3, ~"\"", ~"&quot;").

-spec segment_to_html(segment()) -> binary().
segment_to_html(Segment) ->
    case Segment of
        {plain, Text} ->
            escape_html(Text);

        {bold, Text@1} ->
            <<<<"<b>"/utf8, (escape_html(Text@1))/binary>>/binary, "</b>"/utf8>>;

        {italic, Text@2} ->
            <<<<"<i>"/utf8, (escape_html(Text@2))/binary>>/binary, "</i>"/utf8>>;

        {underline, Text@3} ->
            <<<<"<u>"/utf8, (escape_html(Text@3))/binary>>/binary, "</u>"/utf8>>;

        {strikethrough, Text@4} ->
            <<<<"<s>"/utf8, (escape_html(Text@4))/binary>>/binary, "</s>"/utf8>>;

        {spoiler, Text@5} ->
            <<<<"<tg-spoiler>"/utf8, (escape_html(Text@5))/binary>>/binary, "</tg-spoiler>"/utf8>>;

        {code, Text@6} ->
            <<<<"<code>"/utf8, (escape_html(Text@6))/binary>>/binary, "</code>"/utf8>>;

        {pre, Code, none} ->
            <<<<"<pre>"/utf8, (escape_html(Code))/binary>>/binary, "</pre>"/utf8>>;

        {pre, Code@1, {some, Lang}} ->
            <<<<<<<<"<pre><code class=\"language-"/utf8, (escape_html(Lang))/binary>>/binary, "\">"/utf8>>/binary, (escape_html(Code@1))/binary>>/binary, "</code></pre>"/utf8>>;

        {link, Text@7, Url} ->
            <<<<<<<<"<a href=\""/utf8, (escape_html(Url))/binary>>/binary, "\">"/utf8>>/binary, (escape_html(Text@7))/binary>>/binary, "</a>"/utf8>>;

        {mention, Username} ->
            <<"@"/utf8, (escape_html(Username))/binary>>;

        {custom_emoji, Emoji, Id} ->
            <<<<<<<<"<tg-emoji emoji-id=\""/utf8, (escape_html(Id))/binary>>/binary, "\">"/utf8>>/binary, (escape_html(Emoji))/binary>>/binary, "</tg-emoji>"/utf8>>;

        {nested, Segments} ->
            _pipe = Segments,
            _pipe@1 = gleam@list:map(_pipe, fun segment_to_html/1),
            gleam@string:join(_pipe@1, ~"")
    end.

-spec to_html(format_builder()) -> binary().
-doc(~" Build to HTML string").
to_html(Builder) ->
    _pipe = erlang:element(2, Builder),
    _pipe@1 = lists:reverse(_pipe),
    _pipe@2 = gleam@list:map(_pipe@1, fun segment_to_html/1),
    gleam@string:join(_pipe@2, ~"").

-spec escape_markdown(binary()) -> binary().
-doc(~" Escape special characters for Markdown").
escape_markdown(Text) ->
    _pipe = Text,
    _pipe@1 = gleam@string:replace(_pipe, ~"\\", ~"\\\\"),
    _pipe@2 = gleam@string:replace(_pipe@1, ~"_", ~"\\_"),
    _pipe@3 = gleam@string:replace(_pipe@2, ~"*", ~"\\*"),
    _pipe@4 = gleam@string:replace(_pipe@3, ~"[", ~"\\["),
    _pipe@5 = gleam@string:replace(_pipe@4, ~"]", ~"\\]"),
    _pipe@6 = gleam@string:replace(_pipe@5, ~"(", ~"\\("),
    _pipe@7 = gleam@string:replace(_pipe@6, ~")", ~"\\)"),
    gleam@string:replace(_pipe@7, ~"`", ~"\\`").

-spec escape_markdown_url(binary()) -> binary().
-doc(~" Escape a URL for the `(...)` part of a MarkdownV2 link or custom emoji.

 Only `)` and `\\` are special there. Running the full escape over a URL
 backslash-escaped `-`, `.`, `=` and friends, which Telegram then leaves in
 the link verbatim.").
escape_markdown_url(Url) ->
    _pipe = Url,
    _pipe@1 = gleam@string:replace(_pipe, ~"\\", ~"\\\\"),
    gleam@string:replace(_pipe@1, ~")", ~"\\)").

-spec escape_markdown_code(binary()) -> binary().
-doc(~" Escape the contents of a `code` or `pre` entity.

 Telegram unescapes only `` ` `` and `\\` inside those, so escaping the full
 set would leave literal backslashes in the code; escaping nothing (what
 this used to do) lets a backtick close the span and the rest of the
 message be read as the *user's* formatting.").
escape_markdown_code(Text) ->
    _pipe = Text,
    _pipe@1 = gleam@string:replace(_pipe, ~"\\", ~"\\\\"),
    gleam@string:replace(_pipe@1, ~"`", ~"\\`").

-spec segment_to_markdown(segment()) -> binary().
segment_to_markdown(Segment) ->
    case Segment of
        {plain, Text} ->
            escape_markdown(Text);

        {bold, Text@1} ->
            <<<<"*"/utf8, (escape_markdown(Text@1))/binary>>/binary, "*"/utf8>>;

        {italic, Text@2} ->
            <<<<"_"/utf8, (escape_markdown(Text@2))/binary>>/binary, "_"/utf8>>;

        {code, Text@3} ->
            <<<<"`"/utf8, (escape_markdown_code(Text@3))/binary>>/binary, "`"/utf8>>;

        {pre, Code, _} ->
            <<<<"```\n"/utf8, (escape_markdown_code(Code))/binary>>/binary, "\n```"/utf8>>;

        {link, Text@4, Url} ->
            <<<<<<<<"["/utf8, (escape_markdown(Text@4))/binary>>/binary, "]("/utf8>>/binary, (escape_markdown_url(Url))/binary>>/binary, ")"/utf8>>;

        {underline, Text@5} ->
            escape_markdown(Text@5);

        {strikethrough, Text@5} ->
            escape_markdown(Text@5);

        {spoiler, Text@5} ->
            escape_markdown(Text@5);

        {mention, Username} ->
            <<"@"/utf8, (escape_markdown(Username))/binary>>;

        {custom_emoji, Emoji, _} ->
            Emoji;

        {nested, Segments} ->
            _pipe = Segments,
            _pipe@1 = gleam@list:map(_pipe, fun segment_to_markdown/1),
            gleam@string:join(_pipe@1, ~"")
    end.

-spec to_markdown(format_builder()) -> binary().
-doc(~" Build to Markdown string").
to_markdown(Builder) ->
    _pipe = erlang:element(2, Builder),
    _pipe@1 = lists:reverse(_pipe),
    _pipe@2 = gleam@list:map(_pipe@1, fun segment_to_markdown/1),
    gleam@string:join(_pipe@2, ~"").

-spec escape_markdown_v2(binary()) -> binary().
-doc(~" Escape special characters for MarkdownV2").
escape_markdown_v2(Text) ->
    _pipe = Text,
    _pipe@1 = gleam@string:replace(_pipe, ~"\\", ~"\\\\"),
    _pipe@2 = gleam@string:replace(_pipe@1, ~"_", ~"\\_"),
    _pipe@3 = gleam@string:replace(_pipe@2, ~"*", ~"\\*"),
    _pipe@4 = gleam@string:replace(_pipe@3, ~"[", ~"\\["),
    _pipe@5 = gleam@string:replace(_pipe@4, ~"]", ~"\\]"),
    _pipe@6 = gleam@string:replace(_pipe@5, ~"(", ~"\\("),
    _pipe@7 = gleam@string:replace(_pipe@6, ~")", ~"\\)"),
    _pipe@8 = gleam@string:replace(_pipe@7, ~"~", ~"\\~"),
    _pipe@9 = gleam@string:replace(_pipe@8, ~"`", ~"\\`"),
    _pipe@10 = gleam@string:replace(_pipe@9, ~">", ~"\\>"),
    _pipe@11 = gleam@string:replace(_pipe@10, ~"#", ~"\\#"),
    _pipe@12 = gleam@string:replace(_pipe@11, ~"+", ~"\\+"),
    _pipe@13 = gleam@string:replace(_pipe@12, ~"-", ~"\\-"),
    _pipe@14 = gleam@string:replace(_pipe@13, ~"=", ~"\\="),
    _pipe@15 = gleam@string:replace(_pipe@14, ~"|", ~"\\|"),
    _pipe@16 = gleam@string:replace(_pipe@15, ~"{", ~"\\{"),
    _pipe@17 = gleam@string:replace(_pipe@16, ~"}", ~"\\}"),
    _pipe@18 = gleam@string:replace(_pipe@17, ~".", ~"\\."),
    gleam@string:replace(_pipe@18, ~"!", ~"\\!").

-spec segment_to_markdown_v2(segment()) -> binary().
segment_to_markdown_v2(Segment) ->
    case Segment of
        {plain, Text} ->
            escape_markdown_v2(Text);

        {bold, Text@1} ->
            <<<<"*"/utf8, (escape_markdown_v2(Text@1))/binary>>/binary, "*"/utf8>>;

        {italic, Text@2} ->
            <<<<"_"/utf8, (escape_markdown_v2(Text@2))/binary>>/binary, "_"/utf8>>;

        {underline, Text@3} ->
            <<<<"__"/utf8, (escape_markdown_v2(Text@3))/binary>>/binary, "__"/utf8>>;

        {strikethrough, Text@4} ->
            <<<<"~"/utf8, (escape_markdown_v2(Text@4))/binary>>/binary, "~"/utf8>>;

        {spoiler, Text@5} ->
            <<<<"||"/utf8, (escape_markdown_v2(Text@5))/binary>>/binary, "||"/utf8>>;

        {code, Text@6} ->
            <<<<"`"/utf8, (escape_markdown_code(Text@6))/binary>>/binary, "`"/utf8>>;

        {pre, Code, none} ->
            <<<<"```\n"/utf8, (escape_markdown_code(Code))/binary>>/binary, "\n```"/utf8>>;

        {pre, Code@1, {some, Lang}} ->
            <<<<<<<<"```"/utf8, Lang/binary>>/binary, "\n"/utf8>>/binary, (escape_markdown_code(Code@1))/binary>>/binary, "\n```"/utf8>>;

        {link, Text@7, Url} ->
            <<<<<<<<"["/utf8, (escape_markdown_v2(Text@7))/binary>>/binary, "]("/utf8>>/binary, (escape_markdown_url(Url))/binary>>/binary, ")"/utf8>>;

        {mention, Username} ->
            <<"@"/utf8, (escape_markdown_v2(Username))/binary>>;

        {custom_emoji, Emoji, Id} ->
            <<<<<<<<"!["/utf8, (escape_markdown_v2(Emoji))/binary>>/binary, "](tg://emoji?id="/utf8>>/binary, Id/binary>>/binary, ")"/utf8>>;

        {nested, Segments} ->
            _pipe = Segments,
            _pipe@1 = gleam@list:map(_pipe, fun segment_to_markdown_v2/1),
            gleam@string:join(_pipe@1, ~"")
    end.

-spec to_markdown_v2(format_builder()) -> binary().
-doc(~" Build to MarkdownV2 string").
to_markdown_v2(Builder) ->
    _pipe = erlang:element(2, Builder),
    _pipe@1 = lists:reverse(_pipe),
    _pipe@2 = gleam@list:map(_pipe@1, fun segment_to_markdown_v2/1),
    gleam@string:join(_pipe@2, ~"").

-spec to_formatted(format_builder()) -> formatted_text().
-doc(~" Convert to FormattedText for use with reply functions").
to_formatted(Builder) ->
    {formatted_text, lists:reverse(erlang:element(2, Builder)), erlang:element(3, Builder)}.

-spec render(formatted_text()) -> {binary(), parse_mode()}.
-doc(~" Render FormattedText to string with parse mode").
render(Formatted) ->
    Text = case erlang:element(3, Formatted) of
        h_t_m_l ->
            _pipe = erlang:element(2, Formatted),
            _pipe@1 = gleam@list:map(_pipe, fun segment_to_html/1),
            gleam@string:join(_pipe@1, ~"");

        markdown ->
            _pipe@2 = erlang:element(2, Formatted),
            _pipe@3 = gleam@list:map(_pipe@2, fun segment_to_markdown/1),
            gleam@string:join(_pipe@3, ~"");

        markdown_v2 ->
            _pipe@4 = erlang:element(2, Formatted),
            _pipe@5 = gleam@list:map(_pipe@4, fun segment_to_markdown_v2/1),
            gleam@string:join(_pipe@5, ~"")
    end,
    {Text, erlang:element(3, Formatted)}.

-spec bold(binary()) -> binary().
-doc(~" Format text as bold (HTML)").
bold(Text) ->
    segment_to_html({bold, Text}).

-spec italic(binary()) -> binary().
-doc(~" Format text as italic (HTML)").
italic(Text) ->
    segment_to_html({italic, Text}).

-spec underline(binary()) -> binary().
-doc(~" Format text as underline (HTML)").
underline(Text) ->
    segment_to_html({underline, Text}).

-spec strikethrough(binary()) -> binary().
-doc(~" Format text as strikethrough (HTML)").
strikethrough(Text) ->
    segment_to_html({strikethrough, Text}).

-spec spoiler(binary()) -> binary().
-doc(~" Format text as spoiler (HTML)").
spoiler(Text) ->
    segment_to_html({spoiler, Text}).

-spec code(binary()) -> binary().
-doc(~" Format text as inline code (HTML)").
code(Text) ->
    segment_to_html({code, Text}).

-spec pre(binary(), gleam@option:option(binary())) -> binary().
-doc(~" Format text as code block (HTML)").
pre(Code, Language) ->
    segment_to_html({pre, Code, Language}).

-spec link(binary(), binary()) -> binary().
-doc(~" Format text as hyperlink (HTML)").
link(Text, Url) ->
    segment_to_html({link, Text, Url}).

-spec mention(binary()) -> binary().
-doc(~" Format text as mention (HTML)").
mention(Username) ->
    segment_to_html({mention, Username}).

-spec utf16_length(binary()) -> integer().
-doc(~" Telegram counts entity offsets in UTF-16 code units, not graphemes and not
 bytes: every codepoint above the BMP (emoji, most of them) is a surrogate
 pair and counts twice.").
utf16_length(Text) ->
    _pipe = Text,
    _pipe@1 = gleam@string:to_utf_codepoints(_pipe),
    gleam@list:fold(_pipe@1, 0, fun(Length, Codepoint) ->
        case gleam_stdlib:identity(Codepoint) > 65535 of
            true ->
                Length + 2;

            false ->
                Length + 1
        end
    end).

-spec entity(binary(), integer()) -> telega@model@types:message_entity().
entity(Type_, Offset) ->
    {message_entity, Type_, Offset, 0, none, none, none, none, none, none}.

-spec segment_entity(segment(), integer()) -> {binary(), gleam@option:option(telega@model@types:message_entity())}.
-doc(~" The plain text a segment contributes, and the entity covering it — with a
 placeholder `length` the caller replaces once it has measured the text.").
segment_entity(Segment, Offset) ->
    case Segment of
        {plain, Text} ->
            {Text, none};

        {bold, Text@1} ->
            {Text@1, {some, entity(~"bold", Offset)}};

        {italic, Text@2} ->
            {Text@2, {some, entity(~"italic", Offset)}};

        {underline, Text@3} ->
            {Text@3, {some, entity(~"underline", Offset)}};

        {strikethrough, Text@4} ->
            {Text@4, {some, entity(~"strikethrough", Offset)}};

        {spoiler, Text@5} ->
            {Text@5, {some, entity(~"spoiler", Offset)}};

        {code, Text@6} ->
            {Text@6, {some, entity(~"code", Offset)}};

        {pre, Code, Language} ->
            {Code, {some, begin
                _record = entity(~"pre", Offset),
                {message_entity, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record), Language, erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record)}
            end}};

        {link, Text@7, Url} ->
            {Text@7, {some, begin
                _record@1 = entity(~"text_link", Offset),
                {message_entity, erlang:element(2, _record@1), erlang:element(3, _record@1), erlang:element(4, _record@1), {some, Url}, erlang:element(6, _record@1), erlang:element(7, _record@1), erlang:element(8, _record@1), erlang:element(9, _record@1), erlang:element(10, _record@1)}
            end}};

        {mention, Username} ->
            {<<"@"/utf8, Username/binary>>, {some, entity(~"mention", Offset)}};

        {custom_emoji, Emoji, Id} ->
            {Emoji, {some, begin
                _record@2 = entity(~"custom_emoji", Offset),
                {message_entity, erlang:element(2, _record@2), erlang:element(3, _record@2), erlang:element(4, _record@2), erlang:element(5, _record@2), erlang:element(6, _record@2), erlang:element(7, _record@2), {some, Id}, erlang:element(9, _record@2), erlang:element(10, _record@2)}
            end}};

        {nested, _} ->
            {~"", none}
    end.

-spec collect_entities(list(segment()), integer(), list(binary()), list(telega@model@types:message_entity())) -> {integer(), list(binary()), list(telega@model@types:message_entity())}.
collect_entities(Segments, Offset, Texts, Entities) ->
    case Segments of
        [] ->
            {Offset, Texts, Entities};

        [{nested, Inner} | Rest] ->
            {Offset@1, Texts@1, Entities@1} = collect_entities(Inner, Offset, Texts, Entities),
            collect_entities(Rest, Offset@1, Texts@1, Entities@1);

        [Segment | Rest@1] ->
            {Text, Entity} = segment_entity(Segment, Offset),
            Length = utf16_length(Text),
            Entities@2 = case {Entity, Length} of
                {_, 0} ->
                    Entities;

                {none, _} ->
                    Entities;

                {{some, Entity@1}, _} ->
                    [{message_entity, erlang:element(2, Entity@1), erlang:element(3, Entity@1), Length, erlang:element(5, Entity@1), erlang:element(6, Entity@1), erlang:element(7, Entity@1), erlang:element(8, Entity@1), erlang:element(9, Entity@1), erlang:element(10, Entity@1)} | Entities]
            end,
            collect_entities(Rest@1, Offset + Length, [Text | Texts], Entities@2)
    end.

-spec entities(formatted_text()) -> {binary(), list(telega@model@types:message_entity())}.
-doc(~" Render `FormattedText` to a plain string plus the `MessageEntity` list that
 describes its formatting.

 This is the escape-free way to send formatted text: no parse mode is
 involved, so no character in the text is special. Offsets and lengths are
 in UTF-16 code units, as the Bot API requires — an emoji outside the BMP
 counts as two.

 ```gleam
 let #(text, entities) =
   format.build()
   |> format.text(\"Result: \")
   |> format.bold_text(user_supplied)
   |> format.to_formatted
   |> format.entities
 ```

 Zero-length segments produce no entity — Telegram rejects those. A
 `Mention` renders as `@username` with a `mention` entity over it, and a
 `Nested` group contributes its children's entities without one of its own.").
entities(Formatted) ->
    {_, Texts, Entities} = collect_entities(erlang:element(2, Formatted), 0, [], []),
    {begin
        _pipe = Texts,
        _pipe@1 = lists:reverse(_pipe),
        gleam@string:join(_pipe@1, ~"")
    end, begin
        _pipe@2 = Entities,
        lists:reverse(_pipe@2)
    end}.

