# Film Recommendation Expert System

## Project Report

**Student:** [Name]
**Course:** [Course name]
**Instructor:** [Professor's name]
**Date:** [Submission date]

## Abstract

This project implements a rule-based film recommendation expert system using
SWI-Prolog and a Python/Tkinter desktop interface. It represents film knowledge as
structured facts and recommendation knowledge as explicit rules. Forward chaining
derives genre suggestions from a user's mood. Backward chaining evaluates film
recommendation goals, applies hard constraints, and ranks candidates using
certainty factors, preference matches, film ratings, and vote counts.

The application includes both desktop and console interfaces. It explains the
purpose and effect of question choices, reports which optional preferences match a
recommendation, and can display a proof tree for a recommendation. The current
knowledge base contains 7,721 film records and represents 19 genre categories.
Validation completed for this report: all 27 Prolog tests and all 8 Python GUI
tests passed.

## 1. Problem and Objectives

Film catalogs contain many possible choices, while users often express preferences
in broad terms such as mood, genre, desired era, or available viewing time. The
project addresses this by asking a small number of questions and applying
transparent rules to identify and rank suitable films.

The project objectives are:

1. Represent film facts and recommendation knowledge declaratively.
2. Use rule-based inference to derive mood-related genre suggestions.
3. Apply explicit genre and era choices as eligibility constraints.
4. Rank eligible films using optional preferences and film metadata.
5. Explain both the question choices and the reasoning behind recommendations.
6. Provide a usable desktop interface as well as a Prolog console interface.

## 2. Scope

The system is a knowledge-based recommender, not a machine-learning model. It
does not learn from a user's viewing history or claim to estimate the probability
that a person will enjoy a film. Its certainty factor (CF) is a rule-based score.

The current user inputs are:

- Mood: sad, happy, or normal.
- Genre: a mood-compatible genre, a genre from the full dataset, or automatic
  selection from mood suggestions.
- Era: older, classic, newer, or no preference.
- Duration: short, long, very long, or no preference.
- Production region: United States included, no United States production listed,
  or no preference.
- Lead-gender preference: male, female, or no preference.

The data model does not currently include original language as a film attribute.
Production region must not be interpreted as spoken language. Subgenre is present
in the schema but is not offered as a question because the project documents
insufficiently complete subgenre annotations.

## 3. Architecture

The project separates domain knowledge, inference, and presentation.

| Layer | Files | Responsibility |
|---|---|---|
| Knowledge base | `kb/films.pl`, `kb/schema.pl`, `kb/rules.pl`, `kb/questions.pl` | Film records, derived attributes, inference rules, and question data |
| Inference engine | `engine/wm.pl`, `engine/forward.pl`, `engine/backward.pl` | Working memory, chaining, certainty-factor calculations, and ranking |
| Interfaces | `ui/gui.py`, `ui/cli.pl`, `ui/explain.pl` | Tkinter desktop UI, console UI, and explanations |
| Entry points | `main.pl`, `expert_system.pl` | Load project components and expose Prolog APIs |
| Tests | `tests/tests.pl`, `tests/test_gui.py` | Knowledge-base, inference, ranking, and GUI-logic tests |

The desktop application calls Prolog through PySwip. It obtains question text and
options from the Prolog question predicates and asks Prolog for compact
recommendation rows rather than copying proof trees into Python.

## 4. Knowledge Representation

### 4.1 Film facts

Film data is stored in `kb/films.pl` as `film/11` facts. The fields represent:

```text
film(Title, Director, Year, Genres, Subgenre, Runtime, Countries,
     Cast, Rating, Votes, LeadGender)
```

Genres and country names can contain multiple values in a single field. The
derived-view predicates in `kb/schema.pl` expose useful values through
`film_value(Title, Attribute, Value)`. For example:

- A multi-genre film can match each genre listed in its genre field.
- Production origin is `usa` if the country field includes
  `United States of America`; otherwise it is `foreign`.
- Release year maps to `older` (through 1980), `decent` (1981–2005), or `newer`
  (2006 onward).
- Runtime of zero or less is `unknown`; positive runtimes map to short (up to
  90 minutes), long (91–170 minutes), or very long (over 170 minutes).
- Lead-gender values are stored as `m` or `w`.

The knowledge-base tests validate film record shape, unique titles, genre
coverage, selected derived attributes, and the year/runtime boundaries.

### 4.2 Questions and preferences

`kb/questions.pl` stores question wording, options, conditional visibility, and
option explanations. The UI can therefore present questions without embedding
question text or answer menus in the inference engine.

The option explanations distinguish between:

- **Hard filters:** explicit genre and era choices determine eligibility.
- **Soft refinements:** duration, origin, and lead-gender preferences contribute
  to ranking and can be unmatched without eliminating the film.
- **No preference:** does not add a constraint.
- **Automatic genre choice:** uses genres suggested by the mood.

## 5. Inference and Recommendation

### 5.1 Forward chaining

The system stores answers and derived facts in working memory. After receiving a
mood, forward-chaining rules in `kb/rules.pl` derive genre hints. For example,
the happy mood suggests comedy, adventure, animation, and romance.

The engine in `engine/forward.pl` uses a recognize–act cycle:

1. Find rules whose conditions match working memory.
2. Resolve conflicts by priority, specificity, and recency of matched facts.
3. Fire the selected rule and add its conclusion to working memory.
4. Mark the rule as fired so it cannot fire again in the same run.
5. Repeat until no applicable unfired rules remain.

Each mood-derived genre hint has a rule CF of 0.6.

### 5.2 Certainty factors

For a rule whose conditions have certainty factors, the conclusion certainty is
calculated as:

```text
Rule CF × minimum(condition CFs)
```

When multiple positive rules support the same conclusion, the system combines
their CFs using:

```text
A + B × (1 − A)
```

These are certainty factors used by the rule system. They are **not probabilities**
and have not been calibrated against user feedback. The interfaces display the
raw CF in the range 0.0–1.0 rather than converting it to a rounded percentage.
Film ratings are shown at the precision stored in the dataset.

### 5.3 Backward chaining and ranking

For each candidate film, backward chaining attempts to prove a
`recommend(Film)` goal using rules in `kb/rules.pl`. Primitive goals check
explicit preferences, mood-derived genre hints, and whether a rating meets the
acclaimed threshold.

The selection and ranking process is:

1. Enforce explicit genre and era as hard filters. If genre is set to automatic,
   candidates must match a mood-derived genre hint.
2. Prove the recommendation goal and combine the CFs of applicable rules.
3. Count matching optional refinements (duration, origin, and lead gender).
   Unknown runtime is reported as unmatched when a duration preference was
   selected.
4. Sort candidates by optional-refinement matches, rule CF, film rating, and
   vote count, in that order.
5. Return at most five results in the user interfaces.

An acclaimed rule adds evidence for a film rated at least 8.0, but rating is not
a universal minimum eligibility requirement.

## 6. User Interfaces and Explanations

### 6.1 Desktop interface

`ui/gui.py` presents a question wizard and a recommendation table. Users can
answer, skip, or revisit questions. Recommendations can be refreshed after
changing refinements. Selecting a result displays its metadata and matched or
unmatched refinement summary.

The **Why this question?** action now presents the general reason for asking,
explains the effect of every option, and marks the currently selected option.
This helps distinguish navigation choices, hard filters, soft refinements, and
no-preference answers.

### 6.2 Console interface

The console application is launched with SWI-Prolog and `start.`. During a
question, entering `?` prints the question reason and the effects of all options.
After recommendations are displayed:

- Entering a film number displays its proof tree (WHY).
- Entering `t` displays the forward-chaining trace (HOW).

Both interfaces identify the displayed value as a rule CF, not a probability.

## 7. Testing and Validation

The following documented suites were run after the explanation and precision
changes:

| Test suite | Command | Result |
|---|---|---|
| Prolog | `swipl -g run_tests -t halt tests/tests.pl` | 27 tests passed |
| Python GUI logic | `python -m unittest tests.test_gui` | 8 tests passed |

The Prolog suite covers:

- Film record integrity and title uniqueness.
- Lead-gender values, genre coverage, co-production origin, and derived
  boundaries.
- Missing/zero runtime handling.
- Availability of an explanation for every question option.
- Certainty-factor combination and unrounded CF text output.
- Forward-rule behavior and refractoriness.
- Hard filters, mood-based recommendations, ranking, optional-refinement
  reporting, and proof-tree availability.

The Python suite covers:

- Loading and grouping question choices.
- Conditional question visibility and mood/genre answer flow.
- Selection-specific explanations and selected-option marking.
- Genre answer handling, multiword Prolog atoms, and recommendation
  prerequisites.

An additional live bridge check loaded the real Prolog questions through PySwip
and queried a recommendation row. It verified that all 53 loaded answer options
had explanations and that the GUI receives a raw CF value.

## 8. Limitations

1. **No language preference:** the data and question flow use production
   countries, not spoken or original language.
2. **No learning from feedback:** the system does not update its rules or user
   profile from ratings, likes, or viewing history.
3. **Rule CF is hand-defined:** CF values express rule strength, not empirically
   measured probabilities.
4. **Limited personalization:** mood and selected metadata provide a useful
   starting point, but do not capture themes, pacing, accessibility, or detailed
   content preferences.
5. **Metadata quality:** the results depend on the accuracy and consistency of
   the local film facts. The project would benefit from documenting the dataset's
   source and import process.
6. **Single lead-gender category:** the current representation only supports
   `m` and `w`; it does not represent non-binary or ensemble-led films adequately.
7. **No separate subgenre interaction:** subgenre data is too incomplete for a
   reliable general question flow.

## 9. Recommended Future Work

The following changes would improve the system while preserving its expert-system
character:

1. Add an original-language field using normalized language codes and a separate
   language preference question.
2. Document dataset provenance and add validation for missing, inconsistent, and
   multi-valued metadata.
3. Add user feedback and saved profiles, while keeping the rules and explanations
   inspectable.
4. Consider a hybrid architecture in which rules enforce eligibility and provide
   explanations, while a content-similarity method reorders eligible films.
5. Expand test coverage for end-to-end UI flows and dataset import/refresh
   procedures.

## 10. Running the Project

Install the requirements and ensure SWI-Prolog is available:

```powershell
python -m pip install -r requirements.txt
```

Run the desktop interface:

```powershell
python ui/gui.py
```

Run the console interface:

```powershell
swipl main.pl
```

Then enter `start.` at the Prolog prompt.

Run the test suites:

```powershell
swipl -g run_tests -t halt tests/tests.pl
python -m unittest tests.test_gui
```

## Conclusion

The project demonstrates the core structure of a rule-based expert system:
separate domain knowledge, explicit inference rules, working memory, forward
and backward chaining, certainty factors, and user-facing explanations. Its
separation of knowledge and control logic makes it suitable for extending the
film domain without rewriting the inference engine. The most important next
steps are to improve the metadata model (especially language), document data
provenance, and add feedback-based personalization without obscuring the
system's rule-based explanations.
