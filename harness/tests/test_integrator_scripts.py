import contextlib
import io
import json
import os
import shutil
import subprocess
import tempfile
import unittest
import zipfile
from pathlib import Path
from unittest import mock

from harness import integrate, release, release_record, sbom


def sh(repo, *args):
    r = subprocess.run(['git', '-c', 'user.name=t', '-c', 'user.email=t@t'] + list(args), cwd=repo, capture_output=True, text=True)
    assert r.returncode == 0, r.stderr
    return r.stdout


def put(repo, name, value):
    p = Path(repo) / name
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(value if isinstance(value, str) else json.dumps(value, indent=2) + '\n', encoding='utf-8', newline='')


def load(repo, name):
    return json.loads((Path(repo) / name).read_text(encoding='utf-8'))


class IntegrateTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.repo = Path(self.tmp.name)
        sh(self.repo, 'init', '-b', 'main')
        put(self.repo, 'harness/config.json', {'timeout': 10, 'godot_suites': ['a.gd', 'm.gd'], 'completion': {'a.gd': 1, 'm.gd': 1}})
        put(self.repo, 'harness/requirements.json', [{'id': 'R1', 'status': 'open', 'tests': ['a.gd']}])
        put(self.repo, 'project.godot', 'config/version="build10-dev"\n')
        put(self.repo, 'src.txt', 'base\n')
        sh(self.repo, 'add', '-A'); sh(self.repo, 'commit', '-m', 'base')

    def tearDown(self):
        self.tmp.cleanup()

    def branch(self, name, fn):
        sh(self.repo, 'checkout', '-b', name, 'main')
        fn()
        sh(self.repo, 'add', '-A'); sh(self.repo, 'commit', '-m', name)
        sh(self.repo, 'checkout', 'main')

    def add_suite(self, suite, req):
        def f():
            c = load(self.repo, 'harness/config.json')
            c['godot_suites'].append(suite); c['completion'][suite] = 1
            put(self.repo, 'harness/config.json', c)
            r = load(self.repo, 'harness/requirements.json'); r.append({'id': req, 'status': 'open', 'tests': [suite]})
            put(self.repo, 'harness/requirements.json', r)
        return f

    def run_integrate(self, branches, **kw):
        return integrate.integrate(self.repo, branches, trace=False, log=lambda *_: None, **kw)

    def test_two_branch_json_conflicts_union_and_sort(self):
        self.branch('x', self.add_suite('b.gd', 'R2'))
        self.branch('y', self.add_suite('0.gd', 'R3'))
        self.run_integrate(['x', 'y'], build=12)
        c = load(self.repo, 'harness/config.json')
        self.assertEqual(c['godot_suites'], ['0.gd', 'a.gd', 'b.gd', 'm.gd'])
        self.assertEqual(list(c['completion']), ['0.gd', 'a.gd', 'b.gd', 'm.gd'])
        self.assertEqual([r['id'] for r in load(self.repo, 'harness/requirements.json')], ['R1', 'R2', 'R3'])
        self.assertIn('build12-dev', (self.repo / 'project.godot').read_text())
        self.assertEqual(sh(self.repo, 'status', '--porcelain').strip(), '')

    def test_non_json_conflict_aborts_clean(self):
        self.branch('x', lambda: put(self.repo, 'src.txt', 'x\n'))
        self.branch('y', lambda: put(self.repo, 'src.txt', 'y\n'))
        self.run_integrate(['x'])
        head = sh(self.repo, 'rev-parse', 'HEAD')
        with self.assertRaises(integrate.Conflict):
            self.run_integrate(['y'])
        self.assertEqual(sh(self.repo, 'status', '--porcelain').strip(), '')
        self.assertEqual(sh(self.repo, 'rev-parse', 'HEAD'), head)

    def test_two_sided_value_conflict_aborts(self):
        def edit(v):
            def f():
                r = load(self.repo, 'harness/requirements.json'); r[0]['status'] = v
                put(self.repo, 'harness/requirements.json', r)
            return f
        self.branch('x', edit('implemented'))
        self.branch('y', edit('blocked'))
        self.run_integrate(['x'])
        with self.assertRaises(integrate.Conflict):
            self.run_integrate(['y'])
        self.assertEqual(sh(self.repo, 'status', '--porcelain').strip(), '')
        self.assertEqual(load(self.repo, 'harness/requirements.json')[0]['status'], 'implemented')

    def test_one_sided_value_change_wins(self):
        def edit():
            r = load(self.repo, 'harness/requirements.json'); r[0]['status'] = 'implemented'
            put(self.repo, 'harness/requirements.json', r)
        self.branch('x', edit)
        self.branch('y', self.add_suite('b.gd', 'R2'))
        self.run_integrate(['x', 'y'])
        r = load(self.repo, 'harness/requirements.json')
        self.assertEqual([(i['id'], i['status']) for i in r], [('R1', 'implemented'), ('R2', 'open')])

    def test_merge3_lists_and_dry_run(self):
        self.assertEqual(integrate.merge3(['a'], ['a', 'b'], ['a', 'c']), ['a', 'b', 'c'])
        with self.assertRaises(integrate.Conflict): integrate.merge3(1, 2, 3)
        out = io.StringIO()
        with contextlib.redirect_stdout(out): self.assertEqual(integrate.main(['x', 'y', '--build', '12', '--dry-run']), 0)
        self.assertIn('--no-ff', out.getvalue()); self.assertIn('python -m harness trace', out.getvalue())


class ReleaseTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.base = Path(self.tmp.name)
        self.plan = release.Plan(12, 'candidate-build12', root=self.base / 'work' / 'repo', outputs=self.base / 'outputs',
                                 verify_run=self.base / 'run1', godot='godot')

    def tearDown(self):
        self.tmp.cleanup()

    def test_dry_run_lists_exact_commands(self):
        steps = '\n'.join(self.plan.dry_run())
        self.assertIn('godot --headless --path', steps)
        self.assertIn('--export-release Windows Desktop', steps)
        self.assertIn('--export-release Web', steps)
        self.assertIn('UnderNewManagement.exe', steps); self.assertIn('index.html', steps)
        self.assertIn('git archive --format=zip', steps); self.assertIn('candidate-build12', steps)
        self.assertIn('harness.artifacts', steps); self.assertIn('--build-source-sha256', steps)
        self.assertIn('UnderNewManagement-Evidence-Build12-Candidate.zip', steps)
        self.assertIn('Build12-Candidate-SHA256SUMS.txt', steps)
        self.assertIn('TEMP=', steps); self.assertIn('export12', steps)

    def test_web_check_and_zip_use_the_exported_folder(self):
        # Regression (first real release): the artifact check and Web zip pointed at work/web,
        # but the Web preset exports into work/web/under-new-management, so harness.artifacts failed a valid export.
        web_export = [rel for preset, rel in release.PRESETS if preset == 'Web'][0]
        exported_dir = str((self.plan.work / web_export).parent)
        cmd = self.plan.artifact_cmd('d')
        self.assertEqual(cmd[cmd.index('--web') + 1], exported_dir)
        steps = '\n'.join(self.plan.dry_run())
        self.assertIn(f'zip {exported_dir} -> ', steps)

    def test_cli_dry_run_and_refuse_overwrite(self):
        args = ['--build', '12', '--tag', 't', '--verify-run', str(self.base / 'r'), '--root', str(self.base / 'work' / 'repo'),
                '--outputs', str(self.base / 'outputs'), '--dry-run']
        with contextlib.redirect_stdout(io.StringIO()) as out: self.assertEqual(release.main(args), 0)
        self.assertIn('1.', out.getvalue())
        (self.base / 'outputs').mkdir()
        (self.base / 'outputs' / 'UnderNewManagement-Source-Build12-Candidate.zip').write_bytes(b'x')
        with contextlib.redirect_stdout(io.StringIO()) as out: self.assertEqual(release.main(args), 1)
        self.assertIn('Refusing to overwrite', out.getvalue())
        with self.assertRaises(FileExistsError): release.refuse_overwrite(self.plan)
        self.assertEqual((self.base / 'outputs' / 'UnderNewManagement-Source-Build12-Candidate.zip').read_bytes(), b'x')

    def test_zip_never_overwrites_and_checksums_self_verify(self):
        d = self.base / 'src'; (d / 'sub').mkdir(parents=True)
        (d / 'sub' / 'f.txt').write_text('hi')
        z = self.base / 'outputs' / 'a.zip'
        release.zip_tree([d], z, flat=True)
        with self.assertRaises(FileExistsError): release.zip_tree([d], z)
        sums = self.base / 'outputs' / 'S.txt'
        self.assertEqual(release.write_checksums([z], sums), 1)
        with self.assertRaises(FileExistsError): release.write_checksums([z], sums)
        self.assertEqual(release.verify_checksums(sums), 1)
        z.write_bytes(z.read_bytes() + b'0')
        with self.assertRaises(ValueError): release.verify_checksums(sums)

    def test_missing_templates_fail_clearly(self):
        p = release.Plan(12, 't', root=self.base / 'work' / 'repo', outputs=self.base / 'outputs', verify_run=self.base / 'r',
                         templates=self.base / 'nope')
        with self.assertRaisesRegex(FileNotFoundError, 'Export templates not found'): release.execute(p)


