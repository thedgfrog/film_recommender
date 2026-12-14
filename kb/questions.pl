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

question_option_effect(_, any, 'Adds no constraint to the recommendation.').
question_option_effect(mood, Mood, Explanation) :-
    mood_genres(Mood, Genres),
    atomic_list_concat(Genres, ', ', GenreText),
    format(atom(Explanation),
           'Sets the mood profile to ~w. The system suggests these genres: ~w; each hint receives rule CF 0.6. These are suggestions, not an explicit genre choice.',
           [Mood, GenreText]).
question_option_effect(genre_choice, auto,
    'Lets the system choose among genres suggested by the mood. The resulting mood-compatible genres constrain the candidates.').
question_option_effect(genre_choice, other,
    'Opens the complete dataset genre list. This is a navigation choice; choose a genre on the next question to filter recommendations.').
question_option_effect(genre_choice, Genre,
    'Sets an explicit genre. Only films tagged with this genre are eligible.') :-
    genre_label(Genre, _).
question_option_effect(genre_other, Genre,
    'Sets an explicit genre from the full dataset list. Only films tagged with this genre are eligible.') :-
    genre_label(Genre, _).
question_option_effect(era, older,
    'Keeps films released through 1980. This is a hard filter.').
question_option_effect(era, decent,
    'Keeps films released from 1981 through 2005. This is a hard filter.').
question_option_effect(era, newer,
    'Keeps films released from 2006 onward. This is a hard filter.').
question_option_effect(duration, short,
    'Prefers films with a known runtime of 90 minutes or less. This is a soft ranking refinement.').
question_option_effect(duration, long,
    'Prefers films with a known runtime of 91 through 170 minutes. This is a soft ranking refinement.').
question_option_effect(duration, verylong,
    'Prefers films with a known runtime over 170 minutes. This is a soft ranking refinement.').
question_option_effect(origin, usa,
    'Prefers productions whose listed countries include the United States. This is a soft ranking refinement.').
question_option_effect(origin, foreign,
    'Prefers productions whose listed countries do not include the United States. This is a soft ranking refinement.').
question_option_effect(lead, m,
    'Prefers films whose stored lead-gender value is male. This is a soft ranking refinement.').
question_option_effect(lead, w,
    'Prefers films whose stored lead-gender value is female. This is a soft ranking refinement.').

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
