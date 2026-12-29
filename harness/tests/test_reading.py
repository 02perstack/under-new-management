"""Ten lessons keep to the reading level of docs/METHOD_MODULES.md (#1686). The figures say nothing about whether people know the words."""
import json
import unittest

from harness import reading


class ReadingTests(unittest.TestCase):
    def test_the_ten_lessons_hold_the_level_and_explain_their_words(self):
        self.assertEqual(10, len(set(reading.PLAIN)))
        for name in reading.PLAIN:
            lesson = reading.load(name)
            self.assertEqual([], reading.faults(lesson), name)
            self.assertEqual({'en': [], 'es': []}, reading.unexplained(lesson), name)
            self.assertGreaterEqual(len(lesson['words']), 5, name)

    def test_a_long_sentence_and_an_unexplained_abbreviation_are_found(self):
        lesson = json.loads(json.dumps(reading.load(reading.PLAIN[0])))
        lesson['scenarios'][0]['brief'] = {'en': 'One ' + 'more word ' * 12 + 'about the ZQX.', 'es': 'Una ' + 'palabra más ' * 14 + 'sobre la ZQX.'}
        found = reading.faults(lesson)
        self.assertEqual(['en: 28', 'es: 32'], [' '.join(line.split()[:2]) for line in found])
        self.assertEqual({'en': ['ZQX'], 'es': ['ZQX']}, reading.unexplained(lesson))

    def test_the_formulas_count_as_published(self):
        for word, count in (('machine', 2), ('guard', 1), ('table', 2), ('stopped', 1), ('started', 2), ('evidence', 3), ('operator', 4)):
            self.assertEqual(count, reading.syllables(word, 'en'), word)
        for word, count in (('máquina', 3), ('aire', 2), ('día', 2), ('ciudad', 2), ('leer', 2), ('país', 2), ('evidencia', 4), ('que', 1)):
            self.assertEqual(count, reading.syllables(word, 'es'), word)
        self.assertEqual(['Load 0.5 kg.', 'See 29 CFR 1910.212 now.', '(Then) stop'], reading.sentences('Load 0.5 kg. See 29 CFR 1910.212 now. (Then) stop'))

    def test_the_sheet_for_local_writers_fits_the_conversation_and_claims_no_version(self):
        """#1692: a renamed case must not leave the sheet pointing at nothing."""
        sheet = (reading.ROOT / 'Training/Local-Version.md').read_text(encoding='utf-8')
        case = reading.load('pe3-feedback-on-a-mistake')['scenarios'][1]
        self.assertEqual('talk', case['task']['type'])
        for part, language, draft in zip(sheet.split('\n# '), ('en', 'es'), ('No regional version exists yet', 'Aún no existe ninguna versión regional')):
            self.assertIn(f"**{case['title'][language]}**", part)
            self.assertIn(draft, part)
            self.assertEqual(6, sum(line[:2] in ('1.', '2.', '3.', '4.', '5.', '6.') for line in part.splitlines()))


if __name__ == '__main__': unittest.main()
