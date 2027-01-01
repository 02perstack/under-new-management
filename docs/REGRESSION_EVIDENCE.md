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
