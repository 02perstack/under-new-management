"""#2158: a picture counts as approved only with a person's name, and a difference is shown side by side."""
import contextlib
import io
import json
import struct
import tempfile
import unittest
import zlib
from pathlib import Path
from unittest import mock

from harness import visual


def png(grey, width=1440, height=900):
    def chunk(kind, body): return struct.pack('>I', len(body)) + kind + body + struct.pack('>I', zlib.crc32(kind + body))
    rows = (b'\0' + bytes([grey])*width)*height
    return b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', width, height, 8, 0, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(rows)) + chunk(b'IEND', b'')


def captured(shots, revision='r1'):
    shots.mkdir(exist_ok=True)
    (shots/'capture.json').write_text(json.dumps({'revision': revision, 'engine': '4.7.2', 'renderer': 'gl_compatibility'}))


class VisualTests(unittest.TestCase):
    def test_approved_pictures_are_compared_and_a_difference_is_shown_side_by_side(self):
        with tempfile.TemporaryDirectory() as temp:
            shots, approved, out = (Path(temp)/name for name in ('shots', 'approved', 'out'))
            captured(shots)
            for grey, screen in enumerate(visual.SCREENS[:2]): (shots/(screen + '.png')).write_bytes(png(grey))
            self.assertEqual(['not approved', 'not approved', 'not captured'], list(visual.compare(shots, approved, out).values()))
            with self.assertRaises(ValueError): visual.approve(shots, 'title', '  ', approved)
            for screen in visual.SCREENS[:2]: visual.approve(shots, screen, 'Example Person', approved)
            (shots/'floor.png').write_bytes(png(9))
            captured(shots, 'r2')
            self.assertEqual(['same', 'differs', 'not captured'], list(visual.compare(shots, approved, out).values()))
            page = (out/'index.html').read_text(encoding='utf-8')
            self.assertIn('New pictures: revision r2, engine 4.7.2, renderer gl_compatibility.', page)
            self.assertIn('Approved by Example Person: revision r1, engine 4.7.2, renderer gl_compatibility.', page)
            self.assertTrue('src="floor-approved.png"' in page and 'src="floor-new.png"' in page)
            # A picture swapped under an old approval is not approved any more.
            (approved/'title.png').write_bytes(b'swapped')
            self.assertEqual('not approved', visual.compare(shots, approved, out)['title'])

    def test_pictures_without_a_finished_capture_are_neither_compared_nor_approved(self):
        with tempfile.TemporaryDirectory() as temp:
            shots, approved, out = (Path(temp)/name for name in ('shots', 'approved', 'out'))
            shots.mkdir()
            (shots/'title.png').write_bytes(png(1))
            for text in (None, '[]', '{"revision": "r1", "engine": "4.7.2"}', '{"revision": " ", "engine": "4.7.2", "renderer": "x"}'):
                if text is not None: (shots/'capture.json').write_text(text)
                with self.subTest(text):
                    with self.assertRaises(ValueError): visual.compare(shots, approved, out)
                    with self.assertRaises(ValueError): visual.approve(shots, 'title', 'Example Person', approved)
            self.assertFalse(approved.exists() or out.exists())
            with contextlib.redirect_stdout(io.StringIO()) as said: self.assertEqual(2, visual.main(['compare', str(shots)]))
            self.assertIn('visual_shots.gd', said.getvalue())

    def test_an_approval_needs_a_whole_picture_and_a_first_and_last_name(self):
        with tempfile.TemporaryDirectory() as temp:
            shots, approved = Path(temp)/'shots', Path(temp)/'approved'
            captured(shots)
            good = png(1)
            for data in (b'', b'x', good[:-20], png(1, 1439), png(1, 900, 1440), None):
                (shots/'title.png').unlink(missing_ok=True)
                if data is not None: (shots/'title.png').write_bytes(data)
                with self.subTest(data and len(data)), self.assertRaises(ValueError): visual.approve(shots, 'title', 'Example Person', approved)
            (shots/'title.png').write_bytes(good)
            for name in ('', 'x', 'Example', 'x y', 'Example 12', 'Example P.'):
                with self.subTest(name), self.assertRaises(ValueError): visual.approve(shots, 'title', name, approved)
            self.assertFalse(approved.exists())
            with mock.patch.object(visual, 'approve') as approve, contextlib.redirect_stdout(io.StringIO()) as said:
                visual.main(['approve', str(shots), 'title', '--by', 'Example Person'])
            approve.assert_called_once()
            self.assertIn('Only the named person may run this', said.getvalue())


if __name__ == '__main__':
    unittest.main()
