from concurrent.futures import Future, ThreadPoolExecutor
from pathlib import Path
import tkinter as tk
from tkinter import messagebox, ttk

from pyswip import Prolog


ROOT_DIR = Path(__file__).resolve().parents[1]
MAIN_FILE = ROOT_DIR / "main.pl"


def display_text(value):
    if isinstance(value, bytes):
        return value.decode("utf-8")
    return str(value)


def load_questions(prolog):
    questions = []
    indexes = {}
    query = (
        "question_option(Phase, Attr, ConditionAttr, ConditionValue, "
        "Text, Why, Value, Label), "
        "question_option_effect(Attr, Value, Effect)"
    )
    for row in prolog.query(query):
        key = (
            row["Phase"],
            row["Attr"],
            row["ConditionAttr"],
            row["ConditionValue"],
            row["Text"],
            row["Why"],
        )
        if key not in indexes:
            indexes[key] = len(questions)
            questions.append(
                {
                    "phase": display_text(row["Phase"]),
                    "attr": display_text(row["Attr"]),
                    "condition_attr": display_text(row["ConditionAttr"]),
                    "condition_value": display_text(row["ConditionValue"]),
                    "text": display_text(row["Text"]),
                    "why": display_text(row["Why"]),
                    "options": [],
                    "effects": {},
                }
            )
        questions[indexes[key]]["options"].append(
            (display_text(row["Value"]), display_text(row["Label"]))
        )
        questions[indexes[key]]["effects"][display_text(row["Value"])] = (
            display_text(row["Effect"])
        )
    return questions


def build_question_explanation(question, selected_value=""):
    lines = [question["why"], "", "What each option does:"]
    for value, label in question["options"]:
        marker = " [selected]" if value == selected_value else ""
        effect = question["effects"][value]
        lines.append(f"- {label}{marker}: {effect}")
    return "\n".join(lines)


def active_questions(questions, answers):
    has_seed = has_recommendation_seed(answers)
    order = ("mood", "genre_choice", "genre_other", "era", "duration",
             "origin", "lead")
    priority = {attr: index for index, attr in enumerate(order)}
    active = [
        question
        for question in questions
        if (
            has_seed
            or question["attr"] in ("mood", "genre_choice", "genre_other")
        )
        and (
            question["condition_attr"] == "none"
            or answers.get(question["condition_attr"])
            == question["condition_value"]
        )
    ]
    return sorted(active, key=lambda question: priority.get(question["attr"], 99))


def has_recommendation_seed(answers):
    return bool(
        answers.get("mood")
        and (
            answers.get("genre")
            or answers.get("genre_choice") == "auto"
        )
    )


def prolog_atom(value):
    escaped = value.replace("\\", "\\\\").replace("'", "''")
    return f"'{escaped}'"


