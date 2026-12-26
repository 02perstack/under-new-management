"""The parts list of a release names every bundled part, with real hashes, and admits what is unknown."""
import hashlib
import re
import unittest
from pathlib import Path

from harness import release, sbom

ROOT = Path(__file__).resolve().parents[2]
SHIPS = {f'UnderNewManagement-{kind}-Build1-Candidate.zip': digit * 64 for kind, digit in (('Source', 'a'), ('Windows', 'b'), ('Web', 'c'))}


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

    def test_the_document_is_well_formed(self):
        ids = [p['SPDXID'] for p in self.doc['packages']]
        self.assertEqual(len(ids), len(set(ids)))
        for ref in ids: self.assertRegex(ref, r'^SPDXRef-[A-Za-z0-9.-]+$')
        for link in self.doc['relationships']:
            self.assertIn(link['spdxElementId'], ids + ['SPDXRef-DOCUMENT']); self.assertIn(link['relatedSpdxElement'], ids)
        own = {i['licenseId'] for i in self.doc['hasExtractedLicensingInfos']}
        for part in self.doc['packages']: self.assertIn(part['licenseDeclared'], own | {'MIT', 'OFL-1.1', 'NOASSERTION'})


if __name__ == '__main__': unittest.main()
