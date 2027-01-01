"""Which model's work was accepted, by kind of task, with the number of cases (#2166).

  python -m harness.task_results [REGISTER.csv]

Reads a task register (docs/investment/task-register.csv explains the columns in TASK_RESULTS.md) and prints
one line for each kind and model. It ranks nothing and recommends nothing."""
from __future__ import annotations

import argparse
import csv
from pathlib import Path
from statistics import median

from .core import ROOT

REGISTER = ROOT / 'docs' / 'investment' / 'task-register.csv'
KINDS = ('build', 'repair', 'write', 'review')
RESULTS = ('accepted', 'rejected', 'abandoned')
ENOUGH = 5  # A chosen floor, not a statistical test: below it, one task moves the share by a fifth or more.


def rows_of(path):
    with open(path, encoding='utf-8-sig', newline='') as handle:
        rows = list(csv.DictReader(handle))
    for line, row in enumerate(rows, 2):
        row = {key: (value or '').strip() for key, value in row.items() if key}
        if not row.get('task_ref'): raise ValueError(f'line {line}: task_ref is empty')
        if row.get('kind') not in KINDS: raise ValueError(f'line {line}: kind must be one of {", ".join(KINDS)}')
        if row.get('result') not in RESULTS: raise ValueError(f'line {line}: result must be one of {", ".join(RESULTS)}')
        for column in ('repeats', 'minutes'):
            if row.get(column) and not row[column].isdigit():
                raise ValueError(f'line {line}: {column} must be a whole number, or empty when unknown')
        yield row


def middle(rows, column):
    known = [int(row[column]) for row in rows if row.get(column)]
    if not known: return 'unknown'
    text = f'{median(known):g}'
    return text if len(known) == len(rows) else f'{text} ({len(rows) - len(known)} unknown)'


def report(path=REGISTER):
    rows = list(rows_of(path))
    out = ['| Kind of task | Model | Cases | Accepted | Rejected | Abandoned | Middle repeats | Middle minutes |', '|---|---|---|---|---|---|---|---|']
    for kind in KINDS:
        models = sorted({row.get('model') or 'unknown' for row in rows if row['kind'] == kind})
        if not models: out.append(f'| {kind} | none recorded | 0 | | | | | |')
        for model in models:
            cases = [row for row in rows if row['kind'] == kind and (row.get('model') or 'unknown') == model]
            counts = [sum(row['result'] == result for row in cases) for result in RESULTS]
            if len(cases) < ENOUGH:
                out.append(f'| {kind} | {model} | {len(cases)} | too few to compare | | | | |')
            else:
                out.append(f'| {kind} | {model} | {len(cases)} | {counts[0]} | {counts[1]} | {counts[2]} | {middle(cases, "repeats")} | {middle(cases, "minutes")} |')
    return '\n'.join(out) + '\n'


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    parser.add_argument('register', nargs='?', type=Path, default=REGISTER)
    try:
        print(report(parser.parse_args(argv).register), end='')
    except (OSError, ValueError) as error:
        print(f'FAIL: {error}')
        return 1
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
