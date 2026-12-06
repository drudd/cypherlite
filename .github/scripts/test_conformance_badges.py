import unittest

from conformance_badges import BEGIN, END, format_score, update_readme


class ConformanceBadgesTest(unittest.TestCase):
    def test_both_scores_follow_results_and_keep_surrounding_text(self):
        template = f"title {BEGIN}\n{END}\nbody"
        initial = update_readme(template, "245/245", "3656/3897")
        self.assertIn("examples-100%25-brightgreen", initial)
        self.assertIn("compatibility-93.8%25-blue", initial)
        changed = update_readme(initial, "244/245", "3700/3897")
        self.assertTrue(changed.startswith(f"title {BEGIN}"))
        self.assertTrue(changed.endswith(f"{END}\nbody"))
        self.assertIn("examples-99.6%25-blue", changed)
        self.assertIn("compatibility-94.9%25-blue", changed)
        self.assertIn("passes 99.6% of", changed)
        self.assertIn("and 94.9% of", changed)
        self.assertIn("[3,700/3,897 compatibility", changed)
        self.assertEqual(update_readme(changed, "244/245", "3700/3897"), changed)

    def test_rounding_does_not_claim_a_perfect_score(self):
        self.assertEqual(format_score("3896/3897")[0], ">99.9%")
        self.assertEqual(format_score("1/3897")[0], "<0.1%")
        self.assertEqual(format_score("0/3897")[0], "0%")

    def test_incomplete_results_and_damaged_markers_are_rejected(self):
        for score in ("", "0/0", "-1/245", "246/245", "partial"):
            with self.subTest(score=score), self.assertRaises(ValueError):
                format_score(score)
        for text in ("", BEGIN, END + BEGIN, BEGIN + BEGIN + END):
            with self.subTest(text=text), self.assertRaises(ValueError):
                update_readme(text, "245/245", "3656/3897")
