"""#1545: one page about one version: its number, source, packages, changes, checks, open points, known faults, contact and who accepted it.

Written by harness.release beside the packages. It only repeats what other records say: a check without evidence stays open,
and a person appears only when a signed gate record names them.
"""
import posixpath
import re
from pathlib import Path

from .core import GATE_EVIDENCE, _gate_error, read_json, release_status, safe_path

ISSUES = 'https://github.com/02perstack/under-new-management/issues/new/choose'
ADVISORIES = 'https://github.com/02perstack/under-new-management/security/advisories/new'
SOURCE = 'https://github.com/02perstack/under-new-management/blob'
NOBODY = '**Nobody has accepted this version.** No signed review names a person for it.'


def signatures(root, gates):
    """(gate, person, role) from the evidence of gates that hold. A record that fails its gate signs nothing."""
    signed = []
    for gate in gates:
        if not isinstance(gate, dict) or gate.get('id') not in GATE_EVIDENCE or gate.get('status') != 'verified' or _gate_error(root, gate): continue
        if GATE_EVIDENCE[gate['id']] == 'harness-verify': continue  # a machine report, no person
        signed.append((gate['id'], read_json(safe_path(root, gate['evidence']))['reviewer'], 'reviewer'))
    return signed


def open_points(checklist):
    """The unticked rows of docs/V1_RELEASE_CHECKLIST.md, as written there."""
    return [re.sub(r'\s+', ' ', m).strip() for m in re.findall(r'^\| \[ \] (.+?) \|', checklist, re.M)]


def changes(changelog, version):
    """(heading, entries) of this version in CHANGELOG.md. A version without a section of its own is still under Unreleased."""
    parts = re.split(r'^## (.+)$', changelog, flags=re.M)
    sections = dict(zip(parts[1::2], parts[2::2]))
    heading = next((h for h in sections if h.split()[0].strip('[],') == version), 'Unreleased')
    return heading, re.findall(r'^- .+$', sections.get(heading, ''), re.M)


def absolute(entry, commit, folder=''):
    """The record lies beside the packages, not in the repository, so a link to a file of the repository names its revision."""
    return re.sub(r'\]\((?![a-z]+:|#)([^)\s]+)\)', lambda m: f']({SOURCE}/{commit}/{posixpath.normpath(folder + m[1])})', entry)


def text(root, manifest, release='v1'):
    root = Path(root)
    status = release_status(root, release)
    why = {b['id']: b['reason'] for b in status['blockers']}
    checklist = root / 'docs/V1_RELEASE_CHECKLIST.md'
    waiting = open_points(checklist.read_text(encoding='utf-8')) if checklist.is_file() else []
    signed = signatures(root, status['gates'])
    changelog = root / 'CHANGELOG.md'
    heading, changed = changes(changelog.read_text(encoding='utf-8'), manifest['version']) if changelog.is_file() else ('Unreleased', [])
    changed = [absolute(entry, manifest['commit']) for entry in changed]
    waiting = [absolute(point, manifest['commit'], 'docs/') for point in waiting]
    lines = [f"# Record of version {manifest['version']}", '',
             'State: ' + ('every release gate holds; publishing still needs the owner' if status['release_verified'] else '**not a release**, because the checks below are open'), '',
             '| | |', '|---|---|', f"| Version | {manifest['version']} |", f"| Build | {manifest['build']} |",
             f"| Source revision | `{manifest['commit']}` |", f"| Checksum of the source | `{manifest['source_sha256']}` |", '',
             '## Packages', '', '| File | SHA-256 |', '|---|---|',
             *(f"| {name} | `{package['sha256']}` |" for name, package in manifest['packages'].items()), '',
             '## What changed', '', *([] if heading != 'Unreleased' else ['The changelog has no section for this version yet. These are its unreleased entries.', '']),
             *(changed or ['No change is recorded.']), '',
             '## Checks', '', '| Release gate | Result |', '|---|---|',
             *(f"| {gate} | {'open: ' + why[gate] if gate in why else 'holds'} |" for gate in dict.fromkeys([g['id'] for g in status['gates'] if isinstance(g, dict) and g.get('id') in GATE_EVIDENCE and not g['id'].startswith('V')] + list(why))), '',
             '## Accepted by', '',
             *([f'- {who} ({role}), for {gate}' for gate, who, role in signed] or [NOBODY]), '',
             f'## Not met yet: {len(waiting)} points of the version 1 checklist', '', *(f'- {point}' for point in waiting), '',
             '## Known faults', '', 'The package holds them in `docs/KNOWN_LIMITATIONS.md`, as they were known for this revision.', '',
             '## Report a fault', '', f'- A fault: {ISSUES}. `docs/SUPPORT_GUIDE.md` in the package says what to include. An issue is public.',
             f'- A security problem: privately, at {ADVISORIES}.',
             f"- Name version {manifest['version']} and the source revision above. One person reads the reports, and no answer time is promised.", '']
    return '\n'.join(lines)
