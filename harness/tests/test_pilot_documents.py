"""#2167: six tasks, each with a check that exists, a blank register and the limits of the test."""
import importlib
import re
import unittest

from harness.core import ROOT


class PilotDocumentTests(unittest.TestCase):
    page = (ROOT / 'docs/investment/PILOT.md').read_text(encoding='utf-8')

    def test_six_tasks_name_a_start_and_a_check_that_exists(self):
        tasks = re.findall(r'^\| T\d \| `([0-9a-f]{8})` \| .+ \| `(harness\.tests\.[\w.]+)` \|$', self.page, re.M)
        self.assertEqual(len(tasks), 6)
        for _, check in tasks:
            parts = check.split('.')
            found = importlib.import_module('.'.join(parts[:3]))
            for name in parts[3:]:
                found = getattr(found, name)

    def test_the_register_is_blank_and_the_page_says_so_and_names_the_limits(self):
        header = (ROOT / 'docs/investment/pilot-register.csv').read_text(encoding='utf-8')
        self.assertEqual(header.count('\n'), 1)
        for column in header.strip().split(','):
            self.assertIn(f'`{column}`', self.page)
        self.assertIn('**It has not been run.', self.page)
        self.assertIn('## Limits of so small a test', self.page)
