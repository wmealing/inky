-module(bravia_remote).

%% /tv remote: the Sony TV's remote as buttons under one Telegram message.
%%
%% Pressing a button sends a callback (handled by callback/2, from inky),
%% not a chat message, so using the remote doesn't fill the chat: the
%% result shows as Telegram's brief notice over it. The pages (inputs, apps,
%% every other key the TV lists) replace the buttons on the same message.
%%
%% Callback data, under Telegram's 64-byte cap:
%%   tv:k:<Key>        press a remote key, by the TV's name for it
%%   tv:v:up | down    volume step       tv:on | tv:off   power
%%   tv:s              status            tv:i:<N> | tv:a:<N>  input/app N
%%   tv:t              ask for text to type on the TV
%%   tv:p:main | inputs | apps | more:<Page>   show a page
%% and r:p:home, the way back to /remote's first page (home_remote's).
%% Inputs and apps go by position, since app titles can run long; the list
%% is fetched again on the press.
%%
%% Everything acts through bravia_command:run/1, so the wording and the
%% advice when something is missing are the same as typing /tv.
%%
%% Typing: the Type button sends prompt/0 with Telegram's reply box open
%% (force_reply). A message replying to that prompt is typed on the TV by
%% reply/2 (in inky:routes/0), so no state is kept between the two
%% (is_reply/1 tells such a reply).

-export([message/0, callback/2, reply/2, is_reply/1, prompt/0]).
%% Pure, for tests.
-export([main/0, more/2, list_page/3, parse/1]).

-define(VOLUME_STEP, <<"2">>).
-define(MORE_PER_PAGE, 24).
-define(MORE_COLUMNS, 3).
-define(MAX_LISTED, 90).                %% Telegram allows 100 buttons a message
-define(DATA_MAX, 64).

