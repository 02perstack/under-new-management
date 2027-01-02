# Under New Management: A Matter of Process

[![Verification](https://github.com/02perstack/under-new-management/actions/workflows/harness.yml/badge.svg?branch=main)](https://github.com/02perstack/under-new-management/actions/workflows/harness.yml)
[![Licence: MIT](https://img.shields.io/badge/licence-MIT-blue.svg)](LICENSE)
![Status: development preview](https://img.shields.io/badge/status-development%20preview-orange.svg)

**A factory management game that teaches you how a business runs.** Orders are due, a machine has stopped and cash is tight. Make the call, run the shift and see what it cost.

**[▶ Play in your browser](https://02perstack.github.io/under-new-management/)** · free, no account, about 43 MB to load · for a computer with a keyboard and mouse · [who should not use it](docs/WHO_IT_IS_NOT_FOR.md)

![The title screen: a workshop floor with its crew beside the main menu](docs/media/title.png)

> **Development preview** (`build20-dev`), free and open source. The lessons are drafts, and no qualified person has reviewed the safety and legal content. Use it for practice and discussion, not certification.

## One decision, played out

![A rush order shift: express parts are bought, a worker starts training, the shift runs and the report compares the result with doing nothing](docs/media/decision-loop.gif)

A rush order is at risk. Pay for express parts, train a second person and run the shift. The report compares your plan with the **Ghost**: the same factory, where you changed nothing. Here the plan keeps four of six promises and the Ghost three. Every choice costs something.

## What you can do

| | |
| --- | --- |
| ![The 3D floor during a shift: machines, forklifts and crew, with one worker's card open](docs/media/floor-3d.png) | ![First person view: a worker carries parts past the robot weld cell](docs/media/first-person.png) |

- **Run a factory:** orders, people, machines, stock, quality and cash, in single shifts or a campaign. Build your own floor or start from a ready-made site.
- **Walk it:** see the floor from above or in first person, and talk to the crew.
- **Learn a method by using it:** solve the problem first, then the game tells you that what you did has a name. Topics run from lean and maintenance to supply, finance and leading people.
- **Practise safety:** hunt for hazards on the floor, run an emergency drill and play 32 short hazard lessons with their sources.
- **Try a job:** play a day in any of 42 roles, from new starter to chief executive.
- **Train others:** run a timed workshop, design your own cases or host a class market. [See the training tools](docs/TRAINING.md)

## Play it

In English and Spanish; no native speaker has checked the Spanish yet.

**In your browser:** [open the development preview](https://02perstack.github.io/under-new-management/) in a current version of Chrome or Edge. It follows the newest checked work, so expect faults, and keep a copy of your game with **Export portable save…**. [What differs from the Windows version](docs/KNOWN_LIMITATIONS.md#browser-edition-compared-with-windows).

**From source:** with Git and [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/) installed:

```text
git clone https://github.com/02perstack/under-new-management.git
godot --headless --path under-new-management --import
godot --path under-new-management
```

Then choose **Start your first shift**. Something broken or unclear? [Tell us](https://github.com/02perstack/under-new-management/issues/new/choose).

## Find out more

| You want | Read |
| --- | --- |
| What is unfinished | [Known limitations](docs/KNOWN_LIMITATIONS.md) and [accessibility](docs/ACCESSIBILITY.md), with a [rule-by-rule report](docs/ACCESSIBILITY_REPORT.md) |
| What comes next | [Roadmap](docs/ROADMAP.md) and [how the issues are organised](https://github.com/02perstack/under-new-management/issues/1185) |
| Whether it works | [No trial has been run yet](docs/trial/reports/README.md). [The game beside other ways to learn](docs/COMPARISON.md) and a [kit for a fair trial](docs/trial/README.md) |
| How it is built and tested | [Technical overview](docs/TECHNICAL.md) |
| To help, with or without code | [Contributing](CONTRIBUTING.md) and [small first tasks](https://github.com/02perstack/under-new-management/labels/good%20first%20issue) |
| Everything else | [All documents](docs/README.md) |

## Made by

**Nathan Taylor**, an operations leader with experience across construction, manufacturing, Defence, trades and business management ([LinkedIn](https://www.linkedin.com/in/nathan-taylor02/)).

Nathan designs and directs the game and builds it with AI assistance. Claude Code (Anthropic) wrote much of the code, tests and documents, and an automated test harness checks every change. All artwork was made with AI image tools (ChatGPT and Claude); see [Art/PROVENANCE.md](Art/PROVENANCE.md). Earlier names were Factory / Fork and Work in Motion.

## Licence

Code, art, audio, training content and documents are under the [MIT licence](LICENSE), unless a file or [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) says otherwise. Fonts, the Godot Engine and O*NET data have their own terms.
