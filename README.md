# Work in Motion

**An open-source industrial management game and practical learning simulator.**

**Experience is expensive. This isn't.**

Build a factory. Develop its people. Test your decisions.

[![Source verification](https://github.com/02perstack/work-in-motion-/actions/workflows/harness.yml/badge.svg?branch=main)](https://github.com/02perstack/work-in-motion-/actions/workflows/harness.yml)
[![Godot 4.7.2](https://img.shields.io/badge/Godot-4.7.2-478cbf?logo=godotengine&logoColor=white)](https://godotengine.org/download/archive/4.7.2-stable/)
[![Licence: MIT](https://img.shields.io/badge/License-MIT-blue)](LICENSE)
[![Status: in development](https://img.shields.io/badge/status-in%20development-lightgrey)](docs/KNOWN_LIMITATIONS.md)

![Heavy fabrication workshop: workers and forklifts move materials between industrial machines](docs/media/heavy-fabrication.gif)

[Play from source](#play-from-source) · [Explore the workplaces](#explore-the-workplaces) · [For educators](#for-educators) · [Development & evidence](#development-and-evidence) · [Contribute](#contribute)

> **Development preview.** The source is available under the MIT licence. No packaged public release has been published yet. Automated verification does not establish release readiness, industrial accuracy or educational effectiveness.

## Why this exists

Management is an expensive thing to learn by getting it wrong. Unfortunately, the people who pay for those mistakes are not always the people making the decisions.

Would buying another machine actually increase production? Could a better layout improve both safety and efficiency? What happens when your most experienced employee spends time training someone instead of producing?

Work in Motion creates a place to explore those questions without putting a real business, its resources or its people at risk. Build and operate a workshop, lead a crew, fulfil orders and investigate the consequences of the decisions you make.

The project grew out of practical experience across trades, Defence shipbuilding, construction, manufacturing and business management. Its purpose is to make management concepts tangible, connected and open to challenge, whether you are a factory-game enthusiast or learning to lead your first team.

## Practical education should be accessible

The aim is a free, open-source game that people can use to explore management and workplace improvement regardless of their ability to pay for formal courses or commercial simulation software.

For a first-time supervisor, a small manufacturer, a vocational student or an educator with limited resources, a repeatable simulation could provide a useful starting point for discussion and practical experimentation. It can make abstract concepts visible: a growing queue, a missed commitment, an unavailable worker, an inventory shortage or an unexpected cash constraint.

The ambition is to support more languages, locally relevant scenarios and accessible distribution, including practical use on affordable hardware. Those are development goals, not promises that every region, device or language is already supported.

No country, industry or generation of workers has all the answers. The project welcomes knowledge from local practitioners, trainers and communities. Better workplaces are a shared objective, and learning should go both ways.

**Better decisions. Safer workplaces. Shared knowledge.**

## A different way to experiment

**Ghost** is the central comparison mechanic. Fork your factory at a point in time, change a decision and compare the altered operation with its untouched baseline over the same shift.

| Observe | Decide | Compare |
| --- | --- | --- |
| Investigate an order, queue, constraint or operating problem. | Change a layout, resource allocation, priority or policy. | Examine deliveries, lateness, travel and cash against the baseline. |

The model is deterministic and its assumptions are illustrative. A comparison can reveal consequences **within the model**, not establish real-world causation or predict a particular factory's performance without appropriate calibration and validation.

## Current capabilities

| Operating area | Available in the source preview |
| --- | --- |
| Factory design | Place, relocate and service machines; draw belts and marked aisles; observe crew routes. |
| Production and logistics | Manage orders, materials, kits, stock, lead times, dispatch and transit. |
| People and leadership | Hire, train, cross-train, coach and schedule breaks for workers with individual qualifications. |
| Commercial management | Fund expansion, monitor cash, follow order commitments and unpaid invoices. |
| Quality and maintenance | Contain quality failures and service equipment. |
| Business progression | Choose starting conditions and difficulty, meet campaign commitments and fund growth. |
| Experiments and reporting | Fork Ghost baselines, run paired stress trials, export HTML, CSV and JSON comparisons. |
| Workplace modelling | Configure a site layout, entries, routes, roster, process times and disruptions; exchange JSON scenarios. |

These are source-preview capabilities, not a declaration that every associated requirement has passed acceptance. For planned capabilities and their current scope, see [GitHub issues](https://github.com/02perstack/work-in-motion-/issues) and the [project brief](docs/PROJECT_BRIEF.md).

## What makes the project distinctive

The ambition extends beyond placing machines or maximising output. The factory, its people, its commercial commitments and its physical constraints form an interconnected system.

- **Compare decisions rather than guess.** Ghost experiments let players test an intervention against the same starting conditions.
- **Understand trade-offs.** Training takes time, stock ties up cash, machine placement changes travel, and output is not the same as customer delivery.
- **Learn through operating mechanisms.** Improvement methods are intended to work through their underlying causes, not through arbitrary productivity bonuses.
- **Adapt the learning environment.** Custom scenarios, paired experiments and exported reports support repeatable discussion and locally relevant examples.
- **Make the evidence inspectable.** Open source, revision-linked CI, requirements and reference checks make the development process available for review.

### What you can explore

| Management challenge | Example in the simulator |
| --- | --- |
| Production flow and bottlenecks | Compare a relocated station, another machine or a changed work-in-progress limit. |
| Workforce capability | Explore cross-training, mentoring-related capacity choices and qualification requirements. |
| Resource and inventory management | Examine material shortages, lead times and handling constraints. |
| Commercial decision-making | Discuss cash commitments, delivery obligations and the cost of expansion. |
| Quality and maintenance | Investigate containment of quality failures and equipment servicing. |
| Layout and workplace risk | Discuss movement, access and layout trade-offs using simulated workplaces; real safety decisions require competent local assessment. |
| Evidence-based improvement | Predict, compare, explain results and reflect on how a lesson might transfer to another operation. |

Further structured management-method exercises, safety-management capabilities, professional simulation validation and wider training-provider features are tracked in the existing [methodology issues](https://github.com/02perstack/work-in-motion-/issues/248), [safety-management epic](https://github.com/02perstack/work-in-motion-/issues/199) and [simulation-evidence epic](https://github.com/02perstack/work-in-motion-/issues/208). They are development scope, not a claim that all these exercises have been implemented or independently validated.

## Explore the workplaces

Four showcase environments are included in the source (**New game → Workshop scenarios**).

| Heavy fabrication | Electronics assembly |
| --- | --- |
| ![L-shaped heavy fabrication hall with steel yard, weld bay crane and tool crib](docs/media/heavy-fabrication-overview.png) | ![Electronics assembly floor with pick-and-place, soldering and quality control stations](docs/media/electronics-assembly.gif) |
| Fabrication equipment, material handling, maintenance and yard operations. | ESD cleanroom, component kitting and quality control. |

| Food packaging | Distribution centre |
| --- | --- |
| ![Food packaging line with washer, drying rack and leak-test station](docs/media/food-packaging.gif) | ![Distribution centre with inbound docks, racks and handling vehicles](docs/media/distribution-centre.gif) |
| Paced packaging, washing, drying and leak testing. | Receiving, storage, picking and dispatch. |

## Play from source

1. Install [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/).
2. Clone the repository:
   ```bash
   git clone https://github.com/02perstack/work-in-motion-.git
   cd work-in-motion-
   ```
3. Import `project.godot` in Godot and press **F5**.
4. Start with **New game → Guided First Shift**, or try the experiment below.

For local Windows and browser exports, see the [build and deployment guide](docs/DEPLOY.md). Check [GitHub Releases](https://github.com/02perstack/work-in-motion-/releases) for any future approved package.

### Your first experiment: Two Loads, One Dock

1. Select **New game → Workshop scenarios → Two Loads, One Dock**.
2. While paused, choose **Fork baseline**.
3. Select the teal assembly station, choose **Relocate**, and place it closer to receiving and cutting. Relocation costs $100; keep its front service tile accessible.
4. Run the shift at 4× or 12× speed. Inspect orders and compare deliveries, late deliveries, travel and cash with the baseline.
5. Restart from the same initial conditions and try a different intervention: another assembly station, a WIP limit, dispatch priorities or cross-training.

Before running each experiment, predict what will change and why. Afterward, explain the outcome and the trade-offs rather than simply choosing the highest score.

<details>
<summary>Keyboard and mouse controls</summary>

| Key | Action |
| --- | --- |
| Space | Run or pause |
| Arrow keys / mouse wheel | Pan / zoom |
| Home | Reset the view |
| Q / E | Rotate the camera |
| F | Walk the floor as the owner |
| V | Show routes |
| R | Rotate the item being placed |
| Esc | Cancel placement |

Floor keys can be remapped in **Settings → Controls**. The in-game **Field guide** explains operating assumptions.

</details>

## For educators

The [workshop pack](Training/Workshop.md) provides a 35-minute session structure — brief, predict, run, debrief and transfer — and more than a dozen ready-made cases.

- [Industry workshops](Training/Industry-Workshops.md)
- [Leadership cases](Training/Leadership-Cases.md)
- [Paired comparison cases](Training/Case-Pairs.md)
- [Independent learning-transfer work](https://github.com/02perstack/work-in-motion-/issues/33)

Custom scenario JSON can be imported using **Business → Workplace scenario import**. Use fictional or authorised, sanitised data; do not publish confidential workplace layouts or learner records.

Work in Motion is a learning and discussion aid. It is not a substitute for accredited instruction, a workplace risk assessment, engineering validation or local regulatory requirements.

## Accessibility and localisation

The current preview includes keyboard and mouse controls, remapping, large text, reduced motion, captions, English and a pilot Spanish interface. Gamepad support is experimental. Physical-device, screen-reader and native-language review remain outstanding.

Broader language access and practical distribution on affordable hardware are goals, not completed capabilities. See [known limitations](docs/KNOWN_LIMITATIONS.md) and [language-pack development](https://github.com/02perstack/work-in-motion-/issues/154).

## Development and evidence

The project uses Godot/GDScript and a Python verification harness. Development is organised through native GitHub issues and [Cairn](https://github.com/maxfelker/cairn), with [Ponytail](https://github.com/maxfelker/ponytail) as a guide to proportionate implementation.

| Start here | Purpose |
| --- | --- |
| [Project brief](docs/PROJECT_BRIEF.md) | Product direction and design principles |
| [Issues](https://github.com/02perstack/work-in-motion-/issues) | Current delivery scope and decisions |
| [Repository guide](docs/README.md) | Source layout and technical navigation |
| [Contribution guide](CONTRIBUTING.md) | Development and verification workflow |
| [Agent entry point](CLAUDE.md) | Authoritative context and bounded implementation |
| [Verification harness](harness/README.md) | Test execution and evidence |
| [CI results](https://github.com/02perstack/work-in-motion-/actions) | Revision-specific automated results |
| [Release checklist](docs/V1_RELEASE_CHECKLIST.md) | Outstanding release and human acceptance gates |
| [Known limitations](docs/KNOWN_LIMITATIONS.md) | Current and historical limitations, distinguished by evidence |

With Python 3.11+ and Godot 4.7.2 on PATH (or `GODOT_BIN` set), run:

```bash
python -m harness trace
python -m harness verify
```

Tests run in isolated profiles. Passing reference arithmetic and automated source tests are separate from exact-package, platform, human and educational acceptance. Historical plans are not authorised scope.

## Contribute

Feedback is welcome from players, operations professionals, educators, safety specialists, translators and developers. In particular, we would like to hear from people who teach or work in environments where practical management training is difficult to access: which examples would be useful, which assumptions do not fit your workplace, and what barriers would prevent you from using the game?

Start with the [contribution guide](CONTRIBUTING.md) and search [existing issues](https://github.com/02perstack/work-in-motion-/issues) before proposing work. For a bug, use the [issue form](https://github.com/02perstack/work-in-motion-/issues/new/choose) and include a build label, platform and reproducible steps. Review attachments for confidential or personal information before sharing.

The [support guide](docs/SUPPORT_GUIDE.md) and [launch guide](docs/LAUNCH_GUIDE.md) cover troubleshooting, portable saves and local builds. Windows saves retain the legacy folder name for compatibility; browser saves remain local to the site. Back up important saves before testing development changes.

## Licence

The project's source is available under the [MIT licence](LICENSE). Godot and bundled third-party assets retain their applicable licences; see [third-party notices](THIRD_PARTY_NOTICES.md).

The game is intended to be free to access when released. No public release, accreditation, endorsement or proven educational outcome is implied by this repository.