class FilmRecommenderApp:
    def __init__(self, root):
        self.root = root
        self.root.title("Find your next film")
        self.root.geometry("940x760")
        self.root.minsize(760, 620)
        self.executor = ThreadPoolExecutor(max_workers=1)
        self.prolog = None
        self.questions = []
        self.answers = {}
        self.current_question_index = 0
        self.current_question = None
        self.choice = tk.StringVar(value="")
        self.radio_buttons = []
        self.paused_for_results = False
        self.closing = False
        self.pending_future = None

        self._build_ui()
        self.root.protocol("WM_DELETE_WINDOW", self.close)
        self.status.set("Loading the film knowledge base...")
        self._set_navigation_enabled(False)
        self._watch(self.executor.submit(self._load_prolog), self._on_loaded)

    def _build_ui(self):
        self.root.columnconfigure(0, weight=1)
        self.root.rowconfigure(3, weight=1)

        ttk.Label(
            self.root,
            text="Find your next film",
            font=("Segoe UI", 18, "bold"),
        ).grid(row=0, column=0, sticky="w", padx=18, pady=(16, 2))
        ttk.Label(
            self.root,
            text="Choose your mood, then pick from a short genre list or browse all genres. Refine other preferences whenever you like.",
        ).grid(row=1, column=0, sticky="w", padx=18, pady=(0, 12))

        question_box = ttk.LabelFrame(self.root, text="Your preferences", padding=16)
        question_box.grid(row=2, column=0, sticky="ew", padx=18, pady=(0, 12))
        question_box.columnconfigure(0, weight=1)

        self.progress = tk.StringVar(value="")
        ttk.Label(
            question_box,
            textvariable=self.progress,
            foreground="#555555",
        ).grid(row=0, column=0, sticky="w")

        self.prompt = tk.StringVar(value="Preparing questions...")
        ttk.Label(
            question_box,
            textvariable=self.prompt,
            font=("Segoe UI", 14, "bold"),
            wraplength=850,
        ).grid(row=1, column=0, sticky="w", pady=(10, 8))

        self.choices_frame = ttk.Frame(question_box)
        self.choices_frame.grid(row=2, column=0, sticky="w")

        question_actions = ttk.Frame(question_box)
        question_actions.grid(row=3, column=0, sticky="ew", pady=(14, 0))
        self.why_button = ttk.Button(
            question_actions,
            text="Why this question?",
            command=self._show_why,
        )
        self.why_button.pack(side="left")

        navigation = ttk.Frame(self.root)
        navigation.grid(row=4, column=0, sticky="ew", padx=18, pady=(0, 12))
        self.back_button = ttk.Button(
            navigation,
            text="Back",
            command=self._go_back,
        )
        self.back_button.pack(side="left")
        self.skip_button = ttk.Button(
            navigation,
            text="Skip",
            command=self._skip_question,
        )
        self.skip_button.pack(side="left", padx=(8, 0))
        self.next_button = ttk.Button(
            navigation,
            text="Next",
            command=self._next_question,
        )
        self.next_button.pack(side="left", padx=(8, 0))
        self.results_button = ttk.Button(
            navigation,
            text="Get recommendations",
            command=self._recommend,
        )
        self.results_button.pack(side="right")

        self.status = tk.StringVar(value="")
        ttk.Label(
            self.root,
            textvariable=self.status,
            wraplength=900,
        ).grid(row=5, column=0, sticky="w", padx=18, pady=(0, 8))

        results = ttk.LabelFrame(self.root, text="Recommended films", padding=8)
        results.grid(row=3, column=0, sticky="nsew", padx=18, pady=(0, 16))
        results.rowconfigure(0, weight=1)
        results.columnconfigure(0, weight=1)

        columns = ("rank", "title", "year", "rating", "certainty", "refinements")
        self.result_table = ttk.Treeview(
            results,
            columns=columns,
            show="headings",
            height=8,
        )
        for column, heading, width in (
            ("rank", "#", 42),
            ("title", "Film", 420),
            ("year", "Year", 70),
            ("rating", "Rating", 80),
            ("certainty", "Rule CF (0-1)", 105),
            ("refinements", "Filters met", 90),
        ):
            self.result_table.heading(column, text=heading)
            self.result_table.column(
                column,
                width=width,
                anchor="w" if column == "title" else "center",
            )
        self.result_table.grid(row=0, column=0, sticky="nsew")
        scrollbar = ttk.Scrollbar(
            results,
            orient="vertical",
            command=self.result_table.yview,
        )
        scrollbar.grid(row=0, column=1, sticky="ns")
        self.result_table.configure(yscrollcommand=scrollbar.set)
        self.result_table.bind("<<TreeviewSelect>>", self._show_details)

        self.details = tk.StringVar(value="Choose a film to see its details.")
        ttk.Label(
            results,
            textvariable=self.details,
            justify="left",
            wraplength=900,
        ).grid(row=1, column=0, columnspan=2, sticky="ew", pady=(8, 0))

    def _load_prolog(self):
        prolog = Prolog()
        prolog.consult(str(MAIN_FILE))
        questions = load_questions(prolog)
        if not questions:
            raise RuntimeError("No questions were loaded from the Prolog knowledge base.")
        return prolog, questions

    def _on_loaded(self, future):
        try:
            self.prolog, self.questions = future.result()
        except Exception as exc:
            self.status.set("Could not load Prolog.")
            messagebox.showerror(
                "Prolog connection failed",
                "Could not load the Prolog knowledge base or its questions.\n\n"
                "Check that SWI-Prolog is installed and PySwip is installed "
                "from requirements.txt.\n\n"
                + str(exc),
            )
            return
        self._render_question()
        self.status.set("Choose an answer, skip this question, or go back.")

    def _visible_questions(self):
        return active_questions(self.questions, self.answers)

    def _render_question(self):
        visible = self._visible_questions()
        for button in self.radio_buttons:
            button.destroy()
        self.radio_buttons = []
        self.current_question = None
        self.choice.set("")

        if self.paused_for_results:
            self.progress.set("Recommendations ready")
            self.prompt.set(
                "Your mood and genre choice are enough to recommend films. "
                "Refine preferences to update the results."
            )
            self.why_button.configure(state="disabled")
            self.back_button.configure(
                state="normal" if self.current_question_index > 0 else "disabled"
            )
            self.skip_button.configure(state="disabled")
            self.next_button.configure(
                text="Refine preferences",
                command=self._resume_refinement,
                state=(
                    "normal"
                    if self.current_question_index < len(visible)
                    else "disabled"
                ),
            )
            self.results_button.configure(
                text="Refresh recommendations",
                state="normal",
            )
            return

        if self.current_question_index >= len(visible):
            self.progress.set("No recommendation preferences yet")
            self.prompt.set(
                "Answer your mood and choose a genre or let the recommender choose."
            )
            self.why_button.configure(state="disabled")
            self.back_button.configure(
                state="normal" if visible else "disabled"
            )
            self.skip_button.configure(state="disabled")
            self.next_button.configure(state="disabled")
            self.results_button.configure(state="disabled")
            return

        question = visible[self.current_question_index]
        self.current_question = question
        phase = "Profile" if question["phase"] == "profile" else "Preferences"
        self.progress.set(
            f'Question {self.current_question_index + 1} · {phase}'
        )
        self.prompt.set(question["text"])
        self.why_button.configure(state="normal")
        self.next_button.configure(
            text="Next",
            command=self._next_question,
        )
        self.results_button.configure(
            text="Get recommendations",
        )

        saved = self.answers.get(question["attr"])
        for value, label in question["options"]:
            button = ttk.Radiobutton(
                self.choices_frame,
                text=label,
                value=value,
                variable=self.choice,
                command=self._update_navigation,
            )
            button.pack(anchor="w", pady=2)
            self.radio_buttons.append(button)
            if saved == value:
                self.choice.set(value)

        self.back_button.configure(
            state="normal" if self.current_question_index > 0 else "disabled"
        )
        self.skip_button.configure(state="normal")
        self.next_button.configure(state="normal")
        self._update_navigation()

    def _update_navigation(self):
        self.next_button.configure(
            state="normal" if self.choice.get() else "disabled"
        )
        answers = self._answers_with_current_choice()
        self.results_button.configure(
            state="normal" if has_recommendation_seed(answers) else "disabled"
        )

    def _answers_with_current_choice(self):
        answers = dict(self.answers)
        question = self.current_question
        value = self.choice.get()
        if question is not None and value:
            self._apply_answer(answers, question, value)
        return answers

    @staticmethod
    def _apply_answer(answers, question, value):
        attr = question["attr"]
        if attr == "mood" and answers.get(attr) != value:
            for dependent in ("genre_choice", "genre_other", "genre"):
                answers.pop(dependent, None)
        if attr == "genre_choice":
            if answers.get(attr) != value:
                answers.pop("genre_other", None)
                answers.pop("genre", None)
            if value not in ("auto", "other", "any"):
                answers["genre"] = value
        elif attr == "genre_other":
            if value == "any":
                answers.pop("genre_other", None)
                answers.pop("genre", None)
            else:
                answers[attr] = value
                answers["genre"] = value
            return
        if value == "any":
            answers.pop(attr, None)
        else:
            answers[attr] = value

    def _next_question(self):
        question = self.current_question
        if question is None or not self.choice.get():
            return
        answers = self._answers_with_current_choice()
        if has_recommendation_seed(answers):
            self._recommend()
            return
        visible_before = self._visible_questions()
        current_index = visible_before.index(question)
        self.answers = answers
        visible_after = self._visible_questions()
        self.current_question_index = current_index + (
            1 if question in visible_after else 0
        )
        self._render_question()

    def _skip_question(self):
        question = self.current_question
        if question is None:
            return
        attr = question["attr"]
        visible_before = self._visible_questions()
        current_index = visible_before.index(question)
        self.answers.pop(attr, None)
        if attr == "genre_choice":
            self.answers.pop("genre_other", None)
            self.answers.pop("genre", None)
        elif attr == "genre_other":
            self.answers.pop("genre", None)
        visible_after = self._visible_questions()
        self.current_question_index = current_index + (
            1 if question in visible_after else 0
        )
        if has_recommendation_seed(self.answers):
            self.paused_for_results = True
        self._render_question()

    def _go_back(self):
        if self.current_question_index <= 0:
            return
        self.paused_for_results = False
        self.current_question_index -= 1
        self._render_question()

    def _resume_refinement(self):
        self.paused_for_results = False
        self._render_question()

    def _show_why(self):
        if self.current_question is not None:
            messagebox.showinfo(
                "Why this question?",
                build_question_explanation(
                    self.current_question, self.choice.get()
                ),
            )

    def _recommend(self):
        question = self.current_question
        visible_before = self._visible_questions()
        current_index = (
            visible_before.index(question)
            if question is not None and question in visible_before
            else None
        )
        answers = self._answers_with_current_choice()
        if not has_recommendation_seed(answers):
            self.status.set(
                "Choose your mood and a genre, or let the recommender choose."
            )
            return

        self.answers = answers
        if current_index is not None:
            visible_after = self._visible_questions()
            self.current_question_index = current_index + (
                1 if question in visible_after else 0
            )
        self.paused_for_results = True
        self._set_navigation_enabled(False)
        self.status.set("Finding recommendations...")
        self._watch(
            self.executor.submit(self._query_recommendations, answers),
            self._on_recommendations,
        )

    def _query_recommendations(self, answers):
        terms = ",".join(
            f"{key}={prolog_atom(value)}"
            for key, value in answers.items()
            if key not in ("genre_choice", "genre_other")
        )
        goal = (
            f"recommendation_row([{terms}], Index, Title, CF, Year, Director, "
            "Genre, Minutes, Country, Rating, Matched, Total, Relaxed)"
        )
        rows = []
        for row in self.prolog.query(goal, maxresult=5):
            rows.append(
                {
                    "rank": row["Index"],
                    "title": display_text(row["Title"]),
                    "director": display_text(row["Director"]),
                    "year": row["Year"],
                    "genre": display_text(row["Genre"]),
                    "minutes": row["Minutes"],
                    "country": display_text(row["Country"]),
                    "rating": row["Rating"],
                    "certainty": row["CF"],
                    "matched": row["Matched"],
                    "total": row["Total"],
                    "relaxed": display_text(row["Relaxed"]),
                }
            )
        return rows

    def _on_recommendations(self, future):
        try:
            rows = future.result()
        except Exception as exc:
            self._render_question()
            self.status.set("Recommendation failed.")
            messagebox.showerror("Recommendation failed", str(exc))
            return

        for item in self.result_table.get_children():
            self.result_table.delete(item)
        self.result_rows = {}
        for row in rows:
            item = self.result_table.insert(
                "",
                "end",
                values=(
                    row["rank"],
                    row["title"],
                    row["year"],
                    row["rating"],
                    str(row["certainty"]),
                    (
                        f'{row["matched"]}/{row["total"]}'
                        if row["total"]
                        else "-"
                    ),
                ),
            )
            self.result_rows[item] = row
        self._set_navigation_enabled(True)
        self._render_question()
        self.status.set(
            f"Found {len(rows)} recommendation(s). You can refine your answers and try again."
            if rows
            else "No recommendations found for these answers."
        )

    def _set_navigation_enabled(self, enabled):
        state = "normal" if enabled else "disabled"
        for button in (
            self.back_button,
            self.skip_button,
            self.next_button,
            self.why_button,
            self.results_button,
        ):
            button.configure(state=state)
        for button in self.radio_buttons:
            button.configure(state=state)

    def _show_details(self, _event=None):
        selected = self.result_table.selection()
        if not selected:
            return
        row = self.result_rows[selected[0]]
        refinement_summary = (
            f'Refinements matched {row["matched"]}/{row["total"]}'
            if row["total"]
            else "No optional refinements selected"
        )
        if row["relaxed"] != "none":
            refinement_summary += f'; not met or unknown: {row["relaxed"]}'
        runtime = (
            f'{row["minutes"]} min'
            if row["minutes"] > 0
            else "Runtime unknown"
        )
        self.details.set(
            f'{row["director"]} ({row["year"]}) | {row["genre"]} | '
            f'{runtime} | {row["country"]} | '
            f'Rating {row["rating"]}/10 | Rule CF {row["certainty"]} (not a probability) | '
            f'{refinement_summary}'
        )

    def _watch(self, future: Future, callback):
        self.pending_future = future
        if future.done():
            if not self.closing:
                callback(future)
        elif not self.closing:
            self.root.after(100, self._watch, future, callback)

    def close(self):
        self.closing = True
        self.root.after(0, self._finish_close)

    def _finish_close(self):
        if self.pending_future is not None and not self.pending_future.done():
            self.root.after(100, self._finish_close)
            return
        self.executor.shutdown(wait=True)
        self.root.destroy()


def main():
    root = tk.Tk()
    FilmRecommenderApp(root)
    root.mainloop()


if __name__ == "__main__":
    main()
