# Work in Motion design and acceptance backlog

> **Archived 2026-12-03.** Superseded by [BACKLOG.md](../BACKLOG.md) (development work) and [V1_RELEASE_CHECKLIST.md](../V1_RELEASE_CHECKLIST.md) (person checks). Kept for history; links to files that no longer exist are left as they were.

Use this alongside PROJECT_BRIEF.md. Preserve the three origins, the isometric floor and owner character, worker autonomy, cross-shift continuity, and reproducible Ghost comparisons. Each new mechanic should produce an observable operating consequence and an explainable decision.

Use the [integrated implementation backlog](IMPLEMENTATION_BACKLOG.md) to sequence all 100 play experience and 42 manufacturing operations improvements alongside the existing AUD work. The [play experience backlog](PLAY_EXPERIENCE_BACKLOG.md) and [manufacturing operations backlog](MANUFACTURING_OPERATIONS_BACKLOG.md) retain their individual acceptance checks.

| Reference | Apply to Work in Motion | Acceptance |
|---|---|---|
| Big Ambitions | Let growth change what the owner does. Start on the floor, then delegate purchasing, staffing and operations. Give every expansion a physical capability and a new management problem. | The player can point to work that a qualified lead took off their plate. Walking the floor offers information and conversations. |
| Football Manager | Make the shift a contest between the plan and operating conditions. Add crew coverage, named responsibilities, staff advice, pre-shift priorities and a review of decisive events. | A player can explain who covers each critical process, predict a gap, and link a result to the crew or rule that changed it. |
| Factorio, Production Line, Captain of Industry | Build reusable cells, expose supply and capacity constraints, show where materials move, and support fast layout iteration. | A player can diagnose a stopped flow from the floor, try a layout change, and verify where the constraint moved. |
| Anno 1800, Oxygen Not Included, Software Inc. | Make growth introduce interdependent capabilities, resilient operating plans, and teams with different strengths. | Later sectors require different skills or layouts. Disruption creates recoverable choices. |
| MIT Sloan Beer Game and Fishbanks | Reveal feedback delays and the consequences of local targets. Give learners separate decisions and compare outcomes across a shared system. | A debrief explains how an individually reasonable decision created a system-wide problem. |
| Littlefield Technologies | Build compact scenarios that isolate capacity, queues, dispatch rules and inventory choices. | Two reasonable operating policies can be tested under the same demand, with a visible trade-off. |
| Everest and other facilitated simulations | Give roles different information and priorities. Record decisions before revealing the outcome. | A facilitator can run the case, compare teams, and identify what information was shared or missed. |
| Capsim | Connect commercial promises, capacity, working capital and operating outcomes. Use a balanced scorecard and let executives review the assumptions. | A profitable-looking plan can still run short of cash. Executives can explain the service, cash and resilience trade-offs. |
| Toyota Production System and Lean | Add pull signals, standard work, quality at the source, and operator-led problem solving. | The player can hold a defect at source, protect downstream work, change a standard and check whether it holds. |
| Theory of Constraints, Kaizen/PDSA and DMAIC | Identify constraints and measure changes. Record predictions, test countermeasures, compare outcomes, decide what to adopt and check again. | Learners can distinguish observed evidence from a hypothesis and explain a follow-up measurement. |
| Project management | Tie expansions to scope, dependencies, risks, commissioning, adoption and benefits. | Installing equipment is one milestone. The new operation must demonstrate readiness and a benefit. |
| AnyLogic, FlexSim, Vensim and NIST manufacturing simulation work | Document assumptions and units. Compare alternatives under shared conditions and validate against observed cases. Show feedback loops, sensitivity and limits. | Another analyst can reproduce a run. Workplace claims are supported by observed data, documented error and a stated decision scope. |

## Remaining release criteria

### r8 audit backlog and traceability

The [r8 role audit](../../FactoryFork-Role-Audit-r8.md) is the detailed requirements index. Its 628 numbered role entries, 20 simulated developer/tester seats, 11 findings and five cross-cutting recommendations remain in scope. The tasks below consolidate shared implementation. A role entry is closed only when its challenge, learning evidence and UI path are covered by a shared acceptance test or a specialist case. Record exceptions explicitly. Priorities describe sequencing, and every item below is open unless its acceptance evidence is recorded in [PLAYTEST_CHECKLIST.md](PLAYTEST_CHECKLIST.md).

