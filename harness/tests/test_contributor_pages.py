"""Epic #1514: the pages for contributors are short, true and lead somewhere, and promise nothing that nobody approved."""
import io, re, sys, tempfile, unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest.mock import patch

from harness.core import run_suites, trace_errors, write_json
from harness.trial_report import PERSONAL

ROOT = Path(__file__).resolve().parents[2]
read = lambda path: (ROOT / path).read_text(encoding='utf-8')


class ContributorPagesTests(unittest.TestCase):
    PAGES = ['CONTRIBUTING.md', 'docs/CONTRIBUTOR_RULES.md', 'docs/trial/first-change.md', 'docs/SHARED_CASES.md', 'docs/WRITING_TOGETHER.md', 'docs/trial/unfinished-work.md']

    def test_first_page_is_one_page(self):
        page = read('CONTRIBUTING.md')
        self.assertLess(len(page.split()), 550)
        for word in ('Cairn', 'ACC-', 'requirements.json', 'Conventional Commits', '.uid'): self.assertNotIn(word, page)
        for step in ('Edit this file', 'pull request', 'python -m harness trace', 'python -m harness suite', 'When a check is red'): self.assertIn(step, page)

    def test_longer_rules_moved_and_were_not_lost(self):
        rules = read('docs/CONTRIBUTOR_RULES.md')
        for part in ('Code rules', 'Commit messages', 'Where things are', 'Words on screen', 'Planning with Cairn', 'Looking after the project'):
            self.assertRegex(rules, rf'(?m)^###? {part}$')
        for rule in ('site placement', 'localization_es.gd', 'NOT_SCENARIOS', 'status:waiting-person', 'game/ui/nodes.gd'): self.assertIn(rule, rules)
        self.assertIn('docs/CONTRIBUTOR_RULES.md', read('CONTRIBUTING.md'))

    def test_links(self):
        for page in self.PAGES:
            for link in re.findall(r'\]\(([^)\s]+)\)', read(page)):
                if link.startswith('http'): continue
                name, _, anchor = link.partition('#')
                target = (ROOT / page).parent / name if name else ROOT / page
                self.assertTrue(target.exists(), f'{page}: {link}')
                if anchor:
                    heads = [re.sub(r'[^\w -]', '', h).lower().replace(' ', '-') for h in re.findall(r'(?m)^#+ (.+)$', target.read_text(encoding='utf-8'))]
                    self.assertIn(anchor, heads, f'{page}: {link}')

    def test_commands_on_the_first_page_exist(self):
        for name in re.findall(r'python -m harness suite (\w+)', read('CONTRIBUTING.md')): self.assertTrue((ROOT / f'tests/{name}_tests.gd').is_file(), name)


class PeoplePagesTests(unittest.TestCase):
    """#1709 and #1716 wait for people: the pages prepare the work and say that it has not happened."""

    def test_nothing_is_claimed_that_did_not_happen(self):
        for page, words in (('docs/WRITING_TOGETHER.md', ('Draft. It was written without any of the people it speaks about', 'no case has been made with it yet', 'not legal advice', 'The project has not decided whether it can pay anybody')),
                            ('docs/trial/unfinished-work.md', ('Nobody has been invited and no showing has been held', 'for the owner of the project to decide', '**None yet.**')),
                            ('docs/SHARED_CASES.md', ('nobody has agreed to them yet', 'takes no cases from outside the project', 'not legal advice'))):
            for word in words: self.assertIn(word, read(page), page)
            for name in ('e-mail address', 'telephone number'): self.assertIsNone(re.search(PERSONAL[name], read(page)), f'{page}: {name}')

    def test_credit_and_consent_come_before_the_writing(self):
        page = read('docs/WRITING_TOGETHER.md')
        self.assertLess(page.index('agree credit and consent first'), page.index('## Write it together'))
        sheet = page.split('agree credit and consent first')[1].split('\n## ')[0]
        for question in ('How I want to be named', '**not at all**', 'The exact words', 'must not appear', 'take back my part', 'for how many hours', 'What I get for it'): self.assertIn(question, sheet)
        for page in ('docs/WRITING_TOGETHER.md', 'docs/trial/unfinished-work.md'): self.assertIn('Never commit a filled sheet', read(page))


