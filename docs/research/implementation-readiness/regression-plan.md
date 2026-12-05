# Integrated implementation and regression plan

Proposed coordination order for review, not approval to change release scope. All source paths/suites in the feature packets are pinned to source commit `923125d8a5ae0ca5d39887c912a56bb446650b8d`. Refresh before implementation.

## 0. Baseline and readiness

1. Read the repository's own instructions and latest `docs/BACKLOG.md`, `docs/V1_RELEASE_CHECKLIST.md`, `harness/README.md`. Compare current main with the snapshot. Inspect real open PRs and branch changes; don't duplicate work.
2. Run the actual local baseline commands using the configured Godot executable and isolated user profile. Keep failures, stdout/stderr, source digest and environment; don't treat a known failure as a passing baseline.
3. Resolve D01/D02 before affected scope/valuation work. Preserve all open IDs and acceptance gates. #78/#84/#85: reconcile source provenance, scope supersession and version-specific release check without automatic closure. #53 names five of six suites; find actual sixth from failures. #86 orphan test, #92 recovery. 
4. Run Cairn for each relevant epic: provider `get-item --id N` → `architecture.js status -` → fresh draft/check/owner answers → provider keyed architecture comment only through actual workflow. Missing #97/#98/#99/#102/#103/#104 must not formally decompose until registered. Existing #13/#129/#135 native child order is preserved; #14/#17/#21/#48/#56/#75 supporting tasks need feature-level review. Small feature can remain one focused change.

## 1. Parallel-development ownership

