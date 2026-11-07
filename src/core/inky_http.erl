-module(inky_http).

%% HTTP for the integrations (weather, Ollama, SmartThings, the TV, the Hub):
%% hackney's options in one place, and its two ways of failing (an error
%% tuple, or an exception) as one {error, _}. What a status means stays with
%% each caller: SmartThings retries a 401, the TV answers JSON on any status.
%%
%% Opts: connect_ms (default 5000), recv_ms (default 8000).

-export([request/5, get_json/2, truncate/1]).

-spec request(atom(), iodata(), [{binary(), iodata()}], iodata(), map()) ->
          {ok, pos_integer(), binary()} | {error, term()}.
request(Method, Url, Headers, Body, Opts) ->
    HackneyOpts = [with_body, {pool, false},
                   {connect_timeout, maps:get(connect_ms, Opts, 5000)},
                   {recv_timeout, maps:get(recv_ms, Opts, 8000)}],
    try hackney:request(Method, iolist_to_binary(Url), Headers, Body, HackneyOpts) of
        {ok, Status, _Headers, Resp} -> {ok, Status, Resp};
        {error, Reason} -> {error, Reason}
    catch
        Class:Reason -> {error, {Class, Reason}}
    end.

%% A GET whose 200 is JSON: the decoded body, or why not.
-spec get_json(iodata(), map()) -> {ok, term()} | {error, term()}.
get_json(Url, Opts) ->
    case request(get, Url, [], <<>>, Opts) of
        {ok, 200, Body} ->
            try {ok, json:decode(Body)}
            catch _:_ -> {error, {bad_json, truncate(Body)}}
            end;
        {ok, Status, _} -> {error, {http, Status}};
        {error, _} = E -> E
    end.

%% A response body short enough for an error message or a log line.
-spec truncate(binary()) -> binary().
truncate(B) when byte_size(B) =< 200 -> B;
truncate(B) -> <<(binary:part(B, 0, 200))/binary, "...">>.
