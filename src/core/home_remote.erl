-module(home_remote).

%% /remote: everything inky can switch, as buttons under one Telegram
%% message, the way bravia_remote is for the TV alone.
%%
%% The first page picks a device; each device's page has its controls, and
%% a way back. The TV's page is bravia_remote's own (its tv:* presses stay
%% bravia_remote's), so there's one TV remote, reachable both ways.
%%
%% The pages and what each button means are home_remote_pages (Gleam,
%% gleam/src/home_remote_pages.gleam); this module does what a press asks.
%% Plugs and machines go by position, so the list is fetched again on the
%% press.
%%
%% Everything acts the way typing does: plugs and laundry through
%% inky_controllers:perform/1 (so each press is in data/controllers.log
%% like a model's call), the Hub through cast_command's /hub. Starting or
%% stopping a machine waits for a yes, as samsung_controller asks; here
%% the yes is a button.
%%
%% Saying something on the Hub works like the TV's Type button: Say sends
%% prompt/0 with the reply box open, and reply/2 (in inky:routes/0) speaks
%% the message that replies to it.

-export([handle/2, callback/2, reply/2, prompt/0]).

handle(Text, _Ctx) ->
    case slash_command:parse(Text, [<<"/remote">>, <<"/remotes">>]) of
        {ok, bare} ->
            {reply_keyboard, <<"Remote: pick something to control">>, home_remote_pages:home()};
        _ -> pass
    end.

%% A button pressed, answered as bravia_remote:callback/2 is.
-spec callback(binary(), map()) -> {answer, binary()} | {answer, binary(), list()}
                                   | {ask, binary(), binary()} | pass.
callback(Data, _Ctx) ->
    case home_remote_pages:parse(Data) of
        {ok, Action} -> act(Action);
        {error, nil} -> pass
    end.

act({show_page, home}) -> {answer, <<>>, home_remote_pages:home()};
act({show_page, tv}) ->
    case bravia:configured() of
        true -> {answer, <<>>, bravia_remote:main()};
        false -> {answer, bravia_command:run(help)}
    end;
act({show_page, plugs}) ->
    case tuya_plug:all() of
        [] -> {answer, tuya_command:overview()};
        Plugs -> {answer, <<>>, home_remote_pages:plugs([N || #{name := N} <- Plugs])}
    end;
act({show_page, hub}) ->
    case track:address(google_cast) of
        undefined -> {answer, hub_text(<<"help">>)};
        _ -> {answer, <<>>, home_remote_pages:hub()}
    end;
act({show_page, laundry}) ->
    case machines() of
        {ok, []} -> {answer, <<"No Samsung washer or dryer found on the SmartThings account.">>};
        {ok, Ms} -> {answer, <<>>, home_remote_pages:laundry([L || #{label := L} <- Ms])};
        {error, Why} -> {answer, Why}
    end;
act({plug_status, I}) ->
    with_plug(I, fun(Name) -> {answer, plug_status(Name)} end);
act({plug, I, On}) ->
    with_plug(I, fun(Name) -> {answer, plug_switch(Name, false, On)} end);
act({usb, I, On}) ->
    with_plug(I, fun(Name) -> {answer, plug_switch(Name, true, On)} end);
act({hub_key, Args}) -> {answer, hub_text(Args)};
act(hub_say) -> {ask, <<>>, prompt()};
act({machine_ask, I, Action}) ->
    with_machine(I, fun(Label) -> {answer, <<>>, home_remote_pages:confirm(I, Action, Label)} end);
act({machine, I, Action}) ->
    %% Back to the machines either way, so a yes can't be pressed twice.
    with_machine(I, fun(Label) ->
                            Do = home_remote_pages:action_name(Action),
                            Result = text(inky_controllers:perform(
                                            {samsung_controller, Do, #{<<"device">> => Label}})),
                            {answer, Result, laundry_page()}
                    end).

-spec prompt() -> binary().
prompt() ->
    <<"What should the Hub say? Reply with the text.">>.

%% A message replying to prompt/0: say it on the Hub.
reply(Text, Ctx) ->
    case maps:get(reply_to, Ctx, undefined) =:= prompt() of
        true -> {reply, hub_text(<<"say ", Text/binary>>)};
        false -> pass
    end.

hub_text(Args) ->
    {reply, T} = cast_command:handle(<<"/hub ", Args/binary>>, #{}),
    T.

plug_switch(Name, Usb, On) ->
    Action = case On of true -> <<"on">>; false -> <<"off">> end,
    text(inky_controllers:perform({tuya_controller, Action,
                                   #{<<"device">> => Name, <<"usb">> => Usb}})).

plug_status(Name) ->
    case tuya_plug:find(Name) of
        {ok, Plug} ->
            case tuya_plug:status(Plug) of
                {ok, S} -> tuya_command:describe(Name, S);
                {error, Why} -> iolist_to_binary([Name, ": ", tuya_command:problem(Why)])
            end;
        {error, Why} ->
            tuya_command:problem(Why)
    end.

%% The plug at position I of a fresh list, by its name.
with_plug(I, Fun) ->
    Names = [N || #{name := N} <- tuya_plug:all()],
    case I < length(Names) of
        true -> Fun(lists:nth(I + 1, Names));
        false -> stale()
    end.

with_machine(I, Fun) ->
    case machines() of
        {ok, Ms} when I < length(Ms) ->
            #{label := L} = lists:nth(I + 1, Ms),
            Fun(L);
        {ok, _} -> stale();
        {error, Why} -> {answer, Why}
    end.

laundry_page() ->
    case machines() of
        {ok, Ms} -> home_remote_pages:laundry([L || #{label := L} <- Ms]);
        {error, _} -> home_remote_pages:home()
    end.

stale() ->
    {answer, <<"That list has changed; open the page again.">>}.

%% The washers and dryers, in the order samsung_controller picks among.
machines() ->
    case smartthings:devices() of
        {ok, All} -> {ok, [D || #{kind := K} = D <- All, K =/= other]};
        {error, not_configured} -> {error, <<"SmartThings isn't set up, so I can't reach the machines.">>};
        {error, token_rejected} -> {error, <<"SmartThings rejected the token (it may have expired).">>};
        {error, Reason} ->
            {error, iolist_to_binary(io_lib:format("Couldn't reach SmartThings: ~0p", [Reason]))}
    end.

text({_, T}) -> iolist_to_binary(T);
text(T) -> iolist_to_binary(T).
