-module(telega@context).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new/6]).
-export_type([context/3]).
-moduledoc(~" The per-update context every handler receives.

 A `Context` is built by the chat instance for each update and dropped once
 the update is handled. It carries the update, the session loaded for this
 chat, the injected `dependencies`, the API configuration and a
 [`Scope`](scope.html) for per-update scratch state. Handlers return a
 (possibly updated) `Context`; `bot.next_session` is how a handler changes
 the session it will hand back.

 `bot.Context` is the same type under its historical name.").

-type context(ACTF, ACTG, ACTH) :: {context, binary(), telega@update:update(), telega@internal@config:config(), ACTF, ACTH, gleam@option:option(binary()), telega@model@types:user(), telega@scope:scope()} | {gleam_phantom, ACTG}.

-spec new(binary(), telega@update:update(), telega@internal@config:config(), ACTI, ACTJ, telega@model@types:user()) -> context(ACTI, any(), ACTJ).
-doc(~" A fresh context for one update, with an empty scope.").
new(Key, Update, Config, Session, Dependencies, Bot_info) ->
    {context, Key, Update, Config, Session, Dependencies, none, Bot_info, telega@scope:new()}.

