import unittest

import report_a
import report_b
import report_c

ENTRIES = [("build", "1h30m"), ("test", "45m"), ("deploy", "90s")]


class ReportTests(unittest.TestCase):
    def test_total_time(self):
        self.assertEqual(report_a.total_time(ENTRIES), 5400 + 2700 + 90)

    def test_longest(self):
        self.assertEqual(report_b.longest(ENTRIES), "build")

    def test_format_report(self):
        self.assertEqual(
            report_c.format_report(ENTRIES),
            ["build: 5400 s", "test: 2700 s", "deploy: 90 s"],
        )

    def test_invalid(self):
        with self.assertRaises(ValueError):
            report_a.total_time([("bad", "12")])


if __name__ == "__main__":
    unittest.main()
