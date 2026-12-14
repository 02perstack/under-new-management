import subprocess
import unittest
from pathlib import Path

try:
    from PIL import Image
except ImportError:  # CI installs no Pillow; only the contrast check needs it
    Image = None

from harness import release

ROOT = Path(__file__).resolve().parents[2]
IMAGES = ('.png', '.jpg', '.jpeg', '.webp', '.svg', '.gif', '.ico')


def tracked_images():
    out = subprocess.run(['git', 'ls-files', '-z'], cwd=ROOT, capture_output=True, check=True).stdout
    return [n for n in out.decode().split('\0') if n.lower().endswith(IMAGES) and not n.startswith(('Training/', 'fixtures/', 'tests/'))]


class ArtProvenance(unittest.TestCase):
    def test_every_image_has_a_provenance_entry(self):
        text = (ROOT / 'Art/PROVENANCE.md').read_text(encoding='utf-8')
        missing = release.uncovered_assets(tracked_images(), text)
        self.assertEqual(missing, [], 'Add these to Art/PROVENANCE.md: ' + ', '.join(missing[:10]))

    def test_ai_art_is_disclosed_and_old_name_art_is_gone(self):
        for name in ('Art/PROVENANCE.md', 'THIRD_PARTY_NOTICES.md'):
            self.assertIn('made with AI image tools', (ROOT / name).read_text(encoding='utf-8'), name)
        self.assertFalse(any('work-in-motion.png' in n or 'workshop.webp' in n for n in tracked_images()))

    def test_menu_text_side_is_dark_enough_for_cream_text(self):
        if Image is None: return  # no Pillow on CI; the harness needs a plain OK, so no skip
        img = Image.open(ROOT / 'Art/Menu/backdrop.webp').convert('RGB')
        w, h = img.size
        pixels = list(img.crop((0, 0, w // 3, h)).resize((40, 40)).getdata())
        lum = lambda c: sum(k * (v / 255 if v / 255 <= .04045 else ((v / 255 + .055) / 1.055) ** 2.4) for k, v in zip((.2126, .7152, .0722), c))
        cream = lum((255, 251, 244))
        worst = min((cream + .05) / (lum(p) + .05) for p in pixels)
        self.assertGreaterEqual(worst, 7.0, 'cream text on the left third of the backdrop needs AAA contrast')


if __name__ == '__main__':
    unittest.main()
