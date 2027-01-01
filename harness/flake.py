"""How often do chosen suites fail on unchanged source? (#2159)

  python -m harness.flake [SUITE...] [--times 10] [--runner R]

Runs them ten times one after another, then ten times two at a time, each worker in its own throw-away copy.
Every run counts: nothing is repeated to turn a failure green, and the first failure of each suite is kept
with its log. The report is harness/runtime/flake/report.json. See docs/REGRESSION_EVIDENCE.md."""
from __future__ import annotations

import argparse
import os
import platform
import queue
import shutil
import subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from .core import ROOT, godot_path, now, source_digest, write_json
from .mutants import classify, disposable_copy, run

SUITES = ['warehouse_tests', 'finance_tests', 'ledger_tests', 'save_recovery_tests']
WORDS = {'missed': 'pass', 'caught': 'fail', 'invalid': 'no verdict'}


def summary(runs):
    """Per suite and way of running: how often each result came, and whether the suite is unreliable."""
    out = {}
    for item in runs:
        entry = out.setdefault(item['suite'], {'serial': {}, 'side by side': {}})
        entry[item['way']][item['result']] = entry[item['way']].get(item['result'], 0) + 1
    for entry in out.values():
        seen = set(entry['serial']) | set(entry['side by side'])
        entry['verdict'] = 'reliable' if seen == {'pass'} else 'unreliable' if 'pass' in seen else 'always fails'
    return out


def environment():
    godot = subprocess.run([godot_path(), '--version'], capture_output=True, text=True, timeout=30).stdout.strip()
    return {'source': source_digest(), 'godot': godot, 'system': platform.platform(), 'processors': os.cpu_count()}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    parser.add_argument('suites', nargs='*', default=SUITES)
    parser.add_argument('--times', type=int, default=10)
    parser.add_argument('--runner', type=Path)
    args = parser.parse_args(argv)
    folder = ROOT/'harness/runtime/flake'
    shutil.rmtree(folder, ignore_errors=True)
    copies = queue.Queue()
    for number in (1, 2): copies.put(disposable_copy(folder/f'copy{number}'))
    report = {'started': now(), 'environment': environment(), 'times': args.times, 'runs': [], 'first_failures': {}}

    def one(way, suite):
        copy = copies.get()
        try:
            started = now()
            output, seconds = run(args.runner, copy, [suite])
        finally:
            copies.put(copy)
        item = {'suite': suite, 'way': way, 'result': WORDS[classify(output, [suite])], 'seconds': seconds, 'started': started}
        print(way, suite, item['result'], seconds, flush=True)
        report['runs'].append(item)
        if item['result'] != 'pass' and suite not in report['first_failures']:
            log = folder/(suite + '.first-failure.log')
            log.write_text(output, encoding='utf-8')
            report['first_failures'][suite] = dict(item, log=log.name)
        report['summary'] = summary(report['runs'])
        write_json(folder/'report.json', report)  # kept after each run, so a stopped pilot loses nothing

    for _ in range(args.times):
        for suite in args.suites: one('serial', suite)
    with ThreadPoolExecutor(max_workers=2) as pool:
        list(pool.map(lambda suite: one('side by side', suite), args.suites * args.times))
    report['finished'] = now()
    write_json(folder/'report.json', report)
    for suite, entry in report['summary'].items(): print(suite, entry)
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
