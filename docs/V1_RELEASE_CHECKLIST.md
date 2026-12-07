# v1 release checklist

Development work is tracked in native GitHub issues ([BACKLOG.md](BACKLOG.md) is a historical reference); this checklist holds only person checks, owner decisions and release gates. A box is ticked only when execution evidence exists, except where a box says it is owner-reported. A source run does not authorise a release; the owner decides publishing.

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

## 3. Human checks
- [x] Exact Windows ZIP on a clean system with real controls (PX-096) — owner-reported done 2026-12-07; no evidence record linked
- [x] Web export parity (PX-097) — owner-reported done 2026-12-07; no evidence record linked
- [x] Maximum-site FPS and responsiveness (PX-099) — owner-reported done 2026-12-07; no evidence record linked
- [x] Fresh player's first 90 seconds, timed (PX-002); player explains a Ghost comparison (PX-006) — owner-reported done 2026-12-07; no evidence record linked
- [ ] Owner visual review of art, motion and equipment tiers
- [x] Screen reader, native Spanish review, touch, physical controller — owner-reported done 2026-12-07; no evidence record linked
- [x] Visible window sizes 640×360 and 800×600 — owner-reported done 2026-12-07; no evidence record linked
- [x] Blind first sessions, voluntary replay, stoppage diagnosis (PX-091, PX-092, PX-093) — owner-reported done 2026-12-07; no evidence record linked
- [ ] Independent facilitator session and learning transfer (PX-100, PX-080, HC-40, PX-073), and a player journey through the leadership debrief (PX-050)
- [ ] Audible QA on exact Windows and Web builds (PX-090)
- [ ] Owner review: hero workshop, sectors, crew legibility, process motion, machine recognition (PX-021, PX-022, PX-024, PX-026, HC-25, HC-26, HC-29, HF-25)
- [ ] Role and benchmark reviews (HC-34, HC-37, HC-38, HC-39); specialist scenarios checked with subject experts before any role-specific claim (AUD-11)

## 4. Owner decisions and scope reconciliation

Recorded answers (not acceptance checkmarks):
- Utility loss: power only in V1, per [#5](https://github.com/02perstack/under-new-management/issues/5#issuecomment-7395878541); reconcile MF-029's broader historical wording in #78.
- Empty-workshop catalogue economics: retain balance and explain when each machine pays off, per [#4](https://github.com/02perstack/under-new-management/issues/4#issuecomment-7396009067); verify the actual catalogue experience.
- AUD-05 title-origin cancellation is marked implemented in the requirement ledger; exact candidate navigation still needs acceptance.
- The removed-module decisions and approved methods are linked in [BACKLOG.md](BACKLOG.md) and [decision reconciliation](programme/decision-reconciliation.json). These are recorded scope, not new approval.
- Multiplayer, online/cloud saves and rival AI are restored at product level, per [#100](https://github.com/02perstack/under-new-management/issues/100#issuecomment-7398208463) and [#103](https://github.com/02perstack/under-new-management/issues/103#issuecomment-7398209011). Do not infer V1 allocation of all affected variants. V2 player profiles remain deferred; the local learner record in [#141](https://github.com/02perstack/under-new-management/issues/141#issuecomment-7443761986) is separate.
- The V1 input claim is keyboard and mouse, per [#10](https://github.com/02perstack/under-new-management/issues/10#issuecomment-7395881962). Screen reader, physical controller and touch remain separate verification/claim gates; no unsupported claim may be published.

Outstanding gates (leave unchecked until actual evidence/approval):
- [ ] Reconcile original requirement wording, bounded V1 scope, expanded capabilities and 24 affected generic checklist targets in #78; preserve original decisions and explicit release allocation.
- [ ] Reconcile all release-specific evidence: later V2/V3 freeze dependencies must not be mistaken for V1 evidence or bypassed. Current release-check logic still needs review and verification.
- [ ] Publishing approval for the exact frozen V1 source/artifacts (HC-42, #48).

## 5. Documents
- [ ] RELEASE_NOTES_BUILDS10-17.md and KNOWN_LIMITATIONS.md read by the owner
- [ ] THIRD_PARTY_NOTICES.md covers every shipped font, art and audio source
- [ ] LAUNCH_GUIDE.md and SUPPORT_GUIDE.md match the shipped version label
- [ ] V2 not started until v1 is verified and frozen