| ID | Priority and owner | Consolidated work | Acceptance evidence |
|---|---|---|---|
| AUD-01 | P0 · A/G · P0-1 | One defensive save resolver for Continue, Load, save metadata and backup rotation. Validate nested records, IDs, Ghost alignment, invariants and versions before treating a file as usable. | In a separate process, recover a good backup after valid JSON with malformed nested data. The rejected primary cannot replace the backup. Continue selects the newest usable save. |
| AUD-02 | P0 · C/D · P0-2 | Distinguish working, reserved, interrupted and unavailable. Support authorised, qualified handover during incidents, safe restart and owner override. Write reason, actor and affected orders to the event log. | Interrupt pickup, processing and shift rollover. Check preserved assignments, stock and completed work. Compare trained cover against waiting for the original worker. |
| AUD-03 | P0 · C · P0-3 | Bind handoffs to compatible service endpoints or show an actionable inactive-link warning. Explain throughput, outage, saturation and manual fallback. Revalidate links on machine move, rotation and removal. | Exercise valid, invalid, full and interrupted links. Save/reload with work in transit. A broken endpoint cannot quietly strand a batch. |
| AUD-04 | P0 · A/B · P0-4 | One contextual investigation path for every queue row, alert, person, machine and order. Add Back, Centre camera, decision owner, affected promise and an available response. Keep the floor and selection visible. | From an alert, reach an affected order and relevant response, then return to the same context. Verify queues longer than three items. |
| AUD-05 | P0 · A/F · continuity and tutorial | Make Restart work in each offered mode. Confirm destructive switches. Return to the title when setup opened there is cancelled. Require an actual Ghost comparison in the tutorial. | Cover title → setup → cancel, pause → restart, scenario replacement, and tutorial completion. An order or queue report cannot complete the Ghost step. |
| AUD-06 | P1 · C · P1-1/2 | Direct placement, zoning, clearance and route previews, copy/paste and undo. Add physical paths, aisle direction/width, crossings, congestion, handling capacity, stock buffers and separate labour/transfer/dispatch measures. | Compare two layouts, explain the constraint from traceable events, and show connectivity and clearance as separate checks. Test original/custom maps and maximum supported site. |
| AUD-07 | P1 · C/D/F · P1-1/2 | Reusable event timeline for staff incidents, machine and link outages, supplier/demand changes, escalation and recovery. Editable assumptions, units, field-level provenance and scenario versions. Keep safety, compliance and environmental cases illustrative until validated. | Save/reopen an authored case, replay its events on both branches, and distinguish observed, estimated and assumed inputs in the report. |
| AUD-08 | P1 · A/B · P1-3/4 | Factory-wide text and layout scaling, keyboard navigation, focus and remapping. Consistent visual hierarchy, selectable layers and non-colour cues. Add orientation-aware art, workwear/portraits, zones and animated material and machine states. Add ambience, effects and alert channels with matching visible cues. | Complete the core loop with keyboard only, enlarged text and reduced motion. Follow a batch at normal zoom, check legibility at smaller windows, and test warning comprehension with sound muted. |
| AUD-09 | P1 · D/E · P1-5/7 | Model committed and upcoming load, skills, setups and uncertainty in quotes. Extend supplier performance, customer consequences, costs and overhead, budgets, receivables ageing, quote versus actual, and project dependencies and benefits. Develop different starts and sector constraints. | Explain a margin/cash difference, demonstrate alternate strategies under identical conditions, and verify capacity promises and capital decisions against the shift ledger. |
| AUD-10 | P1 · F · P1-6 and fixed horizon | Named multi-variant comparisons, independently configured stresses and reproducible schedules. Offer fixed horizon or explicitly labelled time-to-drain. Trace results to orders, waits and resource events. Add progress/cancel for long runs. | Rerun an exported case, isolate one factor, cancel safely and explain where a recommendation reverses. Report tested sensitivities separately from probabilities. |
| AUD-11 | P1 · D/F · P1-2/7 | Add qualified staffing, mentoring and broader delegation, batch genealogy, sampling, disposition, scrap and corrective-action verification. Teach through scenario decisions with at least two viable responses. Add briefs, prediction, evidence, decision, owner, follow-up and a facilitator rubric. | Run Your First Shift Away from briefing through recovery and review. Measure transfer to a second case. Test specialist scenarios with subject experts before making role-specific claims. |
| AUD-12 | P1 · G · performance and release | Profile the 24×24 floor, fast-forward and Ghost batches. Cache static rendering where measured. Verify exact ZIP, checksum, release manifest, migrations, restart and recovery. Cover clean Windows, high DPI, small displays, keyboard input, Unicode paths and ordinary save folders. | Retain measured timings, version and checksum, input test results, a clean-machine run and fresh-player/facilitator notes. Validate workplace predictions separately with observed data. |

