# Known limitations (candidate-build17 and sweep)

Development fixes for the items below are tracked in [BACKLOG.md](BACKLOG.md).

## Not verified (no evidence exists yet)
- **Screen reader:** accessible names and keyboard access were added, but no screen-reader run has been done.
- **Spanish quality:** no native-speaker review. Many strings are still English (see below).
- **Real devices and touch:** Web was only seen in the built-in browser with mouse input, not on phones, tablets or touch screens. Physical controller use is unverified (injected input only).
- **Performance with about 50 workers on Web** has not been measured. No minimum hardware is established.
- No human playtests. Balance is checked by scripted runs only. Owner visual sign-off is pending.
- Only Windows 11 on the developer's machine has been exercised.
- This is not a release: the v1 release procedure and most v1 requirements are still open.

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

## Status after build 17 and the sweep
This section is the current position. Sections above date from build 9 and are kept for history.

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
- Confirm utility-loss scope for scripted events with the owner (MF-027).

### Known gaps in the game
- No physical owner avatar walking the floor (HC-03); no life events or preferences beyond ambition (HC-04).
- No day/night view or multi-day overnight run (HC-19, HF-18); office and packing duties not proven in one run (HC-20).
- Handling and truck/crane checks are not wired to live floor equipment (HC-16).
- Owner is not a field on lot corrective actions (PX-076); authored scenarios cannot designate their own pinned promise (PX-011).
- Four machine states, not five (PX-027); some same-stage machines share a sprite (PX-023).
- Adopting a Ghost trial does not state cost or downtime (PX-069); no unit-string parser such as `10 ft 6 in` (HF-19); ramps, yard areas and sub-layout blueprints are incomplete (HF-20, PX-033).
- Catalogue machines may give no measurable benefit at an empty-workshop start under the stage-price plan (owner decision pending; see `Training/Leadership-Cases.md`).
- Cancelling setup from the New game page returns to that page, not the title (AUD-05).
- Focus ring off-screen on report open, floor-text size mismatch, English job names in Spanish pages (tracked as [BACKLOG.md](BACKLOG.md) B8).

### Excluded (owner decision 2026-11-19)
Out of scope: procedural generation (the seeded challenge stays); player XP; a separate research tree; voice acting; spatial audio for v1; live ops. Multiplayer and networking, cloud, database or online persistence, and AI rivals were brought into scope on 2026-12-03 (#100, #103). Deferred to v2: player profiles. Kept, small: reputation-driven demand, adaptive music, a skill tree mapped to crew qualifications, research mapped to Mk upgrades and catalogue tiers.
