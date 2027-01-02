import re
import struct
import subprocess
import tempfile
import unittest
import zipfile
from unittest import mock
from pathlib import Path

from harness import perf_release, real_pack, release
from harness.artifacts import pack_differences

ROOT = Path(__file__).resolve().parents[2]


def tracked():
    out = subprocess.run(['git', 'ls-files', '-z'], cwd=ROOT, capture_output=True, check=True).stdout
    return [n for n in out.decode().split('\0') if n]


def pck(*names):
    """A resource pack directory in the format 4 layout, with no file bodies. A pair gives a file's MD5 as well."""
    table = struct.pack('<I', len(names))
    for name in names:
        name, md5 = name if isinstance(name, tuple) else (name, bytes(16))
        raw = name.encode()
        table += struct.pack('<I', len(raw)) + raw + bytes(16) + md5 + bytes(4)
    return b'GDPC' + struct.pack('<5I2Q', 4, 4, 7, 2, 2, 40, 40) + table


class PackageContentTests(unittest.TestCase):
    def test_notices_cover_every_font_picture_and_sound(self):
        notices = (ROOT / 'THIRD_PARTY_NOTICES.md').read_text(encoding='utf-8')
        self.assertEqual(release.uncovered_assets(tracked(), notices), [])
        extra = ['Art/Fonts/Other.ttf', 'Art/Photos/a.png', 'Audio/SFX/new.wav']
        self.assertEqual(release.uncovered_assets(extra, notices), extra[:2])

    def test_shipped_files_exist_and_include_limitations_and_workshop(self):
        names = release.shipped(ROOT)
        self.assertEqual([n for n in names if not (ROOT / n).is_file()], [])
        for name in ('docs/KNOWN_LIMITATIONS.md', 'docs/RELEASE_NOTES.md', 'Training/Workshop.md', 'Training/rush-order.json'):
            self.assertIn(name, names)

    def test_release_benchmark_patches_still_apply(self):
        for name, old, _new in (*perf_release.PATCHES, *((scene, *perf_release.RUNNER) for scene in perf_release.SCENES.values())):
            self.assertIn(old, (ROOT / name).read_text(encoding='utf-8'), name)

    def test_the_exported_windows_benchmark_passes_the_isolated_profile_guard(self):
        guard = (ROOT / 'game/automation_profile.gd').read_text(encoding='utf-8')
        keys = re.findall(r'"(\w+)"', re.search(r'^const KEYS=\[(.*)\]', guard, re.M)[1])
        self.assertEqual(len(keys), 5)
        # The exported game calls the folder two above its own "runtime" (the guard's check()).
        self.assertIn('OS.get_executable_path().get_base_dir().get_base_dir().get_base_dir()', guard)
        with tempfile.TemporaryDirectory() as temp:
            runtime = Path(temp) / 'harness/runtime'
            work = runtime / 'perf-release/windows'
            with mock.patch.object(perf_release.subprocess, 'Popen') as run, mock.patch.object(perf_release, 'windows_peak', return_value={}):
                run.return_value.communicate.return_value = ('', None)
                perf_release.run_windows(perf_release.build_dir(work), work, True)
            exe, env = Path(run.call_args.args[0][0]), run.call_args.kwargs['env']
            self.assertEqual(exe.parents[2], runtime)
            for key in keys: self.assertIn(runtime, Path(env[key]).parents, key)

    def test_export_presets_keep_docs_and_save_fixtures_out_of_the_game(self):
        filters = [line for line in (ROOT / 'export_presets.cfg').read_text(encoding='utf-8').splitlines()
                   if line.startswith('exclude_filter=')]
        self.assertEqual(len(filters), 2)
        for line in filters:
            for pattern in ('docs/*', 'fixtures/*', 'harness/*'): self.assertIn(pattern, line)

    def test_the_realistic_floor_is_whole_in_the_package_and_a_download_of_its_own_in_the_browser_version(self):
        windows, web = (ROOT / 'export_presets.cfg').read_text(encoding='utf-8').split('[preset.1]')
        self.assertIn('Art/Real/*.json', re.search(r'^include_filter="(.*)"', windows, re.M)[1])
        self.assertNotIn('Art/Real', re.search(r'^exclude_filter="(.*)"', windows, re.M)[1])
        self.assertIn('Art/Real/*.webp', re.search(r'^exclude_filter="(.*)"', web, re.M)[1].split(', '))
        self.assertIn('Art/Real/*.json', re.search(r'^include_filter="(.*)"', web, re.M)[1])  # names the download
        for name in ('.github/workflows/pages.yml', '.github/workflows/preview.yml', 'harness/release.py'):
            self.assertIn('real_pack', (ROOT / name).read_text(encoding='utf-8'), name)

    def test_the_browser_download_holds_every_picture_where_the_game_looks_for_it(self):
        with tempfile.TemporaryDirectory() as temp:
            root, site = Path(temp) / 'game', Path(temp) / 'site'
            (root / 'Art/Real').mkdir(parents=True); (root / '.godot/imported').mkdir(parents=True); site.mkdir()
            (root / 'Art/Real/pictures.json').write_bytes(b'{}')
            (root / 'Art/Real/a.webp.import').write_text('[remap]\npath="res://.godot/imported/a.ctex"\n', encoding='utf-8')
            with self.assertRaises(FileNotFoundError): real_pack.pack(site, root)  # a project that was not imported
            (root / '.godot/imported/a.ctex').write_bytes(b'picture')
            packed = real_pack.pack(site, root)
            self.assertEqual('real-floor-99914b932bd3.zip', packed.name)  # md5 of the picture list, as real_download.gd names it
            with zipfile.ZipFile(packed) as z:
                self.assertEqual(['Art/Real/a.webp.import', '.godot/imported/a.ctex'], z.namelist())

    def test_both_packs_hold_the_same_game_and_only_the_realistic_pictures_may_be_missing_in_the_browser(self):
        same = [('game/main.gdc', b'a' * 16), ('.godot/imported/crew.webp-0a.ctex', b'b' * 16)]
        pictures = ['Art/Real/pictures.json', 'Art/Real/m00_a.webp.import', '.godot/imported/m00_a.webp-0a1b.ctex']
        self.assertEqual([], pack_differences(pck(*same, *pictures), pck(*same)))
        self.assertEqual([], pack_differences(pck(*same, *pictures), pck(*same, *pictures)))
        index = '.godot/uid_cache.bin'  # names the files of its pack
        self.assertEqual([], pack_differences(pck(*same, *pictures, index), pck(*same, (index, b'e' * 16))))
        self.assertEqual([index], pack_differences(pck(*same, index), pck(*same, (index, b'e' * 16))))
        for name, web in (('changed', [('game/main.gdc', b'c' * 16), same[1]]), ('missing', same[:1]), ('extra', [*same, 'game/debug.gdc'])):
            with self.subTest(name=name): self.assertEqual(1, len(pack_differences(pck(*same, *pictures), pck(*web))))
        self.assertEqual(['Art/Real/pictures.json'], pack_differences(pck(*same, *pictures), pck(*same, ('Art/Real/pictures.json', b'd' * 16))))
        self.assertEqual(pictures[1:2], pack_differences(pck(*same), pck(*same, pictures[1])))  # Windows must have them all

    def check(self, members):
        with tempfile.TemporaryDirectory() as temp:
            archive = Path(temp) / 'p.zip'
            with zipfile.ZipFile(archive, 'w') as z:
                for name, data in members.items(): z.writestr(name, data)
            release.check_private(archive)

    def test_a_clean_package_passes(self):
        self.check({'UnderNewManagement.pck': pck('res://game/main.gdc', 'Training/rush-order.json'),
                    'fixtures/format2-sandbox-save.json': '{"current":{},"ghost":null}',
                    'lesson.json': 'https://www.example.edu/staff/home/images/model.pdf'})

    def test_saves_credentials_logs_and_home_paths_fail(self):
        token = 'ghp_' + 'a' * 36
        home = 'C:' + '\\Users\\someone\\x'
        for name, data in (('first_shift.json', '{}'), ('save_2.backup.json', '{}'), ('a/shell_settings.cfg', ''),
                           ('earlier_plans/plan_1.json', ''), ('site_designer_plan.json.typed.txt', ''), ('market/market.save', ''), ('market/market.save.backup', ''), ('learner-3.save', ''),
                           ('.env', ''), ('godot.log', ''), ('notes.md', token), ('notes.md', home), ('notes.md', 'see /home/' + 'someone/x'),
                           ('copy.json', '{"current":{},"ghost":null}'),
                           ('index.pck', pck('fixtures/format2-sandbox-save.json')), ('index.pck', pck('docs/a.json'))):
            with self.subTest(name=name, data=data[:20]), self.assertRaisesRegex(ValueError, 'Private data'):
                self.check({name: data})

    def test_website_export_gets_the_same_gate(self):
        # #1021: pages.yml builds the website apart from the packages and runs check_site on it before upload.
        self.assertIn('check_site(', (ROOT / '.github/workflows/pages.yml').read_text(encoding='utf-8'))
        with tempfile.TemporaryDirectory() as temp:
            site = Path(temp) / 'site'
            release.stage_notices(ROOT, site)
            (site / 'index.html').write_text('<html></html>')
            release.check_site(site, ROOT)
            (site / 'autosave.json').write_text('{}')
            with self.assertRaisesRegex(ValueError, 'Private data'): release.check_site(site, ROOT)
            (site / 'autosave.json').unlink(); (site / 'LICENSE').write_text('changed')
            with self.assertRaisesRegex(ValueError, 'Notice missing or changed'): release.check_site(site, ROOT)

    def test_only_the_preview_website_is_marked(self):
        # #46: the page carries one empty mark; preview.yml fills it in, and nothing else does.
        page = (ROOT / 'game/web/page.html').read_text(encoding='utf-8')
        with tempfile.TemporaryDirectory() as temp:
            site = Path(temp)
            (site / 'index.html').write_text(page, encoding='utf-8')
            release.mark_preview(site, 'abc1234' + '0' * 33)
            self.assertIn("window.unmPreview = 'abc1234';", (site / 'index.html').read_text(encoding='utf-8'))
            with self.assertRaisesRegex(ValueError, 'no single place'): release.mark_preview(site, 'abc1234')
            with self.assertRaisesRegex(ValueError, 'Not a commit'): release.mark_preview(site, "';alert(1)//")
        workflows = {p.name: p.read_text(encoding='utf-8') for p in (ROOT / '.github/workflows').glob('*.yml')}
        self.assertEqual(['preview.yml'], [name for name, text in workflows.items() if 'mark_preview' in text])

    def test_the_page_leaves_out_only_lamps_the_game_has_not(self):
        # #2267: game/web/page.html switches area and spot lights off in the browser; one in the game would stay dark there.
        page = (ROOT / 'game/web/page.html').read_text(encoding='utf-8')
        for lamp, switch in (('AreaLight3D', 'DISABLE_LIGHT_AREA'), ('SpotLight3D', 'DISABLE_LIGHT_SPOT')):
            self.assertIn(f'#define {switch}\\n', page)
            users = [p.name for kind in ('gd', 'tscn', 'tres') for p in (ROOT / 'game').rglob(f'*.{kind}') if lamp in p.read_text(encoding='utf-8')]
            self.assertEqual([], users, f'{lamp}: take {switch} out of game/web/page.html first')

    def test_the_preview_cannot_stand_in_for_the_release(self):
        pages, preview = [(ROOT / '.github/workflows' / name).read_text(encoding='utf-8') for name in ('pages.yml', 'preview.yml')]
        install = re.compile(r'      - name: Install matching Godot.*?(?=      - name: )', re.S)
        self.assertEqual(install.findall(pages), install.findall(preview))  # one set of steps and pins, in two files
        pins = re.compile(r'^  \w+(?:VERSION|SHA256): .*$', re.M)
        self.assertEqual(4, len(pins.findall(pages)))
        self.assertEqual(pins.findall(pages), pins.findall(preview))
        self.assertLess(pages.index('harness release-check'), pages.index('--export-release Web'))
        self.assertIn('check_site(', preview)
        self.assertNotIn('pull_request:', preview)
        export, deploy = preview.split('\n  deploy:\n')
        self.assertNotRegex(export, r'(pages|id-token|contents): write')
        self.assertIn('pages: write', deploy)
        self.assertIn('group: pages', deploy)
        self.assertEqual(2, deploy.count("if: steps.site.outputs.publish == 'true'"))

    def test_launch_guide_explains_the_unsigned_windows_warning(self):
        # #1022: owner declined code signing, so the shipped guide must explain the warning. Revisit if signing is enabled.
        self.assertIn('codesign/enable=false', (ROOT / 'export_presets.cfg').read_text(encoding='utf-8'))
        self.assertIn('docs/LAUNCH_GUIDE.md', release.NOTICES)
        guide = (ROOT / 'docs/LAUNCH_GUIDE.md').read_text(encoding='utf-8')
        for words in ('not code-signed', 'Windows protected your PC', 'unknown-publisher', 'More info', 'Run anyway', 'SHA-256'):
            self.assertIn(words, guide)

    def test_player_documents_name_the_version(self):
        # #1019: run on the source tree; integrate.py bumps the version, so the docs must follow before a release.
        self.assertEqual(release.check_versions(ROOT), release.game_version(ROOT))


if __name__ == '__main__':
    unittest.main()
