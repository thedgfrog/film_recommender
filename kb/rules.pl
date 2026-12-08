% ============================================================
% KNOWLEDGE BASE - RULES
%
% 1) Forward-chaining production rules (IF conditions THEN conclusion):
%      rule(Id, Priority, [Attr=Value, ...], Attr=Value, RuleCF)
%    Conditions are matched against working memory. The conclusion's
%    certainty = RuleCF * min(certainty of the conditions).
%
% 2) Backward-chaining rules (goal-driven, used to rank films):
%      brule(Id, Head, [SubGoal, ...], RuleCF)
% ============================================================

:- discontiguous rule/5.

% ---- 1. Mood -> genre suggestions -------------------------------
mood_genres(happy,  [comedy, adventure, animation, romance]).
mood_genres(sad,    [drama, animation, comedy]).
mood_genres(normal, [horror, animation, thriller, romance]).

rule(Id, 20, [mood=M], genre_hint=Genre, 0.6) :-
    mood_genres(M, Genres),
    member(Genre, Genres),
    format(atom(Id), 'mood_~w_~w', [M, Genre]).

% ---- 2. Goal rules: how good is a film for this user? -----------
% genre_ok: explicit choice counts fully, a profile hint only partly.
brule(g_chosen, genre_ok(T), [chosen(genre, T)], 1.0).
brule(g_hint,   genre_ok(T), [hinted(T)],        0.6).

% Rules go from strict to relaxed; every rule that holds adds evidence
% (certainty factors are combined), so the best-fitting film ranks first.
brule(r_perfect,   recommend(T),
      [genre_ok(T), chosen(era,T), chosen(duration,T), chosen(origin,T),
       chosen(lead,T)], 0.95).
brule(r_no_lead,   recommend(T),
      [genre_ok(T), chosen(era,T), chosen(duration,T), chosen(origin,T)], 0.85).
brule(r_no_origin, recommend(T),
      [genre_ok(T), chosen(era,T), chosen(duration,T)], 0.75).
brule(r_no_length, recommend(T),
      [genre_ok(T), chosen(era,T)], 0.65).
brule(r_genre,     recommend(T), [genre_ok(T)], 0.35).
brule(r_acclaimed, recommend(T), [genre_ok(T), rating_at_least(T, 8.0)], 0.3).