#### Parallel integration order

1. **Stabilise first:** A/G own AUD-01 and AUD-05; C/D define interruption and handoff contracts for AUD-02/03; B/A build AUD-04 against existing entity data. F writes acceptance cases in parallel.
2. **Extend operating rules:** C owns physical layout and transport mutations. D owns worker, incident, quality and authority rules. E owns commitments, costs and campaign progression. Use the same identifiers and events for inspector, alerts and reports.
3. **Finish experience and evidence:** B owns art and feedback, A owns scaling and input, F owns independent experiments and training cases, and G owns profiling and the release candidate. Review specialist requirements only after the shared rules they depend on work.

#### Coverage index

| Audit source | Primary coverage |
|---|---|
| Manager groups 1, 4, 5, 11, 12, 13, 17 | AUD-04, 09, 10, 11: decisions, projects, commercial and financial evidence, stakeholder follow-up |
| Manager groups 2, 3, 6, 7, 8, 14 | AUD-02, 03, 06, 07, 09, 11: tooling, flow, inventory, revision evidence, quality and asset recovery |
| Manager groups 9, 10, 15, 16 | AUD-01, 02, 07, 08, 10, 11, 12: reproducibility, technology transfer, capability, incident response and safety evidence |
| Manager group 18 | AUD-06, 07, 09, 11, 12: bounded industry cases and specialist validation, with role-level detail preserved in the audit |
| Developer/tester seats 1–5 | AUD-05, 09–11: replay, incentives, economy, progression and learning transfer |
| Developer/tester seats 6–13 | AUD-04, 08, 12: interaction, visual hierarchy, accessibility, environment, characters, rendering, animation and audio |
| Developer/tester seats 14–20 | AUD-01–03, 05–07, 10, 12: simulation integrity, authoring, reproducibility, functional and exploratory tests, performance and release |

Retain the audit's role-by-role prompts when authoring cases. Link each new case to the role rows it exercises and the shared task it validates. Record findings and open gaps in the checklist after each integrated build.

### Recommended Windows game-shell scope

This is part of the final-playtest backlog. The current in-game menu, save slots, field guide, and alert badges are foundations to extend.

- Branded title screen with workshop backdrop, build version, Continue (only with a usable save), New Game, Load Game, Settings, Credits, and Quit.
- New Game choices for Guided First Shift, Campaign, Sandbox / Layout Planner, and Workshops. Explain the three campaign starts and difficulty choices. Link Sandbox to site setup.
- Pause menu over the factory with Resume, Save, Load, Settings, Restart and Return to Main Menu. Confirm transitions that discard work. Preserve paused time and handle failed loads safely.
- Save browser showing mode, site, shift, timestamp, and build version. Reuse the current slots, autosave and backups. Identify recovered or incompatible saves and confirm overwrites.
- Shared Settings for window mode and size, UI scale, frame cap, VSync and display reset. Expose only graphics options that affect rendering. Add master, music, effects and alert volume, mute, contrast, reduced motion, keyboard focus and remapping with conflict detection.
- Playable tutorial, contextual hints, replay, and a searchable glossary. Add severity, recent event history, links to affected entities, and routine alert filtering with critical alerts visible.
- Closing results with targets, trade-offs, Ghost review, Retry, Next Shift and Main Menu. Give workshop cases a debrief and export path. Show progress or errors for saves, imports and long experiments.
- Title art, wordmark, icon, credits and asset notices, versioned Windows ZIP, release notes, launch instructions and feedback form. Verify an extracted package on a clean Windows environment.

Controller support, localization, achievements, cloud saves, mod sharing and online leaderboards remain separate scope decisions.

### Remaining work by ownership and estimated effort

Ranges are planning estimates in **active build hours**, including local implementation and targeted checks. Previous turns show the pace of small, tested slices and parallel integrations, but there is no reliable historical time log. These estimates assume reuse of the existing Godot simulation and existing save/report systems, a procedural or modest custom art kit, and one integrated Windows candidate. External validation time is excluded.

