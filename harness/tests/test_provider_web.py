"""One browser edition per organisation: each copy carries its own brand and nothing else changes."""
import contextlib
import io
import json
import re
import tempfile
import unittest
from pathlib import Path

from harness import provider_web

ROOT = Path(__file__).resolve().parents[2]


class ProviderWebTests(unittest.TestCase):
    def setUp(self):
        t = tempfile.TemporaryDirectory(); self.addCleanup(t.cleanup)
        self.base = Path(t.name)
        self.web = self.base / 'web'; self.web.mkdir()
        self.page = (ROOT / 'game/web/page.html').read_text(encoding='utf-8')
        (self.web / 'index.html').write_text(self.page, encoding='utf-8', newline='\n')
        (self.web / 'index.pck').write_bytes(b'game')

    def brand(self, stem, name, **over):
        path = self.base / f'{stem}.json'
        path.write_text(json.dumps({'format': 'work-in-motion-brand', 'version': 1, 'name': name, 'logo': 'iVBORw0KGgo=', **over}), encoding='utf-8')
        return path

    def run_tool(self, *brands):
        with contextlib.redirect_stdout(io.StringIO()) as out:
            code = provider_web.main(['--web', str(self.web), '--out', str(self.base / 'sites'), *map(str, brands)])
        return code, out.getvalue()

    def test_each_organisation_gets_its_own_copy(self):
        self.assertEqual(self.run_tool(self.brand('acme', 'Acme'), self.brand('globex', "O'Neil </script><b>"))[0], 0)
        for stem, name in (('acme', 'Acme'), ('globex', "O'Neil </script><b>")):
            text = (self.base / 'sites' / stem / 'index.html').read_text(encoding='utf-8')
            value = re.search(r'window\.unmBrand = (".*");</script>', text)[1]
            self.assertNotIn('<', value)
            self.assertEqual(json.loads(json.loads(value))['name'], name)
            self.assertEqual(text.replace(value, "''"), self.page)
            self.assertEqual((self.base / 'sites' / stem / 'index.pck').read_bytes(), b'game')
        self.assertEqual((self.web / 'index.html').read_text(encoding='utf-8'), self.page)

    def test_a_folder_is_never_overwritten(self):
        acme = self.brand('acme', 'Acme')
        self.run_tool(acme)
        kept = self.base / 'sites/acme/note.txt'; kept.write_text('mine')
        self.assertEqual(self.run_tool(acme)[0], 1)
        self.assertEqual(kept.read_text(), 'mine')

    def test_a_wrong_file_is_refused_before_anything_is_copied(self):
        for bad in (self.brand('a', ''), self.brand('b', 'B', format='x'), self.brand('c', 'C', logo='x' * provider_web.MAX_BYTES)):
            self.assertEqual(self.run_tool(bad)[0], 1)
        self.assertFalse((self.base / 'sites').exists())


if __name__ == '__main__': unittest.main()
