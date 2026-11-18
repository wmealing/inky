-module(telega@testing@storage).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([check/2]).
-moduledoc(~" The contract every `KeyValueStorage` backend has to meet, as one function
 a backend's test suite calls.

 ```gleam
 import telega/testing/storage as storage_contract

 pub fn satisfies_the_storage_contract_test() {
   storage_contract.check(my_backend, prefix: \"contract:\")
 }
 ```

 `check` panics with the clause that failed. It only touches keys starting
 with `prefix` and deletes them again, so it is safe against a shared
 database as long as the prefix is this suite's own.").

-spec sorted({ok, list(binary())} | {error, CAPU}) -> {ok, list(binary())} | {error, CAPU}.
sorted(Scanned) ->
    case Scanned of
        {ok, Keys} ->
            {ok, gleam@list:sort(gleam@list:unique(Keys), fun gleam@string:compare/2)};

        {error, E} ->
            {error, E}
    end.

-spec expect(boolean(), binary()) -> nil.
expect(Ok, What) ->
    case Ok of
        true ->
            nil;

        false ->
            erlang:error(#{
                gleam_error => panic,
                message => <<"storage contract: "/utf8, What/binary>>,
                file => ~"src/telega/testing/storage.gleam",
                module => ~"telega/testing/storage",
                function => ~"expect",
                line => 180
            })
    end.

-spec scan_pages(telega@storage:key_value_storage(CAPM), binary(), gleam@option:option(binary()), list(binary())) -> {ok, list(binary())} | {error, CAPM}.
-doc(~" Two keys at a time, until the backend says there are no more.").
scan_pages(Kv, Prefix, Cursor, Acc) ->
    case (erlang:element(7, Kv))(Prefix, Cursor, 2) of
        {ok, {Keys, none}} ->
            {ok, lists:append(Acc, Keys)};

        {ok, {Keys@1, Next}} ->
            scan_pages(Kv, Prefix, Next, lists:append(Acc, Keys@1));

        {error, E} ->
            {error, E}
    end.

