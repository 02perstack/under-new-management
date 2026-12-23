# Under New Management: A Matter of Process

[![Verification](https://github.com/02perstack/under-new-management/actions/workflows/harness.yml/badge.svg?branch=main)](https://github.com/02perstack/under-new-management/actions/workflows/harness.yml)
[![Licence: MIT](https://img.shields.io/badge/licence-MIT-blue.svg)](LICENSE)
![Status: development preview](https://img.shields.io/badge/status-development%20preview-orange.svg)

**Experience is expensive. This isn't.**

> **Status:** development preview (`build20-dev`). There is no packaged release yet, so to play you run it from source (see [Play it](#play-it)). Method lessons are drafts. Safety and legal content is research-based and has not been reviewed by a qualified person, so it is for practice and discussion, not certification.

The factory is yours. Orders are due, a machine has stopped, your best operator is the only one who can run it, and the cash is tight. Make the call, run the shift and see what it cost.

A management game and training simulator where you learn how a business works by practising running one.

![The title screen: a workshop floor with its crew beside the main menu](docs/media/title.png)

![A heavy fabrication floor in motion: laser cutters, press brake, robot weld cell, paint booth, forklifts and crew](docs/media/heavy-fabrication.gif)

## Walk your own floor

![The 3D floor during a shift: machines, forklifts and crew, with one worker's card open](docs/media/floor-3d.png)

![First person view: a worker carries parts past the robot weld cell](docs/media/first-person.png)

Run the shift from above, or open **Lenses** and walk the floor you built. Click a person to see how they are doing and to talk to them. (The line that lists the walking keys is hidden in the second picture.)

## One decision, played out

![A rush order shift: express parts are bought, a worker starts training, the shift runs and the report compares the result with doing nothing](docs/media/decision-loop.gif)

A rush order is at risk. Pay for express parts and train a second person, then run the shift. The report compares your plan with the **Ghost**, the same factory where you changed nothing. Here the rush promise is kept, the Ghost misses it, and another order still slips. Every choice costs something.

## Ready-made sites

| | |
| --- | --- |
| ![Distribution centre: two receiving doors, forklifts, a kitting area and a dispatch door](docs/media/site-distribution-centre.png) **Distribution Centre.** Unload trucks, store pallets, then pick, kit and ship. | ![Electronics assembly: workbenches in an ESD cleanroom beside a QC lab](docs/media/site-electronics-assembly.png) **Electronics Assembly.** Build boards in a cleanroom and test them in the lab. |
| ![Food packaging: a packing line, a receiving check area, a rework area and a truck at the dispatch door](docs/media/site-food-packaging.png) **Food Packaging Plant.** Run pouch and carton lines with checks at both ends. | ![Heavy fabrication: an L-shaped hall with large machines, forklifts and a maintenance bay](docs/media/site-heavy-fabrication.png) **Heavy Fabrication.** Cut, form and weld steel in an L-shaped hall. |

## Who it is for

- **New workers:** see how orders, people, machines and safety fit together before the first day.
- **Supervisors:** practise priorities, cover, coaching and handover where mistakes are free.
- **Managers:** follow a decision through to delivery, quality, safety and cash.
- **Trainers:** run a shared case, then debrief what people decided and why.

## Learn by doing

You solve the problem first. Then the game tells you that what you did has a name.

![A case file: four decisions about a faster machine that shipped nothing extra, then the method is named](docs/media/case-file.gif)

| Area | In the preview (draft lessons, not reviewed) |
| --- | --- |
| Improvement and problem solving | Lean, Kaizen, PDCA, Gemba walks, the eight wastes, 5S, standard work, DMAIC, A3, 8D, poka-yoke |
| Flow and quality | Drawing your own order of operations, Theory of Constraints, value stream mapping, SMED, heijunka, kanban, takt time, OEE, statistical process control |
| Maintenance | TPM, asset criticality, RCM, FMECA, MTBF and MTTR, condition and risk based maintenance |
| Safety | Stop work, hazards and controls, incident investigation, risk matrix, job safety analysis, emergency drills, hazard walks |
| Supply and finance | Reorder points, ABC and XYZ, forecasting, full double-entry ledger, break-even, payback, NPV, IRR |
| People | Cross-training, skills matrix, delegation, succession, coaching, difficult conversations, huddles, Hoshin Kanri |

![The Asset Criticality lesson: five machines scored for safety, output, quality and repair cost, then ranked](docs/media/method-lesson.png)

Most of these methods appear as decisions in the simulation. The deeper method lessons are early drafts that no expert has reviewed yet; they open from **Learn**, under Case files and Method modules. Safety content is for practice and discussion, not certification.

## Safety you can act on

![The safety and quality desk showing a machine stopped by a worker's safety report](docs/media/safety-desk.png)

A worker reports a guard fault. That machine stops, the rest of the floor keeps working, and it restarts only after the control has been checked.

You can also run an emergency drill, walk the floor for hazards, rebuild an event from its records, try a control on a copy of your floor, and put a worker's idea to the test. Thirty-two short hazard lessons, from noise and heat to lone work and damaged racking, cite university and regulator sources. None has been reviewed by a qualified person.

## For trainers

Run a timed workshop, build your own sites and scenarios, package a case for a learning platform, or host a class market where teams compete. [See the training tools](docs/TRAINING.md)

## Where it is going

The aim is affordable management training that reaches a college-level standard. That standard is still a draft, and no lesson meets it yet.

1. **Next:** a browser version, so nobody has to install anything.
2. **Then:** expert review of the hazard lessons and of the job roles that can already be played as drafts.
3. **Later:** a wider catalogue of management methods, regional workplace law and more languages.

[Full roadmap](docs/ROADMAP.md) · [Roadmap board](https://github.com/users/02perstack/projects/1) · [Start here](https://github.com/02perstack/under-new-management/issues/1185)

## Play it

Free and open source. In English and Spanish; no native speaker has checked the Spanish yet. No packaged download is published yet. With [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/) installed:

```text
git clone https://github.com/02perstack/under-new-management.git
godot --headless --path under-new-management --import
godot --path under-new-management
```

## Made by

**Nathan Taylor**, an operations leader with experience across construction, manufacturing, Defence, trades and business management. [Connect on LinkedIn](https://www.linkedin.com/in/nathan-taylor02/)

**History:** the project was called Factory / Fork, then Work in Motion. It is now a development preview with numbered source builds; none has been published as a release.

**How it is made:** the game is designed and directed by Nathan and built with AI assistance. Claude Code (Anthropic) wrote much of the code, tests and documentation, and an automated test harness checks every change. All artwork was made with AI image tools (ChatGPT and Claude). See [Art/PROVENANCE.md](Art/PROVENANCE.md) for details.

## Licence

The code, art, audio, training content and documentation are released under the [MIT licence](LICENSE), unless a file or [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) says otherwise (fonts, the Godot Engine, and O*NET data each carry their own terms).

[How it is built](docs/TECHNICAL.md) · [Known limits](docs/KNOWN_LIMITATIONS.md) · [Docs](docs/README.md) · [Feedback](https://github.com/02perstack/under-new-management/issues/new/choose) · [Contributing](CONTRIBUTING.md) · [MIT licence](LICENSE)
