# Under New Management: A Matter of Process — repository guide

Start with the [main README](../README.md) for the project, source preview and first experiment.

## Find the right information

| Audience | Starting point |
| --- | --- |
| Players | [Launch guide](LAUNCH_GUIDE.md), [support guide](SUPPORT_GUIDE.md) |
| Educators | [Workshop pack](../Training/Workshop.md), [industry workshops](../Training/Industry-Workshops.md) |
| Contributors | [Contribution guide](../CONTRIBUTING.md), [live issues](https://github.com/02perstack/under-new-management/issues) |
| Developers and agents | [Development entry point](../CLAUDE.md), [harness](../harness/README.md) |
| Reviewers | [Review policy](REVIEW_POLICY.md), [CI](https://github.com/02perstack/under-new-management/actions), [release checklist](V1_RELEASE_CHECKLIST.md), [known limitations](KNOWN_LIMITATIONS.md) |

## Document index and status

**Current** means it describes `main` and is meant to be kept true. **Planning** and **research** are proposals or snapshots, never approved scope. **Historical** is kept for background only.

### Current

| Document | What it holds |
| --- | --- |
| [LAUNCH_GUIDE.md](LAUNCH_GUIDE.md) | How a player installs and starts the Windows or web build |
| [SUPPORT_GUIDE.md](SUPPORT_GUIDE.md) | Common problems with saves, settings, the browser and language |
| [DEPLOY.md](DEPLOY.md) | How to build the Windows and web packages and test them |
| [KNOWN_LIMITATIONS.md](KNOWN_LIMITATIONS.md) | What is not verified or not finished (its requirement counts can lag the ledger) |
| [V1_RELEASE_CHECKLIST.md](V1_RELEASE_CHECKLIST.md) | Person checks and release gates; no gate is verified yet |
| [RELEASE_NOTES.md](RELEASE_NOTES.md) | What is in the current source build |
| [CLASSROOM.md](CLASSROOM.md) | SCORM 1.2 package and class market host, with what each exposes |
| [SELF_HOSTING.md](SELF_HOSTING.md) | For training providers: serve the browser edition, keep learner saves centrally, rosters, backups, privacy duties |
| [INTRO_SESSION.md](INTRO_SESSION.md) | 75-minute introductory session for an instructor: preparation, plan, fallback, debrief and record sheets (draft) |
| [TRAINING.md](TRAINING.md) | What a trainer can use today, what is draft and what is planned |
| [ROADMAP.md](ROADMAP.md) | Where the game is going |
| [ROLE_DAYS.md](ROLE_DAYS.md) | The role-day framework, 40 roles as data (10 original, 30 drafts; the production operator's day is playable) |
| [REVIEW_POLICY.md](REVIEW_POLICY.md) | What "reviewed" means and who reviews each kind of content |
| [METHOD_MODULES.md](METHOD_MODULES.md) | How a method module is written |
| [PASS_MARKS.md](PASS_MARKS.md) | Pass marks for each assessment and why they were chosen (draft) |
| [THIRD_PARTY_ASSETS.md](THIRD_PARTY_ASSETS.md) | File-by-file licence and source map for fonts, pictures and sounds |
| [SECURITY_REVIEW_MARKET.md](SECURITY_REVIEW_MARKET.md) | AI-assisted security self-assessment of the class market server (not independent) |
| [PERFORMANCE.md](PERFORMANCE.md) | Release-build timings on one machine and what is left |
| [BENCHMARK_TASKS.md](BENCHMARK_TASKS.md) | Blank worksheet for the hands-on benchmark against the three approved games (#39) |
| [ACCESSIBILITY.md](ACCESSIBILITY.md) | Tested accessibility features and gaps |
| [PASS_MARKS.md](PASS_MARKS.md) | Draft pass marks per assessment, for the owner to accept or change (#1016) |
| [METHOD_MODULES.md](METHOD_MODULES.md) | How method modules are built and marked; every module is a draft |
| [TECHNICAL.md](TECHNICAL.md) | Overview for technical reviewers: code size, tests, CI and how the project is built |
| [SECURITY_REVIEW_MARKET.md](SECURITY_REVIEW_MARKET.md) | Project-internal security review of the class market host (not independent) |
| [PRIVACY.md](PRIVACY.md) | What the game stores and what the classroom features carry |
| [../CHANGELOG.md](../CHANGELOG.md) | Merged changes grouped by theme |
| [../SECURITY.md](../SECURITY.md) | How to report a security problem |

### Planning

| Document | What it holds |
| --- | --- |
| [planning/player-fun-and-safety-proposals.md](planning/player-fun-and-safety-proposals.md) | PF proposals from the 14 December review, with their issue status; research notes in [player-fun-research](planning/player-fun-research/README.md) |
| [planning/road-to-release.md](planning/road-to-release.md) | 10 December release plan; its items became issues #1014–#1047 |
| [planning/code-review.md](planning/code-review.md) | 10 December code review; its findings became issues #1024–#1034 and #1043 |
| [planning/college-level-standard.md](planning/college-level-standard.md), [method-tiers.md](planning/method-tiers.md), [methods-catalogue.md](planning/methods-catalogue.md) | The method standard and the 391 methods behind the method issues |
| [planning/language-research.md](planning/language-research.md) | Which languages to add, behind issues #999–#1013, #1061 and #1062 |
| [planning/cairn-expansion](planning/cairn-expansion/README.md) | Proposed epics and shared architecture; not approved scope |
| [BACKLOG.md](BACKLOG.md) | Early development task list; GitHub issues are the live backlog |

### Research and programme records

| Document | What it holds |
| --- | --- |
| [research/implementation-readiness](research/implementation-readiness/README.md) | Dated research handover and support tools; snapshots, not tasks |
| [demand](demand/README.md) | Interview protocol, consent note and empty evidence templates for demand discovery (#262) |
| [investment](investment/README.md) | Blank registers for real development cost, forecast and continue or pause decisions (#261) |
| [programme](programme/README.md) | Dated reconciliation of audit findings, decisions and scope (5 December 2026) |

### Historical

| Document | What it holds |
| --- | --- |
| [PROJECT_BRIEF.md](PROJECT_BRIEF.md) | The original design brief and naming history (5 December 2026); later decisions supersede it |
| [archive](archive/RELEASE_NOTES_BUILDS10-17.md) | Old release notes, design and implementation backlogs, playtest checklist, build handover notes |
| [../harness/recovered](../harness/README.md) | Original roadmap and specifications, preserved unedited |
| [local integration notes](../harness/local-integration-notes.md), [acceptance batch notes](../harness/acceptance-batch-notes.md) | Old integration notes |

## IDs you will meet

Issues, docs and code comments use short IDs to trace work. They are bookkeeping, not product names.

| Prefix | Meaning |
|---|---|
| `#123` | A GitHub issue or pull request |
| `HC-`, `HF-`, `PX-`, `ACC-`, `HAR-` | Rows in the implementation ledger `harness/requirements.json` (core requirements, human factors, player experience, acceptance checks, harness) |
| `AUD-`, `MF-`, `WIM-` | Findings from earlier audits and research, kept in `docs/programme`, `docs/research` and `docs/archive` |
| `MA`, `SA`, `QU`, `SU`, `PE`, `DA`, `HP` plus a number | A method in the methods catalogue (maintenance, safety, quality, supply, people, data, human performance) |
| `US`, `CA`, `AU` plus a number | A regional compliance method (United States, Canada, Australia) |
| Review tier 1, 2, 3 | Review classes in [REVIEW_POLICY.md](REVIEW_POLICY.md): mechanics, legal and safety, other languages |
| Module size A, B, C | How large a method module is (labels `tier-a/b/c`); unrelated to review tiers |

## Where things are

| Folder | Holds |
|---|---|
| `game/main.gd` | The running game. `main.tscn` in the project root starts it. |
| `game/sim` | Rules and state: orders, people, money, stock, vehicles, site layout rules, scenarios, saves. Nothing here imports a screen, except text lookups in `game/ui/localization.gd`. |
| `game/ui` | Screens, HUD, dialogs, localisation and theme. |
| `game/planner` | Site designer and scenario editor screens. |
| `game/render` | Floor, crew and machine drawing. |
| `game/audio` | Sound and music. |
| `tests` | Godot test suites, one per file. |
| `harness` | Verification, evidence and release tools. |
| `Art`, `Audio`, `Catalogue` | Visual/audio assets and equipment data. |
| `Training` | Workshop materials, learning cases and scenarios. |
| `docs` | Public guides, dated programme reconciliation, research and planning proposals. `docs/archive` keeps historical release notes and status files. |

Requirements, acceptance plans and review records may name a file alone, such as `simulation.gd`. The harness
finds it in these folders, so script names must stay unique.

## Code conventions

- **No warnings.** Every script loads without a warning under Godot's default warning settings. Integer division is
  intended throughout (minutes, tiles, counts), so that one warning is switched off in `project.godot`.
- **Declared return types** on functions, `-> void` when nothing is returned.
- **Simulation first.** `game/sim` never imports a screen; only text comes from `game/ui/localization.gd`.
  `harness/tests/test_layout.py` enforces this.
- **Shared pieces rather than copies:** `game/ui/desk_page.gd` for the management desks,
  `game/planner/scenario_editor_dialog.gd` for the scenario editors, `game/ui/dialog_fit.gd` for short dialogs and
  `game/ui/nodes.gd` for clearing containers.
- **Imports at the top** of each file as named constants. A `load()` inside a function is kept only where a top-level
  preload would close an import cycle (shipping, experiment, room abilities) or where a desk is deliberately loaded
  on first use (main.gd).
- **Tests** extend `tests/test_case.gd` for the shared `check()`, `failures` and `checks`, and print their own PASS line.
- **No work per frame that only changes per tick:** `main.gd` takes alert and sound snapshots only when a tick is due
  and rebuilds its music and soundscape readings only when the clock or camera changes.
- **Named colours:** theme colours come from `game/ui/ui_theme.gd`; colours a drawing file repeats are named at its top.

## Development information

[Development entry point](../CLAUDE.md) defines authority and selective retrieval. [Programme reconciliation](programme/README.md) is a dated audit overlay; [research handover](research/implementation-readiness/README.md) preserves historical snapshots and support tools; [planning proposals](planning/cairn-expansion/README.md) are not approved release scope. Do not rename runtime paths without checking Godot and harness dependencies.
