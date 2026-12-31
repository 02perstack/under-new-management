"""The parts list of a release names every bundled part, with real hashes, and admits what is unknown."""
import contextlib
import hashlib
import io
import json
import re
import struct
import tempfile
import unittest
from pathlib import Path

from harness import release, sbom

ROOT = Path(__file__).resolve().parents[2]
SHIPS = {f'UnderNewManagement-{kind}-Build1-Candidate.zip': digit * 64 for kind, digit in (('Source', 'a'), ('Windows', 'b'), ('Web', 'c'))}


def font_names(data, wanted):
    """The strings with one name id in a TrueType file's name table (5 is the version)."""
    tables = {data[12 + 16 * i:16 + 16 * i]: struct.unpack_from('>I', data, 20 + 16 * i)[0] for i in range(struct.unpack_from('>H', data, 4)[0])}
    start = tables[b'name']
    _, count, strings = struct.unpack_from('>3H', data, start)
    records = [struct.unpack_from('>6H', data, start + 6 + 12 * i) for i in range(count)]
    return [data[start + strings + at:start + strings + at + size].decode('utf-16-be')
            for platform, _e, _l, name, size, at in records if platform == 3 and name == wanted]


class SbomTests(unittest.TestCase):
    def setUp(self):
        self.doc = sbom.build(ROOT, 'build1-dev', 'c0ffee', SHIPS, release.TEMPLATE_VERSION)
        self.parts = {p['name']: p for p in self.doc['packages']}

    def held_by(self, name):
        ref = self.parts[name]['SPDXID']
        ids = {p['SPDXID']: p['name'] for p in self.doc['packages']}
        return {ids[l['spdxElementId']] for l in self.doc['relationships'] if l['relatedSpdxElement'] == ref and l['relationshipType'] == 'CONTAINS'}

    def test_every_font_is_listed_with_its_hash_and_version(self):
        notices = (ROOT / 'THIRD_PARTY_NOTICES.md').read_text(encoding='utf-8')
        files = sorted((ROOT / 'Art/Fonts').glob('*.ttf'))
        self.assertEqual({f'Font {f.name}' for f in files}, {n for n in self.parts if n.startswith('Font ')})
        for f in files:
            part = self.parts[f'Font {f.name}']
            self.assertEqual(part['checksums'][0]['checksumValue'], hashlib.sha256(f.read_bytes()).hexdigest())
            self.assertIn(f"(version {part['versionInfo']})", notices)
            self.assertEqual(self.held_by(part['name']), set(SHIPS))

    def test_every_part_of_the_engine_is_listed(self):
        text = (ROOT / 'licenses/GODOT-COPYRIGHT.txt').read_text(encoding='utf-8')
        named = {' '.join(c.split()) for c in re.findall(r'^Comment: (.+)$', text, re.M)} - {'Godot Engine'}
        self.assertGreater(len(named), 90)
        self.assertEqual({f'Godot part: {n}' for n in named}, {n for n in self.parts if n.startswith('Godot part: ')})
        self.assertEqual(self.held_by('Godot Engine runtime'), {n for n in SHIPS if '-Source-' not in n})

    def test_tools_are_marked_as_not_shipped(self):
        for name in ('Tool pillow', 'Tool playwright'): self.assertEqual(self.held_by(name), set())

    def test_menu_pictures_and_tools_name_their_source_and_unknown_versions_say_so(self):
        backdrop = self.parts['Assets Art/Menu/backdrop.webp']
        self.assertIn('harness/art_source/brand.py', backdrop['comment'])
        self.assertEqual(backdrop['checksums'][0]['checksumValue'], hashlib.sha256((ROOT / 'Art/Menu/backdrop.webp').read_bytes()).hexdigest())
        for name in ('Tool Godot Engine editor', 'Tool actions/checkout v7'): self.assertNotEqual(self.parts[name]['versionInfo'], sbom.UNKNOWN)
        self.assertEqual(self.parts['Tool Blender']['versionInfo'], sbom.UNKNOWN)

    def test_each_font_version_is_the_one_in_the_font_file_and_its_hash_is_in_the_notices(self):
        notices = (ROOT / 'THIRD_PARTY_NOTICES.md').read_text(encoding='utf-8')
        for _family, number, _licence, files in sbom.FONTS:
            for file in files:
                data = (ROOT / 'Art/Fonts' / file).read_bytes()
                self.assertIn(f'Version {number}', font_names(data, 5), file)
                self.assertIn(f'| `Art/Fonts/{file}` | {number} | `{hashlib.sha256(data).hexdigest()}` |', notices)

    def test_the_comparison_names_every_difference(self):
        source, web = list(SHIPS)[0], list(SHIPS)[2]
        fonts = {'x/' + p['packageFileName']: p['checksums'][0]['checksumValue']
                 for n, p in self.parts.items() if n.startswith('Font ')}
        good = {source: dict(sha256=SHIPS[source], files={**fonts, 'x/Art/Floor/a.svg': '0', 'x/tests/t.png': '0'}),
                web: dict(sha256=SHIPS[web], files={'index.png': '0'})}
        self.assertEqual(sbom.compare(self.doc, {'packages': good}, ['Art/Real/a.webp']), [])
        font = next(iter(fonts))
        good[source]['files'][font] = 'changed'
        good[web] = dict(sha256='other', files={'photo.png': '0'})
        said = sbom.compare(self.doc, {'packages': good}, ['Art/Fonts/New.ttf'])
        self.assertEqual(len(said), 4, said)
        for text in ('differs', 'another checksum', 'photo.png', 'New.ttf'): self.assertIn(text, ' '.join(said))

    def test_the_recorded_advisory_review_covers_the_engine_and_every_tool(self):
        guide = (ROOT / 'docs/MAINTENANCE.md').read_text(encoding='utf-8')
        review = guide[guide.index('## Known security warnings'):guide.index('## Support for a frozen version')]
        self.assertIn(f"Godot Engine {release.TEMPLATE_VERSION.removesuffix('.stable')}", review)
        looked_up = re.split(r'[;,] ', re.search(r'^Versions looked up: (.+)\.$', review, re.M)[1])
        for name, version, _origin in sbom.tools(ROOT, release.TEMPLATE_VERSION):
            # An action's name ends in its tag already; its version is the commit.
            if name not in ('Godot Engine editor', 'Blender'): self.assertIn(name if '/' in name else f'{name} {version}', looked_up)
        for part in ('**Last check, ', '**Could not be checked:**'): self.assertIn(part, review)

    def test_every_build_in_the_folder_is_checked_and_named(self):
        with tempfile.TemporaryDirectory() as folder:
            for build, digest in (('99', 'a'), ('100', 'b')):
                name = f'UnderNewManagement-Web-Build{build}-Candidate.zip'
                doc = {'packages': [{'name': name, 'versionInfo': 'x', 'checksums': [{'checksumValue': 'a'}]}]}
                Path(folder, f'Build{build}-Candidate-SBOM.spdx.json').write_text(json.dumps(doc), encoding='utf-8')
                Path(folder, f'Build{build}-Candidate-MANIFEST.json').write_text(json.dumps({'packages': {name: {'sha256': digest, 'files': {}}}}), encoding='utf-8')
            with contextlib.redirect_stdout(io.StringIO()) as said: self.assertEqual(sbom.main(folder), 1)
            self.assertIn('Build99-Candidate: 1 parts; 0 without a known version; 0 differences', said.getvalue())
            self.assertIn('Build100-Candidate: 1 parts; 0 without a known version; 1 differences', said.getvalue())
        with tempfile.TemporaryDirectory() as empty, contextlib.redirect_stdout(io.StringIO()): self.assertEqual(sbom.main(empty), 1)

    def test_the_document_is_well_formed(self):
        ids = [p['SPDXID'] for p in self.doc['packages']]
        self.assertEqual(len(ids), len(set(ids)))
        for ref in ids: self.assertRegex(ref, r'^SPDXRef-[A-Za-z0-9.-]+$')
        for link in self.doc['relationships']:
            self.assertIn(link['spdxElementId'], ids + ['SPDXRef-DOCUMENT']); self.assertIn(link['relatedSpdxElement'], ids)
        own = {i['licenseId'] for i in self.doc['hasExtractedLicensingInfos']}
        for part in self.doc['packages']: self.assertIn(part['licenseDeclared'], own | {'MIT', 'OFL-1.1', 'NOASSERTION'})


if __name__ == '__main__': unittest.main()
