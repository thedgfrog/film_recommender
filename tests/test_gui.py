import unittest

from ui.gui import (
    FilmRecommenderApp,
    active_questions,
    build_question_explanation,
    has_recommendation_seed,
    load_questions,
    prolog_atom,
)


class FakeProlog:
    def query(self, _query):
        yield from self._question_rows(
            "profile", "mood", "none", "none", "How are you feeling?",
            "Mood gives genre suggestions.",
            [("sad", "Sad"), ("happy", "Happy"), ("normal", "Normal")],
        )
        yield from self._question_rows(
            "preferences", "genre_choice", "mood", "happy",
            "Pick a suggested genre.", "Suggestions for a happy mood.",
            [
                ("comedy", "Comedy"),
                ("animation", "Animation"),
                ("auto", "Let the recommender choose"),
                ("other", "Other genres"),
            ],
        )
        yield from self._question_rows(
            "preferences", "genre_other", "genre_choice", "other",
            "Pick another genre.", "All other dataset genres.",
            [
                ("action", "Action"),
                ("science fiction", "Science fiction"),
            ],
        )
        yield from self._question_rows(
            "preferences", "era", "none", "none",
            "How old should the film be?", "Optional refinement.",
            [("older", "Old"), ("any", "No preference")],
        )

    @staticmethod
    def _question_rows(phase, attr, condition_attr, condition_value,
                       text, why, options):
        for value, label in options:
            yield {
                "Phase": phase,
                "Attr": attr,
                "ConditionAttr": condition_attr,
                "ConditionValue": condition_value,
                "Text": text,
                "Why": why,
                "Value": value,
                "Label": label,
                "Effect": f"Effect of {label}.",
            }


class WizardQuestionTests(unittest.TestCase):
    def test_questions_group_their_choices(self):
        questions = load_questions(FakeProlog())

        self.assertEqual(len(questions), 4)
        self.assertEqual(
            questions[0]["options"],
            [("sad", "Sad"), ("happy", "Happy"), ("normal", "Normal")],
        )
        self.assertEqual(
            questions[1]["options"],
            [
                ("comedy", "Comedy"),
                ("animation", "Animation"),
                ("auto", "Let the recommender choose"),
                ("other", "Other genres"),
            ],
        )
        self.assertEqual(
            questions[0]["effects"]["happy"], "Effect of Happy."
        )

    def test_why_explanation_lists_each_option_and_marks_selection(self):
        question = load_questions(FakeProlog())[1]

        explanation = build_question_explanation(question, "comedy")

        self.assertIn("Suggestions for a happy mood.", explanation)
        self.assertIn("- Comedy [selected]: Effect of Comedy.", explanation)
        self.assertIn(
            "- Let the recommender choose: Effect of Let the recommender choose.",
            explanation,
        )

    def test_other_genres_are_conditional_and_all_moods_are_core(self):
        questions = load_questions(FakeProlog())

        self.assertEqual(
            [q["attr"] for q in active_questions(questions, {})],
            ["mood"],
        )
        self.assertEqual(
            [q["attr"] for q in active_questions(questions, {"mood": "happy"})],
            ["mood", "genre_choice"],
        )
        self.assertEqual(
            [q["attr"] for q in active_questions(
                questions, {"mood": "happy", "genre_choice": "other"}
            )],
            ["mood", "genre_choice", "genre_other"],
        )
        self.assertEqual(
            [q["attr"] for q in active_questions(
                questions,
                {
                    "mood": "happy",
                    "genre_choice": "comedy",
                    "genre": "comedy",
                },
            )],
            ["mood", "genre_choice", "era"],
        )

    def test_mood_and_genre_or_auto_choice_are_required(self):
        self.assertFalse(has_recommendation_seed({"genre": "comedy"}))
        self.assertFalse(has_recommendation_seed({"mood": "happy"}))
        self.assertFalse(
            has_recommendation_seed(
                {"mood": "happy", "genre_choice": "other"}
            )
        )
        self.assertTrue(
            has_recommendation_seed(
                {"mood": "happy", "genre_choice": "auto"}
            )
        )
        self.assertTrue(
            has_recommendation_seed({"mood": "happy", "genre": "comedy"})
        )

    def test_selecting_genre_choice_sets_recommendation_genre(self):
        answers = {"mood": "happy"}
        FilmRecommenderApp._apply_answer(
            answers, {"attr": "genre_choice"}, "science fiction"
        )

        self.assertEqual(answers["genre"], "science fiction")
        self.assertEqual(answers["genre_choice"], "science fiction")

    def test_changing_mood_clears_previous_genre_answers(self):
        answers = {
            "mood": "happy",
            "genre_choice": "other",
            "genre_other": "horror",
            "genre": "horror",
        }
        FilmRecommenderApp._apply_answer(answers, {"attr": "mood"}, "sad")

        self.assertEqual(answers, {"mood": "sad"})

    def test_multiword_genres_are_quoted_as_prolog_atoms(self):
        self.assertEqual(prolog_atom("science fiction"), "'science fiction'")
        self.assertEqual(prolog_atom("director's cut"), "'director''s cut'")

    def test_refinements_do_not_start_recommendations_by_themselves(self):
        self.assertFalse(has_recommendation_seed({"era": "newer"}))
        self.assertFalse(has_recommendation_seed({"duration": "short"}))


if __name__ == "__main__":
    unittest.main()