class ReleaseExecuteTests(unittest.TestCase):
    """execute() on a temporary repo; the engine and artifact check are faked, git is real."""
    def setUp(self):
        t = tempfile.TemporaryDirectory(); self.addCleanup(t.cleanup)
        self.base = Path(t.name); self.repo = self.base / 'repo'; self.repo.mkdir()
        sh(self.repo, 'init', '-b', 'main')
        sh(self.repo, 'config', 'core.autocrlf', 'false')
        for name in release.NOTICES: put(self.repo, name, name + ' build1-dev\n')
        for font in sbom.FONTS:
            for file in font[3]: put(self.repo, 'Art/Fonts/' + file, file)
        put(self.repo, 'THIRD_PARTY_NOTICES.md', ' '.join(f'`Art/Fonts/{file}`' for font in sbom.FONTS for file in font[3]))
        put(self.repo, 'harness/requirements-tools.txt', 'pillow==1.0\n')
        put(self.repo, 'Art/Real/pictures.json', '{}')  # names the browser's picture download
        for beside in release.real_pack.BESIDE.values(): put(self.repo, beside, 'beside the browser game')
        put(self.repo, 'project.godot', 'config/version="build1-dev"\n')
        put(self.repo, '.gitignore', '/harness/runtime/\n/harness/evidence/\n')
        sh(self.repo, 'add', '-A'); sh(self.repo, 'commit', '-m', 'base'); sh(self.repo, '-c', 'tag.gpgSign=false', '-c', 'tag.forceSignAnnotated=false', 'tag', 'candidate')
        put(self.repo, 'harness/evidence/current-acceptance.json', '{}')
        put(self.base, 'run1/report.json', '{}')
        put(self.base, 'templates/t', 'x')
        self.plan = release.Plan(1, 'candidate', root=self.repo, outputs=self.base / 'out', work=self.base / 'build',
                                 verify_run=self.base / 'run1', templates=self.base / 'templates')

    def fake_run(self, cmd, env=None, log=None, cwd=None):
        if log: put(log.parent, log.name, 'log')
        if '--export-release' in cmd: put(Path(cmd[-1]).parent, Path(cmd[-1]).name, 'exported')
        elif 'harness.artifacts' in cmd: put(self.plan.evidence, 'report.json', '{}')
        elif cmd[0] == 'git': subprocess.run(cmd, cwd=cwd, check=True)

    def execute(self):
        with mock.patch.object(release, 'run', self.fake_run), contextlib.redirect_stdout(io.StringIO()):
            release.execute(self.plan)

    def test_packages_carry_notices_manifest_and_checksums(self):
        self.execute()
        manifest = json.loads(self.plan.manifest.read_text(encoding='utf-8'))
        self.assertEqual(manifest['commit'], sh(self.repo, 'rev-parse', 'HEAD').strip())
        self.assertEqual(manifest['version'], 'build1-dev')
        for kind, prefix in (('Source', 'UnderNewManagement-Build1/'), ('Windows', ''), ('Web', '')):
            listed = manifest['packages'][self.plan.zips[kind].name]['files']
            self.assertEqual([n for n in release.NOTICES if prefix + n not in listed], [], kind)
            # #1557: the package lists its own parts and the checksum of every other file in it.
            with zipfile.ZipFile(self.plan.zips[kind]) as z:
                sums = dict(reversed(line.split('  ', 1)) for line in z.read(prefix + release.SUMS).decode().splitlines())
                parts = json.loads(z.read(prefix + release.PARTS))
                self.assertIn(prefix + release.CHECK, z.namelist())
            self.assertEqual({prefix + n: digest for n, digest in sums.items()}, {n: d for n, d in listed.items() if n != prefix + release.SUMS})
            self.assertEqual({'Font ' + file for font in sbom.FONTS for file in font[3]}, {p['name'] for p in parts['packages'] if p['name'].startswith('Font ')})
            self.assertIn(self.plan.zips[kind].name, [p['name'] for p in parts['packages']])
        self.assertEqual(release.verify_checksums(self.plan.sums), 7)
        record = self.plan.record.read_text(encoding='utf-8')
        for part in ('build1-dev', manifest['commit'], manifest['source_sha256'], '**not a release**', release_record.NOBODY,
                     *(package['sha256'] for package in manifest['packages'].values())): self.assertIn(part, record)
        parts = json.loads(self.plan.sbom.read_text(encoding='utf-8'))
        for kind in ('Source', 'Windows', 'Web'):
            name = self.plan.zips[kind].name
            listed = next(p for p in parts['packages'] if p['name'] == name)
            self.assertEqual(listed['checksums'][0]['checksumValue'], manifest['packages'][name]['sha256'])

    def test_the_offline_check_finds_one_changed_byte_a_missing_and_an_added_file(self):
        shell = shutil.which('powershell') or shutil.which('pwsh')
        self.assertTrue(shell, 'This test needs PowerShell. On Linux and macOS, install pwsh.')
        self.execute()
        folder = self.base / 'Prüfung mit Leerzeichen'
        with zipfile.ZipFile(self.plan.zips['Windows']) as z: z.extractall(folder)
        put(folder, 'no-network.txt', '')  # an administrator's own file is named and is no difference
        def check():
            r = subprocess.run([shell, '-NoProfile', *(['-ExecutionPolicy', 'Bypass'] if os.name == 'nt' else []), '-File', str(folder / release.CHECK)], capture_output=True, text=True, timeout=60)
            return r.returncode, r.stdout
        code, said = check()
        self.assertEqual(0, code, said)
        self.assertIn(' 0 differences', said); self.assertIn('no-network.txt', said)
        manifest = json.loads(self.plan.manifest.read_text(encoding='utf-8'))
        self.assertIn(manifest['packages'][self.plan.zips['Windows'].name]['files'][release.SUMS], said)
        data = bytearray((folder / 'LICENSE').read_bytes()); data[0] ^= 1; (folder / 'LICENSE').write_bytes(data)
        (folder / 'docs/SUPPORT_GUIDE.md').unlink(); put(folder, 'extra.dll', 'x')
        code, said = check()
        self.assertEqual(1, code)
        for line in ('CHANGED  LICENSE', 'MISSING  docs/SUPPORT_GUIDE.md', 'ADDED    extra.dll', ' 3 differences'): self.assertIn(line, said)

    def test_document_naming_another_version_fails(self):
        put(self.repo, 'docs/SUPPORT_GUIDE.md', 'Support for build11-dev\n')
        sh(self.repo, 'commit', '-am', 'stale'); sh(self.repo, '-c', 'tag.gpgSign=false', 'tag', '-f', 'candidate')
        with self.assertRaisesRegex(ValueError, 'docs/SUPPORT_GUIDE.md'): self.execute()
        self.assertFalse(self.plan.outputs.exists())

    def test_packages_naming_different_versions_get_no_manifest(self):
        real = release.stage_notices
        def stale(root, dest):
            real(root, dest)
            if Path(dest).name == Path(release.WEB_DIR).name: put(Path(dest), 'docs/RELEASE_NOTES.md', 'build0-dev\n')
        with mock.patch.object(release, 'stage_notices', stale), mock.patch.object(release, 'check_notices'):
            with self.assertRaisesRegex(ValueError, r'Web: docs/RELEASE_NOTES\.md does not name build1-dev'): self.execute()
        self.assertFalse(self.plan.manifest.exists())
        self.assertFalse(self.plan.sums.exists())

    def test_dirty_source_fails(self):
        put(self.repo, 'untracked.gd', 'x')
        with self.assertRaisesRegex(ValueError, 'not clean'): self.execute()
        self.assertFalse(self.plan.outputs.exists())

    def test_mismatched_tag_fails(self):
        put(self.repo, 'later.txt', 'x'); sh(self.repo, 'add', '-A'); sh(self.repo, 'commit', '-m', 'later')
        with self.assertRaisesRegex(ValueError, 'checkout is'): self.execute()
        self.assertFalse(self.plan.outputs.exists())

    def test_missing_or_changed_notice_is_rejected(self):
        archive = self.base / 'p.zip'
        with zipfile.ZipFile(archive, 'w') as z: z.writestr('LICENSE', 'other')
        with self.assertRaisesRegex(ValueError, 'Notice missing or changed'): release.check_notices(archive, self.repo)


ROADMAP = {'builds': [{'build': 12, 'sessions': [
    {'key': '12A', 'title': 'Core', 'model': 'strong', 'size': 'L', 'lane': 'SIM', 'closes': ['HF-01'],
     'requirements': [{'id': 'HF-02'}], 'files': ['simulation.gd'], 'acceptance_tests': ['Route works (HF-01)']},
    {'key': '12B', 'title': 'UI', 'model': 'Sonnet', 'size': 'M', 'closes': ['PX-001'], 'files': ['NEW x_tests.gd'],
     'acceptance_tests': []}]}]}


if __name__ == '__main__':
    unittest.main()
