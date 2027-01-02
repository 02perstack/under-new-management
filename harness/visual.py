"""Compare pictures of the title, the floor and a shift report with approved ones (#2158).

  python -m harness.visual compare SHOTS            page with old and new side by side; ends with 1 if they differ
  python -m harness.visual approve SHOTS NAME --by "Full Name"    a person who has looked takes one picture over

SHOTS is the folder harness/probes/visual_shots.gd wrote, with the capture.json that names the revision, engine and
renderer; without it nothing is compared. Only the named person may run approve. Approved pictures and who approved each are in
docs/visual/. A picture is the same only when its file is the same, so compare on the same engine, renderer
and computer. A match says nothing about legibility or access. See docs/REGRESSION_EVIDENCE.md."""
from __future__ import annotations

import argparse
import html
import re
import shutil
import struct
from pathlib import Path

from .core import ROOT, digest, now, read_json, write_json

SCREENS = ('title', 'floor', 'report')
APPROVED = ROOT/'docs/visual'
SIZE = (1440, 900)
MADE_WITH = ('revision', 'engine', 'renderer')


def records(approved):
    path = approved/'approved.json'
    return read_json(path) if path.is_file() else {}


def capture(shots):
    """What the pictures were made with. The probe writes it last, so a capture that stopped half way has none."""
    path = shots/'capture.json'
    made = read_json(path) if path.is_file() else None
    if not isinstance(made, dict) or not all(isinstance(made.get(key), str) and made[key].strip() for key in MADE_WITH):
        raise ValueError(f'{path} does not name the {", ".join(MADE_WITH)}. Run harness/probes/visual_shots.gd to its end first.')
    return {key: made[key] for key in MADE_WITH}


def picture_size(data):
    """(width, height) of a whole PNG, or None."""
    if data[:8] != b'\x89PNG\r\n\x1a\n' or data[12:16] != b'IHDR' or data[-8:-4] != b'IEND': return None
    return struct.unpack('>II', data[16:24])


def compare(shots, approved=APPROVED, out=ROOT/'harness/runtime/visual'):
    """{screen: 'same' | 'differs' | 'not approved' | 'not captured'}, and out/index.html for a person."""
    made = capture(shots)
    out.mkdir(parents=True, exist_ok=True)
    known, result = records(approved), {}
    rows = [f'<p>New pictures: {html.escape(", ".join(f"{key} {made[key]}" for key in MADE_WITH))}.</p>']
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
        by = f'Approved by {html.escape(record["approved_by"])}: {html.escape(", ".join(f"{key} {record.get(key)}" for key in MADE_WITH))}.' if named else ''
        rows.append(f'<h2>{screen}: {result[screen]}</h2><p>{by}</p><div style="display:grid;grid-template-columns:1fr 1fr;gap:1em">{"".join(cells)}</div>')
    (out/'index.html').write_text('<!doctype html><meta charset="utf-8"><title>Compared pictures</title>' + ''.join(rows), encoding='utf-8')
    return result


def approve(shots, screen, by, approved=APPROVED):
    if screen not in SCREENS: raise ValueError('The screens are ' + ', '.join(SCREENS))
    if len([word for word in by.split() if len(re.findall(r'[^\W\d_]', word)) > 1]) < 2: raise ValueError('Give the first and the last name of the person who looked at the picture.')
    made, picture = capture(shots), shots/(screen + '.png')
    data = picture.read_bytes() if picture.is_file() else b''
    if picture_size(data) != SIZE: raise ValueError(f'{picture} is not a whole PNG picture of {SIZE[0]} x {SIZE[1]}.')
    approved.mkdir(parents=True, exist_ok=True)
    (approved/picture.name).write_bytes(data)
    known = records(approved)
    known[screen] = {'approved_by': ' '.join(by.split()), 'at': now(), 'sha256': digest(data), **made}
    write_json(approved/'approved.json', known)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    parser.add_argument('action', choices=['compare', 'approve'])
    parser.add_argument('shots', type=Path)
    parser.add_argument('screen', nargs='?')
    parser.add_argument('--by', default='')
    args = parser.parse_args(argv)
    try:
        if args.action == 'approve':
            print('Only the named person may run this, after looking at the picture. No script, agent or other person may do it for them.')
            approve(args.shots, args.screen, args.by)
            return 0
        result = compare(args.shots)
    except ValueError as exc:
        print(exc)
        return 2
    print(', '.join(f'{key} {value}' for key, value in capture(args.shots).items()))
    for screen, state in result.items(): print(f'{screen}: {state}')
    print('Look at harness/runtime/visual/index.html')
    return 0 if set(result.values()) == {'same'} else 1


if __name__ == '__main__':
    raise SystemExit(main())
