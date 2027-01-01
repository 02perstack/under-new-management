"""Six known mistakes, one at a time, in a throw-away copy of the project (#2155).

  python -m harness.mutants                      every mistake, with ``python -m harness suite``
  python -m harness.mutants NAME... --runner R   some of them; R is a program called as ``python R COPY suite SUITE...``

Nothing in the project itself is changed, and a mistake is never committed. See docs/REGRESSION_EVIDENCE.md."""
from __future__ import annotations

import argparse
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

from .core import ROOT

SIM = 'game/sim/simulation.gd'
# name: (what goes wrong, file, text that must occur exactly once, replacement, suites that should notice)
MUTANTS = {
    'receipt-posting': ('a checked-in delivery posts no write-off for the units that are in no lot', SIM,
                        'write_off_receipt_gap(delivery,[receipt.available_lot,receipt.held_lot])', 'pass',
                        ['receiving_tests', 'inventory_posting_tests']),
    'hold-guard': ('a job with material on hold may start', SIM,
                   ' or not held_material_lots(job).is_empty(): continue', ': continue',
                   ['quality_gates_tests', 'warehouse_tests', 'proof_logistics_tests']),
    'double-shipment': ('a delivered order can be delivered and invoiced again', SIM,
                        'if job.status=="Delivered": return', 'pass',
                        ['finance_tests', 'ledger_tests']),
    'ledger-amount': ('every posted amount with parts of a cent is one cent too high', 'game/sim/ledger.gd',
                      'roundi(amount*100.0*MICRO)', 'roundi((amount*100.0+1.0)*MICRO)',
                      ['ledger_tests', 'finance_tests']),
    'ghost-isolation': ('a Ghost shares its records with the live business', SIM,
                        'other.s = s.duplicate(true)', 'other.s = s.duplicate()',
                        ['ghost_isolation_tests']),
    'save-validation': ('a loaded save skips the check of its job records', 'game/sim/save_validation.gd',
                        'if not valid_jobs(state): return "Job records are invalid."', 'pass',
                        ['save_integrity_tests', 'save_recovery_tests']),
}


def disposable_copy(destination):
    """A fresh copy of the project, with its import cache and without history, profiles or evidence.
    The cache is large and no mistake is ever made in it, so it is hard linked where the disk allows.
    What is at the destination is deleted first, so nothing outside harness/runtime is accepted."""
    def take(source, target):
        if '.godot' in Path(source).parts:
            try: return os.link(source, target)
            except OSError: pass
        shutil.copy2(source, target)
    runtime, destination = (ROOT/'harness/runtime').resolve(), Path(destination).resolve()
    if runtime not in destination.parents: raise ValueError(f'A throw-away copy belongs below {runtime}, not at {destination}')
    shutil.rmtree(destination, ignore_errors=True)
    shutil.copytree(ROOT, destination, ignore=shutil.ignore_patterns('.git', 'runtime', '__pycache__', 'evidence', 'state'), copy_function=take)
    (destination/'harness/runtime').mkdir(parents=True)
    return destination


def suite_command(runner, copy, suites):
    return [sys.executable, str(runner), str(copy), 'suite', *suites] if runner else [sys.executable, '-m', 'harness', 'suite', *suites]


def classify(output, suites):
    """caught, missed or invalid. A script that does not parse, or a suite without a verdict, proves nothing."""
    if 'Parse Error' in output: return 'invalid'
    verdicts = dict(re.findall(r'^(\w+)_tests(?:\.gd)? (PASS|FAIL)\s*$', output, re.M))
    if set(verdicts) != {s.removesuffix('_tests') for s in suites}: return 'invalid'
    if 'FAIL' not in verdicts.values(): return 'missed'
    # A failed suite that printed no failed check and no script error timed out or died.
    return 'caught' if re.search(r'^(?:FAIL: |SCRIPT ERROR|ERROR:)|Assertion failed|\b[1-9]\d* failures?\.', output, re.M) else 'invalid'


def run(runner, copy, suites):
    """(caught, missed or invalid; the output; seconds)"""
    # A runner may print only the end; godot.py keeps everything in the copy's last.log.
    log = copy/'harness/runtime/last.log'
    # Some suites print their failed checks only into their own log, without a prefix.
    logs = [copy/'harness/runtime/suites'/(s + '.gd.log') for s in suites]
    for old in (log, *logs): old.unlink(missing_ok=True)  # or a run that never starts is given the result of the one before
    start = time.monotonic()
    try:
        proc = subprocess.run(suite_command(runner, copy, suites), cwd=copy, capture_output=True, timeout=1500)
        output = (log.read_bytes() if runner and log.is_file() else proc.stdout + proc.stderr)
        output = b'\n'.join([output, *(p.read_bytes() for p in logs if p.is_file())]).decode('utf-8', 'replace').replace('\r\n', '\n')
        result = classify(output, suites)
        if result == 'missed' and proc.returncode: result = 'invalid'  # every suite passed, yet the run ended with an error
    except subprocess.TimeoutExpired as exc:
        output, result = (exc.stdout or b'').decode('utf-8', 'replace'), 'invalid'
    return result, output, round(time.monotonic() - start)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    parser.add_argument('names', nargs='*', help=', '.join(MUTANTS))
    parser.add_argument('--runner', type=Path)
    args = parser.parse_args(argv)
    names = args.names or list(MUTANTS)
    copy = disposable_copy(ROOT/'harness/runtime/mutant-copy')
    for name in names:
        what, file, old, new, suites = MUTANTS[name]
        # The suites must pass without the mistake, or their failure with it shows nothing.
        result, output, _ = run(args.runner, copy, suites)
        if result != 'missed':
            print(name, 'invalid: the baseline does not pass', output[-1500:], sep='\n', flush=True); continue
        path = copy/file
        original = path.read_bytes()
        text = original.decode('utf-8')
        if text.count(old) != 1:
            print(f'{name}: invalid, the text to change occurs {text.count(old)} times', flush=True); continue
        path.write_bytes(text.replace(old, new).encode('utf-8'))
        result, output, seconds = run(args.runner, copy, suites)
        path.write_bytes(original)
        print(f'{name}: {result} ({what}; {", ".join(suites)}; {seconds} s)', flush=True)
        print('\n'.join(l[:200] for l in [l for l in output.splitlines() if re.match(r'(FAIL|SCRIPT ERROR)', l)][:5]), flush=True)
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
