-module(esp_job).

%% Code for the ESP nodes to run: a module with -behaviour(esp_job), kept in
%% src/esp/jobs/. rebar3 compiles it into inky's ebin like any module, but it
%% never runs on the NUC: esp_link sends its beam to every node when it
%% connects, and /esp call runs its functions there. It may call what AtomVM
%% has (its estdlib, gpio, i2c, network, esp, and the ble NIFs), and must
%% keep to it: no re, no inky modules.
%%
%% AtomVM can't replace a loaded module, so after changing a job (and
%% deploying, or make hot), /esp restart: the node reboots, reconnects and
%% is sent the new one.
%%
%% beam/1 is what goes over the wire: the compiled module with only the
%% chunks AtomVM reads, and the literal table uncompressed, since the ESP's
%% AtomVM has no zlib (what AtomVM's packbeam does for main.avm).

-export([jobs/0, beam/1, prepare/1]).

%% One line for /esp jobs.
-callback describe() -> binary().

%% Chunks AtomVM uses (packbeam's list, with Line for stacktraces).
-define(CHUNKS, ["AtU8", "Code", "ExpT", "LocT", "ImpT", "LitU", "FunT", "StrT",
                 "LitT", "Type", "Line"]).

-spec jobs() -> [module()].
jobs() ->
    lists:sort(inky_plugins:implementing(esp_job)).

-spec beam(module()) -> {ok, binary()} | {error, binary()}.
beam(Mod) ->
    case lists:member(Mod, jobs()) andalso code:get_object_code(Mod) of
        false -> {error, <<(atom_to_binary(Mod))/binary, " isn't an ESP job">>};
        error -> {error, <<"no beam for ", (atom_to_binary(Mod))/binary>>};
        {Mod, Beam, _File} -> prepare(Beam)
    end.

-spec prepare(binary()) -> {ok, binary()} | {error, binary()}.
prepare(Beam) ->
    case beam_lib:all_chunks(Beam) of
        {ok, _Mod, Chunks} ->
            Kept = [uncompressed(C) || {Id, _} = C <- Chunks, lists:member(Id, ?CHUNKS)],
            {ok, Out} = beam_lib:build_module(Kept),
            {ok, Out};
        {error, beam_lib, Reason} ->
            {error, iolist_to_binary(io_lib:format("not a beam: ~p", [Reason]))}
    end.

%% A compressed LitT is <<UncompressedSize:32, ZlibData>>; uncompressed is
%% <<0:32, Data>>.
uncompressed({"LitT", <<0:32, _/binary>>} = C) -> C;
uncompressed({"LitT", <<_Size:32, Z/binary>>}) -> {"LitT", <<0:32, (zlib:uncompress(Z))/binary>>};
uncompressed(C) -> C.