class ChecksExplainTests(unittest.TestCase):
    """A newcomer meets a red check before any rule, so the message says what to do."""

    def setUp(self):
        temp = tempfile.TemporaryDirectory(); self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        (self.root / 'harness').mkdir(); (self.root / 'tests').mkdir(); (self.root / '.godot/imported').mkdir(parents=True)
        for name in ('good', 'bad'): (self.root / f'tests/{name}_tests.gd').write_text('x')
        self.config = dict(godot_version='4.7.2', timeout_seconds=20, godot_suites=['bad_tests.gd', 'good_tests.gd'],
                           completion={n + '_tests.gd': dict(pattern=r'\bPASS\b', count=1) for n in ('good', 'bad')})
        self.save()
        write_json(self.root / 'harness/requirements.json', [])

    def save(self): write_json(self.root / 'harness/config.json', self.config)

    def test_trace_names_the_file_and_the_remedy(self):
        self.assertEqual([], trace_errors(self.root))
        (self.root / 'tests/new_tests.gd').write_text('x')
        found = trace_errors(self.root)
        self.assertEqual(2, len(found))
        for key, line in zip(('godot_suites', 'completion'), found):
            self.assertTrue(line.startswith('new_tests.gd: ')); self.assertIn(f'Add it to "{key}" in harness/config.json', line)
        (self.root / 'tests/new_tests.gd').unlink(); (self.root / 'tests/good_tests.gd').unlink()
        self.assertTrue(all(line.startswith('good_tests.gd: ') and 'does not exist' in line for line in trace_errors(self.root)))
        (self.root / 'tests/good_tests.gd').write_text('x')
        self.config['godot_suites'].reverse(); self.save()
        self.assertIn('alphabetical', trace_errors(self.root)[0])

    def test_rows_name_the_missing_file(self):
        row = dict(id='ACC-1', description='d', acceptance='a', release='v1', owner='o', status='open', next_action='n', sources=['gone.gd'], tests=[], dependencies=[])
        write_json(self.root / 'harness/requirements.json', [row, dict(row, sources=[], owner='')])
        found = ' '.join(trace_errors(self.root))
        for part in ('names gone.gd', 'next free ACC- number', 'needs a text for "owner"'): self.assertIn(part, found)

    def run_one(self, *names):
        programs = {'good_tests.gd': "print('PASS: fine')", 'bad_tests.gd': "import sys; print('noise'); print('FAIL: the label is cut off'); sys.exit(1)"}
        commands = lambda root, config: [('godot-import', [sys.executable, '-c', 'raise SystemExit(3)'], None)] + \
            [(n, [sys.executable, '-c', programs[n]], config['completion'][n]) for n in config['godot_suites']]
        out = io.StringIO()
        with patch('harness.core.gate_commands', commands), redirect_stdout(out): good = run_suites(names, self.root)
        return good, out.getvalue()

    def test_one_suite_runs_and_a_failure_says_why(self):
        self.assertEqual((True, 'good_tests.gd PASS\n'), self.run_one('good'))
        good, said = self.run_one('bad_tests.gd', 'good')
        self.assertFalse(good)
        self.assertIn('FAIL: the label is cut off', said); self.assertNotIn('noise', said); self.assertIn('good_tests.gd PASS', said)
        with self.assertRaisesRegex(ValueError, 'files in tests/'): self.run_one('nothing')

    def test_a_profile_that_stays_is_said(self):
        (self.root / 'harness/runtime/suites/good_tests.gd').mkdir(parents=True)
        self.assertEqual((True, 'good_tests.gd PASS\n'), self.run_one('good'))
        (self.root / 'harness/runtime/suites/good_tests.gd').mkdir(parents=True, exist_ok=True)
        with patch('harness.core.shutil.rmtree'): said = self.run_one('good')[1]  # as when another program holds a file open
        self.assertIn('good_tests.gd: the profile of the last run could not be removed', said)

    def test_missing_engine_is_said(self):
        with patch('harness.core.godot_path', return_value=str(self.root / 'no-such-program')), redirect_stdout(io.StringIO()):
            with self.assertRaisesRegex(ValueError, 'Install Godot 4.7.2'): run_suites(['good'], self.root)


if __name__ == '__main__': unittest.main()
