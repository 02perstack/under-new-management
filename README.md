# Under New Management: A Matter of Process

### Experience is expensive. This isn't.

**Build a business. Develop its people. Challenge your assumptions.**

An open-source industrial management game, practical training aid and environment for experimenting with business decisions.

[![Source verification](https://github.com/02perstack/under-new-management/actions/workflows/harness.yml/badge.svg?branch=main)](https://github.com/02perstack/under-new-management/actions/workflows/harness.yml)
[![Licence: MIT](https://img.shields.io/badge/License-MIT-blue)](LICENSE)
[![Status: In development](https://img.shields.io/badge/status-in%20development-lightgrey)](docs/KNOWN_LIMITATIONS.md)

![Actual gameplay: Heavy fabrication workshop](docs/media/heavy-fabrication.gif)

**Play · Learn · Teach · Experiment**

> **Development preview:** Open-source today, intended for free release. A packaged public release and independent educational validation remain outstanding.

[Explore the game](#the-game) · [Ghost simulations](#ghost-simulations) · [Educators](#for-educators) · [Play from source](#play-from-source)

## Why this exists

You can improve the performance of every department in a business and somehow make the business worse.

Management is rarely about making one thing work better. It's about understanding how everything works together.

Under New Management brings together practical industry experience, established management methodologies, researched operational models and simulation to make those relationships engaging and understandable.

The ambition is simple: create a genuinely enjoyable game while making practical management education freely accessible across industries, countries and languages.

## The game

Build and grow an industrial business, balancing decisions on the factory floor with the needs of the wider organisation.

- **Build:** Design workshops, configure machinery and develop production systems.
- **Manage:** Balance finances, production, logistics, quality, maintenance and safety.
- **Lead:** Recruit, train, coach and develop your workforce.
- **Improve:** Investigate constraints, challenge assumptions and experiment with operating strategies.
- **Grow:** Develop an increasingly capable and sustainable organisation.

Enjoy sandbox gameplay at your own pace or explore more demanding operational and commercial challenges.

![Actual gameplay: choosing a tube bender from the machine catalogue and placing it on the workshop floor](docs/media/workplace-designer.gif)

The wider development roadmap extends from frontline supervision and people management through departmental and executive decision-making.

### Explore different industries

| Heavy fabrication | Electronics assembly |
| --- | --- |
| ![Heavy fabrication hall with tube laser, press brake, robot weld cell and forklifts](docs/media/heavy-fabrication-overview.png) | ![Electronics assembly floor with kitting, harness boards and electrical test](docs/media/electronics-assembly.gif) |

| Food packaging | Distribution centre |
| --- | --- |
| ![Food packaging line with washer, drying rack and leak-test station](docs/media/food-packaging.gif) | ![Distribution centre with inbound truck, pallet truck, racks and kitting](docs/media/distribution-centre.gif) |

*Actual gameplay captures.*

## Ghost simulations

**Same business. Different decisions.**

Ghost allows you to compare alternative management decisions under equivalent starting conditions.

Would buying another machine increase output? Would changing the layout achieve more? What happens when your most experienced employee spends time training someone else?

Compare measurable simulation outcomes across production, delivery, cash, labour and resource utilisation.

Design custom workplaces, configure workforce capabilities, machinery, rosters and operating conditions, and explore scenarios relevant to your industry.

Investigate the consequences before committing to the decision. In the rush-order example below, the alternative plan meets the rush deadline while leaving another production commitment open at shift close. These are simulation results, not measured workplace outcomes.

![Actual gameplay: in The Rush Order, cross-training an operator and ordering express stock, then comparing the shift report against the Ghost](docs/media/ghost-comparison.gif)

## Management methodologies

The project is being developed around established management methodologies and their underlying mechanisms, including:

| Discipline | Methodologies |
| --- | --- |
| Continuous improvement | Lean, Kaizen, PDCA |
| Problem solving | DMAIC, A3, 8D |
| Production and flow | Theory of Constraints, Value Stream Mapping, SMED, Heijunka, Kanban |
| Quality and reliability | 5S, Poka-yoke, SPC, TPM, Standard Work |
| Leadership and strategy | Gemba, Hoshin Kanri, coaching and delegation |

The objective is not simply to teach what these methods are, but to explore why, when and how they work.

Individual methodology implementations and assessments are at different stages of development.

[Methodology registry](docs/programme/methodology-registry.json)

## For educators

Structured workshop scenarios, comparative experiments and configurable learning environments provide opportunities to explore practical management decisions.

The existing workshop pack follows a five-stage learning process:

**Brief → Predict → Run → Debrief → Transfer**

Educators can examine decisions, discuss trade-offs and export simulation evidence for further analysis.

- [Facilitated workshop guide](Training/Workshop.md)
- [Industry workshops](Training/Industry-Workshops.md)
- [Leadership exercises](Training/Leadership-Cases.md)
- [Comparative experiments](Training/Case-Pairs.md)

The simulator is a learning and discussion aid, not accredited training or a validated predictor of real-world workplace performance.

## Learning without borders

Not everyone has access to experienced mentors, professional development or formal management education.

Whether you're preparing for your first supervisory role, studying, running a business or simply curious about how organisations work, the opportunity to learn shouldn't depend on where you live or what you can afford.

Under New Management is open-source and intended to be released for free, with broader language support and accessible distribution among its long-term objectives.

No country, industry or generation of workers has all the answers. Learning should go both ways.

## Play from source

1. Install [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/).
2. Clone this repository.
3. Open `project.godot` in Godot.
4. Press F5 and start Guided First Shift or explore the workshop scenarios.

[Build instructions](docs/DEPLOY.md) · [Launch guide](docs/LAUNCH_GUIDE.md) · [Known limitations](docs/KNOWN_LIMITATIONS.md)

## Development

Created by Nathan Taylor, a General Manager and operations professional with experience across trades, Defence, construction, manufacturing and business management.

Developed using Godot, GDScript, AI-assisted software development and a Python verification harness, supported by [Cairn](https://github.com/maxfelker/cairn) and [Ponytail](https://github.com/maxfelker/ponytail).

**Current status:** Active development preview. The source is available, but a packaged public release and independent educational validation remain outstanding.

[Project brief](docs/PROJECT_BRIEF.md) · [Roadmap](https://github.com/02perstack/under-new-management/issues) · [Verification](https://github.com/02perstack/under-new-management/actions) · [Technical documentation](docs/README.md)

## Contribute

Players, industry professionals, educators, translators and developers are welcome.

Share your experience, challenge the assumptions and help make practical management knowledge more accessible.

[Contribution guide](CONTRIBUTING.md) · [Submit feedback](https://github.com/02perstack/under-new-management/issues/new/choose) · [Creator's portfolio](https://github.com/NathanTaylorOps)

Licensed under [MIT](LICENSE). See [third-party notices](THIRD_PARTY_NOTICES.md).

---

**Better decisions. Safer workplaces. Shared knowledge.**
