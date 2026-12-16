# Role days (#451 and its child epics)

A role is **data over the one simulation**. `Training/roles/role-days.json` holds, per role: what it sees (`sees`, `labels`),
what is hidden and why (`hidden`), the decisions it may make (`may`), the day's setup and scripted decisions
(including other roles' answers, marked `by`), goals, a debrief template and trade-offs, the sourced research record and the
review status. `game/sim/role_day.gd` loads it, gates decisions by authority (a decision outside `may` is escalated and
recorded, never performed) and calls existing actions: `Delegation.act`, `SafetyIncidents.report/stop_work`,
`Teaching`, `Huddle`, `train`. The simulation's own authority rules still apply to anything performed. There is no
second simulation. `tests/role_day_tests.gd` checks the data of every role and runs the three pilot days.

Pilots: #452 production operator, #461 team leader, #488 plant manager. The data file now holds ten roles; the other seven are drafts that the test checks for completeness.

## Not claimed

* **No one who does the job has checked any role.** `review.status` is `not checked by a person who does the job`; the test
  rejects any other value, and code never changes it. Issue criterion 5 of each role stays open.
* Sources are cited by publisher, title and number with `read_in_this_build: false`. Their wording was not re-read and is
  not quoted. Re-read each one when the reviewer is found.
* Stop-work authority for operators is a game setting (the sim gives it to the acting floor lead and general manager),
  not a statement about any workplace.
* There is no screen yet. `RoleDay.view(model,id)` returns what the role sees; `RoleDay.run(id)` returns goals and debrief.

## Adding a role

Copy a pilot entry. Fill `research` (every claim names a listed source), `sees` (from `RoleDay.facts()`), `may`,
`setup`, `decisions`, `goals` (`fact` is a key of `counts` in `run`), Spanish for every player-facing string, and keep
`review.status` unchanged. `problems()` reports anything missing.

## The other 37 roles

Size: **S** = data only (about 1 day); **M** = data plus one new fact reader or decision kind in `role_day.gd` that calls an
existing action; **L** = needs simulation support first (a new thing to decide that the model does not yet have).

| Issue | Role | Existing system to reuse | Size |
|---|---|---|---|
| 453 | New starter | `Teaching`, supervised practice, `Huddle` | S |
| 454 | Apprentice tradesperson | supervised practice, skills matrix | M (qualification-in-progress fact) |
| 455 | Maintenance technician | `service`, machine services, maintenance | M |
| 456 | Quality inspector | quality gates, `quality_hold`, poka-yoke | M |
| 457 | Storeperson | receiving, site stock, `purchase` | M |
| 458 | Dispatch coordinator | shipping, load plan | M |
| 459 | Worker safety representative | `Safety.report`, investigate, verify | S |
| 462 | Shift supervisor | `Handover`, `Huddle`, floor role | S |
| 463 | Department manager | delegation (`floor`), budget variance | M |
| 464 | Production planner | scheduling, capacity plan | M |
| 465 | Continuous improvement lead | A3, kaizen event, DMAIC | M |
| 466 | Warehouse manager | warehouse, inventory policy | M |
| 467 | Maintenance manager | maintenance, machine services, risk register | M |
| 468 | Quality manager | quality gates, lot corrective action | M |
| 470 | Process engineer | standard work, constraint analysis, experiments | M |
| 471 | Product design engineer | revisioned parts, product catalogue | L |
| 472 | Project manager | project record, capital plan | M |
| 473 | Procurement officer | supplier performance, `purchase` | M |
| 474 | Supply chain manager | regional network, bullwhip | M |
| 475 | Systems manager | none: no IT model | L |
| 476 | Environmental officer | environment pack and roll-up | M |
| 477 | Estimator | quote model, standard cost | M |
| 479 | Sales representative | market, rivals | M |
| 480 | Customer service officer | returns, order status | M |
| 481 | Commercial manager | market round, pricing | M |
| 482 | Accounts officer | ledger, statements, cash timing | M |
| 483 | Finance controller | budget variance, board pack | M |
| 484 | People adviser | crew wellbeing, difficult conversation, culture | M |
| 485 | Internal auditor | `Delegation` audit trail, risk register | S |
| 486 | Small business owner | owner view, whole-business start | M |
| 489 | Operations director | board pack, hoshin | M |
| 490 | Chief financial officer | financing, investment appraisal | M |
| 491 | Chief people officer | culture, development choice | M |
| 492 | Chief commercial officer | strategy ledger, market | M |
| 493 | Chief technology officer | none for technology strategy | L |
| 494 | Chief executive | strategy ledger, hoshin | M |
| 495 | Board director | board pack, standings | M |

Mapping is by system names in `game/sim/`; each estimate needs checking against that system when the role is built.
Every role also needs its research recorded and a person who does the job to check it; neither can be done by code.
