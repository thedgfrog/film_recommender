% ============================================================
% INFERENCE ENGINE - BACKWARD CHAINING (goal-driven)
%
% prove(+Goal, -CF, -Proof)
%   A goal is proved by finding every brule/4 whose head unifies with it,
%   proving the rule's sub-goals recursively, and combining the results.
%   Primitive goals are checked directly against working memory / the KB.
%   The Proof term is kept so the system can explain itself (see ui/explain.pl).
% ============================================================

prim_goal(chosen(_,_)).
prim_goal(hinted(_)).
prim_goal(rating_at_least(_,_)).

% Attribute not asked / answered "no preference" => does not constrain.
prim(chosen(genre,_), _, _) :-
    \+ wm_fact(genre, _, _, _), !, fail.
prim(chosen(Attr, T), CF, leaf(chosen(Attr,T), CF, Note)) :-
    (   \+ wm_fact(Attr, _, _, _)
    ->  CF = 1.0, Note = 'no preference'
    ;   film_value(T, Attr, V),
        wm_fact(Attr, V, CF, _),
        Note = matched
    ).
prim(hinted(T), CF, leaf(hinted(T), CF, matched)) :-
    film_value(T, genre, G),
    wm_fact(genre_hint, G, CF, _).
prim(rating_at_least(T, Min), 1.0, leaf(rating_at_least(T,Min), 1.0, matched)) :-
    film(T,_,_,_,_,_,_,_,R,_),
    R >= Min.

prove(Goal, CF, Proof) :-
    prim_goal(Goal), !,
    prim(Goal, CF, Proof).
prove(Goal, CF, node(Goal, CF, RuleProofs)) :-
    findall(rp(Id, RuleCF, Subs, C),
            (   brule(Id, Goal, Body, RuleCF),
                once(prove_body(Body, 1.0, MinCF, Subs)),
                C is RuleCF * MinCF
            ),
            RuleProofs),
    RuleProofs \== [],
    combine_all(RuleProofs, CF).

prove_body([], CF, CF, []).
prove_body([G|Gs], CF0, CF, [P|Ps]) :-
    prove(G, C, P),
    CF1 is min(CF0, C),
    prove_body(Gs, CF1, CF, Ps).

combine_all(RuleProofs, CF) :- foldl(add_evidence, RuleProofs, 0.0, CF).
add_evidence(rp(_,_,_,C), A0, A) :- combine_cf(A0, C, A).

% Genre and era are hard constraints; answered refinements rank candidates.
rank_films(Ranked) :-
    findall(k(Matched, CF, Rating, Votes)-rec(T, CF, Proof),
            ranked_candidate(T, CF, Proof, Matched, _, _, _, _, _, _, _,
                             Rating, Votes),
            Pairs),
    keysort(Pairs, Ascending),
    reverse(Ascending, Ranked).

ranked_candidate(T, CF, Proof, Matched, Total, Relaxed, Year, Director,
                 Genre, Minutes, Country, Rating, Votes) :-
    film(T, Director, Year, Genre, _, Minutes, Country, _, Rating, Votes),
    hard_filters_match(T),
    prove(recommend(T), CF, Proof),
    refinement_status(T, Matched, Total, Relaxed).

hard_filters_match(T) :-
    hard_filter_match(genre, T),
    hard_filter_match(era, T).

hard_filter_match(Attr, T) :-
    (   Attr == genre,
        \+ wm_fact(genre, _, _, _),
        wm_fact(genre_hint, _, _, _)
    ->  film_value(T, genre, Genre),
        wm_fact(genre_hint, Genre, _, _)
    ;   wm_fact(Attr, Value, _, _)
    ->  film_value(T, Attr, Value)
    ;   true
    ).

refinement_status(T, Matched, Total, Relaxed) :-
    findall(Attr=Value,
            (   member(Attr, [duration, origin, lead]),
                wm_fact(Attr, Value, _, _)
            ),
            Preferences),
    length(Preferences, Total),
    count_matching_refinements(Preferences, T, 0, Matched, [], Unmatched),
    (   Unmatched == []
    ->  Relaxed = none
    ;   atomic_list_concat(Unmatched, ', ', Relaxed)
    ).

count_matching_refinements([], _, Matched, Matched, Unmatched, Unmatched).
count_matching_refinements([Attr=Value|Rest], T, Matched0, Matched,
                           Unmatched0, Unmatched) :-
    (   Attr == duration,
        once(film_value(T, duration, unknown))
    ->  Matched1 = Matched0,
        format(atom(Label), 'duration=unknown (requested ~w)', [Value]),
        append(Unmatched0, [Label], Unmatched1)
    ;   once(film_value(T, Attr, Value))
    ->  Matched1 is Matched0 + 1,
        Unmatched1 = Unmatched0
    ;   Matched1 = Matched0,
        format(atom(Label), '~w=~w', [Attr, Value]),
        append(Unmatched0, [Label], Unmatched1)
    ),
    count_matching_refinements(Rest, T, Matched1, Matched,
                               Unmatched1, Unmatched).

take_first(0, _, []) :- !.
take_first(_, [], []) :- !.
take_first(N, [H|T], [H|R]) :- N1 is N - 1, take_first(N1, T, R).
