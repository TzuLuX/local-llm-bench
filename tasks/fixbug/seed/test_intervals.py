import unittest

from intervals import merge_intervals, total_covered


class MergeTests(unittest.TestCase):
    def test_empty(self):
        self.assertEqual(merge_intervals([]), [])

    def test_disjoint_sorted(self):
        self.assertEqual(merge_intervals([(1, 2), (4, 5)]), [(1, 2), (4, 5)])

    def test_unsorted_input(self):
        self.assertEqual(merge_intervals([(5, 7), (1, 3), (2, 4)]), [(1, 4), (5, 7)])

    def test_touching(self):
        self.assertEqual(merge_intervals([(1, 2), (2, 3)]), [(1, 3)])

    def test_contained(self):
        self.assertEqual(merge_intervals([(1, 10), (2, 3)]), [(1, 10)])

    def test_input_not_modified(self):
        data = [(5, 7), (1, 3)]
        merge_intervals(data)
        self.assertEqual(data, [(5, 7), (1, 3)])


class CoveredTests(unittest.TestCase):
    def test_overlap_counted_once(self):
        self.assertEqual(total_covered([(1, 4), (2, 6)]), 5)

    def test_disjoint(self):
        self.assertEqual(total_covered([(0, 2), (5, 6)]), 3)


if __name__ == "__main__":
    unittest.main()
