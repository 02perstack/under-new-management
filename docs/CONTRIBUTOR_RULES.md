# Rules for larger changes

**For anyone whose change grows beyond the [first page](../CONTRIBUTING.md).** You do not need to read this before a small first change. Look things up here when a check, a reviewer or your own change leads you to them.

| When you | Read |
| --- | --- |
| add a new feature or a new file | [Make a larger change](#make-a-larger-change) and [Code rules](#code-rules) |
| do not know which folder to look in | [Where things are](#where-things-are) |
| write text that a player reads | [Text and data](#code-rules) and [Words on screen](#words-on-screen) |
| write a lesson or a case | [Method modules](METHOD_MODULES.md) and the [review policy](REVIEW_POLICY.md) |
| look after the backlog | [Planning with Cairn](#planning-with-cairn) |

## Set up

You need:

- Python 3.11 or later. The harness uses the standard library only. The art, audio and web-test tools also need the packages in `harness/requirements-tools.txt`.
- PowerShell. Windows has it; on Linux and macOS, install `pwsh`. One harness test runs the package check script with it.
- The Godot 4.7.2 console build. Set `GODOT_BIN` to its full path if Godot is not on your path.

Then run, from the project folder:

```text
python -m harness trace
python -m unittest discover -s harness/tests -q
python -m harness verify --jobs 2
```

The first two are quick. `verify` runs every Godot suite and takes much longer.

## Make a larger change

1. Pick an issue, or open one that says what will be true when it is done.
2. Branch from `main`: `feature/...`, `fix/...`, `docs/...` or `chore/...`.
3. Make one logical change, with a test for new behaviour.
4. Run the three commands above. For a change to documents only, the first two are enough. Never make a test pass by hiding its error.
5. Open a pull request. `main` is protected: the `verify` and `package` checks must pass.

Use a closing keyword such as "Closes #12" only when the whole issue is met. Otherwise write "Part of #12".

### Commit messages

Use [Conventional Commits](https://www.conventionalcommits.org/): `type: what changed`, where type is `feat`, `fix`, `docs`, `test`, `refactor`, `perf`, `ci` or `chore`. Say what changed for the reader, for example `fix: keep the floor from redrawing while paused`.

### Run one test suite

```text
python -m harness suite NAME
```

`NAME` is the file name without `_tests.gd`, such as `change_rule`. The command gives the suite a player profile of its own, because suites refuse to run against real saves, and prints why it failed. Several names may follow each other.

For many suites, `python -m harness quick NAME...` or `python -m harness quick --changed` is several times faster. It is never evidence for a pull request; see the [harness README](../harness/README.md).

### Every feature is in the shared fault test

`tests/every_feature_tests.gd` tries the same faults on every feature: a save in the middle, an older save, a second site, somebody who is ill, has the day off or has left, and a class market. A new feature registers itself with one line in `features()` of that suite (the person it names, what brings it into play, whom it still waits for, or in words why nobody has to) and puts its key in one table: `FLOOR_KEYS` in `game/sim/site_market.gd` when each site has its own, otherwise a table in the suite. Until it does, the suite fails and says what to decide. Never add a new key to `NOT_PLAYED`. The same firm of a class market is played with every feature, and its results are stored in `fixtures/market-firm-results.json`: when a rule changes them on purpose, raise `RULES` in `game/sim/market.gd` and store the line that the suite prints. A key that moves into `FLOOR_KEYS` after a release needs a step for older saves, as in `game/sim/site_split.gd`.

## Where things are

| Folder | Holds |
|---|---|
| `game/main.gd` | The running game. `main.tscn` in the project root starts it |
| `game/sim` | Rules and state: orders, people, money, stock, vehicles, site layout rules, scenarios and saves |
| `game/ui` | Screens, dialogs, translation and theme |
| `game/planner` | Site designer and scenario editor screens |
| `game/render` | Floor, crew and machine drawing |
| `game/audio` | Sound and music |
| `tests` | Godot test suites, one per file |
| `harness` | Verification, evidence and release tools |
| `Art`, `Audio`, `Catalogue` | Pictures, sound and equipment data |
| `Training` | Workshop material, cases, lessons and scenarios |
| `docs` | [Guides and records](README.md) |

## Code rules

**Structure**

- `game/sim` never imports a screen. Only text comes from `game/ui/localization.gd`. `harness/tests/test_layout.py` checks this.
- Script file names must be unique across `game/` and `tests/`, because requirements and review records may name a file alone. Commit the `.uid` files Godot creates for new scripts.
- Put imports at the top of each file as named constants. Use `load()` inside a function only to avoid an import cycle, or for a desk that is loaded on first use.
- Reuse the shared pieces: `game/ui/desk_page.gd` for management desks, `game/planner/scenario_editor_dialog.gd` for scenario editors, `game/ui/dialog_fit.gd` for short dialogs and `game/ui/nodes.gd` for clearing containers.
- Take theme colours from `game/ui/ui_theme.gd`. Name a colour at the top of a drawing file if the file repeats it.

**Behaviour**

- Every script loads without a warning under Godot's default settings. Integer division is intended (minutes, tiles, counts), so that one warning is off in `project.godot`.
- Declare return types, with `-> void` when nothing is returned.
- In `Simulation.systems()`, register new save systems before `site placement`, which must stay last.
- Do not do work every frame that only changes every tick. A paused, unchanged floor must not redraw.

**Text and data**

- Every new interface string needs a Spanish entry in `game/ui/localization_es.gd`.
- Every case in `Training/cases/*.json` needs a note in `Training/cases/notes/`.
- Data JSON in `Training/` that is not a scenario goes in `NOT_SCENARIOS` in `tests/economy_balance_tests.gd`.
- Never commit credentials, personal data or real business data.

**Tests**

- Extend `tests/test_case.gd` for the shared `check()`, `failures` and `checks`, and print a PASS line.
- Find controls by their text, not by position.
- In `harness/requirements.json` and `harness/config.json`, resolve conflicts by hand and keep both sides. Keep `godot_suites` sorted and matching the test files, and give new rows the next free `ACC-` id.

### Words on screen

An **order** is what a customer asks for (never a "job"). A **batch** is the parts of an order worked and moved together. A **promise** is the order's due minute. Show long durations with `L.duration`.

## Planning with Cairn

This section is for the maintainer and for coding agents. You do not need Cairn to contribute.

GitHub issues are the backlog. Cairn, a Claude Code plugin, is how coding agents plan and deliver them. It keeps nothing outside GitHub: plans, decisions and progress live in issues, comments and pull requests. Agents also read [CLAUDE.md](../CLAUDE.md).

| Kind | Marked by | Title | Parent |
| --- | --- | --- | --- |
| Epic | `epic` label | An outcome for one persona: "Trainers can run a group workshop" | none |
| Feature | Feature type and `feature` label | One capability: "A trainer can export a cohort's results" | its epic, as a native sub-issue |
| Task | Task type and `task` label | One engineering step: "Add the cohort export button" | its feature |
| Bug | Bug type and `bug` label | What goes wrong for the player | a feature or none |

1. **An idea is not tracked until it has an issue.** Documents in [docs/planning](planning) are inputs and proposals, never approved scope. When the owner approves an item, it becomes an issue, and the document gets that issue number next to the item.
2. **Order of work:** plan the epic, break it into features, record the epic's architecture (one `<!-- cairn key=architecture -->` comment on the epic), break a feature into tasks, then build. Each feature is one pull request, and each task is a commit on it.
3. **Decisions go on the issue,** as `**Decision:**`, `**Question:**` or `**Blocked:**` comments. Never edit a posted comment; post a new one.
4. **A pull request that finishes part of an issue says `Part of #n`,** never a closing word.
5. **Issue states stay current.** After merging, run `python harness/issue_status.py --write`. It labels every open issue and updates its one status comment (the only comment edited in place). Set `status:waiting-person`, `status:waiting-decision` or `status:deferred` by hand, and remove it by hand when it no longer applies. An issue that waits only for an outside review closes, and the review goes on one of the lists in the [review policy](REVIEW_POLICY.md).

Ask in plain words: "plan this idea: …", "break down epic #102", "design the architecture for epic #102", "break down feature #145", "work on #145", "is #1104 ready?", "prepare a release". Cairn asks before it merges or publishes.

## Looking after the project

For the maintainer. The [maintenance guide](MAINTENANCE.md) says what to do for each pull request, each month and each release.
