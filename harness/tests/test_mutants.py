"""#2155: the six mistakes still fit the code they change, and a result is never guessed."""
import contextlib
import io
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from harness import mutants
from harness.core import ROOT


class MutantTests(unittest.TestCase):
    def test_each_of_the_six_mistakes_fits_exactly_one_place_and_names_real_suites(self):
        self.assertEqual(6, len(mutants.MUTANTS))
        for name, (_, file, old, new, suites) in mutants.MUTANTS.items():
            with self.subTest(name):
                self.assertEqual(1, (ROOT/file).read_text(encoding='utf-8').count(old), 'the code moved: correct the mistake in harness/mutants.py')
                self.assertNotEqual(old, new)
                for suite in suites: self.assertTrue((ROOT/'tests'/(suite + '.gd')).is_file(), suite)

    def test_only_a_failed_check_counts_as_caught(self):
        both = ['a_tests', 'b_tests']
        self.assertEqual('missed', mutants.classify('a_tests.gd PASS\nb_tests.gd PASS\n', both))
        self.assertEqual('caught', mutants.classify('a_tests.gd PASS\nb_tests.gd FAIL\nFAIL: the books balance\n', both))
        self.assertEqual('caught', mutants.classify('a_tests.gd FAIL\nb_tests.gd PASS\nLedger: 6 failures.\n', both))
        self.assertEqual('invalid', mutants.classify('a_tests.gd FAIL\nb_tests.gd PASS\nSCRIPT ERROR: Parse Error: x\n', both))
        self.assertEqual('invalid', mutants.classify('a_tests.gd FAIL\nb_tests.gd PASS\nIt ended without its PASS line.\n', both))
        self.assertEqual('invalid', mutants.classify('a_tests.gd PASS\n', both))

    def test_a_copy_never_deletes_anything_outside_the_runtime_folder(self):
        with tempfile.TemporaryDirectory() as temp:
            project, other = Path(temp)/'project', Path(temp)/'other'
            runtime = project/'harness/runtime'
            for folder in (runtime/'old-copy', other): folder.mkdir(parents=True)
            kept = [project/'mine.txt', runtime/'mine.txt', other/'mine.txt']
            for file in [*kept, runtime/'old-copy/stale.txt']: file.write_text('x')
            with mock.patch.object(mutants, 'ROOT', project):
                for wrong in (project, runtime, other, project/'harness', runtime/'..', runtime/'x/../../..', Path(temp)):
                    with self.subTest(wrong), self.assertRaises(ValueError): mutants.disposable_copy(wrong)
                    self.assertTrue(all(file.is_file() for file in kept), wrong)
                copy = mutants.disposable_copy(runtime/'old-copy')
            self.assertTrue((copy/'mine.txt').is_file() and not (copy/'stale.txt').exists())
            self.assertTrue(all(file.is_file() for file in kept))

    def test_the_command_takes_no_folder_to_delete(self):
        with mock.patch.object(mutants, 'disposable_copy') as copy, contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
            mutants.main(['--copy', '.'])
        copy.assert_not_called()

    def test_a_run_that_never_started_is_invalid_and_not_the_result_of_the_run_before(self):
        # The stand-in runner writes its logs the first time, then is refused, then passes but ends with an error.
        runner_text = '''import sys
from pathlib import Path
copy, suite = Path(sys.argv[1]), sys.argv[3]
turn = copy/'turn'
number = int(turn.read_text()) if turn.exists() else 0
turn.write_text(str(number + 1))
if number == 1: sys.exit('refused')
(copy/'harness/runtime/last.log').write_text(suite + '.gd PASS')
(copy/'harness/runtime/suites'/(suite + '.gd.log')).write_text('log of turn %d' % number)
sys.exit(number)
'''
        with tempfile.TemporaryDirectory() as temp:
            copy, runner = Path(temp)/'copy', Path(temp)/'runner.py'
            (copy/'harness/runtime/suites').mkdir(parents=True)
            runner.write_text(runner_text)
            result, output, _ = mutants.run(runner, copy, ['a_tests'])
            self.assertEqual(('missed', True), (result, 'log of turn 0' in output))
            result, output, _ = mutants.run(runner, copy, ['a_tests'])
            self.assertEqual(('invalid', False, True), (result, 'turn 0' in output, 'refused' in output))
            self.assertEqual('invalid', mutants.run(runner, copy, ['a_tests'])[0], 'all passed, yet the run ended with an error')


if __name__ == '__main__':
    unittest.main()
