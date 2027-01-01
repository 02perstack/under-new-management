"""Build candidate release: export, provenance, artifact check, packages, manifest, checksums. Never overwrites packages."""
from pathlib import Path
import argparse
import hashlib
import json
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import zipfile

from . import real_pack, release_record, sbom

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_TEMPLATES = Path(os.environ.get('GODOT_TEMPLATES', Path(os.environ.get('APPDATA', Path.home())) / 'Godot/export_templates'))
TEMPLATE_VERSION = '4.7.2.stable'
PRESETS = (('Windows Desktop', 'windows/UnderNewManagement.exe'), ('Web', 'web/under-new-management/index.html'))
WEB_DIR = 'web/under-new-management'  # the folder the Web preset exports into; the artifact check and Web zip use exactly this
KINDS = ('Source', 'Windows', 'Web', 'Evidence')
# Shipped in every payload at the same relative path, so the links inside THIRD_PARTY_NOTICES.md resolve.
# The whole Training folder ships with them (shipped()): the workshop guides link its scenario files.
NOTICES = ('LICENSE', 'THIRD_PARTY_NOTICES.md', 'licenses/GODOT-LICENSE.txt', 'licenses/GODOT-COPYRIGHT.txt',
           'Art/Fonts/Baloo2-OFL.txt', 'Art/Fonts/Nunito-OFL.txt', 'Art/Fonts/STIX-OFL.txt', 'docs/LAUNCH_GUIDE.md', 'docs/SUPPORT_GUIDE.md',
           'docs/WHO_IT_IS_NOT_FOR.md',  # #1542: the launch guide sends readers here before the download
           'docs/KNOWN_LIMITATIONS.md', 'docs/RELEASE_NOTES.md', 'docs/PERFORMANCE.md', 'Training/Workshop.md', 'Training/Transfer-Session.md', 'Training/Playtest-feedback.md')

# #1019: the player documents that must name the version being packaged.
VERSION_DOCS = ('docs/RELEASE_NOTES.md', 'docs/KNOWN_LIMITATIONS.md', 'docs/LAUNCH_GUIDE.md', 'docs/SUPPORT_GUIDE.md')

FONTS = ('.ttf', '.otf', '.woff', '.woff2')
ASSETS = FONTS + ('.png', '.jpg', '.jpeg', '.webp', '.svg', '.gif', '.ico', '.wav', '.ogg', '.mp3', '.mp4', '.webm', '.glb')
# A player's own files (the user:// names in game/), credentials and logs.
PRIVATE = re.compile(r"""(^|/)(
    (first_shift|smoke|autosave|save_\d+)(\.backup|\.pending)?\.json | (learner_record|test_log|content-packs|calibration|brand)\.json | site_designer_plan\.json(\.typed\.txt)? |
    factory_(blueprints?|comparison)\.\w+ | seeded-challenge-rankings[^/]* | workshop-result-[^/]* |
    (campaign_progress|casual_progress|scenario_stars|shell_settings|view_settings|ghost_trial_setups|export_credentials)\.cfg |
    [^/]*\.save(\.[^/]*)? | # market, class and learner saves, their backups and damaged copies
    \.env[^/]* | [^/]*\.(log|pem|key|pfx|p12) | settings\.local\.json |
    (saves|user-data|class_results|cohort|ghost_experiments|ghost_variants|underlays|gallery|earlier_plans|\.claude)/.* )$""", re.X)
SECRETS = re.compile(rb'BEGIN [A-Z ]*PRIVATE KEY|ghp_[A-Za-z0-9]{36}|github_pat_\w{40}|AKIA[0-9A-Z]{16}|sk-ant-[\w-]{32}')
HOME_PATH = re.compile(rb'[A-Za-z]:[\\/]{1,2}Users[\\/]{1,2}\w|(?<!\w)/home/[a-z]\w*/|/Users/[A-Z]\w*/')
NOT_IN_PACK = ('docs/', 'fixtures/', 'harness/', 'tests/')


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for chunk in iter(lambda: f.read(1 << 20), b''): h.update(chunk)
    return h.hexdigest()


