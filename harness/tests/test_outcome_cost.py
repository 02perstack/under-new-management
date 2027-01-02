"""#2168: cost per accepted outcome with a made-up example, unknown costs and no accepted result."""
import csv
import tempfile
import unittest
from pathlib import Path

from harness import outcome_cost
from harness.core import ROOT

INVESTMENT = ROOT / 'docs/investment'
ACTUALS = (INVESTMENT / 'actuals-register.csv').read_text(encoding='utf-8').strip().split(',')
BUDGET = (INVESTMENT / 'budget-forecast.csv').read_text(encoding='utf-8').strip().split(',')


def cost(kind, package='W1', **cells):
    return dict(work_package=package, cost_type=kind, currency='USD', **cells)


# The made-up example of docs/investment/README.md.
EXAMPLE = [cost('allocation', cash_outlay='0', allocated_usage='100', human_hours='0'),
           cost('direct', cash_outlay='20', allocated_usage='0', human_hours='0'),
           cost('direct', cash_outlay='0', allocated_usage='0', human_hours='2', imputed_rate='30'),
           cost('subscription_payment', cash_outlay='100')]


class OutcomeCostTests(unittest.TestCase):
    def line(self, actuals, counts):
        with tempfile.TemporaryDirectory() as temp:
            for name, header, rows in (('a.csv', ACTUALS, actuals), ('b.csv', BUDGET, [dict(work_package=p, accepted_outcomes=n) for p, n in counts])):
                with open(Path(temp) / name, 'w', encoding='utf-8', newline='') as handle:
                    writer = csv.DictWriter(handle, header)
                    writer.writeheader()
                    writer.writerows(rows)
            return outcome_cost.report(Path(temp) / 'a.csv', Path(temp) / 'b.csv').splitlines()[2]

    def test_the_example_costs_sixty_an_outcome_and_the_subscription_is_not_counted_twice(self):
        self.assertEqual(self.line(EXAMPLE, [('W1', '3')]), '| W1 | USD | 180.00 | 3 | 60.00 |')
        self.assertIn('is $60', (INVESTMENT / 'README.md').read_text(encoding='utf-8'))

    def test_an_unknown_part_is_at_least_and_no_accepted_result_gives_no_figure(self):
        unknown = EXAMPLE + [cost('direct', cash_outlay='10', allocated_usage='0', human_hours='')]
        self.assertEqual(self.line(unknown, [('W1', '1'), ('W1', '')]), '| W1 | USD | at least 190.00 | 1 | at least 190.00 |')
        self.assertIn('no figure is possible: no accepted outcome', self.line(EXAMPLE, [('W1', '0')]))
        self.assertIn('no figure is possible: accepted outcomes unknown', self.line(EXAMPLE, [('W1', '')]))
        self.assertIn('no figure is possible: no cost recorded', self.line([], [('W1', '2')]))
        self.assertIn('| none recorded |', self.line([], []))

    def test_wrong_values_and_mixed_currencies_are_refused(self):
        for rows, word in (([cost('direct', cash_outlay='ten')], 'cash_outlay'), ([cost('other')], 'cost_type'),
                           (EXAMPLE + [dict(EXAMPLE[1], currency='EUR')], 'currency')):
            with self.assertRaisesRegex(ValueError, word):
                self.line(rows, [('W1', '1')])

    def test_a_payment_without_an_allocation_is_no_cost_and_so_gives_no_figure(self):
        for package in ('W1', ''):
            line = self.line([cost('subscription_payment', package, cash_outlay='100')], [('W1', '3')])
            self.assertEqual(line, '| W1 |  | unknown | 3 | no figure is possible: no cost recorded; a subscription payment counts only through an allocation row |')

    def test_a_payment_for_several_packages_has_no_work_package(self):
        shared = EXAMPLE[:3] + [cost('subscription_payment', '', cash_outlay='100')]
        self.assertEqual(self.line(shared, [('W1', '3')]), '| W1 | USD | 180.00 | 3 | 60.00 |')
        with self.assertRaisesRegex(ValueError, 'work_package is empty'):
            self.line([cost('direct', '')], [])

    def test_a_second_count_and_a_count_without_a_package_are_refused(self):
        with self.assertRaisesRegex(ValueError, 'once per work package'):
            self.line(EXAMPLE, [('W1', '3'), ('W1', '3')])
        with self.assertRaisesRegex(ValueError, 'without a work_package'):
            self.line(EXAMPLE, [('', '3')])

    def test_the_blank_register_has_the_column(self):
        self.assertEqual(BUDGET[BUDGET.index('accepted_outcomes') + 1], 'cost_per_accepted_outcome')
