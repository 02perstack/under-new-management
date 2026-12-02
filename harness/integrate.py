"""Integrate build branches into main: no-ff merges, JSON union for config/requirements, add-only union for
localization_es.gd, trace, commit."""
from pathlib import Path
import argparse
import json
import re
import subprocess
import sys
import tempfile

IDENTITY = ['-c', 'user.name=Work-in-Motion-harness', '-c', 'user.email=harness@localhost']
ALLOWED = ('harness/config.json', 'harness/requirements.json')
# Text files whose conflicts are resolved by keeping both sides (ours, then theirs) when every conflict hunk
# is add-only on both sides: each side only inserted lines, deleting or changing nothing from the base.
ADD_ONLY = ('localization_es.gd',)


def add_only(path):
    return Path(path).name in ADD_ONLY


KEYS = ('id', 'name', 'suite', 'path')
MISSING = object()


class Conflict(Exception):
    pass


def _key(items):
    if items and all(isinstance(i, dict) for i in items):
        for k in KEYS:
            if all(k in i for i in items): return k
    return None


def merge3(base, ours, theirs, where='$'):
    """Structural three-way union. Raises Conflict on a real two-sided change."""
    if ours == theirs: return ours
    if base == ours: return theirs
    if base == theirs: return ours
    if ours is MISSING or theirs is MISSING or base is MISSING and not (type(ours) is type(theirs) and isinstance(ours, (dict, list))):
        raise Conflict(f'{where}: both sides changed differently')
    b0 = base
    if isinstance(ours, dict) and isinstance(theirs, dict):
        b = base if isinstance(base, dict) else {}
        out = {}
        for k in list(ours) + [k for k in theirs if k not in ours] + [k for k in b if k not in ours and k not in theirs]:
            r = merge3(b.get(k, MISSING), ours.get(k, MISSING), theirs.get(k, MISSING), f'{where}.{k}')
            if r is not MISSING: out[k] = r
        return out
    if isinstance(ours, list) and isinstance(theirs, list):
        b = base if isinstance(base, list) else []
        k = _key(ours + theirs + b)
        if k:
            bm, om, tm = ({i[k]: i for i in x} for x in (b, ours, theirs))
            order = list(om) + [i for i in tm if i not in om]
            out = []
            for i in order:
                r = merge3(bm.get(i, MISSING), om.get(i, MISSING), tm.get(i, MISSING), f'{where}[{k}={i}]')
                if r is not MISSING: out.append(r)
            return out
        if all(isinstance(i, (str, int, float)) for i in ours + theirs + b):
            gone = {i for i in b if i not in ours or i not in theirs}
            out = [i for i in ours if i not in gone]
            return out + [i for i in theirs if i not in out and i not in gone]
    raise Conflict(f'{where}: both sides changed differently')


def read_json(text):
    return json.loads(text)


def dump(value, ascii_escape=False):
    return json.dumps(value, indent=2, ensure_ascii=ascii_escape) + '\n'


def write_text(path, text):
    with open(path, 'w', encoding='utf-8', newline='') as f: f.write(text)


def git(repo, *args, check=True, ident=False):
    cmd = ['git'] + (IDENTITY if ident else []) + list(args)
    r = subprocess.run(cmd, cwd=repo, capture_output=True, text=True, encoding='utf-8')
    if check and r.returncode: raise RuntimeError(f"{' '.join(cmd)} failed: {r.stderr.strip() or r.stdout.strip()}")
    return r


def stage(repo, n, path):
    r = git(repo, 'show', f':{n}:{path}', check=False)
    return read_json(r.stdout) if r.returncode == 0 else MISSING


def resolve_file(repo, path):
    ours_text = git(repo, 'show', f':2:{path}').stdout
    merged = merge3(stage(repo, 1, path), stage(repo, 2, path), stage(repo, 3, path), path)
    write_text(Path(repo) / path, dump(merged, '\\u' in ours_text))
    git(repo, 'add', path)