def shipped(root):
    root = Path(root)
    training = [p.relative_to(root).as_posix() for p in sorted((root / 'Training').rglob('*')) if p.is_file()]
    return list(dict.fromkeys([*NOTICES, *training]))


def stage_notices(root, dest):
    for name in shipped(root):
        (Path(dest) / name).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(Path(root) / name, Path(dest) / name)


PARTS, SUMS, CHECK = 'PARTS.spdx.json', 'CHECKSUMS.txt', 'Check-Package.ps1'


def package_extras(root, name, version, commit, members):
    """#1557: what every package holds about itself: its parts, a script that compares the files offline, and their checksums
    in the form that `sha256sum -c` reads. members: {path: sha256} of everything else in the package."""
    extras = {PARTS: json.dumps(sbom.build(root, version, commit, {name: None}, TEMPLATE_VERSION), indent=1, ensure_ascii=False).encode(),
              CHECK: (Path(__file__).with_name(CHECK)).read_bytes()}
    sums = {**members, **{n: hashlib.sha256(data).hexdigest() for n, data in extras.items()}}
    return {**extras, SUMS: ''.join(f'{digest}  {path}\n' for path, digest in sorted(sums.items())).encode()}


def check_notices(archive, root, prefix=''):
    with zipfile.ZipFile(archive) as z:
        names = set(z.namelist())
        for name in shipped(root):
            if prefix + name not in names or z.read(prefix + name) != (Path(root) / name).read_bytes():
                raise ValueError(f'Notice missing or changed in {Path(archive).name}: {name}')


def game_version(root):
    m = re.search(r'^config/version="([^"]+)"', (Path(root) / 'project.godot').read_text(encoding='utf-8'), re.M)
    if not m: raise ValueError('project.godot has no config/version')
    return m.group(1)


def check_versions(root):
    """Every player document names the version in project.godot (#1018, #1019); returns it."""
    version = game_version(root)
    named = re.compile(r'(?<![\w-])' + re.escape(version) + r'(?![\w-])')
    stale = [d for d in VERSION_DOCS if not named.search((Path(root) / d).read_text(encoding='utf-8'))]
    if stale: raise ValueError(f'These documents do not name version {version}: ' + ', '.join(stale))
    return version


def mark_preview(folder, commit):
    """Mark a Web export as the public development preview (preview.yml): the page and the game show this commit.
    No other build is marked, so the packages and the version 1 website never show it."""
    page = Path(folder) / 'index.html'
    text, empty = page.read_text(encoding='utf-8'), "window.unmPreview = '';"
    if not re.fullmatch(r'[0-9a-f]{7,40}', commit): raise ValueError(f'Not a commit: {commit}')
    if text.count(empty) != 1: raise ValueError('index.html has no single place for the preview mark')
    page.write_text(text.replace(empty, f"window.unmPreview = '{commit[:7]}';"), encoding='utf-8', newline='\n')


def check_site(folder, root=ROOT):
    """The website (pages.yml, preview.yml) is exported apart from the packages; give it the same notice and private-data gate (#1021)."""
    with tempfile.TemporaryDirectory() as temp:
        archive = Path(temp) / 'site.zip'
        zip_tree([folder], archive, flat=True)
        check_notices(archive, root)
        check_private(archive)


def uncovered_assets(names, notices):
    """Fonts, pictures and sounds that no backticked path in the notices covers. A font must be named itself."""
    covered = [c.rstrip('/') for c in re.findall(r'`([^`\s]*/[^`]*)`', notices)]
    return [n for n in names if n.lower().endswith(ASSETS) and n not in covered
            and (n.lower().endswith(FONTS) or not any(n.startswith(c + '/') for c in covered))]


def pck_files(data):
    """Path and MD5 of each file in a Godot 4.7 resource pack."""
    if data[:4] != b'GDPC' or struct.unpack_from('<I', data, 4)[0] != 4: raise ValueError('Unknown resource pack format')
    offset = struct.unpack_from('<Q', data, 32)[0]
    count, offset, found = struct.unpack_from('<I', data, offset)[0], offset + 4, {}
    for _ in range(count):
        length = struct.unpack_from('<I', data, offset)[0]
        name = data[offset + 4:offset + 4 + length].rstrip(b'\0').decode().removeprefix('res://')
        found[name] = data[offset + 4 + length + 16:offset + 4 + length + 32].hex()
        offset += 4 + length + 36  # offset, size, md5, flags
    return found


