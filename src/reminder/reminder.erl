-module(reminder).

%% Reminders over chat, answered in inky:route/3 before the model (they
%% write state, and a small model would say "sure!" and never do it):
%%
%%   remind me to call mum tomorrow at 7pm
%%   remind me in 20 minutes to check the oven
%%   set a reminder for me to go to sleep in 1 minute
%%   can you remind me ...      tell me in 10 minutes to ...
%%   reminders / what are my reminders?
%%   cancel reminder 3 / cancel the oven reminder
%%
%% The reply always says the time understood ("tomorrow (Sun 1 Nov) at
%% 7:00pm"), so a misreading shows at once. A "remind me" whose time can't
%% be read is answered with what is understood, never passed to the model.
%% reminder_server stores and sends them; reminder_time reads the time.
%%
%% Other ways of asking are rewritten to "remind me ..." first (normalize/1):
%% "set a reminder for me to go to sleep in 1 minute" went to the model,
%% which has no way to set one, said "Sure, I'll set a reminder", and
%% nothing came (1 Nov 2026).

-export([handle/2, when_text/2]).
%% Pure, for tests.
-export([request/2, normalize/1]).

-spec handle(binary(), #{chat := integer(), atom() => term()}) -> {reply, binary()} | pass.
handle(Text, #{chat := Chat}) ->
    T = normalize(string:trim(Text, both, " \t\n.!?")),
    case command(string:lowercase(T)) of
        list -> {reply, list_text(reminder_server:list(Chat))};
        {cancel, Which} -> {reply, cancel_text(Which, reminder_server:cancel(Chat, Which))};
        create -> {reply, create(Chat, T)};
        pass -> pass
    end.

command(L) ->
    case {re:run(L, "^(/reminders|reminders|(what are|show|list)( all)?( my)? reminders|any reminders)$"),
          re:run(L, "^(?:cancel|delete|remove)(?: the| my)? reminder (?:number |no\\.? |#)?(\\d+)$",
                 [{capture, all_but_first, binary}]),
          re:run(L, "^(?:cancel|delete|remove)(?: the| my)? (.+?) reminder$|"
                    "^(?:cancel|delete|remove)(?: the| my)? reminder (?:about |for |to )?(.+)$",
                 [{capture, all_but_first, binary}]),
          re:run(L, "^remind me\\b")} of
        {{match, _}, _, _, _} -> list;
        {_, {match, [N]}, _, _} -> {cancel, binary_to_integer(N)};
        {_, _, {match, Words}, _} -> {cancel, iolist_to_binary(Words)};
        {_, _, _, {match, _}} -> create;
        _ -> pass
    end.

%% "set a reminder (for me) to X ...", "can you remind me ...", "reminder: X
%% at 7pm", "tell me in 10 minutes to X", "wake me up at 7am" -> "remind me
%% ...", without a trailing "from now". Anything else
%% as it is. "tell/ping me" only with a time right after it, so "tell me at
%% what time..." is still a question.
-spec normalize(binary()) -> binary().
normalize(T) ->
    Polite = "^(?:(?:hey |ok |okay )?(?:can|could|would|will) you (?:please )?|please |pls )?",
    Rules = [{Polite ++ "(?:set|add|create|make|schedule|put in)(?: me)?(?: a| an| one)? reminder"
                       "(?: for me)?[:,]?\\s*(.*)$", "remind me \\1"},
             {Polite ++ "remind me\\b\\s*(.*)$", "remind me \\1"},
             {"^(?:new )?reminder(?: for me)?(?::|,| to)\\s*(.*)$", "remind me to \\1"},
             {Polite ++ "(?:tell|ping|message|nudge|alert|text) me "
                        "((?:in (?:\\d|an? |half)|at \\d|tomorrow|tonight).*)$", "remind me \\1"},
             {Polite ++ "wake me(?: up)? ((?:in|at|tomorrow|on) .*)$", "remind me to wake up \\1"}],
    %% "in 7 hours from now" says nothing "in 7 hours" doesn't.
    re:replace(rewrite(T, Rules), "\\s+from now(?=\\s|$)", "", [caseless, unicode, {return, binary}]).

rewrite(T, []) -> T;
rewrite(T, [{Re, To} | Rest]) ->
    case re:run(T, Re, [caseless, unicode]) of
        {match, _} ->
            string:trim(re:replace(T, Re, To, [caseless, unicode, {return, binary}]));
        nomatch ->
            rewrite(T, Rest)
    end.

create(Chat, Text) ->
    Now = erlang:system_time(second),
    case request(Text, Now) of
        {ok, What, Due} ->
            case reminder_server:add(Chat, What, Due) of
                {ok, #{id := Id}} ->
                    iolist_to_binary(["OK, reminder ", integer_to_list(Id), ", ",
                                      when_text(Due, Now), ": ", What]);
                {error, Reason} ->
                    io:format("REMINDER: storing failed: ~p~n", [Reason]),
                    <<"Sorry, I couldn't save that reminder.">>
            end;
        {error, past} ->
            <<"That time has already passed.">>;
        {error, no_what} ->
            <<"What should I remind you about? E.g. \"remind me to call mum at 7pm\".">>;
        {error, no_time} ->
            <<"When should I remind you? E.g. \"remind me to call mum tomorrow at 7pm\", "
              "\"... in 20 minutes\" or \"... on friday at 9am\".">>
    end.

%% "remind me <what> <when>" or "remind me <when> to <what>": the longest
%% run of words at either end that reads entirely as a time is the when.
-spec request(binary(), integer()) -> {ok, binary(), integer()} | {error, no_time | past | no_what}.
request(Text, Now) ->
    {match, [Rest]} = re:run(Text, "^remind me\\s*(.*)$", [caseless, {capture, all_but_first, binary}]),
    Words = string:lexemes(Rest, " "),
    N = length(Words),
    %% Time first ("in 20 minutes to ..."): it must be followed by "to"/"that"/"about".
    Leading = [{lists:sublist(Words, I), lists:nthtail(I, Words)} || I <- lists:seq(N, 1, -1)],
    Trailing = [{lists:nthtail(N - I, Words), lists:sublist(Words, N - I)} || I <- lists:seq(N, 1, -1)],
    Tries = [{When, What} || {When, [Sep | What]} <- Leading, is_sep(Sep)]
            ++ [{When, What} || {When, What} <- Trailing],
    pick(Tries, Now, no_time).

pick([], _Now, Why) -> {error, Why};
pick([{When, What} | Rest], Now, Why) ->
    case reminder_time:parse(join(When), Now) of
        {ok, Due} ->
            case what(What) of
                <<>> -> {error, no_what};
                W -> {ok, W, Due}
            end;
        %% Not retried shorter: "today at 7am" at 10am must not quietly
        %% become "at 7am", i.e. tomorrow.
        {error, past} -> {error, past};
        {error, unknown} -> pick(Rest, Now, Why)
    end.

is_sep(W) -> lists:member(string:lowercase(W), [<<"to">>, <<"that">>, <<"about">>]).

what(Words) ->
    W = case Words of
            [First | More] -> case is_sep(First) of true -> More; false -> Words end;
            [] -> []
        end,
    string:trim(join(W), both, " ,.!?").

join(Words) -> iolist_to_binary(lists:join(<<" ">>, Words)).

%%--------------------------------------------------------------------
%% Wording
%%--------------------------------------------------------------------

%% "today at 7:00pm", "tomorrow (Sun 1 Nov) at 9:00am", "Fri 6 Nov at
%% 9:00am", plus "(in 20 min)" when it's soon.
-spec when_text(integer(), integer()) -> binary().
when_text(Due, Now) ->
    {Date, {H, M, _}} = calendar:system_time_to_local_time(Due, second),
    {Today, _} = calendar:system_time_to_local_time(Now, second),
    Days = calendar:date_to_gregorian_days(Date) - calendar:date_to_gregorian_days(Today),
    Day = case Days of
              0 -> "today";
              1 -> ["tomorrow (", short_date(Date), ")"];
              -1 -> "yesterday";
              _ -> short_date(Date)
          end,
    Soon = case Due - Now of
               S when S > 0, S < 3600 -> [" (in ", integer_to_list(max(1, (S + 30) div 60)), " min)"];
               _ -> []
           end,
    iolist_to_binary([Day, " at ", clock(H, M), Soon]).

clock(H, M) ->
    io_lib:format("~b:~2..0b~s", [case H rem 12 of 0 -> 12; H12 -> H12 end, M,
                                  case H < 12 of true -> "am"; false -> "pm" end]).

short_date({_, Mo, D} = Date) ->
    [element(calendar:day_of_the_week(Date), {"Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"}),
     " ", integer_to_list(D), " ",
     element(Mo, {"Jan", "Feb", "Mar", "Apr", "May", "Jun",
                  "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"})].

list_text([]) ->
    <<"No reminders set.">>;
list_text(Rs) ->
    Now = erlang:system_time(second),
    iolist_to_binary(["Your reminders:\n",
                      lists:join("\n", [[integer_to_list(Id), ". ", when_text(Due, Now), ": ", What]
                                        || #{id := Id, due := Due, what := What} <- Rs])]).

cancel_text(_Which, {ok, #{id := Id, what := What}}) ->
    iolist_to_binary(["Cancelled reminder ", integer_to_list(Id), ": ", What]);
cancel_text(Which, not_found) ->
    iolist_to_binary(["No reminder matches \"", to_text(Which), "\". Say \"reminders\" to list them."]);
cancel_text(_Which, {ambiguous, Rs}) ->
    iolist_to_binary(["More than one matches; cancel by number:\n",
                      lists:join("\n", [[integer_to_list(Id), ". ", What]
                                        || #{id := Id, what := What} <- Rs])]).

to_text(N) when is_integer(N) -> integer_to_list(N);
to_text(B) -> B.
