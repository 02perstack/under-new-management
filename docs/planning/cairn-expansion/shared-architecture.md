# Shared architecture planning — before technical task decomposition

Status: design proposal, not a registered current Cairn architecture comment. Register native feature children first, then read each epic and its comments, inspect the touched source, run Cairn architecture status, carry forward owner answers, and post one versioned architecture comment with the actual covers line. Do not invent hashes, mark issues complete, change requirement status, or bypass owner decisions. Existing keyed architecture comments are authoritative until superseded by Cairn. Do not run architecture for unrelated work simply because a new epic references it.

## Decisions shared across all epics

1. One authoritative simulation and shared event/command contracts, with stable identities for company, site, asset, employee, order, revision, lot, shipment, resource reservation, decision, action and evidence. Entertainment, training, Ghost and multiplayer configure the same model.
2. One stock/custody model (item inventory and inventory policy integration); no independent warehouse, WMS, ERP or sector ledger. One resource reservation contract across production, people, handling, maintenance and projects. One money journal (#167–172) with whole-cent accrual, inventory valuation and traceable period statements. Internal transfer is not external revenue. Build on existing approved accounting decisions.
3. One time and event scheduler: minute/shift operations, weeks, monthly planning and quarter/year rounds compose without double advancing time. External random streams independent of decision sequence (#131). Curated event chains use stable IDs, bounded state transitions and causal evidence. No full procedural generation by implication.
4. Model commands validate before mutating; failed commands atomic; repeated commitment identities idempotent. Preserve snapshot, save version/migration, mode, Ghost isolation, authoritative multiplayer validation, quantity/financial invariants, and event provenance.
5. Extend existing data registries (catalogue, scenario, product/BOM, environment) instead of making separate sector engines. Production primitives support discrete, paced, batch, continuous and recovery only within documented envelope. Add sector constraints as data plus explicitly tested rules.
6. Existing management methods must each have mechanism, case, assessment and evidence. Shared mechanisms reused by professional and entertainment tasks. Simulation outcome, quality of reasoning, assessment, mastery achievement and user rating are separate records.
7. UI state owns role, selection, navigation, filter and presentation only. Existing #80 narrows UI dependencies. One authoritative command registry and one artefact/record presenter; all entry points use the same validated operation. No UI-specific ledgers, inventory or permissions. #68 owns live HUD, #61 styling, #42/#62 accessibility, #69 transient feedback. #204 role workspace, #205 contextual communications.
8. Use #129/#132 authoritative market/session infrastructure for #209 cooperative play, not competing networking. Local offline content and saves remain supported. Tenant isolation, permissions and redacted exports before provider/public sharing.
9. Claims of realism, learning and enjoyment require independent domain and human evidence; code-level fixtures alone are insufficient. Mark assumptions and model envelope; no unsupported certification, legal, tax or physical fidelity claims.
10. Keep existing deterministic replay and runtime budgets. Profile representative dense sites, large worker count, time acceleration and background experiments on supported packages; no arbitrary optimisations or new parallel engine until measurements show need.

## Initial architecture dependency order (proposal)

| Wave | Native owners | Foundation / order |
|---|---|---|
| 0 | #3, #1, #80, #81, #83, #78, #11 | Maintain state invariants, save registry, typed commands, UI dependency boundary, catalogue, structured event text and release gates. Preserve completed work. |
| 1 | #5, #21, #22, #25, #101, #167–172, #169 | Physical quantity, custody, resource exclusivity, authoritative money and period contracts; integrated order-to-cash reference fixtures. |
| 2 | #193–195, #98/#120, #104 | Production policy, finite scheduling, warehouse picking, sourcing/MRP and shared network data; sector packs consume these primitives. |
| 3 | #196–203, #6, #97, #99 | Commercial, project, quality, safety, asset, workforce, governance and modernisation features; reuse common resources, approval, event and ledger. |
| 4 | #204–205, #9/#10/#67 | Role navigation, live HUD, command/artefact view, communications and contextual actions; deliver vertical slices early on existing functionality; do not wait for all industrial features. |
| 5 | #206–207, #35, #72, X01–X04 | Ownership, visual creativity, scenario variants, meaningful time advance, achievements, events, difficulty and sharing; no duplicate campaign/reward engine. |
| 6 | #7/#32, #55, #102, #208, X05–X06 | Mechanisms, case/competency design, comparative Ghost, reference evidence and capstone. Continuous domain and human review throughout. |
| 7 | #100/#129–134, #99, #209, #103 | Market rounds, multi-site executive operations, shared authoritative session, cooperative play and provider delivery. Sequencing of foundational market work may run earlier with ledger interfaces. |
| All | #11, #38, #39, #42, #47, #48 | Regression, performance, accessibility, human playtesting, domain validation, release evidence. |

## Source reuse map

- Simulation entry and state registry: game/sim/simulation.gd; preserve registered per-minute checks and migration.
- Inventory/custody: game/sim/inventory_policy.gd, item inventory and supply/receiving/freight modules; do not assume all legacy routes are unified until audit.
- People/skills: game/sim/people.gd and wellbeing/crew modules; extend labour commitment validation, leave, fatigue, availability and exclusive coverage.
- Order/finance: simulation order/delivery/invoice entry points, frozen work order and shipment identity, #101 ledger tasks; authoritative journal, no UI calculations.
- Catalogue and UI: game/main.gd, game/ui/shell.gd, floor_hud.gd, hud_panels.gd, desk_page.gd, session_panels.gd, report_dialogs.gd, build_catalogue_ui.gd, role surfaces; game/planner editors; existing game/render and game/audio. Use existing commands and data before creating new abstractions.
- Evidence/experiments: game/ui/experiment_ui.gd, ghost_evidence_ui.gd, simulation experiment modules, Training cases, harness requirements and registered suites; research PR #176 contains numerical and dependency aids.
- Current exact source baseline is 210b388c5b4e3f6dc1d7455788124d9959d52b07. Refresh before implementation. File names above are leads, not blanket claims of exact interface ownership.

## Open decisions

1. Prior scope exclusions: see candidate-crosswalk.json D01–D08. Do not register decision-gated implementation as active work.
2. Time scales for rate-based processes and quarterly abstraction, permitted fidelity and equivalence tolerances.
3. Shared data schema boundaries for lot/stock/invoice migration, project/maintenance resource reservation, conditional rules and permissions; carry existing architecture decisions rather than replace them.
4. Device/platform claims, actual supported minimum window/hardware, human usability baseline and acceptable performance budgets.
5. Commercial hosting, user identity, data retention and community moderation beyond private/offline features.
6. Who owns approval of model validation and professional competency claims; independent review plan.
7. Which expanded learning and sector candidates are release scope vs future. No blanket V1 scope expansion.

## Verification per feature

A feature is not complete merely because code exists. Every feature completes a user journey, names its model effects, carries its exact source fixture and state invariants, proves refusals/atomicity/persistence/replay where applicable, registers its actual test in the harness, keeps evidence traceable, and obtains required human or specialist acceptance. Do not repeat base tests in every feature: extend shared suite when appropriate. Technical task titles are imperative, not persona capabilities; use the Cairn task breakdown after the architecture is current.
