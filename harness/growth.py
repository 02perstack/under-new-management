"""Which functions grew, which are new and which files everybody changes since the release before (#2160).

  python -m harness.growth --base PREVIOUS_RELEASE [--head HEAD]

A page for attention, not a pass mark: it never fails, and it does not call its counts complexity.
A function is new when its file did not have its name before, so a moved or renamed one counts as new.
Length is the lines of a function without blank ones. Branches is a count of if, elif, for, while, match,
and, or. shortcut: only top-level GDScript functions, as harness/symbols.py reads them; functions inside an
inner class count with the class and are not listed."""
from __future__ import annotations

import argparse
import re
import subprocess
from collections import Counter
from pathlib import Path

from .core import ROOT
from .symbols import units

BRANCH = re.compile(r'\b(?:if|elif|for|while|match|and|or)\b|&&|\|\|')


def measure(text):
    """{function name: (lines, branches)} of one GDScript file."""
    out = {}
    for name, (kind, body) in units(text).items():
        if kind != 'func': continue
        code = re.sub(r'"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\'', '""', body)
        code = re.sub(r'#.*', '', code)
        out[name] = (len([line for line in code.splitlines() if line.strip()]), len(BRANCH.findall(code)))
    return out


def git(repo, *args):
    return subprocess.run(['git', *args], cwd=repo, capture_output=True, check=True).stdout.decode('utf-8', 'replace')


def text_at(repo, rev, path):
    proc = subprocess.run(['git', 'show', f'{rev}:{path}'], cwd=repo, capture_output=True)
    return proc.stdout.decode('utf-8', 'replace') if proc.returncode == 0 else ''


def report(repo, base, head='HEAD', top=15):
    changed = [p for p in git(repo, 'diff', '--name-only', base, head).splitlines() if p.endswith('.gd') and not p.startswith('tests/')]
    grew, fresh = [], []
    for path in changed:
        old, new = measure(text_at(repo, base, path)), measure(text_at(repo, head, path))
        for name, (lines, branches) in new.items():
            if name not in old:
                fresh.append((lines, branches, path, name))
                continue
            before = old[name]
            if lines > before[0] or branches > before[1]: grew.append((lines - before[0], branches - before[1], path, name, before, (lines, branches)))
    for rows in (grew, fresh): rows.sort(key=lambda row: (-row[0], -row[1], row[2], row[3]))
    names = git(repo, 'log', '--no-merges', '--name-only', '--format=', f'{base}..{head}').split()
    often = Counter(n for n in names if n.endswith(('.gd', '.py', '.json', '.md')))
    earlier = int(git(repo, 'rev-list', '--count', '--no-merges', base))
    commits = git(repo, 'rev-list', '--count', '--no-merges', f'{base}..{head}').strip()
    # The same number of commits before the base, so the two counts can be compared.
    span = min(int(commits), earlier)
    before = Counter(git(repo, 'log', '--no-merges', f'--max-count={span}', '--name-only', '--format=', base).split())
    short = git(repo, 'rev-parse', '--short', base).strip(), git(repo, 'rev-parse', '--short', head).strip()
    out = [f'Compared {short[0]} with {short[1]}: {commits} commits, {len(changed)} game or harness scripts changed, {len(grew)} functions grew, {len(fresh)} functions are new.', '',
           '| Function that grew | Lines before, now | Branches before, now |', '|---|---|---|']
    out += [f'| `{path}` `{name}` | {old[0]}, {new[0]} | {old[1]}, {new[1]} |' for _, _, path, name, old, new in grew[:top]]
    out += ['', '| New function | Lines | Branches |', '|---|---|---|']
    out += [f'| `{path}` `{name}` | {lines} | {branches} |' for lines, branches, path, name in fresh[:top]]
    out += ['', f'| File changed most | Commits now | Commits in the {span} commits before |', '|---|---|---|']
    out += [f'| `{path}` | {count} | {before[path]} |' for path, count in often.most_common(10)]
    return '\n'.join(out) + '\n'


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    parser.add_argument('--repo', type=Path, default=ROOT)
    parser.add_argument('--base', required=True, help='the release before, as a tag or commit')
    parser.add_argument('--head', default='HEAD')
    args = parser.parse_args(argv)
    print(report(args.repo, args.base, args.head), end='')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
