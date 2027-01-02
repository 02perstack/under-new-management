import json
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

    def test_scripts_hold_no_double_encoded_text(self):
        # UTF-8 read as Windows-1252 and saved again turns '·' into 'Â·' and '…' into 'â€¦'; players see the garbage.
        garbled = re.compile('Ã.|Â[· -¿]|â€')
        bad = [p.relative_to(ROOT).as_posix() for p in sorted(ROOT.glob('game/**/*.gd'))
               if garbled.search(p.read_text(encoding='utf-8'))]
        # JSON may escape the garbage as \u sequences, so check the decoded requirement text.
        bad += [r['id'] for r in read_json(ROOT/'harness/requirements.json') if garbled.search(json.dumps(r, ensure_ascii=False))]
        self.assertEqual([], bad)

    def test_status_groups_are_not_rewritten_by_hand(self):
        # E2: a list equal to an order_status.gd group must use the group, so a new status is added once.
        source = (ROOT/'game/sim/order_status.gd').read_text(encoding='utf-8')
        groups = {}
        for name, body in re.findall(r'^const (\w+)=(.*)$', source, re.M):
            groups[name] = set().union(*[groups[ref] for ref in re.findall(r'([A-Z_]+)', body) if ref in groups], re.findall(r'"([^"]+)"', body))
        sets = [frozenset(v) for v in groups.values()]
        bad = [f'{p.relative_to(ROOT).as_posix()}: {m}' for p in sorted(ROOT.glob('game/**/*.gd')) if p.name != 'order_status.gd'
               for m in re.findall(r'\[("[^"\]]+"(?:\s*,\s*"[^"\]]+")+)\]', p.read_text(encoding='utf-8'))
               if frozenset(re.findall(r'"([^"]+)"', m)) in sets]
        self.assertEqual([], bad)

    def test_every_report_screen_has_a_way_in(self):
        # A screen only its own links reopen is unreachable in the game.
        text = (ROOT / 'game/ui/report_dialogs.gd').read_text(encoding='utf-8')
        blocks = re.split(r'(?m)^(?=(?:static )?func )', text)
        others = ''.join(p.read_text(encoding='utf-8') for p in ROOT.glob('game/**/*.gd') if p.name != 'report_dialogs.gd')
        bad = []
        for block in blocks:
            found = re.match(r'func (show_\w+)', block)
            if not found: continue
            name = re.compile(rf'\b{found.group(1)}\b')
            if not name.search(others) and not any(name.search(b) for b in blocks if b is not block): bad.append(found.group(1))
        self.assertEqual([], bad)

    def test_ui_does_not_write_simulation_state(self):
        # E4: panels change state through simulation methods, so each write sits beside its rule.
        direct = re.compile(r'model\.s(?:\.\w+|\[[^\]]*\])+\s*(?:=[^=]|\+=|-=)|model\.s(?:\.\w+)+\.(?:append|erase|clear|push_back|remove_at|merge)\(')
        alias = re.compile(r'var (\w+)(?:: *\w+)? *:?= *(?:main\.|game\.|host\.)?model\.s(?:\.\w+|\[[^\]]*\])*\s*$')
        bad = []
        for path in sorted([*ROOT.glob('game/ui/*.gd'), *ROOT.glob('game/planner/*.gd')]):
            lines = path.read_text(encoding='utf-8').split('\n')
            for i, line in enumerate(lines):
                if direct.search(line): bad.append(f'{path.name}:{i+1}')
                found = alias.search(line)
                if not found: continue
                name, indent = found.group(1), len(line) - len(line.lstrip('\t'))
                write = re.compile(rf'\b{name}(?:\.\w+|\[[^\]]*\])+\s*(?:=[^=]|\+=|-=)|\b{name}(?:\.\w+)*\.(?:append|erase|clear|push_back|remove_at|merge)\(')
                for j in range(i + 1, len(lines)):
                    later = lines[j]
                    if later.strip() and len(later) - len(later.lstrip('\t')) < indent: break
                    if write.search(later): bad.append(f'{path.name}:{j+1}')
        self.assertEqual([], bad)

    def test_completion_patterns_hold_no_control_characters(self):
        # "\bPASS\b" in JSON is a backspace, not a word boundary; the suite then never counts as complete.
        patterns = read_json(ROOT/'harness/config.json')['completion']
        self.assertEqual([], [name for name, rule in patterns.items() if re.search('[\x00-\x1f]', rule['pattern'])])
        # The same slip in a script or test leaves an invisible character that changes what the code means.
        files = [*ROOT.glob('game/**/*.gd'), *ROOT.glob('tests/*.gd'), *ROOT.glob('harness/**/*.py')]
        self.assertEqual([], [p.relative_to(ROOT).as_posix() for p in files
                              if re.search('[\x00-\x08\x0b\x0c\x0e-\x1f]', p.read_text(encoding='utf-8'))])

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


    def test_every_question_has_a_title(self):
        """Without one Godot writes its own English title over the question, in Spanish too."""
        found = []
        for path in sorted((ROOT/'game').rglob('*.gd')):
            lines = path.read_text(encoding='utf-8').splitlines()
            for number, line in enumerate(lines):
                made = re.search(r'(\w+)(?:: ?\w+)?\s*:?=\s*(?:Confirmation|Accept)Dialog\.new\(\)', line)
                if made and not re.search(rf'\b{made[1]}\.title\b', '\n'.join(lines[number:number + 45])): found.append(f'{path.name}:{number + 1}')
        self.assertEqual([], found)

    def test_simulation_never_imports_screens(self):
        """game/sim holds the rules; only text lookups may come from game/ui."""
        allowed = {'res://game/ui/localization.gd'}
        found = []
        for path in sorted((ROOT/'game/sim').glob('*.gd')):
            for target in re.findall(r'(?:preload|extends)\s*\(?"(res://game/(?:ui|render|audio|planner)/[^"]+)"', path.read_text(encoding='utf-8')):
                if target not in allowed: found.append(f'{path.name} -> {target}')
        self.assertEqual([], found)

    def test_the_terminal_and_the_factory_stay_apart(self):
        """#1849: the terminal is a second simulation, allowed only because neither of the two knows the other."""
        helpers = {'res://game/sim/draws.gd'}  # plain helpers without factory state
        def strangers(text):
            # Every text that is loaded or extended counts, so a path beside the file or without res:// is no way around.
            loaded = re.findall(r'(?:\bpreload|\bload|\.load|\bload_threaded_request)\s*\(\s*([^)]*)\)|^\s*(?:class_name\s+\w+\s+)?extends\s+(["\'][^"\']*["\'])', text, re.M)
            targets = [(a or b).strip().strip('"\'') for a, b in loaded] + re.findall(r'(?:res|uid)://[^"\'\s]*', text)
            return [t for t in dict.fromkeys(targets) if t not in helpers and not re.fullmatch(r'res://game/sim/terminal/\w+\.gd', t)]
        terminal_uids = {path.read_text(encoding='utf-8').strip() for path in (ROOT/'game/sim/terminal').glob('*.uid')}
        def names_terminal(text):
            return 'sim/terminal' in text or any(t.startswith('terminal/') or t in terminal_uids for t in strangers(text))
        self.assertEqual(['../market.gd', 'market.gd', 'path', '../simulation.gd'], strangers(
            'extends "../simulation.gd"\nvar a=preload("../market.gd")\nvar b=load(\'market.gd\')\nvar c=ResourceLoader.load(path)')[1:] + ['../simulation.gd'])
        self.assertTrue(terminal_uids and all(names_terminal(f'load("{t}")') for t in ['terminal/yard.gd', 'res://game/sim/terminal/yard.gd', *terminal_uids]))
        self.assertFalse(names_terminal('load("res://game/sim/draws.gd")'))
        self.assertEqual(['res://game/sim/simulation.gd', 'res://game/ui/localization.gd', 'uid://abc'], strangers(
            'preload("res://game/sim/simulation.gd") load(\'res://game/ui/localization.gd\') load("uid://abc") '
            'preload("res://game/sim/draws.gd") preload("res://game/sim/terminal/events.gd")'))
        found = [f'{path.name} -> {target}' for path in sorted((ROOT/'game/sim/terminal').rglob('*.gd'))
                 for target in strangers(path.read_text(encoding='utf-8'))]
        found += [f'{path.name} -> the terminal' for path in sorted((ROOT/'game/sim').glob('*.gd'))
                  if names_terminal(path.read_text(encoding='utf-8'))]
        self.assertEqual([], found)

if __name__ == '__main__': unittest.main()
