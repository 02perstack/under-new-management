# One known problem a shift: what the bots measured

Measured on 23 December 2026 with `harness/probes/shift_problem_bots.gd` (ACC-4664). These are bots, not players. Nobody has tested yet whether the choice is fun.

## Each answer, one shift at a time

205 shifts, from all three starts and all three difficulties. Each evening was played again with each kind of problem and each answer. "Money" is the difference with the same shift without a problem.

| Problem | Answer | Orders on time | Money | More, same or fewer on time than leaving it |
|---|---|---|---|---|
| Planned machine stop (59) | none | 6.4 | | |
| | Leave it | 4.7 | -$750 | |
| | Move it to the end of the shift | 6.1 | -$319 | 31 / 23 / 5 |
| | Have it done tonight | 6.4 | -$360 | 33 / 26 / 0 |
| Someone away (28) | none | 6.1 | | |
| | Leave it | 4.0 | -$1,073 | |
| | Pay for a taxi back | 6.1 | -$88 | 24 / 4 / 0 |
| | Teach somebody | 5.3 | -$690 | 14 / 14 / 0 |
| Late supplier (59) | none | 6.4 | | |
| | Leave it | 2.6 | -$1,719 | |
| | Send somebody to collect it | 6.1 | -$113 | 38 / 19 / 2 |
| | Buy from the other supplier | 6.4 | -$85 | 41 / 7 / 11 |
| Rush order (59) | none | 6.4 | | |
| | Take it | 6.2 | -$183 | |
| | Make it first | 5.9 | +$556 | 24 / 15 / 20 |
| | Say no | 6.4 | $0 | 11 / 47 / 1 |

## Ten shifts in a row

90 runs: two starts (Empty site and Turnaround), three difficulties, three run seeds, five bots. "On time" counts shifts 4 to 10.

| Bot | On time | Cash at the end |
|---|---|---|
| Does nothing at all | 5.8 | $27,607 |
| Runs the shop well, leaves every problem | 36.0 | $31,534 |
| Runs the shop well, takes the answer that did best on a copy | 41.4 | $35,592 |
| Only answers an absence, with a taxi | 37.2 | $32,325 |
| Only answers an absence, by teaching | 36.7 | $31,648 |

Against leaving every problem, trying the answers first kept more orders on time in 16 of 18 runs, the same in 1 and fewer in 1. It ended with more cash in all 18. No run had the same kind twice in a row, and no run went below zero cash.

## What this says

- Preparing pays, and leaving a problem still keeps some orders.
- The rush order is the only real gamble: making it first earns the most money and delays other orders about as often as it helps.
- Teaching costs more than the taxi and rarely earns it back within ten shifts.
- **A late supplier is the hardest problem.** Left alone, it takes most of the shift.
- **Hard, Turnaround start:** a player who runs the shop well but never answers a problem did not win the district contract in 16 shifts. In the same campaign without these problems it takes 9. The balance test therefore plays a careful player who answers each evening, always the same cheap way: move the stop, pay the taxi, collect the material, refuse the rush order.

## Why Supported has no announced problems

Supported promises to forgive a costly start (`tests/economy_balance_tests.gd`). Without these problems, a player who buys the dearest cutting machine on day one still wins in 12 shifts. With them, answering in the careful way each evening, that player won only some campaigns within 16 shifts:

| Rule tried on Supported, Empty site | Campaigns won |
|---|---|
| Same as on Standard | 2 of 8 |
| Problems a third shorter | 1 of 8 |
| None after a shift that missed its delivery target | 5 of 8 |
| None after a shift with under half the promises kept | 5 of 8 |
| Only after a shift with three quarters of the promises kept | 10 of 16 |

No rule kept the promise, so Supported announces no problems. The tables above were measured before that decision and still include Supported.

## Not measured

- People. The "Try each on a copy" button may make the choice too easy, because it shows the best answer.
- The Functioning shop start over ten shifts in a row.