def check_private(archive, prefix=''):
    """No player's saves or settings, no credentials, logs or personal home folders. fixtures/ holds made-up
    test saves and tests/ made-up paths; both ship in the source package only, never inside the game."""
    bad = []
    with zipfile.ZipFile(archive) as z:
        for member in z.namelist():
            name = member.removeprefix(prefix)
            if member.endswith('/'): continue
            if PRIVATE.search(name): bad.append(name)
            if name.endswith(('.exe', '.wasm')): continue  # the engine, from the checksum-pinned templates
            data = z.read(member)
            if name.endswith('.pck'):
                bad += [f'{name}: {n}' for n in pck_files(data) if PRIVATE.search(n) or n.startswith(NOT_IN_PACK)]
            if SECRETS.search(data): bad.append(name + ': credential')
            if not name.startswith('tests/') and HOME_PATH.search(data): bad.append(name + ': home folder path')
            if name.endswith('.json') and not name.startswith('fixtures/') and b'"current":' in data and b'"ghost":' in data:
                bad.append(name + ': looks like a save')
    if bad: raise ValueError(f'Private data in {Path(archive).name}: ' + ', '.join(bad[:20]))


def require_candidate(root, ref):
    """The export reads the working tree and the source zip reads the ref, so both must be one clean commit."""
    def git(*args):
        r = subprocess.run(['git', *args], cwd=root, capture_output=True, text=True)
        if r.returncode: raise ValueError(f'git {" ".join(args)} failed: {r.stderr.strip()}')
        return r.stdout.strip()
    commit, head = git('rev-parse', '--verify', ref + '^{commit}'), git('rev-parse', 'HEAD')
    if commit != head: raise ValueError(f'Candidate {ref} is {commit} but the checkout is {head}')
    # shortcut: ignored files are not seen here and could reach an export; release from a fresh checkout (CI does).
    dirty = git('status', '--porcelain', '--untracked-files=all')
    if dirty: raise ValueError('Working tree is not clean:\n' + dirty)
    return commit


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
        self.zips = {k: self.outputs / f'UnderNewManagement-{k}-Build{build}-Candidate.zip' for k in KINDS}
        self.sums = self.outputs / f'Build{build}-Candidate-SHA256SUMS.txt'
        self.manifest = self.outputs / f'Build{build}-Candidate-MANIFEST.json'
        self.sbom = self.outputs / f'Build{build}-Candidate-SBOM.spdx.json'
        self.record = self.outputs / f'Build{build}-Candidate-RECORD.md'

    def profile_env(self):
        p = self.profile
        return {'APPDATA': p / 'APPDATA', 'LOCALAPPDATA': p / 'LOCALAPPDATA', 'XDG_DATA_HOME': p / 'XDG_DATA_HOME',
                'XDG_CONFIG_HOME': p / 'XDG_CONFIG_HOME', 'TEMP': p / 'TEMP', 'TMP': p / 'TEMP'}

    def template_dir(self):
        return self.profile / 'APPDATA' / 'Godot' / 'export_templates' / TEMPLATE_VERSION

    def import_cmd(self):
        return [self.godot, '--headless', '--path', str(self.root), '--import']

    def export_cmd(self, preset, rel):
        return [self.godot, '--headless', '--path', str(self.root), '--export-release', preset, str(self.work / rel)]

    def artifact_cmd(self, digest='<source_sha256>'):
        return [sys.executable, '-m', 'harness.artifacts', '--windows', str(self.work / 'windows'), '--web',
                str(self.work / WEB_DIR), '--evidence', str(self.evidence), '--build-source-sha256', digest]

    def archive_cmd(self):
        return ['git', 'archive', '--format=zip', f'--prefix=UnderNewManagement-Build{self.build}/', '-o',
                str(self.zips['Source']), self.tag]

    def existing(self):
        return [p for p in list(self.zips.values()) + [self.sums, self.manifest, self.sbom, self.record] if p.exists()]

    def evidence_members(self):
        items = [self.verify_run] + ([self.rereview_run] if self.rereview_run else []) + [
            self.evidence, self.root / 'harness' / 'evidence' / 'current-acceptance.json', self.work / 'provenance.json',
            self.work / 'windows-export.log', self.work / 'web-export.log']
        return items

    def dry_run(self):
        yield f'require clean tree and {self.tag} == HEAD (before and after export)'
        yield 'version: project.godot config/version, named in ' + ', '.join(VERSION_DOCS) + '; recorded in the manifest'
        yield ' '.join(self.import_cmd())
        yield 'source digest: harness.core.source_digest(root)'
        yield f'copy export templates {self.templates} -> {self.template_dir()} (fail if source missing)'
        yield 'isolated env: ' + ', '.join(f'{k}={v}' for k, v in self.profile_env().items())
        for preset, rel in PRESETS: yield ' '.join(self.export_cmd(preset, rel))
        yield 'digest unchanged? write ' + str(self.work / 'provenance.json') + ' (source_sha256, unchanged, tag, commit)'
        yield ' '.join(self.artifact_cmd())
        yield ' '.join(self.archive_cmd())
        yield 'add to Windows and Web payloads: ' + ', '.join(NOTICES) + ', Training/'
        yield f'add to the Source, Windows and Web packages: {PARTS}, {CHECK}, {SUMS}'
        yield f"zip {self.work / 'windows'} -> {self.zips['Windows']}"
        yield f"zip {self.work / WEB_DIR} -> {self.zips['Web']}"
        yield 'check that the Source, Windows and Web zips name one version (harness.package_versions)'
        yield f"zip evidence ({', '.join(q.name for q in self.evidence_members())}) -> {self.zips['Evidence']}"
        yield f'check notices, asset cover and private data in the Source, Windows and Web zips; write {self.manifest}'
        yield f'write the parts list {self.sbom} (harness.sbom)'
        yield f'write the record of this version {self.record} (harness.release_record)'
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


