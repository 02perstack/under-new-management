"""Re-review stale acceptance closures after source changes.

Stale = a historical reviewed record whose referenced source or proof bytes no longer match.
This tool never edits historical review files. It:

1. ``packet``: lists stale records, reruns each distinct proof command against the current
   source in an isolated profile, and writes a review packet (finding, changed files, exact
   git diff from a named base revision, fresh proof result) for an independent reviewer.
2. ``apply``: turns reviewer decisions into NEW records bound to current source and fresh proof
   hashes, each naming the stale record it supersedes. A "verified" decision is refused when
   the fresh proof failed, the source changed since the packet, or no finding is given.

The reviewer, not this tool, decides whether a finding still holds. Cooperative control only.
"""
from __future__ import annotations

import argparse
import difflib
import os
import subprocess
import sys
from pathlib import Path

from .core import ROOT, digest, execute, godot_path, now, read_json, source_digest, write_json, locate, relative_source
from . import symbols

REVIEW_GLOB = 'subitem-*-review/reviewed-closures.json'


def _matches(root: Path, ref: dict) -> bool:
    """File refs compare bytes (unchanged behaviour); symbol refs compare the bound declaration."""
    try: return symbols.ref_matches(root, ref)
    except ValueError: return False


def stale_records(root: Path = ROOT, exclude: str = ''):
    rows = []
    for path in sorted((root/'harness/evidence').glob(REVIEW_GLOB)):
        rel = path.relative_to(root).as_posix()
        if exclude and rel.startswith(exclude): continue
        for index, record in enumerate(read_json(path).get('records', [])):
            stale = [s for s in record.get('sources', []) if not _matches(root, s)]
            changed = list(dict.fromkeys(s['path'] for s in stale))
            proofs = [s['path'] for s in record.get('proofs', []) if not _matches(root, s)]
            if changed or proofs:
                rows.append(dict(id=f'{path.parent.name}:{index}', review_file=rel, index=index,
                                 record=record, changed_sources=changed, changed_proofs=proofs,
                                 changed_symbols=[symbols.label(s) for s in stale if s.get('symbol')]))
    return rows


def _normalise(command, root: Path):
    """Map a recorded command onto this machine and source root (paths, Godot binary)."""
    out = []
    for part in command:
        text = str(part)
        if text in ('godot', 'godot_console') or text.lower().endswith(('godot_console.exe', 'godot.exe')):
            text = godot_path()
        elif text.lower() in ('python', 'python.exe') or text.lower().endswith('python.exe'):
            text = sys.executable
        elif os.path.isabs(text) and Path(text).name == root.name:
            text = str(root)
        elif text.endswith('.gd') and not os.path.isabs(text):
            bare = text[len('res://'):] if text.startswith('res://') else text
            text = relative_source(root, bare)
        out.append(text)
    return out


def _slug(command):
    tail = [Path(str(p)).name for p in command[-2:]]
    return '_'.join(t.replace('.', '-') for t in tail if t)[:80] or 'command'


def rerun(commands, root: Path, outdir: Path, timeout=600):
    config = read_json(root/'harness/config.json')
    results = {}
    for command in commands:
        name = _slug(command)
        script = Path(str(command[-1])).name
        completion = config.get('completion', {}).get(script)
        env = os.environ.copy()
        for key in ('APPDATA', 'LOCALAPPDATA', 'XDG_DATA_HOME', 'XDG_CONFIG_HOME', 'XDG_CACHE_HOME'):
            location = root/'harness/runtime/rereview'/name/key
            location.mkdir(parents=True, exist_ok=True)
            env[key] = str(location)
        result = execute(_normalise(command, root), root, env, timeout, outdir/(name+'.log'), completion)
        result['log'] = (outdir/(name+'.log')).relative_to(root).as_posix()
        results[tuple(command)] = result
        print(('PASS ' if result['passed'] else 'FAIL ') + name, flush=True)
    return results


def git_diff(root: Path, base: str, paths):
    if not paths: return ''
    proc = subprocess.run(['git', 'diff', '--unified=2', base, '--', *paths], cwd=root, capture_output=True)
    return proc.stdout.decode('utf-8', 'replace')


def _in_revision(root: Path, base: str, path: str) -> bool:
    return subprocess.run(['git', 'cat-file', '-e', f'{base}:{path}'], cwd=root, capture_output=True).returncode == 0


def file_diff(root: Path, base: str, path: str) -> str:
    """Diff of one referenced file from base to the working tree; '' when it is unchanged.

    ``git diff BASE -- path`` is silent for a file git does not track yet, so a new untracked file
    absent from BASE is written out in full as a new-file diff (ACC-076).
    """
    text = git_diff(root, base, list(dict.fromkeys([path, relative_source(root, path)])))
    if text or _in_revision(root, base, path): return text
    current = locate(root, path)
    if not current.is_file(): return ''
    lines = current.read_bytes().decode('utf-8', 'replace').splitlines(keepends=True)
    body = ''.join(difflib.unified_diff([], lines, '/dev/null', 'b/'+path, n=2))
    return (f'diff --git a/{path} b/{path}\nnew file (untracked, absent from {base})\n' + body) if body else ''


