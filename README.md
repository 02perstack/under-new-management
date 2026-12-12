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

**Built and planned.** This page says "built" only for what is in the source on `main` and has an automated test. "Built" does not mean reviewed by a person who does the job, tested with real learners, or accepted for release. Planned work is tracked in [GitHub issues](https://github.com/02perstack/under-new-management/issues) and is marked "planned" wherever it appears here. See [what is and is not checked](#what-is-checked-and-what-is-not).

[Explore the game](#the-game) · [Ghost simulations](#ghost-simulations) · [Educators](#for-educators) · [Safety](#safety-training) · [Play from source](#play-from-source) · [Road to release](#road-to-release)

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

Ways to play, all built: Guided First Shift and a field guide, Casual Factory, Campaign, Industry Circuit, a daily seeded challenge, Sandbox practice, and a market against computer rivals ([release notes](docs/RELEASE_NOTES.md)). A workshop scenario library, a site designer and data-only scenario packs let you build your own cases.

Planned: the wider roadmap extends from frontline supervision and people management through departmental and executive decision-making. The [road to release](#road-to-release) lists what is built and what is not.

### Explore different industries

| Heavy fabrication | Electronics assembly |
| --- | --- |
| ![Heavy fabrication hall with tube laser, press brake, robot weld cell and forklifts](docs/media/heavy-fabrication-overview.png) | ![Electronics assembly floor with kitting, harness boards and electrical test](docs/media/electronics-assembly.gif) |

| Food packaging | Distribution centre |
| --- | --- |
| ![Food packaging line with washer, drying rack and leak-test station](docs/media/food-packaging.gif) | ![Distribution centre with inbound truck, pallet truck, racks and kitting](docs/media/distribution-centre.gif) |

*Actual gameplay captures.* Six sector floors are in the source: [fabrication](Training/sector-fabrication.json), [electronics](Training/sector-electronics.json), [cleanroom](Training/sector-cleanroom.json) and others in `Training/sector-*.json`.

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

Individual methodology implementations and assessments are at different stages of development. Several have playable practice floors and learner cases that ask you to name the method only after you have used it (PDCA, DMAIC, A3, 8D, SMED, SPC, kanban, heijunka, standard work, 5S, poka-yoke, Kaizen events and Gemba walks each have a case or game system; see `game/sim/` and `Training/cases/`).

**The standard.** The owner's bar is that every method and training area should be taught at college level, not as a slogan. That bar is a decision and a goal, not a result: no course or lecturer has validated it yet. A shared module framework for method teaching (statistics, register builder, rubric engine, case builder) is in review as [pull request 558](https://github.com/02perstack/under-new-management/pull/558) and is not on `main`.

[Methodology registry](docs/programme/methodology-registry.json) · [Method learner cases](Training/cases/method-cases.json)

## Roles and role days

A role is data over the one simulation, not a second game. [Role days](docs/ROLE_DAYS.md) describe what a role sees, what it may decide, what it must escalate and how its day is debriefed. Three pilots are built and tested: production operator, team leader and plant manager (`Training/roles/role-days.json`, `game/sim/role_day.gd`, `tests/role_day_tests.gd`).

Not claimed: no person who does these jobs has checked any role, and there is no role screen yet. Thirty-seven further roles are listed in the document as planned.

## Safety training

Built in the source: hazard evidence on the floor, controls, incident reporting and investigation, worker concerns, stop-work, and a record of the jurisdiction and source each safety lesson rests on (`game/sim/hazards.gd`, `safety_work.gd`, `safety_incidents.gd`, `safety_basis.gd`; tests `safety_work_tests.gd`). Plant hazard cases (guarding, stored energy, electrical, mobile plant, work at height, confined space, hot work and heavy lifts) are in [pull request 558](https://github.com/02perstack/under-new-management/pull/558) and are not on `main`.

The game certifies no compliance, qualifies nobody for hazardous work and gives no hazardous task procedure. **No qualified safety professional has reviewed this content** (`safety_basis.gd` records "Not reviewed by a qualified person"). Treat it as discussion material, never as safety instruction.

## For educators

Structured workshop scenarios, comparative experiments and configurable learning environments provide opportunities to explore practical management decisions.

The existing workshop pack follows a five-stage learning process:

**Brief → Predict → Run → Debrief → Transfer**

Educators can examine decisions, discuss trade-offs and export simulation evidence for further analysis.

- [Facilitated workshop guide](Training/Workshop.md)
- [Industry workshops](Training/Industry-Workshops.md)
- [Leadership exercises](Training/Leadership-Cases.md)
- [Comparative experiments](Training/Case-Pairs.md)

Classroom delivery, built and tested but never tried in a real class or on a real learning platform ([guide](docs/CLASSROOM.md)):

- **SCORM 1.2 package:** wraps one case and the web build for a learning platform. It reports the on-time delivery percentage, pass or fail and completion. The score is computed in the learner's browser and can be forged, so do not use it alone for a high-stakes grade.
- **Class market host:** the instructor runs `-- --market-host teams=6 rivals=2` on their own computer; student teams in a browser run firms in Sales, Operations and Purchasing roles. It uses plain HTTP and join codes, so use a trusted network only.
- **Learner record and cohort view:** a local record of attempts, kept apart from any assessed score, with an instructor cohort screen.

Not accredited, and not a validated predictor of real-world workplace performance. The simulator is a learning and discussion aid. See [privacy](docs/PRIVACY.md).

## Learning without borders

Not everyone has access to experienced mentors, professional development or formal management education.

Whether you're preparing for your first supervisory role, studying, running a business or simply curious about how organisations work, the opportunity to learn shouldn't depend on where you live or what you can afford.

Under New Management is open-source and intended to be released for free, with broader language support and accessible distribution among its long-term objectives.

**Languages that ship today:** English and Spanish (Español). Spanish is a pilot: no native speaker has reviewed it and some screens still show English. Translation packs can be installed to add more (`game/sim/content_pack.gd`); none besides these two ships. Numbers and money follow the chosen language.

**Accessibility, tested:** keyboard-only play from title to save and resume, three menu text sizes, large floor text, reduced motion, remappable keys and four window sizes down to 960 × 600. **Not verified:** screen readers, physical controllers and touch. There is no colour-blind or high-contrast mode. See [accessibility](docs/ACCESSIBILITY.md).

No country, industry or generation of workers has all the answers. Learning should go both ways.

## Play from source

1. Install [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/).
2. Clone this repository.
3. Open `project.godot` in Godot.
4. Press F5 and start Guided First Shift or explore the workshop scenarios.

**In a browser:** a web export is built in CI and smoke-tested in Chrome; no public web address exists yet. To build one yourself, follow [Build instructions](docs/DEPLOY.md). On a large 50-worker site the browser build holds 60 frames a second only while paused (about 36 at normal speed on the test machine); see [performance](docs/PERFORMANCE.md).

**Verify your copy:** Python 3.11+ and Godot 4.7.2 (set `GODOT_BIN` if it is not on your path):

```text
python -m harness trace
python -m unittest discover -s harness/tests -q
python -m harness verify --jobs 2
```

[Build instructions](docs/DEPLOY.md) · [Launch guide](docs/LAUNCH_GUIDE.md) · [Known limitations](docs/KNOWN_LIMITATIONS.md) · [Support guide](docs/SUPPORT_GUIDE.md)

## What is checked, and what is not

- **Automated:** about 280 Godot test suites and Python harness tests run on every pull request ([verification](https://github.com/02perstack/under-new-management/actions)). The requirement ledger (`harness/requirements.json`) marks 714 of 753 rows implemented. Implemented is not verified for release.
- **Not independently reviewed:** no V1 release gate is verified. No educator, safety professional, accessibility reviewer or native Spanish speaker has reviewed the content. No fresh-player or classroom session has been run. The menu artwork was made with an AI image tool and its licence position is unconfirmed ([third-party notices](THIRD_PARTY_NOTICES.md)).
- **Machine tested:** performance figures come from one developer machine.

Details: [known limitations](docs/KNOWN_LIMITATIONS.md) · [V1 checklist](docs/V1_RELEASE_CHECKLIST.md).

## Road to release

| Stage | State |
|---|---|
| Source preview, verification harness, MIT licence | Built |
| Role days, safety work, classroom delivery, web export | Built in source, not independently reviewed |
| Plant hazard cases and method module framework | In review ([pull request 558](https://github.com/02perstack/under-new-management/pull/558)) |
| Waves 0 to 5 and release readiness | Planned: see the [milestones](https://github.com/02perstack/under-new-management/milestones) |
| College-level method training epic | Planned: not yet filed as a single epic; follow the "Methods wave 1 to 4" milestones |
| Packaged public release, public web address | Not started; needs the owner's decision after review |

[Changelog](CHANGELOG.md) · [All documents](docs/README.md)

## Development

Created by Nathan Taylor, a General Manager and operations professional with experience across trades, Defence, construction, manufacturing and business management.

Developed using Godot, GDScript, AI-assisted software development and a Python verification harness, supported by [Cairn](https://github.com/maxfelker/cairn) and [Ponytail](https://github.com/maxfelker/ponytail).

**Current status:** Active development preview. The source is available, but a packaged public release and independent educational validation remain outstanding.

[Project brief](docs/PROJECT_BRIEF.md) · [Roadmap](https://github.com/02perstack/under-new-management/milestones) · [Verification](https://github.com/02perstack/under-new-management/actions) · [Technical documentation](docs/README.md)

## Contribute

Players, industry professionals, educators, translators and developers are welcome.

Share your experience, challenge the assumptions and help make practical management knowledge more accessible.

[Contribution guide](CONTRIBUTING.md) · [Code of conduct](CODE_OF_CONDUCT.md) · [Security](SECURITY.md) · [Submit feedback](https://github.com/02perstack/under-new-management/issues/new/choose) · [Creator's portfolio](https://github.com/NathanTaylorOps)

Licensed under [MIT](LICENSE). See [third-party notices](THIRD_PARTY_NOTICES.md).

---

**Better decisions. Safer workplaces. Shared knowledge.**
