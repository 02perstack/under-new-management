# Build 11B handover notes

Suites: proof_people_tests.gd (ACC-110), proof_campaign_tests.gd (ACC-111), proof_ghost_tests.gd (ACC-112), proof_art_capture_tests.gd (ACC-113).

## Defects / gaps (no source edits made)
1. **Identical machine sprites** for different catalogue machines of one stage (repro: render `MachineArt.texture(id).get_image().get_data()` and hash): m30 MIG weld booth = m31 TIG weld booth; m45 Powder-coat booth = m47 Wet-paint booth; m50 Assembly bench = m52 Torque-tool station. The "distinct images" check was left out of the suite. Blocks PX-023 (tiers distinguishable).
2. **Machine state vocabulary has 4 states** (working, attention, stopped, off) in `UiTheme.STATES`, not the five PX-027 names (working, starved, blocked, failed, serviced). PX-027 open.
3. **PX-045**: no pre-choice comparison of paid training, supervised practice and deferral; only the $300/30m label on Cross-train.
4. **PX-069**: the Adopt plan confirmation does not disclose cost or downtime (text: "Replace the live factory with the opening state of X?"). Review is scheduled (`plan_adoption.review_at`).
5. **PX-073**: Upgrading Cutting vs Inspection in the default shift gave identical on-time/open counts over 150 min, so no tempting-upgrade case exists to compare.
6. **HF-18**: no day/night view exists.
7. **AUD-05 wording**: cancelling Design a site / Workshop scenarios from the New game page returns to the New game page (the invoking screen), not the title; Back then reaches the title. Treated as acceptable for PX-020; AUD-05 left open for owner reading.
8. PX-001 needs Web run; PX-002 needs a timed human; PX-080 transfer exercise not proven here.
