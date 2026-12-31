# One trading week, two sets of books

**Draft. No accountant has checked these pages.** An AI tool prepared them. The company, the people and all amounts are invented.

An accountant can check here whether the game keeps its books correctly (#1538). The same week is in two sets of books: the game's, and one worked out from the documents alone.

| Checked by (name) | Job | Date | Result |
|---|---|---|---|
| | | | |

Fill in this row only after a real check. [The review policy](../REVIEW_POLICY.md) says what a review needs.

## Assumptions of the worked set

These are sample values, not advice. Please change what you would do differently.

1. Income tax is 25 % of the profit before tax. The rate is invented.
2. The machine loses 1/104 of its price every week, with nothing left at the end. The week of purchase counts in full.
3. Suppliers are paid 30 days after the invoice.
4. Two of the eight sheets of invoice D05 never arrived. The company claims their price from the supplier and pays only for six.
5. Wages are paid on the last working day for the days before it. The last day is paid in the next week, so it is owed at the end.
6. Sheets leave the store in the order they came in (first in, first out).
7. An order carries its sheets and the hours worked on it. Office, store and electricity are costs of the week, and no share of them or of the machine is added to stock.
8. A late order is invoiced at the lower price of its contract, and that price is the revenue.
9. There is no sales tax.

## The files

| File | What it holds |
|---|---|
| `source-documents.csv` | The 23 documents of the week: invoices, time sheets, material slips and deliveries. A minute counts from the start of the week, which has 10080 |
| `worked-set.csv` | The accounts worked out from those documents, with the calculation beside each amount |
| `ledger-entries.csv` | Every entry that the game's ledger posted for the same documents, and what is accrued but not posted yet |
| `differences.csv` | Both sets line by line: the difference, its kind and its cause |

`tests/worked_books_tests.gd` plays the week from the documents through the game's own purchases, wages, orders and payments. It fails when the entries change, when the week cannot be repeated exactly, or when a difference is not the one written down.

## Causes of the differences

All differences are stated simplifications of the game. None is a mistake in the worked set.

| | The game | The worked set | Effect on the week |
|---|---|---|---|
| A | A machine starts to lose value in the week after its purchase | It starts in the week of purchase | 50.00 less cost |
| B | Missing sheets are a loss at once; there is no claim on a supplier | The supplier owes their price | 144.00 more cost |
| C | There is no income tax | 25 % of the profit | 318.50 less cost |
| D | Supplier invoices are paid when the order is placed | They are owed for 30 days | 1376.00 less cash |
| E | Wages are paid minute by minute | The last day is owed at the end of the week | 360.00 less cash |

## Found while preparing this

A first fault, now corrected: hours on an order that was still unfinished at the end of a week moved into the next week when that order was finished. The closed week then showed too much cash and too little work in progress. The game now closes these hours in their own week (`unfinished_labour` in `tests/statements_tests.gd`).

A second fault, also corrected: hours on a component never reached the order it joined, so that order looked cheaper than it was (`components_at_week_end` in `tests/stock_labour_valuation_tests.gd`).

## Questions for the accountant

1. Is any line of the worked set wrong for a small workshop?
2. Is one of the causes A to E too far from real work for a learner? Which one should be corrected first?
3. Should a share of the store, the machine and the electricity be part of the cost of stock?
