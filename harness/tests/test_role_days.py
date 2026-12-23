import copy
import itertools
import unittest
from harness.core import ROOT, read_json
from harness.role_days import RECORD, balance, fingerprint, parts_for, summary, table


def role(*options):
    text = lambda value: {'en': value, 'es': value}
    return {'moments': [{'at': 10*i, 'options': [{'text': text(f'option {o}'), 'after': text(f'news {o}')} for o in range(n)]} for i, n in enumerate(options)],
            'play_goals': [{'text': text('a goal')}], 'play_best': [0, 1]}


def rows(options, wins):
    return [{'picks': list(p), 'met': [p in wins], 'valid': True, 'bare': [], 'holes': []} for p in itertools.product(*map(range, options))]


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

    def test_every_playable_day_was_measured_as_it_is_and_is_balanced(self):
        """ACC-5000: a changed day needs a new measurement: python -m harness role-day <role>"""
        days = {key: day for key, day in read_json(ROOT/'Training/roles/role-days.json')['roles'].items() if 'moments' in day}
        record = read_json(ROOT/RECORD)
        self.assertEqual(sorted(record), sorted(days))
        for key, day in days.items():
            with self.subTest(key):
                self.assertEqual(record[key]['fingerprint'], fingerprint(day), 'changed after it was measured')
                self.assertEqual(balance(day, record[key]['wins']), [])
                self.assertFalse([share for share in record[key]['goals'] if share in (0, 100)])

    def test_a_long_day_is_shared_by_more_runs(self):
        self.assertEqual([parts_for(role(*[3]*n) | {'play': {'length': length}}) for n, length in ((2, 240), (5, 439), (6, 879))], [1, 3, 12])

    def test_missing_sets_are_an_error(self):
        with self.assertRaisesRegex(ValueError, 'Incomplete: 11'): summary(role(4, 3), rows((4, 3), set())[1:])


if __name__ == '__main__': unittest.main()
