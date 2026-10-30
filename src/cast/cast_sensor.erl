-module(cast_sensor).

%% A Google Cast display or speaker (the living-room Nest Hub): what it's
%% showing or playing, and its volume. Through cast, no account needed.
%%
%% Settings: {google_cast, [{mac, "3c:31:74:01:ba:87"}]} (or {host, ...}).
%% Unconfigured, it says so rather than failing.

-behaviour(inky_sensor).

-export([name/0, description/0, interval/0, init/0, read/1, format/1,
         read_timeout/0, keywords/0]).

name() -> <<"display">>.

description() ->
    <<"The Google Nest Hub in the living room: what it is showing or playing "
      "(app, title, artist), and its volume.">>.

interval() -> inky_env:get([google_cast, interval], 60000).

%% Two connections at most, each capped at 6s.
read_timeout() -> 15000.

keywords() ->
    [<<"hub">>, <<"nest">>, <<"display">>, <<"chromecast">>, <<"google home">>,
     <<"cast">>, <<"playing">>].

init() ->
    {ok, #{name => undefined}}.

read(State) ->
    case track:address(google_cast) of
        undefined ->
            {ok, #{configured => false}, State};
        Host ->
            case cast:status(Host) of
                {ok, Status} ->
                    State1 = named(Host, State),
                    Playing = case Status of
                                  #{app := #{media := true}} ->
                                      case cast:media(Host) of
                                          {ok, M} -> M;
                                          _ -> none
                                      end;
                                  _ -> none
                              end,
                    {ok, Status#{configured => true, name => maps:get(name, State1),
                                 playing => Playing}, State1};
                {error, _} = Err ->
                    Err
            end
    end.

%% Its name from the Google Home app, asked once.
named(Host, #{name := undefined} = State) ->
    case cast:info(Host) of
        {ok, #{<<"name">> := N}} -> State#{name => N};
        _ -> State
    end;
named(_Host, State) ->
    State.

format(#{configured := false}) ->
    <<"The Nest Hub isn't set up: add {google_cast, [{mac, \"...\"}]} to the inky settings "
      "(/hub shows the line to use).">>;
format(#{app := App, volume := V, muted := Muted} = R) ->
    Name = case maps:get(name, R, undefined) of
               undefined -> "The Nest Hub";
               N -> N
           end,
    Doing = case App of
                undefined -> "idle";
                #{idle := true} -> "showing the photo frame";
                #{name := AppName} -> ["in ", AppName, playing(maps:get(playing, R, none))]
            end,
    Vol = [", volume ", integer_to_list(round(V * 100)), "%", case Muted of true -> " (muted)"; false -> "" end],
    unicode:characters_to_binary([Name, ": ", Doing, Vol, "."]).

playing(none) -> "";
playing(#{title := T} = M) ->
    [": ", T, case maps:get(artist, M, undefined) of undefined -> ""; A -> [" - ", A] end,
     case maps:get(state, M, undefined) of
         <<"PAUSED">> -> " (paused)";
         <<"BUFFERING">> -> " (loading)";
         _ -> ""
     end];
playing(_) -> "".
