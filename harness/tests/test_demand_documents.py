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


if __name__ == '__main__':
    unittest.main()
