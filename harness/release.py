"""Build candidate release: export, provenance, artifact check, packages, checksums. Never overwrites packages."""
from pathlib import Path
import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_TEMPLATES = Path(os.environ.get('GODOT_TEMPLATES', Path(os.environ.get('APPDATA', Path.home())) / 'Godot/export_templates'))
TEMPLATE_VERSION = '4.7.2.stable'
PRESETS = (('Windows Desktop', 'windows/WorkInMotion.exe'), ('Web', 'web/work-in-motion/index.html'))
WEB_DIR = 'web/work-in-motion'  # the folder the Web preset exports into; the artifact check and Web zip use exactly this
KINDS = ('Source', 'Windows', 'Web', 'Evidence')


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for chunk in iter(lambda: f.read(1 << 20), b''): h.update(chunk)
    return h.hexdigest()


class Plan:
    """Release layout for one build; every path is derived, nothing is touched until run."""
    def __init__(self, build, tag, root=ROOT, outputs=None, work=None, verify_run=None, rereview_run=None,
                 godot='godot', templates=DEFAULT_TEMPLATES):
        self.build, self.tag, self.root = build, tag, Path(root)
        self.outputs = Path(outputs) if outputs else self.root.parent.parent / 'outputs'
        self.work = Path(work) if work else self.root.parent / f'build{build}'
        self.verify_run = Path(verify_run) if verify_run else None
        self.rereview_run = Path(rereview_run) if rereview_run else None
        self.godot, self.templates = godot, Path(templates)
        self.profile = self.root / 'harness' / 'runtime' / f'export{build}'
        self.evidence = self.root / 'harness' / 'evidence' / f'artifact-build{build}'
        self.zips = {k: self.outputs / f'Work-in-Motion-{k}-Build{build}-Candidate.zip' for k in KINDS}
        self.sums = self.outputs / f'Build{build}-Candidate-SHA256SUMS.txt'

    def profile_env(self):
        p = self.profile
        return {'APPDATA': p / 'APPDATA', 'LOCALAPPDATA': p / 'LOCALAPPDATA', 'XDG_DATA_HOME': p / 'XDG_DATA_HOME',
                'XDG_CONFIG_HOME': p / 'XDG_CONFIG_HOME', 'TEMP': p / 'TEMP', 'TMP': p / 'TEMP'}

    def template_dir(self):
        return self.profile / 'APPDATA' / 'Godot' / 'export_templates' / TEMPLATE_VERSION

    def export_cmd(self, preset, rel):
        return [self.godot, '--headless', '--path', str(self.root), '--export-release', preset, str(self.work / rel)]

    def artifact_cmd(self, digest='<source_sha256>'):
        return [sys.executable, '-m', 'harness.artifacts', '--windows', str(self.work / 'windows'), '--web',
                str(self.work / WEB_DIR), '--evidence', str(self.evidence), '--build-source-sha256', digest]

    def archive_cmd(self):
        return ['git', 'archive', '--format=zip', f'--prefix=WorkInMotion-Build{self.build}/', '-o',
                str(self.zips['Source']), self.tag]

    def existing(self):
        return [p for p in list(self.zips.values()) + [self.sums] if p.exists()]

    def evidence_members(self):
        items = [self.verify_run] + ([self.rereview_run] if self.rereview_run else []) + [
            self.evidence, self.root / 'harness' / 'evidence' / 'current-acceptance.json', self.work / 'provenance.json',
            self.work / 'windows-export.log', self.work / 'web-export.log']
        return items

    def dry_run(self):
        yield 'source digest: harness.core.source_digest(root)'
        yield f'copy export templates {self.templates} -> {self.template_dir()} (fail if source missing)'
        yield 'isolated env: ' + ', '.join(f'{k}={v}' for k, v in self.profile_env().items())
        for preset, rel in PRESETS: yield ' '.join(self.export_cmd(preset, rel))
        yield 'digest unchanged? write ' + str(self.work / 'provenance.json') + ' (source_sha256, unchanged, tag, commit)'
        yield ' '.join(self.artifact_cmd())
        yield ' '.join(self.archive_cmd())
        yield f"zip {self.work / 'windows'} -> {self.zips['Windows']}"
        yield f"zip {self.work / WEB_DIR} -> {self.zips['Web']}"
        yield f"zip evidence ({', '.join(q.name for q in self.evidence_members())}) -> {self.zips['Evidence']}"
        yield f'write + self-check {self.sums}'


def refuse_overwrite(plan):
    ex = plan.existing()
    if ex: raise FileExistsError('Refusing to overwrite existing packages: ' + ', '.join(str(p) for p in ex))


def zip_tree(sources, archive, flat=False):
    """Zip files/directories; a directory keeps its name unless flat. Never overwrites."""
    archive = Path(archive)
    if archive.exists(): raise FileExistsError(str(archive))
    archive.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(archive, 'x', zipfile.ZIP_DEFLATED) as z:
        for path in map(Path, sources):
            if not path.exists(): raise FileNotFoundError(f'Missing input: {path}')
            if path.is_file(): z.write(path, path.name); continue
            for f in sorted(path.rglob('*')):
                if f.is_file(): z.write(f, f.relative_to(path).as_posix() if flat else (Path(path.name) / f.relative_to(path)).as_posix())


