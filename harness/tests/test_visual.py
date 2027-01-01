"""#2158: a picture counts as approved only with a person's name, and a difference is shown side by side."""
import tempfile
import unittest
from pathlib import Path

from harness import visual


class VisualTests(unittest.TestCase):
    def test_approved_pictures_are_compared_and_a_difference_is_shown_side_by_side(self):
        with tempfile.TemporaryDirectory() as temp:
            shots, approved, out = (Path(temp)/name for name in ('shots', 'approved', 'out'))
            shots.mkdir()
            for screen in visual.SCREENS[:2]: (shots/(screen + '.png')).write_bytes(screen.encode())
            self.assertEqual(['not approved', 'not approved', 'not captured'], list(visual.compare(shots, approved, out).values()))
            with self.assertRaises(ValueError): visual.approve(shots, 'title', '  ', approved)
            for screen in visual.SCREENS[:2]: visual.approve(shots, screen, 'Example Person', approved)
            (shots/'floor.png').write_bytes(b'changed')
            self.assertEqual(['same', 'differs', 'not captured'], list(visual.compare(shots, approved, out).values()))
            page = (out/'index.html').read_text(encoding='utf-8')
            self.assertIn('Approved by Example Person.', page)
            self.assertTrue('src="floor-approved.png"' in page and 'src="floor-new.png"' in page)
            # A picture swapped under an old approval is not approved any more.
            (approved/'title.png').write_bytes(b'swapped')
            self.assertEqual('not approved', visual.compare(shots, approved, out)['title'])


if __name__ == '__main__':
    unittest.main()
