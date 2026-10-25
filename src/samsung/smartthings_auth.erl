-module(smartthings_auth).

%% Owns the SmartThings access token and hands a valid one to smartthings.erl.
%%
%% Two modes, chosen from the inky app env `smartthings' proplist:
%%
%%   OAuth (survives):  {client_id, _}, {client_secret, _}, {refresh_token, _}
%%   Personal (24h):    {token, _}
%%
%% In OAuth mode the access token lasts 24h and is refreshed here when it is
%% near expiry or after a 401. SmartThings *rotates the refresh token on every
%% refresh* — the old one is invalidated — so the new refresh token must be
%% saved or the next refresh fails. Two concurrent refreshes would strand us
%% the same way (one rotates, the other then presents a dead token), which is
%% why refreshing goes through this one gen_server: handle_call serialises it.
%%
%% The rotating token is persisted to data/smartthings.oauth (outside the
%% rsync'd tree, so a deploy keeps it) and read back on boot in preference to
%% the bootstrap refresh_token in config, which is only ever used once.
%%
%% Personal mode is unchanged from before OAuth existed: the token is returned
%% as-is and a 401 is just a rejection (it has expired or is wrong).

-behaviour(gen_server).

-export([start_link/0, bearer/0, invalidate/0, mode/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2]).
-export([parse_token_response/1, basic_auth/2]).

%% The documented api.smartthings.com host 403s for OAuth-In apps (a
%% load-balancer quirk); the CLI and the authorize flow use the regional
%% host, and the token exchange / refresh work there too.
-define(TOKEN_URL, "https://oauthin-regional.api.smartthings.com/oauth/token").
-define(HTTP_OPTS, [{connect_timeout, 5000}, {recv_timeout, 8000}, {pool, false}, with_body]).
%% Refresh this many seconds before the access token actually expires, so a
%% call never races the expiry.
-define(SKEW, 120).

-record(st, {mode :: oauth | personal | none,
             client_id :: binary() | undefined,
             client_secret :: binary() | undefined,
             access :: binary() | undefined,
             refresh :: binary() | undefined,
             expires_at = 0 :: integer(),   %% system seconds
             personal :: binary() | undefined}).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

%% A usable access token, refreshing first if need be.
-spec bearer() -> {ok, binary()} | {error, term()}.
bearer() ->
    try gen_server:call(?MODULE, bearer, 15000)
    catch exit:_ ->
            %% No owner process (not started, or shutting down). With no
            %% credentials configured that is simply "not set up"; otherwise
            %% it is a transient outage of the token owner.
            case config_mode(env()) of
                none -> {error, not_configured};
                _ -> {error, auth_unavailable}
            end
    end.

%% Tell the owner the current access token was rejected, so the next bearer/0
%% refreshes rather than handing back the same dead token.
-spec invalidate() -> ok.
invalidate() ->
    try gen_server:call(?MODULE, invalidate, 5000)
    catch exit:_ -> ok
    end.

-spec mode() -> oauth | personal | none.
mode() ->
    try gen_server:call(?MODULE, mode, 5000)
    catch exit:_ -> config_mode(env())
    end.

%%--------------------------------------------------------------------

init([]) ->
    {ok, load(env())}.

handle_call(bearer, _From, St) ->
    {Reply, St1} = ensure_token(St),
    {reply, Reply, St1};
handle_call(invalidate, _From, St) ->
    {reply, ok, St#st{expires_at = 0}};
handle_call(mode, _From, #st{mode = M} = St) ->
    {reply, M, St};
handle_call(_, _From, St) ->
    {reply, {error, unknown}, St}.

handle_cast(_, St) -> {noreply, St}.
handle_info(_, St) -> {noreply, St}.

%%--------------------------------------------------------------------

env() ->
    application:get_env(inky, smartthings, []).

config_mode(Env) ->
    case {bin(proplists:get_value(client_id, Env)),
          bin(proplists:get_value(client_secret, Env)),
          bin(proplists:get_value(token, Env))} of
        {Id, Secret, _} when Id =/= undefined, Secret =/= undefined -> oauth;
        {_, _, Tok} when Tok =/= undefined -> personal;
        _ -> none
    end.

load(Env) ->
    Base = #st{mode = config_mode(Env),
               client_id = bin(proplists:get_value(client_id, Env)),
               client_secret = bin(proplists:get_value(client_secret, Env)),
               refresh = bin(proplists:get_value(refresh_token, Env)),
               personal = bin(proplists:get_value(token, Env))},
    %% A persisted (already-rotated) refresh token beats the bootstrap one in
    %% config; a still-valid persisted access token saves a refresh on boot.
    case read_file() of
        #{refresh_token := RT} = Saved ->
            Base#st{refresh = RT,
                    access = maps:get(access_token, Saved, undefined),
                    expires_at = maps:get(expires_at, Saved, 0)};
        _ ->
            Base
    end.

ensure_token(#st{mode = none} = St) ->
    {{error, not_configured}, St};
ensure_token(#st{mode = personal, personal = T} = St) ->
    {{ok, T}, St};
ensure_token(#st{mode = oauth, access = A, expires_at = Exp} = St) ->
    case A =/= undefined andalso erlang:system_time(second) < Exp of
        true -> {{ok, A}, St};
        false -> refresh(St)
    end.

refresh(#st{refresh = undefined} = St) ->
    {{error, no_refresh_token}, St};
refresh(#st{client_id = Id, client_secret = Secret, refresh = RT} = St) ->
    Body = uri_string:compose_query([{"grant_type", "refresh_token"},
                                     {"client_id", binary_to_list(Id)},
                                     {"refresh_token", binary_to_list(RT)}]),
    Headers = [{<<"Authorization">>, basic_auth(Id, Secret)},
               {<<"Content-Type">>, <<"application/x-www-form-urlencoded">>},
               {<<"Accept">>, <<"application/json">>}],
    case hackney:request(post, <<?TOKEN_URL>>, Headers, Body, ?HTTP_OPTS) of
        {ok, 200, _, Resp} ->
            case parse_token_response(Resp) of
                {ok, #{access_token := A, refresh_token := NewRT, expires_in := In}} ->
                    Exp = erlang:system_time(second) + In - ?SKEW,
                    St1 = St#st{access = A, refresh = NewRT, expires_at = Exp},
                    save(St1),
                    {{ok, A}, St1};
                {error, _} = Err ->
                    {Err, St}
            end;
        {ok, Status, _, Resp} when Status =:= 400; Status =:= 401 ->
            %% The refresh token itself is dead (rotated away, revoked, or the
            %% client secret is wrong). No point retrying with it.
            {{error, {refresh_rejected, truncate(Resp)}}, St};
        {ok, Status, _, Resp} ->
            {{error, {http, Status, truncate(Resp)}}, St};
        {error, Reason} ->
            {{error, Reason}, St}
    end.

%% {"access_token":..,"refresh_token":..,"expires_in":86400,"token_type":..}
parse_token_response(Resp) ->
    try json:decode(Resp) of
        #{<<"access_token">> := A, <<"refresh_token">> := RT, <<"expires_in">> := In} ->
            {ok, #{access_token => A, refresh_token => RT,
                   expires_in => expires_in(In)}};
        _ ->
            {error, {bad_token_response, truncate(Resp)}}
    catch _:_ ->
            {error, {bad_token_response, truncate(Resp)}}
    end.

expires_in(In) when is_integer(In) -> In;
expires_in(In) when is_binary(In) -> binary_to_integer(In);
expires_in(_) -> 86400.

basic_auth(Id, Secret) ->
    Enc = base64:encode(<<Id/binary, ":", Secret/binary>>),
    <<"Basic ", Enc/binary>>.

%%--------------------------------------------------------------------
%% Persistence of the rotating refresh token (a secret -> mode 0600).

file_path() ->
    application:get_env(inky, smartthings_token_file,
                        filename:join(track:data_dir(), "smartthings.oauth")).

read_file() ->
    case file:consult(file_path()) of
        {ok, [Map]} when is_map(Map) -> Map;
        _ -> undefined
    end.

save(#st{access = A, refresh = RT, expires_at = Exp}) ->
    Map = #{access_token => A, refresh_token => RT, expires_at => Exp},
    Path = file_path(),
    _ = filelib:ensure_dir(Path),
    case file:write_file(Path, io_lib:format("~p.~n", [Map])) of
        ok -> _ = file:change_mode(Path, 8#600), ok;
        {error, Reason} ->
            error_logger:warning_msg("smartthings_auth: could not persist token to ~ts: ~p~n",
                                     [Path, Reason]),
            ok
    end.

%%--------------------------------------------------------------------

bin(undefined) -> undefined;
bin("") -> undefined;
bin(<<>>) -> undefined;
bin(L) when is_list(L) -> list_to_binary(L);
bin(B) when is_binary(B) -> B.

truncate(B) when is_binary(B), byte_size(B) > 200 -> binary:part(B, 0, 200);
truncate(B) -> B.
