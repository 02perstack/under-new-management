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
