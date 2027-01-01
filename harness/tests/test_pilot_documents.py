"""#2167: six tasks, each with a check that exists, a blank register and the limits of the test."""
import importlib
import re
import unittest

from harness.core import ROOT


class PilotDocumentTests(unittest.TestCase):
    page = (ROOT / 'docs/investment/PILOT.md').read_text(encoding='utf-8')

    def test_six_tasks_name_a_start_and_a_check_that_exists(self):
        tasks = re.findall(r'^\| T\d \| `([0-9a-f]{40})` \| .+ \| `(harness\.tests\.[\w.]+)` \|$', self.page, re.M)
        self.assertEqual(len(tasks), 6)
        for _, check in tasks:
            parts = check.split('.')
            found = importlib.import_module('.'.join(parts[:3]))
            for name in parts[3:]:
                found = getattr(found, name)

    def test_every_commit_to_fetch_is_written_in_full(self):
        self.assertNotRegex(self.page, r'`(?![0-9a-f]{40}`)[0-9a-f]{7,39}`')

    def test_the_task_that_is_checked_by_its_text_gives_that_text(self):
        check = (ROOT / 'harness/tests/test_perf_report.py').read_text(encoding='utf-8')
        body = check.split('def test_suite_records_editor_and_release_thresholds')[1].split('def test_')[0]
        needed = re.findall(r"assertIn\('(.+)', suite\)", body)
        self.assertEqual(len(needed), 2)
        task = next(line for line in self.page.splitlines() if line.startswith('| T4 |'))
        for text in needed:
            self.assertIn(text, task)

    def test_the_plain_way_removes_the_working_rules_and_names_what_stays(self):
        steps = self.page.split('## Run a try')[1].split('##')[0]
        self.assertRegex(steps, r'`plain`.*(delete|remove).*`CLAUDE.md`.*`CONTRIBUTING.md`')
        self.assertIn('cannot be removed', self.page.split('## Limits of so small a test')[1])

    def test_the_register_is_blank_and_the_page_says_so_and_names_the_limits(self):
        header = (ROOT / 'docs/investment/pilot-register.csv').read_text(encoding='utf-8')
        self.assertEqual(header.count('\n'), 1)
        for column in header.strip().split(','):
            self.assertIn(f'`{column}`', self.page)
        self.assertIn('**It has not been run.', self.page)
        self.assertIn('## Limits of so small a test', self.page)
