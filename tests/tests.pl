% Run:  swipl -g run_tests -t halt tests/tests.pl
:- use_module(library(plunit)).
:- ensure_loaded('../main').

approx(A, B) :- abs(A - B) < 1.0e-9.

ranked_before(M1, CF1, R1, V1, M2, CF2, R2, V2) :-
    (   M1 > M2
    ->  true
    ;   M1 =:= M2, CF1 > CF2
    ->  true
    ;   M1 =:= M2, CF1 =:= CF2, R1 > R2
    ->  true
    ;   M1 =:= M2, CF1 =:= CF2, R1 =:= R2, V1 >= V2
    ).

setup_profile(Answers) :-
    wm_reset,
    forall(member(A=V, Answers), wm_assert(A, V, 1.0)),
    forward_chain.

:- begin_tests(knowledge_base).

test(rows_are_well_formed) :-
    \+ (   film(_,_,Y,_,_,D,C,_,R,V),
           \+ ( integer(Y), integer(D), atom(C), number(R), integer(V) ) ).

test(lead_gender_values_are_valid) :-
    \+ (   film(_,_,_,_,_,_,_,_,_,_,Gender),
           \+ memberchk(Gender, [m,w])
       ).

test(titles_are_unique) :-
    findall(T, film_title(T), Ts),
    sort(Ts, Sorted),
    length(Ts, N), length(Sorted, N).

test(era_boundaries_have_no_gaps) :-
    era_of(1980, older), era_of(1981, decent),
    era_of(2005, decent), era_of(2006, newer).

test(duration_boundaries_have_no_gaps) :-
    duration_of(0, unknown),
    duration_of(90, short), duration_of(91, long),
    duration_of(170, long), duration_of(171, verylong).

test(lead_gender) :-
    film_value('Life or Something Like It', lead, w),
    film_value('En un rincón de España', lead, m).

test(us_coproduction_counts_as_usa) :-
    film_value('Life or Something Like It', origin, usa),
    \+ film_value('Life or Something Like It', origin, foreign).

test(zero_runtime_is_unknown) :-
    once((film(T,_,_,_,_,0,_,_,_,_),
          film_value(T, duration, unknown),
          \+ film_value(T, duration, short))).

test(multi_genre_horror_matches_old_era) :-
    film_value('And Then There Were None', genre, horror),
    film_value('And Then There Were None', era, older).

test(mood_genre_shortlist_and_auto_choice) :-
    findall(Value,
            question_option(preferences, genre_choice, mood, happy,
                            _, _, Value, _),
            Values),
    member(comedy, Values),
    member(auto, Values),
    member(other, Values),
    \+ member(crime, Values),
    !.

test(other_genres_include_all_dataset_genres) :-
    setof(Genre, Title^(film_title(Title), film_value(Title, genre, Genre)),
          DatasetGenres),
    findall(Genre,
            question_option(preferences, genre_other, genre_choice, other,
                            _, _, Genre, _),
            QuestionGenres0),
    sort(QuestionGenres0, QuestionGenres),
    DatasetGenres == QuestionGenres,
    length(QuestionGenres, 19).

test(subgenre_question_is_disabled) :-
    \+ question_option(preferences, subgenre, _, _, _, _, _, _).

test(gender_is_not_a_profile_question) :-
    \+ question_option(profile, gender, _, _, _, _, _, _).

test(every_question_option_has_an_effect_explanation) :-
    \+ (   question(_, Attr, _, _, _, Options),
           member(Value-_, Options),
           \+ question_option_effect(Attr, Value, _)
       ).

:- end_tests(knowledge_base).

:- begin_tests(forward_chaining).

test(certainty_combination) :-
    combine_cf(0.5, 0.5, C), approx(C, 0.75).

test(certainty_display_preserves_decimal_precision) :-
    cf_text(0.5688, Text),
    Text == '0.5688'.

test(profile_hints) :-
    setup_profile([mood=happy]),
    wm_fact(genre_hint, comedy, C, _),    approx(C, 0.6),
    wm_fact(genre_hint, animation, A, _), approx(A, 0.6).

test(highest_priority_fires_first) :-
    setup_profile([mood=happy]),
    trace_entry(1, Id, 20, _, _, _),
    sub_atom(Id, 0, _, _, mood_happy).

test(mood_hints_are_independent) :-
    setup_profile([mood=sad]),
    wm_fact(genre_hint, drama, C, _),
    approx(C, 0.6),
    wm_fact(genre_hint, animation, A, _),
    approx(A, 0.6).

test(every_rule_fires_at_most_once) :-
    setup_profile([mood=happy]),
    findall(Id, trace_entry(_,Id,_,_,_,_), Ids),
    sort(Ids, Unique),
    length(Ids, N), length(Unique, N).

:- end_tests(forward_chaining).

:- begin_tests(backward_chaining).

test(horror_recommendations_match_filters_and_rank_by_certainty) :-
    recommend_for([mood=normal, genre=horror],
                  Ranked),
    take_first(3, Ranked,
               [k(M1,CF1,_,_)-rec(T1,_,_), k(M2,CF2,_,_)-rec(T2,_,_),
                k(M3,CF3,_,_)-rec(T3,_,_)]),
    forall(member(T, [T1,T2,T3]),
           film_value(T, genre, horror)),
    film(T1,_,_,_,_,_,_,_,R1,V1),
    film(T2,_,_,_,_,_,_,_,R2,V2),
    film(T3,_,_,_,_,_,_,_,R3,V3),
    ranked_before(M1,CF1,R1,V1,M2,CF2,R2,V2),
    ranked_before(M2,CF2,R2,V2,M3,CF3,R3,V3).

test(genre_and_era_are_hard_filters) :-
    recommend_for([genre=horror, era=older], Ranked),
    Ranked \== [],
    take_first(5, Ranked, Top),
    forall(member(_-rec(T,_,_), Top),
           (film_value(T, genre, horror), film_value(T, era, older))).

test(mood_only_recommendations_stay_with_suggested_genres) :-
    recommend_for([mood=happy], Ranked),
    Ranked \== [],
    forall(member(_-rec(T,_,_), Ranked),
           (film_value(T, genre, Genre),
            memberchk(Genre, [comedy, adventure, animation, romance]))).

test(unmatched_refinements_are_reported) :-
    recommend_for([genre=horror, era=older, duration=verylong,
                   origin=foreign, lead=w],
                  [k(_,_,_,_)-rec(T,_,_)|_]),
    refinement_status(T, _, 3, Relaxed),
    Relaxed \== none.

test(usa_preference_is_respected) :-
    recommend_for([genre=comedy, origin=usa], Ranked),
    take_first(3, Ranked, Top),
    forall(member(_-rec(T,_,_), Top),
           film_value(T, origin, usa)).

test(certainties_stay_in_range) :-
    recommend_for([mood=sad, genre=drama], Ranked),
    Ranked \== [],
    forall(member(_-rec(_,CF,_), Ranked), ( CF >= 0.0, CF =< 1.0 )).

test(proof_tree_is_available) :-
    recommend_for([genre=thriller], [_-rec(_,_,node(recommend(_),_,RPs))|_]),
    RPs \== [].

:- end_tests(backward_chaining).
