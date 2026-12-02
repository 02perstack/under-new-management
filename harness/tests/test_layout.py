import re
import tempfile
import unittest
from pathlib import Path

from harness.core import ROOT, locate, read_json, relative_source, suite_names

MAX_ROOT_FILES = 20


class LayoutTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(); self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        for name in ('game/sim/simulation.gd', 'tests/one_tests.gd', 'docs/DEPLOY.md'):
            (self.root/name).parent.mkdir(parents=True, exist_ok=True); (self.root/name).write_text('x')

    def test_bare_names_written_before_the_folders_still_resolve(self):
        self.assertEqual('game/sim/simulation.gd', relative_source(self.root, 'simulation.gd'))
        self.assertEqual('docs/DEPLOY.md', relative_source(self.root, 'DEPLOY.md'))
        self.assertEqual(['one_tests.gd'], suite_names(self.root))

    def test_missing_and_escaping_names_are_not_invented(self):
        self.assertFalse(locate(self.root, 'absent.gd').exists())
        self.assertFalse(locate(self.root, 'other/simulation.gd').exists())
        with self.assertRaises(ValueError): locate(self.root, '../outside.gd')

    def test_a_name_in_two_folders_is_refused(self):
        (self.root/'tests/simulation.gd').write_text('y')
        with self.assertRaises(ValueError): locate(self.root, 'simulation.gd')

    def test_project_layout_stays_tidy(self):
        files = [p.name for p in ROOT.iterdir() if p.is_file() and not p.name.startswith('preview.png')]
        self.assertLessEqual(len(files), MAX_ROOT_FILES, sorted(files))
        self.assertEqual([], [n for n in files if n.endswith(('.gd', '.uid'))])
        names = [p.name for p in list((ROOT/'game').rglob('*.gd')) + list((ROOT/'tests').rglob('*.gd'))]
        self.assertEqual(len(names), len(set(names)), 'script names stay unique')
        self.assertEqual(read_json(ROOT/'harness/config.json')['godot_suites'], suite_names(ROOT))


    def test_simulation_never_imports_screens(self):
        """game/sim holds the rules; only text lookups may come from game/ui."""
        allowed = {'res://game/ui/localization.gd'}
        found = []
        for path in sorted((ROOT/'game/sim').glob('*.gd')):
            for target in re.findall(r'(?:preload|extends)\s*\(?"(res://game/(?:ui|render|audio|planner)/[^"]+)"', path.read_text(encoding='utf-8')):
                if target not in allowed: found.append(f'{path.name} -> {target}')
        self.assertEqual([], found)

if __name__ == '__main__': unittest.main()
