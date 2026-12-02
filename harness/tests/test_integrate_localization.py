"""integrate.py resolves localization_es.gd conflicts only when both sides purely add lines (build 15C)."""
import subprocess
import tempfile
import unittest
from pathlib import Path

from harness import integrate

BASE = 'const PRODUCTION={\n\t"One":"Uno",\n\t"Two":"Dos",\n\t# Build 14C\n\t"Selected.":"Seleccionado.",\n}\n'


def sh(repo, *args):
    r = subprocess.run(['git', '-c', 'user.name=t', '-c', 'user.email=t@t'] + list(args), cwd=repo, capture_output=True, text=True)
    assert r.returncode == 0, r.stderr
    return r.stdout


def put(repo, name, text):
    (Path(repo) / name).write_text(text, encoding='utf-8', newline='')


def get(repo, name):
    return (Path(repo) / name).read_bytes().decode('utf-8')


class AddOnlyLocalizationTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.repo = Path(self.tmp.name)
        sh(self.repo, 'init', '-b', 'main')
        put(self.repo, 'localization_es.gd', BASE)
        put(self.repo, 'project.godot', 'config/version="build14-dev"\n')
        sh(self.repo, 'add', '-A'); sh(self.repo, 'commit', '-m', 'base')

    def tearDown(self):
        self.tmp.cleanup()

    def branch(self, name, text):
        sh(self.repo, 'checkout', '-b', name, 'main')
        put(self.repo, 'localization_es.gd', text)
        sh(self.repo, 'add', '-A'); sh(self.repo, 'commit', '-m', name)
        sh(self.repo, 'checkout', 'main')

    def integrate(self, branches):
        return integrate.integrate(self.repo, branches, trace=False, log=lambda *_: None)

    def clean(self):
        self.assertEqual(sh(self.repo, 'status', '--porcelain').strip(), '')
        self.assertFalse((self.repo / '.git' / 'MERGE_HEAD').exists())

    def test_both_sides_add_only_keeps_ours_then_theirs(self):
        self.branch('a', BASE.replace('}\n', '\t# Build 15A\n\t"Alpha":"Alfa",\n}\n'))
        self.branch('b', BASE.replace('}\n', '\t# Build 15B\n\t"Beta":"Beta",\n\t"Gamma":"Gamma",\n}\n'))
        self.integrate(['a', 'b'])
        self.assertEqual(get(self.repo, 'localization_es.gd'),
                         BASE.replace('}\n', '\t# Build 15A\n\t"Alpha":"Alfa",\n\t# Build 15B\n\t"Beta":"Beta",\n\t"Gamma":"Gamma",\n}\n'))
        self.clean()
        self.assertIn('add-only union: localization_es.gd', sh(self.repo, 'log', '-1', '--format=%s', '--first-parent'))
        self.assertEqual(sh(self.repo, 'log', '-1', '--format=%P', '--first-parent').split().__len__(), 2)

    def test_an_added_key_both_sides_wrote_is_not_duplicated(self):
        self.branch('a', BASE.replace('}\n', '\t"Shared":"Compartido",\n\t"Alpha":"Alfa",\n}\n'))
        self.branch('b', BASE.replace('}\n', '\t"Shared":"Compartido",\n\t"Beta":"Beta",\n}\n'))
        self.integrate(['a', 'b'])
        text = get(self.repo, 'localization_es.gd')
        self.assertEqual(text.count('"Shared"'), 1)
        self.assertLess(text.index('"Alpha"'), text.index('"Beta"'))

    def refuses(self, theirs):
        """Ours adds a line after the last entry; `theirs` touches that entry, so git conflicts on one hunk."""
        selected = '\t"Selected.":"Seleccionado.",\n'
        self.branch('a', BASE.replace(selected, selected + '\t"Alpha":"Alfa",\n'))
        self.branch('b', theirs)
        self.integrate(['a'])
        head = sh(self.repo, 'rev-parse', 'HEAD')
        with self.assertRaises(integrate.Conflict) as caught:
            self.integrate(['b'])
        self.assertIn('not add-only', str(caught.exception))
        self.assertEqual(sh(self.repo, 'rev-parse', 'HEAD'), head)
        self.clean()
        self.assertIn('"Alpha"', get(self.repo, 'localization_es.gd'))

    def test_a_modified_line_aborts_and_leaves_the_repository_clean(self):
        self.refuses(BASE.replace('"Seleccionado."', '"Elegido."'))

    def test_a_deleted_line_aborts_and_leaves_the_repository_clean(self):
        self.refuses(BASE.replace('\t"Selected.":"Seleccionado.",\n', '\t"Beta":"Beta",\n'))

    def test_a_conflict_in_another_text_file_still_aborts(self):
        put(self.repo, 'src.txt', 'base\n')
        sh(self.repo, 'add', '-A'); sh(self.repo, 'commit', '-m', 'src')
        for name in ('x', 'y'):
            sh(self.repo, 'checkout', '-b', name, 'main')
            put(self.repo, 'src.txt', name + '\n')
            sh(self.repo, 'commit', '-qam', name)
            sh(self.repo, 'checkout', 'main')
        self.integrate(['x'])
        with self.assertRaises(integrate.Conflict):
            self.integrate(['y'])
        self.clean()

    def test_merge_hunk_pairs_gaps_around_shared_lines(self):
        base = ['m\n', 'k\n']
        merged = integrate.merge_hunk(base, ['A\n', 'm\n', 'k\n', 'C\n'], ['m\n', 'B\n', 'k\n'])
        self.assertEqual(merged, ['A\n', 'm\n', 'B\n', 'k\n', 'C\n'])
        self.assertEqual(integrate.merge_hunk([], ['x\n'], ['y\n']), ['x\n', 'y\n'])
        self.assertIsNone(integrate.merge_hunk(base, ['m\n'], ['m\n', 'k\n']))
        self.assertIsNone(integrate.merge_hunk(base, ['m\n', 'k2\n'], ['m\n', 'k\n']))


if __name__ == '__main__':
    unittest.main()
