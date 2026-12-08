# Known limitations

Native GitHub issues and their Cairn relationships are the operational backlog; [BACKLOG.md](BACKLOG.md) is a historical reference. Sections headed "history" or "historical" record past findings and are not current limitations; the dated reconciliation below is the current position.

## Not verified (no evidence exists yet)
- **Screen reader:** accessible names and keyboard access were added, but no screen-reader run has been done.
- **Spanish quality:** no native-speaker review. Many strings are still English (see below).
- **Real devices and touch:** Web was only seen in the built-in browser with mouse input, not on phones, tablets or touch screens. Physical controller use is unverified (injected input only).
- **Performance with about 50 workers on Web** has not been measured. No minimum hardware is established.
- No human playtests. Balance is checked by scripted runs only. Owner visual sign-off is pending.
- Only Windows 11 on the developer's machine has been exercised.
- This is not a release. Two separate measures, never combined into a completion figure: **implementation** (`harness/requirements.json`, 477 rows on 2026-12-08: 383 marked implemented, 94 open) and **acceptance** (revision-bound harness records plus the human review listed here; the ledger has no acceptance field, and no V1 release gate is verified, see the [V1 checklist](V1_RELEASE_CHECKLIST.md)). Some human checks are owner-reported as done on 2026-12-07 with no evidence record; they are not counted as verified.

## Findings from build 9 (history: not re-checked since; the current position is below)
1. Two crafted saves can raise a script error instead of being rejected. A wrong-stage catalogue name gets an unrelated error message.
2. The floor Upgrade button and tooltip compare cash with a flat price, not the real upgrade cost.
3. Upgrade spend is outside carrying cost and refunds. Placed site items have no carrying cost and are missing from the cash outlook.
4. The "lavish" policy fails Functioning shop Hard with $51,350 in hand, unexplained.
5. Localisation gaps: 345 interface strings set directly in code have no Spanish entry (measured 2 December 2026), most of them in the site designer and scenario editors under `game/planner`.
6. Some floor text ignores large text. Wheel zoom doesn't hold the anchor tile. Some tooltips repeat their caption. Site keys M, Delete, `[` and `]` can't be remapped. The preflight dialog text is small at 800×600.
7. Capacity shows as "8.0 slots". Catalogue cards use icons, not the real sprites.
8. The review diff folder is incomplete (reviewers used git directly).

Also: no audio for new equipment; the overhead crane is art and catalogue only.

## Owner-approved exclusions (decision 2026-11-19)
- **Out of scope:** procedural generation (the seeded challenge stays); player XP; a separate research tree; voice acting; spatial audio for v1; live ops.
- **Brought into scope (owner decision 2026-12-03):** multiplayer/networking; cloud, database or online persistence; AI rivals. Planned in #100 and #103.
- **Deferred to v2:** player profiles.
- **Kept, small:** reputation-driven demand, adaptive music, a skill tree mapped to crew qualifications, research mapped to Mk upgrades and catalogue tiers.

## Historical sweep observations (December 2026; not current limitations)
The following sweep observations pre-date the reconciled snapshot below and are kept for history, not as the current position; the dated reconciliation below distinguishes current implementation records from product acceptance.

### Sweep work: verified source, unproven behaviour
The integrated source passes `python -m harness verify` (all gates, 2 December 2026), so the sweep work loads and breaks no existing suite. Most sweep items still have **no suite of their own**: the tempting-upgrade case, transfer exercise and cover-option comparison (`Training/cases/learning-cases.json`), the Field guide page, and the model and screen items marked "BUILT IN SWEEP (not proven)" in `harness/requirements.json`. A passing source run does not authorise a release.

### Removed in the code review (2 December 2026)
These sweep modules had no screen, no test and no caller, so they were cut. Their requirements stay open with a note: improvement projects (HF-30, MF-042), engineering change control (MF-035), recall drills (MF-039), area rules (HF-22) and route resource trade-offs (MF-041). Unused helpers were also removed from units, day/night, supplier performance, load plan, plan adoption, vehicles and the reduced-motion vehicle rows (PX-085).

### Removed in the audit (2 December 2026)
Three half-wired sweep modules were cut. Their requirements stay open.
- **Utilities and waste staging (MF-029):** `utility_network.gd`. Waste could fill with no way to dispose of it, which blocked scrapping for the rest of the session. Network outages had no caller. A scenario's `utilities` field is now ignored.
- **Crew life effects (HC-04):** `crew_life.gd`. Its switch was never called, so it never applied.
- **Day and night (HC-19, HF-18):** `day_night.gd`. A scenario's `daylight` field is now ignored. The floor still dims by the calendar clock.

