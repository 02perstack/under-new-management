"""The phone lesson is one small page with every word in two languages, and it travels with the browser game (#1682, #1685).
harness/web_smoke.py reads it by touch in Chrome; no real phone is tested anywhere."""
import json
import re
import tempfile
import unittest
from pathlib import Path

from harness import real_pack, release

ROOT = Path(__file__).resolve().parents[2]
PAGE = ROOT / 'Training/Phone-Lesson.html'


def texts(value):
    """Every text of the lesson as its two languages."""
    if isinstance(value, dict) and set(value) == {'en', 'es'}: return [value]
    if isinstance(value, dict): value = list(value.values())
    return [found for part in value for found in texts(part)] if isinstance(value, list) else []


class PhoneLessonTests(unittest.TestCase):
    def setUp(self):
        self.page = PAGE.read_text(encoding='utf-8')
        self.lesson = json.loads(re.search(r'<script type="application/json" id="lesson">(.*?)</script>', self.page, re.S)[1])

    def test_it_is_small_and_asks_for_nothing_else(self):
        self.assertLess(len(PAGE.read_bytes()), 20_000)  # the size that game/web/page.html promises
        self.assertEqual([], re.findall(r'(?:src|href)=|https?://|url\(', self.page))
        for modern in ('=>', 'let ', 'const ', '`'): self.assertNotIn(modern, self.page.split('<script>')[1], 'old phones have old browsers')

    def test_every_text_is_there_in_both_languages_and_short(self):
        found = texts(self.lesson)
        self.assertGreater(len(found), 50)
        for text in found:
            for language, most in (('en', 20), ('es', 23)):
                self.assertTrue(text[language].strip())
                for sentence in re.split(r'(?<=[.!?:])\s+', text[language]): self.assertLessEqual(len(sentence.split()), most, sentence)
            self.assertEqual(re.findall(r'\d+', text['en']), re.findall(r'\d+', text['es']), text['en'])

    def test_the_numbers_of_the_story_agree_with_its_picture(self):
        before, after = [step['hours'] for step in self.lesson['steps'] if 'hours' in step]
        for hours, total, waiting in ((before, 48, 42), (after, 24, 18)):
            self.assertEqual(total, sum(h for h, _ in hours))
            self.assertEqual(waiting, sum(h for h, kind in hours if kind == 0))
            self.assertEqual([(1, 1), (4, 2), (1, 3)], [tuple(part) for part in hours if part[1]])

    def test_each_question_has_one_best_answer_and_a_reason_for_every_answer(self):
        questions = [step['options'] for step in self.lesson['steps'] if 'options' in step]
        self.assertEqual(4, len(questions))
        for options in questions:
            self.assertEqual((3, 1), (len(options), sum(option['best'] for option in options)))
            self.assertTrue(all(option['why']['en'] for option in options))
        self.assertGreater(len({[option['best'] for option in options].index(True) for options in questions}), 1)

    def test_it_says_that_nobody_checked_it(self):
        self.assertIn('Nobody who runs a small workshop has checked this lesson yet', self.lesson['label']['en'])
        self.assertIn('Ninguna persona', self.lesson['label']['es'])

    def test_it_lies_beside_every_browser_game(self):
        with tempfile.TemporaryDirectory() as temp:
            site = Path(temp)
            with self.assertRaises(FileNotFoundError): real_pack.pack_all(site, site)
            for name, source in real_pack.BESIDE.items(): self.assertTrue((ROOT / source).is_file(), name)
        page = (ROOT / 'game/web/page.html').read_text(encoding='utf-8')
        self.assertEqual({'lesson.html', 'offline.js'}, set(real_pack.BESIDE))
        self.assertIn('href="lesson.html"', page)
        self.assertIn("register('offline.js')", page)
        self.assertIn('pack_all(', (ROOT / 'harness/release.py').read_text(encoding='utf-8'))
        self.assertIn('Training/Phone-Lesson.html', release.shipped(ROOT))  # also a file in the Windows package, to copy to a phone

    def test_the_page_tells_the_size_and_waits_for_a_yes(self):
        page = (ROOT / 'game/web/page.html').read_text(encoding='utf-8')
        self.assertEqual(2, page.count('    ask: '))
        self.assertLess(page.index("show('words', words[phone ? 'phone' : 'ask']"), page.index("createElement('script')"))
        self.assertIn('if (!ask) { start(); return; }', page)


if __name__ == '__main__': unittest.main()
