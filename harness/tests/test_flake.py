"""#2159: a suite that fails only sometimes is called unreliable, and every run is counted."""
import unittest

from harness import flake
from harness.core import ROOT


class FlakeTests(unittest.TestCase):
    def test_one_failure_among_passes_marks_the_suite(self):
        runs = [{'suite': 'a', 'way': way, 'result': result} for way, result in
                [('serial', 'pass'), ('serial', 'pass'), ('side by side', 'fail')]]
        runs += [{'suite': 'b', 'way': 'serial', 'result': 'pass'}, {'suite': 'c', 'way': 'serial', 'result': 'no verdict'}]
        result = flake.summary(runs)
        self.assertEqual(({'pass': 2}, {'fail': 1}, 'unreliable'), (result['a']['serial'], result['a']['side by side'], result['a']['verdict']))
        self.assertEqual(('reliable', 'always fails'), (result['b']['verdict'], result['c']['verdict']))

    def test_the_four_chosen_suites_exist(self):
        self.assertEqual(4, len(flake.SUITES))
        for suite in flake.SUITES: self.assertTrue((ROOT/'tests'/(suite + '.gd')).is_file(), suite)


if __name__ == '__main__':
    unittest.main()
