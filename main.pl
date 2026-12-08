% ============================================================
% Film Expert System - entry point
%   swipl main.pl      then   ?- start.
%
% Architecture (knowledge is kept apart from the control mechanism):
%   kb/      Knowledge Base     facts (films), rules, questions
%   engine/  Inference Engine   working memory, forward + backward chaining
%   ui/      User Interface     console dialogue + explanation facility
% ============================================================

:- ensure_loaded('kb/films').
:- ensure_loaded('kb/schema').
:- ensure_loaded('kb/rules').
:- ensure_loaded('kb/questions').
:- ensure_loaded('engine/wm').
:- ensure_loaded('engine/forward').
:- ensure_loaded('engine/backward').
:- ensure_loaded('ui/explain').
:- ensure_loaded('ui/cli').

% Non-interactive API (used by the tests):
%   recommend_for([mood=happy, genre=comedy], Ranked).
recommend_for(Answers, Ranked) :-
    wm_reset,
    forall(member(A=V, Answers), wm_assert(A, V, 1.0)),
    forward_chain,
    rank_films(Ranked).

question_option(Phase, Attr, ConditionAttr, ConditionValue,
                Text, Why, Value, Label) :-
    question(Phase, Attr, Conditions, Text, Why, Options),
    (   Conditions == []
    ->  ConditionAttr = none,
        ConditionValue = none
    ;   member(ConditionAttr=ConditionValue, Conditions)
    ),
    member(Value-Label, Options).

% Compact result rows for external clients; avoid copying proof trees to Python.
recommendation_row(Answers, Index, Title, CF, Year, Director, Genre, Minutes,
                   Country, Rating) :-
    recommendation_row(Answers, Index, Title, CF, Year, Director, Genre,
                       Minutes, Country, Rating, _, _, _).

recommendation_row(Answers, Index, Title, CF, Year, Director, Genre, Minutes,
                   Country, Rating, Matched, Total, Relaxed) :-
    wm_reset,
    forall(member(A=V, Answers), wm_assert(A, V, 1.0)),
    forward_chain,
    rank_film_summaries(Ranked),
    nth1(Index, Ranked, _-summary(Title, CF, Year, Director, Genre,
                                 Minutes, Country, Rating, Matched, Total,
                                 Relaxed)),
    Index =< 5.

rank_film_summaries(Ranked) :-
    findall(k(Matched, CF, Rating, Votes)-
                summary(T, CF, Year, Director, Genre, Minutes, Country,
                        Rating, Matched, Total, Relaxed),
            ranked_candidate(T, CF, _, Matched, Total, Relaxed, Year, Director,
                             Genre, Minutes, Country, Rating, Votes),
            Pairs),
    keysort(Pairs, Ascending),
    reverse(Ascending, Sorted),
    take_first(5, Sorted, Ranked).
