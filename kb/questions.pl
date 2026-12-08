% ============================================================
% KNOWLEDGE BASE - QUESTIONS (data, not code)
%   question(Phase, Attribute, AskOnlyIf, Text, WhyText, Options)
% Options = Value-Label list; the value 'any' means "no preference".
% AskOnlyIf = list of Attr=Value that must already be in working memory.
% ============================================================

:- discontiguous question/6.

% ---- Phase 1: build a lightweight taste profile from mood ----------
question(profile, mood, [],
    'How are you feeling right now?',
    'Your mood gives me a small set of genre suggestions.',
    [sad-'Sad', happy-'Happy', normal-'Normal']).

% ---- Phase 2: mood-led genre choice and optional refinements ---------
question(preferences, genre_choice, [mood=Mood],
    'Here are a few genres that may fit your mood. What sounds good?',
    'Choose one suggestion, let me choose from your mood, or browse all genres.',
    Options) :-
    mood_genres(Mood, Genres),
    maplist(genre_option, Genres, Suggested),
    append(Suggested,
       [auto-'Let the recommender choose', other-'Other genres'],
       Options).

question(preferences, genre_other, [genre_choice=other],
    'Which other genre would you like?',
    'These are the other genres available in the film dataset.',
    Options) :-
    findall(Genre-Label, genre_label(Genre, Label), Options).

genre_option(Genre, Genre-Label) :- genre_label(Genre, Label).

genre_label(action, 'Action').
genre_label(adventure, 'Adventure').
genre_label(animation, 'Animation').
genre_label(comedy, 'Comedy').
genre_label(crime, 'Crime').
genre_label(documentary, 'Documentary').
genre_label(drama, 'Drama').
genre_label(family, 'Family').
genre_label(fantasy, 'Fantasy').
genre_label(history, 'History').
genre_label(horror, 'Horror').
genre_label(music, 'Music').
genre_label(mystery, 'Mystery').
genre_label(romance, 'Romance').
genre_label('science fiction', 'Science fiction').
genre_label(thriller, 'Thriller').
genre_label('tv movie', 'TV movie').
genre_label(war, 'War').
genre_label(western, 'Western').

question(preferences, era, [],
    'How old should the film be?',
    'If selected, this is a hard production-year filter.',
    [older-'Old (up to 1980)', decent-'Classic (1981-2005)', newer-'New (2006 or later)',
     any-'No preference']).
question(preferences, duration, [],
    'How much time do you have?',
    'Used as a soft refinement when runtime data is available.',
    [short-'Little (up to 90 min)', long-'Normal (91-170 min)', verylong-'A lot (171+ min)',
     any-'No preference']).
question(preferences, origin, [],
    'Which production region do you prefer?',
    'US co-productions count as involving the United States.',
    [usa-'United States included',
 foreign-'No United States production listed',
 any-'No preference']).
question(preferences, lead, [],
    'Do you prefer a male or female lead actor?',
    'This is an optional preference, not part of your mood profile.',
    [m-'A man', w-'A woman', any-'No preference']).
