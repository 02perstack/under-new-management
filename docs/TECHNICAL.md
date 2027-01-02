# How it is built

**For engineers, technical reviewers and hiring managers.** This page covers the design, the testing, the way AI tools are used, the known weak spots, and where to look first.

Under New Management is a single-player simulation in Godot 4.7.2 and GDScript, with a test harness in Python that uses only the standard library. One rule shapes most of the code: the simulation must run without a screen, so a test, a comparison run and a player all use the same model.

## At a glance

| Area | What is there |
| --- | --- |
| Game | About 150,000 lines of GDScript, of which about 17,000 are Spanish text: [simulation](../game/sim), [interface](../game/ui), [rendering](../game/render), [site planner](../game/planner) |
| Tests | About 570 headless Godot suites (106,000 more lines) and unit tests for the harness itself |
| Traceability | A [requirement list](../harness/requirements.json) of over 2,000 rows. Each row names its acceptance check, its tests and whether it is implemented or open |
| CI | [GitHub Actions](../.github/workflows): the suites run across eight machines, then Windows and web packages are built and the web build is tested in Chrome |
| Languages | English, Spanish and installable translation packs |
| Platform | Windows and browser exports from one code base. The browser version is public as a [development preview](https://02perstack.github.io/under-new-management/); the Windows version has not been published yet |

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

## The saved shift of the container terminal
[`terminal_save.gd`](../game/sim/terminal/terminal_save.gd) writes `user://terminal/shift.json` after everything the player does ([#1903](https://github.com/02perstack/under-new-management/issues/1903)). The file holds a format number, the version of the game, the site, the number of the shift, the time and the player's choices, not the yard itself. Reading it plays the choices again, because the same choices always give the same yard.

- **Damage:** an impossible choice or another check sum refuses the file. It is never written over: a new shift renames it to `shift.json.corrupt-<time>`.
- **A change of the rules** in `yard.gd` or `draws.gd` that alters what happened also refuses older files, with a sentence. Numbers in the site file may change freely: each save carries its own site.
- **New keys in the state** need nothing here. A new key that the site must have needs a default for older files.
- **One problem at a time:** a site with `one_problem_at_a_time` keeps the trucks and drivers of shift 1 back until a container was placed, dug out and handed over, but never beyond the last second that the site names for them ([#1909](https://github.com/02perstack/under-new-management/issues/1909)). A site without the key, also in an older save, plays by the clock.
- **Apart from the factory:** neither reads or writes the files of the other.

## The container terminal in numbers
A training game with an invented place. Nothing here says how a real site performs.

### No simple rule always wins
[`terminal_strategies.gd`](../harness/probes/terminal_strategies.gd) played shifts 1 to 200 with simple rules on 1 January 2027 ([#2231](https://github.com/02perstack/under-new-management/issues/2231)). Each rule uses only what a player can see. 22 containers should leave in a shift: 18 by train and 4 with drivers who come without a booking. "Late" counts those that missed their train or their driver.

| Rule | Late, mean | Among the best | Another rule was better |
| --- | --- | --- | --- |
| planned: load what lies on others first, dig for the next train, tidy up, let a truck wait for its train, keep road containers apart | 3.51 | 40.5 % | 59.5 % |
| patient: dig for the next train, let a truck wait for its train | 3.65 | 33.0 % | 67.0 % |
| sorted: one destination on each stack | 3.71 | 32.0 % | 68.0 % |
| apart: dig for the next train, road containers on their own stacks | 3.71 | 31.0 % | 69.0 % |
| ahead: dig for the next train | 3.79 | 30.5 % | 69.5 % |
| hold: as ahead, and a truck waits for its train | 3.90 | 27.5 % | 72.5 % |
| careful: bury as little as possible | 4.01 | 28.5 % | 71.5 % |
| near: the nearest place | 4.17 | 25.0 % | 75.0 % |
| ghost: the rule of the Ghost | 4.37 | 27.5 % | 72.5 % |
| due: always what runs out first | 4.37 | 26.5 % | 73.5 % |
| trains: trains before drivers | 4.40 | 22.5 % | 77.5 % |
| gate: empty the gate first | 6.34 | 6.0 % | 94.0 % |
| drivers: drivers before trains | 6.88 | 2.0 % | 98.0 % |

- **Before this change there was a trick.** Without drivers who collect, and with a lift of 6 minutes, the rule "planned" was among the best in 89.5 % of the same 200 shifts (only five rules compared, mean 1.19 late of 18).
- **What changed:** four containers for the road, three times as many drivers in the busy hour, and a lift of 5 minutes instead of 6. With 6 minutes no rule got all containers away in any of 100 shifts; now the best of the rules does in 32 of 200.
- **Thinking pays.** A program that tries each choice in its head, with other times for the trucks still to come, lost 1.33 containers on average in shifts 1 to 12. The simple rules lost about 3 there. Twelve shifts are few.
- **Not known:** how people play. Nobody has played these numbers yet, and a cleverer simple rule may exist.

### Truck visits beside published ones
Opened on 1 January 2027 ([#2232](https://github.com/02perstack/under-new-management/issues/2232)). The game counts from the arrival of a truck until a crane has taken its container, or has put one on it.

| Where | Mean visit | What is counted |
| --- | --- | --- |
| The game, shifts 1 to 200 | 16 to 21 minutes, by the rules "near" and "planned" | waiting for a crane, and the lift for a driver who collects; 13 trucks a shift |
| [Port Houston, weekly report of 24 November 2025](https://porthouston.com/wp-content/uploads/2025/11/Terminal-Status-Report-11.24.2025.pdf) | 42 and 43 minutes at two terminals; 35 and 36 with one job, 54 and 57 with two | "truck turn time"; the report does not define it |
| [Port of Vancouver, week of 6 to 12 October 2024](https://portvancouver.com/sites/default/files/2024-10/October-15-2024-GPS-Weekly-Turn-Time-Report-by-Terminal.pdf) | 24, 34, 41 and 50 minutes at four terminals | by GPS, from the entry of the waiting area to the exit of the terminal |

- **The game is shorter.** It leaves out the gate check, the papers and the drive through the terminal. Its yard has five stacks.
- **The game has no very long visits.** A driver leaves after 40 minutes, which is invented. In Vancouver 8 to 34 % of the trips in that week took an hour or more.
- **Busy hours exist in both.** In Vancouver the mean at three of the four terminals was highest for trips that began at 20:00. The busy hour of the game and its strength are invented.
- **They are seaports.** No open figures for a small inland rail terminal were found, so this comparison proves nothing for one.

## Known weak spots

- **Speed on large sites.** The largest sample site (50 workers) does not hold 60 frames a second in the browser. [Measurements and causes](PERFORMANCE.md).
- **Large files.** `simulation.gd` has about 4,900 lines and `main.gd` about 3,100. Moving screens off the main scene is [open work](https://github.com/02perstack/under-new-management/issues/80).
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
