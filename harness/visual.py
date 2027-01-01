"""Compare pictures of the title, the floor and a shift report with approved ones (#2158).

  python -m harness.visual compare SHOTS            page with old and new side by side; ends with 1 if they differ
  python -m harness.visual approve SHOTS NAME --by "Full Name"    a person who has looked takes one picture over

SHOTS is the folder harness/probes/visual_shots.gd wrote. Approved pictures and who approved each are in
docs/visual/. A picture is the same only when its file is the same, so compare on the same engine, renderer
and computer. A match says nothing about legibility or access. See docs/REGRESSION_EVIDENCE.md."""
from __future__ import annotations

import argparse
import html
import shutil
from pathlib import Path

from .core import ROOT, digest, now, read_json, write_json

SCREENS = ('title', 'floor', 'report')
APPROVED = ROOT/'docs/visual'


def records(approved):
    path = approved/'approved.json'
    return read_json(path) if path.is_file() else {}


def compare(shots, approved=APPROVED, out=ROOT/'harness/runtime/visual'):
    """{screen: 'same' | 'differs' | 'not approved' | 'not captured'}, and out/index.html for a person."""
    out.mkdir(parents=True, exist_ok=True)
    known, result, rows = records(approved), {}, []
    for screen in SCREENS:
        new, old, record = shots/(screen + '.png'), approved/(screen + '.png'), known.get(screen, {})
        # An approval counts only with a name, and only for the very picture that was looked at.
        named = bool(record.get('approved_by')) and old.is_file() and record.get('sha256') == digest(old.read_bytes())
        if not new.is_file(): result[screen] = 'not captured'
        elif not named: result[screen] = 'not approved'
        else: result[screen] = 'same' if digest(new.read_bytes()) == record['sha256'] else 'differs'
        cells = []
        for label, source in (('approved', old if named else None), ('new', new)):
            if source and source.is_file():
                shutil.copyfile(source, out/f'{screen}-{label}.png')
                cells.append(f'<figure><img src="{screen}-{label}.png" alt="{screen}, {label}" style="width:100%"><figcaption>{label}</figcaption></figure>')
            else:
                cells.append(f'<p>no {label} picture</p>')
        by = f' Approved by {html.escape(record["approved_by"])}.' if named else ''
        rows.append(f'<h2>{screen}: {result[screen]}</h2><p>{by}</p><div style="display:grid;grid-template-columns:1fr 1fr;gap:1em">{"".join(cells)}</div>')
    (out/'index.html').write_text('<!doctype html><meta charset="utf-8"><title>Compared pictures</title>' + ''.join(rows), encoding='utf-8')
    return result


def approve(shots, screen, by, approved=APPROVED):
    if screen not in SCREENS: raise ValueError('The screens are ' + ', '.join(SCREENS))
    if not by.strip(): raise ValueError('Give the name of the person who looked at the picture.')
    approved.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(shots/(screen + '.png'), approved/(screen + '.png'))
    known = records(approved)
    known[screen] = {'approved_by': by.strip(), 'at': now(), 'sha256': digest((approved/(screen + '.png')).read_bytes())}
    write_json(approved/'approved.json', known)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    parser.add_argument('action', choices=['compare', 'approve'])
    parser.add_argument('shots', type=Path)
    parser.add_argument('screen', nargs='?')
    parser.add_argument('--by', default='')
    args = parser.parse_args(argv)
    if args.action == 'approve':
        approve(args.shots, args.screen, args.by)
        return 0
    result = compare(args.shots)
    for screen, state in result.items(): print(f'{screen}: {state}')
    print('Look at harness/runtime/visual/index.html')
    return 0 if set(result.values()) == {'same'} else 1


if __name__ == '__main__':
    raise SystemExit(main())
