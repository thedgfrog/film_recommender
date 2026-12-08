# DP-Film-Expert-System

A film recommender written as a classic **rule-based expert system** in Prolog
(University project, Declarative Programming, 2015 - restructured later).

## Run

Needs SWI-Prolog 7 or newer.

```
swipl main.pl
?- start.
```

(`consult(expert_system)` and `start(Y).` from the first version still work.)

## Python desktop UI

The Tkinter interface asks one question at a time using the questions in
`kb/questions.pl`. It builds a lightweight profile from mood, then offers a
short mood-based genre list, a "let the recommender choose" option, and a path
to browse all 19 dataset genres. After a genre is selected, other questions
can refine the results. Skip questions you do not care about or go back to
change an answer. Install SWI-Prolog, then run:

```
python -m pip install -r requirements.txt
python ui/gui.py
```

The knowledge base is loaded once when the application starts. Explicit genre
and era choices are enforced; optional refinements rank the remaining films.
The results identify refinements that did not match. Rule certainty is not a
probability.

Run the tests:

```
swipl -g run_tests -t halt tests/tests.pl
python -m unittest tests.test_gui
```

## Architecture

The domain knowledge is separate from the control mechanism, as an expert system requires.

| Component | Files | Role |
|---|---|---|
| Knowledge Base | `kb/films.pl`, `kb/schema.pl`, `kb/rules.pl`, `kb/questions.pl` | facts (7,721 films), derived attributes, IF-THEN rules, the question script |
| Inference Engine | `engine/wm.pl`, `engine/forward.pl`, `engine/backward.pl` | working memory, certainty factors, forward and backward chaining |
| User Interface | `ui/cli.pl`, `ui/gui.py`, `ui/explain.pl` | console and Tkinter desktop interfaces; explanation facility |

Adding a genre rule, a film or a question means editing a file in `kb/`; the engine is untouched.

## How it works

1. **Forward chaining (data-driven).** The mood answer goes into working memory.
   Rules fire in a recognise-act cycle and derive genre hints, e.g. `sad => drama`,
   `animation`, and `comedy`.
2. **Conflict resolution.** When several rules apply, the engine picks by
   *priority* first, then *specificity* (number of conditions), then *recency* of the matched facts.
   Each rule fires once (refractoriness).
3. **Certainty factors.** Every fact and rule has a certainty in [0,1].
   A conclusion gets `rule CF * min(condition CFs)`. Several rules supporting
   the same fact combine as `CF = a + b * (1 - a)`.
4. **Backward chaining (goal-driven).** For each film the engine tries to prove the goal
   `recommend(Film)` through `brule/4` rules. Explicit genre and era choices are hard
   filters; optional refinements rank remaining films by matched count, then certainty,
   rating and votes. Any unmatched refinements are reported.
5. **Explanation.** Type `?` at any question to see why it is asked.
   After the results, type a film number for its proof tree (WHY),
   or `t` for the forward-chaining trace (HOW).

## What changed from the first version

- Knowledge, engine and UI are split; the questions are data, not hard-coded `write/read` calls.
- The all-or-nothing `test/4..7` fallback chain became weighted rules with certainty factors.
- Answers are validated menu numbers instead of `read/1` terms that did not match the printed menus.
- Fixed gaps in the year and duration ranges (1980/1981, 2005/2006, 90/91, 170/171).
- Runtime `0` is treated as unknown, not as a short film; US co-productions are
  classified as US-origin when the country list includes the United States.
- The mood profile no longer asks for user gender. Genre suggestions are
  mood-based, with an optional all-genres path; the subgenre question is
  suppressed until the dataset contains meaningful subgenre annotations.
- Fixed `(O4 == 'no' -> foreign(Y))` without an else branch, the catch-all `recommendation(X,Y,O)` clause,
  `Channing Tatum` listed as an actress, and swapped columns in three thriller rows.
- Fixed typos in the data (`Nomcy`, `Notykalni`, `Agnoszka`, ...).
- Added unit tests (`plunit`).

## Possible next steps

- Negative certainty factors (disbelief) and the full MB/MD model.
- A Rete-style network if the rule set grows to hundreds of rules.
- Persisting a user's previous answers; loading films from CSV.
