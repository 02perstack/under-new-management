# v1 release checklist

Reconciled 2026-12-08 against `harness/requirements.json` (477 rows: 383 implemented, 94 open) at the commit that carries this file. Native GitHub issues are the operational backlog ([BACKLOG.md](BACKLOG.md) is a historical reference); this checklist holds person checks, owner decisions and release gates, and does not decide scope. A source run does not authorise a release; the owner decides publishing.

**How to read it.** `[x]` means execution evidence is recorded. `owner-reported` means the owner said it was done on the stated date and no evidence record (report, log, signed review) is linked: it stays `[ ]` until one exists, and it is never counted as verified. `Source` is the requirement ID in the ledger; `Owner` is the ledger owner stream (or the owner personally for human checks); `Depends on` is the item that must come first. Evidence classes: *harness* (a `harness/evidence` report from `python -m harness verify`), *test* (a named suite), *human* (a signed review record naming reviewer, build digest and observations), *owner-reported* (no record).

`python -m harness release-check` is the machine gate. For each release it needs the required gate IDs exactly once, a typed evidence record per gate, exact artifact digests and an independent reviewer; a generic `passed: true` file certifies nothing. V1 eligibility is not publishing approval, and V2/V3 need an owner-approved freeze record of their predecessor (see `release_status()` in `harness/core.py`; test: `harness/tests/test_release_gates.py`).

## 1. Source gates

| Item | Status | Source | Owner | Depends on | Evidence |
|---|---|---|---|---|---|
| [ ] `python -m harness trace` clean | open for the release revision | HC-43 | Integrator | none | Passes on the working tree (2026-12-08); a revision-bound record is made by `verify`. No retained release-revision report. |
| [ ] One full `python -m harness verify` on the integrated branch, every failed log read | open | HC-43 | Integrator | trace | None for the release revision; the 2026-12-03 full verify is historical. Run on the frozen candidate. |
| [ ] Baseline status recorded; sweep items stay `open` until verified | open | HC-43 | Integrator | verify | [baseline-2026-12-05.json](programme/baseline-2026-12-05.json) (source audit, not acceptance) |
| [ ] Ledger reconciled with `harness/scope-reconciliation.json` | open | HC-43 | Integrator | none | [audit-reconciliation-2026-12-05.json](programme/audit-reconciliation-2026-12-05.json); no verified reconciliation record |

## 2. Artifacts

| Item | Status | Source | Owner | Depends on | Evidence |
|---|---|---|---|---|---|
| [ ] One versioned Windows candidate with matching Web and source packages | open | HC-41, AUD-12 | Candidate acceptance | section 1 | None: artifact digests must be recorded in an `artifact-acceptance` record |
| [ ] Packages hold launch guide, workshop materials, support guide, known limitations, third-party notices, Godot licences | open | HC-41 | Candidate acceptance | candidate | None |
| [ ] Source digest and commands recorded in the ledger | open | HC-41 | Candidate acceptance | candidate | None (`harness/release.py` writes provenance when run) |
| [ ] No saves, credentials, personal factory data or provider billing in any package | open | HC-41 | Candidate acceptance | candidate | None |

## 3. Human checks

Items marked *owner-reported* were reported done on 2026-12-07; **no evidence record is linked, so none counts as verified**. To convert one, attach a signed review (reviewer, build digest, observations) and run the gates above.

