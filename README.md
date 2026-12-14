# Under New Management: A Matter of Process

**I turned what running real operations taught me into a game that teaches it.**

A factory management game and training simulator. You plan the floor, the people and the orders, then see what your decision did to delivery, cash and the team. Open source, built in Godot 4, in English and Spanish.

[![Source verification](https://github.com/02perstack/under-new-management/actions/workflows/harness.yml/badge.svg?branch=main)](https://github.com/02perstack/under-new-management/actions/workflows/harness.yml)
[![Licence: MIT](https://img.shields.io/badge/License-MIT-blue)](LICENSE)
[![Godot 4.7.2](https://img.shields.io/badge/Godot-4.7.2-478cbf)](https://godotengine.org/download/archive/4.7.2-stable/)

![A running shift on a heavy fabrication floor, with machines, workers, forklifts and the shift goals](docs/media/heavy-fabrication.gif)

## Built by Nathan Taylor

I am a general manager and operations professional with experience across trades, Defence, construction, manufacturing and business management. My work has covered people, delivery, estimating and margin, budgeting, procurement, safety, quality and business systems. This project puts those trade-offs on screen, so someone can practise them before the cost is real.

[LinkedIn](https://www.linkedin.com/in/nathan-taylor02/) · [Portfolio of operations tools](https://github.com/NathanTaylorOps)

## What this says about how I work

| I can | Evidence here |
| --- | --- |
| Turn operating experience into working systems | A factory simulation covering orders, people, quality, maintenance, safety, logistics and a double-entry ledger ([`game/sim/`](game/sim)) |
| Make trade-offs visible | Ghost mode runs two plans from the same starting point and compares delivery, cash, labour and utilisation |
| Think about developing people | Guided first shift, learner cases, role days and tools for trainers ([classroom guide](docs/CLASSROOM.md)) |
| Hold work to a standard | 292 automated test suites, and `main` only accepts changes that pass them |
| Be straight about what is not done | [Known limitations](docs/KNOWN_LIMITATIONS.md) and [the release checklist](docs/V1_RELEASE_CHECKLIST.md) are public |
| Lead AI-assisted delivery | I set the requirements, operating rules and acceptance. AI tools write much of the code |

## What you can do in it

- **Run a shift.** Schedule orders, place machines, assign and cross-train people, respond when equipment stops.
- **Test a decision first.** Would a second machine help more than a better layout? Run both and compare.
- **Practise improvement methods.** PDCA, DMAIC, A3, 8D, SMED, SPC, kanban, heijunka, standard work, 5S and poka-yoke, where you name the method after you have used it.
- **Work six kinds of floor.** Fabrication, electronics, cleanroom, food, moulding and warehouse.
- **Teach with it.** Workshop cases, a SCORM 1.2 package and a class market run from the instructor's computer.

![Title screen with the Learn, Play, Train others and Create menus](docs/media/title.png)

![The factory floor with the interface in Spanish](docs/media/spanish.png)

## For technical reviewers

| Area | What is there |
| --- | --- |
| Game | About 75,000 lines of GDScript: [simulation](game/sim), [interface](game/ui), [isometric rendering](game/render), [site planner](game/planner) |
| Testing | 292 Godot suites and a [Python harness](harness) that traces requirements to tests |
| CI/CD | [GitHub Actions](.github/workflows) verifies, packages and browser-tests changes to the game |
| Accessibility | Keyboard-only play, text sizes, reduced motion, remappable keys ([what is not tested](docs/ACCESSIBILITY.md)) |
| Localisation | English, a Spanish pilot and installable translation packs |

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

## Try it

Install [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/), then:

```text
git clone https://github.com/02perstack/under-new-management.git
godot --headless --path under-new-management --import
godot --path under-new-management
```

Choose **Learn**, then the first shift guide. The second command is needed once. `godot` means the Godot program; use its full path if it is not on yours.

To run the tests (Python 3.11 or later): `python -m harness verify --jobs 2`. Some suites check timing and can fail on a busy machine.

## Where it stands

A development preview that runs from source. There is no packaged release or hosted web version yet. No educator or safety professional has reviewed the content, the Spanish has not been checked by a native speaker, and screen readers, controllers and touch are not verified. It is not accredited, and the safety content is discussion material, never safety instruction.

Next: a packaged Windows pre-release, outside review and more languages. See the [milestones](https://github.com/02perstack/under-new-management/milestones).

## Tools

Built with [Claude Code](https://claude.com/claude-code), [Cairn](https://github.com/maxfelker/cairn) and [Ponytail](https://github.com/DietrichGebert/ponytail). Some artwork was made with AI image tools and then adapted in code ([notices](THIRD_PARTY_NOTICES.md)).

Feedback from people who do this work is welcome: [open an issue](https://github.com/02perstack/under-new-management/issues/new/choose).

[Docs](docs/README.md) · [Contributing](CONTRIBUTING.md) · [Code of conduct](CODE_OF_CONDUCT.md) · [Security](SECURITY.md) · [Changelog](CHANGELOG.md) · [MIT licence](LICENSE)
