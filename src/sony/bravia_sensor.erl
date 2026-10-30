-module(bravia_sensor).

%% The Sony BRAVIA TV: on or in standby, what's on, volume, and which inputs
%% have something plugged in. Through bravia, the TV's REST API.
%%
%% Works in stages, so it is useful before everything is set up:
%%   - no `bravia' host or mac: reports that it isn't set up;
%%   - no key (psk): power, volume and connected inputs, which the TV gives
%%     to anyone, plus a note that the key would show what's playing;
%%   - with the key: what's playing too -- an input, a channel and its
%%     programme, or "an app" (the TV won't say which app).
%% A TV that can't be reached (unplugged, off the network) is a failed read;
%% the sensor server keeps the last reading, with its age.

-behaviour(inky_sensor).

-export([name/0, description/0, interval/0, init/0, read/1, format/1,
         read_timeout/0, keywords/0]).

name() -> <<"tv">>.

description() ->
    <<"The Sony BRAVIA TV: on or in standby, what's playing (input, channel, "
      "programme), volume and mute, and which inputs have something connected.">>.

interval() -> inky_env:get([bravia, interval], 60000).

%% Up to four calls, each capped at 5s.
read_timeout() -> 20000.

keywords() ->
    [<<"tv">>, <<"television">>, <<"telly">>, <<"bravia">>, <<"sony">>, <<"watching">>].

init() ->
    {ok, #{model => undefined}}.

read(State) ->
    case bravia:configured() of
        false ->
            {ok, #{configured => false}, State};
        true ->
            case bravia:power() of
                {ok, Power} ->
                    State1 = model(State),
                    {ok, reading(Power, State1), State1};
                {error, _} = Err ->
                    Err
            end
    end.

reading(Power, #{model := Model}) ->
    On = Power =:= active,
    #{configured => true,
      model => Model,
      power => Power,
      inputs => ok_or(bravia:inputs(), []),
      volume => case On of true -> ok_or(bravia:volume(), undefined); false -> undefined end,
      playing => case {On, bravia:has_key()} of
                     {false, _} -> undefined;
                     {true, false} -> needs_key;
                     {true, true} -> playing(bravia:playing())
                 end}.

playing({ok, P}) -> P;
playing({error, app_open}) -> app;
playing({error, needs_key}) -> bad_key;    %% a key is set, but the TV refuses it
playing({error, _}) -> undefined.

%% Asked once: it doesn't change.
model(#{model := undefined} = State) ->
    State#{model => ok_or(bravia:model(), undefined)};
model(State) ->
    State.

ok_or({ok, V}, _Default) -> V;
ok_or(_, Default) -> Default.

format(#{configured := false}) ->
    <<"The TV isn't set up: give its address as {bravia, [{host, \"192.168.1.170\"}]} "
      "(or {mac, ...}) in the inky settings.">>;
format(#{power := Power} = R) ->
    Name = case maps:get(model, R, undefined) of
               undefined -> "Sony TV";
               M -> ["Sony TV (", M, ")"]
           end,
    State = case Power of
                active -> ["on", playing_text(maps:get(playing, R)), volume_text(maps:get(volume, R))];
                standby -> "in standby";
                Other -> ["power ", Other]
            end,
    Inputs = case maps:get(inputs, R, []) of
                 [] -> "";
                 Is -> [". Connected inputs: ", lists:join(", ", Is)]
             end,
    Note = case maps:get(playing, R) of
               needs_key -> ". (Set the TV's IP-control key, bravia psk, to see what's playing)";
               bad_key -> ". (The TV refused the IP-control key: check bravia psk)";
               _ -> ""
           end,
    unicode:characters_to_binary([Name, ": ", State, Inputs, Note, "."]).

playing_text(#{kind := broadcast} = P) ->
    [", watching ",
     lists:join(" ", [X || X <- [case maps:get(channel, P, undefined) of
                                     undefined -> undefined;
                                     C -> ["channel ", C]
                                 end,
                                 maps:get(title, P, undefined)], X =/= undefined]),
     case maps:get(programme, P, undefined) of
         undefined -> "";
         Prog -> [" (", Prog, ")"]
     end];
playing_text(#{title := T}) -> [", showing ", T];
playing_text(app) -> ", in an app";
playing_text(_) -> "".

volume_text(#{volume := V, mute := true}) when is_integer(V) -> [", volume ", integer_to_list(V), " (muted)"];
volume_text(#{volume := V}) when is_integer(V) -> [", volume ", integer_to_list(V)];
volume_text(_) -> "".
