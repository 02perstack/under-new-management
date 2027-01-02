# Role days (#451 and its child epics)

A role is **data over the one simulation**. `Training/roles/role-days.json` holds, per role: what it sees (`sees`, `labels`),
what is hidden and why (`hidden`), the decisions it may make (`may`), the day's setup and scripted decisions
(including other roles' answers, marked `by`), goals, a debrief template and trade-offs, the sourced research record and the
review status. `game/sim/role_day.gd` loads it, gates decisions by authority (a decision outside `may` is escalated and
recorded, never performed) and calls existing actions: `Delegation.act`, `SafetyIncidents.report/stop_work`,
`Teaching`, `Huddle`, `train`. The simulation's own authority rules still apply to anything performed. There is no
second simulation. `tests/role_day_tests.gd` checks the data of every role and runs the pilot and draft days; `tests/role_day_<suite>_tests.gd` (floor, planning, customers, office, management, chiefs, directors) play every role that has a playable day, each its own share (`SUITES` and `APART` in `tests/role_day_case.gd`); `tests/role_cases_tests.gd` runs the seven later roles.

Original ten roles: pilots #452 production operator, #461 team leader, #488 plant manager; then (#1120) #466 warehouse manager, #467 maintenance manager, #468 quality manager, #483 finance controller, #489 operations director, #490 chief financial officer, #495 board director.

As of 20 December 2026, the production-operator day has interactive moments and is playable from **Learn → Role days**; the other 39 role records were not yet interactive player days. Since 23 December 2026 all 40 roles have such a day, as the same kind of draft: every role that lists `moments` in the data is on the screen. The shared screen and English/Spanish production-operator choices passed `tests/role_day_screen_tests.gd` in the #1383 full verification; this is technical evidence, not practitioner review.

## Not claimed

* **No one who does the job has checked any role.** `review.status` is `not checked by a person who does the job`; the test
  rejects any other value, and code never changes it. Issue criterion 5 of each role stays open. A review is recorded in
  `game/data/reviews.json` alone ([how](REVIEW_POLICY.md#how-a-review-is-done-and-recorded)); the day then names the reviewer.
* Six of the original ten roles (production operator, team leader, plant manager, maintenance manager, quality manager and
  finance controller) had their sources read on 23 December 2026. ISO standards that could not be opened were replaced by
  public pages, and wording the sources did not support was corrected. The other four followed; no role
  cites a source with `read_in_this_build: false` any more. The thirty draft roles also cite public guidance read on 16 December 2026
  (`read_in_this_build: true`); none of this is practitioner approval. Re-read each source with the reviewer.
* Stop-work authority for operators is a game setting (the sim gives it to the acting floor lead and general manager),
  not a statement about any workplace.
* A role that lists `moments` can be played on screen (Learn > Role days). All 42 do. Each also keeps its scripted day, `RoleDay.run(id)`.

## Safety adviser and safety consultant (#442)

Two days added on 25 December 2026. The adviser commands nobody: follow a signature to the machine, say no more than a measurement shows, have the one critical switch tried, win Mara's support for a control that costs money, and keep an awkward finding in the report. The consultant comes from outside for one day: ask what a number without accidents leaves out, let the crew choose who speaks for it, teach at the machine, send a medical question to a doctor, and write what the client does not want to read. Sources are public OSHA and HSE pages, read on 25 December 2026 and paraphrased. The measured dust and the bonus are made up. No safety professional has checked either day.

**A day that is cut off (#1689).** The choices of a day are kept after every decision, so a power cut costs one at most. **Learn → Go on where you stopped**, or the first page of the day, goes on with the next decision. A day whose text has changed since begins again. **New learner on this computer** puts these places aside with the learner who left them, so the next learner is not sent into somebody else's day.

## Days without a question (epic #1493)

`Training/cases/open-cases.json` holds days that `RoleDay.play` runs like a role day, but on which nobody tells the learner what the problem or the goal is. They open from "Days without a question" at the top of the role days. An AI tool wrote them; nobody who does this work has checked them. A choice can change what follows: an option with `moments` puts those decisions before the ones that are the same for everybody, and an option with `play_goals` sets the goals that the day is judged by. A trainer's file can do neither.

**What is wrong here? (#1556, #1562, #1568)** The first page tells signs and names no problem. The learner may ask the crew (`ask`: who knows what, questions by topic, a limit of five), writes the problem in their own words, and takes the closest of four names; each name opens decisions of its own. Asking changes neither the floor nor the choices. Afterwards the page lists the questions that would have led somewhere and were never asked, or were asked of somebody who could not know. A question of the learner's own goes into the private journal. One line of a routine sheet late in the day is untrue (`quiet`), and nothing on the page says so. The debrief names the decision, the time and the line, and the learner record keeps `noticed` as true or false.

**Three wishes (#1570)** Three people want things that cannot all be had. The learner proposes a goal, hears the three replies, and either names a limit that the others can count on, or does not. With an agreement the day is judged by what was agreed; without one it is judged by all three wishes, which no course of the day fulfils.

`tests/open_case_tests.gd` plays the ways through both days.

## A case from your own work (#1681)

A team leader can turn a day from their own work into a case. **A case from your own work**, under **Days without a question** in the role days, asks ten questions: what it is called, who, when and where, the work, what went wrong, what the leader did and what came of it, what else was possible and what would have come of that, and what the leader would do today and why. Each answer is one line of up to 280 characters, the name 80.

`game/sim/work_case.gd` puts the answers into one fixed dilemma with one decision, plays it once from end to end in both languages and keeps nothing. The player writes an own answer first, then chooses, and then reads both answers and what the writer says worked. There is no goal and no score, because only people who were there can say which answer was right; the page says so. Every page of the case says that a player wrote it and nobody has reviewed it, whatever the file claims.

Before saving, the game lists e-mail and web addresses, long numbers, every word with a capital letter in the answer about who takes part, and such words inside a sentence elsewhere. The leader changes each one or ticks that it is invented. **The check misses names** at the start of a sentence and in small letters, and it cannot tell whether a case can still be recognised. The page says that too.

The file holds the ten answers: `{"format": "under-new-management-work-case", "version": 1, "review": "...", "answers": {...}}`. Whoever gets it opens it on the same page with **Play a case from a file**. Nothing is sent, and the case enters neither the learner record nor a save. The words stay in the language they were written in.

## A career (#540)

`Training/roles/career.json` links days in one company: operator, then team leader or quality inspector, then shift supervisor or production planner, then plant manager. `needs` is how many goals of a day open the next job; `help` asks what the player does for their successor; each line of `carry` lays a `setup` over a later day when a figure of an earlier one is in range. `tests/career_tests.gd` plays every later day after both outcomes: the same choices end differently, and one set wins after either.

**Moments you liked (#1751).** After three played days the career page asks which moments were enjoyed, never how well they went. `Training/roles/liked-work.json` gives each role two kinds of work and one line on what is hard in its day; both are the game's own words, a draft that nobody who does the job has checked. A suggestion is a role not yet played that shares a kind of work with a ticked moment. A new role needs its entry here (`tests/liked_work_tests.gd`).

**A page for an employer (#1754).** The career page also leads to one page on one decision: a shift decision from the journal, a moment of a played day or the player's own text. Every box can be changed or emptied, and the page says it is practice and not proof of skill.

## Playable days (#452, shared screen)

Add to a role: `play` (`setup` for a running floor, the `station` whose hazard the day follows, `length` in minutes), `moments` (`at`, bilingual `prompt`, two or more `options`, each with bilingual `text` and `after` and the decisions it makes in `do`), `play_goals` (`fact` is a key of `counts` in `play`) and `play_debrief`. `RoleDay.play(id, picks)` replays the day on a fresh model, so the screen (`game/ui/role_day_ui.gd`) keeps no state and the player's own floor is never touched. A day without a machine hazard leaves `station` out. A role lists the numbers it uses in `play.measures`; a new one is added to `RoleDay.measures()`. In `do`, `in` makes a part happen later and `wait` keeps trying what the floor refuses; `play.events` are things others do whatever the player picks; an option with `when` can be refused, and then tells its `else` text. Give the role `play_best`, a set of picks that meets every goal (left out, it means the first options); the suite of its area plays that day and every day one pick away from it, and fails if a goal cannot be met or an option meets them all by itself.

## Your company's own text on a decision (#1678)

The game simplifies procedures. A company can put its own rule beside a decision, so that nobody takes the game's rule for it. The learner sees the text after the answer and again with the result, in a box that says the company wrote it and the game has not checked it.

1. In the library, choose **Save pack to a file** for a pack that you made, and open the file in a text editor. A pack needs at least one scenario.
2. Add `notes` beside `scenarios`:

```json
"notes": [{"day": "team_leader", "decision": 1, "mark": "", "text": "Here the shift lead calls maintenance first."}]
```

3. Choose **Import scenario pack**. The game refuses the empty mark and names the right one. Write it into the file and import again.

`day` is an id in `Training/roles/role-days.json` or `Training/cases/dilemmas.json`. Decisions count from 1. With `"option": 2` the text appears only after the second answer, in the order of the file. A text is one line of up to 600 characters, without web addresses. It is shown as typed and never translated. A pack holds up to 64 notes.

The mark stands for the words of the decision. When a new version of the game changes them, the note is no longer shown and the game does not announce it, so import the file again after an update: the refusal says which note to read again. Until then a campaign with such a note cannot be edited in the game either.

Role days, dilemmas and days of a career show notes. Assessed days do not, because they come from a trainer's own file, and neither do the days without a question. Notes change no goal or result and are not recorded. They travel with the pack, so take them out before you share it outside the company.

## Against the clock (#1662)

The first page of a day offers **Play against a running clock (optional)**; **Start the day** stays beside Back and has no clock. Each page then gives a fair time: its words at 50, 100 or 200 words a minute, plus 20, 10 or 5 seconds for each answer, and never less than 30 seconds. These speeds are choices of this game and not measured norms. After the fair time a minute of the day passes every 10, 5 or 2.5 seconds, up to the minute before the next decision. `RoleDay.play(..., late)` holds the minutes that each decision waited, and the same simulation runs on meanwhile, so the price of waiting is what really happens. The clock can be stopped at any moment, stands still at first when a screen reader is on, and never runs while the player writes. The best result and the learner record count the choices without the waiting. There is no clock in an assessed day, a day with a warning, a day where a decision books work for a fixed minute, a dilemma, a career or a numbered version.

## A win at somebody's expense (#1633)

`RoleDay.play` returns `harm`: who was hurt, worked beside an open danger or went on working at 80 or more out of 100 tiredness (`game/sim/harm_check.gd`), kept by the floor itself minute by minute. The result page names them above the score, and such a day is no win, whatever its goals say. The goals, their counts and `harness/role-day-sets.json` do not change. A danger that nobody has reported counts where the day names it (`hazard_at`, or a goal `unexposed`). Harm that only the text of a day tells stands in `play_harm` (`if`, `who`, bilingual `text`; the text must hold the name); a trainer's file has none. `tests/harm_days_tests.gd` and `tests/harm_versions_tests.gd` play every measured winning set of every day and version: none harms anybody, so each day can be won cleanly, and a new day that cannot fails there. What counts as harm is a draft; nobody who knows this work has checked it.

## Adding a role

Copy a pilot entry. Fill `research` (every claim names a listed source), `sees` (from `RoleDay.facts()`), `may`,
`setup`, `decisions`, `goals` (`fact` is a key of `counts` in `run`), Spanish for every player-facing string, and keep
`review.status` unchanged. `problems()` reports anything missing.

`python -m harness role-day <role>` plays every set of choices of a playable day (all days when no role is named; one to six minutes of computing each, shared by runs of about a minute) and prints how often each goal is met and how many winning sets hold each option. A FAULT is wrong in any day: no winning set, a `play_best` that misses a goal, a goal that every set or no set meets, an option that wins by itself, a share of winning sets outside 1 to 25%, a refusal told in engine words, an unfilled figure, or an option that wins as often as the option of `play_best` beside it without a reason. A LOOK line is for you to judge: an option that never wins, or one in most winning sets. Read it beside the debrief: does the day reward what the debrief criticises? On a shared PC, `GODOT_BIN` may name a wrapper that waits for a free slot. The screen puts the end of `play_question` on the card of the job, so let its last sentence say what the day is about.

**When another option wins as often as the best one.** Decide which of three cases it is. The option is worse by the day's own text or by good practice: then the day teaches something wrong, so give the option a consequence on the floor, or add a goal that sees what it costs. It is really the better one: change `play_best`, and the debrief if it says otherwise. Both are sound for a professional: say why in one English sentence in `play_equal`, for example `"play_equal": {"3.0": "..."}` for moment 3, option 0. Players do not see that sentence. A reason that is no longer needed is a FAULT too. Never change a number only to make the FAULT go away.

**What asking costs (#1595).** An option that asks somebody above carries `asks`: `own` says whether the answer was the player's own to give, `minutes` is the length of the talk. The page after the day shows the minutes the work waited, or those of the talk. An option that reports or repairs a danger may not carry it; `problems()` refuses that.

**Steps that add nothing (#1585).** Two places hold one that the player can remove. In the systems manager's day the paper cards are filled in beside the new screens, two minutes a batch. In the dilemma "A step nobody can explain" the copied book and the unread signature can go and nothing comes back; the third step, measuring the metal, looks the same and had a purpose. Other days have slow steps, but each of them does something, so no option was added there.

**Cases without a score (epic #1496).** "A hospital under water" rewards paying for speed and shows the price of each saved hour beside the same spending on an ordinary day. In "Past the limit" the written limit does not fit the danger: `Delegation.act` takes a reason (`beyond`), and `Delegation.tell` records who heard of it and when. All three are drafts that nobody has reviewed. `play.compare` names the measure, the picks to compare with and, where there is one, the ordinary day.

**Does boldness pay? (#1827)** `harness/option-kinds.json` marks every option of every day: **bold** commits money, a promise or an action before the result is certain; **cautious** waits, checks, asks first or keeps something back; **ordinary** is neither; a **shortcut** cuts a corner on safety, the truth or somebody's rights and never counts as bold. `python -m harness role-day --kinds` compares the marks with the winning sets on record. 1.0 is what an even choice would give.

| Kind, 28 December 2026 | Options | In the best course | In winning sets, against chance | The same before #1830 |
|---|---|---|---|---|
| Bold | 139 | 35 | 0.79 | 0.78 |
| Cautious | 167 | 69 | 1.16 | 1.16 |
| Ordinary | 235 | 101 | 1.32 | 1.33 |
| Shortcut | 75 | 0 | 0.04 | 0.04 |

So bold options win less often than chance, and the best course of 18 of the 42 days holds nothing bold. Three new routes in 42 days hardly move that figure. The marks are the judgement of an AI tool, made before it looked at the results; only the option added for #1830 was marked afterwards. Somebody else would mark some options differently, so read the table as a direction, not as a measurement to two decimals. A new or changed day needs its marks in that file.

**A bold plan that was prepared (#1830).** Three days hold a daring route that wins after the right check and fails without it. Nobody is put in danger on any of them, and the explanation names the check.

| Day | The daring route | The check | Without it |
|---|---|---|---|
| Estimator | Promise the batch for minute 92 and ask $1,628 | Jules tries the lid the day before | The batch is late, also when the lid is tried on the day itself |
| Project manager | Fit the new machine the same morning | Ten minutes on the floor with Mara, who names the minute | The first day's orders are late |
| Chief financial officer | Buy the bench at once and promise all eight orders | More upkeep before a machine fails, and the lender's yes | A machine breaks down and six orders leave on time, or the account falls below the reserve |

**Versions of a day (#1547).** `play.vary` lists the facts of a day that may change: `{"id": "wear_assembly", "at": ["setup", "wear", "1"], "from": 105, "to": 150, "step": 5}`. `at` is a place under `setup` or an event of `play`; at a list of numbers, such as `dues`, all of them move together and the written value is 0. `RoleDay.play(id, picks, spanish, carried, version)` draws the values from the version number alone, never from the clock, so the same number is always the same day; 0 is the day as written, and a day without the block has no versions. Texts show a fact as `{wear_assembly}`. `problems()` refuses limits that would make the story false: the written value must be possible, no text may name its number, an event stays between the same two decisions, and a machine whose service is due stays so. The run above also plays every set on each of the 12 versions, and a version that nobody can win, or that more than 25% of the sets win, is a FAULT. `harness/tests/test_role_days.py` also asks for two winning sets on every version (#1555): limits that promised orders too early took the second good answer of the quality manager away, and so did limits that moved one order far back. For the quality manager it also asks that both sound ways to measure win on every version, and that leaving the measuring to the supplier never does: that wait ends too late for the promised orders.

**Reasoning apart from luck (#1566).** `play_reasons` lists checks of sound reasoning, each a `moment` and the `options` that show it. A check sees the choices alone and never what came of them, and it may ask only for what the player could know at that decision. The result page shows reasoning and result as two lines that are never added up, and the learner record keeps both. `play_examples` holds finished days to read, such as a lucky win and its opposite; `tests/role_day_versions_tests.gd` fails when one no longer ends as its text says.

**A report that fails (#1593).** On a day whose page shows a figure from `Training/roles/report-sources.json`, one of those figures is late, empty or wrong from some decision on, never from the first. The page does not say so. Which one, how and from when is drawn from the day and its version alone, so the same day fails the same way for everybody. The file lists the figures that may fail and the second source of each. A figure about danger, people or permissions must never be added there. At each decision the player may check one figure at its source; every figure that could fail has the button. The explanation lists each decision at which the page and the truth differed. The figures on the page change no rule of the day, so this needs no new measurement. Days that show none of these figures, dilemmas and assessed days have no failing report.

**A loop in the review (#1612).** A dilemma may list `play.loops`: a `title`, four `steps`, an `if` with facts as elsewhere, and `cut`, the sentence that is shown when the loop did not close. The result page draws each closed loop as a ring of four boxes. The dilemmas *Two sound readings* (#1596), *The comfortable number* (#1608) and *A quick fix* (#1612) are drafts that nobody has reviewed; the second needs an accountant or auditor.

**The crew proposes (#1618).** On the days of the team leader, the shift supervisor and the warehouse manager every decision begins with somebody who says "I intend to", and every answer is a question. An option with `"checks": true` asks what somebody knows, has done or still needs, and not for a yes. The fact `checked` counts those asked so far, also one that led nowhere because its `when` refused it. Lines under `also` with that fact let later proposals name what was looked at first. They are wording only: nothing in a day may depend on `checked`, so `harness/role-day-sets.json` needs no new measurement for them. `RoleDay.problems` refuses a goal or a condition on it, which `tests/intend_tests.gd` checks, and the fingerprint in `harness/role_days.py` leaves it out only under `also`. An AI tool wrote the questions and nobody who does these jobs has reviewed them.

**The first page keeps the secret.** Title, question, answers and the folded part must not say what the learner has to find out. Each dilemma has its words in `SECRETS` of `tests/dilemma_tests.gd`, in both languages.

**People who push back (epic #1499).** These dilemmas last from a few days to half a year, and each week or month of the longer ones is played as one of its days. They describe what people do and never name a kind of personality. An AI tool wrote them and nobody has reviewed them. `tests/people_case_tests.gd`, `tests/people_limit_tests.gd`, `tests/people_truth_tests.gd` and `tests/people_friend_tests.gd` play the roads through them. They walk every road, check the sentences that say what the learner did or paid against the figures, and fail when always the same place, the longest or the shortest answer leads to the best end. A new case needs its best end in `good` in `tests/people_case_tests.gd`. The cases of epic #1503 follow the same rules in `tests/people_right_tests.gd` and `tests/hard_scene_tests.gd`.

- *Ren was there last time* (#1602): an objection that is partly right. The decision `sides` moves each person one or two steps towards a change or away from it, from -2 to 2, and is kept as a note of the day; the facts `new_way` and `old_way` name who stands where. `batch_minutes` with `station` and `each` makes the work longer for every person at the machine who does not use the new way, so the last month measures what has lasted.
- *The best pair of hands* (#1603): the fastest worker drives others away. `away` with `free` lets somebody finish the batch in hand before they leave for good. An employment lawyer and a people adviser must read this case before anybody teaches with it.
- *Before you know how it ends* (#1606): each answer to a helper is asked for before the result is known, and changes what the helper does the next day.
- *Two who are both right* (#1610): three decisions in one meeting, then a visit a week later. The measure `agreement_held` is a rule of the game: two of three things must be there, and the end names them.
- *The owner has an idea* (#1613): three ideas of a charming owner, two bad and one good. `owner_clamp` is the chance that objections cost, right or wrong; `warned_right` and `warned_wrong` count them for the last decision and the end.
- *A date for a friend* (#1617): `jules_now` says what became of him, and stays open when the first date came too late to decide on. The advice to ask a people adviser comes before the first decision. An employment lawyer and a people adviser must read this case before anybody teaches with it.
- *All clear?* (#1622): two of three people have a gap and say nothing. `admitted` is how openly the second one names his own after hearing the answer to the first, and `speaks_up` what the others say at the next new thing.
- *A copy, please* (#1626, epic #1503): told by a worker whose manager refuses a copy of the injury log. Only what has a date, a representative or the authority behind it holds: `right_copy` says when the copy comes, `right_clamp` whether the machine gets a guard, and `saturdays` how many paid Saturdays are missing. The rule is that of the United States; the end names it, where it holds and where it was read, and `sources` in the case keeps the addresses. Worker representatives must check this case before anybody teaches with it.
- *The table at the gate* (#1634, epic #1503): an organised, calm refusal of a bag check for one group only. `bag_refusers` counts who still refuses, by how the others were asked and what the refusal looked like; only three or more move the rule, and only after months (`bag_rule`). Whoever asks nobody stays one of two, and slow work costs the full rule whichever answer follows it. Every road costs the refuser money (`bag_paid`), and one road costs Sam the job. It names no law. Nobody has reviewed it.
- *The list on the door* (#1642, epic #1503): two groups remember the end of a night shift, and each is right about part of it. Four chapters over half a year. `mend_sign` is how many sentences both sign, none unless somebody asks them to; `mend_years`, `mend_cut` and `mend_future` what has been mended. Every end lists what is still open, and two points stay open on every road. Nobody has reviewed it.
- *After the evening shift* (#1628, epic #1503): a colleague tells the player about harassment. `care_path` is who hears of it first, `care_move` what the player says when the firm wants to move the person who reported it, and `care_weeks` how long she waits until the firm acts. No graphic words. An adviser who knows the subject must read this case before anybody uses it; none was found before it was written.

**A painful scene (#1628, #1641).** A dilemma, a role day or a hazard lesson with a `warning` in both languages opens with that warning alone, before every play and through every door; `warning` says only what the scene is about, and `REST` in `game/ui/hard_scene.gd` adds the rest. Each of its pages, the result too, has **Leave this scene now**, which asks nothing, and **Where to find real help**; the menu never offers to go on with it. `game/ui/hard_scene.gd` shows all of it. The help page and **Challenge this answer** have the same way out. The services by region are in `game/data/support_services.json`; a region without a fitting line says so under `missing`. Add one only after opening its page, and change the day under `read` only after opening all of them again. The list is a draft without review.

**Which scenes need a warning (#1641).** A scene that begins with harm or abuse, or in which a person of the story may be hurt (`play_harm`):
- Dilemmas: *Past the limit* (smoke in a care home), *The best pair of hands* (somebody puts others down), *A copy, please* (hurt hands, a manager who uses his power), *After the evening shift* (harassment), *The table at the gate* (one group is searched as suspects, and somebody may lose the job).
- Role day: *Warehouse manager* (somebody may be hurt).
- Hazard lessons: *The complaint about a top performer* (people are shouted at), *Someone is hurt on a busy shift* (an injured person in pain).

In almost every other hazard lesson one sentence after a poor answer says that somebody was hurt. A warning before all thirty would soon be read by nobody, so the list of the lessons says it once. Method modules tell of accidents in figures and short reports and have no warning. An AI tool made this list; an adviser must check the list and the words. `tests/painful_scene_tests.gd` fails when the list and the data differ. Leaving is kept nowhere: the learner record and the best result stay as they were, and only the decisions made so far remain on the device.

**Results that arrive later (#1558).** A goal with `later`, the reason in both languages, is not told at the end of the day: "Not known yet". The player may write what they expect. The result comes when the role days are opened on another day, once by itself and afterwards from the start page of the day. `problems()` refuses to withhold a danger, or a result that a decision of the same day depends on. In a career every result is told at once, because the next job needs it.

**Assessed days (#1551).** The days in this repository are practice: anybody can read their answers. An assessed day is a JSON file that a trainer writes, keeps and gives out; it never belongs in this public repository, not in an issue or a pull request either. The owner decided this on 28 December 2026. A learner opens it with "Open an assessed day from a trainer's file…" on the page of any area. The file is `{"format": "under-new-management-role-day", "version": 1, "id": "my-day", "goals_shown": false, "day": {...}}`, where `day` has the shape of a day in `role-days.json`, without web addresses, `play.vary` and `play_examples`. `game/sim/role_day_pack.gd` accepts only decisions and setups with the values a built-in day already gives them, runs `problems()`, and plays `play_best` to its end in both languages. The game does not copy the file and forgets it when it closes. The start, the day, the result and the learner record say "assessed day" or "practice day". The file is not locked: a learner who has it can read it, so give it out when the assessment starts.

**An answer in the learner's own words (#1549).** `play_own` lists decisions that open with an empty line in the place of the answers: `{"moment": 3, "ask": {...}, "answers": [{"who": {...}, "text": {...}}]}`. The learner writes, or goes on without writing; then three or more example answers stand beside the words, and the learner takes the option that comes closest, because the simulation needs a decision. Nobody marks the words. They go into the private practice journal and leave it only when the learner copies them. The supply chain manager has such a line on the morning after the flood. Its example answers were written by an AI tool and the page says so; real answers from people who do the job are still wanted. An assessed file cannot have one. It changes nothing that is measured.

**Two answers joined into one (#1552).** In a decision that allows it, the learner can press "Join two of these answers…", choose two and see what both cost together, in money and in minutes, before doing both. Each plain option then has a `price` (`dollars`, `minutes`); a joined answer is one more option with `join: [first, second]` and a text and a `do` of its own, listed after the plain ones; a pair that cannot work stands in `apart` of the decision with its reason. The rules refuse a pair that is neither, an answer without a price, and a joined answer that leaves out a part of either. The page has an optional line for why the two belong together; it goes into the private journal. The first decision of the plant manager works like this. A joined answer is measured like any other option.

**After the last choice.** The page first shows what happened, and asks what made the difference; the explanation follows, beside the player's own words. A day with versions also asks first how sure the player is, and can play the same choices on every version to show the range. Both questions can be skipped, and the answers stay in the private practice journal.

**The record.** Each run writes what it measured to `harness/role-day-sets.json`: how often each goal is met, the winning sets, and a fingerprint of the rules of the day (`play`, `moments` and `play_goals` without their texts). Commit it with the day. The full check does not play every set again: `harness/tests/test_role_days.py` fails when the rules of a day changed after it was measured, when a day is missing, or when the record shows a FAULT in who wins, and `tests/role_day_case.gd` compares the days it plays with the record. Changing only a text, `play_best` or `play_equal` needs no new measurement.

## Thirty additional role drafts — original planning map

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
| 484 | People adviser | crew wellbeing, difficult conversation, culture | M |
| 485 | Internal auditor | `Delegation` audit trail, risk register | S |
| 486 | Small business owner | owner view, whole-business start | M |
| 491 | Chief people officer | culture, development choice | M |
| 492 | Chief commercial officer | strategy ledger, market | M |
| 493 | Chief technology officer | none for technology strategy | L |
| 494 | Chief executive | strategy ledger, hoshin | M |

Mapping is the historical system/size estimate; the additional drafts use the existing paths described below and do not complete every mapped capability.
Every role also needs its research recorded and a person who does the job to check it; neither can be done by code.


## Integration candidate — 16 December 2026

40 scripted roles (10 original entries preserved exactly, 30 added). Source stack #1170 → #1180 → #1181 → #1183 → #1186 → #1188; source head `203d93ac85b6a6cc70766fb60a71bc2674fb63fd`, verification succeeded there. This candidate copies the three role files onto main `e3ab7ae7c73f878e5a387a7e6bee1fcb1510a018` after confirming that those three files are unchanged from the stack merge base `034a663d5e8383cc6c11b161b03b72ac931f5247`. Main's documentation and review policy are retained. A new integrated verification and owner play-through are required. The dated notes below describe original draft scope; follow the current review policy and live issue acceptance, and do not label a practitioner review without a named reviewer and date. No interactive role interface, issue closure or requirement status change is claimed.

## Draft slice: #453, #459, #462, #485

The four entries added in this slice run through the existing scripted `RoleDay.run` path. They introduce no new simulation or user interface. The new starter refers equipment repair and receives scripted mentor responses; the representative records concerns and refers maintenance; the supervisor encounters a denied purchase and uses existing service/huddle actions; the auditor sees delegation evidence and cannot execute a purchase. Added on 22 December 2026: the new starter can also be played on screen: a rushed induction, supervised practice in four steps, and a loose guard. The scenarios deliberately distinguish the game's delegation model from a person's real-world rights to cease unsafe work. The representative's statutory powers, investigation/verification workflow, interactive decisions, actual shift handover and auditor finding/follow-up UI remain unimplemented by this slice. The tests exercise the scripts, not professional competence or the complete issue acceptance. No practitioner review is claimed.

Research: Safe Work Australia's induction guidance; SafeWork NSW's HSR guidance; O*NET 51-1011.00; IIA's public overview of the Global Internal Audit Standards. URLs and access date are recorded in each new entry. Existing source flags and role entries are unchanged. Exact write set for the expanded batch: `Training/roles/role-days.json`, `game/sim/role_day.gd`, `tests/role_day_tests.gd`, `docs/ROLE_DAYS.md`. Existing ledger requirements PX-043/PX-044 (delegation/audit) and existing teaching, safety and huddle paths are reused; no new acceptance IDs or status advances are asserted. Before integration, run current Cairn context, trace, isolated role tests and full harness; review Spanish and safety representation with practitioners. The connector cannot execute the installed Cairn provider, inspect local worktrees, or run Godot, so this is a review-only candidate.

## Expanded draft slice: #454, #455, #456

The apprentice uses existing supervised practice and qualified mentor sign-off, with a premature self-approval escalated. The maintenance technician encounters two outages and one spare through the existing service and delegation paths; this is a resource allocation exercise, not a fault diagnosis or hazardous-energy procedure. The quality inspector initiates an Assembly hold and a scripted reviewer starts the existing quality review; measurement sampling, lot release and pattern recognition still need implementation in that script. The role adapter exposes existing skills, spares and quality facts, plus sign-off and review actions. Since 22 December 2026 each of the three also has an interactive day (`moments` in the data): the apprentice asks for a lesson, a sign-off and help with a mistake; the technician shares one spare between two machines and finds a failed guard switch; the inspector holds metal and a machine setup, and answers for a measuring tool that reads wrong. The scripts are unchanged. Research is recorded from NSW Department of Education, O*NET 49-9041.00 and 51-9061.00, and OSHA hazardous-energy guidance. No practitioner review or executed runtime evidence is asserted. The same Cairn, harness, translation and human review gates apply.

### Procurement and supply-chain drafts (#473, #474)

These scripted days use `SupplierPerformance.configure`, the ordinary material-purchase path and real delivery records. The opening Standard order is compared with an Economy order scripted to be eight minutes late and three units short. The supply-chain day also uses a delegated replenishment order. No supplier contracts, multi-site network, negotiation, interactive player choice or verified resilience result is claimed. The source notes cite O*NET and OSHA; a practitioner must still review the role. Supplier evidence values currently reuse existing English report lines, pending localized presentation. Tests assert actual receipts, late and short quantities, valid state and bilingual debriefs; they have not been executed in this connector.

### Storeperson and dispatch coordinator drafts (#457, #458)

Both roles load the existing Two Loads, One Dock scenario via Scenario.parse. The storeperson moves a held receipt to a rack, encounters intake capacity and receives a separate scripted quality decision. The dispatch coordinator books an extra collection once through Shipping, observes the actual dispatch count and sees a duplicate refused. These are scripted slices, not interactive picking or load sequencing; no rescued delivery is claimed. The storeperson scenario pauses production to isolate putaway. Source notes cite O*NET occupational tasks and OSHA warehouse guidance, accessed 16 December 2026. No practitioner review is claimed. The tests use the existing role suite; connector cannot execute Cairn or the harness. Added on 22 December 2026: both roles can also be played on screen, on the same scenario with production running (`play.setup.case`). The playable storeperson day covers counting a short delivery, clearing the receiving area, kits on hold and a near miss; the dispatch day covers one extra van, two orders at risk and what the customers are told. Picking and load sequencing are still not covered.

### Operations management and engineering drafts (#463–465, #470, #472)

These five scripted role days reuse delegated authority and backup coverage (ACC-250), capacity-plan commitment (ACC-321), the Kaizen team/time-box and measured trials (ACC-600), the existing paired Ghost experiment, and ordered PDCA project records (ACC-301/302). The department case exercises shared limits during an absence, not completed leadership development. The planner freezes one period, not a detailed finite schedule. The CI lead reports out after a beneficial and a failed bench trial; sustain checks remain open. The engineer compares alternative WIP caps on copies under matched disruption; the result is counterfactual and is not adopted. The PM records an explicitly authored baseline and refuses a premature benefit check. No project benefit or approval is claimed. Those are the scripts behind `RoleDay.run`. Since 22 December 2026 the production planner, continuous improvement lead, process engineer and project manager, and the product design engineer listed further down, also have a day to play on screen, each over two shifts. The systems manager followed on 23 December 2026 (see "Managers' days to play" below). All of them still need practitioner review. Research source URLs and access dates are in the role records. Stacked on the logistics draft to avoid parallel changes; no acceptance-status advancement. Local Cairn/worktrees and Godot are unavailable in this connector.

### Commercial and accounting drafts (#477, #479–482)

Five scripted role days reuse the existing bid projection and quote economics (ACC-220/226), campaign booking and renegotiation, and double-entry ledger (#167) and order return/collection mechanisms. Quotes are projections on a running copy; the role floor is paused. The estimator and commercial manager compare margin, cash timing and scarce minutes, and sales retains one booking. Customer service records one agreed change; the accounts scenario reconciles two authored opening invoices through real return and payment transactions. No invented balancing entry, realised margin, optimal portfolio, customer loyalty gain or interactive negotiation is claimed. O*NET role sources and OSHA leadership guidance are recorded in the data. Practitioner review, localized presentation of underlying numeric evidence, interactive choices and runtime verification remain open. Stacked on the operations draft; no acceptance ledger change. Added on 22 December 2026: the sales representative, customer service officer and commercial manager can also be played on screen, and so can the procurement officer listed above.

### Environment and people drafts (#476, #484, #491; partial #543)

Three scripted role days reuse the environment rollup (ACC-317), difficult conversations (ACC-309), existing worker reservations, labour planning and development goals, and delegated authority (ACC-250). The environmental case compares equal-duration copied runs, exposing energy, assumed partial carbon, scrap, rework and delivered output without claiming savings or compliance. The people adviser listens and protects a ten-minute next-shift appointment; paired labour previews expose actual available minutes before and after without private medical details. This exercises the adjustment part of #543 only; shared-language briefing, fair selection from multiple candidates and representative negotiation remain open. The CPO sets a development goal, refuses premature review and previews qualified cover; no competence or long-term succession result is claimed. Added on 22 December 2026: the CPO can also be played on screen (four days in which the only person who can stand in for a colleague is already busy). O*NET occupational references and OSHA worker participation guidance checked 16 December 2026. These are draft scripted exercises; interactive player decisions, practitioner review and runtime verification remain pending. No requirements ledger status change.

### Executive and engineering role drafts (#486, #492–494, #471, #475)

Six scripted exercises reuse existing delegation (ACC-250), commercial quote economics (ACC-220/226), capital comparison and commissioning (ACC-222/223), quarterly board pack (ACC-316), paired ledger strategy comparison (ACC-1542) and revisioned product configuration. Owner delegation has a bounded spend; CCO compares bids and rotates future payment terms; CTO compares capital options and records a planned capability; CEO freezes targets, reads an incomplete quarter and compares copied strategies; product engineer saves a compatible future revision without mutating existing orders; systems manager uses equipment commissioning as a limited readiness analogy. Market exits, long-term business survival, digital access/security/software migration, detailed customer acceptance, and multi-year strategy effects are not yet simulated by these exercises. O*NET occupational descriptions consulted 16 December 2026; authority and safety statements are exercise constraints, not jurisdiction-specific advice. No practitioner review or interactive role UI claimed. Local Cairn and Godot checks unavailable; CI and independent review remain required. Added on 22 December 2026: the small business owner (three days: a machine bought before customers pay, a spending limit for someone else, a customer to turn down) and the chief executive (one quarter in four parts: a number for the board, an upkeep limit, and a danger nobody may mention) can also be played on screen. So can the product design engineer (see above), and since the same day the chief commercial officer and the chief technology officer (see below).

### Directors' days to play (#489, #490, #492, #493, #495)

Added on 22 December 2026, as drafts that no one who does these jobs has checked. Each has five decisions, four to six goals and two or more ways to meet them all; the simulation decides, and the debrief tells what the player could not see.

* **Operations director** (two days): a better bench, a promise and a near miss each start in one plant and concern the other. Only Hillside runs in the simulation; Riverside reaches the player as calls and reports.
* **Chief financial officer** (three days): two investment proposals, a cushion, a cut in upkeep and one number for the owners.
* **Chief commercial officer** (three days): prices, terms and which customer gets a promise. Entering and leaving markets is not simulated (owner's decision on #492).
* **Chief technology officer** (three days): a choice between three machines, then training, upkeep, a sensor somebody taped over, and a second offer. The sensor is told in words; in the simulation it is a guard fault at the assembly machine.
* **Board director** (three days): one question for each paper.

In all of them customers pay in the end, because the simulation has no bad debts, and the scores for readiness to speak up are game values.

### Managers' days to play (#466, #474, #475, #477, #482)

Added on 23 December 2026, as drafts that no one who does these jobs has checked. Each has five decisions, three or four goals and two or more ways to meet them all.

* **Warehouse manager** (one day, on a site of its own): ten orders, a blocked opening and a long way round. Steps, waiting and vans are simulated; the collision between two people is part of the story.
* **Supply chain manager** (two days): where the steel really comes from, how much to hold, and a mill under water.
* **Systems manager** (two days): three order screens, who may change what, and a morning when they freeze. The game has no computers: a screen is a standstill and then quicker work. Real data, security and backups are not simulated.
* **Estimator** (two days): a price for a lid nobody has made before, and what it really took.
* **Accounts officer** (two days): a bill that does not match, a false message about a bank account, and money that is missing.
