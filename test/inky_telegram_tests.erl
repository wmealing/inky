-module(inky_telegram_tests).

%% The monospace path for {preformatted, Text} tool results.

-include_lib("eunit/include/eunit.hrl").

html_escape_test() ->
    ?assertEqual(<<"a &lt;b&gt; &amp;amp; c">>, inky_telegram:html_escape(<<"a <b> &amp; c">>)).

short_table_is_one_part_test() ->
    T = <<"name  ip\nnbn   192.168.1.1">>,
    ?assertEqual([T], inky_telegram:pre_parts(T)).

long_table_splits_between_lines_test() ->
    Line = binary:copy(<<"x">>, 100),
    Table = iolist_to_binary(lists:join(<<"\n">>, lists:duplicate(100, Line))),
    Parts = inky_telegram:pre_parts(Table),
    ?assert(length(Parts) > 1),
    [?assert(byte_size(P) =< 4000) || P <- Parts],
    %% Nothing lost or reordered, and no line cut in half.
    ?assertEqual(Table, iolist_to_binary(lists:join(<<"\n">>, Parts))).

markup_test() ->
    ?assertEqual(#{inline_keyboard => [[#{text => <<"▶️"/utf8>>, callback_data => <<"tv:k:Play">>},
                                        #{text => <<"OK">>, callback_data => <<"tv:k:Confirm">>}]]},
                 inky_telegram:markup([[{"▶️", <<"tv:k:Play">>}, {"OK", <<"tv:k:Confirm">>}]])).

%% Only transport failures rebuild the pool and retry; Telegram's own
%% refusals would just fail again.
connection_lost_test() ->
    ?assert(inky_telegram:connection_lost({error, http, {stream_error, closed}})),
    ?assert(inky_telegram:connection_lost({error, crashed, {error, {badmatch, x}}})),
    ?assertNot(inky_telegram:connection_lost({error, telegram, {400, 400, <<"Bad Request">>}})),
    ?assertNot(inky_telegram:connection_lost({ok, #{}})),
    ?assertNot(inky_telegram:connection_lost(ok)).
