import copy
import itertools
import unittest
from harness.core import ROOT, read_json
from harness.role_days import KINDS, RECORD, VERSIONS, balance, by_kind, fingerprint, near_misses, parts_for, summary, table, version_faults


def role(*options):
    text = lambda value: {'en': value, 'es': value}
    return {'moments': [{'at': 10*i, 'options': [{'text': text(f'option {o}'), 'after': text(f'news {o}')} for o in range(n)]} for i, n in enumerate(options)],
            'play': {}, 'play_goals': [{'text': text('a goal'), 'at_least': 1}], 'play_best': [0, 1]}


def rows(options, wins):
    return [{'picks': list(p), 'met': [p in wins], 'had': [int(p in wins)], 'valid': True, 'bare': [], 'holes': []} for p in itertools.product(*map(range, options))]


class RoleDayTests(unittest.TestCase):
    """ACC-4508: what the author of a role day is told about its choices."""

    def test_a_sound_day_has_shares_and_no_faults(self):
        found = summary(role(4, 3) | {'play_equal': {'0.1': 'Also sound.', '1.0': 'Also sound.'}}, rows((4, 3), {(0, 1), (1, 0)}))
        self.assertEqual(found['faults'], [])
        self.assertIn('2 of 12 sets of choices meet every goal (17%)', found['text'])
        self.assertIn('0:   1 of 2  option 0\n       -> news 0', found['text'])
        self.assertIn('Winning sets: 01 10', found['text'])
        self.assertEqual([line for line in found['look'] if 'never wins' in line],
                         ['moment 0, option 2 never wins: option 2', 'moment 0, option 3 never wins: option 3', 'moment 1, option 2 never wins: option 2'])
        self.assertIn('| cook | 12 | 2 | 17% | 17% | none |', table({'cook': found}))

    def test_each_fault_is_named(self):
        def faults(wins, change=lambda played: None):
            played = rows((4, 3), wins)
            change(played)
            return '\n'.join(summary(role(4, 3), played)['faults'])
        self.assertIn('no set of choices meets every goal', faults(set()))
        self.assertIn('no set meets the goal: a goal', faults(set()))
        self.assertIn('play_best 01 misses: a goal', faults({(1, 0)}))
        self.assertIn('every set meets the goal', faults(set(itertools.product(range(4), range(3)))))
        self.assertIn('33.3% of the sets win', faults({(0, 1), (1, 0), (2, 1), (3, 0)}))
        self.assertIn('moment 0, option 0 wins whatever else', faults({(0, 0), (0, 1), (0, 2)}))
        self.assertIn('told in engine words: "Not enough cash." (1 sets, first 01)', faults({(0, 1)}, lambda played: played[1].update(bare=['Not enough cash.'])))
        self.assertIn('unfilled figure: "{sent} left"', faults({(0, 1)}, lambda played: played[0].update(holes=['{sent} left'])))
        self.assertIn('invalid state', faults({(0, 1)}, lambda played: played[0].update(valid=False)))

    def test_the_most_popular_option_is_shown_to_the_author(self):
        found = summary(role(4, 3), rows((4, 3), {(0, 1), (1, 1), (2, 0)}))
        self.assertIn('moment 1, option 1 is in 2 of 3 winning sets: option 1', found['look'])

    def test_an_option_that_wins_as_often_as_the_best_one_needs_a_reason(self):
        day, wins = role(4, 3), ['01', '11', '20']
        found = balance(day, wins)
        self.assertIn('moment 0, option 1 wins as often as option 0 of play_best (1 against 1) and play_equal does not say why: option 1', found)
        self.assertFalse([line for line in found if 'moment 1' in line]) # 1 against 2
        day['play_equal'] = {'0.1': 'Both are sound.', '0.2': 'Dearer, and just as safe.'}
        self.assertEqual(balance(day, wins), [])
        self.assertEqual(balance(day, ['01', '00']), ['moment 1, option 0 wins as often as option 1 of play_best (1 against 1) and play_equal does not say why: option 0',
                                                      'play_equal 0.1 is no longer needed', 'play_equal 0.2 is no longer needed'])

    def test_the_fingerprint_follows_the_rules_and_not_the_wording(self):
        day = role(4, 3)
        worded, ruled = copy.deepcopy(day), copy.deepcopy(day)
        worded['moments'][0]['options'][0]['text']['es'] = 'otra'
        ruled['moments'][0]['options'][0]['do'] = [{'do': 'note'}]
        self.assertEqual(fingerprint(worded), fingerprint(day))
        self.assertNotEqual(fingerprint(ruled), fingerprint(day))
        heard = {'fact': 'checked', 'at_least': 2}  # #1618: a spoken line may follow the count of questions, a goal may not
        spoken, aimed = copy.deepcopy(day), copy.deepcopy(day)
        spoken['moments'][0]['also'] = [heard]
        aimed['play_goals'] = aimed['play_goals']+[heard]
        self.assertEqual(fingerprint(spoken), fingerprint(day))
        self.assertNotEqual(fingerprint(aimed), fingerprint(day))

    def test_every_playable_day_was_measured_as_it_is_and_is_balanced(self):
        """ACC-5000: a changed day needs a new measurement: python -m harness role-day <role>"""
        days = {key: day for key, day in read_json(ROOT/'Training/roles/role-days.json')['roles'].items() if 'moments' in day}
        record = read_json(ROOT/RECORD)
        self.assertEqual(sorted(record), sorted(days))
        for key, day in days.items():
            with self.subTest(key):
                self.assertEqual(record[key]['fingerprint'], fingerprint(day), 'changed after it was measured')
                self.assertEqual(balance(day, record[key]['wins']), [])
                self.assertEqual(version_faults(day, record[key].get('versions', {})), [])
                self.assertFalse([share for share in record[key]['goals'] if share in (0, 100)])

    def test_the_three_days_with_one_answer_have_a_second(self):
        """#1826: each was measured again after a second defensible route was added."""
        record = read_json(ROOT/RECORD)
        for key in ('production_operator', 'maintenance_manager', 'quality_manager'):
            with self.subTest(key): self.assertGreaterEqual(len(record[key]['wins']), 2)

    def test_every_version_of_a_day_has_a_second_answer(self):
        """#1555: a learner who opens a day again with other facts does not meet a day with one set of answers either."""
        for key, day in read_json(ROOT/RECORD).items():
            self.assertEqual({number: wins for number, wins in day.get('versions', {}).items() if len(wins) < 2}, {}, key)

    def test_the_quality_manager_has_two_sound_ways_and_a_wrong_one_loses(self):
        """#1555: at the second decision, measuring five sheets first and measuring everything both work. Asking the supplier brings a paper for another delivery."""
        day = read_json(ROOT/RECORD)['quality_manager']
        for number, wins in ({'0': day['wins']} | day['versions']).items():
            with self.subTest(version=number): self.assertEqual({win[1] for win in wins}, {'0', '1'})

    def test_three_days_can_be_won_with_a_prepared_bold_plan(self):
        """#1830: the picks that make each route, as moment: option. All of them are marked bold."""
        record, marks = read_json(ROOT/RECORD), read_json(ROOT/KINDS)
        for key, check, bold in (('estimator', {0: 2}, {1: 0}), ('project_manager', {0: 1}, {1: 0}),
                                 ('chief_financial_officer', {1: 1}, {0: 1, 2: 3, 3: 0})):
            with self.subTest(key):
                self.assertEqual({'B'}, {marks[key][moment][option] for moment, option in bold.items()})
                routes = [win for win in record[key]['wins'] if all(win[m] == str(o) for m, o in bold.items())]
                self.assertTrue(routes)
                self.assertTrue(all(win[m] == str(o) for win in routes for m, o in check.items()), 'the bold plan wins without its check')

    def test_a_version_nobody_can_win_or_that_was_not_measured_is_a_fault(self):
        """#1815: every published version is measured and stays within the share a day may have."""
        day = role(4, 3) | {'play': {'vary': []}}
        sound = {str(number): ['01'] for number in range(1, VERSIONS+1)}
        self.assertEqual(version_faults(day, sound), [])
        self.assertIn('version 2: 0.0% of the sets win', version_faults(day, sound | {'2': []})[0])
        self.assertIn('version 3: 33.3% of the sets win', version_faults(day, sound | {'3': ['00', '01', '02', '10']})[0])
        self.assertIn('should be measured', version_faults(day, {'1': ['01']})[0])
        self.assertEqual(version_faults(role(4, 3), {}), [])

    def test_the_gdscript_and_the_harness_know_the_same_versions(self):
        self.assertIn(f'const VERSIONS={VERSIONS}\n', (ROOT/'game/sim/role_day.gd').read_text(encoding='utf-8'))

    def test_near_misses_name_the_goal_and_what_was_reached(self):
        """#1819: where a second good answer is blocked, and by how much."""
        day = role(2, 2)
        day['play_goals'] = [{'text': {'en': 'six orders'}, 'at_least': 6}, {'text': {'en': 'no breakdown'}, 'at_least': 1}]
        played = [{'picks': [0, 0], 'met': [False, True], 'had': [5, 1]}, {'picks': [0, 1], 'met': [False, False], 'had': [2, 0]}, {'picks': [1, 1], 'met': [True, True], 'had': [6, 1]}]
        self.assertEqual(near_misses(day, played), ['', 'One goal short:', '  six orders (needs 6): 00 had 5'])

    def test_a_long_day_is_shared_by_more_runs(self):
        self.assertEqual([parts_for(role(*[3]*n) | {'play': {'length': length}}) for n, length in ((2, 240), (5, 439), (6, 879))], [1, 3, 12])

    def test_every_option_has_a_kind(self):
        marks = read_json(ROOT/KINDS)
        roles = {key: role for key, role in read_json(ROOT/'Training/roles/role-days.json')['roles'].items() if 'moments' in role}
        self.assertEqual({key: [len(m['options']) for m in role['moments']] for key, role in roles.items()},
                         {key: [len(letters) for letters in marks[key]] for key in marks if key != 'about'})
        self.assertEqual(set('BCOS'), set(''.join(letters for key in roles for letters in marks[key])))

    def test_a_kind_that_wins_more_than_an_even_choice_is_above_one(self):
        roles = {'x': {'moments': [{'options': [0, 1]}, {'options': [0, 1]}], 'play_best': [0, 1]}}
        found, without = by_kind(roles, {'x': {'wins': ['01', '00']}}, {'x': ['BC', 'OC']})
        self.assertEqual((2.0, 0.5, 1.0), (found['B']['ratio'], found['C']['ratio'], found['O']['ratio']))
        self.assertEqual((1, 1, None, []), (found['B']['best'], found['C']['best'], found['S']['ratio'], without))
        self.assertEqual(['x'], by_kind(roles, {'x': {'wins': ['01']}}, {'x': ['CB', 'OC']})[1])

    def test_missing_sets_are_an_error(self):
        with self.assertRaisesRegex(ValueError, 'Incomplete: 11'): summary(role(4, 3), rows((4, 3), set())[1:])


if __name__ == '__main__': unittest.main()
