-module(validate).

%% Who may use the bot: the `allowed_users' setting, Telegram usernames.
%% Everyone else is turned away, and someone with no username at all (<<>>)
%% is never allowed.

-export([for/1]).

-define(DEFAULT_ALLOWED, [<<"wmealing">>]).

-spec for(binary()) -> boolean().
for(<<>>) ->
    false;
for(Username) ->
    Allowed = [unicode:characters_to_binary(U) || U <- inky_env:get([allowed_users], ?DEFAULT_ALLOWED)],
    lists:member(string:lowercase(Username), [string:lowercase(U) || U <- Allowed]).
