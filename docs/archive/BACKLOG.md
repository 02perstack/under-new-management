# Under New Management development backlog

> **Archived 22 December 2026.** An early task list, kept for background and not updated. The live backlog is the [GitHub issues](https://github.com/02perstack/under-new-management/issues). Do not create tasks from this file.

Checks that need a person, such as playtests, owner art review, clean-machine runs, native-speaker review and publishing approval, are tracked in [V1_RELEASE_CHECKLIST.md](../V1_RELEASE_CHECKLIST.md). They are not backlog items.

- **Traceability:** IDs (PX, MF, HC, HF, AUD) point to rows in [`harness/requirements.json`](../../harness/requirements.json), which stays the status ledger. Close a task by setting its row to `implemented` and naming the test.
- **Definition of done:** the behaviour works in the game, and one Godot suite covers it and passes under `python -m harness verify`.
- **History:** the earlier design, implementation, play-experience and manufacturing backlogs are in [this folder](README.md). Use them for background only. Current issue scope, recorded owner decisions, source and requirement/evidence ledgers take precedence. See [development entry point](../../CLAUDE.md).

Tasks are listed in priority order within each section. Do section 1 first: the rest build on it.

## 1. Engineering foundations

These come from the [refactor audit (issue #1)](https://github.com/02perstack/under-new-management/issues/1). Each one makes later features cheaper and removes a known defect.

| # | Task | Done when |
|---|---|---|
| E4 | **Narrow the `main.gd` surface.** UI panels no longer write `model.s` (guarded by `test_layout.py`). Remaining: one panel at a time, pass `model` plus `refresh`/`set_status` callables instead of `main`. | Panels under `game/ui` take `model` and callables, not `main`. |

## 2. Finish partly built features

| ID | Remaining work |
|---|---|
| PX-033 | Atomic partial blueprints: duplicate a selected sub-layout elsewhere, rotate its compatible links, preview conflicts, and undo the whole paste in one step. Only whole-factory blueprints on an empty floor are atomic today. |
| PX-034, HF-23 | Placement and removal impact preview: footprint, cost, connectivity, access and affected work, matching the committed result. Make direct-drag Build mouse-complete. |
| HC-16, HF-14 | Wire manual-handling and truck/crane checks to live floor equipment. Give each equipment type its own footprint, load compatibility, access and timing, and reserve pickup and destination. Test: one forklift can't load a truck while replenishing a line, and a cart serves where a forklift can't turn. |
| HC-14, HC-15 | One journey that releases old and new BOM revisions together, uses an alternate capability, then packs, loads, split-ships and gets paid. |
| HC-05, HC-03 | Overnight run with equipment and stock custody, lead actions and owner override. Optional: an owner avatar that walks the floor. |
| HF-20 | Ramps, yard areas, persistent underlay calibration, and plan view matching isometric geometry. |

## 3. Automate acceptance journeys

These features probably exist but have no end-to-end test. Each task is one scripted Godot suite that runs the acceptance check from the ledger. When a step fails, add it as a bug at the top of section 2.

| Suite | Covers | Journey |
|---|---|---|
| Rush Order showcase | PX-001, PX-005, PX-010, PX-070, HC-28 | Campaign map → brief → floor → results → replay. Both promises match at every step. Trace one batch from receiving to dispatch. The replay keeps the earlier result. |
| Workspaces | PX-015, PX-016, PX-017, PX-018, PX-019, HC-31 | Live, Build and Review layouts keep context when switching. Business is grouped by intent. The campaign map is selectable by mouse and keyboard. Library search. Continue shows save metadata and backup status. |
| Build and Sandbox | HC-10–13, HC-24, HC-44, PX-009, PX-031, PX-032, PX-035, PX-037–039, HF-21, HF-24, AUD-06 | Create a scaled floor from visible controls, place and edit a starter cell, cycle overlapping selections, draw a belt, inspect logistics on a link, compare two crossing designs, run a goal preset through save and reload, and see a service-clearance failure. |
| Campaign histories | HC-01, HC-02, HC-06–09, HC-35, PX-054, PX-055, AUD-09 | Script two different histories per origin. Assert different finale conditions, a visible unlock answering a constraint, recovery after the bridge, and two strategies compared against one shift ledger. |
| Accessibility combined (rest) | HC-30, AUD-08 | `accessibility_combined_tests.gd` already runs the keyboard loop with large text and reduced motion at 960 × 600 and checks clipping at both window extremes. Still to add: follow one batch at normal zoom, warnings understood with sound muted, and controller and touch walks where claimed. |
| Adaptive score | PX-089 | Title → plan → work → disruption → results changes cue. A long session doesn't repeat a short loop and respects the volume settings. |

## 4. Release engineering

Automatable parts of release. The person-run checks are in the V1 checklist.

| # | Task | ID |
|---|---|---|
| R1 | One script builds the versioned Windows ZIP, Web and source packages with checksum and manifest, and includes the launch, support, notices and licence files. CI runs it. | HC-41, AUD-12 |
| R3 | Smoke-test the Web export in CI with headless Chromium at the hosting subpath: boot, save, reload, import and export. | PX-097 |
| R4 | Packaged-build test: extract to a path with Unicode characters and spaces, launch headless, save, quit, resume and recover a backup. | PX-096, AUD-12 |
| R6 | Dense-site Build regression at several real window sizes, not only emulated ones. | PX-095 |

## 5. Repo housekeeping

| # | Task |
|---|---|
| H2 | Record archived backlog retirement/provenance through the actual acceptance-plan generator and schema ([#84](https://github.com/02perstack/under-new-management/issues/84)); the historical `source_files` reference is obsolete. Do not hand-edit generated output. |

## Recorded scope decisions and remaining work (5 December 2026)

The removed/unwired modules below are not a second backlog. Follow the existing native features, current requirements and recorded scope. A decision settles scope, not implementation or acceptance. Do not ask the owner to repeat answered questions.

| ID | Existing feature / bounded scope |
|---|---|
| HC-04 | [#27](https://github.com/02perstack/under-new-management/issues/27): full life events and fair consequences, approved in [#6](https://github.com/02perstack/under-new-management/issues/6#issuecomment-7394548960). |
| HC-19, HF-18 | [#28](https://github.com/02perstack/under-new-management/issues/28): unattended overnight run and morning report, with continuous custody and assignments. [Decision](https://github.com/02perstack/under-new-management/issues/6#issuecomment-7395879187). |
| HC-21 | [#29](https://github.com/02perstack/under-new-management/issues/29): configure built-in, author in-game and import trainer cases; shared validation. [Decision](https://github.com/02perstack/under-new-management/issues/6#issuecomment-7395879187). |
| HF-22 | [#18](https://github.com/02perstack/under-new-management/issues/18): hard zone/location/capacity limits; review exact area-template acceptance rather than inferring broader scope. [Decision](https://github.com/02perstack/under-new-management/issues/4#issuecomment-7394547538). |
| HF-30, MF-042 | [#30](https://github.com/02perstack/under-new-management/issues/30): structured improvement project lifecycle; method-specific mechanisms and assessment belong to their split features. [Decision](https://github.com/02perstack/under-new-management/issues/32#issuecomment-7443813749). Shared-clock acceptance still requires evidence. |
| MF-029 | [#23](https://github.com/02perstack/under-new-management/issues/23): V1 power-only outages. Compressed air, water and waste routes are outside the bounded V1 answer; reconcile the original requirement under [#78](https://github.com/02perstack/under-new-management/issues/78), without deleting it. [Decision](https://github.com/02perstack/under-new-management/issues/5#issuecomment-7395878541). |
| MF-035 | [#24](https://github.com/02perstack/under-new-management/issues/24): tooling, skills and material readiness; dated review and traceable old stock. [Decision](https://github.com/02perstack/under-new-management/issues/5#issuecomment-7394548273). |
| MF-039 | [#25](https://github.com/02perstack/under-new-management/issues/25): scripted and supplier-triggered recall in V1; quantity conservation and evidence. [Decision](https://github.com/02perstack/under-new-management/issues/5#issuecomment-7395878541). |
| MF-041 | [#26](https://github.com/02perstack/under-new-management/issues/26): waste, energy and labelled emissions assumptions in V1. [Decision](https://github.com/02perstack/under-new-management/issues/5#issuecomment-7395878541). |
| HC-33, HC-36 | [#7](https://github.com/02perstack/under-new-management/issues/7), [#249](https://github.com/02perstack/under-new-management/issues/249), [#250](https://github.com/02perstack/under-new-management/issues/250), [#251](https://github.com/02perstack/under-new-management/issues/251): 15 named methods plus Kanban and standard work, with actual mechanism, scenario and assessment. [Owner scope](https://github.com/02perstack/under-new-management/issues/7#issuecomment-7395879873). Role-specific and human transfer evidence remains open. |

Product-level restoration of networking, rivals and hosted saves is not blanket V1 approval. Exact release allocation and the historical machine-readable scope selectors still need reconciliation in #78. Preserve all unresolved requirements.

## Not in this backlog

These are person checks, research or approvals, kept in [V1_RELEASE_CHECKLIST.md](../V1_RELEASE_CHECKLIST.md): PX-002, PX-006, PX-021, PX-022, PX-024, PX-026, PX-080, PX-090–093, PX-100, HC-25, HC-26, HC-29, HC-34, HC-37–40, HC-42, HF-25 and HC-43. They become development work only when a check finds a defect. Those defects go at the top of section 2.

## Done 2026-12-03

- **Ghost methods suite:** new `ghost_methods_tests.gd` plays the Ghost method end to end in `main.tscn`. It compares three named plans against the Ghost from one minute without moving the live factory, then trials the chosen plan under a control case, supplier, staffing, Assembly and rush disturbances alone and combined. Each pair runs from its own copies, and the trials reproduce exactly. It adopts the plan through the confirm dialog with its minute, review minute, forecast and baseline, then plays to the review: the follow-up is recorded, shown in the shift report and kept through save and reload. It found no bugs. Transfer scoring was already proved in `workshop_guide_tests.gd`.
- **Accessibility combined (PX-083):** new `accessibility_combined_tests.gd` runs the keyboard-only core loop with 24-point menu text, large floor text and reduced motion at 960 × 600, and checks title, Live, Build and Review there and at 1920 × 1200 for controls outside the window or narrower than their text. It found five HUD buttons whose captions overflowed; `main.gd` `fit_button_text()` now shrinks such a caption (never below 12 points) until it fits. The keyboard journey reaches Review through the compact Manage menu.
- **E5:** structured event text. `Simulation.log_f(template, args)` logs from templates declared in `game/sim/event_text.gd`; the localiser matches a logged line to its template and fills the Spanish one, so a new event needs one Spanish entry and no regex. Every crew wellbeing event moved over and 10 regexes left `localization_es.gd`; `localization_coverage_tests.gd` checks every template's Spanish keeps its placeholders.
- **R2:** the perf suite now also times the 60x frame with the Ghost ticking alongside (about twice the live frame) and fails verify on regression, next to the existing 24×24 mature-workshop tick, draw, save and load budgets.
- **PX-025:** crates that move between cells with nobody carrying them glide there instead of jumping; crates on routeless automated links are drawn on the link (`art_vocabulary_tests.gd`).
- **HC-18:** a floor order can name its outbound desk order; passing inspection marks it ready on the desk instead of the floor's own dispatch, and the desk's delivery closes it on the floor (`freight_surface_tests.gd`).
- **E1:** one shared `valid_systems()` list for the per-tick and save-load checks. The per-tick check now covers vehicles, campaign, chapters, timeline, workshop guide and placed items (`vehicles_tests.gd`).
- **E2 (part):** WIP and floor-tile status helpers. Fixes the trial's understated WIP and the wrong placement message (`logic_regression_tests.gd`).
- **E3 (part):** `TYPES` derived from the catalogue; dead `main.gd` `COLORS` removed.
- **Ghost adoption dialog text:** 11 double-encoded `·` and `…` characters repaired in `ghost_plan_compare.gd`.
- **Ledger text:** 40 garbled strings in `requirements.json` repaired. `test_layout.py` now fails on double-encoded text in scripts or the ledger.
- **Proven with tests and closed:** PX-011, PX-045, PX-069, HF-09 (the receiving report now links the orders a short receipt moves, and crafted IDs are rejected), MF-015, MF-016, MF-024, MF-025, MF-026, MF-028 and MF-040 (`sweep_proof_tests.gd`, `operations_desk_tests.gd`, `receiving_tests.gd`).
- **E2:** `game/sim/order_status.gd` holds every order-status group (unreleased, WIP, on the floor, resting, finished, outbound); 11 hand-written lists, `quote_model.DONE` and `site_placement.JOB_ACTIVE` are gone. `test_layout.py` fails on a new hand-written list.
- **E3:** one `WorkplaceCatalogue.STAGES` table drives stage names, durations, prices, floor colours, machine art, motion, audio cues and crew counts, with `CUTTING`/`ASSEMBLY`/`INSPECTION` names instead of bare numbers (`workplace_catalogue_tests.gd` adds a ninth stage).
- **E6:** saves carry an explicit `mode` (training, campaign, sandbox, workplace) at save format 4; older saves migrate by deriving it from their records, a mode that disagrees with the records is rejected, and mode branches in the simulation and UI read `mode()`/`is_campaign()`/`is_sandbox()`/`is_workplace()`/`is_business()` (`save_format_tests.gd`). Save-slot labels in `shell.gd` still read raw slot files, which may predate migration.
- **E4 (part):** due dates, dispatch policy, factory finish, contracts, leads, tooling trials and plan records are written through simulation methods; `test_layout.py` fails when a `game/ui` file writes `model.s`.
- **H1:** stale ledger text refreshed: archived handover links point to `docs/archive/`, a garbled separator in HF-22 repaired, and AUD-05 closed (its cancel path is proven in `shell_navigation_tests.gd`).
- **Known bugs B5, B8, B9, B10:** vehicle, dock and truck captions follow Larger floor text; wheel zoom holds the exact point under the cursor; tooltips no longer repeat a visible caption; site keys are on the Controls page; preflight text grows at 800×600; Tab through a long report keeps the focus ring on screen; generated product names read in Spanish; each machine has its own sprite; five machine-state glyphs (`floor_look_tests.gd`, `hud_review_tests.gd`, `keyboard_journey_tests.gd`, `localization_coverage_tests.gd`, `scenario_preflight_tests.gd`).
- **Proven and closed with a screen:** PX-023, PX-027, PX-030 (floor finishes), HF-11 (deck plan on the outbound desk), HF-19 (typed exact tile length), MF-023 (layout-against-layout traffic, fleet warnings), MF-027 (scripted incident with absence and recovery, replayed in Ghost), PX-076 (corrective action owner, measure, review and reopen), PX-085 (vehicle rows under reduced motion), MF-034 (observed supplier comparison page), HF-27 (setup approval record), PX-040 (a preflight finding centres its tile), PX-082 (Tab stays inside dialogs), PX-029 (screen illustrations), PX-050 (leadership debrief page), PX-073 (upgrade debrief, already in game), PX-063 (shortage and outage rows jump to their order) PX-036 (belt direction and service points while drawing) HF-32 (Sandbox assumptions and one-decision replay) and HC-20 (office and packing duties on the floor in one run).
- **R5:** Spanish for the 266 planner strings that had none; format and joined strings now go through `L.f`/`L.t`, and `localization_coverage_tests.gd` fails on any new planner string without Spanish.