| Package | One owner builds together | Active hours |
|---|---|---:|
| A. Game shell and accessibility | Main menu, mode setup, pause, save browser, shared settings, navigation, focus, remapping, text scaling and responsive panels. | 6–12 |
| B. Live UX, art and audio | Contextual inspector, portraits, overlays, alert history, cutaway art kit, characters, material and machine animation, sound, title art and visual consistency. | 10–22 |
| C. Site planner and factory flow | Editable site boundary and dimensions, receiving/dispatch, footprints, zones, partial-cell placement, belts and automated handoffs, buffers, tooling, component assembly, sector handling and clearance checks. | 14–28 |
| D. People, quality and reliability | Schedules, mentoring and assessment, relationships and delegation, sampling, suspect batches, scrap and rework materials, incident response, recovery and verification. | 9–18 |
| E. Commercial and campaign | Capacity-aware quotes, supplier and customer consequences, overhead and profit, recovery, distinct starts/sectors and expansion projects with dependencies, commissioning and benefits. | 7–15 |
| F. Ghost and training | Scenario and event editor, independent disruptions, named variants, reproducibility and evidence, guided first shift, glossary, results, workshop cases and debrief. Reuse the importer and reports. | 9–19 |
| G. Integration and Windows release | Shared contracts and save migration, end-to-end and performance checks, balance and usability rework, packaging, docs, licenses, credits and feedback. | 8–18 |
| | **Total active effort** | **63–132** |

Parallel waves: start A, B, C and F work on fixtures and agreed interfaces while G establishes the regression baseline. Start D and E as model contracts settle, then connect C–F through the same commands, identifiers and events. One editor owns shared model changes and one owns shared interface wiring. Release work runs throughout and closes after the integrated shift, migration and performance checks. With sustained access to three implementation lanes and one integrator, plan roughly **30–65 elapsed working hours** to a local candidate, allowing for serial integration and rework. This is not background run time or a calendar commitment. Clean-machine checks, fresh-player and facilitator sessions, and real-factory calibration depend on access to the relevant people, environment and data.

### Factory layout planner and situation trainer

- Let the scenario author draw the site boundary, choose dimensions, and place separate receiving and dispatch points before starting. Add configurable machine footprints and service sides, obstruction and clearance checks, storage and handoff zones, and usable route overlays.
- Allow editable machine names and operation times. Define belts and automation as routes with capacity, travel times, and failure behaviour. Compare layouts on throughput, travel, congestion, staffing coverage and access. Safety checks require stated assumptions and operation-specific validation.
- Add an event editor for equipment failure, staff unavailability following an incident, delayed supplies and demand changes. Specify timing, affected resources, escalation, recovery and what the player knows. Preserve the event schedule in saves and Ghost comparisons. Measure delivery, downtime, recovery and staff coverage.
- Support reusable editable scenario files, scoped assumptions and facilitator debriefs. The initial importer supports machine names, processing time and timed outage windows. Custom site geometry, belts, interactive editing and incident response remain open.

### Parallel build plan

The interaction specification (`REVIEW_IMPLEMENTATION.md`, in git history) includes the eight UI/UX benchmark recommendations and the Sims-inspired Live and Build design. Keep the wider production, campaign, training and release backlog below in scope.

| Package | Owner and boundaries | Can start when | Integration test |
|---|---|---|---|
| A. Shell, navigation and accessibility | Integration owner controls `main.gd`, workspace transitions, selection history, focus, settings, text scaling and viewport behaviour. Extract new panels into scenes or scripts. | Immediately | Switch Live → Build → Live and Crew → Review. Camera and selection survive. Keyboard and narrower windows keep actions reachable. |
| B. Live floor and crew | Own new floor presentation, portrait strip, contextual inspector, overlays and audio. Use shared entity selection and simulation events. Group crew goals and dialogue content with the people and quality track. | Agree on selection and event interfaces | Select a worker or waiting batch, follow it to the machine, inspect its state, and return with Back. |
| C. Build tools and factory flow | Own Build catalogue, partial blueprints, placement and zones. Pair layout rules with access, finite buffers, tooling and sector handling constraints. Use one owner for shared layout mutations. | Agree on placement preview and undo contracts | Preview and paste a cell on a populated floor, reject conflicts, and undo cost and placement together. |
| D. People, quality and authority | Own model rules for crew coverage, calendars, mentoring, qualification, delegated actions and quality evidence. Provide a Crew panel and worker dialogue data. | Agree on command and event format | Qualified staff cover an absence. A lead acts within limits, and the owner can inspect or override the decision. |
| E. Commercial, sites and campaign | Own customer and supplier decisions, commitments, finance, expansion readiness and site progression. Provide the Business views and decision briefs. | Agree on order and finance event fields | Accept a commitment, see its delivery and cash implications, commission a capability and verify its benefit. |
| F. Ghost, scenarios and learning | Own experiment runs, Review workspace, imports, exports, episode scripts and facilitator materials. Use events from the other tracks for attribution. | Report structure and scenario fixtures can start immediately | Reproduce a comparison, inspect affected orders, and archive the decision and follow-up. |
| G. Integration and release | Own save migrations, regression runners, performance budgets, documentation and Windows packaging. Test accessibility, campaign continuity and backward compatibility across packages. | Starts immediately and runs throughout | Run full regression, save/load and packaged smoke checks. Track external playtests and calibration separately. |

