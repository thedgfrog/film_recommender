# Film Recommender

A rule-based film recommendation system built with SWI-Prolog and Python/Tkinter.
The project uses declarative knowledge, forward and backward chaining, and certainty
factors to recommend from a dataset of 7,721 films.

Repository: https://github.com/thedgfrog/film_recommender

## Features

- Mood-based genre suggestions
- All 19 genre categories available in the dataset
- Optional era, duration, production region, and lead-gender refinements
- Forward-chaining inference and backward-chaining film ranking
- Certainty factors for weighted recommendations
- Console interface with explanation and proof tracing
- Tkinter desktop interface
- Automatic handling of missing or unknown runtime values
- US co-productions classified as US-origin

## Requirements

- Windows, macOS, or Linux
- [SWI-Prolog](https://www.swi-prolog.org/download/stable) 7 or newer
- Python 3.10 or newer
- `pyswip>=0.3.3,<0.4`

Verify the tools are available:

```powershell
swipl --version
python --version
```

## Installation

From a PowerShell terminal:

```powershell
git clone https://github.com/thedgfrog/film_recommender.git
cd film_recommender
python -m pip install -r requirements.txt
```

The Tkinter package is normally included with Python. On Linux, it may need to be
installed separately through your system package manager.

## Run the desktop application

```powershell
python ui/gui.py
```

The application:

1. Asks for the user's mood.
2. Presents mood-compatible genres or an option to browse every genre.
3. Applies an explicit genre and era as hard filters.
4. Uses optional era, duration, origin, and lead-gender answers to rank results.
5. Reports which optional refinements did not match.

## Run the console application

```powershell
swipl main.pl
```

At the Prolog prompt:

```prolog
?- start.
```

The original entry point remains compatible:

```prolog
?- consult(expert_system).
?- start(Y).
```

During console questions, enter `?` to explain why a question is asked. After a
recommendation list is shown, enter a film number to inspect its proof tree. Enter
`t` to view the forward-chaining trace.

The question explanation lists what each answer does. Recommendations display the
raw rule certainty factor (CF) in the range 0.0-1.0, without converting it to a
rounded percentage; CF is not a probability. Film ratings are shown at the precision
stored in the dataset.

## Prolog API

To obtain a ranked list without starting the console dialogue:

```prolog
?- recommend_for([mood=happy, genre=comedy], Ranked).
```

Answers use `Attribute=Value` pairs. The Python UI and tests use the following
common values:

| Attribute | Example values |
|---|---|
| `mood` | `sad`, `happy`, `normal` |
| `genre` | `comedy`, `action`, `science fiction`, `horror` |
| `era` | `older`, `decent`, `newer`, `any` |
| `duration` | `short`, `long`, `verylong`, `any` |
| `origin` | `usa`, `foreign`, `any` |
| `lead` | `m`, `w`, `any` |

## Tests

Run the Prolog unit tests:

```powershell
swipl -g run_tests -t halt tests/tests.pl
```

Run the Python GUI unit tests:

```powershell
python -m unittest tests.test_gui
```

The test suites cover knowledge-base integrity, question generation, certainty
calculation, era and duration boundaries, US co-production handling, ranking,
missing runtime data, and explanation/proof behavior.

## Project structure

| Component | Files | Responsibility |
|---|---|---|
| Knowledge base | `kb/films.pl`, `kb/schema.pl`, `kb/rules.pl`, `kb/questions.pl` | Film facts, derived attributes, rules, and question data |
| Inference engine | `engine/wm.pl`, `engine/forward.pl`, `engine/backward.pl` | Working memory, certainty factors, and inference chaining |
| User interface | `ui/cli.pl`, `ui/gui.py`, `ui/explain.pl` | Console UI, Tkinter UI, and explanation facility |
| Entry point | `main.pl`, `expert_system.pl` | Application loading and backward-compatible API |
| Tests | `tests/tests.pl`, `tests/test_gui.py` | Prolog and Python unit tests |

The knowledge base is separate from the inference and presentation code. Adding a
film, rule, or question generally means changing a file in `kb/`, not the engine.

## How inference works

### Forward chaining

The mood answer is asserted into working memory. Rules derive genre hints in a
recognize-act cycle. A rule fires once per working-memory state, and conflict
resolution uses priority, condition specificity, and matched-fact recency.

### Certainty factors

Each fact and rule has a certainty between `0.0` and `1.0`. A rule conclusion uses:

```text
rule certainty * minimum(condition certainty)
```

Multiple rules supporting the same fact combine with:

```text
CF = A + B * (1 - A)
```

Certainty factors represent rule confidence; they are not probabilities.

### Backward chaining

The engine proves recommendation goals for candidate films. Explicit genre and era
choices are hard filters. Optional refinements are ranked by the number of matches,
certainty, rating, and vote count. Matching refinements are reported separately from
unmatched refinements.

## Data notes

- The dataset contains 7,721 film records.
- Runtime `0` is treated as unknown rather than a short film.
- Era boundaries are `1980/1981` and `2005/2006`.
- Runtime boundaries are `90/91` and `170/171`.
- The UI does not require gender and does not include gender in the mood profile.
- Subgenre data is not used as a separate question because the dataset has insufficient
  subgenre annotations.
