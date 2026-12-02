"""Owner-approved scope decisions for review targets (ACC-077).

``harness/scope-decisions.json`` records each owner decision with the owner, date, the owner's
quoted reply, the reason and target selectors. A selector names inventory fields exactly
(release, scope_type, scope, variant, review_perspective); fields it omits match any value.

Kinds:
- ``exclude``: acceptance shows the matched targets as ``Excluded``, a status of its own that is
  never counted as Verified (and is not counted as remaining open work). Only checklist targets
  can be excluded: a selector must name ``scope_type`` and ``scope`` and may not match
  ``playable`` targets, which carry original product requirements.
- ``defer``: the targets keep their coverage status (normally Open) with a note naming the
  release they are deferred to.
- ``keep``: the targets stay in scope; each selector names the proof that covers it. A note
  never verifies a target; only reviewed evidence does.

This file never edits the historical inventory.
"""
from __future__ import annotations

import datetime

from .core import ROOT, locate, read_json

PATH = 'harness/scope-decisions.json'
KINDS = ('exclude', 'defer', 'keep')
SELECTOR_KEYS = ('release', 'scope_type', 'scope', 'variant', 'review_perspective')
RELEASES = ('v1', 'v2', 'v3')


def load(root=ROOT):
    path = root/PATH
    return read_json(path) if path.is_file() else None


def matches(selector, target):
    return all(str(target.get(name, '')) == str(value) for name, value in selector.items())


def matched(decision, inventory):
    """Targets each selector of a decision matches, in selector order."""
    return [[t for t in inventory if matches(s, t)] for s in decision.get('selectors', [])]


def _text(value):
    return isinstance(value, str) and bool(value.strip())


def validate(data, inventory, root=ROOT):
    """Return a list of errors; an empty list means the decisions file is usable."""
    if data is None: return []
    errors = []
    if not isinstance(data, dict) or data.get('schema') != 1 or not isinstance(data.get('decisions'), list):
        return ['scope decisions: schema 1 with a decisions list is required']
    seen, kinds_by_target = set(), {}
    for position, decision in enumerate(data['decisions']):
        label = f'scope decision {position+1}'
        if not isinstance(decision, dict):
            errors.append(label + ': not an object'); continue
        ident = decision.get('id')
        if not _text(ident) or ident in seen: errors.append(label + ': unique id required')
        else: label, _ = ident, seen.add(ident)
        kind = decision.get('kind')
        if kind not in KINDS: errors.append(f'{label}: kind must be one of {", ".join(KINDS)}')
        for field in ('owner', 'quote', 'reason', 'decision'):
            if not _text(decision.get(field)): errors.append(f'{label}: {field} required')
        try: datetime.date.fromisoformat(str(decision.get('date')))
        except ValueError: errors.append(f'{label}: date must be YYYY-MM-DD')
        if kind == 'defer' and decision.get('deferred_to') not in RELEASES:
            errors.append(f'{label}: deferred_to must name a release')
        selectors = decision.get('selectors')
        if not isinstance(selectors, list) or not selectors:
            errors.append(f'{label}: selectors required'); continue
        for index, selector in enumerate(selectors):
            where = f'{label} selector {index+1}'
            if not isinstance(selector, dict) or not selector:
                errors.append(where + ': must be a non-empty object'); continue
            fields = {k: v for k, v in selector.items() if k not in ('proof', 'tests', 'note')}
            if set(fields) - set(SELECTOR_KEYS) or not all(isinstance(v, str) for v in fields.values()):
                errors.append(where + ': unknown or non-text field'); continue
            if kind == 'exclude' and not {'scope_type', 'scope'} <= set(fields):
                errors.append(where + ': an exclusion must name scope_type and scope')
            if kind == 'keep':
                if not _text(selector.get('proof')): errors.append(where + ': a kept target needs its proof')
                for test in selector.get('tests', []):
                    try:
                        if not locate(root, test).is_file(): errors.append(f'{where}: missing test {test}')
                    except ValueError as exc: errors.append(f'{where}: {exc}')
            targets = [t for t in inventory if matches(fields, t)]
            if not targets: errors.append(where + ': matches no review target')
            for target in targets:
                if kind == 'exclude' and target.get('scope_type') == 'playable':
                    errors.append(where + ': playable targets cannot be excluded')
                identity = tuple(str(target.get(k, '')) for k in SELECTOR_KEYS)
                kinds_by_target.setdefault(identity, set()).add(kind)
    for identity, kinds in kinds_by_target.items():
        if len(kinds) > 1: errors.append('conflicting scope decisions for ' + ' / '.join(i for i in identity if i))
    return errors


def assign(data, inventory):
    """Map inventory index -> list of (decision, selector) that cover it."""
    result = {}
    if not data: return result
    for decision in data.get('decisions', []):
        for selector in decision.get('selectors', []):
            fields = {k: v for k, v in selector.items() if k in SELECTOR_KEYS}
            for index, target in enumerate(inventory):
                if matches(fields, target): result.setdefault(index, []).append((decision, selector))
    return result


def counts(data, inventory):
    """Distinct targets each decision covers (selectors may overlap within and across decisions)."""
    rows = []
    for decision in (data or {}).get('decisions', []):
        covered = set()
        for selector in decision.get('selectors', []):
            fields = {k: v for k, v in selector.items() if k in SELECTOR_KEYS}
            covered.update(i for i, t in enumerate(inventory) if matches(fields, t))
        rows.append(dict(id=decision.get('id'), kind=decision.get('kind'), targets=len(covered)))
    return rows


def trace_errors(root=ROOT):
    data = load(root)
    if data is None: return []
    inventory = read_json(root/'harness/review-targets.json')['targets']
    return validate(data, inventory, root)
