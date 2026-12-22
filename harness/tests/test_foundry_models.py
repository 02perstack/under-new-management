import hashlib
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FOUNDRY = ROOT / 'Art/Foundry'


class FoundryModels(unittest.TestCase):
    def test_every_model_is_the_listed_file(self):
        rows = json.loads((FOUNDRY / 'models.json').read_text(encoding='utf-8'))
        self.assertEqual({r['id'] for r in rows}, {p.stem for p in (FOUNDRY / 'models').glob('*.glb')})
        wrong = [r['id'] for r in rows if hashlib.sha256((FOUNDRY / f"models/{r['id']}.glb").read_bytes()).hexdigest() != r['sha256']]
        self.assertEqual(wrong, [])

    def test_desktop_packs_the_models_and_browser_leaves_them_out(self):
        presets = re.split(r'(?m)^\[preset\.\d+\]$', (ROOT / 'export_presets.cfg').read_text(encoding='utf-8'))[1:]
        for preset in presets:
            excluded = 'Art/Foundry/*' in re.search(r'exclude_filter="([^"]*)"', preset).group(1)
            web = 'platform="Web"' in preset
            self.assertEqual(excluded, web)
            if not web: self.assertIn('Art/Foundry/models/*.glb', re.search(r'include_filter="([^"]*)"', preset).group(1))


if __name__ == '__main__':
    unittest.main()
