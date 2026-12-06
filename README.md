# Under New Management: A Matter of Process

**Experience is expensive. This isn't.**

An open-source industrial management game and practical training simulator. Build a factory, develop its people and discover the consequences of your decisions.

[![Source verification](https://github.com/02perstack/under-new-management/actions/workflows/harness.yml/badge.svg?branch=main)](https://github.com/02perstack/under-new-management/actions/workflows/harness.yml)
[![Godot 4.7.2](https://img.shields.io/badge/Godot-4.7.2-478cbf?logo=godotengine&logoColor=white)](https://godotengine.org/download/archive/4.7.2-stable/)
[![Licence: MIT](https://img.shields.io/badge/License-MIT-blue)](LICENSE)
[![Status: in development](https://img.shields.io/badge/status-in%20development-lightgrey)](docs/KNOWN_LIMITATIONS.md)

![Actual gameplay: heavy fabrication workshop with crew, machines and material handling](docs/media/heavy-fabrication.gif)

[Play from source](#play-from-source) · [What you can learn](#what-you-can-learn) · [Workplaces](#explore-the-workplaces) · [Educators](#for-educators) · [Development](#development-and-evidence) · [Contribute](#contribute)

> **Development preview — formerly Work in Motion.** The source is open under the MIT licence. The game is intended to be free to access when released. No packaged public release has been published yet; independent educational, platform and release acceptance remain outstanding.

## Why this exists

Management is an expensive thing to learn by getting it wrong. Unfortunately, the people who pay for those mistakes are not always the people making the decisions.

- Would buying another machine actually increase production, or just move the bottleneck?
- Could a different factory layout improve flow and reduce unnecessary movement?
- What happens when your most experienced employee spends time training someone instead of producing?
- Can a profitable order still leave the business short of cash?

**Under New Management** gives players somewhere to explore these questions without putting a real business, its resources or its people at risk.

The project grew from practical experience in trades, Defence shipbuilding, construction, manufacturing and business management. Its aim is to make the relationships between people, processes, equipment, quality, safety, delivery and money visible, understandable and open to challenge.

A game for people who enjoy building businesses, and a learning environment for people who want to understand how businesses work.

## A different way to experiment

The **Ghost** comparison is at the heart of the game. Make a copy of your factory, change a decision, and compare both timelines over the same simulated shift.

| Observe | Predict and intervene | Compare and explain |
| --- | --- | --- |
| Inspect queues, orders, resource availability and commitments. | Change a layout, allocation, operating rule or priority. | Compare delivery, lateness, travel and cash with the untouched baseline. |

A manager can appear to improve one metric while making the wider operation worse. Ghost makes those trade-offs inspectable. It supports repeatable, deterministic comparisons within the model; it does not prove real-world causation or predict a particular workplace without calibration and validation.

## Explore the workplaces

These captures show actual game environments, not promotional renderings. Four showcase workplaces are included in **New game → Workshop scenarios**.

| Heavy fabrication | Electronics assembly |
| --- | --- |
| ![Heavy fabrication hall with steel yard, weld bay crane and tool crib](docs/media/heavy-fabrication-overview.png) | ![Electronics assembly floor with kitting, pick-and-place and quality control stations](docs/media/electronics-assembly.gif) |
| Fabrication equipment, material handling, maintenance and yard operations. | ESD cleanroom, component kitting and quality control. |

| Food packaging | Distribution centre |
| --- | --- |
| ![Food packaging line with washer, drying rack and leak-test station](docs/media/food-packaging.gif) | ![Distribution centre with inbound docks, racks and handling vehicles](docs/media/distribution-centre.gif) |
| Paced packaging, washing, drying and leak testing. | Receiving, storage, picking and dispatch. |

## What you can learn

The current source preview connects operating decisions that are often taught separately. It includes the following systems and learning opportunities; individual requirements still have different verification and acceptance status.

| Discipline | Explore in the simulator |
| --- | --- |
| Factory design and industrial engineering | Place and relocate equipment, configure a workplace, examine routes, access and movement. |
| Production and operations | Manage orders, queues, capacity, priorities and work in progress. |
| Supply chain and logistics | Receive stock, manage material availability and lead times, allocate handling resources and follow shipments. |
| People and leadership | Hire, train, cross-train, coach, delegate and manage qualifications, breaks and competing workforce demands. |
| Commercial and financial management | Evaluate quotes, cash commitments, unpaid invoices, expansion and capital choices. A double-entry ledger foundation is implemented; further accrual, inventory valuation and financial-statement work remains open. |
| Quality, maintenance and safety | Explore inspection, containment, equipment servicing and simulated operating hazards or safety holds. |
| Continuous improvement | Predict, run and compare an intervention; investigate causes rather than chase isolated utilisation metrics. |
| Business progression | Choose starting conditions, work through campaign commitments and fund growth. |
| Simulation and analysis | Design custom JSON scenarios, run paired stress trials and export HTML, CSV and JSON evidence. |

### Management methodologies and professional learning

The project is developing distinct, practical exercises around recognised management approaches, with the intention that each method teaches its actual decision-making mechanisms rather than awarding generic productivity bonuses.

The newly merged [changeover practice](https://github.com/02perstack/under-new-management/pull/269) lets learners compare authored preparation choices, modelled setup and finish times, machine occupancy and external-person minutes, then reflect on their decision. It is an initial workshop exercise, **not** the completed live-production SMED implementation or validated learning assessment.

| Development area | Methods and capabilities in the active roadmap |
| --- | --- |
| Structured problem solving | DMAIC, A3, 8D, Kaizen, PDCA |
| Flow and production systems | Theory of Constraints, Value Stream Mapping, SMED, Heijunka, Kanban |
| Stable, reliable operations | 5S, Poka-yoke, TPM, SPC, standard work |
| Management and strategy | Gemba, Hoshin Kanri, supervisory leadership, executive decisions and industrial risk management |

See [method learning and concept navigation](https://github.com/02perstack/under-new-management/issues/248), [structured problem solving](https://github.com/02perstack/under-new-management/issues/249), [flow improvement](https://github.com/02perstack/under-new-management/issues/250) and [stable operations](https://github.com/02perstack/under-new-management/issues/251). The wider roadmap includes professional role-based management, multi-site operations, market competition, training-provider capabilities and additional manufacturing sectors. These are tracked development objectives, not a promise of first-release availability.

## Practical education should be accessible

A first-time supervisor, small manufacturer, vocational student or educator should be able to explore good management principles without first paying for an expensive course or commercial simulation package.

The intention is to make practical learning available across languages, industries and countries, particularly where formal management training and relevant workplace improvement resources are difficult to access.

- **Free access:** the game is intended to be free to use; its source is already openly available.
- **Local relevance:** educators and practitioners can help shape examples around the industries, working conditions and resources familiar to their learners.
- **Language access:** English and a pilot Spanish interface are present; broader translation coverage and competent native-language review are development goals.
- **Practical distribution:** browser and Windows build paths exist; affordable hardware, bandwidth and offline-access requirements need further testing and development.

No country, industry or generation of workers has all the answers. Learning should go both ways.

**Better decisions. Safer workplaces. Shared knowledge.**

## For educators

The [workshop pack](Training/Workshop.md) provides a 35-minute facilitated learning structure: brief, predict, run, debrief and transfer, with more than a dozen ready-made cases. Explore [industry workshops](Training/Industry-Workshops.md), [leadership cases](Training/Leadership-Cases.md) and [paired comparisons](Training/Case-Pairs.md).

Custom scenarios can be imported through **Business → Workplace scenario import**. Use fictional or authorised, sanitised inputs. Do not publish confidential workplace information or learner records.

This is intended as a learning and discussion aid, not accredited instruction, safety certification, a substitute for workplace risk assessment or a validated forecast of a real business. Independent [learning-transfer assessment](https://github.com/02perstack/under-new-management/issues/33), [professional simulation evidence](https://github.com/02perstack/under-new-management/issues/208) and [safety-management development](https://github.com/02perstack/under-new-management/issues/199) remain separate work.

## Play from source

1. Install [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/).
2. Clone the repository:

   ```bash
   git clone https://github.com/02perstack/under-new-management.git
   cd under-new-management
   ```

3. Import `project.godot` in Godot and press **F5**.
4. Start with **New game → Guided First Shift** or try the experiment below.

See the [build and deployment guide](docs/DEPLOY.md) for local Windows and browser exports, and [GitHub Releases](https://github.com/02perstack/under-new-management/releases) for future approved packages.

### Your first experiment: Two Loads, One Dock

1. Choose **New game → Workshop scenarios → Two Loads, One Dock**.
2. While paused, choose **Fork baseline**.
3. Select the teal assembly station and **Relocate** it closer to receiving and cutting. Relocation costs $100; keep the front service tile accessible.
4. Run at 4× or 12× speed. Compare deliveries, late deliveries, travel and cash with the baseline.
5. Restart from the same conditions and test a different intervention: another assembly station, a work-in-progress limit, dispatch priorities or cross-training.

Before running, predict what will change and why. Afterward, explain the outcome, the trade-offs and what evidence would change your mind.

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

Floor keys can be remapped under **Settings → Controls**. The **Field guide** explains operating assumptions.

</details>

## Accessibility and support

The preview includes remapping, large text, reduced motion, captions and pilot Spanish localisation. Keyboard and mouse are the current approved V1 input scope. Gamepad support is experimental; physical-device, screen-reader, native-language and minimum-hardware acceptance remain outstanding.

See the [launch guide](docs/LAUNCH_GUIDE.md), [support guide](docs/SUPPORT_GUIDE.md) and [known limitations](docs/KNOWN_LIMITATIONS.md). Back up saves before testing development revisions. The existing custom Windows save directory and technical package identifiers are retained for compatibility.

## Development and evidence

Built with Godot/GDScript and a Python verification harness. The project uses AI-assisted development, [Cairn](https://github.com/maxfelker/cairn) for shared issue-based delivery and [Ponytail](https://github.com/maxfelker/ponytail) for proportionate implementation. The goal is a maintainable product, not simply a large codebase.

| Resource | Purpose |
| --- | --- |
| [Project brief](docs/PROJECT_BRIEF.md) | Product intent and design principles |
| [Native GitHub issues](https://github.com/02perstack/under-new-management/issues) | Current scope, decisions and delivery work |
| [Repository guide](docs/README.md) | Architecture and navigation |
| [Contribution guide](CONTRIBUTING.md) · [Agent entry point](CLAUDE.md) | Development authority and bounded work |
| [Harness](harness/README.md) · [CI](https://github.com/02perstack/under-new-management/actions) | Reproducible source verification |
| [Release checklist](docs/V1_RELEASE_CHECKLIST.md) · [Known limitations](docs/KNOWN_LIMITATIONS.md) | Outstanding product and human acceptance |

With Python 3.11+ and Godot 4.7.2 on PATH (or `GODOT_BIN` configured):

```bash
python -m harness trace
python -m harness verify
```

The harness uses isolated profiles. Recent development added live Cairn context retrieval support, requirement-based focused test selection and machine-readable financial, supply-chain and methodology references ([PR #268](https://github.com/02perstack/under-new-management/pull/268)). Reference arithmetic, automated source verification, exact-package acceptance and human learning evidence are distinct.

## Contribute

Players, manufacturing professionals, educators, safety specialists, translators and developers are welcome. In particular, we want to hear from people who teach or work where practical management training is hard to access: what would be useful, what assumptions do not fit your workplace, and what barriers would prevent you from using the simulator?

Read the [contribution guide](CONTRIBUTING.md), search [existing issues](https://github.com/02perstack/under-new-management/issues), and report reproducible problems using the [bug form](https://github.com/02perstack/under-new-management/issues/new/choose). Review attachments for personal and confidential information before sharing.

## Licence

The source is available under the [MIT licence](LICENSE). Godot and bundled third-party assets retain their applicable licences; see [third-party notices](THIRD_PARTY_NOTICES.md). No professional accreditation, endorsement or proven educational outcome is implied.
