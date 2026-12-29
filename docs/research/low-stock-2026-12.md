# Does the game punish low stock? (#1598)

Measured on 28 and 29 December 2026 with `harness/probes/low_stock.gd`: the same careful campaign, eight shifts at Balanced difficulty, from
each of the three starting sites, with six different runs of daily problems. Only the way of buying sheet metal differs. That makes 72 campaigns.

| How the player buys | Money at the end | Contract won | Late orders | Minutes without metal while an order waited | Units left at each close |
|---|---|---|---|---|---|
| Plenty: up to 24 units every morning | $24,560 | 14 of 18 | 5.6 | 0 | 9.5 |
| Up to 16 every morning, and nothing after that | $25,265 | 8 of 18 | 7.4 | 177 | 0.8 |
| Low: 8 units, topped up all day | $24,464 | 14 of 18 | 5.4 | 6 | 9.9 |
| Almost none: one load whenever the shelf is empty | $25,707 | 14 of 18 | 5.7 | 42 | 7.3 |

Late orders and minutes are totals for eight shifts, averaged over the 18 campaigns of each row.

**Low stock is not punished.** Keeping almost nothing wins as often as keeping plenty and ends with about $1,150 more. What costs a player
the contract is running dry *and not ordering again*: each empty minute delays an order, and a late order is paid at 70%. That is the cause the
game states, and it explains the difference, so **no number was changed**.

**What the game leaves out.** Metal on the shelf ties up cash but costs nothing to keep. At the 25% a year that the inventory page uses, eight
units ($640) would cost about 64 cents a shift, too little to change any row. A supplier who fails to deliver would hurt low stock more; these
campaigns have only the ordinary daily problems, and among them a late load.

**Limits.** One careful, scripted way of playing, at one difficulty. It is a measurement of this game and says nothing about real workshops.
The review idea L-230, that bold play in the Market should be able to win, is a separate question and was not measured here.
