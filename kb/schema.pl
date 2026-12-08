% ============================================================
% KNOWLEDGE BASE - DERIVED VIEW OF THE FILMS
% Turns raw film/11 facts into the attributes the rules talk about.
%   film_value(Title, Attribute, Value)
% Attributes: genre, subgenre, era, duration, origin, lead
% ============================================================

film(T, Director, Year, Genre, Subgenre, Minutes, Country, Cast, Rating, Votes) :-
    film(T, Director, Year, Genre, Subgenre, Minutes, Country, Cast, Rating,
         Votes, _LeadGender).

film_title(T) :- film(T,_,_,_,_,_,_,_,_,_).

% Boundaries are contiguous (the old version left gaps at 90/91, 170/171, 1980/1981, 2005/2006).
era_of(Year, Era) :-
    (   Year =< 1980 -> Era = older
    ;   Year =< 2005 -> Era = decent
    ;   Era = newer
    ).

duration_of(Minutes, Duration) :-
    (   Minutes =< 0   -> Duration = unknown
    ;   Minutes =< 90  -> Duration = short
    ;   Minutes =< 170 -> Duration = long
    ;   Duration = verylong
    ).

film_value(T, genre, G) :-
    film(T,_,_,Genres,_,_,_,_,_,_),
    atomic_list_concat(GenreList, ', ', Genres),
    member(G, GenreList).
film_value(T, subgenre, S) :- film(T,_,_,_,S,_,_,_,_,_).
film_value(T, era,      E) :- film(T,_,Y,_,_,_,_,_,_,_), era_of(Y, E).
film_value(T, duration, D) :- film(T,_,_,_,_,M,_,_,_,_), duration_of(M, D).
film_value(T, origin, O) :-
    film(T,_,_,_,_,_,C,_,_,_),
    (   sub_atom(C, _, _, _, 'United States of America')
    ->  O = usa
    ;   O = foreign
    ).
film_value(T, lead,     L) :- film(T,_,_,_,_,_,_,_,_,_,L).
