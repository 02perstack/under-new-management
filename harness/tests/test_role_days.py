import itertools
import unittest
from harness.role_days import parts_for, summary, table


def role(*options):
    text = lambda value: {'en': value, 'es': value}
    return {'moments': [{'at': 10*i, 'options': [{'text': text(f'option {o}'), 'after': text(f'news {o}')} for o in range(n)]} for i, n in enumerate(options)],
            'play_goals': [{'text': text('a goal')}], 'play_best': [0, 1]}


def rows(options, wins):
    return [{'picks': list(p), 'met': [p in wins], 'valid': True, 'bare': [], 'holes': []} for p in itertools.product(*map(range, options))]


class RoleDayTests(unittest.TestCase):
    """ACC-4508: what the author of a role day is told about its choices."""

    def test_a_sound_day_has_shares_and_no_faults(self):
        found = summary(role(4, 3), rows((4, 3), {(0, 1), (1, 0)}))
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
        self.assertIn('moment 0, option 1 wins as often as option 0 of play_best (1 against 1): option 1', found['look'])
        self.assertFalse([line for line in found['look'] if 'moment 1' in line and 'as often as' in line]) # 1 against 2

    def test_a_long_day_is_shared_by_more_runs(self):
        self.assertEqual([parts_for(role(*[3]*n) | {'play': {'length': length}}) for n, length in ((2, 240), (5, 439), (6, 879))], [1, 3, 12])

    def test_missing_sets_are_an_error(self):
        with self.assertRaisesRegex(ValueError, 'Incomplete: 11'): summary(role(4, 3), rows((4, 3), set())[1:])


if __name__ == '__main__': unittest.main()
