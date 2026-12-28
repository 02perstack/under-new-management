"""Epic #1491: the trial kit says what is true, its sums are right, and nothing in it points to a person."""
import csv, json, math, re, statistics, unittest
from pathlib import Path

from harness.trial_report import PERSONAL, headings, problems

ROOT = Path(__file__).resolve().parents[2]
KIT = ROOT / 'docs/trial'
read = lambda path: (ROOT / path).read_text(encoding='utf-8')


class TrialDocumentsTests(unittest.TestCase):
    def rows(self, name):
        with (KIT / name).open(encoding='utf-8', newline='') as f: return list(csv.DictReader(f))

    def test_people_needed(self):
        z = statistics.NormalDist().inv_cdf
        table = re.findall(r'^\| \w+ \((0\.\d)\) \| (\d+) \|$', read('docs/trial/README.md'), re.M)
        self.assertEqual(3, len(table))
        for size, people in table:
            self.assertEqual(math.ceil(2 * ((z(.975) + z(.8)) / float(size)) ** 2), int(people))
        self.assertAlmostEqual(1.1, math.sqrt(2 / 12) * (z(.975) + z(.8)), 1)

    def test_empty_sheet_has_the_described_columns_and_no_rows(self):
        header = read('docs/trial/results.csv').strip().split(',')
        self.assertEqual([], self.rows('results.csv'))
        section = read('docs/trial/README.md').split('## The results sheet')[1].split('###')[0]
        described = [c for line in section.splitlines() if line.startswith('| `') for c in re.findall(r'`(\w+)`', line.split('|')[1])]
        self.assertEqual(header, described)
        self.assertFalse({'name', 'email', 'employer'} & set(header))

    def test_invented_sheet_is_marked_and_gives_the_printed_result(self):
        rows = self.rows('results-invented.csv')
        self.assertEqual({'INVENTED'}, {r['note'] for r in rows})
        self.assertTrue(all(r['reason_left'].startswith('INVENTED') for r in rows if r['left_early'] == 'yes'))
        self.assertTrue(any(r['after_score'] == '' for r in rows), 'people who left stay in the sheet')
        for r in rows:
            if r['after_version']: self.assertEqual({'A', 'B'}, {r['before_version'], r['after_version']})
        change = {g: [int(r['after_score']) - int(r['before_score']) for r in rows if r['group'] == g and r['after_score']] for g in ('play', 'wait')}
        t95 = {9: 2.262, 10: 2.228, 11: 2.201}[min(map(len, change.values())) - 1]
        gap = statistics.mean(change['play']) - statistics.mean(change['wait'])
        margin = t95 * math.sqrt(sum(statistics.variance(v) / len(v) for v in change.values()))
        printed = re.search(r'difference of (\S+) points, and a range from (\S+) to (\S+)\.', read('docs/trial/README.md')).groups()
        self.assertEqual([f'{x:.2f}' for x in (gap, gap - margin, gap + margin)], list(printed))

    def test_both_versions_have_the_answers_of_the_key(self):
        text = read('docs/trial/practical-test.md')
        for letter, minutes, most in (('A', 240, 'Collect 60, check 30, pack 48'), ('B', 300, 'Clean 30, mend 60, pack 50')):
            part = text.split(f'## Version {letter}')[1].split('\n## ')[0]
            steps = [int(n) for n in re.findall(r'^\| .+ \| (\d+) \|$', part, re.M)]
            self.assertIn(f'which is {minutes} minutes', part)
            self.assertEqual([minutes // s for s in steps], [int(n) for n in re.findall(r'\d+', most)])
            self.assertIn(most, text)
            promised = int(re.search(r'\*\*(\d+) \w+\*\*', part)[1])
            self.assertEqual(6, promised - minutes // max(steps))
            doubled = sorted([minutes // s for s in steps if s != max(steps)] + [2 * (minutes // max(steps))])
            self.assertGreater(doubled[0], promised)
            for amount in ('$60', '$15'): self.assertIn(amount, part)

    def test_test_settings_are_not_in_the_game(self):
        for path in [*ROOT.glob('Training/**/*.json'), *ROOT.glob('game/**/*.gd')]:
            text = path.read_text(encoding='utf-8').lower()
            for word in ('museum', 'running race', 'race pack'): self.assertNotIn(word, text, path)

    def test_follow_up_cases_exist(self):
        names = {json.loads(p.read_text(encoding='utf-8')).get('name') for p in ROOT.glob('Training/*.json') if 'name' in p.read_text(encoding='utf-8')}
        section = read('docs/trial/README.md').split('## The follow-up case')[1]
        for case in ('The wrong bottleneck', 'The late kit', 'The short delivery', 'The revised ETA'):
            self.assertIn(case, section)
            self.assertIn(case, names)

    def test_report_check(self):
        template = read('docs/trial/report.md')
        self.assertEqual([], problems(template))
        self.assertIn('What failed', headings(template))
        self.assertEqual([(0, 'heading missing: What failed')], problems(template.replace('## What failed', '')))
        for bad, reason in (('ask jo@example.org', 'e-mail address'), ('call +44 20 7946 0000', 'telephone number'), ('P07 left', 'participant code')):
            self.assertEqual([reason], [r for _, r in problems(template + '\n' + bad)])
        for fine in ('2027-03-01 to 2027-03-22', 'mean 4.25 (n = 12)', 'from 0 to 100', 'range -0.41 to 2.05'):
            self.assertEqual([], problems(template + '\n' + fine), fine)

    def test_no_personal_details_and_no_claim_without_a_report(self):
        reports = [p for p in (KIT / 'reports').glob('*.md') if p.name != 'README.md']
        for report in reports: self.assertEqual([], problems(report.read_text(encoding='utf-8')), report.name)
        for page in KIT.glob('*.md'):
            for name in ('e-mail address', 'telephone number'):
                self.assertIsNone(re.search(PERSONAL[name], page.read_text(encoding='utf-8')), f'{page.name}: {name}')
        if not reports:
            self.assertIn('**None yet.**', read('docs/trial/reports/README.md'))
            self.assertIn('No trial of this game has been run', read('docs/COMPARISON.md'))

    def test_links(self):
        for page in [*KIT.rglob('*.md'), ROOT / 'docs/COMPARISON.md']:
            for target in re.findall(r'\]\((?!https?://|#)([^)#]+)', page.read_text(encoding='utf-8')):
                self.assertTrue((page.parent / target).exists(), f'{page.name}: {target}')


if __name__ == '__main__': unittest.main()
