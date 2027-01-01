# What the tests catch

**For the maintainer.** A pilot of checks on the checks (#258), run on 31 December 2026 by a coding agent on one Windows 11 laptop with Godot 4.7.2. No person has reviewed it. Nothing here is a new release gate.

## Generated cases (#2156)

`tests/state_invariant_tests.gd` makes 40 runs of 14 real actions from seed 2156, some valid and some not. After each step goods, money and the ledger must agree, and a refused action must change nothing. A failure prints the seed and the shortest run of steps that still fails. The whole suite takes about half a minute. **Decision: keep**, it is part of an existing suite.

## Damaged files (#2157)

`tests/save_integrity_tests.gd` damages a good save, scenario, scenario pack, session pack, role day, method module, layout and learner record in at most 32 fixed ways each. Each must be refused in words within 2 seconds, and the last good save must keep its bytes. **Decision: keep.**

It found these faults, now corrected:

- A `format` field holding something other than text stopped the reader of a pack, session, role day, layout, brand or translation with a script error.
- A save whose `jobs` was not a list stopped the ledger upgrade with a script error.
- A method module whose `id` was not text was accepted.

A save without `site` is an old but valid save and is not counted as damaged.

## Six deliberate mistakes (#2155)

`python -m harness.mutants` copies the project to `harness/runtime/mutant-copy`, checks that the matching suites pass there, puts in one mistake, runs them again and takes it out. A mistake is **caught** when a check fails, **missed** when all pass, and **invalid** when a script does not parse or a suite gives no verdict. The first run started from revision 41fa6dde on this branch; each baseline passed.

| Mistake | First run | After the new check |
|---|---|---|
| A checked-in delivery posts no write-off | missed | caught by `receiving_tests` |
| A job with material on hold may take the belt | missed | caught by `proof_logistics_tests` |
| A delivered order is delivered and invoiced again | caught | |
| A posted amount is one cent too high | caught | |
| A Ghost shares its records with the live business | caught | |
| A loaded save skips the check of its job records | missed | caught by `save_integrity_tests` |

The first run called the ledger mistake invalid, because two suites print their failed checks only into their own log. The runner now reads those logs. **Decision: run it by hand before a release.** It is not a gate: the six places are fixed text, and `harness/tests/test_mutants.py` says when one has moved.

## Compared pictures (#2158)

`harness/probes/visual_shots.gd` captures the title, the floor and a shift report at 1440 x 900, in English, at the normal text size, from one case and minute. `python -m harness.visual compare FOLDER` writes a page with the approved and the new picture side by side. `python -m harness.visual approve FOLDER floor --by "Full Name"` is for a person who has looked at it; the name and the file's digest go to `docs/visual/approved.json`.

**Not done:** the probe was only checked for syntax, because this run could not open a window. There is no approved picture, and nobody may be named for one until a person has looked. Whether two captures of an unchanged screen give the same file is not known; capture twice first. A match says nothing about legibility or access. **Decision: not a gate**, adopt or reject after a person has captured and approved the first set.

## Growth (#2160)

Once before each release, run `python -m harness.growth --base PREVIOUS_RELEASE`. It lists the functions that grew, with lines and branch words before and now, and the files changed in most commits, beside the same number of commits before. Its counts are for attention only. There is no release yet, so the page below compares this branch with where it left `main`.

**Decision: keep as a page**, never a pass mark. A person decides what it means.

Compared 37263e8b with 4ee07861: 105 commits, 96 game or harness scripts changed, 527 functions grew.

| Function that grew | Lines before, now | Branches before, now |
|---|---|---|
| `game/ui/live_exercise_ui.gd` `fill_panel` | 0, 80 | 0, 12 |
| `game/planner/site_editor.gd` `label_tiles` | 0, 49 | 0, 23 |
| `game/ui/own_experiment.gd` `show` | 0, 49 | 0, 7 |
| `game/planner/site_editor.gd` `show_one` | 0, 44 | 0, 15 |
| `game/ui/placement_tool.gd` `act` | 0, 39 | 0, 27 |
| `game/planner/site_editor.gd` `build_plan_grid` | 70, 104 | 0, 3 |
| `game/ui/live_exercise_ui.gd` `open_instructions` | 0, 34 | 0, 2 |
| `game/ui/cash_guard_ui.gd` `show_abroad` | 0, 33 | 0, 9 |
| `game/sim/cohort_view.gd` `follow_up` | 21, 53 | 13, 35 |
| `game/sim/live_exercise.gd` `fire` | 0, 31 | 0, 9 |
| `game/planner/site_editor.gd` `act` | 0, 30 | 0, 9 |
| `game/planner/plan_group.gd` `to_blueprint` | 0, 29 | 0, 15 |
| `game/ui/detail_steps.gd` `watch` | 0, 29 | 0, 11 |
| `game/planner/plan_group.gd` `move` | 0, 28 | 0, 14 |
| `game/ui/season_ui.gd` `edit_case` | 0, 28 | 0, 7 |

| File changed most | Commits now | Commits in the 105 commits before |
|---|---|---|
| `harness/requirements.json` | 76 | 68 |
| `docs/KNOWN_LIMITATIONS.md` | 69 | 65 |
| `game/ui/localization_es.gd` | 38 | 58 |
| `harness/config.json` | 21 | 49 |
| `tests/builder_actions_tests.gd` | 14 | 0 |
| `docs/ACCESSIBILITY.md` | 12 | 6 |
| `CHANGELOG.md` | 9 | 32 |
| `game/planner/site_editor.gd` | 9 | 2 |
| `game/main.gd` | 9 | 10 |
| `game/ui/report_dialogs.gd` | 9 | 8 |

## A checker for the game's scripts (#2161)

**Not tried.** The candidate is `gdlint` from [godot-gdscript-toolkit](https://github.com/Scony/godot-gdscript-toolkit). It is not installed on this computer, and installing it downloads a package, which needs the owner's permission. So there are no findings to sort.

**Decision for now: not adopted.** To try it, install one pinned version outside the repository, run `gdlint` on `game/sim/ledger.gd`, `game/sim/save_validation.gd` and `game/ui/shell.gd`, check first that it parses Godot 4.7.2 scripts, and sort each finding into real and false here. Keep it report only and change no formatting.

## Suites that fail only sometimes (#2159)

`python -m harness.flake` runs `warehouse_tests`, `finance_tests`, `ledger_tests` and `save_recovery_tests` ten times one after another and then ten times two at a time, each worker in its own copy. It records the source digest, engine, system and processor count, keeps the first failure of each suite with its log, and repeats nothing to turn a failure green.

**Not run to the end.** One run, of `warehouse_tests`, passed; the pilot was then stopped because other work on the same computer held the slots for Godot and 80 runs would not have finished. So **no suite is known to be reliable or unreliable**. Run it on an idle computer. Its times include waiting for a free slot when a runner waits.
