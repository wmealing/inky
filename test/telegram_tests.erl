-module(telegram_tests).

%% The parts of the Gleam module telegram that don't call Telegram: the
%% monospace path for {preformatted, Text} tool results, and buttons.

-include_lib("eunit/include/eunit.hrl").

html_escape_test() ->
    ?assertEqual(<<"a &lt;b&gt; &amp;amp; c">>, telegram:html_escape(<<"a <b> &amp; c">>)).

short_table_is_one_part_test() ->
    T = <<"name  ip\nnbn   192.168.1.1">>,
    ?assertEqual([T], telegram:parts(T)).

long_table_splits_between_lines_test() ->
    Line = binary:copy(<<"x">>, 100),
    Table = iolist_to_binary(lists:join(<<"\n">>, lists:duplicate(100, Line))),
    Parts = telegram:parts(Table),
    ?assert(length(Parts) > 1),
    [?assert(byte_size(P) =< 4000) || P <- Parts],
    %% Nothing lost or reordered, and no line cut in half.
    ?assertEqual(Table, iolist_to_binary(lists:join(<<"\n">>, Parts))).

%% Blank lines are kept, the first one too.
blank_lines_test() ->
    ?assertEqual([<<"\na\n\nb">>], telegram:parts(<<"\na\n\nb">>)),
    ?assertEqual([<<>>], telegram:parts(<<>>)).

%% telega's InlineKeyboardMarkup record: rows kept, each button its label
%% and callback data.
keyboard_test() ->
    {inline_keyboard_markup, [[B1, B2]], none} =
        telegram:keyboard([[{<<"▶️"/utf8>>, <<"tv:k:Play">>}, {<<"OK">>, <<"tv:k:Confirm">>}]]),
    ?assertEqual({<<"▶️"/utf8>>, [{some, <<"tv:k:Play">>}]}, button(B1)),
    ?assertEqual({<<"OK">>, [{some, <<"tv:k:Confirm">>}]}, button(B2)).

button(B) ->
    [inline_keyboard_button, Label | Fields] = tuple_to_list(B),
    {Label, [F || F <- Fields, F =/= none]}.
