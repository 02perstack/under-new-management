"""#1690: a barrier is reported by place and equipment, and the public list gives each one a state and a way past it."""
import re, unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
read = lambda path: (ROOT / path).read_text(encoding='utf-8')
FORM = '.github/ISSUE_TEMPLATE/access_barrier.yml'
STATES = {'Open', 'Not tried', 'Fixed'}


class AccessBarriersTests(unittest.TestCase):
    def test_the_form_asks_for_the_place_and_the_equipment_and_not_the_person(self):
        form = read(FORM)
        ids = re.findall(r'^    id: (\w+)$', form, re.M)
        self.assertEqual(['place', 'barrier', 'equipment', 'effect', 'workaround', 'facts'], ids)
        labels = ' '.join(re.findall(r'^      label: (.+)$', form, re.M)).lower()
        self.assertNotRegex(labels, r'\b(name|age|e-?mail|disability|diagnosis|employer|contact)\b')
        self.assertIn('You do not have to say who you are', form)

    def test_every_barrier_has_a_state_a_way_past_it_and_an_issue(self):
        part = read('docs/ACCESSIBILITY.md').split('## Known barriers')[1].split('\n## ')[0]
        rows = [[c.strip() for c in line.strip('|').split('|')] for line in part.splitlines() if line.startswith('| ')][1:]
        self.assertGreaterEqual(len(rows), 10)
        for row in rows:
            self.assertEqual(6, len(row), row)
            self.assertIn(row[3], STATES, row)
            self.assertTrue(all(row), row)
            self.assertRegex(row[5], r'/issues/\d+\)$', row)
            if row[3] != 'Fixed': self.assertNotEqual('–', row[4], row)

    def test_the_game_the_list_and_the_plan_point_to_the_same_form(self):
        address = 'https://github.com/02perstack/under-new-management/issues/new?template=' + Path(FORM).name
        for path in ('game/ui/barrier_report.gd', 'docs/ACCESSIBILITY.md', 'docs/ACCESS_SESSIONS.md'): self.assertIn(address, read(path), path)
        self.assertIn('ACCESSIBILITY.md#known-barriers', read('docs/ACCESS_SESSIONS.md'))

    def test_the_plan_does_not_claim_a_session(self):
        plan = read('docs/ACCESS_SESSIONS.md')
        self.assertIn('**Draft. No session has been held**', plan)
        sheet = plan.split('| Place in the game | Wanted to |')[1].split('\n\n')[0].splitlines()
        self.assertEqual(['| | | | | | |'], sheet[2:], 'the empty sheet stays empty in the repository')


if __name__ == '__main__': unittest.main()
