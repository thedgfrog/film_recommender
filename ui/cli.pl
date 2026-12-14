% ============================================================
% USER INTERFACE (console)
% Answers are menu numbers (or the option name). Extra commands:
%   ?  - explain why the question is asked        q - quit
% ============================================================

start :-
    catch(run_session, user_quit, (nl, writeln('Goodbye!'))).

% kept so the original "start(Y)." command still works
start(_) :- start.

run_session :-
    banner,
    wm_reset,
    ask_name(Name),
    format('~nHello, ~w!~n', [Name]),
    ask_phase(profile),
    forward_chain,
    show_inferences,
    ask_phase(preferences),
    rank_films(Ranked),
    take_first(5, Ranked, Top),
    show_results(Top),
    post_menu(Top).

banner :-
    nl,
    writeln('Expert System - Film Recommender OMNIBUS 2000'),
    writeln('Answer the questions and I will find the best film for you.'),
    writeln('(type ? to see why I ask a question, q to quit)').

ask_name(Name) :-
    nl, write('What is your name? '), flush_output,
    read_line_to_string(user_input, Line),
    (   Line == end_of_file -> throw(user_quit)
    ;   normalize_space(string(Clean), Line),
        (   Clean == "" -> Name = friend ; Name = Clean )
    ).

% ---- question flow, driven by the data in kb/questions.pl ----
ask_phase(Phase) :-
    forall(question(Phase, Attr, Conds, Text, Why, Options),
           (   conds_hold(Conds)
           ->  ask(Attr, Text, Why, Options)
           ;   true
           )).

conds_hold(Conds) :-
    forall(member(A=V, Conds), wm_fact(A, V, _, _)).

ask(Attr, Text, Why, Options) :-
    nl, format('~w~n', [Text]),
    print_options(Options, 1),
    ask_loop(Attr, Why, Options).

ask_loop(Attr, Why, Options) :-
    write('> '), flush_output,
    read_choice(Options, Choice),
    (   Choice == quit
    ->  throw(user_quit)
    ;   Choice == why
    ->  format('  Why I ask: ~w~n', [Why]),
        print_option_effects(Attr, Options),
        ask_loop(Attr, Why, Options)
    ;   Choice == invalid
    ->  writeln('  Please type a number from the list (? = why, q = quit).'),
        ask_loop(Attr, Why, Options)
    ;   Choice == any
    ->  true
    ;   store_answer(Attr, Choice)
    ).

print_option_effects(Attr, Options) :-
    writeln('  What each option does:'),
    forall(member(Value-Label, Options),
           (   question_option_effect(Attr, Value, Effect),
               format('    - ~w: ~w~n', [Label, Effect])
           )).

store_answer(genre_choice, Choice) :-
    wm_assert(genre_choice, Choice, 1.0),
    (   memberchk(Choice, [auto, other])
    ->  true
    ;   wm_assert(genre, Choice, 1.0)
    ).
store_answer(genre_other, Choice) :-
    wm_assert(genre_other, Choice, 1.0),
    wm_assert(genre, Choice, 1.0).
store_answer(Attr, Choice) :-
    wm_assert(Attr, Choice, 1.0).

print_options([], _).
print_options([_-Label|Rest], N) :-
    format('  ~d. ~w~n', [N, Label]),
    N1 is N + 1,
    print_options(Rest, N1).

read_choice(Options, Choice) :-
    read_line_to_string(user_input, Raw),
    (   Raw == end_of_file
    ->  throw(user_quit)
    ;   normalize_space(string(Clean), Raw),
        string_lower(Clean, Lower),
        parse_choice(Lower, Options, Choice)
    ).

parse_choice(S, Options, V) :-
    parse_index(S, N),
    nth1(N, Options, V-_), !.
parse_choice(S, Options, V) :-
    member(V-_, Options), atom_string(V, S), !.
parse_choice(S, _, why)  :- member(S, ["?", "why"]), !.
parse_choice(S, _, quit) :- member(S, ["q", "quit", "exit"]), !.
parse_choice(_, _, invalid).

parse_index(S, N) :-
    catch(number_string(N, S), _, fail),
    integer(N),
    N >= 1.

% ---- output ----
show_inferences :-
    findall(CF-G, wm_fact(genre_hint, G, CF, _), Hints),
    (   Hints == []
    ->  true
    ;   sort(0, @>=, Hints, Sorted),
        nl, writeln('From your profile I would lean towards these genres:'),
        forall(member(CF-G, Sorted),
               (   cf_text(CF, CFText),
                   format('  - ~w (rule CF ~w)~n', [G, CFText])
               ))
    ).

show_results(Top) :-
    nl, writeln('=== Recommended films ==='),
    (   Top == []
    ->  writeln('No film found.')
    ;   show_each(Top, 1)
    ).

show_each([], _).
show_each([_-rec(T, CF, _)|Rest], N) :-
    film(T, Dir, Year, Genre, _, Dur, Country, Lead, Rating, _),
    refinement_status(T, Matched, Total, Relaxed),
    runtime_label(Dur, Runtime),
    cf_text(CF, CFText),
    format('~d. ~w (~w, ~w) - ~w, ~w, ~w, starring ~w~n    rating ~w/10, rule CF ~w (not a probability); refinements matched ~d/~d~n',
           [N, T, Year, Dir, Genre, Runtime, Country, Lead, Rating, CFText,
            Matched, Total]),
    (   Relaxed == none
    ->  true
    ;   format('    Not met or unknown: ~w~n', [Relaxed])
    ),
    N1 is N + 1,
    show_each(Rest, N1).

runtime_label(0, 'runtime unknown') :- !.
runtime_label(Minutes, Label) :-
    format(atom(Label), '~d min', [Minutes]).

post_menu(Top) :-
    nl, writeln('Type a film number to see WHY it was recommended, t = rule trace, Enter = finish.'),
    post_menu_loop(Top).

post_menu_loop(Top) :-
    write('> '), flush_output,
    read_line_to_string(user_input, Raw),
    (   Raw == end_of_file
    ->  true
    ;   normalize_space(string(Cmd), Raw),
        (   Cmd == ""
        ->  true
        ;   Cmd == "t"
        ->  print_trace, post_menu_loop(Top)
        ;   parse_index(Cmd, N), nth1(N, Top, Item)
        ->  explain_item(Item), post_menu_loop(Top)
        ;   writeln('  Unknown command.'), post_menu_loop(Top)
        )
    ).