### Not yet done by a person (human checks)
- Fresh player's first 90 seconds, timed (PX-002); a player explaining a Ghost comparison (PX-006).
- Owner visual review of art, motion, equipment tiers, crew legibility and sector silhouettes (HC-25, HC-26, HC-29, PX-021 to PX-027).
- Screen reader, native Spanish review, real devices and touch, physical controller, minimum hardware, 50-worker Web performance.
- Exact Windows ZIP on a clean system through real controls (PX-096); frozen Web export parity (PX-097); maximum-site FPS (PX-099).
- Visible (not emulated) supported window sizes; crowded Build controls (PX-095).
- Utility loss is power-only in V1 by owner decision ([#5](https://github.com/02perstack/under-new-management/issues/5#issuecomment-7395878541)); the MF-029 ledger row still carries the older broader wording, to be reconciled under #78.

### Known gaps in the game — reconciled source snapshot, 5 December 2026 (counts re-checked 8 December 2026)

This list distinguishes implementation records from unexecuted product acceptance. Source baseline: `a85258381cfdb574a3cfe7f41915771c11890d26`; the ledger had 383 implemented and 94 open rows when re-counted on 2026-12-08. The current requirement register and native issues remain authoritative for changes after this revision.

- Owner avatar and continuous overnight continuity need acceptance under [#28](https://github.com/02perstack/under-new-management/issues/28) (HC-03, HC-05, HC-19, HF-18). Full life events and fair consequences remain under [#27](https://github.com/02perstack/under-new-management/issues/27) (HC-04).
- Live floor handling and truck/crane integration remain under [#22](https://github.com/02perstack/under-new-management/issues/22) (HC-16).
- Ramps and yard areas (HF-20), atomic partial blueprints (PX-033) and the remaining placement/build journeys need specific acceptance; see [#16](https://github.com/02perstack/under-new-management/issues/16), [#15](https://github.com/02perstack/under-new-management/issues/15) and [#14](https://github.com/02perstack/under-new-management/issues/14).
- Catalogue balance is a recorded design decision, not an unresolved question: retain balance, explain bottleneck benefit, and verify the remaining catalogue experience under [#17](https://github.com/02perstack/under-new-management/issues/17). [Decision](https://github.com/02perstack/under-new-management/issues/4#issuecomment-7396009067).
- Save recovery has a closed feature [#13](https://github.com/02perstack/under-new-management/issues/13), but PX-019 is still open in the requirements register; reconcile the parent acceptance and exact candidate evidence before claiming complete recovery.
- Screen reader, native-speaker Spanish quality, physical devices and human usability remain separate claims; see the V1 release checklist. Historic B8 observations are not a current measured defect count.

### Implemented according to the requirement ledger — acceptance remains distinct

The eight stale gap entries identified by [#85](https://github.com/02perstack/under-new-management/issues/85) are no longer listed as missing implementations. Their current requirement rows are marked implemented, with the following source-reviewed test leads. This review did not run those suites or certify the product.

| Requirement | Recorded implementation | Source/test lead |
|---|---|---|
| HC-20 | Office walk and packing/dock duty visible in one run | `proof_people_tests.gd`, `office_and_packing_on_the_floor` |
| PX-076 | Corrective-action owner, measure, review/reopen | `operations_desk_tests.gd` |
| PX-011 | Authored pinned commitment and delivered-state unpin | `sweep_proof_tests.gd`, `authored_commitment` |
| PX-027 | Five distinguishable machine-state glyphs | `floor_look_tests.gd`, `five_machine_states_draw_five_glyphs` |
| PX-023 | Distinct machine sprite models | `floor_look_tests.gd` |
| PX-069 | Adoption discloses and records cost/downtime/training | `sweep_proof_tests.gd`, `adoption_discloses_cost_and_downtime` |
| HF-19 | Exact typed length, unit toggle, save and reload | `measured_planner_tests.gd` |
| AUD-05 | Title-origin setup cancellation preserves live shift | `shell_navigation_tests.gd` |

Art recognition, real player navigation, long-run continuity and platform-specific acceptance still need their applicable evidence.

### Excluded (owner decision 2026-11-19)
Out of scope: procedural generation (the seeded challenge stays); player XP; a separate research tree; voice acting; spatial audio for v1; live ops. Multiplayer and networking, cloud, database or online persistence, and AI rivals were brought into scope on 2026-12-03 (#100, #103). Deferred to v2: player profiles. Kept, small: reputation-driven demand, adaptive music, a skill tree mapped to crew qualifications, research mapped to Mk upgrades and catalogue tiers.