def write_checksums(files, out):
    out = Path(out)
    if out.exists(): raise FileExistsError(str(out))
    lines = [f'{sha256_file(f)}  {Path(f).name}' for f in files]
    with open(out, 'w', encoding='utf-8', newline='') as f: f.write('\n'.join(lines) + '\n')
    return verify_checksums(out)


def verify_checksums(sums):
    sums = Path(sums)
    n = 0
    for line in sums.read_text(encoding='utf-8').splitlines():
        if not line.strip(): continue
        want, name = line.split('  ', 1)
        f = sums.parent / name
        if not f.exists() or sha256_file(f) != want: raise ValueError(f'Checksum mismatch: {name}')
        n += 1
    if not n: raise ValueError('Empty checksum file')
    return n


def run(cmd, env=None, log=None):
    r = subprocess.run(cmd, cwd=ROOT, env=env, capture_output=True, text=True, encoding='utf-8', errors='replace')
    if log is not None:
        Path(log).parent.mkdir(parents=True, exist_ok=True)
        Path(log).write_text(f'$ {" ".join(map(str, cmd))}\n{r.stdout}\n{r.stderr}\nexit {r.returncode}\n', encoding='utf-8')
    if r.returncode: raise RuntimeError(f'Command failed ({r.returncode}): {" ".join(map(str, cmd))}')
    return r


def execute(p):
    from .core import source_digest
    refuse_overwrite(p)
    if not (p.templates).is_dir(): raise FileNotFoundError(f'Export templates not found: {p.templates}. Set --templates.')
    digest = source_digest(p.root)
    print('source digest', digest)
    for d in p.profile_env().values(): Path(d).mkdir(parents=True, exist_ok=True)
    tdir = p.template_dir()
    if not tdir.is_dir():
        src = p.templates / TEMPLATE_VERSION if (p.templates / TEMPLATE_VERSION).is_dir() else p.templates
        shutil.copytree(src, tdir)
    if not any(tdir.iterdir()): raise FileNotFoundError(f'Export templates empty: {tdir}')
    env = dict(os.environ, **{k: str(v) for k, v in p.profile_env().items()})
    for preset, rel in PRESETS:
        (p.work / rel).parent.mkdir(parents=True, exist_ok=True)
        run(p.export_cmd(preset, rel), env, p.work / (rel.split('/')[0] + '-export.log'))
    unchanged = source_digest(p.root) == digest
    commit = subprocess.run(['git', 'rev-parse', '--short', p.tag], cwd=p.root, capture_output=True, text=True).stdout.strip()
    with open(p.work / 'provenance.json', 'w', encoding='utf-8', newline='') as f:
        json.dump({'source_sha256': digest, 'unchanged': unchanged, 'tag': p.tag, 'commit': commit}, f, indent=1)
    if not unchanged: raise RuntimeError('Source digest changed during export')
    run(p.artifact_cmd(digest))
    p.outputs.mkdir(parents=True, exist_ok=True)
    run(p.archive_cmd())
    notices = [p.root / 'THIRD_PARTY_NOTICES.md', p.root / 'licenses']  # the packages ship the Godot runtime, so its licences ship too
    zip_tree([p.work / 'windows', *notices], p.zips['Windows'], flat=True)
    zip_tree([p.work / WEB_DIR, *notices], p.zips['Web'], flat=True)
    zip_tree(p.evidence_members(), p.zips['Evidence'])
    print('checksums verified:', write_checksums(list(p.zips.values()), p.sums))


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--build', type=int, required=True)
    ap.add_argument('--tag', required=True, help='git tag of the candidate source, e.g. candidate-build12')
    ap.add_argument('--verify-run', type=Path, required=True, help='verify-run evidence folder')
    ap.add_argument('--rereview-run', type=Path, help='optional re-review folder')
    ap.add_argument('--root', type=Path, default=ROOT)
    ap.add_argument('--outputs', type=Path)
    ap.add_argument('--work', type=Path)
    ap.add_argument('--godot', default=os.environ.get('GODOT_BIN', 'godot'))
    ap.add_argument('--templates', type=Path, default=DEFAULT_TEMPLATES)
    ap.add_argument('--dry-run', action='store_true', help='print steps only; touches nothing')
    a = ap.parse_args(argv)
    p = Plan(a.build, a.tag, a.root, a.outputs, a.work, a.verify_run, a.rereview_run, a.godot, a.templates)
    try:
        refuse_overwrite(p)
        if a.dry_run:
            for i, s in enumerate(p.dry_run(), 1): print(f'{i}. {s}')
            return 0
        execute(p)
    except (OSError, RuntimeError, ValueError) as e:
        print('RELEASE FAILED:', e)
        return 1
    return 0


if __name__ == '__main__': raise SystemExit(main())
