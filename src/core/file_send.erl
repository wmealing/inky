-module(file_send).

%% Files on the NUC, sent to the chat to download.
%%
%% Buttons: when an answer names files (file_mentions:candidates/1 finds the
%% words that look like paths), offer/2 sends a message with one
%% "📎 learning.md" button per file that exists, and a press sends that file
%% (callback/2, from inky's button/2). More than ?MAX_BUTTONS files is a
%% listing, not an answer about files, so none are offered.
%%
%% Asking: "send me learning.md", "download notes/plan.txt", "/get todo.md"
%% (handle/2, a route), for files the answer didn't name.
%%
%% Every path goes through inky_files:resolve(_, read), so the bot sends
%% only what read_file would show, and never a secret. A button carries the
%% path itself ("f:~/inky-work/learning.md", Telegram's 64 bytes at most;
%% a file too deep for that gets no button),
%% not an id kept here, so buttons keep working after a restart; the press
%% is checked again as if typed. Bots may send up to 50 MB.

-include_lib("kernel/include/file.hrl").

-export([offer/2, callback/2, handle/2, send/2]).
%% For tests.
-export([buttons/1, check/1]).

-define(MAX_BUTTONS, 5).
-define(MAX_BYTES, 50 * 1024 * 1024).
-define(PREFIX, "f:").

%% Never raises: a reply is already out, and this is only an extra.
-spec offer(integer(), unicode:chardata()) -> ok.
offer(ChatId, Text) ->
    try buttons(unicode:characters_to_binary(Text)) of
        [] -> ok;
        Rows -> inky_telegram:send_keyboard(ChatId, <<"Download:"/utf8>>, Rows), ok
    catch
        Class:Reason ->
            io:format("FILE_SEND: offering files failed: ~p:~p~n", [Class, Reason])
    end.

%% One row per file the text names and we may send.
-spec buttons(binary()) -> [[{binary(), binary()}]].
buttons(Text) ->
    Files = lists:usort([Full || C <- file_mentions:candidates(Text),
                                 {ok, Full} <- [check(C)]]),
    case length(Files) =< ?MAX_BUTTONS of
        true -> [[{label(Full), Data}] || Full <- Files, Data <- data(Full)];
        false -> []
    end.

-spec callback(binary(), map()) -> {answer, binary()} | pass.
callback(<<?PREFIX, Path/binary>>, #{chat := ChatId}) ->
    case check(Path) of
        {ok, Full} ->
            case send(ChatId, Full) of
                ok -> {answer, <<>>};
                {error, _} -> {answer, <<"Sending it failed (it's in the log).">>}
            end;
        {error, Why} ->
            {answer, Why}
    end;
callback(_Data, _Ctx) ->
    pass.

-spec handle(binary(), map()) -> {reply_document, string()} | {reply, binary()} | pass.
handle(Text, _Ctx) ->
    case file_mentions:request(Text) of
        {ok, Path} ->
            case check(Path) of
                {ok, Full} -> {reply_document, Full};
                {error, Why} -> {reply, Why}
            end;
        {error, nil} ->
            pass
    end.

-spec send(integer(), string()) -> ok | {error, term()}.
send(ChatId, Full) ->
    case file:read_file(Full) of
        {ok, Bytes} -> inky_telegram:send_document(ChatId, filename:basename(Full), Bytes);
        {error, Reason} = E ->
            io:format("FILE_SEND: reading ~ts failed: ~p~n", [Full, Reason]),
            E
    end.

%% {ok, FullPath} for a file we may send, else {error, Why} for the chat.
-spec check(unicode:chardata()) -> {ok, string()} | {error, binary()}.
check(Path) ->
    Resolved = try inky_files:resolve(Path, read)
               catch error:too_many_links -> {error, ["Too many symlinks in ", Path, "."]}
               end,
    case Resolved of
        {ok, Full} ->
            case file:read_file_info(Full) of
                {ok, #file_info{type = regular, size = Size}} when Size =< ?MAX_BYTES ->
                    {ok, Full};
                {ok, #file_info{type = regular}} ->
                    {error, bin([Full, " is over 50 MB, more than Telegram takes from a bot."])};
                {ok, #file_info{}} ->
                    {error, bin([Full, " isn't a file."])};
                {error, _} ->
                    {error, bin(["There's no ", Full, "."])}
            end;
        {error, Why} ->
            {error, bin(Why)}
    end.

label(Full) ->
    bin(["📎 ", filename:basename(Full)]).

%% The button's data: the path with home as "~", or failing Telegram's 64
%% bytes, relative to its root if that still finds this file; else none.
data(Full) ->
    Home = inky_files:expand("~"),
    Short = case string:prefix(Full, Home) of
                "/" ++ _ = Rest -> "~" ++ Rest;
                _ -> Full
            end,
    Relative = inky_files:relative(Full, read),
    case [D || P <- [Short, Relative], D <- [bin([?PREFIX, P])], byte_size(D) =< 64,
               check(P) =:= {ok, Full}] of
        [Data | _] -> [Data];
        [] -> []
    end.

bin(Chars) ->
    unicode:characters_to_binary(Chars).
