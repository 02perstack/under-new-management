"""Symbol-level review binding for GDScript sources (HAR-011).

A review record may bind ``{"path": "main.gd", "symbol": "save_game", "sha256": ...}`` instead of
the whole file. The hash covers that top-level declaration's normalised text, so an edit elsewhere
in the file leaves the record valid while an edit to (or removal of) the bound code stales it.
Records without ``symbol`` keys are file-bound and checked exactly as before.

Units: every top-level ``func``/``static func``, ``var``/``const``/``enum``/``signal`` and inner
``class`` is one symbol, named by its identifier; ``extends``/``class_name``/``@tool`` and any other
top-level statement form the ``<header>`` symbol, which every symbol binding of a file includes.
A unit runs from its first line (preceding own-line annotations included) to the line before the
next top-level unit, with trailing blank and comment lines dropped; bracket continuation is honoured.

Normalisation (whitespace choice): CRLF becomes LF, trailing whitespace and blank lines are
dropped. Leading indentation is kept because it is semantic in GDScript, and comments inside a
unit are kept (conservative: a comment edit inside a bound function stales the record). So a
whitespace-only edit that only adds or removes blank lines or trailing spaces keeps the record
valid; a re-indentation stales it.

Dependency closure: binding a name also binds every same-file symbol whose identifier appears in
its text (identifiers inside strings count, covering ``call("name")``), transitively. A bound
``var``'s hash also covers the sorted names of every function that assigns or mutates it, and
those writer functions are bound too, so a new or edited writer of shared state stales the
record. Cross-file effects are bound only through the record's other sources, as with file
binding; the fresh proof rerun on re-review remains the behavioural backstop.
"""
from __future__ import annotations

import argparse
import json
import re
import subprocess
from functools import lru_cache
from pathlib import Path

from .core import digest, locate

HEADER = '<header>'
IDENT = re.compile(r'[A-Za-z_]\w*')
DECL = re.compile(r'^(?:@\w+(?:\([^)]*\))?\s+)*(?:static\s+)?(func|var|const|enum|signal|class)\s+([A-Za-z_]\w*)')
MUTATORS = ('append|append_array|push_back|push_front|pop_back|pop_front|pop_at|insert|erase|clear|'
            'merge|remove_at|resize|fill|sort|sort_custom|shuffle|reverse|assign|set|make_read_only')


def normalise(lines):
    return '\n'.join(line.rstrip() for line in lines if line.strip())


def _depth_delta(line):
    code = re.sub(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'', '""', line)
    code = code.split('#', 1)[0]
    return sum(code.count(c) for c in '([{') - sum(code.count(c) for c in ')]}')


def units(text):
    """Return {name: (kind, normalised_text)} plus the header under HEADER (memoised, read-only)."""
    return _units(text)


@lru_cache(maxsize=256)
def _units(text):
    lines = text.replace('\r\n', '\n').replace('\r', '\n').split('\n')
    starts, depth, pending = [], 0, None
    for number, line in enumerate(lines):
        top = depth == 0 and line[:1] not in ('', ' ', '\t', '#') and line.strip()
        if top:
            stripped = line.strip()
            if re.fullmatch(r'@\w+(\([^)]*\))?', stripped) and stripped not in ('@tool', '@abstract'):
                pending = number if pending is None else pending   # own-line annotation joins the next unit
            else:
                starts.append(number if pending is None else pending); pending = None
        depth = max(0, depth + _depth_delta(line))
    table, header = {}, []
    for position, start in enumerate(starts):
        end = starts[position+1] if position+1 < len(starts) else len(lines)
        chunk = lines[start:end]
        while chunk and (not chunk[-1].strip() or chunk[-1].lstrip().startswith('#')):
            chunk.pop()
        first = next((l for l in chunk if not l.startswith('@') or DECL.match(l)), chunk[0] if chunk else '')
        match = DECL.match(first.strip()) if first else None
        if match is None:
            match = DECL.match(' '.join(l.strip() for l in chunk))
        if match:
            kind, name = match.groups()
            previous = table.get(name)
            body = normalise(chunk)
            table[name] = (kind, previous[1] + '\n' + body if previous else body)
        else:
            header.extend(chunk)
    table[HEADER] = ('header', normalise(header))
    return table


def _writes(name, body):
    pattern = (r'(?<![\w.])(?:self\.)?' + re.escape(name) + r'\s*(?:\[[^\]\n]*\]\s*|\.\w+\s*)*'
               r'(?:[-+*/%&|^]|<<|>>|\*\*)?=(?!=)')
    mutate = r'(?<![\w.])(?:self\.)?' + re.escape(name) + r'(?:\.\w+|\[[^\]\n]*\])*\.(?:' + MUTATORS + r')\s*\('
    return bool(re.search(pattern, body) or re.search(mutate, body))


_IDENTS, _WRITERS = {}, {}


def _idents(body):
    if body not in _IDENTS: _IDENTS[body] = frozenset(IDENT.findall(body))
    return _IDENTS[body]


def writers(table, name):
    key = (id(table), name)
    held = _WRITERS.get(key)
    if held is None or held[0] is not table:   # the held reference stops id reuse after eviction
        held = _WRITERS[key] = (table, sorted(n for n, (kind, body) in table.items()
                                if kind == 'func' and name in _idents(body) and _writes(name, body)))
    return held[1]


def symbol_hash(table, name):
    if name not in table: return None
    kind, body = table[name]
    if kind == 'var':
        body += '\nwriters:' + ','.join(writers(table, name))
    return digest((kind + ':' + body).encode())


