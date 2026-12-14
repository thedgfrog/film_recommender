% ============================================================
% WORKING MEMORY + CERTAINTY FACTORS
%   wm_fact(Attribute, Value, CF, Timestamp)
% The timestamp is what "recency" in conflict resolution is based on.
% ============================================================

:- dynamic wm_fact/4, fired/1, trace_entry/6, clock/1.

clock(0).

wm_reset :-
    retractall(wm_fact(_,_,_,_)),
    retractall(fired(_)),
    retractall(trace_entry(_,_,_,_,_,_)),
    retractall(clock(_)),
    assertz(clock(0)).

tick(N) :-
    retract(clock(N0)),
    N is N0 + 1,
    assertz(clock(N)).

% Adding evidence for a fact that already exists combines certainties.
wm_assert(Attr, Val, CF) :-
    tick(T),
    (   retract(wm_fact(Attr, Val, Old, _))
    ->  combine_cf(Old, CF, New)
    ;   New = CF
    ),
    assertz(wm_fact(Attr, Val, New, T)).

% MYCIN-style combination of two positive certainty factors.
combine_cf(A, B, C) :- C is A + B * (1 - A).

cf_text(CF, Text) :- format(atom(Text), '~w', [CF]).
