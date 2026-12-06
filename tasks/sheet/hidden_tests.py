"""Hidden tests for the sheet task. Run from the working directory: PYTHONPATH=. python3 hidden_tests.py"""
import os
import signal
import sys
import threading
import unittest


def out_of_time(signum, frame):
    raise TimeoutError("the solution did not return within 5 seconds")


def give_up():  # last resort: a solution that swallows the timeout and keeps looping
    try:
        total = unittest.defaultTestLoader.loadTestsFromTestCase(SheetTests).countTestCases()
        print("SCORE 0/%d" % total, flush=True)
    finally:
        os._exit(1)


watchdog = threading.Timer(180, give_up)
watchdog.daemon = True
watchdog.start()
signal.signal(signal.SIGALRM, out_of_time)
signal.alarm(5)
try:
    from sheet import evaluate
except Exception as error:  # a module that cannot be imported fails every test, with the reason
    import_error = error

    def evaluate(cells):
        raise import_error
signal.alarm(0)


class SheetTests(unittest.TestCase):
    def setUp(self):
        signal.alarm(5)  # a solution that loops forever fails this test, not the whole suite

    def tearDown(self):
        signal.alarm(0)

    def check(self, cells, expected):
        result = evaluate(dict(cells))
        for name, want in expected.items():
            with self.subTest(cell=name, content=cells.get(name)):
                got = result[name]
                if isinstance(want, (int, float)):
                    self.assertNotIsInstance(got, (bool, str, type(None)))
                    self.assertAlmostEqual(got, want)
                else:
                    self.assertEqual(got, want)

    def test_spec_example(self):
        cells = {"A1": "10", "A2": "=A1*2", "A3": "note", "B1": "=SUM(A1:A3, 5)",
                 "B2": "=A3+1", "C1": "=C1", "C2": ""}
        self.check(cells, {"A1": 10, "A2": 20, "A3": "note", "B1": 35,
                           "B2": "#VALUE!", "C1": "#CYCLE!", "C2": None})
        self.assertEqual(set(evaluate(cells)), set(cells))

    def test_cell_kinds(self):
        self.check({"A1": "7", "A2": "-2.5", "A3": "hello", "A4": ""},
                   {"A1": 7, "A2": -2.5, "A3": "hello", "A4": None})

    def test_precedence_and_associativity(self):
        self.check({"A1": "=1+2*3", "A2": "=(1+2)*3", "A3": "=10-4-3", "A4": "=24/4/2", "A5": "=0.5*4"},
                   {"A1": 7, "A2": 9, "A3": 3, "A4": 3, "A5": 2})

    def test_unary_operators(self):
        self.check({"A1": "4", "B1": "=2*-3", "B2": "=--3", "B3": "=-(1+2)", "B4": "=+5", "B5": "=-A1", "B6": "=2--A1"},
                   {"B1": -6, "B2": 3, "B3": -3, "B4": 5, "B5": -4, "B6": 6})

    def test_spaces_and_case(self):
        self.check({"A1": "1", "A2": "2", "B1": "= 1 + 2 * ( 3 - 1 )", "B2": "=sum(a1:a2)",
                    "B3": "=a1+1", "B4": "=Max( 1 , 2 )"},
                   {"B1": 5, "B2": 3, "B3": 2, "B4": 2})

    def test_references_to_empty_cells(self):
        self.check({"A1": "5", "A2": "", "B1": "=A1+Z99", "B2": "=A2", "B3": "=A1*A2"},
                   {"B1": 5, "B2": 0, "B3": 0})

    def test_functions(self):
        self.check({"A1": "1", "A2": "2", "A3": "3", "B1": "=SUM(A1:A3)", "B2": "=MIN(A1:A3)",
                    "B3": "=MAX(A1:A3, 10)", "B4": "=SUM(1, MAX(A1:A2), -MIN(2, 3))", "B5": "=SUM(A2:A2)*2"},
                   {"B1": 6, "B2": 1, "B3": 10, "B4": 1, "B5": 4})

    def test_range_corners_in_any_order(self):
        cells = {"A1": "1", "B1": "2", "A2": "3", "B2": "4", "C1": "100",
                 "D1": "=SUM(A1:B2)", "D2": "=SUM(B2:A1)", "D3": "=SUM(B1:A2)", "D4": "=SUM(A2:B1)"}
        self.check(cells, {"D1": 10, "D2": 10, "D3": 10, "D4": 10})

    def test_range_ignores_text_and_empty(self):
        self.check({"A1": "1", "A2": "x", "A3": "", "B1": "=SUM(A1:A4)", "B2": "=MIN(A2:A4)", "B3": "=MAX(A2:A3)"},
                   {"B1": 1, "B2": 0, "B3": 0})

    def test_text_outside_a_range_is_a_value_error(self):
        self.check({"A1": "x", "B1": "=A1+1", "B2": "=SUM(A1, 1)", "B3": "=-A1", "B4": "=A1", "B5": "=(A1)*2"},
                   {"B1": "#VALUE!", "B2": "#VALUE!", "B3": "#VALUE!", "B4": "#VALUE!", "B5": "#VALUE!"})

    def test_division_by_zero(self):
        self.check({"A1": "3", "B1": "=1/0", "B2": "=A1/C9", "B3": "=5/(2-2)", "B4": "=0/0"},
                   {"B1": "#DIV/0!", "B2": "#DIV/0!", "B3": "#DIV/0!", "B4": "#DIV/0!"})

    def test_invalid_formulas(self):
        bad = ["=1+", "=(1", "=1 2", "=", "=AVG(1)", "=SUM()", "=A1:A2", "=A0", "=A100", "=AA1",
               "=SUM(A1:A2", "=1+*2", "=SUM(1,)", "=3 $ 4", "=1+A1:A2", "=SUM"]
        cells = {"A1": "1", "A2": "2"}
        cells.update({"C%d" % (i + 1): text for i, text in enumerate(bad)})
        self.check(cells, {"C%d" % (i + 1): "#ERROR!" for i in range(len(bad))})

    def test_invalid_formula_references_nothing(self):
        self.check({"A1": "=A1+", "B1": "=A1", "B2": "=B2+A0"},
                   {"A1": "#ERROR!", "B1": "#ERROR!", "B2": "#ERROR!"})

    def test_errors_propagate(self):
        self.check({"A1": "=1/0", "B1": "=A1+1", "B2": "=SUM(A1:A1)", "B3": "=MAX(1, B1)", "B4": "=-B3",
                    "E1": "=1+", "E2": "=E1*2"},
                   {"B1": "#DIV/0!", "B2": "#DIV/0!", "B3": "#DIV/0!", "B4": "#DIV/0!", "E2": "#ERROR!"})

    def test_leftmost_error_wins(self):
        self.check({"A1": "x", "B1": "=1/0", "C1": "=A1+B1", "C2": "=B1+A1", "C3": "=1/0+A1",
                    "C4": "=A1+1/0", "C5": "=SUM(1, A1+1, B1)", "C6": "=SUM(B1, A1+1)", "C7": "=1/B1+A1"},
                   {"C1": "#VALUE!", "C2": "#DIV/0!", "C3": "#DIV/0!", "C4": "#VALUE!",
                    "C5": "#VALUE!", "C6": "#DIV/0!", "C7": "#DIV/0!"})

    def test_range_is_read_row_by_row(self):
        # B1 is #VALUE!, A2 is #DIV/0!: row 1 is read before row 2.
        self.check({"T1": "t", "A1": "1", "B1": "=T1+1", "A2": "=1/0", "B2": "2",
                    "D1": "=SUM(A1:B2)", "D2": "=SUM(B2:A1)", "D3": "=MAX(A2:B2, B1)"},
                   {"D1": "#VALUE!", "D2": "#VALUE!", "D3": "#DIV/0!"})

    def test_self_reference(self):
        self.check({"C1": "=C1", "C2": "=C2+1", "C3": "=SUM(1, C3)"},
                   {"C1": "#CYCLE!", "C2": "#CYCLE!", "C3": "#CYCLE!"})

    def test_longer_cycle(self):
        self.check({"A1": "=B1", "B1": "=C1*2", "C1": "=A1+1"},
                   {"A1": "#CYCLE!", "B1": "#CYCLE!", "C1": "#CYCLE!"})

    def test_cycle_through_a_range(self):
        self.check({"A1": "=SUM(A1:A3)"}, {"A1": "#CYCLE!"})
        self.check({"A2": "=SUM(B1:B3)", "B2": "=A2"}, {"A2": "#CYCLE!", "B2": "#CYCLE!"})

    def test_cycles_do_not_depend_on_values(self):
        self.check({"A1": "=1/0+B1", "B1": "=A1"}, {"A1": "#CYCLE!", "B1": "#CYCLE!"})
        self.check({"T1": "t", "A1": "=T1+B1", "B1": "=A1"}, {"A1": "#CYCLE!", "B1": "#CYCLE!"})

    def test_cells_that_use_a_cycle(self):
        self.check({"T1": "t", "A1": "=B1", "B1": "=A1", "C1": "=A1+1", "C2": "=1/0+A1",
                    "C3": "=SUM(5, A1)", "C4": "=T1+A1", "C5": "=SUM(A1:B1)", "C6": "=C1"},
                   {"A1": "#CYCLE!", "B1": "#CYCLE!", "C1": "#CYCLE!", "C2": "#DIV/0!",
                    "C3": "#CYCLE!", "C4": "#VALUE!", "C5": "#CYCLE!", "C6": "#CYCLE!"})

    def test_shared_dependencies_are_not_cycles(self):
        self.check({"A1": "1", "B1": "=A1+1", "B2": "=A1+2", "C1": "=B1+B2", "C2": "=A1+A1+A1", "D1": "=C1+B1"},
                   {"C1": 5, "C2": 3, "D1": 7})

    def test_cycle_does_not_affect_unrelated_cells(self):
        self.check({"A1": "=A1", "B1": "=2+3", "B2": "=B1*2"}, {"A1": "#CYCLE!", "B1": 5, "B2": 10})

    def test_long_chain(self):
        cells = {"A1": "1"}
        cells.update({"A%d" % i: "=A%d+1" % (i - 1) for i in range(2, 61)})
        self.check(cells, {"A60": 60, "A30": 30})


if __name__ == "__main__":
    result = unittest.main(exit=False).result
    failed = {getattr(test, "test_case", test).id() for test, _ in result.failures + result.errors}
    print("SCORE %d/%d" % (result.testsRun - len(failed), result.testsRun))
    sys.exit(not result.wasSuccessful())