%% Keys on the main page, and ones no one wants a button for (digits,
%% shop demo modes, inputs the TV hasn't got), left off the "more" pages.
-define(ON_MAIN, [<<"Play">>, <<"Pause">>, <<"Stop">>, <<"Rewind">>, <<"Forward">>,
                  <<"Prev">>, <<"Next">>, <<"Home">>, <<"Options">>, <<"Up">>, <<"Down">>,
                  <<"Left">>, <<"Right">>, <<"Confirm">>, <<"Return">>, <<"Exit">>,
                  <<"Mute">>, <<"VolumeUp">>, <<"VolumeDown">>, <<"ChannelUp">>,
                  <<"ChannelDown">>]).
%% (BS, CS, Ddata and the like are Japanese broadcast keys.)
-define(HIDDEN_PREFIXES, ["Num", "PartnerApp", "Demo", "ShopRemote", "Analog", "Component",
                          "Video", "Flash", "Football", "TvPower", "PowerOff", "WakeUp",
                          "BS", "CS", "Ddata", "DOT", "DUX", "PAP", "TenKey", "OneTouch",
                          "Mode3D", "Tv_Radio", "TvAnalog", "TvSatellite"]).

%% The reply to "/tv remote".
-spec message() -> {reply_keyboard, binary(), list()} | {reply, binary()}.
message() ->
    case bravia:configured() of
        true -> {reply_keyboard, <<"TV remote">>, main()};
        false -> {reply, bravia_command:run(help)}
    end.

%% A button pressed: {answer, Notice} or {answer, Notice, NewButtons}, or
%% pass when the press isn't one of ours.
%% {ask, Notice, Prompt}: send Prompt with the reply box open.
-spec callback(binary(), map()) -> {answer, binary()} | {answer, binary(), list()}
                                   | {ask, binary(), binary()} | pass.
callback(Data, _Ctx) ->
    case parse(Data) of
        pass -> pass;
        Action -> act(Action)
    end.

-spec parse(binary()) -> term().
parse(Data) ->
    case binary:split(Data, <<":">>, [global]) of
        [<<"tv">>, <<"k">>, Key] when Key =/= <<>> -> {key, Key};
        [<<"tv">>, <<"v">>, <<"up">>] -> {volume, <<"+", ?VOLUME_STEP/binary>>};
        [<<"tv">>, <<"v">>, <<"down">>] -> {volume, <<"-", ?VOLUME_STEP/binary>>};
        [<<"tv">>, <<"on">>] -> {power, true};
        [<<"tv">>, <<"off">>] -> {power, false};
        [<<"tv">>, <<"s">>] -> status;
        [<<"tv">>, <<"t">>] -> type;
        [<<"tv">>, <<"i">>, N] -> index(input, N);
        [<<"tv">>, <<"a">>, N] -> index(app, N);
        [<<"tv">>, <<"p">>, <<"main">>] -> {page, main};
        [<<"tv">>, <<"p">>, <<"inputs">>] -> {page, inputs};
        [<<"tv">>, <<"p">>, <<"apps">>] -> {page, apps};
        [<<"tv">>, <<"p">>, <<"more">>, N] -> index(more, N);
        _ -> pass
    end.

index(Kind, N) ->
    try binary_to_integer(N) of
        I when I >= 0 -> {Kind, I};
        _ -> pass
    catch _:_ -> pass
    end.

act({key, Key}) -> {answer, bravia_command:run({key, Key, 1})};
act({volume, Step}) -> {answer, bravia_command:run({volume_by, binary_to_integer(Step)})};
act({power, On}) -> {answer, bravia_command:run({power, On})};
act(status) -> {answer, bravia_command:run(status)};
act(type) -> {ask, <<>>, prompt()};
act({input, I}) -> pick(bravia:all_inputs(), I, input);
act({app, I}) -> pick(bravia:apps(), I, app);
act({page, main}) -> {answer, <<>>, main()};
act({page, inputs}) ->
    listed(bravia:all_inputs(), fun(Is) -> list_page(Is, <<"tv:i:">>, 2) end);
act({page, apps}) ->
    listed(bravia:apps(), fun(As) -> list_page(As, <<"tv:a:">>, 2) end);
act({more, Page}) ->
    listed(bravia:remote_keys(), fun(Ks) -> more(Ks, Page) end).

-spec prompt() -> binary().
prompt() ->
    <<"What should I type on the TV? Reply with the text.">>.

%% A message replying to prompt/0: type it on the TV.
reply(Text, Ctx) ->
    case is_reply(Ctx) of
        true -> {reply, bravia_command:run({type, Text})};
        false -> pass
    end.

-spec is_reply(map()) -> boolean().
is_reply(Ctx) ->
    maps:get(reply_to, Ctx, undefined) =:= prompt().

%% The input or app at position I of a fresh list, chosen by its title.
pick({ok, Xs}, I, Kind) when I < length(Xs) ->
    #{title := T} = lists:nth(I + 1, Xs),
    {answer, bravia_command:run({Kind, T})};
pick({ok, _}, _I, _Kind) ->
    {answer, <<"That list has changed; open the page again.">>};
pick(Err, _I, _Kind) ->
    {answer, bravia_command:problem(Err)}.

%% A page made from something fetched from the TV, or what went wrong.
listed({ok, Xs}, Page) ->
    {answer, <<>>, Page(Xs)};
listed(Err, _Page) ->
    {answer, bravia_command:problem(Err)}.

%%--------------------------------------------------------------------
%% Pages (pure)
%%--------------------------------------------------------------------

main() ->
    [[{"⏻ On", <<"tv:on">>}, {"⏻ Off", <<"tv:off">>}, {"ℹ️ Status", <<"tv:s">>}],
     [{"⏪", <<"tv:k:Rewind">>}, {"▶️", <<"tv:k:Play">>}, {"⏸", <<"tv:k:Pause">>},
      {"⏹", <<"tv:k:Stop">>}, {"⏩", <<"tv:k:Forward">>}],
     [{"⏮ Prev", <<"tv:k:Prev">>}, {"⏭ Next", <<"tv:k:Next">>}],
     [{"🏠 Home", <<"tv:k:Home">>}, {"▲", <<"tv:k:Up">>}, {"⚙️ Options", <<"tv:k:Options">>}],
     [{"◀", <<"tv:k:Left">>}, {"OK", <<"tv:k:Confirm">>}, {"▶", <<"tv:k:Right">>}],
     [{"↩️ Back", <<"tv:k:Return">>}, {"▼", <<"tv:k:Down">>}, {"✖️ Exit", <<"tv:k:Exit">>}],
     [{"🔉 Vol −", <<"tv:v:down">>}, {"🔇 Mute", <<"tv:k:Mute">>}, {"🔊 Vol +", <<"tv:v:up">>}],
     [{"CH −", <<"tv:k:ChannelDown">>}, {"CH +", <<"tv:k:ChannelUp">>}],
     [{"📥 Inputs", <<"tv:p:inputs">>}, {"📱 Apps", <<"tv:p:apps">>},
      {"⌨️ Type", <<"tv:t">>}, {"⋯ More", <<"tv:p:more:0">>}],
     [{"« All remotes", <<"r:p:home">>}]].

%% The TV's other keys, ?MORE_PER_PAGE to a page, with paging and a way back.
-spec more([{binary(), binary()}], non_neg_integer()) -> list().
more(Keys, Page) ->
    Names = [N || {N, _} <- Keys, not lists:member(N, ?ON_MAIN), not hidden(N),
                  byte_size(N) + 5 =< ?DATA_MAX],
    Pages = max(1, (length(Names) + ?MORE_PER_PAGE - 1) div ?MORE_PER_PAGE),
    P = min(Page, Pages - 1),
    Shown = lists:sublist(Names, P * ?MORE_PER_PAGE + 1, ?MORE_PER_PAGE),
    rows([{N, <<"tv:k:", N/binary>>} || N <- Shown], ?MORE_COLUMNS)
        ++ [[{"‹", page_data(P - 1)} || P > 0]
            ++ [{"« Remote", <<"tv:p:main">>}]
            ++ [{"›", page_data(P + 1)} || P < Pages - 1]].

page_data(P) ->
    <<"tv:p:more:", (integer_to_binary(P))/binary>>.

hidden(Name) ->
    S = binary_to_list(Name),
    lists:any(fun(Prefix) -> lists:prefix(Prefix, S) end, ?HIDDEN_PREFIXES).

%% Inputs or apps ([#{title}]) as buttons, Columns to a row, by position.
%% A connected input is marked.
-spec list_page([map()], binary(), pos_integer()) -> list().
list_page(Xs, Prefix, Columns) ->
    Numbered = lists:zip(lists:seq(0, length(Xs) - 1), Xs),
    Buttons = [{[case X of #{connected := true} -> "● "; _ -> "" end, T],
                <<Prefix/binary, (integer_to_binary(I))/binary>>}
               || {I, #{title := T} = X} <- lists:sublist(Numbered, ?MAX_LISTED)],
    rows(Buttons, Columns) ++ [[{"« Remote", <<"tv:p:main">>}]].

rows([], _N) -> [];
rows(Buttons, N) when length(Buttons) =< N -> [Buttons];
rows(Buttons, N) ->
    {Row, Rest} = lists:split(N, Buttons),
    [Row | rows(Rest, N)].
