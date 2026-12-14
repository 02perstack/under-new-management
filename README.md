# Under New Management: A Matter of Process

An open-source industrial management game and training simulator, built in Godot 4. You run a factory: lay out the floor, plan people and orders, and compare two decisions under the same starting conditions.

[![Source verification](https://github.com/02perstack/under-new-management/actions/workflows/harness.yml/badge.svg?branch=main)](https://github.com/02perstack/under-new-management/actions/workflows/harness.yml)
[![Licence: MIT](https://img.shields.io/badge/License-MIT-blue)](LICENSE)
[![Godot 4.7.2](https://img.shields.io/badge/Godot-4.7.2-478cbf)](https://godotengine.org/download/archive/4.7.2-stable/)

![A running shift on the heavy fabrication floor: machines, workers, forklifts and the job ticket](docs/media/heavy-fabrication.gif)

**Status:** development preview. It runs from source. There is no packaged release yet, and no educator or safety professional has reviewed the content.

## Try it

Install [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/), then:

```text
git clone https://github.com/02perstack/under-new-management.git
godot --headless --path under-new-management --import
godot --path under-new-management
```

Choose **Learn**, then the first shift guide. The second command imports the art and sound and is needed once. `godot` means the Godot program; use its full path if it is not on yours.

## What is in it

- **Ways to play:** a guided first shift, casual factory, campaign, industry circuit, daily seeded challenge, sandbox and a market against computer rivals.
- **Ghost comparison:** run your plan beside a baseline and compare delivery, cash, labour and utilisation. Results are simulated, not measured from a workplace.
- **Six sector floors:** fabrication, electronics, cleanroom, food, moulding and warehouse.
- **Methods:** learner cases for PDCA, DMAIC, A3, 8D, SMED, SPC, kanban, heijunka, standard work, 5S and poka-yoke. Draft method modules are not yet reviewed by a subject expert.
- **For trainers:** workshop cases, a SCORM 1.2 package and a class market hosted on the instructor's computer. Not yet tried in a real class ([guide](docs/CLASSROOM.md)).
- **Your own scenarios:** a site designer and data-only scenario packs.

![Title screen with the Learn, Play, Train others and Create menus](docs/media/title.png)

## What this demonstrates

| Skill | Where to look |
| --- | --- |
| Simulation modelling | [`game/sim/`](game/sim): a minute-by-minute factory model with a double-entry ledger |
| Interface engineering | [`game/ui/`](game/ui), [`game/render/`](game/render): isometric floor, panels, small-window layout |
| Test automation | [`tests/`](tests): 292 Godot suites; [`harness/`](harness): a Python runner that traces requirements to tests |
| CI/CD | [Workflows](.github/workflows): every pull request is verified, packaged and smoke-tested in a browser |
| Localisation | English and Spanish, plus installable translation packs |
| Accessibility | Keyboard-only play, text sizes, reduced motion, remappable keys ([what is not tested](docs/ACCESSIBILITY.md)) |
| Documentation | [Docs index](docs/README.md), [known limitations](docs/KNOWN_LIMITATIONS.md) |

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

## Tests

```text
python -m harness verify --jobs 2
```

Needs Python 3.11 or later and Godot 4.7.2 (set `GODOT_BIN` if it is not on your path). It runs 292 Godot suites and the harness unit tests. Some suites check timing and can fail on a slower or busy machine. The requirement ledger marks 738 of 777 rows implemented; implemented does not mean accepted for release.

## Spanish

![The same factory floor with the interface in Spanish](docs/media/spanish.png)

The Spanish version is a pilot. No native speaker has reviewed it, and some text still shows in English.

## Limits

- Not accredited, and not a predictor of real workplace performance.
- The safety content has not been reviewed by a qualified person. Treat it as discussion material, never as safety instruction.
- Screen readers, controllers and touch are not verified.
- The browser build is built in CI but is not hosted anywhere yet.

## Roadmap

Planned work is in [issues](https://github.com/02perstack/under-new-management/issues) and [milestones](https://github.com/02perstack/under-new-management/milestones). Next: a packaged Windows pre-release, outside review of the content and more languages.

## AI-assisted development

I build this with AI coding tools, mainly [Claude Code](https://claude.com/claude-code), with [Cairn](https://github.com/maxfelker/cairn) for planning and [Ponytail](https://github.com/DietrichGebert/ponytail). I decide the requirements, the operating rules and what gets accepted. Changes reach `main` through pull requests that must pass the automated checks. Some artwork was made with AI image tools and then adapted in code ([notices](THIRD_PARTY_NOTICES.md)).

## Who built it

Nathan Taylor, a general manager and operations professional with experience across trades, Defence, construction, manufacturing and business management. [Portfolio](https://github.com/NathanTaylorOps). To get in touch, [open an issue](https://github.com/02perstack/under-new-management/issues/new/choose).

[Contributing](CONTRIBUTING.md) · [Code of conduct](CODE_OF_CONDUCT.md) · [Security](SECURITY.md) · [Changelog](CHANGELOG.md) · [MIT licence](LICENSE)
