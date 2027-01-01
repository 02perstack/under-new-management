"""Epic #262: the demand pages ask before they show, invent nobody and leave what needs people empty."""
import csv, re, unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
read = lambda path: (ROOT / path).read_text(encoding='utf-8')


class DemandDocumentsTests(unittest.TestCase):
    def test_discovery_materials_are_checked_and_unfilled(self):
        page = read('docs/demand/README.md')
        for need in ('colleges', 'plants', 'trainers', 'hopes the idea is wrong', 'Channel the owner has authorised: none', 'Nobody has been interviewed'):
            self.assertIn(need, page)
        for sheet in (ROOT / 'docs/demand').glob('*.csv'):
            with sheet.open(encoding='utf-8', newline='') as handle:
                self.assertEqual(len(list(csv.reader(handle))), 1, f'{sheet.name} holds more than its heading row')

    def test_announcement_answers_ten_hard_questions_for_one_customer(self):
        page = read('docs/demand/launch-announcement.md')
        self.assertIn('Draft, not published', page)
        self.assertIn('**Written for one customer:**', page)
        self.assertEqual(re.findall(r'^### (\d+)\. .+\?$', page, re.M), [str(n) for n in range(1, 11)])
        self.assertIn('## Open work this page does not need', page)
        self.assertNotRegex(page, r'(?m)^>')  # no quotation: there is nobody to quote

    def test_three_failures_have_a_source_a_real_lesson_and_marked_evidence(self):
        page = read('docs/demand/costly-failures.md')
        rows = [line for line in page.splitlines() if re.match(r'\| [ABC] \|', line)]
        self.assertEqual(len(rows), 3)
        for row in rows:
            source = re.search(r'\((https://www\.(?:hse\.gov\.uk|osha\.gov)/[^)]+)\)', row).group(1)
            lesson = ROOT / 'docs/demand' / re.search(r'\((\.\./\.\./Training/modules/[^)]+\.json)\)', row).group(1)
            self.assertIn(source, lesson.read_text(encoding='utf-8'), 'the lesson records the same source')
            self.assertIn('**None yet**', row)

    def test_full_cost_is_an_estimate_that_adds_up_and_is_not_yet_timed(self):
        page = read('docs/demand/full-cost.md')
        rows = re.findall(r'^\| [^|]+ \| (Organiser|Learner) \| ([\d.]+) \| ([\d.]+) \| [^|]+ \| *\|$', page, re.M)
        self.assertGreaterEqual(len(rows), 6, 'each part has an estimate and an empty measured cell')
        total = {who: [sum(float(r[i]) for r in rows if r[0] == who) for i in (1, 2)] for who in ('Organiser', 'Learner')}
        low, high = (total['Organiser'][i] + 4 * total['Learner'][i] for i in (0, 1))
        self.assertIn(f'**{low:g} to {high:g} person-hours**', page)
        self.assertIn('estimate', page)
        self.assertIn('## What stops to make room', page)
        self.assertIn('(demand/full-cost.md)', read('docs/INTRO_SESSION.md'))

    def test_return_diary_decides_what_counts_before_it_starts(self):
        page = read('docs/demand/return-diary.md')
        for need in ('## Consent', 'one volunteer', '## What counts as a real return', 'Decided before', '## The diary', 'Why I stopped', 'What I would miss', 'Nobody has volunteered'):
            self.assertIn(need, page)
        diary = page.split('## The diary')[1].split('##')[0]
        self.assertEqual([line for line in diary.splitlines() if line.startswith('|')][2:], ['| | | | | | | |'] * 3)

    def test_who_should_not_use_it_is_linked_beside_the_download(self):
        page = read('docs/WHO_IT_IS_NOT_FOR.md')
        for need in ('not a certificate', 'engineering course', 'combat training', 'proof of calm in danger', '## Who gains most', '## Use something else'):
            self.assertIn(need, page)
        self.assertIn('(docs/WHO_IT_IS_NOT_FOR.md)', read('README.md').split('## One decision')[0])
        self.assertIn('(WHO_IT_IS_NOT_FOR.md)', read('docs/LAUNCH_GUIDE.md').split('## Web build')[0])


if __name__ == '__main__':
    unittest.main()
