# Development investment registers (#261)

Blank templates for the programme owner. They are about the real cost of building and delivering the game, never the money inside it (#135).

**Do not commit real figures.** Copy the files somewhere private and fill them in there. This repository is public. Only approved totals may be quoted on an issue.

Nothing here authorises a purchase, a subscription or any spending. Where no budget has been set, write `unallocated`; the default for new paid tooling is then no new spend.

## Rules

- **Unknown is not zero.** Leave a cell empty when a figure is unknown and write `0` only when it is known to be nothing. A total with an empty part is reported as "at least", not as the total.
- **Outcomes are counted once per work package,** in `accepted_outcomes` of the budget file, not on each cost row. A second count for the same work package, or a count without one, is refused.
- **Count a cost once.** A subscription is recorded as cash once, when paid. Record that payment with `cost_type` `subscription_payment`; one that serves several work packages has no `work_package`. Where part of it is attributed to a work package, add an `allocation` row with that share in `allocated_usage` and `0` in `cash_outlay`. Never add API usage covered by the subscription on top of it. Review hours go in `human_hours`, not also into a cash column.
- **Economic cost and cash are different totals.** Economic cost = `cash_outlay` of `direct` rows + `allocated_usage` + `human_hours` × `imputed_rate`; `subscription_payment` rows are left out, because their use is counted by the allocations. Cash = every `cash_outlay`.
- **One currency per total.** Convert outside the register and note the rate used.

## Files

| File | Use |
|---|---|
| [actuals-register.csv](actuals-register.csv) | One row per cost, with its evidence |
| [budget-forecast.csv](budget-forecast.csv) | Per work package: limit, spent, committed, and what is left to do as low, base and high |
| [decision-log.csv](decision-log.csv) | Continue, pause or reduce, and why |
| [task-register.csv](task-register.csv) | One row per finished task, for [results by kind of task and model](TASK_RESULTS.md) |
| [pilot-register.csv](pilot-register.csv) | One row per try of the [matched pilot](PILOT.md) of two ways of working; not run yet |

## Budget, variance and forecast (monthly)

- `cap`, `actual`, `committed` and the estimates are on one basis, written in `basis`: `economic` or `cash`. Use one row per work package and `category` (work, AI and compute, infrastructure, validation, delivery), with its `unit` (money or hours).
- `actual` comes from the register. `committed` is promised but not yet paid.
- Forecast at completion = actual + committed + remaining, worked out for low, base and high.
- Variance = cap − forecast at completion. With no cap it is left empty.
- Write what the estimate assumes, mark each row one-off or recurring, and include work, AI and compute, infrastructure, and human commercial or acceptance checks. Include the cost of delivery too: preparation time per session, support effort per customer, scenario reuse, dependence on the creator facilitating, and upkeep of custom requests.
- Estimate effort from the open features and tasks. Do not give dates you cannot support.
- After each month, compare the base estimate with what happened, explain the difference and write the corrective action.

## Continue or pause

Review at a set point, not only when money runs short. Money already spent is not a reason to continue.

- **Continue** when measurable value and acceptance progress justify what is still to be spent.
- **Pause** when acceptance keeps failing, the scope is uncertain, demand is unvalidated (see [demand discovery](../demand/README.md)) or the limit is breached.
- **Reduce** only by an explicit decision of the owner. Never by quietly closing a requirement.

Record the reason, the next evidence needed and the date to look again.

## Cost per accepted outcome

For one work package:

cost per accepted outcome = economic cost of all its rows / outcomes accepted by someone other than who did the work

- The economic cost follows the rules above, so failed and abandoned tries are in it: their rows carry the same work package. Review time is in `human_hours`.
- With a part of the cost unknown the figure is written `at least X`.
- With no accepted outcome, or an unknown number of them, **no figure is possible**. It is not zero. The same holds when no cost is recorded: a subscription payment alone is not a cost of a work package until an `allocation` row says its share.
- Write the result in `cost_per_accepted_outcome`, on one row of the work package in the budget file.

To work it out from your private copies:

```
python -m harness.outcome_cost PATH_TO_ACTUALS.csv PATH_TO_BUDGET.csv
```

## Worked example (invented figures)

A $100 subscription share (an `allocation` row), $20 of compute paid directly (a `direct` row) and two hours of review at $30: economic cost $180 ($100 + $20 + $60). If the subscription was paid that month, cash is $120. With three accepted outcomes the cost per outcome is $60. With none, the ratio is unavailable, not zero.
