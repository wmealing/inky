-module(inky_png).

%% A small raster canvas and PNG encoder, so the bot can send a chart as an
%% image without anything installed on the NUC (no gnuplot, no NIFs).
%%
%%   C0 = inky_png:new(800, 600, {255, 255, 255}),
%%   C1 = inky_png:rect(C0, X, Y, W, H, {214, 69, 65}),
%%   C2 = inky_png:text(C1, X, Y, Scale, Colour, "track_bt 3"),
%%   Png = inky_png:encode(C2).
%%
%% Drawing only records filled rectangles, in order; encode/1 paints them
%% row by row, later ones over earlier ones, anything off the canvas
%% clipped. Text is a built-in 5x7 font, upper case only (lower case is
%% drawn as upper, anything it has no glyph for as `?'), each glyph pixel
%% a Scale x Scale square, 6 x Scale wide a character with the gap.

-export([new/3, rect/6, text/6, text_width/2, line_height/1, encode/1]).

-record(canvas, {w, h, bg, rects = []}).   %% rects newest first

-type colour() :: {byte(), byte(), byte()}.
-opaque canvas() :: #canvas{}.
-export_type([canvas/0, colour/0]).

-spec new(pos_integer(), pos_integer(), colour()) -> canvas().
new(W, H, Bg) ->
    #canvas{w = W, h = H, bg = Bg}.

-spec rect(canvas(), integer(), integer(), integer(), integer(), colour()) -> canvas().
rect(C, _X, _Y, W, H, _Colour) when W =< 0; H =< 0 -> C;
rect(#canvas{rects = Rs} = C, X, Y, W, H, Colour) ->
    C#canvas{rects = [{round(X), round(Y), round(W), round(H), Colour} | Rs]}.

%% Each row of a glyph as runs of set pixels, so a character costs a few
%% rectangles rather than one per pixel.
-spec text(canvas(), integer(), integer(), pos_integer(), colour(), unicode:chardata()) -> canvas().
text(C, X, Y, Scale, Colour, Text) ->
    Chars = string:uppercase(unicode:characters_to_list(Text)),
    {C1, _} = lists:foldl(
                fun(Ch, {Acc, Cx}) ->
                        Rows = glyph(Ch),
                        Acc1 = lists:foldl(
                                 fun({Ry, Bits}, A) ->
                                         lists:foldl(fun({Rx, Len}, A2) ->
                                                             rect(A2, Cx + Rx * Scale, Y + Ry * Scale,
                                                                  Len * Scale, Scale, Colour)
                                                     end, A, runs(Bits))
                                 end, Acc, lists:zip(lists:seq(0, 6), Rows)),
                        {Acc1, Cx + 6 * Scale}
                end, {C, X}, Chars),
    C1.

-spec text_width(unicode:chardata(), pos_integer()) -> non_neg_integer().
text_width(Text, Scale) ->
    case string:length(Text) of
        0 -> 0;
        N -> N * 6 * Scale - Scale
    end.

-spec line_height(pos_integer()) -> pos_integer().
line_height(Scale) -> 9 * Scale.

%% Truecolour, 8 bits a channel, no filtering: charts are mostly flat
%% colour, which deflate takes down to a few KB regardless.
-spec encode(canvas()) -> binary().
encode(#canvas{w = W, h = H, bg = Bg, rects = Rs}) ->
    ByRow = spans(lists:reverse(Rs), W, H),
    Blank = binary:copy(rgb(Bg), W),
    Raw = [[0, paint(maps:get(Y, ByRow, []), Blank)] || Y <- lists:seq(0, H - 1)],
    iolist_to_binary([<<137, "PNG", 13, 10, 26, 10>>,
                      chunk(<<"IHDR">>, <<W:32, H:32, 8, 2, 0, 0, 0>>),
                      chunk(<<"IDAT">>, zlib:compress(Raw)),
                      chunk(<<"IEND">>, <<>>)]).

%%--------------------------------------------------------------------

%% Row => [{X, Width, Colour}], clipped, in drawing order.
spans(Rects, W, H) ->
    Rev = lists:foldl(
            fun({X, Y, Rw, Rh, Colour}, Acc) ->
                    X0 = max(0, X), X1 = min(W, X + Rw),
                    Y0 = max(0, Y), Y1 = min(H, Y + Rh),
                    case X1 > X0 andalso Y1 > Y0 of
                        false -> Acc;
                        true ->
                            Span = {X0, X1 - X0, Colour},
                            lists:foldl(fun(Row, A) ->
                                                maps:update_with(Row, fun(L) -> [Span | L] end,
                                                                 [Span], A)
                                        end, Acc, lists:seq(Y0, Y1 - 1))
                    end
            end, #{}, Rects),
    maps:map(fun(_, L) -> lists:reverse(L) end, Rev).

paint(Spans, Row) ->
    lists:foldl(fun({X, Len, Colour}, R) ->
                        <<Pre:(X * 3)/binary, _:(Len * 3)/binary, Post/binary>> = R,
                        <<Pre/binary, (binary:copy(rgb(Colour), Len))/binary, Post/binary>>
                end, Row, Spans).

rgb({R, G, B}) -> <<R, G, B>>.

chunk(Type, Data) ->
    [<<(byte_size(Data)):32>>, Type, Data, <<(erlang:crc32([Type, Data])):32>>].

%% The set pixels of a 5-bit row as {FirstColumn, Length} runs, left first.
runs(Bits) ->
    runs(Bits, 0, []).

runs(_Bits, 5, Acc) -> lists:reverse(Acc);
runs(Bits, Col, Acc) ->
    case Bits band (16 bsr Col) of
        0 -> runs(Bits, Col + 1, Acc);
        _ ->
            Len = run_length(Bits, Col),
            runs(Bits, Col + Len, [{Col, Len} | Acc])
    end.

run_length(Bits, Col) when Col < 5 ->
    case Bits band (16 bsr Col) of
        0 -> 0;
        _ -> 1 + run_length(Bits, Col + 1)
    end;
run_length(_, _) -> 0.

%% 5x7, top row first, the leftmost pixel the high bit.
glyph($A) -> [2#01110, 2#10001, 2#10001, 2#11111, 2#10001, 2#10001, 2#10001];
glyph($B) -> [2#11110, 2#10001, 2#10001, 2#11110, 2#10001, 2#10001, 2#11110];
glyph($C) -> [2#01110, 2#10001, 2#10000, 2#10000, 2#10000, 2#10001, 2#01110];
glyph($D) -> [2#11110, 2#10001, 2#10001, 2#10001, 2#10001, 2#10001, 2#11110];
glyph($E) -> [2#11111, 2#10000, 2#10000, 2#11110, 2#10000, 2#10000, 2#11111];
glyph($F) -> [2#11111, 2#10000, 2#10000, 2#11110, 2#10000, 2#10000, 2#10000];
glyph($G) -> [2#01110, 2#10001, 2#10000, 2#10111, 2#10001, 2#10001, 2#01111];
glyph($H) -> [2#10001, 2#10001, 2#10001, 2#11111, 2#10001, 2#10001, 2#10001];
glyph($I) -> [2#01110, 2#00100, 2#00100, 2#00100, 2#00100, 2#00100, 2#01110];
glyph($J) -> [2#00111, 2#00010, 2#00010, 2#00010, 2#00010, 2#10010, 2#01100];
glyph($K) -> [2#10001, 2#10010, 2#10100, 2#11000, 2#10100, 2#10010, 2#10001];
glyph($L) -> [2#10000, 2#10000, 2#10000, 2#10000, 2#10000, 2#10000, 2#11111];
glyph($M) -> [2#10001, 2#11011, 2#10101, 2#10101, 2#10001, 2#10001, 2#10001];
glyph($N) -> [2#10001, 2#10001, 2#11001, 2#10101, 2#10011, 2#10001, 2#10001];
glyph($O) -> [2#01110, 2#10001, 2#10001, 2#10001, 2#10001, 2#10001, 2#01110];
glyph($P) -> [2#11110, 2#10001, 2#10001, 2#11110, 2#10000, 2#10000, 2#10000];
glyph($Q) -> [2#01110, 2#10001, 2#10001, 2#10001, 2#10101, 2#10010, 2#01101];
glyph($R) -> [2#11110, 2#10001, 2#10001, 2#11110, 2#10100, 2#10010, 2#10001];
glyph($S) -> [2#01111, 2#10000, 2#10000, 2#01110, 2#00001, 2#00001, 2#11110];
glyph($T) -> [2#11111, 2#00100, 2#00100, 2#00100, 2#00100, 2#00100, 2#00100];
glyph($U) -> [2#10001, 2#10001, 2#10001, 2#10001, 2#10001, 2#10001, 2#01110];
glyph($V) -> [2#10001, 2#10001, 2#10001, 2#10001, 2#10001, 2#01010, 2#00100];
glyph($W) -> [2#10001, 2#10001, 2#10001, 2#10101, 2#10101, 2#10101, 2#01010];
glyph($X) -> [2#10001, 2#10001, 2#01010, 2#00100, 2#01010, 2#10001, 2#10001];
glyph($Y) -> [2#10001, 2#10001, 2#01010, 2#00100, 2#00100, 2#00100, 2#00100];
glyph($Z) -> [2#11111, 2#00001, 2#00010, 2#00100, 2#01000, 2#10000, 2#11111];
glyph($0) -> [2#01110, 2#10001, 2#10011, 2#10101, 2#11001, 2#10001, 2#01110];
glyph($1) -> [2#00100, 2#01100, 2#00100, 2#00100, 2#00100, 2#00100, 2#01110];
glyph($2) -> [2#01110, 2#10001, 2#00001, 2#00010, 2#00100, 2#01000, 2#11111];
glyph($3) -> [2#11111, 2#00010, 2#00100, 2#00010, 2#00001, 2#10001, 2#01110];
glyph($4) -> [2#00010, 2#00110, 2#01010, 2#10010, 2#11111, 2#00010, 2#00010];
glyph($5) -> [2#11111, 2#10000, 2#11110, 2#00001, 2#00001, 2#10001, 2#01110];
glyph($6) -> [2#00110, 2#01000, 2#10000, 2#11110, 2#10001, 2#10001, 2#01110];
glyph($7) -> [2#11111, 2#00001, 2#00010, 2#00100, 2#01000, 2#01000, 2#01000];
glyph($8) -> [2#01110, 2#10001, 2#10001, 2#01110, 2#10001, 2#10001, 2#01110];
glyph($9) -> [2#01110, 2#10001, 2#10001, 2#01111, 2#00001, 2#00010, 2#01100];
glyph($\s) -> [0, 0, 0, 0, 0, 0, 0];
glyph($.) -> [0, 0, 0, 0, 0, 2#01100, 2#01100];
glyph($,) -> [0, 0, 0, 0, 2#01100, 2#00100, 2#01000];
glyph($:) -> [0, 2#01100, 2#01100, 0, 2#01100, 2#01100, 0];
glyph($;) -> [0, 2#01100, 2#01100, 0, 2#01100, 2#00100, 2#01000];
glyph($-) -> [0, 0, 0, 2#11111, 0, 0, 0];
glyph($_) -> [0, 0, 0, 0, 0, 0, 2#11111];
glyph($/) -> [2#00001, 2#00001, 2#00010, 2#00100, 2#01000, 2#10000, 2#10000];
glyph($() -> [2#00010, 2#00100, 2#01000, 2#01000, 2#01000, 2#00100, 2#00010];
glyph($)) -> [2#01000, 2#00100, 2#00010, 2#00010, 2#00010, 2#00100, 2#01000];
glyph($%) -> [2#11000, 2#11001, 2#00010, 2#00100, 2#01000, 2#10011, 2#00011];
glyph($!) -> [2#00100, 2#00100, 2#00100, 2#00100, 2#00100, 0, 2#00100];
glyph($') -> [2#00100, 2#00100, 2#01000, 0, 0, 0, 0];
glyph($") -> [2#01010, 2#01010, 0, 0, 0, 0, 0];
glyph($+) -> [0, 2#00100, 2#00100, 2#11111, 2#00100, 2#00100, 0];
glyph($=) -> [0, 0, 2#11111, 0, 2#11111, 0, 0];
glyph($<) -> [2#00010, 2#00100, 2#01000, 2#10000, 2#01000, 2#00100, 2#00010];
glyph($>) -> [2#01000, 2#00100, 2#00010, 2#00001, 2#00010, 2#00100, 2#01000];
glyph($#) -> [2#01010, 2#01010, 2#11111, 2#01010, 2#11111, 2#01010, 2#01010];
glyph($*) -> [0, 2#00100, 2#10101, 2#01110, 2#10101, 2#00100, 0];
glyph($[) -> [2#01110, 2#01000, 2#01000, 2#01000, 2#01000, 2#01000, 2#01110];
glyph($]) -> [2#01110, 2#00010, 2#00010, 2#00010, 2#00010, 2#00010, 2#01110];
glyph(${) -> [2#00010, 2#00100, 2#00100, 2#01000, 2#00100, 2#00100, 2#00010];
glyph($}) -> [2#01000, 2#00100, 2#00100, 2#00010, 2#00100, 2#00100, 2#01000];
glyph($|) -> [2#00100, 2#00100, 2#00100, 2#00100, 2#00100, 2#00100, 2#00100];
glyph($@) -> [2#01110, 2#10001, 2#10111, 2#10101, 2#10111, 2#10000, 2#01110];
glyph($&) -> [2#01100, 2#10010, 2#10100, 2#01000, 2#10101, 2#10010, 2#01101];
glyph($~) -> [0, 0, 2#01000, 2#10101, 2#00010, 0, 0];
glyph(_) -> [2#01110, 2#10001, 2#00001, 2#00010, 2#00100, 0, 2#00100].
