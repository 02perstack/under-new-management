# How it is built

**For engineers, technical reviewers and hiring managers.** This page covers the design, the testing, the way AI tools are used, the known weak spots, and where to look first.

Under New Management is a single-player simulation in Godot 4.7.2 and GDScript, with a test harness in Python that uses only the standard library. One rule shapes most of the code: the simulation must run without a screen, so a test, a comparison run and a player all use the same model.

## At a glance

| Area | What is there |
| --- | --- |
| Game | About 108,000 lines of GDScript, of which about 11,500 are Spanish text: [simulation](../game/sim), [interface](../game/ui), [rendering](../game/render), [site planner](../game/planner) |
| Tests | About 400 headless Godot suites (65,000 more lines) and unit tests for the harness itself |
| Traceability | A [requirement list](../harness/requirements.json) of over 1,400 rows. Each row names its acceptance check, its tests and whether it is implemented or open |
| CI | [GitHub Actions](../.github/workflows): the suites run across eight machines, then Windows and web packages are built and the web build is tested in Chrome |
| Languages | English, Spanish and installable translation packs |
| Platform | Windows and browser exports from one code base. Neither has been published yet |

## Architecture

```mermaid
flowchart LR
  Data["Cases and packs<br>Training/*.json"] --> Sim["Simulation<br>game/sim"]
  Player --> UI["Interface and floor<br>game/ui, game/render, game/planner"]
  UI --> Sim
  Sim --> UI
  Sim --> Ghost["Ghost: a second copy<br>for comparing plans"]
  Sim --> Saves["Saves and exports"]
  Tests["tests/ and harness/"] -.verify.-> Sim
  Tests -.verify.-> UI
```

| Decision | Why | Enforced by |
| --- | --- | --- |
| The simulation never imports a screen (text lookups excepted) | Rules can be tested and compared without rendering | [`test_layout.py`](../harness/tests/test_layout.py) |
| Screens change state only through simulation methods | Each change sits beside the rule that governs it | [`test_layout.py`](../harness/tests/test_layout.py) |
| Random events are keyed draws: a hash of the run's seed, a purpose, an item and an index | Two plans face the same luck, so a difference in the result comes from the decision | [`draws.gd`](../game/sim/draws.gd), `tests/draws_tests.gd` |
| The Ghost is a full copy of the model, run by the same code | A comparison cannot drift from the real rules | `copy_model()` in [`simulation.gd`](../game/sim/simulation.gd) |
| The container terminal is a second simulation, in a folder of its own: [`game/sim/terminal`](../game/sim/terminal). The owner allowed it on 31 December 2026 ([#1849](https://github.com/02perstack/under-new-management/issues/1849)), for terminals only. Everywhere else a model is never written twice | The factory checks every tile each minute and cannot hold a site as large as a terminal. The terminal jumps from one event to the next. What both need exists twice, and neither knows the other | [`test_layout.py`](../harness/tests/test_layout.py), `tests/terminal_tests.gd` |
| Every saved system has a validator, and invalid saves are refused | A damaged or edited save cannot start a broken game | [`save_validation.gd`](../game/sim/save_validation.gd), `tests/save_format_tests.gd` |
| Cases and lessons are data, not code | Trainers and authors can add content without programming | [Method module guide](METHOD_MODULES.md) |

## How a change is checked

1. It starts from a GitHub issue that says what will be true when it is done.
2. It arrives as a pull request. `main` is protected, and the `verify` and `package` checks must pass.
3. `verify` checks requirement links, runs the harness unit tests, imports the project and runs every Godot suite. Each suite gets its own user profile, separate from a player's saves. A change to documents only skips the Godot suites and the packages.
4. `package` builds the Windows and web packages, checks licences and private data, writes SHA-256 checksums, and starts the web build in Chrome to test boot, save, reload, import and export.
5. The report records the source hashes, commands, exit codes and log hashes for each run.

Passing tests show that the code does what the tests ask. They do not show that the game is fun, that a lesson is correct or that people learn from it. Those need people, and the [release checklist](V1_RELEASE_CHECKLIST.md) tracks them separately.

## How AI is used

Nathan Taylor designs and directs the project. AI coding agents, mainly Claude Code, wrote much of the code, tests and documents under that direction. The controls are ordinary engineering ones: scoped issues, pull requests, automated checks and recorded decisions. Two more matter here:

- An agent may not label anything "reviewed". That needs a [named person and a date](REVIEW_POLICY.md).
- Work that needs a person stays open until that person has done it.

[CLAUDE.md](../CLAUDE.md) holds the agents' instructions, and [the rules for larger changes](CONTRIBUTOR_RULES.md#planning-with-cairn) describes the planning process.

## Known weak spots

- **Speed on large sites.** The largest sample site (50 workers) does not hold 60 frames a second in the browser. [Measurements and causes](PERFORMANCE.md).
- **Large files.** `simulation.gd` has about 4,500 lines and `main.gd` about 2,700. Moving screens off the main scene is [open work](https://github.com/02perstack/under-new-management/issues/80).
- **No independent review.** The [class market security check](SECURITY_REVIEW_MARKET.md) was a self-assessment by an AI tool.
- **Limited platforms.** Development used one Windows 11 computer. Screen readers, physical controllers, touch and browsers other than Chrome are untested.

The full list is in [known limitations](KNOWN_LIMITATIONS.md).

## Where to look first

| To see | Open |
| --- | --- |
| The core model and its tick | [`game/sim/simulation.gd`](../game/sim/simulation.gd) |
| A small, self-contained rule | [`game/sim/draws.gd`](../game/sim/draws.gd) and `tests/draws_tests.gd` |
| Statistics checked against worked examples | [`game/sim/stats.gd`](../game/sim/stats.gd) and `tests/stats_tests.gd` |
| A network boundary with written threats | [`game/market_host.gd`](../game/market_host.gd) and its [self-assessment](SECURITY_REVIEW_MARKET.md) |
| The harness | [`harness/README.md`](../harness/README.md) |

## Run it

Install [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/), then:

```text
git clone https://github.com/02perstack/under-new-management.git
godot --headless --path under-new-management --import
godot --path under-new-management
```

The second command is needed once. `godot` means the Godot program; use its full path if it is not on yours. In the game, choose **Learn → Guided First Shift**.

To run the tests you need Python 3.11 or later. From the project folder:

```text
python -m harness verify --jobs 2
```

Some suites check timing and can fail on a busy computer.
