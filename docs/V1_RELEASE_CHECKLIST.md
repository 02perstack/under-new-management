# v1 release checklist

Development work is in [BACKLOG.md](BACKLOG.md); this checklist holds only person checks, owner decisions and release gates. A box is ticked only when execution evidence exists. Nothing is ticked yet. A source run does not authorise a release; the owner decides publishing.

## 1. Source gates (integrator)
- [ ] `python -m harness trace` clean
- [ ] One full `python -m harness verify` on the integrated sweep branch; every failed log read
- [ ] Baseline status recorded; sweep items stay `open` until verified
- [ ] Requirement ledger reconciled with `harness/scope-reconciliation.json`

## 2. Artifacts
- [ ] One versioned Windows candidate with matching Web and source packages
- [ ] Packages hold the launch guide, workshop materials, support guide, known limitations, third-party notices and Godot licence files
- [ ] Source digest and commands recorded in the ledger
- [ ] No saves, credentials, personal factory data or provider billing in any package

## 3. Human checks (not yet done by a person)
- [ ] Exact Windows ZIP on a clean system with real controls (PX-096)
- [ ] Web export parity (PX-097)
- [ ] Maximum-site FPS and responsiveness (PX-099)
- [ ] Fresh player's first 90 seconds, timed (PX-002); player explains a Ghost comparison (PX-006)
- [ ] Owner visual review of art, motion and equipment tiers
- [ ] Screen reader, native Spanish review, touch, physical controller
- [ ] Visible window sizes 640×360 and 800×600
- [ ] Blind first sessions, voluntary replay, stoppage diagnosis (PX-091, PX-092, PX-093)
- [ ] Independent facilitator session and learning transfer (PX-100, PX-080, HC-40, PX-073), and a player journey through the leadership debrief (PX-050)
- [ ] Audible QA on exact Windows and Web builds (PX-090)
- [ ] Owner review: hero workshop, sectors, crew legibility, process motion, machine recognition (PX-021, PX-022, PX-024, PX-026, HC-25, HC-26, HC-29, HF-25)
- [ ] Role and benchmark reviews (HC-34, HC-37, HC-38, HC-39); specialist scenarios checked with subject experts before any role-specific claim (AUD-11)

## 4. Owner decisions
- [ ] Utility-loss scope (MF-027)
- [ ] Empty-workshop catalogue benefit (strategy finding)
- [ ] AUD-05 cancel behaviour
- [ ] Accept the open-requirement list as v1 scope or defer to v2
- [ ] Confirm the exclusions of 2026-11-19 are unchanged
- [ ] Owner decisions listed at the end of [BACKLOG.md](BACKLOG.md) (removed features: v1 or v2)
- [ ] Publishing approval (HC-42)

## 5. Documents
- [ ] RELEASE_NOTES_BUILDS10-17.md and KNOWN_LIMITATIONS.md read by the owner
- [ ] THIRD_PARTY_NOTICES.md covers every shipped font, art and audio source
- [ ] LAUNCH_GUIDE.md and SUPPORT_GUIDE.md match the shipped version label
- [ ] V2 not started until v1 is verified and frozen
