import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class KnownLimitationsCountTests(unittest.TestCase):
    def test_register_counts_in_doc_match_requirements(self):
        rows = json.loads((ROOT / 'harness/requirements.json').read_text(encoding='utf-8'))
        implemented = sum(1 for r in rows if r.get('status') == 'implemented')
        open_rows = sum(1 for r in rows if r.get('status') == 'open')
        doc = (ROOT / 'docs/KNOWN_LIMITATIONS.md').read_text(encoding='utf-8')
        match = re.search(r'(\d+) rows, (\d+) marked implemented, (\d+) open', doc)
        self.assertIsNotNone(match, 'register counts line missing from KNOWN_LIMITATIONS.md')
        self.assertEqual((len(rows), implemented, open_rows), tuple(int(x) for x in match.groups()))
