# Introductory session: 75 minutes

**For an instructor who did not build the game.** A complete draft pack for a first session with new supervisors or operations students: preparation, plan, debrief, fallback and record sheets.

**Draft, not reviewed.** No instructor has run this session yet ([#436](https://github.com/02perstack/under-new-management/issues/436)). Every timing is a proposal to measure in a pilot.

## At a glance

- **Audience:** new supervisors, operations students. No shop-floor experience needed.
- **Bring:** one supported desktop per learner or pair, with keyboard and mouse; the prepared game version; a blank prediction sheet each (below); somewhere to keep exported files.
- **Time:** 75 minutes for the whole sequence, proposed and not timed. One case on its own is shorter ([workshop pack](../Training/Workshop.md)).
- **Your job:** ask learners to explain choices with evidence, not to chase a score.
- Safety content is for discussion only. The game and the workshop are free. The hours they take are not: see [what a free game costs](demand/full-cost.md) (estimate).
- Words learners need, in plain language: a **promise** is the minute the customer was told; a **safe stop** is stopping work that is unsafe, even if an order is late; **resource minutes** are the minutes a machine or person can really work; **work in progress** is started work not yet finished.

## Fifteen minutes, standing up, before a shift

One page for a team leader with a few people and one screen: one question, one short scene, one action. In the game: **Train others → Run your first session → Only fifteen minutes?** opens the same plan and saves it to print. **Draft, not reviewed, and not yet timed with a real crew.**

Before: choose one scene, and print its cards (the scene page saves them).

| Minutes | What you do |
|---|---|
| 2 | Read the scene aloud. Ask the question. Nobody answers yet. |
| 1 | Hand out the cards. Everybody else watches. |
| 5 | Play the scene. |
| 4 | Those who watched speak first. Then everybody answers the question. |
| 3 | Agree one action: what, who and by when. Write it down. |

| Scene | The one question |
|---|---|
| The sales manager wants another number | When somebody wants a figure changed, who here can say no, and who backs that person? |
| Tell the crew what went wrong | When we find a fault in our work, how soon do the people who have it hear of it? |
| Ask for time that was promised | Which promise to the crew is at risk this week, and who tells them? |

If the time runs out, cut the play short, never the action. Entering the decision on the screen is extra: do it later.

## Objectives, misconceptions and prepared version

By the end, a learner can:

1. Name the constraint on a shift from evidence, not from the largest visible queue.
2. Predict an intervention's effect on promise, safe stop, resource minutes and work in progress, and say what would change their mind.
3. Compare two plans at the same minute and explain the difference.
4. Name one next test and who would run it.

Common misconceptions to listen for:

- "The busiest machine is the bottleneck." Check the queue in front of the limiting resource first.
- "Keeping everyone busy raises output." Extra work in progress can lengthen waiting.
- "A late order means a bad decision." A good decision can still have a poor outcome (debrief question 5).
- "Stopping for safety is a failure." A safe stop is part of the plan and is not marked down.

**Prepared for (fill in before the session; do not guess):**

- Game version and checksum of the download: ______ (the same for every learner). The version is shown on the title screen.
- Case versions: listed below. The debrief export and the learner record export carry the game version and the case version they were made with; if a case version differs from the table, these materials are out of date for that case.

| Case | Where it starts | Case file | Version |
|---|---|---|---|
| Shift 1: The busy machine | **Train others → Workshop scenarios → Three shifts: find what limits the work → Start selected case** | [file](../Training/shifts/shift-1-busy-machine.json) | `2c60bede1d2c` |
| Shift 2: The same late orders | **Continue to shift 2** on the shift 1 report | [file](../Training/shifts/shift-2-same-late-orders.json) | `d1bace715cf6` |
| Shift 3: Everyone is qualified | **Continue to shift 3** on the shift 2 report | [file](../Training/shifts/shift-3-everyone-qualified.json) | `97c8d5e5464e` |
| The short delivery | **Train others → Workshop scenarios → The short delivery → Start selected case** | [file](../Training/short-delivery.json) | `db95c45b3d33` |

A case version is the first 12 characters of the SHA-256 of the case file with Unix line endings. It changes when the case changes. It does not cover changes to the game's rules; the game version covers those.

**Also confirm:**

- Learner data kept: only pseudonyms and exported files kept on the instructor's machine. Check [privacy notes](PRIVACY.md) before exporting.
- Licence: the game and this material are free under the [MIT licence](../LICENSE).
- Support route: see [support guide](SUPPORT_GUIDE.md). Name the contact for this session: ______.
- Supported computers: ______ (see the [launch guide](LAUNCH_GUIDE.md); minimum hardware has not been measured).
- Version rule: if the game says a version or save is unsupported, stop and use the fallback. Do not carry on with a changed copy, and do not splice a new run into a prepared one.

## Before learners arrive (about 30 minutes)

1. Write down the game version and checksum you were given. Every learner uses the same one.
2. Launch it on each machine you will use, with no network. Check sound, text size and any accessibility settings a learner has asked for.
3. Take the real route once: title screen, **Train others → Workshop scenarios → Three shifts: find what limits the work**, **Start selected case**.
4. Dry-run all four cases to their end, including the shift 1 comparison below. Export one debrief timeline and open the saved file. Export one learner record (**Learner record and teaching notes → Export learner record**) and open it.
5. Reset: **Menu → Restart** returns a shift to its opening, and so does starting the case again. The automated test `tests/intro_session_tests.gd` checks this for all four cases on the current code. Still try it once on your machines; restarting shift 2 or 3 keeps the record of the earlier shifts.
6. **Settings > Trainer controls** shows **Export debrief timeline**, **Score this run** and **Teaching notes by case**. Keep it off on learners' machines while they play. Turn it on to export, then off.
7. Keep answer keys and teaching notes away from learners.
8. Print the fallback sheets (below), one set per learner, in case a computer fails.
9. Use the fictional cases only. Collect no real employee or customer names.

## The 75 minutes

All minutes are proposed. Nobody has timed them. A shift is 220 minutes on the game clock; how long that takes a learner depends on the speed chosen and how often they pause.

| Minutes | Part | What happens |
|---|---|---|
| 5 | Orientation | Ground rules, roles (operations, supply, quality, finance), the four words above. |
| 8 | Worked example | Show one customer order from start to promise. Work one capacity sum aloud: minutes available ÷ minutes per unit. |
| 12 | Shift 1, guided | **The busy machine.** Each learner marks the opening (below), writes a prediction, then acts and runs the shift. You may prompt. |
| 10 | Replay | Compare two decisions from the marked opening, then with what the learner did. |
| 12 | Shift 2, independent | **The same late orders.** Same complaint, different cause. Each learner diagnoses alone, then the group shares. |
| 12 | Shift 3, reduced help | **Everyone is qualified.** No prompts unless a learner is stuck; record every prompt you give. |
| 10 | Debrief | The five questions below. Each learner writes the evidence and one next test. |
| 6 | Unfamiliar case | **The short delivery**, started with no help. If time is short, set it as a separate session. |

### Before anyone acts on shift 1

At minute 0, each learner: **Menu → Shift report → Try a different decision**, sets **Minutes to run each choice** to 220, presses **Mark this moment** (if a mark is already there, for example from your dry run, **Mark a new moment**, then **Replace the mark**), and closes the window. This does not change their factory. Do not skip it: the comparison in the replay part needs this mark. It replaces any earlier learner's mark on that computer.

At the end of each shift, before the learner presses **Continue**, export the timeline (Trainer controls on, **Export debrief timeline** on the shift report, then off). The next shift replaces the floor, and with it that shift's log.

### The replay part: one comparison

1. **Menu → Shift report → Try a different decision.** The mark from minute 0 is there.
2. The learner writes what they expect, chooses **Keep the current plan**, and presses **Make this choice and run it**.
3. Then chooses **Buy another machine at the constraint** and presses **Return to the mark and run this choice**.
4. Close without carrying on.

Instructor key, do not hand out: the ready-made purchase puts the new Assembly machine beside the existing one, and the outcome names its tile. It costs money and delivers far more on time than changing nothing. The same machine in a far corner of the floor delivers no more than changing nothing. Ask: *where did the machine go, and what would a longer walk have cost?* If the learner did not buy a machine on their own floor, let them **Menu → Restart**, buy one near the assemblers and run again, or leave that for homework.

## When the time changes

Four parts are the core of this session. If you have to lose something, lose it elsewhere. The minutes are proposals, like the plan itself.

| Part | Core | Running late | Time to spare |
|---|---|---|---|
| Orientation | Yes: the ground rules and the safe stop | | |
| Worked example | | Skip the capacity sum: saves 4 | |
| Shift 1, guided | Yes: a written prediction before anybody acts | Stop at the first surprise: saves 4 | Predict once more before the next decision: 5 more |
| Replay | | Say the other decision aloud and do not run it: saves 7 | Test a second decision: 5 more |
| Shift 2, independent | Yes: each learner diagnoses alone first | Stop when everybody has written a cause: saves 4 | |
| Shift 3, reduced help | | Leave it for another day: saves 12 | |
| Debrief | Yes: the evidence, and one first step for tomorrow | Never | Everybody writes one line before anybody speaks: 3 more |
| Unfamiliar case | | Set it as a session of its own: saves 6 | |

Never cut a safety point. Say it first when you are late.

A timed session from **Train others → Run a workshop** does this sum for you. Press **Time plan**, set the minutes you really have left, and it marks the core, offers cuts or additions in minutes and changes the clock of the steps that are left.

## When things go differently

- **Pause any time** for an accessibility need.
- **A late arrival** gets a short briefing and starts a fresh run alone. They do not take over someone else's result.
- **A faster learner** starts the unfamiliar case. **A slower learner** gets help; record the help. Needing help because of a disability is never marked down.
- **A computer fails before assessment:** use the printed opening and decision cards, and work the sums by hand. Label it a paper exercise. Record predictions only; never write down a simulation result that did not happen.
- **A computer fails during assessment:** keep the attempt and the minute it stopped, mark it interrupted, and offer an equivalent attempt later. Do not join scores from two runs.
- **An answer you did not expect but can defend:** write down the learner's reason and evidence, and mark it for review, not wrong.

## Decision timeline for the debrief

The exported timeline (one file per shift) gives: game and case version; what was on the floor at the start; what the learner expected, if written at the decision mark; the shift log in minute order (routine handling lines left out), with their purchases, training and layout changes among the floor's own events; and the result. The shift report's **Save one-page debrief** adds printable charts. On shift 1 an expectation shown from the decision mark is typed during the replay, after the shift has been run; the prediction sheet is what the learner expected beforehand. It does not record why they decided, and some changes (such as a work-in-progress limit) may not appear in the log. Ask, and add to it by hand:

| Case and minute | Decision | What they knew then | What they expected | What followed (from the record) | Evidence that changed their view |
|---|---|---|---|---|---|
| | | | | | |

Walk through two or three rows with each learner. Do not rewrite a decision from hindsight; the "knew then" column is what counts.

## Debrief questions

1. What did you think was limiting the shop?
2. What evidence changed your mind?
3. What was outside your authority?
4. What would you check next?
5. Why can a good decision still have a poor outcome?

End with: *Name the decision, the evidence, the trade-off and one next test. Try it again on one unfamiliar case. Completing a session is not a qualification.*

### Participant takeaway (hand out at the end)

- My decision and the evidence for it: ______
- The trade-off I accepted: ______
- My next test, and when I will run it: ______
- A question I still have: ______

This card is a record for the learner. It is not a score or a certificate.

## Marking the unfamiliar case as transfer

After the unfamiliar case, turn on **Settings > Trainer controls** if it is off and open **Score this run (process rubric)** on the shift results. Rate what you saw, then press **Attempt type: practice** so it reads **Attempt type: independent transfer (unfamiliar case, no help)**. The learner's completion record then lists it under **Transfer evidence**, apart from practice, with any hints the game recorded. Finished practice shifts are never counted as transfer, and a transfer score is evidence a person judged, not proof that learning transferred (#33).

## Prediction sheet (one per learner, per shift)

| | |
|---|---|
| Case and minute | |
| What I think is limiting | |
| The evidence I used | |
| What I will change | |
| What it could make worse | |
| The result that would change my mind | |
| What happened | |

## Instructor record (keep one per session)

| Item | Record |
|---|---|
| Game version and checksum | |
| Setup time; session start and end | |
| Minutes each part really took | |
| Cases attempted and completed, per learner (pseudonym only) | |
| Every prompt or help given, with the minute | |
| Resets and whether each opened the same | |
| Failed exports or crashes, and how you recovered | |
| Accessibility barriers | |
| Changes you made to this plan, and why | |
| Material you needed that was missing | |
| Learner comments (with consent) | |

## Fallback sheets (print one set per learner)

Use these if a computer fails. For the short delivery, tell learners at minute 8, after they have planned, that 7 electrical kits arrived, not 10. Work by hand, label it a paper exercise, and record predictions only. Times are game minutes. Everyone starts at minute 0. **Decision card for every sheet:** What is limiting the work? What is your evidence? What one change will you make, what might it make worse, and what result would change your mind?

### Paper: Shift 1: The busy machine

Cash $9,000. Work-in-progress limit 8. Stock: 40 sheet stock. Minutes per unit: Cutting 6, Assembly 19, Inspection 6. One machine each for Cutting, Assembly and Inspection. Crew: Mara (Cutting), Jules (Assembly), Ren (Assembly), Sam (Inspection). Eight bracket orders of 2 units at $900, due at 82, 101, 120, 139, 158, 177, 196 and 215.

### Paper: Shift 2: The same late orders

Cash $9,000. Work-in-progress limit 8. Stock: 8 electrical kits. Minutes per unit: Cutting 10, Assembly 14, Inspection 6. One machine each. Crew: Mara (Cutting), Jules (Assembly), Ren (Assembly), Sam (Inspection). Eight cabinet orders of 3 units at $1,400, due at 110, 125, 140, 155, 170, 185, 200 and 215.

### Paper: Shift 3: Everyone is qualified

Cash $9,000. Work-in-progress limit 8. Stock: 40 mechanical kits. Minutes per unit: Cutting 10, Assembly 10, Inspection 4. One machine each. Crew: Mara (Cutting and Assembly), Jules, Ren and Sam (Inspection). Eight pump frame orders of 1 unit at $1,300, due at 120, 134, 148, 162, 176, 190, 204 and 218.

### Paper: The short delivery

Cash $5,500. Work-in-progress limit 4. Stock: 4 sheet stock. A panel cutter, an assembly bench and a test desk. Crew: Mara (Cutting), Jules (Cutting and Assembly), Ren (Assembly and Inspection), Sam (Inspection). Orders: Priority harness, 4 units using electrical kits, due 110, $1,600; Replacement module, 4 units using electrical kits, due 145, $1,350 (both need Assembly and Inspection only); Guard plates, 6 units of sheet stock, due 142, $1,160. Deliveries: electrical kits from Harbour Controls expected at minute 8, 10 ordered, to be inspected on arrival; sheet stock from West Yard Metals at minute 10, 8 units. Unloading takes 6 minutes.

## Independent pilot: what counts for #436

The acceptance test is an instructor who did not build the game running this session from these materials, with no help from the author. Any help the author gives is recorded as a gap in the materials, not hidden. The instructor fills in the record above. Passing shows the session can be delivered; it does not show that learning works in general. Repeat with another instructor or setting where you can, and log what changed. No such pilot has been run.

Sources used as design references, not endorsements: [CDC Quality Training Standards](https://www.cdc.gov/training-development/php/qts/) (prebrief, practice, feedback and evaluation); the INACSL simulation standards (prebrief and debrief ideas from healthcare, not an industrial standard).