-spec check(telega@storage:key_value_storage(any()), binary()) -> nil.
-doc(~" Exercise `kv`: get on a missing key, set/get/overwrite/delete, a literal
 `scan` prefix (no `_`, `%`, `*` or `?` wildcards) that pages to
 completion, TTL expiry, and `compare_and_set` against an absent, a
 present, a differing and an expired value.").
check(Kv, Prefix) ->
    Key = fun(Name) ->
        <<Prefix/binary, Name/binary>>
    end,
    Keys = [~"a", ~"my_flow:a", ~"myXflow:b", ~"my%flow:c", ~"my*flow:d", ~"gone", ~"live", ~"cas", ~"page:1", ~"page:2", ~"page:3", ~"page:4", ~"page:5"],
    gleam@list:each(Keys, fun(Name) ->
        _ = (erlang:element(6, Kv))(Key(Name))
    end),
    expect((erlang:element(2, Kv))(Key(~"a")) =:= {ok, none}, ~"get on a missing key is Ok(None)"),
    expect((erlang:element(3, Kv))(Key(~"a"), ~"1") =:= {ok, nil}, ~"set succeeds"),
    expect((erlang:element(2, Kv))(Key(~"a")) =:= {ok, {some, ~"1"}}, ~"get returns what was set"),
    expect((erlang:element(3, Kv))(Key(~"a"), ~"2") =:= {ok, nil}, ~"set overwrites"),
    expect((erlang:element(2, Kv))(Key(~"a")) =:= {ok, {some, ~"2"}}, ~"get returns the newer value"),
    expect((erlang:element(6, Kv))(Key(~"a")) =:= {ok, nil}, ~"delete succeeds"),
    expect((erlang:element(2, Kv))(Key(~"a")) =:= {ok, none}, ~"get after delete is Ok(None)"),
    expect((erlang:element(6, Kv))(Key(~"a")) =:= {ok, nil}, ~"delete of a missing key succeeds"),
    _ = (erlang:element(3, Kv))(Key(~"my_flow:a"), ~"1"),
    _ = (erlang:element(3, Kv))(Key(~"myXflow:b"), ~"2"),
    _ = (erlang:element(3, Kv))(Key(~"my%flow:c"), ~"3"),
    _ = (erlang:element(3, Kv))(Key(~"my*flow:d"), ~"4"),
    expect(sorted(telega@storage:scan_all(Kv, Key(~"my_flow:"))) =:= {ok, [Key(~"my_flow:a")]}, ~"scan treats `_` in the prefix literally"),
    expect(sorted(telega@storage:scan_all(Kv, Key(~"my%flow:"))) =:= {ok, [Key(~"my%flow:c")]}, ~"scan treats `%` in the prefix literally"),
    expect(sorted(telega@storage:scan_all(Kv, Key(~"my*flow:"))) =:= {ok, [Key(~"my*flow:d")]}, ~"scan treats `*` in the prefix literally"),
    expect(sorted(telega@storage:scan_all(Kv, Key(~"my"))) =:= {ok, begin
        _pipe = [Key(~"my%flow:c"), Key(~"my*flow:d"), Key(~"my_flow:a"), Key(~"myXflow:b")],
        gleam@list:sort(_pipe, fun gleam@string:compare/2)
    end}, ~"scan returns every key under the prefix"),
    expect((erlang:element(4, Kv))(Key(~"gone"), ~"v", -1) =:= {ok, nil}, ~"set_with_ttl succeeds"),
    expect((erlang:element(2, Kv))(Key(~"gone")) =:= {ok, none}, ~"an expired key reads as missing"),
    expect(sorted(telega@storage:scan_all(Kv, Key(~"gone"))) =:= {ok, []}, ~"an expired key is not scanned"),
    expect((erlang:element(4, Kv))(Key(~"live"), ~"v", 60000) =:= {ok, nil}, ~"set_with_ttl succeeds"),
    expect((erlang:element(2, Kv))(Key(~"live")) =:= {ok, {some, ~"v"}}, ~"a key with time left reads back"),
    expect((erlang:element(5, Kv))(Key(~"cas"), none, ~"1", none) =:= {ok, true}, ~"compare_and_set writes an absent key"),
    expect((erlang:element(2, Kv))(Key(~"cas")) =:= {ok, {some, ~"1"}}, ~"the written value reads back"),
    expect((erlang:element(5, Kv))(Key(~"cas"), none, ~"2", none) =:= {ok, false}, ~"compare_and_set expecting an absent key refuses a present one"),
    expect((erlang:element(5, Kv))(Key(~"cas"), {some, ~"0"}, ~"2", none) =:= {ok, false}, ~"compare_and_set refuses a value other than the expected one"),
    expect((erlang:element(2, Kv))(Key(~"cas")) =:= {ok, {some, ~"1"}}, ~"a refused compare_and_set leaves the value alone"),
    expect((erlang:element(5, Kv))(Key(~"cas"), {some, ~"1"}, ~"2", none) =:= {ok, true}, ~"compare_and_set replaces the expected value"),
    expect((erlang:element(2, Kv))(Key(~"cas")) =:= {ok, {some, ~"2"}}, ~"the replacement reads back"),
    expect((erlang:element(5, Kv))(Key(~"cas"), {some, ~"2"}, ~"3", {some, -1}) =:= {ok, true}, ~"compare_and_set with a ttl succeeds"),
    expect((erlang:element(2, Kv))(Key(~"cas")) =:= {ok, none}, ~"a compare_and_set that already expired reads as missing"),
    expect((erlang:element(5, Kv))(Key(~"cas"), none, ~"4", {some, 60000}) =:= {ok, true}, ~"compare_and_set treats an expired key as absent"),
    expect((erlang:element(2, Kv))(Key(~"cas")) =:= {ok, {some, ~"4"}}, ~"the value written over an expired one reads back"),
    Pages = [~"page:1", ~"page:2", ~"page:3", ~"page:4", ~"page:5"],
    gleam@list:each(Pages, fun(Name) ->
        _ = (erlang:element(3, Kv))(Key(Name), ~"p")
    end),
    expect(sorted(scan_pages(Kv, Key(~"page:"), none, [])) =:= {ok, gleam@list:map(Pages, Key)}, ~"scan pages through every key under the prefix"),
    expect(sorted(telega@storage:scan_all(Kv, Key(~"page:"))) =:= {ok, gleam@list:map(Pages, Key)}, ~"scan_all returns every key under the prefix"),
    gleam@list:each(Keys, fun(Name) ->
        _ = (erlang:element(6, Kv))(Key(Name))
    end).

