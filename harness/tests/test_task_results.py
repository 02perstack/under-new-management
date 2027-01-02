"""#2166: results by kind of task and model show the number of cases, and too few are named as too few."""
import tempfile
import unittest
from pathlib import Path

from harness import task_results
from harness.core import ROOT

HEAD = 'task_ref,kind,model,result,repeats,minutes,evidence_reference,note\n'


class TaskResultTests(unittest.TestCase):
    def table(self, body):
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / 'r.csv'
            path.write_text(HEAD + body, encoding='utf-8')
            return task_results.report(path)

    def test_cases_are_counted_and_too_few_are_not_compared(self):
        # Made-up cases.
        body = ''.join(f't{n},repair,Model A,{"rejected" if n == 5 else "accepted"},{n},{"" if n == 1 else n * 10},pr,\n' for n in range(1, 6))
        page = self.table(body + 't6,build,Model B,accepted,0,5,pr,\n')
        self.assertIn('| repair | Model A | 5 | 4 | 1 | 0 | 3 | 35 (1 unknown) |', page)
        self.assertIn('| build | Model B | 1 | too few to compare |', page)
        self.assertIn('| write | none recorded | 0 |', page)

    def test_a_wrong_value_is_refused_with_its_line(self):
        for body, word in (('t,other,m,accepted,,,,\n', 'kind'), ('t,build,m,done,,,,\n', 'result'), ('t,build,m,accepted,two,,,\n', 'repeats')):
            with self.assertRaisesRegex(ValueError, 'line 2: ' + word):
                self.table(body)

    def test_the_public_register_is_blank_and_the_page_defines_every_kind(self):
        self.assertEqual((ROOT / 'docs/investment/task-register.csv').read_text(encoding='utf-8'), HEAD)
        page = (ROOT / 'docs/investment/TASK_RESULTS.md').read_text(encoding='utf-8')
        for kind in task_results.KINDS:
            self.assertIn(f'| `{kind}` |', page)
