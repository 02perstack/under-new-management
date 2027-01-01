"""Cost of one accepted outcome, per work package, from private copies of the investment registers (#2168).

  python -m harness.outcome_cost ACTUALS.csv BUDGET.csv

The rules are in docs/investment/README.md. It prints and writes nothing else."""
from __future__ import annotations

import argparse
import csv
from decimal import Decimal, InvalidOperation
from pathlib import Path

TYPES = ('direct', 'allocation', 'subscription_payment')
NO_FIGURE = 'no figure is possible'


def read(path):
    with open(path, encoding='utf-8-sig', newline='') as handle:
        for line, row in enumerate(csv.DictReader(handle), 2):
            yield f'{Path(path).name} line {line}', {key: (value or '').strip() for key, value in row.items() if key}


def number(where, row, column):
    """The value of a cell, or None when it is empty: unknown is not zero."""
    text = row.get(column, '')
    if not text: return None
    try:
        value = Decimal(text)
    except InvalidOperation:
        value = None
    if value is None or not value.is_finite() or value < 0: raise ValueError(f'{where}: {column} must be a number of 0 or more, or empty')
    return value


def totals(actuals):
    """({work package: [known economic cost, some part unknown, currencies]}, work packages of subscription payments)."""
    out, paid = {}, set()
    for where, row in read(actuals):
        package, kind = row.get('work_package'), row.get('cost_type')
        if kind not in TYPES: raise ValueError(f'{where}: cost_type must be one of {", ".join(TYPES)}')
        if kind == 'subscription_payment':  # its use is counted by the allocation rows; one shared by several has no package
            paid.add(package)
            continue
        if not package: raise ValueError(f'{where}: work_package is empty')
        total = out.setdefault(package, [Decimal(0), False, set()])
        if not row.get('currency'): raise ValueError(f'{where}: currency is empty')
        total[2].add(row['currency'])
        hours = number(where, row, 'human_hours')
        rate = number(where, row, 'imputed_rate') if hours != 0 else Decimal(0)
        parts = [number(where, row, 'allocated_usage'), None if hours is None or rate is None else hours * rate]
        if kind == 'direct': parts.append(number(where, row, 'cash_outlay'))
        total[0] += sum(part for part in parts if part is not None)
        total[1] = total[1] or None in parts
    return out, paid


def outcomes(budget):
    """{work package: accepted outcomes, or None when no row of it says}."""
    out = {}
    for where, row in read(budget):
        package = row.get('work_package')
        count = number(where, row, 'accepted_outcomes')
        if count is not None and count != int(count): raise ValueError(f'{where}: accepted_outcomes must be a whole number')
        if count is not None and not package: raise ValueError(f'{where}: accepted_outcomes without a work_package')
        if count is not None and out.get(package) is not None: raise ValueError(f'{where}: accepted_outcomes is written once per work package, and {package} already has a count')
        out[package] = out.get(package) if count is None else count
    return out


def report(actuals, budget):
    (costs, paid), accepted = totals(actuals), outcomes(budget)
    missing = 'no cost recorded' + ('; a subscription payment counts only through an allocation row' if paid else '')
    out = ['| Work package | Currency | Economic cost | Accepted outcomes | Cost per accepted outcome |', '|---|---|---|---|---|']
    for package in sorted(p for p in set(costs) | set(accepted) | paid if p):
        cost, unknown, currencies = costs.get(package, (Decimal(0), True, set()))
        if len(currencies) > 1: raise ValueError(f'{package}: more than one currency ({", ".join(sorted(currencies))}); convert outside the register')
        count = accepted.get(package)
        least = 'at least ' if unknown else ''
        if count is None: each = NO_FIGURE + ': accepted outcomes unknown'
        elif count == 0: each = NO_FIGURE + ': no accepted outcome'
        elif package not in costs: each = f'{NO_FIGURE}: {missing}'
        else: each = f'{least}{cost / count:.2f}'
        spent = f'{least}{cost:.2f}' if package in costs else 'unknown'
        out.append(f'| {package} | {"".join(currencies)} | {spent} | {"unknown" if count is None else int(count)} | {each} |')
    if len(out) == 2: out.append(f'| none recorded | | | | {NO_FIGURE}: {missing} |')
    return '\n'.join(out) + '\n'


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    parser.add_argument('actuals', type=Path)
    parser.add_argument('budget', type=Path)
    args = parser.parse_args(argv)
    try:
        print(report(args.actuals, args.budget), end='')
    except (OSError, ValueError) as error:
        print(f'FAIL: {error}')
        return 1
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
