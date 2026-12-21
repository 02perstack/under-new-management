# Writing a method module

This page is for the person who builds a Wave 1 method module (for example MA12 MTBF, MA1 criticality, SU1 reorder rules). It explains the four shared pieces and how to use them. Standard: [college-level standard](planning/college-level-standard.md) (draft). Review labels follow [REVIEW_POLICY.md](REVIEW_POLICY.md).

A module is **one JSON file** in `Training/modules/`. You write data, not code. If you need a new formula, add it to the statistics library with a worked-example test.

The format example is `Training/modules/framework-example.json`. It is marked **framework example**: it shows the format and teaches no method. Copy it to start. The other 20 files in `Training/modules/` (count on 2026-12-15) are authored draft modules: being in the folder does not mean a module is reachable in the game, reviewed by a subject expert or ready to teach.

## Copy MA1

`Training/modules/ma1-asset-criticality.json` with `tests/ma1_template_tests.gd` is the pattern. A new module needs:

1. Sources you have fetched and read, each with `type`, `url`, `jurisdiction`, `checked`; `disagreements` where they differ.
2. A published worked example the module computes (`expect.stat`), asserted in its test against the printed figures.
3. Facts in `sheet`, both languages (`data` shows raw English keys).
4. A written reason for every accepted answer.
5. A Create task: a register with `consequence` and `criteria`, and a test that two different plans pass and an unsafe one fails.

The instructor pack needs no work: it is built from the file.

## The four pieces

| Piece | Files | What it does |
|---|---|---|
| Statistics (STAT) | `game/sim/stats.gd` | Tested formulas. Your module can name one as the right answer. |
| Register builder (REG) | `game/sim/register_builder.gd`, `game/ui/register_table.gd` | A table the player fills in and ranks. Checked against data. |
| Rubric engine | `game/sim/rubric_engine.gd` | Turns recorded evidence into a level for each outcome. No luck. |
| Case builder | `game/sim/method_module.gd` | Loads and checks the module file, marks the player's work, writes the instructor pack. |

Text is either a plain English string or `{"en": "...", "es": "..."}`. Give both. `Module.spanish_gaps(module)` lists what is missing in Spanish.

## Statistics: what you can call

All are static functions in `stats.gd`. A bad input returns `NAN` (a number) or `{"error": ...}` (a record). Never save a NAN.

