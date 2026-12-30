import json
import re
import tempfile
import unittest
from pathlib import Path
from harness.core import ROOT, read_json
from harness.lesson_builder import (T, cell, choice, item, level, misconception, module, number, ok, register, scenario, slip,
                                    source, spanish_numbers, weighted)


def build(root):
    text = T('Costs $1,500', 'Cuesta $1,500')
    cost = item('cost', text, 1500, text, errors=[(150, 1, 'slip', text), (15, 1, '', text)])
    table = register('plan', text, [number('n', text), choice('who', text, [('a', text)]), weighted('sum', text, ['n'], [2])], [('saw', text)],
                     {'saw.who': cell('a', text, {'b': slip('No', 'No, no', 'slip')})})
    case = scenario('s1', 1, text, text, text, text, {'type': 'calculation', 'items': [cost]})
    return module('demo', 'XX1', 'B', 1, text, text, [('work', 'apply', text)], [source('A page', 'https://example.org', 'Spain', '2026-01-02')],
                  text, {'covers': text}, [case], scenario('f', 2, text, text, text, text, {}, True), {'plan': table},
                  {'outcomes': [{'id': 'work', 'levels': [level(0, text), level(1, text, ok('s1', ['cost']))]}]},
                  [misconception('slip', text, text, ['s1']), misconception('late', text, text, ['s1'], ('choice', 'late'))],
                  {'session_minutes': 90}, root=root)


class LessonBuilderTests(unittest.TestCase):
    """ACC-5002: a lesson file from a short script."""

    def test_the_file_has_every_part_of_a_module_and_stays_a_draft(self):
        with tempfile.TemporaryDirectory() as temp:
            (Path(temp)/'Training/modules').mkdir(parents=True)
            built = build(Path(temp))
            lesson = read_json(Path(temp)/'Training/modules/demo.json')
        self.assertEqual(lesson, built)
        self.assertLessEqual(set(read_json(ROOT/'Training/modules/framework-example.json')), set(lesson))
        self.assertEqual(lesson['review'], {'state': 'draft', 'reviewer': '', 'date': ''})
        self.assertEqual(lesson['title'], {'en': 'Costs $1,500', 'es': 'Cuesta 1.500\u00a0$'})
        self.assertEqual([error.get('misconception') for error in lesson['scenarios'][0]['task']['items'][0]['errors']], ['slip', None])
        self.assertEqual(lesson['registers']['plan']['answer']['cells']['saw.who']['errors']['b']['misconception'], 'slip')
        self.assertEqual(lesson['rubric']['outcomes'][0]['levels'][1]['when'], {'all': [{'metric': 's1:ok.cost', 'eq': True}]})
        self.assertEqual([entry['detect']['any'][0]['metric'] for entry in lesson['misconceptions']], ['misconception.slip', 'choice'])
        self.assertEqual(lesson['instructor']['reading'], [{'cite': 'A page', 'status': 'confirmed'}])

    def test_levels_carry_the_names_the_game_accepts(self):
        scale = re.search(r'const SCALE=(\[.*\])', (ROOT/'game/sim/rubric_engine.gd').read_text(encoding='utf-8'))[1]
        self.assertEqual([level(n, T('a', 'a'))['name'] for n in range(3)], json.loads(scale))

    def test_spanish_numbers(self):
        for english, spanish in {'$8,000.50': '8.000,50\u00a0$', '2.5 h, 1,500 kg': '2,5 h, 1.500 kg', '$5 / 10': '5 / 10\u00a0$',
                                 'pasos 1, 2 y 3.': 'pasos 1, 2 y 3.', '37 tiendas, 65%': '37 tiendas, 65%'}.items():
            self.assertEqual(spanish_numbers(english), spanish)

    def test_no_document_carries_a_typed_count_of_lessons(self):
        """ACC-5002: the count went stale in two documents; the game's list shows it."""
        for name in ('docs/METHOD_MODULES.md', 'docs/TRAINING.md'):
            self.assertEqual(re.findall(r'\b\d+ (?:other |draft |hazard |short )*(?:files in `Training/modules|lessons)', (ROOT/name).read_text(encoding='utf-8')), [], name)


if __name__ == '__main__': unittest.main()
