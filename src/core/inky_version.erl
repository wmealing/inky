-module(inky_version).

%% Which deploy is running. `make deploy' writes priv/version on the Mac
%% before the source goes to the NUC: local date and time of the deploy,
%% the git commit, and ", modified" when there were uncommitted changes:
%%
%%   2026-10-22 14:05 (git 29128c4, modified)
%%
%% load/0 reads it once at start, so get/0 reports the code actually
%% running even if a newer file has since been installed. A build that
%% never went through make has no file.

-export([load/0, get/0]).

-define(KEY, {?MODULE, version}).
-define(NONE, <<"dev build (not deployed)">>).

load() ->
    V = read(),
    persistent_term:put(?KEY, V),
    V.

get() ->
    case persistent_term:get(?KEY, undefined) of
        undefined -> load();
        V -> V
    end.

read() ->
    case [F || F <- [from_priv_dir(), from_beam_path()], F =/= undefined, filelib:is_regular(F)] of
        [File | _] ->
            {ok, Bin} = file:read_file(File),
            case string:trim(Bin) of
                <<>> -> ?NONE;
                V -> V
            end;
        [] ->
            ?NONE
    end.

%% code:priv_dir/1 needs inky loaded as an application; the beam's own
%% location covers `erl -pa'.
from_priv_dir() ->
    case code:priv_dir(inky) of
        {error, _} -> undefined;
        Dir -> filename:join(Dir, "version")
    end.

from_beam_path() ->
    case code:which(?MODULE) of
        Beam when is_list(Beam) -> filename:join([filename:dirname(Beam), "..", "priv", "version"]);
        _ -> undefined
    end.
