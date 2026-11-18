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

%% Updates as Telegram sends them, cut down to what inky handles.

-define(FROM, #{<<"id">> => 1, <<"is_bot">> => false, <<"first_name">> => <<"Wade">>,
                <<"username">> => <<"wmealing">>}).

message(Fields) ->
    maps:merge(#{<<"message_id">> => 5, <<"date">> => 1763452800,
                 <<"chat">> => #{<<"id">> => 42, <<"type">> => <<"private">>},
                 <<"from">> => ?FROM}, Fields).

decode(Updates) ->
    {ok, Decoded} = telegram:decode_updates(iolist_to_binary(json:encode(Updates))),
    Decoded.

text_message_test() ->
    ?assertEqual([{1, {text, 42, <<"hello">>, <<"wmealing">>, none}}],
                 decode([#{<<"update_id">> => 1, <<"message">> => message(#{<<"text">> => <<"hello">>})}])).

reply_keeps_the_text_replied_to_test() ->
    Asked = message(#{<<"text">> => <<"What should the TV say?">>}),
    ?assertMatch([{2, {text, 42, <<"hi">>, _, {some, <<"What should the TV say?">>}}}],
                 decode([#{<<"update_id">> => 2,
                           <<"message">> => message(#{<<"text">> => <<"hi">>,
                                                      <<"reply_to_message">> => Asked})}])).

no_username_is_a_stranger_test() ->
    From = maps:remove(<<"username">>, ?FROM),
    ?assertMatch([{1, {text, 42, <<"/start">>, <<>>, none}}],
                 decode([#{<<"update_id">> => 1,
                           <<"message">> => message(#{<<"text">> => <<"/start">>, <<"from">> => From})}])).

%% Nothing but text messages and button presses, and none of it a crash:
%% a photo, an edit, a stranger blocking the bot, an update no decoder knows.
others_are_other_test() ->
    ?assertEqual([{1, other}, {2, other}, {3, other}, {4, other}],
                 decode([#{<<"update_id">> => 1, <<"message">> => message(#{<<"photo">> => []})},
                         #{<<"update_id">> => 2, <<"edited_message">> => message(#{<<"text">> => <<"x">>})},
                         #{<<"update_id">> => 3, <<"my_chat_member">> => #{}},
                         #{<<"update_id">> => 4, <<"something_new">> => 1}])).

button_test() ->
    Press = #{<<"id">> => <<"99">>, <<"from">> => ?FROM, <<"chat_instance">> => <<"c">>,
              <<"data">> => <<"tv:k:Play">>, <<"message">> => message(#{<<"text">> => <<"TV">>})},
    ?assertEqual([{7, {button, <<"99">>, <<"tv:k:Play">>, <<"wmealing">>, {some, {42, 5}}}}],
                 decode([#{<<"update_id">> => 7, <<"callback_query">> => Press}])),
    %% Under a message too old for Telegram to send.
    Old = Press#{<<"message">> => #{<<"chat">> => #{<<"id">> => 42, <<"type">> => <<"private">>},
                                    <<"message_id">> => 5, <<"date">> => 0}},
    ?assertMatch([{8, {button, <<"99">>, _, _, none}}],
                 decode([#{<<"update_id">> => 8, <<"callback_query">> => Old}])).
