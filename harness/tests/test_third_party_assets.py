import fnmatch
import subprocess
import unittest
from pathlib import Path

from harness import release

ROOT = Path(__file__).resolve().parents[2]
DOC = ROOT / 'docs' / 'THIRD_PARTY_ASSETS.md'
ASSETS = release.ASSETS  # one list, so a kind the packager checks (.mp4, .webm, .glb) cannot skip the inventory
NOT_SHIPPED = ('Training/', 'fixtures/', 'tests/')  # same exclusions as the notice test in test_package_content.py


def tracked_assets():
    out = subprocess.run(['git', 'ls-files', '-z'], cwd=ROOT, capture_output=True, check=True).stdout
    names = [n for n in out.decode().split('\0') if n]
    return [n for n in names if n.lower().endswith(ASSETS) and not n.startswith(NOT_SHIPPED)]


def rows(text):
    """(path, licence, source) for each inventory row whose first cell is a backticked path."""
    out = []
    for line in text.splitlines():
        if not line.startswith('|'): continue
        cells = [c.strip() for c in line.strip().strip('|').split('|')]
        if len(cells) == 5 and cells[0].startswith('`') and cells[0].endswith('`'):
            out.append((cells[0].strip('`'), cells[2], cells[3]))
    return out


def covers(pattern, name):
    if pattern.endswith('/'): return name.startswith(pattern)
    return name == pattern or fnmatch.fnmatchcase(name, pattern)


def uncovered(names, patterns):
    return [n for n in names if not any(covers(p, n) for p in patterns)]


class ThirdPartyAssets(unittest.TestCase):
    def setUp(self):
        self.rows = rows(DOC.read_text(encoding='utf-8'))
        self.patterns = [path for path, _licence, _source in self.rows]

    def test_every_tracked_font_picture_and_sound_is_listed(self):
        self.assertTrue(self.rows, 'docs/THIRD_PARTY_ASSETS.md has no inventory rows')
        missing = uncovered(tracked_assets(), self.patterns)
        self.assertEqual(missing, [], 'Add these to docs/THIRD_PARTY_ASSETS.md: ' + ', '.join(missing[:10]))

    def test_every_row_names_a_licence_and_a_source(self):
        for path, licence, source in self.rows:
            self.assertTrue(licence and source, path)

    def test_every_row_matches_a_tracked_file(self):
        names = tracked_assets()
        stale = [p for p in self.patterns if not any(covers(p, n) for n in names)]
        self.assertEqual(stale, [])

    def test_an_unlisted_asset_is_reported(self):
        extra = ['Art/Fonts/Other.ttf', 'Art/Photos/a.png', 'Music/new.wav']
        self.assertEqual(uncovered(extra, self.patterns), extra)
        self.assertEqual(uncovered(['Art/Fonts/STIXGeneralBol.ttf', 'Audio/SFX/saw.wav'], self.patterns), [])


if __name__ == '__main__':
    unittest.main()
