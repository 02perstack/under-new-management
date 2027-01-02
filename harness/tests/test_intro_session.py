import hashlib
import json
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
DOC = ROOT / 'docs' / 'INTRO_SESSION.md'


class IntroSessionTests(unittest.TestCase):
    """ACC-2281 (#436): the introductory session pack adds up, is labelled draft and names screens and cases that exist."""

    text = DOC.read_text(encoding='utf-8')

    def test_plan_is_75_minutes_with_every_part(self):
        long, short = self.text.split('## Fifteen minutes, standing up, before a shift')
        short, rest = short.split('\n## ', 1)
        self.assertEqual(sum(int(m) for m in re.findall(r'^\| (\d+) \|', short, re.M)), 15)
        rows = re.findall(r'^\| (\d+) \| ([^|]+) \|', long + rest, re.M)
        self.assertEqual(sum(int(m) for m, _ in rows), 75)
        self.assertEqual([p.strip() for _, p in rows], ['Orientation', 'Worked example', 'Shift 1, guided', 'Replay',
                         'Shift 2, independent', 'Shift 3, reduced help', 'Debrief', 'Unfamiliar case'])

    def test_says_what_it_is_not(self):
        for words in ['Draft, not reviewed', 'No such pilot has been run', 'not a qualification', 'not proof that learning transferred']:
            self.assertIn(words, self.text)

    def test_named_screens_exist_in_the_game(self):
        game = '\n'.join(p.read_text(encoding='utf-8') for p in (ROOT / 'game').rglob('*.gd'))
        for label in ['Train others', 'Workshop scenarios', 'Start selected case', 'Learner record and teaching notes', 'Three shifts: find what limits the work',
                      'Try a different decision', 'Mark this moment', 'Minutes to run each choice', 'Make this choice and run it',
                      'Return to the mark and run this choice', 'Keep the current plan', 'Buy another machine at the constraint',
                      'Export debrief timeline',
                      'Export learner record', 'Score this run (process rubric)', 'Attempt type: practice',
                      'Attempt type: independent transfer (unfamiliar case, no help)', 'Transfer evidence']:
            self.assertIn(label, self.text, label)
            self.assertIn('"' + label + '"', game, label)

    def test_case_versions_and_paper_sheets_match_the_files(self):
        debrief = (ROOT / 'game' / 'ui' / 'session_debrief.gd').read_text(encoding='utf-8')
        cases = re.findall(r'"([^"]+)"', re.search(r'const SESSION=\[(.*?)\]', debrief).group(1))
        self.assertEqual(len(cases), 4)
        for case in cases:
            text = (ROOT / 'Training' / (case + '.json')).read_text(encoding='utf-8').replace('\r\n', '\n')
            data = json.loads(text)
            version = hashlib.sha256(text.encode('utf-8')).hexdigest()[:12]
            row = [line for line in self.text.splitlines() if line.startswith('| ' + data['name'] + ' |')]
            self.assertEqual(len(row), 1, case)
            self.assertIn('(../Training/%s.json) | `%s` |' % (case, version), row[0])
            sheet = self.text.split('### Paper: ' + data['name'] + '\n')[1].split('\n#')[0]
            self.assertIn('Cash $%s.' % format(data['cash'], ','), sheet)
            for order in data['orders']:
                self.assertRegex(sheet, r'\b%d\b' % order['due'], case)

    def test_links_exist(self):
        for link in re.findall(r'\]\((?!https?:)([^)]+)\)', self.text):
            self.assertTrue((DOC.parent / link).exists(), link)
        self.assertIn('(INTRO_SESSION.md)', (ROOT / 'docs' / 'CLASSROOM.md').read_text(encoding='utf-8'))


if __name__ == '__main__':
    unittest.main()
