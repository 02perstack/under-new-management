"""The quick runner may only call a suite passed when its own part of the shared log says so (no Godot needed)."""
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from harness import quick
from harness.core import write_json

LOG = """Godot Engine
QUICK BEGIN good_tests.gd
PASS: good
QUICK END 0
QUICK BEGIN bad_tests.gd
FAIL: something
QUICK END 1
QUICK BEGIN error_tests.gd
SCRIPT ERROR: broken
PASS: error
QUICK END 0
QUICK BEGIN silent_tests.gd
QUICK END 0
QUICK BEGIN stopped_tests.gd
PASS: stopped
"""
NAMES = ['bad_tests.gd', 'error_tests.gd', 'good_tests.gd', 'silent_tests.gd', 'stopped_tests.gd']


class QuickTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(); self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root/'tests').mkdir(); (self.root/'harness').mkdir()
        (self.root/'tests/test_case.gd').write_text('extends SceneTree\n## Sets cash the way\nfunc check() -> void: pass\n')
        for name in NAMES: (self.root/'tests'/name).write_text(quick.SHARED + '\nfunc run() -> void: quit()\n')
        (self.root/'tests/own_tests.gd').write_text('extends SceneTree\n')
        self.config = dict(timeout_seconds=9, godot_suites=NAMES + ['own_tests.gd'], serial_suites={'silent_tests.gd': 'alone'},
                           completion={n: dict(pattern='PASS: ' + n.split('_')[0], count=1) for n in NAMES + ['own_tests.gd']})
        write_json(self.root/'harness/config.json', self.config)

    def test_only_a_suite_with_its_own_pass_and_a_clean_end_passes(self):
        found = quick.split_log(LOG)
        self.assertEqual(NAMES, sorted(found))
        self.assertEqual(['good_tests.gd'], [n for n, (code, text) in found.items() if quick.judge(code, text, self.config['completion'][n])])

    def test_every_suite_that_did_not_pass_together_runs_alone(self):
        with patch('harness.quick.run_shared', return_value={'good_tests.gd'}), patch('harness.quick.run_suites', return_value=False) as alone:
            self.assertFalse(quick.quick(NAMES + ['own'], root=self.root))
        self.assertEqual(['bad_tests.gd', 'error_tests.gd', 'own_tests.gd', 'silent_tests.gd', 'stopped_tests.gd'], alone.call_args[0][0])
        copies = {p.name for p in (self.root/quick.RUNTIME/'suites').iterdir()}
        self.assertEqual({'case.gd', 'good_tests.gd', 'bad_tests.gd', 'error_tests.gd', 'stopped_tests.gd'}, copies)  # own process, serial: never shared

    def test_what_any_suite_left_behind_at_exit_is_said(self):
        # Godot says it when it ends, after the last suite: the one that did it looked passed (room_look_tests.gd, 2027-01-01).
        log = 'QUICK BEGIN good_tests.gd\nPASS: good\nQUICK END 0\nQUICK BEGIN bad_tests.gd\nPASS: bad\nQUICK END 0\n'
        for left in ('', "ERROR: 1 RID allocations of type 'X' were leaked at exit.\n"):
            done = subprocess.CompletedProcess([], 0, (log + left).encode())
            with patch('harness.quick.subprocess.run', return_value=done), patch('harness.quick.godot_path', return_value='godot'), patch('builtins.print') as said:
                (self.root/quick.RUNTIME).mkdir(parents=True, exist_ok=True)
                quick.run_shared(['good_tests.gd', 'bad_tests.gd'], 0, self.config, self.root)
            self.assertEqual(bool(left), 'good_tests.gd, bad_tests.gd' in str(said.call_args))

    def test_an_unknown_suite_is_refused(self):
        with self.assertRaises(ValueError): quick.quick(['nothing'], root=self.root)


if __name__ == '__main__': unittest.main()
