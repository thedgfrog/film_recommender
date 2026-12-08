% ============================================================
% INFERENCE ENGINE - FORWARD CHAINING (data-driven)
%
% Recognise-act cycle:
%   1. MATCH     - find every rule whose conditions hold in working memory
%                  and that has not fired yet (refractoriness)  => conflict set
%   2. RESOLVE   - choose one rule: highest priority, then most specific
%                  (most conditions), then most recent facts
%   3. ACT       - fire it: add its conclusion to working memory
% Stops when the conflict set is empty.
% ============================================================

forward_chain :- forward_chain(1).

forward_chain(Cycle) :-
    conflict_set(Set),
    (   Set == []
    ->  true
    ;   resolve_conflict(Set, Winner, Others),
        fire_rule(Cycle, Winner, Others),
        Next is Cycle + 1,
        forward_chain(Next)
    ).

conflict_set(Set) :-
    findall(k(Priority, Specificity, Recency)-c(Id, Priority, Concl, RuleCF, CondCF),
            (   rule(Id, Priority, Conds, Concl, RuleCF),
                \+ fired(Id),
                match_all(Conds, 1.0, CondCF, 0, Recency),
                length(Conds, Specificity)
            ),
            Set).

match_all([], CF, CF, Rec, Rec).
match_all([Attr=Val|Rest], CF0, CF, Rec0, Rec) :-
    wm_fact(Attr, Val, C, Stamp),
    CF1 is min(CF0, C),
    Rec1 is max(Rec0, Stamp),
    match_all(Rest, CF1, CF, Rec1, Rec).

% keysort is ascending on k(Priority,Specificity,Recency): the last one wins.
resolve_conflict(Set, Winner, OtherIds) :-
    keysort(Set, Ascending),
    reverse(Ascending, [_-Winner|Rest]),
    findall(Id, member(_-c(Id,_,_,_,_), Rest), OtherIds).

fire_rule(Cycle, c(Id, Priority, Attr=Val, RuleCF, CondCF), Others) :-
    CF is RuleCF * CondCF,
    wm_assert(Attr, Val, CF),
    assertz(fired(Id)),
    assertz(trace_entry(Cycle, Id, Priority, Attr=Val, CF, Others)).
