import re
import unittest
from collections import Counter

from harness.core import ROOT

RULES = ('1.1.1 1.2.1 1.2.2 1.2.3 1.2.4 1.2.5 1.3.1 1.3.2 1.3.3 1.3.4 1.3.5 1.4.1 1.4.2 1.4.3 1.4.4 1.4.5 1.4.10 1.4.11 1.4.12 1.4.13 '
         '2.1.1 2.1.2 2.1.4 2.2.1 2.2.2 2.3.1 2.4.1 2.4.2 2.4.3 2.4.4 2.4.5 2.4.6 2.4.7 2.4.11 2.5.1 2.5.2 2.5.3 2.5.4 2.5.7 2.5.8 '
         '3.1.1 3.1.2 3.2.1 3.2.2 3.2.3 3.2.4 3.2.6 3.3.1 3.3.2 3.3.3 3.3.4 3.3.7 3.3.8 4.1.2 4.1.3').split()


class AccessibilityReport(unittest.TestCase):
    def test_every_rule_once_with_true_totals_and_an_issue_for_each_failure(self):
        text = (ROOT / 'docs/ACCESSIBILITY_REPORT.md').read_text(encoding='utf-8')
        rows = [[c.strip() for c in line.strip('|').split('|')] for line in text.splitlines() if re.match(r'\| \d\.\d', line)]
        self.assertEqual(RULES, [r[0].split()[0] for r in rows])
        found = Counter(r[2].strip('*') for r in rows)
        said = re.search(r'Of 55 rules it supports (\d+), partly supports (\d+) and does not support (\d+)\. (\d+) (?:was|were) not tested and (\d+) do not apply', text)
        self.assertEqual([found[k] for k in ('Supports', 'Partly supports', 'Does not support', 'Not tested', 'Not applicable')], [int(n) for n in said.groups()])
        self.assertEqual(55, sum(int(n) for n in said.groups()))
        for row in rows:
            if row[2].strip('*') not in ('Supports', 'Not applicable'): self.assertRegex(row[5], r'issues/\d+\)', row[0])
        self.assertRegex(text, r'commit `[0-9a-f]{8,40}`')

    def test_the_first_page_names_the_version_it_was_tested_on_and_two_pages_link_it(self):
        # #1806: a new version number fails here until the rules are tested again and the report names it.
        version = re.search(r'config/version="([^"]+)"', (ROOT / 'project.godot').read_text(encoding='utf-8')).group(1)
        first = (ROOT / 'docs/ACCESSIBILITY_REPORT.md').read_text(encoding='utf-8').split('\n## ')[0]
        self.assertRegex(first, r'\| Version \| ' + re.escape(version) + r'[ ,|]')
        self.assertRegex(first, r'\| Date \| \d{1,2} \w+ 20\d\d')
        self.assertIn('](docs/ACCESSIBILITY_REPORT.md)', (ROOT / 'README.md').read_text(encoding='utf-8'))
        self.assertIn('](ACCESSIBILITY_REPORT.md)', (ROOT / 'docs/ACCESSIBILITY.md').read_text(encoding='utf-8'))


if __name__ == '__main__': unittest.main()
