from pathlib import Path
import tempfile
import unittest
import zipfile
from harness.core import ROOT, PROFILE_KEYS
from harness.artifacts import files,inspect_build,package_directory,network_off,packaged_session,verify_zip


class ArtifactTests(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory(); self.addCleanup(self.temp.cleanup)
        self.root=Path(self.temp.name)
        self.payload=self.root/'payload'; self.payload.mkdir()
        (self.payload/'game.pck').write_bytes(b'actual fixture bytes')

    def test_all_capture_probes_check_the_profile_before_running(self):
        probes=list((ROOT/'harness/probes').glob('*.gd'))
        self.assertTrue(probes)
        for probe in probes:
            source=probe.read_text(encoding='utf-8')
            if 'extends SceneTree' in source:
                with self.subTest(probe=probe.name):
                    self.assertRegex(source,r'func _initialize\(\)[^\n]*\n\s+if [^\n]+\.isolated_profile\(self\): call_deferred\("run"\)')

    def test_standalone_suites_guard_direct_profile_access(self):
        for suite in (ROOT/'tests').glob('*_tests.gd'):
            source=suite.read_text(encoding='utf-8')
            if 'extends SceneTree' in source and ('user://' in source or 'FileAccess.WRITE' in source):
                with self.subTest(suite=suite.name):
                    self.assertIn('.isolated_profile(self)',source)

    def test_package_extracts_and_hashes_all_members(self):
        report=package_directory(self.payload,self.root/'game.zip')
        self.assertTrue(report['extraction_verified'])
        self.assertTrue(verify_zip(self.root/'game.zip',files(self.payload)))

    def test_rejects_changed_content(self):
        package_directory(self.payload,self.root/'game.zip')
        (self.payload/'game.pck').write_bytes(b'changed')
        with self.assertRaises(ValueError): verify_zip(self.root/'game.zip',files(self.payload))

    def test_rejects_path_escape(self):
        archive=self.root/'unsafe.zip'
        with zipfile.ZipFile(archive,'w') as z: z.writestr('../outside','bad')
        with self.assertRaisesRegex(ValueError,'Unsafe'): verify_zip(archive,{})

    def test_rejects_duplicate_members(self):
        archive=self.root/'duplicate.zip'
        with zipfile.ZipFile(archive,'w') as z:
            z.writestr('same','one')
            import warnings
            with warnings.catch_warnings():
                warnings.simplefilter('ignore'); z.writestr('same','two')
        with self.assertRaisesRegex(ValueError,'Duplicate'): verify_zip(archive,{})

    def test_rejects_archive_inside_payload(self):
        with self.assertRaises(ValueError): package_directory(self.payload,self.payload/'recursive.zip')

    def test_packaged_session_runs_from_a_spaced_non_english_folder_and_recovers(self):
        package_directory(self.payload,self.root/'game.zip')
        runs=[]
        def fake(command,cwd,env,timeout,log,completion):
            runtime=(ROOT/'harness/runtime').resolve()
            self.assertTrue(cwd.resolve().is_relative_to(runtime))
            for key in PROFILE_KEYS:
                self.assertTrue(Path(env[key]).resolve().is_relative_to(runtime),key)
            runs.append((cwd,env['APPDATA'],command[command.index('--')+1:]))
            if '--smoke-recovery' in command: (Path(env['APPDATA'])/'smoke.json').write_bytes(b'{')
            return dict(passed=True)
        gates=packaged_session(self.root/'game.zip',self.root,fake)
        self.assertEqual([g['name'] for g in gates],['packaged-save','packaged-resume','packaged-damage','packaged-recover'])
        folder,appdata,flags=runs[-1]
        self.assertIn(' ',folder.name); self.assertFalse(folder.name.isascii()); self.assertIn(folder.name,appdata)
        self.assertEqual(flags,['--smoke-session','--smoke-resume'])

    def test_packaged_session_fails_without_a_damaged_save_to_recover(self):
        package_directory(self.payload,self.root/'game.zip')
        gates=packaged_session(self.root/'game.zip',self.root,lambda *a:dict(passed=True))
        self.assertFalse(gates[-1]['passed'])

    def test_the_packaged_game_must_refuse_every_host_beside_the_administrators_file(self):
        package_directory(self.payload,self.root/'game.zip')
        def game(code,said):
            def fake(command,cwd,env,timeout,log):
                self.assertTrue((cwd/'no-network.txt').is_file())
                for key in PROFILE_KEYS: self.assertTrue(Path(env[key]).is_relative_to(cwd),key)
                log.write_text(said,encoding='utf-8')
                return dict(passed=code==0,exit_code=code)
            return [g['passed'] for g in network_off(self.root/'game.zip',self.root,fake)]
        self.assertEqual([True]*3,game(1,'the administrator placed the file no-network.txt beside the game.'))
        self.assertEqual([False]*3,game(124,'Market host is running.'))
        self.assertEqual([False]*3,game(1,'The port cannot be opened.'))

    def test_missing_export_assets_fail_closed(self):
        report=inspect_build(self.root/'windows',self.root/'web',self.root/'harness/evidence/check',self.root)
        self.assertFalse(report['passed']); self.assertFalse(report['release_verified'])
        self.assertFalse(report['source_provenance_verified'])


if __name__=='__main__': unittest.main()