def closure(table, roots):
    bound, pending = set(), [r for r in roots if r in table]
    while pending:
        name = pending.pop()
        if name in bound: continue
        bound.add(name)
        kind, body = table[name]
        pending.extend(t for t in _idents(body) if t in table and t not in bound)
        if kind == 'var': pending.extend(w for w in writers(table, name) if w not in bound)
    return sorted(bound | ({HEADER} if bound else set()))


def bind_text(path, text, roots):
    """Symbol refs for ``path`` closed over ``roots``; [] when no root is declared in the file."""
    table = units(text)
    return [dict(path=path, symbol=name, sha256=symbol_hash(table, name)) for name in closure(table, roots)]


def label(ref):
    return ref['path'] + ('#' + ref['symbol'] if ref.get('symbol') else '')


def ref_matches(root, ref):
    """True when a file ref's bytes or a symbol ref's normalised declaration still match."""
    path = locate(Path(root), ref['path'])
    if not path.is_file(): return False
    data = path.read_bytes()
    if not ref.get('symbol'): return digest(data) == ref['sha256']
    return symbol_hash(units(data.decode('utf-8', 'replace')), ref['symbol']) == ref['sha256']


def test_files(command):
    out = []
    for part in command or []:
        text = str(part).replace('\\', '/')
        if text.endswith('.gd'): out.append(text[len('res://'):] if text.startswith('res://') else text)
    return list(dict.fromkeys(out))


def derive(sources, read, basis, finding, command, explicit=()):
    """Bindings for a new record. ``sources`` are file paths, ``read(path)`` returns current text.

    Roots = identifiers the reviewer's basis cites + identifiers used inside every proof test
    function the finding names (+ explicit ``path#symbol`` entries). The closure is then taken
    across the record's sources to a fixpoint: identifiers in any bound symbol (or in a source
    that fell back to the whole file) become roots for the other sources, so a call from one
    source into another is bound too. A ``.gd`` source with no root declared in it, and every
    non-``.gd`` source, binds the whole file. Test files named by the command are always bound
    whole. Never returns an empty binding for a source.
    """
    tests = [t for t in test_files(command) if read(t) is not None]
    texts = {p: read(p) for p in dict.fromkeys(list(sources) + tests)}
    texts = {p: t for p, t in texts.items() if t is not None}
    roots = set(IDENT.findall(basis or ''))
    claim = set(IDENT.findall(finding or ''))
    for test in tests:
        table = units(texts[test])
        for name in claim & set(table):
            if table[name][0] == 'func': roots |= _idents(table[name][1])
    for item in explicit:
        roots.add(item.partition('#')[2])
    symbolic = [p for p in texts if p.endswith('.gd') and p not in tests]
    whole = [p for p in texts if p not in symbolic]
    bound = {}
    while True:
        grown = False
        for path in symbolic:
            if path in whole: continue
            table = units(texts[path])
            names = closure(table, roots)
            if names != bound.get(path):
                bound[path] = names; grown = True
                for name in names: roots |= _idents(table[name][1])
        if not grown:
            fallback = [p for p in symbolic if p not in whole and not bound.get(p)]
            if not fallback: break
            for path in fallback:   # nothing cited here: bind the whole file and follow its calls
                whole.append(path); bound.pop(path, None)
                roots |= _idents(texts[path])
    refs = []
    for path in symbolic:
        if path in bound:
            table = units(texts[path])
            refs.extend(dict(path=path, symbol=n, sha256=symbol_hash(table, n)) for n in bound[path])
    return refs, [p for p in texts if p in whole]


# --- simulation only: never writes review records -------------------------------------------

def _git_text(repo, rev, path):
    proc = subprocess.run(['git', 'show', f'{rev}:{path}'], cwd=repo, capture_output=True)
    return proc.stdout.decode('utf-8', 'replace') if proc.returncode == 0 else None


def estimate(repo, reviews, base, head):
    """Count records stale for base..head under file binding vs simulated symbol binding."""
    cache = {}
    def text(rev, path):
        if (rev, path) not in cache: cache[(rev, path)] = _git_text(repo, rev, path)
        return cache[(rev, path)]
    file_stale = symbol_stale = total = whole_fallbacks = 0
    for review in reviews:
        for record in json.loads(Path(review).read_text(encoding='utf-8-sig')).get('records', []):
            paths = [s['path'] for s in record.get('sources', [])]
            total += 1
            if any(text(base, p) != text(head, p) for p in paths): file_stale += 1
            refs, whole = derive(paths, lambda p: text(base, p), record.get('review_basis', ''),
                                 record.get('finding', ''), record.get('command'))
            whole_fallbacks += sum(p.endswith('.gd') and p not in test_files(record.get('command')) for p in whole)
            stale = any(text(base, p) != text(head, p) for p in whole)
            for ref in refs:
                current = text(head, ref['path'])
                if current is None or symbol_hash(units(current), ref['symbol']) != ref['sha256']:
                    stale = True; break
            symbol_stale += stale
    return dict(base=base, head=head, records=total, stale_file_binding=file_stale,
                stale_symbol_binding=symbol_stale, gd_sources_fallen_back_to_whole_file=whole_fallbacks,
                note='Simulation: bindings derived at base from each record\'s basis/finding/command; no record rewritten.')


def main(argv=None):
    parser = argparse.ArgumentParser(description='Simulate symbol binding staleness (no records are written).')
    parser.add_argument('--repo', type=Path, default=Path('.'))
    parser.add_argument('--base', required=True); parser.add_argument('--head', required=True)
    parser.add_argument('reviews', nargs='+', type=Path)
    args = parser.parse_args(argv)
    print(json.dumps(estimate(args.repo, args.reviews, args.base, args.head), indent=2))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