def write_manifest(p, commit, digest, version):
    packages = {}
    for archive in p.zips.values():
        with zipfile.ZipFile(archive) as z:
            members = {n: hashlib.sha256(z.read(n)).hexdigest() for n in z.namelist() if not n.endswith('/')}
        packages[archive.name] = {'sha256': sha256_file(archive), 'files': members}
    with open(p.manifest, 'x', encoding='utf-8', newline='') as f:
        json.dump({'build': p.build, 'version': version, 'tag': p.tag, 'commit': commit, 'source_sha256': digest, 'packages': packages}, f, indent=1)


def run(cmd, env=None, log=None, cwd=ROOT):
    r = subprocess.run(cmd, cwd=cwd, env=env, capture_output=True, text=True, encoding='utf-8', errors='replace')
    if log is not None:
        Path(log).parent.mkdir(parents=True, exist_ok=True)
        Path(log).write_text(f'$ {" ".join(map(str, cmd))}\n{r.stdout}\n{r.stderr}\nexit {r.returncode}\n', encoding='utf-8')
    if r.returncode: raise RuntimeError(f'Command failed ({r.returncode}): {" ".join(map(str, cmd))}\n{(r.stdout + r.stderr)[-3000:]}')
    return r


def execute(p):
    from .artifacts import files, verify_zip
    from .core import source_digest
    from .package_versions import check_packages  # it imports this module
    refuse_overwrite(p)
    if not (p.templates).is_dir(): raise FileNotFoundError(f'Export templates not found: {p.templates}. Set --templates.')
    commit = require_candidate(p.root, p.tag)
    version = check_versions(p.root)
    for d in (p.work / 'windows', p.work / WEB_DIR):
        if d.exists() and any(d.iterdir()): raise FileExistsError(f'Stale export folder would be packaged: {d}')
    for d in p.profile_env().values(): Path(d).mkdir(parents=True, exist_ok=True)
    tdir = p.template_dir()
    if not tdir.is_dir():
        src = p.templates / TEMPLATE_VERSION if (p.templates / TEMPLATE_VERSION).is_dir() else p.templates
        shutil.copytree(src, tdir)
    if not any(tdir.iterdir()): raise FileNotFoundError(f'Export templates empty: {tdir}')
    env = dict(os.environ, **{k: str(v) for k, v in p.profile_env().items()})
    run(p.import_cmd(), env, p.work / 'import.log', p.root)
    digest = source_digest(p.root)
    print('source digest', digest)
    for preset, rel in PRESETS:
        (p.work / rel).parent.mkdir(parents=True, exist_ok=True)
        run(p.export_cmd(preset, rel), env, p.work / (rel.split('/')[0] + '-export.log'), p.root)
    print('realistic pictures', real_pack.pack_all(p.work / WEB_DIR, p.root).name)
    unchanged = source_digest(p.root) == digest
    with open(p.work / 'provenance.json', 'w', encoding='utf-8', newline='') as f:
        json.dump({'source_sha256': digest, 'unchanged': unchanged, 'tag': p.tag, 'commit': commit}, f, indent=1)
    if not unchanged: raise RuntimeError('Source digest changed during export')
    require_candidate(p.root, commit)
    run(p.artifact_cmd(digest), cwd=p.root)
    p.outputs.mkdir(parents=True, exist_ok=True)
    run(p.archive_cmd(), cwd=p.root)
    prefix = f'UnderNewManagement-Build{p.build}/'
    with zipfile.ZipFile(p.zips['Source'], 'a', zipfile.ZIP_DEFLATED) as z:
        members = {n.removeprefix(prefix): hashlib.sha256(z.read(n)).hexdigest() for n in z.namelist() if not n.endswith('/')}
        for name, data in package_extras(p.root, p.zips['Source'].name, version, commit, members).items(): z.writestr(prefix + name, data)
    check_notices(p.zips['Source'], p.root, prefix)
    check_private(p.zips['Source'], prefix)
    with zipfile.ZipFile(p.zips['Source']) as z:
        missing = uncovered_assets([n.removeprefix(prefix) for n in z.namelist()],
                                   (p.root / 'THIRD_PARTY_NOTICES.md').read_text(encoding='utf-8'))
    if missing: raise ValueError('Not covered by THIRD_PARTY_NOTICES.md: ' + ', '.join(missing[:20]))
    for kind, folder in (('Windows', p.work / 'windows'), ('Web', p.work / WEB_DIR)):
        stage_notices(p.root, folder)
        for name, data in package_extras(p.root, p.zips[kind].name, version, commit, files(folder)).items(): (folder / name).write_bytes(data)
        zip_tree([folder], p.zips[kind], flat=True)
        verify_zip(p.zips[kind], files(folder))
        check_notices(p.zips[kind], p.root)
        check_private(p.zips[kind])
    # #1018: read the finished zips, not the working tree; a mismatch leaves no manifest or checksums.
    packaged = check_packages({k: p.zips[k] for k in ('Source', 'Windows', 'Web')})
    if packaged != version: raise ValueError(f'Source package names version {packaged}, the checkout names {version}')
    zip_tree(p.evidence_members(), p.zips['Evidence'])
    write_manifest(p, commit, digest, version)
    sbom.write(p.sbom, p.root, version, commit, {p.zips[k].name: sha256_file(p.zips[k]) for k in ('Source', 'Windows', 'Web')}, TEMPLATE_VERSION)
    packed = [n.removesuffix('.import') for pck in sorted(p.work.glob('**/*.pck')) for n in pck_files(pck.read_bytes()) if n.endswith('.import')]
    differences = sbom.compare(json.loads(p.sbom.read_text(encoding='utf-8')), json.loads(p.manifest.read_text(encoding='utf-8')), packed)
    if differences: raise ValueError('The parts list and the packages differ: ' + '; '.join(differences[:10]))
    with open(p.record, 'x', encoding='utf-8', newline='') as f: f.write(release_record.text(p.root, json.loads(p.manifest.read_text(encoding='utf-8'))))
    print('checksums verified:', write_checksums([*p.zips.values(), p.manifest, p.sbom, p.record], p.sums))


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