- Basics: `mean`, `stdev` (sample; pass `true` for population), `percentile` (linear interpolation, like Excel PERCENTILE.INC).
- Reliability: `reliability(runs)` where each run is `{"hours", "failed"}`. A unit still running has `failed: false` and counts as exposure. Gives MTBF, failure rate, and the "plain average" so you can show why it misleads. `mttr`, `availability` (MTBF / (MTBF + MTTR)), `oee` (same formula as the game's floor).
- Forecasting: `moving_average`, `exponential_smoothing`, `forecast_error` (bias, MAD, MAPE, tracking signal). Error is forecast minus actual, so positive bias means over-forecasting.
- Inventory: `eoq`, `z_for_service`, `lead_time_demand_sd`, `reorder_policy` (safety stock and reorder point with demand and lead-time variation).
- Money: `npv`, `irr`, `payback`. These call `investment_appraisal.gd`, so there is one definition. That file takes whole-dollar flows and has no tax or salvage; see its header.
- By name: `Stats.call_named("eoq", [1000, 10, 0.5])`. Module data uses this (see below).

Each has a worked-example test in `tests/stats_tests.gd`. Textbook editions are **not confirmed**; the tests say "source to be confirmed". A person must check a named edition before a module claims one.

## Module file: the parts

```
id, kind ("method_module"), method_id ("MA12"), tier ("A"|"B"|"C"), wave
title, prior_knowledge
review: {"state": "draft", "reviewer": "", "date": ""}
outcomes: [{id, bloom (apply|analyse|evaluate|create), text}]
sources:  [{cite, status ("confirmed"|"to be confirmed")}]
scope:    {covers, not_covered, simplifications}
scenarios: three or more (tier A 3, B 2, C 1), difficulty rising 1, 2, 3 ...
follow_up_case: one unfamiliar case, "follow_up": true
registers: {name: register spec}      (only if a scenario uses a register task)
rubric, misconceptions, instructor
```

Every scenario has `title`, `brief`, `imperfect` (what is wrong with the data), `data` (anything the screen shows) and a `task`.

**Review label.** A module says "Draft, not reviewed by a qualified person; sources not yet recorded" until it has three `confirmed` sources from a university or professional institute, each with `type`, `url`, `jurisdiction` and `checked` date; then it says "Research-based, not reviewed by a qualified person" (docs/REVIEW_POLICY.md, tier 2). Both hold unless `review.state` is `"reviewed"` with a real reviewer name and date. The checker refuses anything else. Do not set it yourself.

### Task types

- `calculation` and `chart`: `{"type": "calculation", "items": [...]}`. Each item has `id`, `label`, `expect`, `tolerance` (or `tolerance_pct`), `why`, and optional `errors`.
  - `expect` is `{"value": 900}` or `{"stat": "mtbf", "args": [[runs]]}` (the statistics library works out the answer, so data and formula cannot drift apart).
  - `errors` is a list of known slips: `{"near": 300, "tolerance": 1, "misconception": "average_failed_only", "why": "..."}`. A matching wrong answer shows that explanation and records the misconception.
- `register`: `{"type": "register", "register": "risk"}`, naming an entry in `registers`.
- A register task may add `consequence` and `criteria` to make it a Create task. Each criterion is `{id, kind, text, why}` with `kind` `within_hours`, `mandatory` (`rows`), `loss_within` (`pct`), `filled` (`column`, `min_length`), `total` (`column`, `min` and/or `max`, and for a choice column `amounts` `{row: {choice: n}}`) or `group_total` (`column`, `amounts` `{row: n}`, `max`, optional `before` pairs: line balance, workload per person); the last three need no `consequence`; it is recorded as the metric `crit.<id>`. The game checks that reasons exist, not that they are good.
- `decision`: `{"type": "decision", "options": [{id, label, level 0-2, why}]}`. Use it only as the last step after the player has done a calculation or built a register. Picking from a list alone does not meet the standard.

- `diagram`: `{"type": "diagram", "nodes": [{id, label}], "accept": [[[from, to], ...], ...], "why": text}`. `"meaning": "order"` accepts any links that give the same before-and-after order; the default `"links"` compares links exactly. `"acyclic": false` allows loops. Recorded as `ok.diagram`.

### Register spec

```
scales:  {"s5": {min, max, labels}}
columns: [{id, kind: score|number|choice|text|computed, label, scale | choices | op+of(+weights)}]
rows:    [{id, label}]
rank:    {by: "risk", order: "desc", why_inconsistent: text}
answer:  {cells: {"row.col": {accept: [4,5] or [{min,max}], why: text, errors: {"1": text}}},
          rank: {accept: [[row ids...], ...], top: N, match: "order"|"set", why: text}}
```

- Computed columns: `product`, `sum`, `weighted_sum`, `max`.
- `accept` lists every answer you will accept. Add alternatives where experts differ (for example severity 4 or 5).
- Cells not listed in `answer.cells` are not scored (free notes, judgement calls).
- The ranking has two separate checks. **Consistent**: the order follows the player's own scores (they applied the method). **Matches**: the order is one of your accepted orders. A wrong score ranked correctly from itself is consistent but not matching.
- Register limits: 40 rows, 12 columns. Rows are given by the module; the player does not add rows yet.

The table screen is `game/ui/register_table.gd`: `table.setup(spec)`, then listen for `changed` and `checked(result)`. Every control is a normal focusable control, targets are 44 pixels or more, rows move with Up and Down buttons, and results use words as well as colour.

### Rubric

For each outcome, list levels from 0. Each level above 0 has a `when` condition on evidence. The level is the highest whose condition holds.

```
{"id": "calc", "weight": 2, "levels": [
  {"level": 0, "name": ..., "descriptor": ...},
  {"level": 1, ..., "when": {"all": [{"metric": "s1:ok.mtbf", "eq": true}]}}]}
```

- Metrics are written `scenario:metric` and read from the **latest** attempt of that scenario.
- Metrics that marking produces: `ok.<item id>`, `items_pct`, `complete`, `misconception.<id>`; for registers `cells_pct`, `complete`, `rank_consistent`, `rank_ok`, `ok.<row>.<col>`; for decisions `decision_level`, `ok.choice`.
- Operators: `eq`, `neq`, `gt`, `gte`, `lt`, `lte`, `in`. `all` and `any` combine them. No evidence means false.
- `pass`: `{min_pct, min_each_level}`. A zero on one outcome fails the module even if the total is high.
- `follow_up`: `{scenario, required, outcomes: [{id, when}]}`. Its conditions use plain metric names from the follow-up case. When `required`, the module is "pending" until the follow-up is attempted and "not passed" if a tested outcome does not transfer.
- Misconceptions: `{id, title, explain, exposed_by: [scenario ids], detect: {any: [{metric: "misconception.<id>", eq: true}]}}`. Each must be exposed by at least one scenario.

### Instructor pack

`instructor`: `session_minutes` (the plan must add up; 90 to 180 for tier A), `plan` (minutes and activity), `discussion` (2 or more for tier A), `reading`, `course_topics`. `Module.export_markdown(module, "en" or "es")` writes the pack as markdown, with the answer key and rubric.

## How a module is run (code)

```
var m = Module.load_file(Module.DIR + "my-module.json").module   # or {"error": ...}
var result = Module.check_task(m, "s1", {"values": {"mtbf": 900}}, "en")
var book = Rubric.new_book()
Rubric.record(book, "s1", result.metrics, minute)
var score = Rubric.evaluate(m, book, "en")          # outcomes, pct, status
var slips = Rubric.misconceptions(m, book, "en")    # to show in the debrief
```

`Module.module_issue(m)` returns the first problem in the data, or "". `load_file` runs it for you. Every new module should be loaded by a test.

## What exists and what does not

- Done and tested: the four pieces above and the framework example.
- Module player (ACC-1860, ACC-1861): `game/ui/module_player.gd` opens any module from Case files > Method modules. It shows the scenario data, takes numbers, a register or a decision, marks it and shows the rubric result and misconceptions. Attempts are saved in the optional section `method_modules` (`game/sim/method_modules.gd`): only the metrics the rubric reads, 12 attempts per module at most, validated on load. Old saves load unchanged.
- Played modules (all draft, not reviewed): `ma12-mtbf-mttr` (tier B), `ma1-asset-criticality` and `ma3-fmeca` (tier A). A scenario may carry `sheet` (the facts to show, both languages) and a register task may carry `consequence` (`game/sim/module_consequence.gd`: expected loss from where planned-service hours or tasks go, on the module's own machines).
- Not done: the attempt book is not linked to the learner record. It keeps the metrics a rubric reads, not the learner's words; a plan is kept only if the learner saves it to a file.
- The register table is placed in the module player; it has not been tried with a screen reader or a physical controller (it uses ordinary focus, so it should work).
- A chart task is a list of numbers to enter, not a drawing surface.
- No scenario variation by random draw. If a module needs variants, use `game/sim/draws.gd` (keyed hash draws); nothing scored may call a random function, and a test checks this for the four files.
- `export_presets.cfg` includes `Training/*.json`. Check that a file in `Training/modules/` is really packed into an exported build before shipping the first module (not checked).
- Labels follow docs/REVIEW_POLICY.md: tier 2 modules ship labelled "research-based, not reviewed by a qualified person" once their three sources are recorded and "draft, not reviewed by a qualified person; sources not yet recorded" until then; a module stays unreviewed until a named outside reviewer signs off.
