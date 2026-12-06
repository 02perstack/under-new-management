# Under New Management: A Matter of Process development contract

Start with [CLAUDE.md](CLAUDE.md) for the source-of-authority map and selected-task workflow. Read the applicable requirement rows in `harness/requirements.json`, current native issue and Cairn architecture, and relevant evidence before changing code. [Harness instructions](harness/README.md) govern verification. Preserve historical decisions; never interpret an old packet as a ready task.
The roadmap and specifications in `harness/recovered/` preserve historical scope
and evidence as reference records.

## Work loop

1. State requirement IDs, acceptance, file ownership and a bounded task.
2. Preserve old source, packages and player saves. Use isolated profiles for tests.
3. Implement the smallest complete behavior within the selected scope.
4. Run `python -m harness trace`, focused checks, then `python -m harness verify` Suites refuse to run against the real player profile, so run a focused suite with an isolated profile, the way `harness/core.py` (`suite_env`) does: point `APPDATA`, `LOCALAPPDATA`, `XDG_DATA_HOME`, `XDG_CONFIG_HOME` and `XDG_CACHE_HOME` at a directory under `harness/runtime/`, then `godot --headless --path . --script tests/<name>_tests.gd`.
5. Read failed logs. Never turn a failing test into a pass by suppressing errors.
6. Record source digest, commands, exit codes, logs, limitations and next action.

Only the verifier derives automated verification from execution evidence. A
claim, zero exit code alone, imported observation, ZIP or checklist does not close
an acceptance requirement. Requirement status describes implementation; evidence
describes verification. A passing source run does not authorize a product release.

Use one integration owner for simulation.gd, scenario_io.gd and save_validation.gd;
use one for main.gd and shared focus/navigation. Parallel work must declare
disjoint files and acceptance.

Runtime: Python 3.11+ standard library and Godot 4.7.2 console build. Set GODOT_BIN
when it is not on PATH. `harness/runtime/` contains disposable isolated test data;
never run test suites against a player's normal profile. Keep credentials,
personal factory data, saves and billing details outside source artifacts.

Source gates remain strict when the baseline is red. Fixes must have their own
requirement and regression. Keep controller injection distinct from physical
controller evidence and headless runs distinct from visible player journeys.
V2 requires verified frozen v1; v3 requires verified frozen v2. Preserve scope and
require explicit owner decisions for changes to product commitments or publishing.
