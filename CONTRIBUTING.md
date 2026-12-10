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

## Keeping main green (upkeep)

Learned from running many parallel branches; follow these before opening or refreshing a PR.

- Merge `origin/main` into the branch right before pushing, push, and confirm with `git ls-remote`. A local merge that is not pushed leaves the PR stale and conflicting.
- Shared JSON (`harness/requirements.json`, `harness/config.json`): resolve conflicts textually, keep both sides, keep `godot_suites` sorted and equal to the real `*_tests.gd`, and give every new row the next free `ACC-` id (no id clashes, no `json.dump` round trip).
- Script basenames must be unique across `game/` (the harness test `harness-tests` fails on duplicates).
- In `Simulation.systems()` register new save systems before `site placement`, which `state_invariant_tests` requires to stay last.
- Every case in `Training/cases/*.json` needs a note in `Training/cases/notes/` (`teaching_notes_tests`); every new UI string needs a Spanish entry in `game/ui/localization_es.gd` (`localization_coverage_tests`); commit the `.uid` files Godot generates for new scripts.
- Data JSON that is not a scenario goes in `NOT_SCENARIOS` in `tests/economy_balance_tests.gd`.
- A paused, unchanged floor must not redraw: animations must stop requesting redraws once settled (`speed_tests`).
- Locate UI controls in tests by text, not index.
- Run Godot suites with an isolated profile: `APPDATA="$PWD/harness/runtime/t" godot --headless --path . --script tests/NAME.gd`. Run the full gate with `python -m harness verify --jobs 2` in the background; CI runs the same verify on every PR, so a green PR check is the merge gate.
- After a merge, delete the merged branch (remote and local) and remove its worktree. On Windows, long paths and file locks can block folder deletion; remove leftovers after closing the session that used them.
- Only close an issue when it has a screen or control, a passing test and a caller in the running game and its acceptance is met; otherwise comment the exact remaining gap and leave it open.

## Words on screen

An **order** is what a customer asks for (never a "job"). A **batch** is the parts of an order worked and moved together. A **promise** is the order's due minute. Show long durations with `L.duration`.