def blob(repo, n, path):
    """Raw bytes of index stage n (1 base, 2 ours, 3 theirs); empty when that side has no such file."""
    r = subprocess.run(['git', 'show', f':{n}:{path}'], cwd=repo, capture_output=True)
    return r.stdout if r.returncode == 0 else b''


def split_lines(text):
    return re.findall(r'[^\n]*\n|[^\n]+', text)


def insertions(base, side):
    """Lines each side inserted into the gaps around the base lines (len(base)+1 gaps), or None when the
    side deleted or changed any base line (base is not an in-order subsequence of side)."""
    gaps, i = [[]], 0
    for line in side:
        if i < len(base) and line == base[i]:
            i += 1
            gaps.append([])
        else:
            gaps[-1].append(line)
    return gaps if i == len(base) else None


def merge_hunk(base, ours, theirs):
    og, tg = insertions(base, ours), insertions(base, theirs)
    if og is None or tg is None: return None
    out = []
    for k in range(len(base) + 1):
        seen = {l.strip() for l in og[k] if l.strip().startswith('"')}
        out += og[k] + [l for l in tg[k] if l.strip() not in seen]  # a key both sides added once would not parse twice
        if k < len(base): out.append(base[k])
    return out


def resolve_add_only(repo, path):
    """Merge stages 1/2/3 of a text file; every conflict hunk must be add-only on both sides, and is
    resolved ours then theirs. Raises Conflict (leaving the index untouched) otherwise."""
    with tempfile.TemporaryDirectory() as tmp:
        files = []
        for name, n in (('ours', 2), ('base', 1), ('theirs', 3)):
            f = Path(tmp) / name
            f.write_bytes(blob(repo, n, path))
            files.append(str(f))
        r = subprocess.run(['git', 'merge-file', '-p', '--diff3', '-L', 'ours', '-L', 'base', '-L', 'theirs'] + files, cwd=repo, capture_output=True)
    if r.returncode < 0 or r.returncode > 127: raise Conflict(f'{path}: git merge-file failed: {r.stderr.decode("utf-8", "replace").strip()}')
    out, mode, hunk, n = [], None, None, 0
    for line in split_lines(r.stdout.decode('utf-8')):
        if mode is None and line.startswith('<<<<<<< ours'):
            mode, hunk = 'ours', {'ours': [], 'base': [], 'theirs': []}
        elif mode == 'ours' and line.startswith('||||||| base'): mode = 'base'
        elif mode == 'base' and line.startswith('======='): mode = 'theirs'
        elif mode == 'theirs' and line.startswith('>>>>>>> theirs'):
            merged = merge_hunk(hunk['base'], hunk['ours'], hunk['theirs'])
            if merged is None: raise Conflict(f'{path}: a conflict hunk deletes or changes existing lines (not add-only)')
            out += merged
            mode, n = None, n + 1
        elif mode: hunk[mode].append(line)
        else: out.append(line)
    if mode is not None: raise Conflict(f'{path}: unterminated conflict markers')
    with open(Path(repo) / path, 'w', encoding='utf-8', newline='') as f: f.write(''.join(out))
    git(repo, 'add', path)
    return n


def sort_config(repo):
    p = Path(repo) / 'harness/config.json'
    if not p.exists(): return False
    text = p.read_text(encoding='utf-8')
    c = json.loads(text)
    if 'godot_suites' in c: c['godot_suites'] = sorted(set(c['godot_suites']))
    if isinstance(c.get('completion'), dict): c['completion'] = dict(sorted(c['completion'].items()))
    new = dump(c, '\\u' in text)
    if new == text.replace('\r\n', '\n'): return False
    write_text(p, new)
    return True


def set_version(repo, build):
    p = Path(repo) / 'project.godot'
    text = p.read_text(encoding='utf-8')
    new, n = re.subn(r'config/version="[^"]*"', f'config/version="build{build}-dev"', text)
    if n == 0: raise RuntimeError('project.godot has no config/version')
    if new != text: write_text(p, new)
    return new != text


