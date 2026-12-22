"""HAR-010: parallel verify keeps every gate's meaning (fake suites; no Godot needed)."""
import re
import statistics
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from harness.core import ROOT, concurrency_plan, merge_evidence, read_json, record_seconds, shard_suites, validate_evidence, verify, write_json

PASS = "print('PASS')"
SUITES = {
    'a_tests.gd': PASS,
    'b_tests.gd': "import time; time.sleep(0.3); print('PASS')",
    'fail_tests.gd': "import sys; print('PASS'); sys.exit(1)",
    'error_tests.gd': "print('SCRIPT ERROR: broken'); print('PASS')",
    'marker_tests.gd': "print('started only')",
    'slow_tests.gd': "import time; time.sleep(30); print('PASS')",
    'c_tests.gd': PASS,
}
FAILING = {'fail_tests.gd', 'error_tests.gd', 'marker_tests.gd', 'slow_tests.gd'}


class ParallelVerifyTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(); self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root/'harness').mkdir()
        self.config(SUITES)

    def config(self, suites, **extra):
        self.suites = suites
        for name in suites: (self.root/name).write_text('extends SceneTree\n')
        write_json(self.root/'harness/config.json', dict(
            godot_version='4.7.2', timeout_seconds=10, suite_timeouts={'slow_tests.gd': 1},
            godot_suites=sorted(suites), completion={n: dict(pattern=r'\bPASS\b', count=1) for n in suites}, **extra))

    def run_verify(self, jobs, shard=None, path=False):
        def commands(root, config):
            return [('harness-tests', [sys.executable, '-c', "print('\\nOK')"], dict(pattern=r'\nOK\s*$', count=1)),
                    ('godot-import', [sys.executable, '-c', 'pass'], None)] + \
                   [(n, [sys.executable, '-c', self.suites[n]], config['completion'][n]) for n in config['godot_suites']]
        tools = dict(tools=dict(godot=dict(exit_code=0, output='4.7.2.stable.official')))
        with patch('harness.core.gate_commands', commands), patch('harness.core.trace_errors', return_value=[]), \
             patch('harness.core.doctor', return_value=tools):
            result = verify(self.root, 120, jobs=jobs, shard=shard)
            return result if path else read_json(result)

    def outcome(self, report):
        return {g['name']: g['passed'] for g in report['gates']}

    def test_failures_and_timeout_fail_in_parallel_and_match_serial(self):
        parallel, serial = self.run_verify(4), self.run_verify(1)
        self.assertFalse(parallel['passed']); self.assertFalse(serial['passed'])
        self.assertEqual(self.outcome(serial), self.outcome(parallel))
        self.assertEqual(FAILING, {n for n, ok in self.outcome(parallel).items() if not ok})
        slow = next(g for g in parallel['gates'] if g['name'] == 'slow_tests.gd')
        self.assertTrue(slow['timeout']); self.assertEqual(124, slow['exit_code'])
        self.assertEqual(4, parallel['jobs']); self.assertEqual(1, serial['jobs'])

    def test_report_order_is_deterministic(self):
        report = self.run_verify(4)
        self.assertEqual(['trace', 'harness-tests', 'godot-import', *sorted(SUITES)], [g['name'] for g in report['gates']])
        for gate in report['gates'][1:]:
            self.assertTrue((Path(self.root/'harness/evidence'/report['run_id']/gate['log'])).is_file())

    def test_all_passing_passes(self):
        self.config({'a_tests.gd': PASS, 'c_tests.gd': PASS})
        self.assertTrue(self.run_verify(3)['passed'])

    def test_source_change_during_parallel_run_is_caught(self):
        edit = "from pathlib import Path; Path('a_tests.gd').write_text('edited'); print('PASS')"
        self.config({'a_tests.gd': edit, 'c_tests.gd': PASS})
        report = self.run_verify(3)
        self.assertTrue(all(g['passed'] for g in report['gates']))
        self.assertFalse(report['source_unchanged']); self.assertFalse(report['passed'])

    def test_isolated_profile_per_suite(self):
        show = "import os; print(os.environ['APPDATA']); print(os.environ['TEMP']); print('PASS')"
        self.config({'a_tests.gd': show, 'c_tests.gd': show})
        report = self.run_verify(2)
        logs = {g['name']: (self.root/'harness/evidence'/report['run_id']/g['log']).read_text() for g in report['gates'][3:]}
        self.assertIn('a_tests.gd', logs['a_tests.gd']); self.assertNotIn('c_tests.gd', logs['a_tests.gd'])

    def test_conflicts_detected_and_serial_suites_run_alone(self):
        (self.root/'port_tests.gd').write_text('var s=TCPServer.new()\ns.listen(9050)\n')
        (self.root/'port2_tests.gd').write_text('var s=TCPServer.new()\ns.listen(9050)\n')
        (self.root/'write_tests.gd').write_text('var f=FileAccess.open("res://out.json", FileAccess.WRITE)\n')
        (self.root/'user_tests.gd').write_text('var f=FileAccess.open("user://out.json", FileAccess.WRITE)\n')
        config = dict(godot_suites=['port2_tests.gd', 'port_tests.gd', 'user_tests.gd', 'write_tests.gd'],
                      serial_suites={'user_tests.gd': 'owner: shares an external device'})
        plan = concurrency_plan(self.root, config)
        self.assertIn('9050', plan['port_tests.gd']); self.assertIn('port2_tests.gd', plan['port_tests.gd'])
        self.assertIn('res://out.json', plan['write_tests.gd'])
        self.assertEqual('owner: shares an external device', plan['user_tests.gd'])
        stamp = "import time,sys; print(time.time()); time.sleep(0.4); print(time.time()); print('PASS')"
        self.config({'a_tests.gd': stamp, 'b_tests.gd': stamp, 'c_tests.gd': stamp},
                    serial_suites={'b_tests.gd': 'test'})
        report = self.run_verify(3)
        self.assertEqual({'b_tests.gd': 'test'}, report['serial_suites'])
        spans = {}
        for gate in report['gates'][3:]:
            numbers = [float(x) for x in (self.root/'harness/evidence'/report['run_id']/gate['log']).read_text().split()[:2]]
            spans[gate['name']] = numbers
        for other in ('a_tests.gd', 'c_tests.gd'):
            self.assertTrue(spans['b_tests.gd'][0] >= spans[other][1] or spans['b_tests.gd'][1] <= spans[other][0])

    def test_jobs_must_be_positive(self):
        with self.assertRaises(ValueError): self.run_verify(-1)


    # CI splits verify across machines: the shards together run every gate exactly as one run would.
    def test_shards_partition_suites_and_spread_serial_ones(self):
        config = dict(godot_suites=sorted('abcdefg'), serial_suites={'a': 'x', 'b': 'x'})
        parts = [shard_suites(config, (k, 3)) for k in (1, 2, 3)]
        self.assertEqual(set('abcdefg'), set().union(*parts))
        self.assertEqual(7, sum(map(len, parts)))
        self.assertNotEqual(*[next(k for k, p in enumerate(parts) if s in p) for s in 'ab'])  # serial suites split up

    def test_recorded_seconds_balance_the_shards_and_never_drop_a_suite(self):
        config = dict(godot_suites=sorted('abcdefgh'), serial_suites={'c': 'x'})
        seconds = {'harness-tests': 5, 'a': 60, 'b': 50, 'c': 30, 'd': 20, 'gone': 900}  # e to h have no record
        parts = [shard_suites(config, (k, 3), seconds) for k in (1, 2, 3)]
        self.assertEqual(sorted('abcdefgh'), sorted(name for part in parts for name in part))
        self.assertEqual(3, len({next(k for k, p in enumerate(parts) if s in p) for s in 'abc'}))  # the long ones split up

    def test_the_real_shards_run_every_suite_once_and_are_even(self):
        config, seconds = read_json(ROOT/'harness/config.json'), read_json(ROOT/'harness/suite-seconds.json')
        shards = re.search(r'shard: \[([\d, ]+)\]', (ROOT/'.github/workflows/harness.yml').read_text(encoding='utf-8'))[1].split(',')
        n = len(shards)
        self.assertEqual(list(range(1, n+1)), [int(k) for k in shards])
        parts = [shard_suites(config, (k, n), seconds) for k in range(1, n+1)]
        self.assertEqual(config['godot_suites'], sorted(name for part in parts for name in part))
        typical = statistics.median(seconds.values())  # as shard_suites counts a new suite
        work = [sum(seconds.get(s, typical) * (2 if s in config['serial_suites'] else 1) for s in part) for part in parts]
        self.assertLess(max(work) - min(work), 0.2 * max(work))

    def test_record_seconds_averages_passed_gates_of_known_suites(self):
        gates = lambda a, b: dict(gates=[dict(name='trace', passed=True), dict(name='a_tests.gd', passed=True, seconds=a),
                                         dict(name='b_tests.gd', passed=b < 100, seconds=b), dict(name='gone', passed=True, seconds=1)])
        for name, report in (('one.json', gates(1, 4)), ('two.json', gates(3, 120))): write_json(self.root/name, report)
        path = record_seconds([self.root/'one.json', self.root/'two.json'], self.root)
        self.assertEqual({'a_tests.gd': 2, 'b_tests.gd': 4}, read_json(path))
        write_json(self.root/'none.json', dict(gates=[]))
        with self.assertRaises(ValueError): record_seconds([self.root/'none.json'], self.root)

    def test_merged_shards_validate_like_one_run(self):
        self.config({'a_tests.gd': PASS, 'b_tests.gd': PASS, 'c_tests.gd': PASS})
        tools = dict(tools=dict(godot=dict(exit_code=0, output='4.7.2.stable.official')))
        paths = [self.run_verify(2, shard=(k, 2), path=True) for k in (1, 2)]
        with patch('harness.core.source_digest', return_value=read_json(paths[0])['source_sha256']):
            merged = merge_evidence(paths, self.root)
            report = validate_evidence(merged, self.root)
        self.assertEqual(['trace', 'harness-tests', 'godot-import', 'a_tests.gd', 'b_tests.gd', 'c_tests.gd'],
                         [g['name'] for g in report['gates']])
        self.assertTrue(report['passed'])

    def test_a_failing_shard_fails_the_merge_and_missing_shards_are_refused(self):
        self.config({'a_tests.gd': PASS, 'fail_tests.gd': SUITES['fail_tests.gd']})
        paths = [self.run_verify(2, shard=(k, 2), path=True) for k in (1, 2)]
        self.assertFalse(read_json(merge_evidence(paths, self.root))['passed'])
        with self.assertRaises(ValueError): merge_evidence(paths[:1], self.root)


if __name__ == '__main__': unittest.main()
