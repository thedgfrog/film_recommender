% ============================================================
% EXPLANATION FACILITY
%   print_trace/0   - "HOW did you get these genre hints?" (forward chaining)
%   explain_item/1  - "WHY this film?" (backward-chaining proof tree)
% Questions also carry a "why do you ask?" text (kb/questions.pl).
% ============================================================

print_trace :-
    nl, writeln('Forward-chaining trace (rules in the order they fired):'),
    (   trace_entry(_,_,_,_,_,_)
    ->  forall(trace_entry(Cycle, Id, Priority, Concl, CF, Others),
               (   pct(CF, P),
                   format('  cycle ~d: ~w (priority ~d) => ~w  [~d%]~n',
                          [Cycle, Id, Priority, Concl, P]),
                   length(Others, N),
                   (   N > 0
                   ->  format('            chosen over ~d other applicable rule(s)~n', [N])
                   ;   true
                   )))
    ;   writeln('  (no rule fired)')
    ).

explain_item(_-rec(Title, CF, Proof)) :-
    pct(CF, P),
    refinement_status(Title, Matched, Total, Relaxed),
    nl, format('Why "~w"? Overall confidence ~d%~n', [Title, P]),
    format('Optional refinements matched: ~d/~d~n', [Matched, Total]),
    (   Relaxed == none
    ->  true
    ;   format('Not met or unknown: ~w~n', [Relaxed])
    ),
    print_proof(Proof, 1).

print_proof(leaf(Goal, CF, Note), Depth) :-
    indent(Depth),
    describe_goal(Goal, Text),
    pct(CF, P),
    format('- ~w: ~w [~d%]~n', [Text, Note, P]).
print_proof(node(Goal, CF, RuleProofs), Depth) :-
    indent(Depth),
    describe_goal(Goal, Text),
    pct(CF, P),
    format('~w [~d%]~n', [Text, P]),
    Next is Depth + 1,
    Inner is Depth + 2,
    forall(member(rp(Id, RuleCF, Subs, C), RuleProofs),
           (   indent(Next),
               pct(C, PC),
               format('by rule ~w (strength ~2f) => ~d%~n', [Id, RuleCF, PC]),
               forall(member(S, Subs), print_proof(S, Inner))
           )).

describe_goal(recommend(_),            'recommend this film').
describe_goal(genre_ok(_),             'genre fits').
describe_goal(chosen(Attr,_),          Text) :- format(atom(Text), '~w', [Attr]).
describe_goal(hinted(_),               'genre suggested by your profile').
describe_goal(rating_at_least(_,Min),  Text) :- format(atom(Text), 'rating at least ~w', [Min]).

indent(Depth) :- N is Depth * 2, tab(N).
