"""#2161: the trial of a script checker is on record, and the checker is not in use while the decision is no."""
import re
import unittest

from harness.core import ROOT


class RegressionEvidenceTests(unittest.TestCase):
    def test_the_checker_trial_names_version_findings_and_a_decision_that_is_followed(self):
        page = (ROOT/'docs/REGRESSION_EVIDENCE.md').read_text(encoding='utf-8')
        part = re.search(r"^## A checker for the game's scripts \(#2161\)\n(.+?)(?=^## |\Z)", page, re.M | re.S).group(1)
        self.assertRegex(part, r'`gdlint` \d+\.\d+\.\d+')
        rows = re.findall(r'^\| ([^|]+) \| ([\d,]+)(?: files)? \| ([^|]+) \|$', part, re.M)
        self.assertGreaterEqual(len(rows), 6)
        for kind, _, verdict in rows: self.assertRegex(verdict, r'(?i)real|false|style', kind)
        self.assertIn('**Decision: not adopted.**', part)
        for file in [*(ROOT/'.github').rglob('*.yml'), ROOT/'harness/core.py', ROOT/'harness/config.json']:
            self.assertNotIn('gdlint', file.read_text(encoding='utf-8'), file.name)


if __name__ == '__main__':
    unittest.main()
