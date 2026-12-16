import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
DOC = ROOT / 'docs' / 'INTRO_SESSION.md'


class IntroSessionTests(unittest.TestCase):
    """ACC-2281 (#436): the introductory session pack adds up, is labelled draft and names screens and cases that exist."""

    text = DOC.read_text(encoding='utf-8')

    def test_plan_is_75_minutes_with_every_part(self):
        rows = re.findall(r'^\| (\d+) \| ([^|]+) \|', self.text, re.M)
        self.assertEqual(sum(int(m) for m, _ in rows), 75)
        self.assertEqual([p.strip() for _, p in rows], ['Orientation', 'Worked example', 'Shift 1, guided', 'Replay',
                         'Shift 2, independent', 'Shift 3, reduced help', 'Debrief', 'Unfamiliar case'])

    def test_says_what_it_is_not(self):
        for words in ['Draft, not reviewed', 'No such pilot has been run', 'not a qualification', 'not proof that learning transferred']:
            self.assertIn(words, self.text)

    def test_named_screens_exist_in_the_game(self):
        game = '\n'.join(p.read_text(encoding='utf-8') for p in (ROOT / 'game').rglob('*.gd'))
        for label in ['Train others', 'Workshop scenarios', 'Start selected case', 'Run a workshop', 'Learner record and teaching notes',
                      'Export learner record', 'Score this run (process rubric)', 'Attempt type: practice',
                      'Attempt type: independent transfer (unfamiliar case, no help)', 'Transfer evidence']:
            self.assertIn(label, self.text, label)
            self.assertIn('"' + label + '"', game, label)

    def test_cases_and_links_exist(self):
        cases = {}
        for f in (ROOT / 'Training').glob('*.json'):
            m = re.search(r'"name"\s*:\s*"([^"]+)"', f.read_text(encoding='utf-8'))
            if m:
                cases[m.group(1).lower()] = f
        for name in ['The wrong bottleneck', 'The late kit', 'Parts at the Bench', 'The short delivery']:
            self.assertIn(name.lower(), cases, name)
        for link in re.findall(r'\]\((?!https?:)([^)]+)\)', self.text):
            self.assertTrue((DOC.parent / link).exists(), link)
        self.assertIn('(INTRO_SESSION.md)', (ROOT / 'docs' / 'CLASSROOM.md').read_text(encoding='utf-8'))


if __name__ == '__main__':
    unittest.main()
