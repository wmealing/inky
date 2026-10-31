-module(fact_sensor).

%% Reports on the fact pipeline: how much has been recorded, how well the
%% rules are filling slots, and whether extraction is still happening.
%%
%% This is the sensor half of "a sensor that extracts facts". It does not do
%% the extracting -- inky_sensor is a polling behaviour and extraction is
%% event-driven, so fact_extractor does that work and this watches it. The
%% split is what makes both halves the right shape: the extractor never waits
%% on a timer, and this never blocks the Telegram handler.
%%
%% Like beam_sensor, this one is stateful: error and fact counts only mean
%% something as a delta between polls, so read/1 carries the previous sample
%% forward and the first reading after start reports deltas as undefined.

-behaviour(inky_sensor).

-export([name/0, description/0, interval/0, init/0, read/1, format/1,
         read_timeout/0, keywords/0, alerts/2]).

-define(DEFAULT_INTERVAL, 300000).
-define(DEFAULT_QUEUE_ALERT, 25).
-define(DEFAULT_SIZE_ALERT_MB, 1536).   %% DETS tops out at 2GB
-define(DEFAULT_STALL_OBSERVED, 5).

-record(cfg, {interval, prev}).

name() -> <<"facts">>.

description() ->
    <<"What the bot has remembered from conversation: fact count, how "
      "recently anything was recorded, and which slots the extractor is "
      "managing to fill.">>.

interval() -> cfg(interval, ?DEFAULT_INTERVAL).

%% Scanning DETS plus a call into the extractor; generous, because a stalled
%% read here should report as stale rather than as a killed sensor.
read_timeout() -> 15000.

keywords() ->
    [<<"fact">>, <<"facts">>, <<"memory">>, <<"remember">>,
     <<"remembered">>, <<"recall">>].

