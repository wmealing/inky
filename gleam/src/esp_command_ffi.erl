-module(esp_command_ffi).

%% esp_link's maps as esp_command.gleam's types, and the Erlang terms that
%% /esp call sends and gets back.

-export([nodes/0, last_sighting/0, maker/1]).
-export([jobs/0, job_beam/1, encode_args/1, show_term/1]).

%% Past this a result is cut: it goes to chat.
-define(MAX_SHOWN, 3000).

nodes() ->
    Now = erlang:system_time(second),
    Status = fun(#{status := #{} = S}, K) -> {some, maps:get(K, S)};
                (_, _) -> none
             end,
    [{node, Name, Ip, Version, Now - Since, opt(Room), opt(Heard), ago(HeardAt, Now),
      Status(N, uptime_s), Status(N, free_heap), Status(N, wifi_rssi)}
     || #{name := Name, ip := Ip, version := Version, since := Since, room := Room,
          heard := Heard, heard_at := HeardAt} = N <- lists:sort(esp_link:nodes())].

last_sighting() ->
    case esp_link:last_sighting(any) of
        {ok, At, Adverts} -> {ok, {erlang:system_time(second) - At, Adverts}};
        {error, no_scan_yet} -> {error, <<"The ESP hasn't finished a scan yet.">>};
        {error, _} -> {error, <<"No ESP is connected.">>}
    end.

maker({some, Id}) -> bt_tool:maker(Id);
maker(none) -> bt_tool:maker(undefined).

opt(undefined) -> none;
opt(X) -> {some, X}.

ago(undefined, _Now) -> none;
ago(At, Now) -> {some, Now - At}.

%% [{Module, Description}] for /esp jobs.
jobs() ->
    [{atom_to_binary(M), describe(M)} || M <- esp_job:jobs()].

describe(M) ->
    try M:describe() of
        D when is_binary(D) -> D;
        _ -> <<"">>
    catch _:_ -> <<"">>
    end.

%% Only a job's name: never an atom made from what was typed.
job_beam(Name) ->
    try binary_to_existing_atom(Name) of
        Mod -> esp_job:beam(Mod)
    catch error:badarg -> {error, <<"There's no ESP job called ", Name/binary>>}
    end.

%% "9, high" -> term_to_binary([9, high]); "" -> term_to_binary([]). The
%% arguments' atoms are made here: only allowed users reach /esp.
encode_args(Text) ->
    case erl_scan:string(unicode:characters_to_list(["[", Text, "]."])) of
        {ok, Tokens, _} ->
            case erl_parse:parse_term(Tokens) of
                {ok, Args} -> {ok, term_to_binary(Args)};
                {error, {_, Mod, Why}} -> {error, unicode:characters_to_binary(Mod:format_error(Why))}
            end;
        {error, {_, Mod, Why}, _} ->
            {error, unicode:characters_to_binary(Mod:format_error(Why))}
    end.

%% Decoded without [safe]: a job's result may hold atoms inky lacks, and
%% the node is trusted (see esp_link).
show_term(Bin) ->
    Text = try unicode:characters_to_binary(io_lib:format("~tp", [binary_to_term(Bin)]))
           catch error:badarg -> <<"(a result I couldn't decode)">>
           end,
    case string:length(Text) > ?MAX_SHOWN of
        true -> <<(string:slice(Text, 0, ?MAX_SHOWN))/binary, "\n…"/utf8>>;
        false -> Text
    end.
