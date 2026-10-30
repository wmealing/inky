-module(cast).

%% A small Google Cast (v2) client, for Nest Hubs, Nest speakers and
%% Chromecasts on the LAN. No account, no pairing: the device listens on
%% TLS port 8009 (self-signed, so unverified) for length-prefixed protobuf
%% `CastMessage's whose payload is JSON.
%%
%% Each call opens a connection, says CONNECT to the virtual receiver,
%% makes its request, waits for the reply with the same requestId
%% (answering the device's PINGs meanwhile), and closes. Media keeps
%% playing after the sender goes.
%%
%%   status(Host)          volume, mute, the app in front
%%   media(Host)           what that app is playing, if it plays media
%%   set_volume(Host, L)   0.0..1.0;   set_mute(Host, Bool)
%%   stop(Host)            close the app in front (back to the photo frame)
%%   load(Host, Url, ContentType, Title)
%%                         play a URL in the Default Media Receiver
%%
%% encode/1 and decode/1 (the CastMessage protobuf) are pure and tested.

-export([status/1, media/1, set_volume/2, set_mute/2, stop/1, stop_session/2, load/4, info/1, find/0]).
%% Pure, for tests.
-export([encode/1, decode/1, parse_status/1, parse_media/1]).

-define(PORT, 8009).
-define(TIMEOUT, 6000).
-define(NS_CONNECTION, <<"urn:x-cast:com.google.cast.tp.connection">>).
-define(NS_HEARTBEAT, <<"urn:x-cast:com.google.cast.tp.heartbeat">>).
-define(NS_RECEIVER, <<"urn:x-cast:com.google.cast.receiver">>).
-define(NS_MEDIA, <<"urn:x-cast:com.google.cast.media">>).
-define(SENDER, <<"sender-inky">>).
-define(RECEIVER, <<"receiver-0">>).
%% Google's Default Media Receiver: plays a URL (audio, video, image).
-define(DEFAULT_MEDIA_RECEIVER, <<"CC1AD845">>).
%% The idle screen (photo frame); "nothing playing".
-define(BACKDROP, <<"E8C28D3C">>).

-type status() :: #{volume := float(), muted := boolean(),
                    app := undefined | #{id := binary(), name := binary(), session := binary(),
                                         transport := binary(), text := binary(),
                                         media := boolean(), idle := boolean()}}.
-export_type([status/0]).

%%--------------------------------------------------------------------
%% Requests
%%--------------------------------------------------------------------

-spec status(binary()) -> {ok, status()} | {error, term()}.
status(Host) ->
    with(Host, fun(S) -> receiver_status(S) end).

%% What the app in front is playing: #{state, title, artist}, or `none'.
-spec media(binary()) -> {ok, map() | none} | {error, term()}.
media(Host) ->
    with(Host, fun(S) ->
                   case receiver_status(S) of
                       {ok, #{app := #{media := true, transport := T}}} ->
                           connect(S, T),
                           case request(S, T, ?NS_MEDIA, #{<<"type">> => <<"GET_STATUS">>}) of
                               {ok, Reply} -> {ok, parse_media(Reply)};
                               Err -> Err
                           end;
                       {ok, _} -> {ok, none};
                       Err -> Err
                   end
               end).

-spec set_volume(binary(), float()) -> {ok, status()} | {error, term()}.
set_volume(Host, Level) when is_number(Level), Level >= 0, Level =< 1 ->
    receiver(Host, #{<<"type">> => <<"SET_VOLUME">>, <<"volume">> => #{<<"level">> => float(Level)}}).

-spec set_mute(binary(), boolean()) -> {ok, status()} | {error, term()}.
set_mute(Host, Mute) when is_boolean(Mute) ->
    receiver(Host, #{<<"type">> => <<"SET_VOLUME">>, <<"volume">> => #{<<"muted">> => Mute}}).

%% Close the app in front, unless that's already the idle screen.
-spec stop(binary()) -> {ok, status()} | {error, term()}.
stop(Host) ->
    with(Host, fun(S) ->
                   case receiver_status(S) of
                       {ok, #{app := #{idle := false, session := Session}}} ->
                           status_reply(request(S, ?RECEIVER, ?NS_RECEIVER,
                                                #{<<"type">> => <<"STOP">>, <<"sessionId">> => Session}));
                       Other -> Other
                   end
               end).

%% Stop one session, if it is still the one in front: after a clip, put
%% the Hub back to its photo frame without stopping whatever has started
%% since.
-spec stop_session(binary(), binary()) -> {ok, status()} | {error, term()}.
stop_session(Host, Session) ->
    with(Host, fun(S) ->
                   case receiver_status(S) of
                       {ok, #{app := #{session := Session}}} ->
                           status_reply(request(S, ?RECEIVER, ?NS_RECEIVER,
                                                #{<<"type">> => <<"STOP">>, <<"sessionId">> => Session}));
                       Other -> Other
                   end
               end).

%% Play Url in the Default Media Receiver. Returns once the device has
%% accepted it (MEDIA_STATUS), with the session id, for stopping it later.
-spec load(binary(), binary(), binary(), binary()) -> {ok, binary()} | {error, term()}.
load(Host, Url, ContentType, Title) ->
    with(Host, fun(S) ->
                   case launch(S, ?DEFAULT_MEDIA_RECEIVER) of
                       {ok, #{session := Session, transport := T}} ->
                           connect(S, T),
                           Load = #{<<"type">> => <<"LOAD">>, <<"sessionId">> => Session,
                                    <<"autoplay">> => true,
                                    <<"media">> => #{<<"contentId">> => Url,
                                                     <<"contentType">> => ContentType,
                                                     <<"streamType">> => <<"BUFFERED">>,
                                                     <<"metadata">> => #{<<"metadataType">> => 0,
                                                                         <<"title">> => Title}}},
                           case request(S, T, ?NS_MEDIA, Load) of
                               {ok, #{<<"type">> := <<"MEDIA_STATUS">>}} -> {ok, Session};
                               {ok, #{<<"type">> := Type} = R} -> {error, {Type, maps:get(<<"reason">>, R, undefined)}};
                               Err -> Err
                           end;
                       Err -> Err
                   end
               end).

%% The device's own description over HTTP (port 8008): name, firmware,
%% uptime, Wi-Fi network. No connection needed.
-spec info(binary()) -> {ok, map()} | {error, term()}.
info(Host) ->
    Url = iolist_to_binary(["http://", Host, ":8008/setup/eureka_info?params=name,build_info,net,wifi"]),
    try hackney:request(get, Url, [], <<>>, [with_body, {pool, false}, {connect_timeout, 3000},
                                              {recv_timeout, 4000}]) of
        {ok, 200, _, Body} -> {ok, json:decode(Body)};
        {ok, Status, _, _} -> {error, {http, Status}};
        {error, R} -> {error, R}
    catch C:R -> {error, {C, R}}
    end.

%% Cast devices on the network, for setting one up: [#{mac, ip, name}].
-spec find() -> [map()].
find() ->
    track:probe_online(fun(Mac, Ip) ->
                               case info(Ip) of
                                   {ok, #{<<"name">> := Name}} -> {ok, #{mac => Mac, ip => Ip, name => Name}};
                                   _ -> no
                               end
                       end, 2500).

receiver(Host, Msg) ->
    with(Host, fun(S) -> status_reply(request(S, ?RECEIVER, ?NS_RECEIVER, Msg)) end).

receiver_status(S) ->
    status_reply(request(S, ?RECEIVER, ?NS_RECEIVER, #{<<"type">> => <<"GET_STATUS">>})).

status_reply({ok, #{<<"type">> := <<"RECEIVER_STATUS">>} = R}) -> {ok, parse_status(R)};
status_reply({ok, #{<<"type">> := Type} = R}) -> {error, {Type, maps:get(<<"reason">>, R, undefined)}};
status_reply(Err) -> Err.

%% Launch an app; the status saying it's running may come after a first
%% one that doesn't, so wait for the one with our app in it.
launch(S, AppId) ->
    case request(S, ?RECEIVER, ?NS_RECEIVER, #{<<"type">> => <<"LAUNCH">>, <<"appId">> => AppId}) of
        {ok, #{<<"type">> := <<"RECEIVER_STATUS">>} = R} ->
            case parse_status(R) of
                #{app := #{id := AppId, transport := T} = App} when T =/= <<>> -> {ok, App};
                _ -> wait_for_app(S, AppId, 5)
            end;
        {ok, #{<<"type">> := Type} = R} -> {error, {Type, maps:get(<<"reason">>, R, undefined)}};
        Err -> Err
    end.

wait_for_app(_S, _AppId, 0) -> {error, launch_timeout};
wait_for_app(S, AppId, N) ->
    case receiver_status(S) of
        {ok, #{app := #{id := AppId, transport := T} = App}} when T =/= <<>> -> {ok, App};
        _ -> timer:sleep(500), wait_for_app(S, AppId, N - 1)
    end.

%%--------------------------------------------------------------------
%% The connection
%%--------------------------------------------------------------------

with(Host, Fun) ->
    case ssl:connect(binary_to_list(Host), ?PORT,
                     [binary, {active, false}, {verify, verify_none}], ?TIMEOUT) of
        {ok, S} ->
            try
                connect(S, ?RECEIVER),
                Fun(S)
            catch
                Class:Reason -> {error, {Class, Reason}}
            after
                ssl:close(S)
            end;
        {error, Reason} ->
            {error, Reason}
    end.

%% Open a virtual connection to a destination (the receiver, or an app).
connect(S, Dest) ->
    send(S, Dest, ?NS_CONNECTION, #{<<"type">> => <<"CONNECT">>}).

request(S, Dest, Ns, Msg) ->
    Id = erlang:unique_integer([positive]) rem 1000000000,
    ok = send(S, Dest, Ns, Msg#{<<"requestId">> => Id}),
    await(S, Id, erlang:monotonic_time(millisecond) + ?TIMEOUT).

send(S, Dest, Ns, Payload) ->
    Bin = encode(#{source => ?SENDER, destination => Dest, namespace => Ns,
                   payload => iolist_to_binary(json:encode(Payload))}),
    ssl:send(S, <<(byte_size(Bin)):32, Bin/binary>>).

%% The reply to request Id; PINGs are answered, anything else skipped.
await(S, Id, Deadline) ->
    Left = Deadline - erlang:monotonic_time(millisecond),
    case Left > 0 andalso ssl:recv(S, 4, Left) of
        false -> {error, timeout};
        {ok, <<Len:32>>} ->
            case ssl:recv(S, Len, max(1, Deadline - erlang:monotonic_time(millisecond))) of
                {ok, Bin} ->
                    #{namespace := Ns, source := Src, payload := P} = decode(Bin),
                    Json = try json:decode(P) catch _:_ -> #{} end,
                    case {Ns, Json} of
                        {?NS_HEARTBEAT, #{<<"type">> := <<"PING">>}} ->
                            send(S, Src, ?NS_HEARTBEAT, #{<<"type">> => <<"PONG">>}),
                            await(S, Id, Deadline);
                        {_, #{<<"requestId">> := Id}} -> {ok, Json};
                        _ -> await(S, Id, Deadline)
                    end;
                {error, R} -> {error, R}
            end;
        {error, R} -> {error, R}
    end.

%%--------------------------------------------------------------------
%% Replies (pure)
%%--------------------------------------------------------------------

-spec parse_status(map()) -> status().
parse_status(#{<<"status">> := St}) ->
    Vol = maps:get(<<"volume">>, St, #{}),
    App = case maps:get(<<"applications">>, St, []) of
              [A | _] ->
                  Id = maps:get(<<"appId">>, A, <<>>),
                  #{id => Id,
                    name => maps:get(<<"displayName">>, A, <<"?">>),
                    session => maps:get(<<"sessionId">>, A, <<>>),
                    transport => maps:get(<<"transportId">>, A, <<>>),
                    text => maps:get(<<"statusText">>, A, <<>>),
                    media => lists:member(#{<<"name">> => ?NS_MEDIA}, maps:get(<<"namespaces">>, A, [])),
                    idle => Id =:= ?BACKDROP orelse maps:get(<<"isIdleScreen">>, A, false) =:= true};
              [] ->
                  undefined
          end,
    #{volume => float(maps:get(<<"level">>, Vol, 0.0)),
      muted => maps:get(<<"muted">>, Vol, false) =:= true,
      app => App}.

%% MEDIA_STATUS: the first item's player state and metadata, or `none'.
-spec parse_media(map()) -> map() | none.
parse_media(#{<<"status">> := [M | _]}) ->
    Meta = maps:get(<<"metadata">>, maps:get(<<"media">>, M, #{}), #{}),
    maps:filter(fun(_, V) -> V =/= undefined end,
                #{state => maps:get(<<"playerState">>, M, undefined),
                  title => maps:get(<<"title">>, Meta, undefined),
                  artist => maps:get(<<"artist">>, Meta, maps:get(<<"subtitle">>, Meta, undefined))});
parse_media(_) ->
    none.

%%--------------------------------------------------------------------
%% CastMessage protobuf (pure)
%%--------------------------------------------------------------------
%% message CastMessage {
%%   protocol_version = 1 (enum, CASTV2_1_0 = 0); source_id = 2;
%%   destination_id = 3; namespace = 4; payload_type = 5 (STRING = 0);
%%   payload_utf8 = 6; payload_binary = 7 }

-spec encode(#{source := binary(), destination := binary(), namespace := binary(),
               payload := binary()}) -> binary().
encode(#{source := Src, destination := Dst, namespace := Ns, payload := P}) ->
    iolist_to_binary([varint_field(1, 0), string_field(2, Src), string_field(3, Dst),
                      string_field(4, Ns), varint_field(5, 0), string_field(6, P)]).

-spec decode(binary()) -> map().
decode(Bin) ->
    decode(Bin, #{source => <<>>, destination => <<>>, namespace => <<>>, payload => <<>>}).

decode(<<>>, Acc) -> Acc;
decode(Bin, Acc) ->
    {Key, Rest} = varint(Bin),
    case {Key bsr 3, Key band 7} of
        {_, 0} ->
            {_V, Rest2} = varint(Rest),
            decode(Rest2, Acc);
        {Field, 2} ->
            {Len, Rest2} = varint(Rest),
            <<Value:Len/binary, Rest3/binary>> = Rest2,
            decode(Rest3, case Field of
                              2 -> Acc#{source => Value};
                              3 -> Acc#{destination => Value};
                              4 -> Acc#{namespace => Value};
                              6 -> Acc#{payload => Value};
                              7 -> Acc#{payload => Value};
                              _ -> Acc
                          end)
    end.

varint_field(Field, V) -> [enc_varint(Field bsl 3), enc_varint(V)].
string_field(Field, B) -> [enc_varint((Field bsl 3) bor 2), enc_varint(byte_size(B)), B].

enc_varint(N) when N < 128 -> <<N>>;
enc_varint(N) -> <<((N band 127) bor 128), (enc_varint(N bsr 7))/binary>>.

varint(Bin) -> varint(Bin, 0, 0).
varint(<<1:1, B:7, Rest/binary>>, Shift, Acc) -> varint(Rest, Shift + 7, Acc bor (B bsl Shift));
varint(<<0:1, B:7, Rest/binary>>, Shift, Acc) -> {Acc bor (B bsl Shift), Rest}.
