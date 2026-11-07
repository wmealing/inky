-module(track_new).

%% "New device on the network": tells the user when the tracker discovers a
%% device it has never seen before, as it joins the Wi-Fi/LAN.
%%
%% track_engine publishes {track, {device, Id}, {discovered, Source}} to pg group
%% track_events when it creates a device for an unknown identifier. Only
%% discoveries from `sources' (default [lan]: Bluetooth discovers far more,
%% mostly neighbours' gear) are told. They are gathered for `after_s' (default
%% 20) from the first one, then sent as one message: the name from mDNS/DNS
%% often arrives a sweep later, and a fresh tracker (an empty store) discovers
%% everything at once, which is one message, not twenty.
%%
%% A device the tracker already knows is never new again, so a restart or a
%% device coming back says nothing; a forgotten one ("forget device X") is new
%% when it next appears.
%%
%% Settings: the `new_devices' section of the `track' app env, e.g.
%%   {new_devices, [{sources, [lan]}, {after_s, 20}]}
%% or {new_devices, false} to say nothing.

-behaviour(gen_server).

-include("track.hrl").

-export([start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2]).
%% Pure, for tests.
-export([text/1]).

%% Past this many, the message lists the first ones and counts the rest.
-define(MAX_LISTED, 10).

-record(state, {pending = [] :: [term()],   %% device ids, newest first
                timer :: reference() | undefined}).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ok = pg:join(track, track_events, self()),
    {ok, #state{}}.

handle_call(_Req, _From, S) ->
    {reply, {error, unknown_call}, S}.

handle_cast(_Msg, S) ->
    {noreply, S}.

handle_info({track, {device, Id}, {discovered, Source}}, S) ->
    case cfg() of
        #{sources := Sources, after_s := After} ->
            case lists:member(Source, Sources) andalso not lists:member(Id, S#state.pending) of
                true ->
                    Timer = case S#state.timer of
                                undefined -> erlang:send_after(After * 1000, self(), flush);
                                T -> T
                            end,
                    {noreply, S#state{pending = [Id | S#state.pending], timer = Timer}};
                false ->
                    {noreply, S}
            end;
        off ->
            {noreply, S}
    end;
handle_info(flush, S) ->
    %% Read now, not at discovery: the name and IP may have arrived since, and
    %% a device forgotten meanwhile is left out.
    case [D || Id <- lists:reverse(S#state.pending), #track_device{} = D <- [track_store:device(Id)]] of
        [] -> ok;
        Devices -> message_user:send(text(Devices), <<"new device">>)
    end,
    {noreply, #state{}};
handle_info(_Info, S) ->
    {noreply, S}.

terminate(_Reason, _S) ->
    ok.

cfg() ->
    case track:cfg(new_devices, []) of
        false -> off;
        Props when is_list(Props) ->
            #{sources => proplists:get_value(sources, Props, [lan]),
              after_s => proplists:get_value(after_s, Props, 20)}
    end.

%%--------------------------------------------------------------------
%% The message

-spec text([#track_device{}]) -> binary().
text([D]) ->
    iolist_to_binary(["New device on the network: ", line(D), "\n", hint(D)]);
text([D | _] = Ds) ->
    {Listed, Rest} = lists:split(min(length(Ds), ?MAX_LISTED), Ds),
    iolist_to_binary([integer_to_list(length(Ds)), " new devices on the network:\n",
                      [["- ", line(X), "\n"] || X <- Listed],
                      [["and ", integer_to_list(length(Rest)), " more (/devices lists them all)\n"]
                       || Rest =/= []],
                      hint(D)]).

%% "kitchen-speaker (192.168.1.57, aa:bb:cc:dd:ee:ff)": the name, unless it is
%% only the MAC again, then what's known about it.
line(#track_device{id = Id, name = Name, meta = Meta}) ->
    Label = track:label(Id),
    Facts = [Ip || Ip <- [maps:get(ip, Meta, undefined)], is_binary(Ip)] ++ [Label],
    Private = [", a private address: probably a phone, tablet or laptop" || track:private_mac(Id)],
    case Name =:= Label orelse Name =:= undefined of
        true -> [lists:join(", ", Facts), Private];
        false -> [Name, " (", lists:join(", ", Facts), Private, ")"]
    end.

%% The track_chat phrasings that act on it, shown with the first device's MAC.
hint(#track_device{id = Id}) ->
    L = track:label(Id),
    ["Name it with \"call ", L, " <name>\", claim it with \"", L,
     " is mine\", or drop it with \"forget device ", L, "\"."].
