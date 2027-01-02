# Writing a method module

**For lesson authors and subject experts.** A method module is a lesson in which the learner does the work, such as scoring machines or setting a reorder point, and the game marks it. This page explains the file format, the marking and the sources you may cite. If you want to use the lessons rather than write them, read the [training overview](TRAINING.md).

Modules aim at a draft [college-level standard](planning/college-level-standard.md) that none meets yet. Review labels follow the [review policy](REVIEW_POLICY.md). An older [comparison](planning/method-floor-grades.md) grades the cases and role days against the same standard.

A module is **one JSON file** in `Training/modules/`. You write data, not code. If you need a new formula, add it to the statistics library with a worked-example test.

The format example is `Training/modules/framework-example.json`. It is marked **framework example**: it shows the format and teaches no method. Copy it to start. Every other file in `Training/modules/` is a draft lesson. Players can open them under **Learn → Method modules**. No subject expert has reviewed any of them.

## Copy MA1

`Training/modules/ma1-asset-criticality.json` with `tests/ma1_template_tests.gd` is the pattern. A new module needs:

1. Sources you have fetched and read, each with `type`, `url`, `jurisdiction`, `checked`; `disagreements` where they differ.
2. A published worked example the module computes (`expect.stat`), asserted in its test against the printed figures.
3. Facts in `sheet`, both languages, with units. Put figures in `tables` `[{title, columns: [text], rows: [[text or number]]}]` and keep three or four sentences for the `sheet`. A test fails when a scenario has `data` and neither of them.
4. A written reason for every accepted answer.
5. A Create task: a register with `consequence` and `criteria`, and a test that two different plans pass and an unsafe one fails.

The instructor pack needs no work: it is built from the file.

## Plain language