init() ->
    {ok, #cfg{interval = interval(), prev = undefined}}.

%%--------------------------------------------------------------------
%% Reading
%%--------------------------------------------------------------------

%% Both halves are gathered defensively. fact_sup and inky_sensor_sup are
%% siblings with no start ordering between them, and either child can be
%% mid-restart at poll time -- that is a thing to report, not to crash on.
read(#cfg{prev = Prev} = Cfg) ->
    Store = store_stats(),
    Extractor = fact_extractor:stats(),
    Sample = sample(Store, Extractor),
    Reading = #{store => Store,
                extractor => Extractor,
                store_up => is_pid(whereis(fact_store)),
                extractor_up => is_pid(whereis(fact_extractor)),
                delta => delta(Prev, Sample)},
    {ok, Reading, Cfg#cfg{prev = Sample}}.

store_stats() ->
    case is_pid(whereis(fact_store)) of
        false -> #{error => store_down};
        true -> fact_store:stats()
    end.

sample(Store, Extractor) ->
    #{facts => num(maps:get(total, Store, undefined)),
      observed => num(maps:get(observed, Extractor, undefined)),
      skipped => num(maps:get(skipped, Extractor, undefined)),
      errors => num(maps:get(errors, Extractor, undefined)),
      llm_failed => num(maps:get(llm_failed, Extractor, undefined))}.

delta(undefined, _Now) ->
    undefined;
delta(Prev, Now) ->
    maps:map(fun(K, V) -> sub(V, maps:get(K, Prev, undefined)) end, Now).

sub(A, B) when is_integer(A), is_integer(B) -> A - B;
sub(_, _) -> undefined.

num(N) when is_integer(N) -> N;
num(_) -> undefined.

%%--------------------------------------------------------------------
%% Rendering
%%--------------------------------------------------------------------

format(#{store := #{error := Reason}}) ->
    iolist_to_binary(io_lib:format("fact store unavailable (~p)", [Reason]));
format(Reading) ->
    Store = maps:get(store, Reading, #{}),
    Extractor = maps:get(extractor, Reading, #{}),
    Lines = [total_line(Store),
             recent_line(Store),
             speaker_line(Store),
             slot_line(Store),
             enrich_line(Store, Extractor),
             extractor_line(Extractor),
             llm_line(Extractor)],
    case [L || L <- Lines, L =/= skip] of
        [] -> <<"no facts recorded yet">>;
        Kept -> iolist_to_binary(lists:join(<<"\n">>, Kept))
    end.

total_line(#{total := 0}) ->
    <<"facts: none recorded yet">>;
total_line(#{total := Total} = Store) ->
    Size = case maps:get(file_size, Store, undefined) of
               undefined -> <<>>;
               Bytes -> <<" (", (inky_fmt:bytes(Bytes))/binary, " on disk)">>
           end,
    <<"facts: ", (integer_to_binary(Total))/binary, Size/binary>>;
total_line(_) ->
    skip.

recent_line(#{last_day := Day, last_hour := Hour, newest := Newest})
  when is_integer(Newest) ->
    Age = inky_fmt:duration(erlang:system_time(second) - Newest),
    <<"recent: ", (integer_to_binary(Hour))/binary, " in the last hour, ",
      (integer_to_binary(Day))/binary, " in the last day; newest ",
      Age/binary, " ago">>;
recent_line(_) ->
    skip.

speaker_line(#{by_speaker := By}) when map_size(By) > 0 ->
    Parts = [<<(atom_to_binary(K))/binary, " ", (integer_to_binary(V))/binary>>
             || {K, V} <- lists:sort(maps:to_list(By))],
    <<"said by: ", (join(Parts))/binary>>;
speaker_line(_) ->
    skip.

%% The interesting number when tuning dictionaries: which slots the rules are
%% actually managing to fill.
slot_line(#{slots := Slots, total := Total}) when map_size(Slots) > 0, Total > 0 ->
    Order = [who, what, 'when', where, how, why],
    Parts = [<<(atom_to_binary(S))/binary, " ",
               (pct_bin(maps:get(S, Slots, 0), Total))/binary>>
             || S <- Order],
    <<"slots filled: ", (join(Parts))/binary>>;
slot_line(_) ->
    skip.

enrich_line(#{by_source := By}, _Extractor) when map_size(By) > 0 ->
    Parts = [<<(atom_to_binary(K))/binary, " ", (integer_to_binary(V))/binary>>
             || {K, V} <- lists:sort(maps:to_list(By))],
    <<"source: ", (join(Parts))/binary>>;
enrich_line(_, _) ->
    skip.

extractor_line(#{error := Reason}) ->
    iolist_to_binary(io_lib:format("extractor unavailable (~p)", [Reason]));
extractor_line(#{observed := Obs} = E) ->
    <<"observed: ", (integer_to_binary(Obs))/binary, " messages, ",
      (integer_to_binary(maps:get(skipped, E, 0)))/binary, " skipped, ",
      (integer_to_binary(maps:get(dropped, E, 0)))/binary,
      " below confidence, ",
      (integer_to_binary(maps:get(errors, E, 0)))/binary, " errors">>;
extractor_line(_) ->
    skip.

llm_line(#{llm_enabled := false}) ->
    <<"llm enrichment: off">>;
llm_line(#{llm_enabled := true} = E) ->
    <<"llm enrichment: ", (integer_to_binary(maps:get(llm_ok, E, 0)))/binary,
      " ok, ", (integer_to_binary(maps:get(llm_failed, E, 0)))/binary,
      " failed, ", (integer_to_binary(maps:get(llm_queue, E, 0)))/binary,
      " queued, ", (integer_to_binary(maps:get(llm_dropped, E, 0)))/binary,
      " dropped">>;
llm_line(_) ->
    skip.

pct_bin(Part, Whole) ->
    case inky_fmt:pct(Part, Whole) of
        undefined -> <<"?">>;
        P -> <<(integer_to_binary(P))/binary, "%">>
    end.

join(Parts) -> iolist_to_binary(lists:join(<<", ">>, Parts)).

%%--------------------------------------------------------------------
%% Alerts
%%--------------------------------------------------------------------

%% Edge-triggered by inky_sensor_server: one entry per condition currently
%% true, keyed so a condition that stays true isn't re-announced. Thresholds
%% are re-read from app env every poll, the same way host_sensor does it, so
%% they can be retuned live with application:set_env/3.
alerts(Reading, _Cfg) ->
    down_alerts(Reading)
        ++ stall_alerts(Reading)
        ++ queue_alerts(Reading)
        ++ size_alerts(Reading).

down_alerts(Reading) ->
    [{store_down, <<"fact store is not running - nothing is being remembered">>}
     || maps:get(store_up, Reading, true) =:= false]
        ++
    [{extractor_down, <<"fact extractor is not running - messages are not "
                        "being parsed">>}
     || maps:get(extractor_up, Reading, true) =:= false].

%% Messages arriving but no facts coming out. Deliberately measured as a delta
%% across polls rather than off a timestamp: a quiet chat is not a stall, and
%% the whole point of this alert is to catch a parser that has started
%% throwing on everything it sees. Only messages the extractor tried count:
%% skipped ones (commands such as "/hub volume up") yield no fact by design,
%% and a burst of them once tripped this.
stall_alerts(#{delta := Delta}) when is_map(Delta) ->
    Observed = case {maps:get(observed, Delta, undefined), maps:get(skipped, Delta, undefined)} of
                   {O, S} when is_integer(O), is_integer(S) -> O - S;
                   {O, _} -> O
               end,
    Facts = maps:get(facts, Delta, undefined),
    Errors = maps:get(errors, Delta, undefined),
    Threshold = cfg(stall_observed, ?DEFAULT_STALL_OBSERVED),
    case is_integer(Observed) andalso Observed >= Threshold
         andalso Facts =:= 0 of
        true ->
            Why = case is_integer(Errors) andalso Errors > 0 of
                      true -> <<" (extractor is throwing)">>;
                      false -> <<>>
                  end,
            [{extraction_stalled,
              <<(integer_to_binary(Observed))/binary,
                " messages observed since the last check and not one fact "
                "recorded", Why/binary>>}];
        false ->
            []
    end;
stall_alerts(_) ->
    [].

queue_alerts(#{extractor := #{llm_queue := N}}) ->
    Threshold = cfg(queue_alert, ?DEFAULT_QUEUE_ALERT),
    [{llm_backlog,
      <<"fact enrichment is ", (integer_to_binary(N))/binary,
        " behind - Ollama is not keeping up">>}
     || is_integer(N), N > Threshold];
queue_alerts(_) ->
    [].

%% DETS cannot grow past 2GB. Say so well before it gets there, because the
%% failure mode at the ceiling is writes silently erroring.
size_alerts(#{store := #{file_size := Bytes}}) when is_integer(Bytes) ->
    Limit = cfg(size_alert_mb, ?DEFAULT_SIZE_ALERT_MB) * 1024 * 1024,
    [{store_size,
      <<"fact store is ", (inky_fmt:bytes(Bytes))/binary,
        " - DETS cannot grow past 2G">>}
     || Bytes > Limit];
size_alerts(_) ->
    [].

%%--------------------------------------------------------------------
%% Config
%%--------------------------------------------------------------------

cfg(Key, Default) ->
    inky_env:get([fact_sensor, Key], Default).