| Item | Status | Source | Owner | Depends on | Evidence |
|---|---|---|---|---|---|
| [ ] Exact Windows ZIP, clean system, real controls | owner-reported, no evidence record | PX-096 | Candidate acceptance | Windows candidate | owner-reported, no evidence record |
| [ ] Web export parity | owner-reported, no evidence record | PX-097 | Candidate acceptance | Web candidate | owner-reported, no evidence record |
| [ ] Maximum-site FPS and responsiveness | owner-reported, no evidence record | PX-099 | Candidate acceptance | candidate | owner-reported, no evidence record |
| [ ] Fresh player's first 90 seconds, timed; player explains a Ghost comparison | owner-reported, no evidence record | PX-002, PX-006 | Live and review | candidate | owner-reported, no evidence record |
| [ ] Owner visual review of art, motion, equipment tiers | open | HC-25, HC-26, HC-29 | Owner | candidate | None |
| [ ] Screen reader, native Spanish review, touch, physical controller | owner-reported, no evidence record | HC-30, AUD-08 (claim set by #42/#10: V1 claims keyboard and mouse only) | Art, accessibility, sound | candidate | owner-reported, no evidence record |
| [ ] Visible window sizes 640×360 and 800×600 | owner-reported, no evidence record | PX-095 | Candidate acceptance | candidate | owner-reported, no evidence record |
| [ ] Blind first sessions, voluntary replay, stoppage diagnosis | owner-reported, no evidence record | PX-091, PX-092, PX-093 | Candidate acceptance | candidate | owner-reported, no evidence record |
| [ ] Independent facilitator session and learning transfer; player journey through the leadership debrief | open | PX-100, PX-080, HC-40, PX-073 (implemented), PX-050 (implemented) | Ghost and Workshops | candidate; independent facilitator | None; implementation of PX-073/PX-050 is not acceptance |
| [ ] Audible QA on exact Windows and Web builds | open | PX-090 | Art, accessibility, sound | candidate | None |
| [ ] Owner review: hero workshop, sectors, crew legibility, process motion, machine recognition | open | PX-021, PX-022, PX-024, PX-026, HC-25, HC-26, HC-29, HF-25 | Art, accessibility, sound | candidate | None |
| [ ] Role and benchmark reviews; specialist scenarios checked with subject experts | open | HC-34, HC-37, HC-38, HC-39, AUD-11 | Ghost and Workshops; Live and review | candidate; subject experts | None |

## 4. Owner decisions and scope reconciliation

Recorded answers (decisions, not acceptance):

| Decision | Source | Link | Remaining |
|---|---|---|---|
| Utility loss: power only in V1 | MF-029 | [#5](https://github.com/02perstack/under-new-management/issues/5#issuecomment-7395878541) | MF-029 ledger wording still names compressed air and waste routes; reconcile under #78 |
| Empty-workshop catalogue: retain balance, explain when each machine pays off | see decision | [#4](https://github.com/02perstack/under-new-management/issues/4#issuecomment-7396009067) | Verify the actual catalogue experience |
| AUD-05 title-origin cancellation | AUD-05 | ledger: implemented | Exact candidate navigation needs acceptance |
| Removed-module decisions and approved methods | see links | [BACKLOG.md](BACKLOG.md), [decision reconciliation](programme/decision-reconciliation.json) | Recorded scope, not new approval |
| Multiplayer, online/cloud saves, rival AI restored at product level | #100, #103 | [#100](https://github.com/02perstack/under-new-management/issues/100#issuecomment-7398208463), [#103](https://github.com/02perstack/under-new-management/issues/103#issuecomment-7398209011) | V1 allocation of each affected variant is not inferred; V2 player profiles deferred; local learner record ([#141](https://github.com/02perstack/under-new-management/issues/141#issuecomment-7443761986)) is separate |
| V1 input claim is keyboard and mouse | HC-30 | [#10](https://github.com/02perstack/under-new-management/issues/10#issuecomment-7395881962) | Screen reader, controller, touch are separate claims |

Outstanding gates (leave unchecked until evidence/approval exists):

| Item | Status | Source | Owner | Depends on | Evidence |
|---|---|---|---|---|---|
| [ ] Reconcile original requirement wording, bounded V1 scope, expanded capabilities and the 24 affected generic targets | open | HC-43, #78 | Candidate acceptance | owner release allocation | None |
| [ ] Release-specific evidence: V2/V3 freeze dependencies neither mistaken for V1 evidence nor bypassed | implemented in source, not release-certified | HC-43 | Candidate acceptance | none | test: `harness/tests/test_release_gates.py` (V1 passes with later gates blocked; V2 needs a frozen V1; malformed policy, missing/duplicate gate, stale digest, wrong type, changed package fail closed) |
| [ ] Publishing approval for the exact frozen V1 source/artifacts | open | HC-42, #48 | Owner | all of sections 1–3 | None: needs an owner-approved `release-freeze` record |

`python -m harness release-check` is expected to stay blocked: all four V1 gates (GAME-ROUTE, GAME-ACCEPTANCE, ARTIFACTS, PLATFORMS) are `open` in `harness/release-gates.json` and no typed evidence record exists.

## 5. Documents

| Item | Status | Source | Owner | Depends on | Evidence |
|---|---|---|---|---|---|
| [ ] RELEASE_NOTES_BUILDS10-17.md and KNOWN_LIMITATIONS.md read by the owner | open | HC-41 | Owner | final text | None |
| [ ] THIRD_PARTY_NOTICES.md covers every shipped font, art and audio source | open | HC-41 | Candidate acceptance | candidate | None |
| [ ] LAUNCH_GUIDE.md and SUPPORT_GUIDE.md match the shipped version label | open | HC-41 | Candidate acceptance | candidate | None |
| [ ] V2 not started until v1 is verified and frozen | rule | HC-43 | Owner | V1 freeze | enforced by `release_status(release='v2')` |