- One integration owner handles `game/sim/simulation.gd` system hooks/tick/clock, `game/sim/save_validation.gd`, state migration, `game/main.gd` UI shell integration and `harness/config.json` / generated registers. These are conservative locks, not mandatory edit points.
- Coordinate #80 narrowed UI callbacks; #81 canonical stage table; #82 order status helpers; #83 structured event translation. Don't rebuild existing tables/helpers merely because older issue wording says "add".
- Keep one physical custody contract (#18/#21/#22/#25); one hold contract (#23/#109); one availability/authority contract (#27/#28/#119); one measurement/evidence contract (#31/#32/#63/#113/#115); one financial contract (#34 bounded, #135 expanded); one case/attempt contract (#29/#33/#142/#148).
- Leaf-module branches may proceed in parallel when actual write sets are disjoint. Shared source entry points in dependency-map are risk indicators, not a proven conflict. Rebase/stack or integrate sequentially for shared changes. One owner for #61/#73 art pass and #41/#74 audio.
- Don't use harness integrator to bypass PR review or merge approval. Inspect actual diff and symbol ownership before integration. Existing harness integrator permits limited structural union for config/requirements only; other conflicts must be addressed deliberately.

## 2. Bounded V1 build waves

| Wave | Focus / issue order (coordinate within wave) | Minimum regression before proceeding |
|---|---|---|
| V1-A | #13/#92 recovery; #53/#80/#81/#82/#83 shared foundation; #86 housekeeping. #14 preview → #15 partial blueprint; #16 measured site; #17 equipment; #18 hard zones. | save_format, save_recovery, portable_save, state_invariant; planner_preview, partial_blueprint_ui, measured_planner, workplace_catalogue, warehouse, localization coverage |
| V1-B | #21 revisioned order and #22 fleet; #19 physical route; #20 custom experiment. #23 independent power holds; #24 readiness; #25 scoped recall; #26 resource comparison. | route_model, production_parts, physical_freight, freight_surface, vehicles, equipment_dispatch, material_lot, quality_gates, returns, maintenance, flow_metrics |
| V1-C | #27 employee needs; #28 overnight unattended continuity after fleet/power/crew; #29 scenario trainer. #31 actual paired time; #30 project lifecycle; #32 method coverage; #34 viable commitments; #35 histories. | crew_wellbeing, people, delegation, calendar_integration, scenario_timeline, configured_experiment, ghost_evidence, ghost_methods, case_pairs, quote_actual, finance, campaign_end_to_end |
| V1-D | #36 Rush showcase; #37 workspace; #57 guidance; #38 first decision/replay evidence; #39 approved benchmarks; #58 review; #59 live Ghost; #60 order outcome; #68 HUD; #69 action feedback; #71 floor explanation. #40/#61/#73 shared art; #41/#74 audio; #62 labels; #42 keyboard/mouse; #43 dense Build. #72 stars. | rush_assessment, shell_navigation, session_panels, guided_shift, hud_review, proof_ghost, investigation_path, audio_event, caption_soundscape, proof_art_capture, accessibility_combined, keyboard_journey, proof_crowded_build, seeded_challenge |
| V1-E | #63 debrief, #64 concepts, #70 optional teaching, #33 transfer; #65 timer/#66 compare/#77 completion record; #75 locale, #76 problem report, #56 GitHub page prepare only. | experiment_evidence, document_exchange, workshop_guide, rush_assessment, localization_coverage; actual independent facilitator and human sessions |
| V1-F | #44 package candidate after integrated source; #45 clean Windows, #46 Web parity, #47 performance; #78/#84/#85 final evidence and accurate docs; #48 explicit approval/publishing. | Full harness trace/verify; exact artifact checks; human and platform checklist; release-specific gate remains blocked until actual evidence |

The table gives integration milestones, not permission to delay independent research/test work. #39 desk comparison and #78 release gate design can run early. Select exact suite filenames from each packet; table names are short labels. Actual source issue precedence and recorded decisions override proposed ordering.

### V1 integrated player journeys

- **Build and recover:** measured scaled layout → hard stock areas → equipment selection → preview/copy/rotate/paste → refusal/undo/redo → save/reload → keyboard repeat. Compare state/cash and geometry; no copied live assignments.
- **Manufacture to cash:** old/new BOM revisions simultaneously → alternate capability → material reserve/issue → station and crew availability → packaging tare → staffed loading → split dispatch/delivery → collection → recall/returns with net custody → conservation and bounded cash/receivables/WIP. Use WIM-BOM-REF-001 and WIM-RECALL-REF-002.
- **Night shift:** staffed handover → actual clock-out/overnight unattended → independent utility/report hold → equipment custody → morning report → save/reload at transit and handover; fast-forward equals one-minute stepping. Do not count idle calls as elapsed time.
- **Improve with evidence:** same opening conditions → prediction → matched Ghost branches with actual durations → measure/provenance → explicit adoption → actual cost/resources → later review → sustained result or regression → transfer case and rubric. WIM-GHOST-REF-002, WIM-VSM-REF-002, WIM-IMPROVE-REF-003.
- **Campaign and fun:** two meaningful histories per origin, observable unlocked capability linked to constraint, customer/crew consequence, solvency/recovery and changed finale; three-star casual rating hidden in workshop. Blind human first session, voluntary replay and diagnostic explanation.
- **Commercial artifact:** exact frozen Windows ZIP and Web export, clean machine, Unicode/space path, save/restart/recovery, real keyboard/mouse, muted alerts, supported small-window and text-size variants, exact audio and owner art review, independent facilitator.

## 3. Expanded programme — release allocation to be explicitly confirmed

Do not assume all of these enter V1. Formal Cairn architecture registration first for six missing epics; actual open questions in decision-register.

| Wave | Shared implementation | Regression gates |
|---|---|---|
| X-A | Supervisor #106–112 on existing crew/practice/daily-management/safety/handovers; plant #113/#114/#115/#116/#119 on shared measures and actual qualifications; sector #155–160 on #21–25, #22 and pack contract; local #148/#149 authoring/fit. | 5 original leadership exercises and human timing; SPC, OEE, SMED, skill matching; six sector cases using one engine; frozen scenario revision and holdout evaluation. |
| X-B | #135 native #167–172 one whole-cent journal and migration across all business modes. D02 first; #136 event trace, #139 loan, #137 variance, #138 activity costs, #140 export. #117 budget follows journal. | Every posting balances + independent operational reconciliation, partial output/return, cumulative wage rounding, weekly periods, old save migration twice and Ghost copy. No separate MBA money model. |
| X-C | #129 native #161–166. #161 runner can be built in preparation; #162 benchmark real continuous time after #28 and remeasure with expanded ledger if applicable. Only then decide full/aggregate; #130 rounds, #131 external seed, #132 instructor LAN host, #133 standings, #134 bullwhip. | Actual 10/20/30-firm advances, runtime/peak memory, same seed replay, atomic round lock, decision/receipt idempotency, capacity/demand conservation, reconnect and access denial. |
| X-D | #121 multi-site after runner/journal, #122 capex after #135, #123 markets, #124 org, #125 culture, #126 risk, #127 weighted footprint, #128 board pack; #118 multi-period maintenance, #120 monthly demand-capacity plan. | Stock/value conserved through site transit, cash no internal sale, NPV/IRR ambiguity, matched risk trials and periods, ledger-derived board pack, measured horizon error. |
| X-E | #142 assessment anchors, #146/#147 catalogue and notes; #141 persistent learner identity after D01, #143 cohort, #144 pass criteria after D05, #145 one actual LMS after D04. #150 branding on shared theme. | Unique attempt identity, original prediction, missing vs zero, assessor moderation, duplicate import, case/rubric version, explicit certificate boundary; independent facilitator. |
| X-F | #153 threat model/isolation before protected cloud features; #151 seat entitlement, #152 central saves after #46/#13, #154 selected locales/devices. D06–D08 first. | Two synthetic tenants, least privilege, concurrent seat allocation, stale save conflict, revoke while export pending, backup restore, browser lifecycle, exact supported devices and language review. No security claim from local suites alone. |

## 4. Regression execution (local workspace)

Use repo-configured Godot 4.7.2; resolve executable using existing harness configuration. Preserve isolated user profiles, never destroy real saves. Commands documented by the pinned harness:

```powershell
python -m harness doctor
python -m harness trace
python -m unittest discover -s harness/tests -v
python -m harness verify --jobs 1
python -m harness release-check
```

A focused Godot run is typically `godot --headless --path . --script res://tests/<suite>.gd` with the actual configured executable and required harness/profile environment; use repo runner where suite-specific timeouts/markers apply. Full `verify --jobs N` may parallelize according to current config. Inspect any failure or timeout; do not disable invariants to obtain green output. #53 performance exceptions and existing completion markers remain authoritative until reviewed.

At every slice: baseline → command implementation → visible end-to-end UI/consumer → positive/refusal/recovery tests → state/clock/custody/financial invariant → trace → focused regression → integrated full verify. Register new suite in current inventory/config when appropriate. A research fixture is not a test file; adapt to existing scenario/test format with source IDs and units. For new planned subsystems, add real tests after architecture is registered rather than mark existing neighbouring suites as proof.

## 5. Freeze and release

1. Produce a candidate from the integrated, reviewed source. Source-level CI/harness success is not artifact or human acceptance.
2. Existing release helper syntax from harness README: `python -m harness.release --build N --tag TAG --verify-run DIR [--rereview-run DIR]`. Use actual approved candidate tag and evidence folder, configured templates and isolated export profile. Never overwrite existing packages.
3. Keep Windows/Web/source artifacts, provenance, checksums, known limitations, launch/support and licence files; compare exact hashes.
4. #78 version-specific gate: current release-check lacks version selector and V2/V3 may block V1. Fix and prove with explicit tests before certifying; do not mark future gates verified or bypass them. Keep owner review and exact package evidence.
5. Human acceptance remains separate: independent players, timing/replay, owner visual, facilitator, subject experts, exact platforms. Record sample/observations/limitations. No unsupported claims.
6. Owner explicitly approves merge and publication of the exact frozen candidate; do not auto-merge or publish. A later code or artifact change requires a new candidate and relevant revalidation.

## 6. PR / Claude evidence format

One coherent slice per PR. Reference feature/native task (not closing parent automatically); state approved decision and shared-contract owner; list changed files and exact code paths; note actual fixture ID and positive/refusal/recovery tests; include command, source commit/digest, result/log and limitations. Use the existing Cairn PR workflow and human approval. Never claim a research reference as passed runtime proof.