def merge_branch(repo, branch, base):
    msg = f'Merge {branch} into {base}'
    r = git(repo, 'merge', '--no-ff', '--no-commit', branch, check=False, ident=True)
    if r.returncode == 0:
        if git(repo, 'rev-parse', '-q', '--verify', 'MERGE_HEAD', check=False).returncode == 0:
            git(repo, 'commit', '-m', msg, ident=True)
        return 'merged'
    unmerged = [p for p in git(repo, 'diff', '--name-only', '--diff-filter=U').stdout.split() if p]
    if not unmerged:
        git(repo, 'merge', '--abort', check=False)
        raise RuntimeError(f'merge of {branch} failed: {r.stderr.strip() or r.stdout.strip()}')
    bad = [p for p in unmerged if p not in ALLOWED and not add_only(p)]
    try:
        if bad: raise Conflict('conflict outside allowed files: ' + ', '.join(bad))
        for p in unmerged:
            if p in ALLOWED: resolve_file(repo, p)
            else: resolve_add_only(repo, p)
    except Conflict as e:
        git(repo, 'merge', '--abort', check=False)
        raise Conflict(f'{branch}: {e}')
    notes = [label + ': ' + ', '.join(p for p in unmerged if test(p)) for label, test in (('JSON union', ALLOWED.__contains__), ('add-only union', add_only)) if any(test(p) for p in unmerged)]
    git(repo, 'commit', '-m', msg + ' (' + '; '.join(notes) + ')', ident=True)
    return 'resolved ' + ', '.join(unmerged)


def integrate(repo, branches, base='main', build=None, trace=True, log=print):
    repo = Path(repo)
    if git(repo, 'status', '--porcelain').stdout.strip(): raise RuntimeError('Working tree is not clean')
    if git(repo, 'rev-parse', '--abbrev-ref', 'HEAD').stdout.strip() != base: git(repo, 'checkout', base)
    for b in branches: log(f'{b}: ' + merge_branch(repo, b, base))
    changed = sort_config(repo)
    if build is not None: changed = set_version(repo, build) or changed
    if trace:
        r = subprocess.run([sys.executable, '-m', 'harness', 'trace'], cwd=repo)
        if r.returncode: raise RuntimeError('trace failed (merges are committed; fix before release)')
    if changed:
        label = f'Integrate build {build}: ' if build is not None else 'Integrate: '
        git(repo, 'add', '-A')
        git(repo, 'commit', '-m', label + 'sort suite inventory' + (f', version label build{build}-dev' if build is not None else ''), ident=True)
        log('integration commit created')
    return git(repo, 'rev-parse', '--short', 'HEAD').stdout.strip()


def steps(branches, base, build, trace):
    s = [f'git checkout {base}']
    s += [' '.join(['git'] + IDENTITY + ['merge', '--no-ff', '--no-commit', b]) + '  (JSON union for ' + ', '.join(ALLOWED) + '; add-only union for ' + ', '.join(ADD_ONLY) + '; other conflicts abort)' for b in branches]
    s += ['sort config.godot_suites and config.completion']
    if build is not None: s.append(f'set project.godot config/version="build{build}-dev"')
    if trace: s.append('python -m harness trace')
    s.append('git commit')
    return s


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('branches', nargs='+', help='branches to merge, in order')
    ap.add_argument('--repo', type=Path, default=Path(__file__).resolve().parents[1])
    ap.add_argument('--base', default='main')
    ap.add_argument('--build', type=int, help='set project.godot version to buildN-dev')
    ap.add_argument('--no-trace', action='store_true')
    ap.add_argument('--dry-run', action='store_true', help='print steps only')
    a = ap.parse_args(argv)
    if a.dry_run:
        for i, s in enumerate(steps(a.branches, a.base, a.build, not a.no_trace), 1): print(f'{i}. {s}')
        return 0
    try:
        print('HEAD', integrate(a.repo, a.branches, a.base, a.build, not a.no_trace))
    except (Conflict, RuntimeError) as e:
        print('ABORTED:', e)
        return 1
    return 0


if __name__ == '__main__': raise SystemExit(main())