Before editing shared code, agree on stable entity identifiers, selection and Back behaviour, command validation, event fields and save defaults. Give each worker a separate module or scene. Assign one editor to shared `main.gd` wiring and one to shared `simulation.gd` changes. Review overlapping patches in sequence.

**First integration wave:** A sets up Live/Build and selection, while B builds the inspector, C builds catalogue and preview, and F prepares onboarding and Ghost views using fixtures. **Second wave:** D and E connect people and business consequences, C connects factory constraints, and F uses real events in its reports. **Release gate:** Play Your First Shift Away end to end, covering the briefing, crew plan, delegated action, disruption, Ghost comparison, follow-up and save/reload. Run fresh-player, clean-machine and workplace checks as separate evidence.

The development build now includes commissioning checks, an untimed practice mode, delegated purchasing, equipment-outage trials, and separate shift operating and cash results. These are the current implementations of parts of the campaign, delegation, experiment, and finance criteria below.

The latest build adds campaign difficulty and bridge funding, multi-step layout undo and redo, and editable workplace staffing, wages, process times, and input provenance. Larger sites, richer commercial decisions, and workplace calibration remain release work.

- **Operations:** shared tools, component assembly, finite buffers, separate resource states, physical logistics constraints, stronger sector identities and balanced lot and routing choices.
- **Quality and reliability:** competing defect causes, evidence and sampling, suspect-batch tracking, scrap and rework inputs, disruption and repair options, and follow-up checks.
- **People:** qualifications and mentoring, schedules and absences, meaningful relationships, named authorities and overrides, and observations during floor walks.
- **Business:** multiple customers and suppliers, bidding, quotes and change requests, overhead and profit, commercial recovery, and expansion projects with commissioning.
- **Campaign:** distinct starts and sectors, sandbox and difficulty, recoverable setbacks, and repeatable scenarios. Test for dominant strategies and unclear losses.
- **Building and presentation:** larger sites, multi-select, copy/paste, multi-step undo, dense-floor selection, differentiated equipment and animation, sound, playable onboarding, scalable text and controls.
- **Workplace:** named multi-variant experiments, order-level attribution, demand/staffing/supplier/equipment uncertainty, configurable routes and rates, measured-versus-estimated input provenance, scenario calibration and validation.
- **Delivery:** versioned content and migrations, performance profiling at target scale, campaign and save regression coverage, a clean Windows test, fresh-player and operator sessions, licensing, branding and distribution.

## Source references

- [Big Ambitions](https://www.bigambitionsgame.com/) and [Football Manager responsibilities](https://www.footballmanager.com/the-dugout/delegating-success-football-manager-26).
- [Factorio blueprints](https://wiki.factorio.com/Blueprint), [Production Line](https://positech.co.uk/productionline/) and [Captain of Industry](https://store.steampowered.com/app/1594320/Captain_of_Industry/).
- [Anno 1800](https://www.ubisoft.com/en-us/game/anno/1800), [Oxygen Not Included](https://www.klei.com/games/oxygen-not-included) and [Software Inc.](https://store.steampowered.com/app/362620/Software_Inc/).
- [MIT Sloan management simulations](https://mitsloan.mit.edu/teaching-resources-library/management-simulations), [Littlefield](https://trial.responsive.net/littlefield/intro.html), [Everest](https://simulations.wharton.upenn.edu/everest/) and [Capsim Capstone](https://www.capsim.com/product-catalog/business-simulations/capstone).
- [Toyota Production System](https://global.toyota/en/company/vision-and-philosophy/production-system/), [ASQ DMAIC](https://asq.org/quality-resources/dmaic), [Deming PDSA](https://deming.org/explore/pdsa/) and [PMI](https://www.pmi.org/).
- [AnyLogic manufacturing](https://www.anylogic.com/manufacturing/), [FlexSim primer](https://www.flexsim.com/wp-content/uploads/2025/03/FlexSim-Software-Primer_5th-ed.pdf), [Vensim modelling](https://www.vensim.com/documentation/usr_intro.html) and [NIST manufacturing digital twins](https://www.nist.gov/programs-projects/digital-twins-advanced-manufacturing).
