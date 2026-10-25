%% A single extracted fact: one sentence's worth of who/what/when/where/how/why,
%% stamped with when it was recorded and who said it.
%%
%% Slots are `undefined' when nothing filled them -- an unfilled slot is the
%% normal case, not an error. Rendering (fact_tool) drops them rather than
%% printing "undefined".

-record(fact, {
    %% DETS key. {MicrosecondTimestamp, UniqueInteger} sorts chronologically
    %% and cannot collide within a microsecond.
    id,

    created_at,    %% erlang:system_time(second) -- when we recorded it
    said_at,       %% Telegram message "date", or created_at if unavailable

    speaker,       %% user | bot
    username,      %% <<"wmealing">> | <<"inky">>
    chat_id,

    source,        %% rule | llm | merged

    who,           %% undefined | binary()
    what,          %% undefined | binary()

    %% "next tuesday" is what was said; when_at is what it meant, resolved
    %% against said_at. Only one of the two is always available, hence both.
    when_text,     %% undefined | binary()
    when_at,       %% undefined | integer() (epoch seconds)

    where,         %% undefined | binary()
    how,           %% undefined | binary()
    why,           %% undefined | binary()

    text,          %% the original sentence, verbatim
    keywords = [], %% [binary()] lowercased, stopwords removed -- recall index
    confidence = 0 %% 0..100, weighted sum of which rules fired
}).