def packet(root: Path, base: str, name: str):
    outdir = root/'harness/evidence'/f'subitem-{name}-review'
    proofs = outdir/'proofs'
    rows = stale_records(root, exclude=f'harness/evidence/subitem-{name}-review')
    before = source_digest(root)
    commands = []
    for row in rows:
        if tuple(row['record']['command']) not in commands: commands.append(tuple(row['record']['command']))
    results = rerun(commands, root, proofs)
    if source_digest(root) != before: raise SystemExit('Source changed during proof reruns; packet rejected.')
    referenced = sorted({p for r in rows for p in r['changed_sources']})
    diffs = {path: text for path in referenced if (text := file_diff(root, base, path))}
    for row in rows:
        row['fresh_proof'] = results[tuple(row['record']['command'])]
    data = dict(schema=1, created=now(), base=base, source_sha256=before, stale=len(rows),
                proof_failures=[r['log'] for r in results.values() if not r['passed']], records=rows,
                diffs=sorted(diffs), unchanged_since_base=[p for p in referenced if p not in diffs])
    write_json(outdir/'packet.json', data)
    write_diffs(outdir, diffs)
    print(f'{len(rows)} stale records; {len(results)} proof commands; failures: {data["proof_failures"]}')
    return data


def write_diffs(outdir: Path, diffs: dict):
    """One file per changed or new referenced file; a rebuilt packet drops diffs it no longer has."""
    diff_dir = outdir/'diffs'
    diff_dir.mkdir(parents=True, exist_ok=True)
    for old in diff_dir.glob('*.diff'): old.unlink()
    for path, text in diffs.items():
        with open(diff_dir/(path.replace('/', '__')+'.diff'), 'w', encoding='utf-8', newline='') as handle:
            handle.write(text)


def bind_sources(root: Path, source_paths, decision, old):
    """Symbol bindings derived from the reviewer's basis and the claim (HAR-011); whole files otherwise.

    Every source path is bound either by its symbols or as a whole file; the record's proof test
    files are always bound whole. ``decision['file_binding']`` forces whole-file binding.
    """
    def read(path):
        file = locate(root, path)
        return file.read_bytes().decode('utf-8', 'replace') if file.is_file() else None
    if decision.get('file_binding'):
        refs, whole = [], list(source_paths)
    else:
        refs, whole = symbols.derive(source_paths, read, decision['basis'], decision['finding'],
                                     old.get('command'), decision.get('symbols', ()))
    whole = [p for p in whole if p in source_paths or locate(root, p).is_file()]
    missing = [p for p in source_paths if not locate(root, p).is_file()]
    if missing: raise SystemExit('Referenced source missing: ' + ', '.join(missing))
    return refs + [dict(path=p, sha256=digest(locate(root, p).read_bytes())) for p in whole]


def apply(root: Path, name: str, decisions_path: Path, reviewer: str):
    outdir = root/'harness/evidence'/f'subitem-{name}-review'
    data = read_json(outdir/'packet.json')
    if source_digest(root) != data['source_sha256']:
        raise SystemExit('Source changed since the packet was built; rebuild the packet.')
    decisions = {d['id']: d for d in read_json(decisions_path)['decisions']}
    records, skipped = [], []
    for row in data['records']:
        decision = decisions.get(row['id'])
        if decision is None or decision.get('verdict') == 'withdrawn':
            skipped.append(row['id']); continue
        verdict = decision['verdict']
        if verdict not in ('verified', 'partial'): raise SystemExit(f'{row["id"]}: unsupported verdict {verdict}')
        if not decision.get('finding') or not decision.get('basis'):
            raise SystemExit(f'{row["id"]}: finding and review basis are required')
        proof = row['fresh_proof']
        if verdict == 'verified' and not proof['passed']:
            raise SystemExit(f'{row["id"]}: cannot verify on a failed fresh proof')
        old = row['record']
        source_paths = list(dict.fromkeys([s['path'] for s in old['sources']] + decision.get('extra_sources', [])))
        sources = bind_sources(root, source_paths, decision, old)
        proof_path = proof['log']
        records.append(dict(
            target=old['target'], perspective=old['perspective'], verdict=verdict,
            finding=decision['finding'],
            limitations=list(dict.fromkeys(old.get('limitations', []) + decision.get('limitations', []))),
            sources=sources,
            binding='symbol' if any(s.get('symbol') for s in sources) else 'file',
            proofs=[dict(path=proof_path, sha256=digest((root/proof_path).read_bytes()))],
            command=old['command'],
            method=('Re-review against the current source: reviewer read the git diff of each changed '
                    f'referenced file from {data["base"]}, re-read the claim, and the recorded proof command '
                    'was rerun in a fresh isolated profile. ' + old.get('method', '')).strip(),
            review_basis=decision['basis'],
            supersedes=[dict(review_file=row['review_file'], index=row['index'])],
            previous_verdict=old['verdict']))
    write_json(outdir/'reviewed-closures.json', dict(
        schema=1, reviewer=reviewer, created=now(), base=data['base'], source_sha256=data['source_sha256'],
        records=records, skipped=skipped,
        policy='New records only; historical review files are unchanged. Verified requires a passing fresh proof.'))
    print(f'{len(records)} re-reviewed records written; {len(skipped)} not re-reviewed: {skipped}')


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest='action', required=True)
    p = sub.add_parser('packet'); p.add_argument('--base', required=True); p.add_argument('--name', required=True)
    a = sub.add_parser('apply'); a.add_argument('--name', required=True); a.add_argument('--decisions', type=Path, required=True)
    a.add_argument('--reviewer', required=True)
    args = parser.parse_args(argv)
    if args.action == 'packet': packet(ROOT, args.base, args.name)
    else: apply(ROOT, args.name, args.decisions, args.reviewer)
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
