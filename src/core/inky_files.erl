-module(inky_files).

%% Where the file tools (read_file, write_file, execute_file) may go.
%%
%% Each access kind has its own list of root directories, from the `inky'
%% app env `files' ("~" is the bot user's home):
%%
%%   {files, [{read,    ["~/inky", "~/inky-work"]},
%%            {write,   ["~/inky-work", "~/inky"]},
%%            {execute, ["~/inky-work"]}]}
%%
%% Those are also the defaults. A path is allowed only if, after resolving
%% "..", "." and symlinks, it lies under one of the roots for that kind --
%% so neither "../../etc/passwd" nor a symlink pointing out of a root gets
%% through. A relative path is taken from the first root that has it, else
%% the first root. Writes go to ~/inky-work first: on the NUC, ~/inky is
%% the copy `make deploy' rsyncs with --delete, so a new file saved there
%% ("save this to learning.md") would be gone after the next deploy.
%%
%% Secrets are refused for every kind, whatever the roots say: the bot
%% token and API keys (sys.config, bot.config), the Erlang cookie (vm.args,
%% .erlang.cookie) and anything under .ssh. The model's output ends up in
%% the chat history, and a write to vm.args could lock us out.

-export([resolve/2, roots/1, relative/2, expand/1, expand/2]).
-export([normalize/1, secret/1]).          %% for tests

-define(DEFAULTS, [{read, ["~/inky", "~/inky-work"]},
                   {write, ["~/inky-work", "~/inky"]},
                   {execute, ["~/inky-work"]}]).
-define(MAX_LINKS, 32).

-type kind() :: read | write | execute.

%% {ok, AbsolutePath} | {error, Why}, Why a sentence for the chat.
-spec resolve(unicode:chardata(), kind()) -> {ok, string()} | {error, iolist()}.
resolve(Path0, Kind) ->
    Roots = roots(Kind),
    Path = expand(unicode:characters_to_list(Path0)),
    Joined = case {filename:pathtype(Path), Roots} of
                 {absolute, _} -> Path;
                 {_, [First | _]} ->
                     case [J || R <- Roots, J <- [filename:join(R, Path)], filelib:is_file(J)] of
                         [Existing | _] -> Existing;
                         [] -> filename:join(First, Path)
                     end;
                 {_, []} -> Path
             end,
    Full = real(normalize(Joined)),
    RealRoots = [real(normalize(R)) || R <- Roots],
    case {secret(Full), [R || R <- RealRoots, under(Full, R)]} of
        {true, _} ->
            {error, ["Refused: ", Full, " holds secrets (tokens, keys or the cookie)."]};
        {false, []} ->
            {error, ["Refused: ", Full, " is outside the directories allowed for ",
                     atom_to_list(Kind), " (", lists:join(", ", Roots), ")."]};
        {false, _} ->
            {ok, Full}
    end.

roots(Kind) ->
    Cfg = case inky_env:get([files], []) of
              L when is_list(L) -> L;
              _ -> []
          end,
    Dirs = proplists:get_value(Kind, Cfg, proplists:get_value(Kind, ?DEFAULTS)),
    [expand(unicode:characters_to_list(D)) || D <- Dirs].

%% Path as shown to the user: relative to the root it's under.
relative(Full, Kind) ->
    case [R || R <- roots(Kind), under(Full, real(normalize(R)))] of
        [R | _] ->
            case string:prefix(Full, real(normalize(R))) of
                "" -> ".";
                "/" ++ Rest -> Rest;
                Rest -> Rest
            end;
        [] -> Full
    end.

%%--------------------------------------------------------------------

%% "~" and "~/..." to the bot user's home; anything else as it is.
-spec expand(string()) -> string().
expand(P) -> expand(P, home()).

-spec expand(string(), string()) -> string().
expand("~", Home) -> Home;
expand("~/" ++ Rest, Home) -> filename:join(Home, Rest);
expand(P, _Home) -> P.

home() ->
    case os:getenv("HOME") of
        false -> {ok, [[H]]} = init:get_argument(home), H;
        H -> H
    end.

under(Path, Root) ->
    Path =:= Root orelse lists:prefix(filename:split(Root), filename:split(Path)).

%% Lexical: drop "." and apply ".." without touching the disk.
normalize(Path) ->
    filename:join(
      lists:reverse(
        lists:foldl(fun(".", Acc) -> Acc;
                       ("..", [Root]) -> [Root];
                       ("..", [_ | Rest]) -> Rest;
                       (P, Acc) -> [P | Acc]
                    end, [], filename:split(Path)))).

%% Follow symlinks component by component, so a link inside a root can't
%% lead outside it. Components that don't exist yet (a file about to be
%% written) are kept as they are.
real(Path) ->
    [Root | Parts] = filename:split(Path),
    real(Root, Parts, 0).

real(Acc, [], _Hops) ->
    Acc;
real(_Acc, _Parts, Hops) when Hops > ?MAX_LINKS ->
    error(too_many_links);
real(Acc, [P | Rest], Hops) ->
    Next = filename:join(Acc, P),
    case file:read_link(Next) of
        {ok, Target} ->
            Abs = case filename:pathtype(Target) of
                      absolute -> Target;
                      _ -> filename:join(Acc, Target)
                  end,
            [Root | Parts] = filename:split(normalize(Abs)),
            real(Root, Parts ++ Rest, Hops + 1);
        {error, _} ->
            real(Next, Rest, Hops)
    end.

secret(Path) ->
    Parts = filename:split(Path),
    Base = filename:basename(Path),
    lists:member(".ssh", Parts)
        %% bot.config.example is tracked in git but holds what looks like
        %% a real token (see CLAUDE.md).
        orelse lists:member(Base, ["sys.config", "bot.config", "bot.config.example",
                                   "vm.args", ".erlang.cookie"])
        orelse lists:suffix(".pem", Base)
        orelse lists:prefix("id_rsa", Base) orelse lists:prefix("id_ed25519", Base).
