import hashlib
import json
import re
import unittest
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FOUNDRY = ROOT / 'Art/Foundry'


class FoundryModels(unittest.TestCase):
    def test_every_model_is_the_listed_file(self):
        rows = json.loads((FOUNDRY / 'models.json').read_text(encoding='utf-8'))
        self.assertEqual({r['id'] for r in rows}, {p.stem for p in (FOUNDRY / 'models').glob('*.glb')})
        wrong = [r['id'] for r in rows if hashlib.sha256((FOUNDRY / f"models/{r['id']}.glb").read_bytes()).hexdigest() != r['sha256']]
        self.assertEqual(wrong, [])

    def test_the_pack_the_game_reads_holds_the_same_models(self):
        rows = json.loads((FOUNDRY / 'models.json').read_text(encoding='utf-8'))
        with zipfile.ZipFile(FOUNDRY / 'models.zip') as pack:
            found = {n: hashlib.sha256(pack.read(n)).hexdigest() for n in pack.namelist()}
        self.assertEqual(found, {f"{r['id']}.glb": r['sha256'] for r in rows}, 'Run python Art/Foundry/source/pack.py')

    def test_desktop_and_browser_ship_the_pack(self):
        for included in re.findall(r'(?m)^include_filter="([^"]*)"', (ROOT / 'export_presets.cfg').read_text(encoding='utf-8')):
            self.assertIn('Art/Foundry/models.zip', included)
            self.assertNotIn('.glb', included)


if __name__ == '__main__':
    unittest.main()
