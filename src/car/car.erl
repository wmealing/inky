-module(car).

%% The car (a Toyota RAV4 Hybrid) through its OBD-II dongle: one session
%% opens the Bluetooth link (elm327), reads, and closes. Settings:
%%   {car, [{mac, "00:1D:A5:22:74:32"},   %% the dongle (/bluetooth lists it)
%%          {channel, 1},                 %% its RFCOMM channel
%%          {protocol, "6"},              %% ATSP: 6 is CAN 11-bit 500k, 0 searches
%%          {running_voltage, 13.0}]}     %% at or over: the car is on
%%
%% The dongle stays powered from the OBD port with the car off, so it
%% answers while parked; the ECUs don't. So a session always reads the
%% 12V battery (ATRV, the ELM's own reading of pin 16), and only when that
%% says the car is on (the DC-DC converter holds 13.5-14.5V while READY)
%% goes on to the ECUs: data, stored and pending fault codes. Asking a
%% sleeping car only gets NO DATA, slowly.

-export([configured/0, mac/0, session/1]).

-type snap() :: #{voltage := float(), running := boolean(),
                  values => #{atom() => term()}, dtcs => [binary()],
                  pending => [binary()], supported => [byte()]}.
-export_type([snap/0]).

-spec configured() -> boolean().
configured() ->
    mac() =/= undefined.

%% Lowercase, as the tracker keeps it.
-spec mac() -> binary() | undefined.
mac() ->
    case inky_env:get([car, mac], undefined) of
        V when V =:= undefined; V =:= ""; V =:= <<>> -> undefined;
        V -> string:lowercase(unicode:characters_to_binary(V))
    end.

%% Opts: supported => [Pid] known from an earlier session, else read now.
-spec session(map()) -> {ok, snap()} | {error, term()}.
session(Opts) ->
    case mac() of
        undefined ->
            {error, not_configured};
        Mac ->
            Link = #{mac => Mac, channel => inky_env:get([car, channel], 1)},
            case elm327:open(Link) of
                {ok, S} ->
                    try read(S, Opts)
                    after elm327:close(S)
                    end;
                {error, _} = Err ->
                    Err
            end
    end.

read(S, Opts) ->
    Protocol = unicode:characters_to_binary(inky_env:get([car, protocol], "6")),
    maybe
        ok ?= elm327:setup(S, Protocol),
        {ok, VReply} ?= elm327:command(S, <<"ATRV">>),
        {ok, Volts} ?= elm327:voltage(VReply),
        Running = Volts >= inky_env:get([car, running_voltage], 13.0),
        Snap = #{voltage => Volts, running => Running},
        case Running of
            false -> {ok, Snap};
            true -> {ok, maps:merge(Snap, ecus(S, maps:get(supported, Opts, undefined)))}
        end
    end.

ecus(S, Known) ->
    Supported = case Known of
                    undefined -> supported(S, 16#00, []);
                    _ -> Known
                end,
    Values = lists:foldl(fun(Pid, Acc) ->
                                 case ask(S, obd:request(Pid)) of
                                     {ok, P} ->
                                         case obd:value(P, Pid) of
                                             {ok, D} -> maps:merge(Acc, maps:from_list(obd:decode(Pid, D)));
                                             {error, nil} -> Acc
                                         end;
                                     {error, _} -> Acc
                                 end
                         end, #{}, [P || P <- obd:wanted(), lists:member(P, Supported)]),
    #{supported => Supported, values => Values,
      dtcs => codes(S, <<"03">>, 3), pending => codes(S, <<"07">>, 7)}.

%% The bitmaps from 00 on, while each says there's another. The first
%% request may wait out the ELM's protocol search.
supported(S, Base, Acc) when Base =< 16#E0 ->
    Timeout = case Base of 0 -> 10000; _ -> 5000 end,
    case ask(S, obd:request(Base), Timeout) of
        {ok, P} ->
            case obd:supported(P, Base) of
                {Pids, true} -> supported(S, Base + 32, Acc ++ Pids);
                {Pids, false} -> Acc ++ Pids
            end;
        {error, _} ->
            Acc
    end;
supported(_S, _Base, Acc) ->
    Acc.

codes(S, Cmd, Service) ->
    case ask(S, Cmd) of
        {ok, P} -> obd:dtcs(P, Service);
        {error, no_data} -> [];
        {error, _} -> []
    end.

ask(S, Cmd) ->
    ask(S, Cmd, 5000).

ask(S, Cmd, Timeout) ->
    case elm327:command(S, Cmd, Timeout) of
        {ok, Reply} -> elm327_reply:parse(Reply);
        {error, _} = Err -> Err
    end.