A lesson is for people who do the job, not for people who know the books. The level ([#1686](https://github.com/02perstack/under-new-management/issues/1686)):

| | English | Spanish |
|---|---|---|
| Longest sentence | 20 words | 24 words |
| Average sentence | at most 12 words | at most 13 words |
| Published formula | Flesch-Kincaid grade 6 or lower | Szigriszt-Pazos 65 or higher ("quite easy") |

- Use the common word. Say "what is left", not "residual". One idea in each sentence.
- Explain a needed term where it appears. Give it in `words`: `[{"word": {"en", "es"}, "means": {"en", "es"}}]`. Each case shows the words that it uses as buttons under its facts, with what they mean. An abbreviation in a case must be one of them.
- Quote names of laws and sources as they are. Citations are not counted.

`python -m harness.reading` lists every lesson with its figures, and `python -m harness.reading <id>` names each sentence that is too long. Ten lessons are held to the level by `harness/tests/test_reading.py`: the five on safety that come first (SA1, SA24, SA3, SA7, LE2) and the five that most roles begin with (FI4, SU1, LE16, HP12, CM5). The other lessons are not. After you rewrite one, add it to `PLAIN` in `harness/reading.py`.

A formula counts words and syllables. It does not know which words people know. **No newcomer has read the ten lessons yet.** To try one, give two or three people who are new to the subject the lesson and the sheet "Words that stopped you" in [Training/Playtest-feedback.md](../Training/Playtest-feedback.md). Change every word that somebody marks, or add it to `words`.

## A version for another region

Directness helps in one place and hurts in another. For one conversation, Dana's in PE3, there is a [sheet for people who want to write how it goes where they live](../Training/Local-Version.md), with a rule for explaining the difference without a stereotype. No regional version exists yet, and we do not make one up: it has to come from people who live there ([#1692](https://github.com/02perstack/under-new-management/issues/1692)).

## Write it as a short script

A lesson file is long, and typing its JSON by hand invites slips. `harness/lesson_builder.py` has one helper for each part (`source`, `number`, `choice`, `register`, `cell`, `item`, `scenario`, `level`, `misconception`) and `module(...)`, which writes `Training/modules/<id>.json`, always as an unreviewed draft. Start your script with `from harness.lesson_builder import *` and run it from the repository folder; `harness/tests/test_lesson_builder.py` holds a complete small example. Give both languages to `T("...", "...")`. Write figures in the Spanish text the English way ($8,000.50): the builder turns them into 8.000,50 $. Commit the lesson file; the script does not have to be kept.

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
- Planning in periods: `project` (stock left after each period), `mrp` (net need, lots, safety stock, lead time and what is past due for one item), `critical_path` (finish, critical tasks, and early start, late start and float of each task, from `{id: {time, after}}`).
- Inventory: `eoq`, `z_for_service`, `lead_time_demand_sd`, `reorder_policy` (safety stock and reorder point with demand and lead-time variation).
- Run charts: `runs(values, centre)` gives `runs`, `longest` and `useful`; a reading on the centre line is skipped. `run_rule(values, centre, sigma, rule)` gives the number of the point that completes Western Electric rule 1 to 4 (1 beyond 3 sigma, 2 of 3 beyond 2, 4 of 5 beyond 1, 8 in a row on one side), or 0. In module data: `{"stat": "runs", "args": [[...], 50, "longest"]}` and `{"stat": "run_rule", "args": [[...], 50, 1, 4]}`.
- Money: `npv`, `irr`, `payback`, `life_cycle_cost(costs, rate, salvage)` (present cost over one service horizon; salvage is a credit at the end). These call `investment_appraisal.gd`, so there is one definition. Appraisal decisions take whole-dollar flows and have no tax; see its header.
- By name: `Stats.call_named("eoq", [1000, 10, 0.5])`. Module data uses this (see below).

Each has a worked-example test in `tests/stats_tests.gd`. Textbook editions are **not confirmed**; the tests say "source to be confirmed". A person must check a named edition before a module claims one.

## Approved sources

Owner decision A, 17 December 2026 ([issue #990](https://github.com/02perstack/under-new-management/issues/990)): the candidate list in that issue's comments is approved **as citations only**. It is not a review of any module, and it gives no right to copy text, tables, scales or exercises (OpenStax pages carry non-commercial, share-alike terms). Where a list source is not enough, add university or professional institute sources under [REVIEW_POLICY.md](REVIEW_POLICY.md). Read a page yourself before a module marks it `confirmed`.

"Edition" below is what the page itself stated on 21 December 2026. "Edition not checked" means the page was not opened or did not state one.

| Family | Source | Edition / year | Link |
|---|---|---|---|
| Finance (FI4, FI5) | OpenStax, Principles of Accounting, Volume 2: Managerial Accounting | 2019, sections 3.2, 11.2, 11.4 (3.2 not opened) | [11.4](https://openstax.org/books/principles-managerial-accounting/pages/11-4-use-discounted-cash-flow-models-to-make-capital-investment-decisions) |
| Forecasting (SU3, SU4) | Hyndman and Athanasopoulos, Forecasting: Principles and Practice | 3rd edition; year not checked | [otexts.com/fpp3](https://otexts.com/fpp3/) |
| Inventory (SU1) | Fundamentals of Operations Management (open text) | edition not checked, authors not checked | [pressbooks](https://ecampusontario.pressbooks.pub/fundamentalsopsmgmt/) |
| Inventory (SU2) | Journal article, a case-study convention, not a universal threshold | edition not checked | [doi:10.1080/16258312.2024.2399501](https://doi.org/10.1080/16258312.2024.2399501) |
| Maintenance (MA1, MA3, MA12) | NASA GSFC-HDBK-8004, Guideline for Failure Modes and Effects Analysis and Risk Assessment | Baseline, 20 August 2024 | [standards.nasa.gov](https://standards.nasa.gov/standard/GSFC/GSFC-HDBK-8004) |
| Maintenance, data | NIST/SEMATECH e-Handbook of Statistical Methods, section 8.4.5.1 and others | no edition stated | [8.4.5.1](https://www.itl.nist.gov/div898/handbook/apr/section4/apr451.htm), [contents](https://www.itl.nist.gov/div898/handbook/) |
| Maintenance | US Department of Energy, Operations and Maintenance Challenges and Solutions | page last updated 30 October 2025 | [energy.gov](https://www.energy.gov/cmei/femp/operations-and-maintenance-challenges-and-solutions) |
| Lean | Lean Enterprise Institute, Lean Lexicon | 6th edition, 2026 (catalogue page only, book not read) | [lean.org](https://www.lean.org/store/book/lean-lexicon-6th-edition/) |
| Lean (OEE worked example) | Vorne Industries, "OEE Calculation" (industry source, not a standard) | no date stated | [oee.com](https://www.oee.com/calculating-oee/) |
| Quality and data | ASQ, seven basic quality tools | edition not checked | [asq.org](https://asq.org/quality-resources/seven-basic-quality-tools) |
| Safety | NIOSH, Hierarchy of Controls (US) | published 15 May 2024, updated 28 October 2026 | [cdc.gov](https://www.cdc.gov/niosh/hierarchy-of-controls/about/) |
| Safety | OSHA 3071, Job Hazard Analysis (US) | 2002 | [osha.gov](https://www.osha.gov/publications/publication-products?publication_title=3071) |
| Safety | Safe Work Australia, managing risks guidance (Australia) | edition not checked | [safeworkaustralia.gov.au](https://www.safeworkaustralia.gov.au/safety-topic/managing-health-and-safety/identify-assess-and-control-hazards/managing-risks) |
| Safety (risk matrices) | Cox, article in Risk Analysis 28(2) | edition not checked | [doi:10.1111/j.1539-6924.2008.01030.x](https://doi.org/10.1111/j.1539-6924.2008.01030.x) |

Government and regulator sources may be cited with their own `type`, but only university and professional institute sources count to a module's three. A module records where its sources differ in `disagreements` (both languages); the instructor pack prints them.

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
floor_task: optional, both languages: what to try on the player's own floor and which button or panel starts it.
            Shown once every scenario has been tried. Name only a button that exists; module_player_tests.gd checks the shipped ones
            A task for the player's own workplace, with a sheet to print, is kept by lesson id in game/data/floor_walks.json (drafts)
registers: {name: register spec}      (only if a scenario uses a register task)
rubric, misconceptions, instructor
```

Every scenario has `title`, `brief`, `imperfect` (what is wrong with the data), `data` (anything the screen shows) and a `task`.

**Review label.** A module says "Draft, not reviewed by a qualified person; sources not yet recorded" until it has three `confirmed` sources from a university or professional institute, each with `type`, `url`, `jurisdiction` and `checked` date; then it says "Research-based, not reviewed by a qualified person" (docs/REVIEW_POLICY.md, tier 2). Both hold until `game/data/reviews.json` holds the approval of a named person for the lesson as it is now ([how](REVIEW_POLICY.md#how-a-review-is-done-and-recorded)). The checker refuses a module that sets `review.state` to `"reviewed"` without one. Do not set it yourself.

### Task types

- `calculation` and `chart`: `{"type": "calculation", "items": [...]}`. Each item has `id`, `label`, `expect`, `tolerance` (or `tolerance_pct`), `why`, and optional `errors`.
  - `expect` is `{"value": 900}` or `{"stat": "mtbf", "args": [[runs]]}` (the statistics library works out the answer, so data and formula cannot drift apart).
  - `errors` is a list of known slips: `{"near": 300, "tolerance": 1, "misconception": "average_failed_only", "why": "..."}`. A matching wrong answer shows that explanation and records the misconception.
- `register`: `{"type": "register", "register": "risk"}`, naming an entry in `registers`. `"path": column` draws that number column as a line of balances once it is filled.
- A register task may add `consequence` and `criteria` to make it a Create task. Each criterion is `{id, kind, text, why}` with `kind` `within_hours`, `mandatory` (`rows`), `loss_within` (`pct`), `filled` (`column`, `min_length`), `total` (`column`, `min` and/or `max`, for a choice column `amounts` `{row: {choice: n}}`, for a number column optionally `each` `{row: price}`, and `show: true` to print the player's own total) or `group_total` (`column`, `amounts` `{row: n}`, `max`, optional `before` pairs: line balance, workload per person) or `balance` (rows are periods in order: `column` arrives `lead` rows later on top of `opening` and `receipts`, while `demand` (one number a row) and `uses` `{column: n per unit}` go out; what is left stays between `min` (0) and `max` every period: stock, schedules) or `route` (rows given the same choice in `column` share one trip; `stops` `{row: [places]}`, `places` `{place: [metres along the front, metres into the aisle]}`, `max` metres in all; the trip goes into each aisle and back out the same end) or `load` (rows are periods: `uses` `{column: hours per unit}` plus optional `setup` `{column: hours once when it is above 0}` must fit `max`, one number or one a row; hours left over do not carry to the next row) or `sequence` (one machine runs the rows in the order of the numbers in `column`; `jobs` `{row: {work, due, ready}}`, `start`, and `of`: `mean_flow`, `worst_late` or `finish` with `row`, at most `max`) or `lots` (rows are periods; `items` `[{column, demand, opening, setup, hold}]`: every quantity above 0 costs one `setup`, every piece left at the end of a row costs `hold`, together at most `max`; `parts` names the two sums) or `refill` (plays the number columns `min` and `max` of each row on `task.faces` `{lead, items: {row: {pack, demand: [per round], opening}}}` by the rule of `inventory_policy.gd`: below the minimum, call as many whole packs as fit under the maximum, there after `lead` more rounds; `measure` `short` (units missing) or `calls` (refills), at most `max` in all; the result is drawn round by round; with a `cards` column, and optionally `size`, in place of `min` and `max` it plays kanban loops by the day: every emptied bin sends its card back, and an item's `late` `{day: days more}` holds back what is called on that day) or `issue_lots` (plays the player's own shipping plan, one number column per lot, on `task.stock` `{end, lots: {column: {units, from, until, shown}}, orders: {row: {day, units, life, back}}}`: a lot can leave up to and including its last good day `until`, an order refuses units with fewer than `life` days left, and what it gets returns `back` days later; `shown` is a wrong date on a new sticker; `measure` `short`, `over`, `late` or `expired`, at most `max` units; `slips` `{past, sticker, arrival or lent: misconception}` name how a failed plan went wrong; the result is drawn day by day) or `network` (plays one number column on `task.network` `{sets, column, tasks: {row: {time, after: [rows], who, price, cut}}}`: `sets: "cut"` buys hours at `price`, at most `cut` of them count; `sets: "start"` is the hour each task starts; `measure` `finish`, `cost`, `early` (hours begun before what must come first is done) or `clash` (hours one `who` is needed twice), at most `max`; `finish` with a `row` is when that one task is done, and `unit: "minutes"` on `task.network` writes minutes instead of hours; `slips` `{off, moved, early or clash: misconception}`; the plan is drawn on a clock) or `cash` (`opening`, `receipts` and `payments`, one number a week, plus what the choice in `column` adds or takes: `moves` `{row: {choice: [one number a week] or []}}`; every week must end at `min` or more; `first_gap` names the mistake of closing only the first gap; the balances are drawn) or `line` (plays the choices in `column` on `task.line` `{column, demand, days, periods: [names], stations: {id: {name, cycle, minutes, machines}}, changes: {row: {cost, buy, free, at: {station: {minutes: more, machines: more, cycle: new}}}}}`; the choice ids are the number of the period a change starts in, `0` for never; the slowest station sets the pace (`constraint_analysis.gd`); `measure` `output`, `total`, `cost` or `peak`, from `min` to `max`; `slips` `{idle, early or dear: misconception}`; each station is drawn for each period); the last thirteen need no `consequence`; it is recorded as the metric `crit.<id>`. A `route` plan is also drawn on its map; for a plan that puts each row in a place, add `task.floor` `{column, places: {choice: [metres along the front, metres into the aisle]}, times: {row: trips a day}}`. For a value stream map drawn from the player's own figures, add `task.stream` `{days: {column, amounts}, work: {column, amounts}, unit, day: units of work in a day, now: {cell: value} for a map of today}`; rows are the steps in order, and it needs no criteria. A task may also name `rivals` `[{label, cells}]`, the plans that plain rules would give: the feedback then shows the player's figures beside theirs. The game checks that reasons exist, not that they are good.
- `same_answer` (optional, on a register task): `{column: text}`, the reason why one and the same answer is right in every row of that column. Prefer a case in which it is not. `tests/lazy_plans_tests.gd` tries on every lesson an empty page, the same choice in every row and each plan in `rivals`: none may pass, and one that is all right needs this reason.
- A choice column with `once: choice id` lets one row only have that answer.
- `charts` (optional, on `calculation`, `chart` and `register` tasks): charts beside the answer that are drawn again with every figure the player enters. A list of `{kind, title, x, y, value}`; `x` and `y` name the axes, with the unit.
  - `kind` `bars` draws one bar a row in the player's own order (Pareto chart, histogram), `line` joins readings in time order (run chart, control chart) and `dots` draws pairs (scatter plot).
  - `value` is a number column of the register. For figures that are given it is `{row: n}`, or `[n, ...]` with optional `labels`. `{item, times: [n, ...]}` is a figure the player works out, times each amount; `{across: [columns], across_row}` is one row from left to right; `{stock, plus, minus}` is what is left after each row. An empty cell leaves a gap; it is never drawn as zero.
  - `line` (bars) is a column with the running share in %; `along` (dots) is the column for the x axis.
  - `lines` `[{name, at, side}]` lie across the chart. `at` is a number, or the id of an item the player works out: the line appears when they type it. A reading beyond a line with `side` `upper` or `lower` gets another shape; any other `side` (`zone`) is only drawn dashed.
  - `fish` draws a cause-and-effect (fishbone) diagram: `{"kind": "fish", "title", "effect", "value": choice column with 2 to 6 bones, "status": choice column with 2 or 3 states}`. Each row is a cause and hangs on the bone the player picks. A cause in the first state (seen) hangs on a full line, every other one on a broken line, and one without a state shows a question mark. Example: `qu9-pareto-fishbone-scatter.json`.
  - The name under a bar is the row label up to its first colon, so write "Press: dents, 12 a month". Keep that part to one or two short words: it must fit on a phone.
  - Examples: `da1-pareto-analysis.json` (bars with a running share), `da2-run-chart.json` (line, dots), `da3-control-limits-run-rules.json` (limits the player sets).
- `decision`: `{"type": "decision", "options": [{id, label, level 0-2, why}]}`. Use it only as the last step after the player has done a calculation or built a register. Picking from a list alone does not meet the standard.
- `talk`: a conversation that the learner holds line by line (`game/sim/conversation.gd`, page `game/ui/talk_page.gd`). `{"type": "talk", "who", "start": {trust, voice, clarity or growth}, "open", "turns", "after", "goals", "slips", "best"}`. Each turn has `ask` and `options`, and with `times: 3` it comes up to three times and offers each line once (a pool of questions); an option has `say`, `why`, `replies` (the first one whose `if` holds is the answer, the last one has no `if`) and may set flags (`sets`), move the figures (`change`) or name an `approach`, which then lands by the rule of `difficult_conversation.gd` that the crew on the floor uses. A condition is `{"has": [all], "any": [one], "not": [none], "at_least": {figure: n}}`. `goals` are what the talk is judged by, `slips` name a misconception, `after` tells what happened next. `department` picks the clothes in the portrait. Nothing is random and the player's own crew is not touched. The checker plays `best` and refuses the lesson when it misses a goal. `tests/talk_modules_tests.gd` plays every possible talk: a line outside the model talk may not win more often than the model line where both are on offer, and a player who always takes the first, the longest or the shortest line may meet 60% of the goals at most.

- `diagram`: `{"type": "diagram", "nodes": [{id, label}], "accept": [[[from, to], ...], ...], "why": text}`. `"meaning": "order"` accepts any links that give the same before-and-after order; the default `"links"` compares links exactly. `"acyclic": false` allows loops. Recorded as `ok.diagram`. `"times": {box: hours}` also draws the critical path that follows from the player's own links, right or wrong.

### Register spec

```
scales:  {"s5": {min, max, labels}}
columns: [{id, kind: score|number|choice|text|computed, label, scale | choices | op+of(+weights)}]
rows:    [{id, label}]
rank:    {by: "risk", order: "desc", why_inconsistent: text}
answer:  {cells: {"row.col": {accept: [4,5] or [{min,max}], why: text, errors: {"1": text}}}, # an error text may add "misconception": id
          rank: {accept: [[row ids...], ...], top: N, match: "order"|"set", why: text}}
```

- Computed columns: `product`, `sum`, `weighted_sum`, `max`.
- `"mixed": true` on a choice column shows its choices in an order that changes with every try. Use it for actions and statements; leave scales, places, dates and other lists with an order of their own as they are.
- `accept` lists every answer you will accept. Add alternatives where experts differ (for example severity 4 or 5).
- An `errors` entry may also name a misconception, as calculation errors do: `errors: {"none": {"en": "...", "es": "...", "misconception": "rare_means_ignore"}}`. That exact answer then records `misconception.rare_means_ignore`. Use this instead of `ok.<row>.<col>` = false, which any wrong or empty answer sets.
- Cells not listed in `answer.cells` are not scored (free notes, judgement calls).
- The ranking has two separate checks. **Consistent**: the order follows the player's own scores (they applied the method). **Matches**: the order is one of your accepted orders. A wrong score ranked correctly from itself is consistent but not matching.
- Register limits: 40 rows, 12 columns. Rows are given by the module; the player does not add rows yet.

The table screen is `game/ui/register_table.gd`: `table.setup(spec)`, then listen for `changed` and `checked(result)`. Every control is a normal focusable control, targets are 44 pixels or more, rows move with Up and Down buttons, and results use words as well as colour.

### Rubric

For each outcome, list levels from 0. Each level above 0 has a `when` condition on evidence. The level is the highest whose condition holds. The names are the same in every module: the lowest level is "Not yet", the highest "Secure" and each level between them "Partly".

```
{"id": "calc", "weight": 2, "levels": [
  {"level": 0, "name": ..., "descriptor": ...},
  {"level": 1, ..., "when": {"all": [{"metric": "s1:ok.mtbf", "eq": true}]}}]}
```

- Metrics are written `scenario:metric` and read from the **latest** attempt of that scenario.
- Metrics that marking produces: `ok.<item id>`, `items_pct`, `complete`, `misconception.<id>`; for registers `cells_pct`, `complete`, `rank_consistent`, `rank_ok`, `ok.<row>.<col>`, `pick.<row>.<col>` (the option or score the player entered, absent while blank); for decisions `decision_level`, `ok.choice`, `choice` (the option chosen). `ok.…` is false for a blank answer too, so a misconception's `detect` should read `pick.…`, `choice` or `misconception.<id>`, which only a real wrong answer sets.
- Operators: `eq`, `neq`, `gt`, `gte`, `lt`, `lte`, `in`. `all` and `any` combine them. No evidence means false.
- `pass`: `{min_pct, min_each_level}`. A zero on one outcome fails the module even if the total is high.
- Every case must also be **done**, whatever the rubric reads from it. Marking sets `done` when at least half of the case is right (a decision: at least half the top level), the right cells of each marked choice or score column could not all come from one answer given to every row, and every criterion except `filled` is met. Where one answer is right in the whole column, half of it must be right. `evaluate` lists the cases that are not done in `undone`, and the page names them. Tries saved before this rule have no `done` and keep their result.
- `follow_up`: `{scenario, required, outcomes: [{id, when}]}`. Its conditions use plain metric names from the follow-up case. When `required`, the module is "pending" until the follow-up is attempted and "not passed" if a tested outcome does not transfer.
- Misconceptions: `{id, title, explain, exposed_by: [scenario ids], detect: {any: [{metric: "misconception.<id>", eq: true}]}}`. Each must be exposed by at least one scenario. It is named only in the cases `exposed_by` lists. `tests/misconception_exposure_tests.gd` reads every module and checks each one: some wrong answer in each listed case must bring it up, and a blank page or an accepted answer must not.

### Instructor pack

`instructor`: `session_minutes` (the plan must add up; 90 to 180 for tier A), `plan` (minutes and activity), `discussion` (2 or more for tier A), `reading`, `course_topics`. `Module.export_markdown(module, "en" or "es")` writes the pack as markdown, with the answer key and rubric. The lesson offers it only with **Trainer controls** on or in a workshop session.

A lesson on law also has `law_checked`, `check_again` (dates) and `owner` in its `review`; the page shows them, and says when nobody is named.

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
- Module player: `game/ui/module_player.gd` opens any module from **Learn → Method modules**. It shows the scenario data, takes numbers, a register or a decision, marks it and shows the rubric result and misconceptions. Attempts are saved in the optional section `method_modules` (`game/sim/method_modules.gd`): only the metrics the rubric reads, 14 attempts per module at most (the first and latest of each scenario are always kept), validated on load. From the second try the page sets the first saved try against the latest, and it names the weakest tried outcome with a button that opens the scenario holding it back. Old saves load unchanged.
- Lesson list: `game/ui/lesson_list.gd` puts each lesson in a topic by its method number (`TOPICS`), names a first lesson for each job (`FIRST`) and the lessons for a cause in the shift report (`FOR_CAUSE`). A new family of method numbers needs a topic there.
- A scenario carries `sheet` or `tables` (the facts to show, both languages) whenever it has `data`, and a register task may carry `consequence` (`game/sim/module_consequence.gd`: the expected loss that follows from where planned service goes, on the module's own machines).
- The learner record gets one line when a module is passed, or when every case has been tried without a pass. The attempt book itself stays in the save. It keeps the metrics a rubric reads, not the learner's words; a plan is kept only if the learner saves it to a file.
- The register table is placed in the module player; it has not been tried with a screen reader or a physical controller (it uses ordinary focus, so it should work).
- A chart is drawn from the figures the player enters (`charts`, see "Task types"). Nobody drags a point or a line in it, and the chart itself is not marked: the table or the numbers are.
- No scenario variation by random draw. If a module needs variants, use `game/sim/draws.gd` (keyed hash draws); nothing scored may call a random function. A test checks this for the four shared files.
- `export_presets.cfg` includes `Training/*.json`. Nobody has recorded a check that the modules open in an exported build.
- A module stays unreviewed until a named outside reviewer signs off. See "Review label" above.
