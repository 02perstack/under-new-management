# Leadership cases and strategy comparison (Build 17C)

> Codes in brackets, such as PX-071 or ACC-290, link this text to rows in the project's requirements ledger. Build numbers such as "build 17C" name the development build that added a feature. See [IDs you will meet](../docs/README.md#ids-you-will-meet).

## Coach, delegate or intervene (PX-050, ACC-290)

`cases/leadership-cases.json` runs The Rush Order three times with the same authored policy, changing only the leader's route. `leadership_cases_tests.gd` measures each one.

| Route | Benefit (measured) | Cost (measured) |
| --- | --- | --- |
| Coach: cross-train Jules | Most promises kept (4 on time) and the highest closing cash | 30 crew minutes off the floor and a lower cash floor than delegation |
| Delegate: $600 dock lead | Highest cash floor; every purchase audited | 200 refused purchases, rush order undelivered, fewer promises kept |
| Intervene: express kits | Rush order finishes (minute 206) where the delegated route never does | Express premium on cash; the Assembly bench stays the constraint, so cross-trained cover still wins |

`Guide.leadership_debrief_lines` in `workshop_guide.gd` builds the debrief text: route, leader action, measured result, benefit, cost and risk. 17B surfaces it in the shift report.

## Two plans per origin (PX-094, ACC-291)

`cases/strategy-policies.json` names the two plans: the stage-price line (`sensible`) and the catalogue median line (`median`). `strategy_policy_tests.gd` plays both for every origin and difficulty and reports service, shifts, closing cash, lowest cash and bridge funding. A plan that is at least as good on every measure and better on one is flagged, and the file must hold an investigation for exactly the flagged cells.

Finding: where the stage-price plan wins on every measure, the file says why, with the numbers of the last run. In the other cells each plan is better at something. No balance change was made; whether catalogue machines should give a measurable benefit at an empty-workshop start is an owner decision.
