# v1 release checklist

## Status, 2026-12-16 (what is done and what is left)

Plain status for the owner. The checklist items below are unchanged: nothing is ticked until evidence exists.

**Done today**
- Review policy approved and merged: `docs/REVIEW_POLICY.md` (tiers, cited sources, content ships before review).
- Every open issue carries a review-tier label: mechanics, legal and safety, or other languages.
- Merged to main: #1103, #1110 to #1123 (except those still open), #1126, #1132, #1138, #1151, #1158, #1161, #1162, #1165, #1166. #1165 changes how follow-up cases are graded.
- Issue #1034 investigated. Per-turn time does not grow with history; save time does. Save-history log is in PR #1172 (open, not merged).
- Issue #1041: customer-return route in PR #1169 (open, not merged); full Godot verify passed on its branch.

**Left for V1**
- Sections 1 to 6 below, unchanged. Notably: one full `verify` on the integrated candidate, Windows and Web packages, owner and expert checks, and the publishing approval.
- 646 open issues. 346 are human-gated. 100 are tier 2 legal and safety content (ships before review, labelled). 17 are tier 3 languages (labelled not reviewed).
- Open PRs needing decisions: #1144 and #1146 (follow-up structure), #1137 (waiting for real shift data from issue 972), #1172 (save log, behind main).
- Campaign test timeout: issue #1177, to fix the test rather than raise the limit.

**Decided for V2, after launch (owner, 16 Dec 2026).** Labelled `v2-deferred` on the issues.
- Publishing a V2 and a V3 release (#1048, #1049). These are later versions, not V1.
- Screen reader support (#231). V1 claims keyboard and mouse only.
- Languages other than English and Spanish (#83, #562, #999, #1002, #1006 to #1013). English and Spanish stay in V1, verified by the owner.
- The rest of area templates (HF-22): route ports per area and the building, aisle, rack and bin hierarchy. Confirmed by the owner on 21 Dec 2026 (#1044). The part already built stays in V1.

**Candidates for V2, not yet decided.** Owner to confirm.
- Multiplayer, online or cloud saves, and rival AI at product level (#100, #103).
- V2 player profiles (#141 local learner record is separate and stays in V1 scope).
- Physical controller and touch support (V1 claims keyboard and mouse only, per HC-30).


Reconciled 2026-12-10 (#78) against `harness/requirements.json` (then 743 rows: 704 implemented, 39 open). Re-counted 2026-12-16 on main `c3da8e1`: 807 rows, 768 marked implemented, 39 open, all 39 open rows V1 and listed below. Re-counted 2026-12-21: 1082 rows, 1043 marked implemented, the same number open (39). These are counts of ledger rows marked implemented, not product or release completion. `harness/tests/test_release_gates.py` (`test_checklist_names_every_open_requirement`) fails if an open row is missing here. Native GitHub issues are the operational backlog ([BACKLOG.md](BACKLOG.md) is a historical reference); this checklist holds person checks, owner decisions and release gates, and does not decide scope. A source run does not authorise a release; the owner decides publishing.

**How to read it.** `[x]` means execution evidence is recorded. `owner-reported` means the owner said it was done on the stated date and no evidence record (report, log, signed review) is linked: it stays `[ ]` until one exists, and it is never counted as verified. `Source` is the requirement ID in the ledger; `Owner` is the ledger owner stream (or the owner personally for human checks); `Depends on` is the item that must come first. Evidence classes: *harness* (a `harness/evidence` report from `python -m harness verify`), *test* (a named suite), *human* (a signed review record naming reviewer, build digest and observations), *owner-reported* (no record). *needs human sign-off* means no record exists and only a person can make one.

CI links below are for main at `f090814` (before this reconciliation). They show the source and packaging jobs ran there, not that a frozen release candidate was accepted.

`python -m harness release-check` is the machine gate. For each release it needs the required gate IDs exactly once, a typed evidence record per gate, exact artifact digests and an independent reviewer; a generic `passed: true` file certifies nothing. V1 eligibility is not publishing approval, and V2/V3 need an owner-approved freeze record of their predecessor (see `release_status()` in `harness/core.py`; test: `harness/tests/test_release_gates.py`).

## 1. Source gates

| Item | Status | Source | Owner | Depends on | Evidence |
|---|---|---|---|---|---|
| [ ] `python -m harness trace` clean | open for the release revision | HC-43 | Integrator | none | Run on this branch 2026-12-15 (based on `f724ca1`): `passed: true`, no errors. Also [CI verify job on f090814](https://github.com/02perstack/under-new-management/actions/runs/48705265241/job/149714706999) (includes trace). No retained release-revision report. |
| [ ] One full `python -m harness verify` on the integrated branch, every failed log read | open | HC-43 | Integrator | trace | Not run in the #78 reconciliation (trace and unit tests only). [CI verify run 49705693865](https://github.com/02perstack/under-new-management/actions/runs/49705693865) on main `f724ca1` reported success (logs and artifacts not inspected). Earlier: [CI verify job on f090814](https://github.com/02perstack/under-new-management/actions/runs/48705265241/job/149714706999). Run again on the frozen candidate. |
| [ ] Baseline status recorded; sweep items stay `open` until verified | open | HC-43 | Integrator | verify | [baseline-2026-12-05.json](programme/baseline-2026-12-05.json) (source audit, not acceptance) |
| [ ] Ledger reconciled with `harness/scope-reconciliation.json` | open | HC-43 | Integrator | none | [audit-reconciliation-2026-12-05.json](programme/audit-reconciliation-2026-12-05.json); no verified reconciliation record |

## 2. Artifacts

| Item | Status | Source | Owner | Depends on | Evidence |
|---|---|---|---|---|---|
| [ ] One versioned Windows candidate with matching Web and source packages | open | HC-41, AUD-12 | Candidate acceptance | section 1 | [CI package job on f090814](https://github.com/02perstack/under-new-management/actions/runs/48705265241/job/149719773665) built packages and kept manifest and checksums for 30 days; no `artifact-acceptance` record |
| [ ] Packages hold launch guide, workshop materials, support guide, known limitations, third-party notices, Godot licences | open | HC-41 | Candidate acceptance | candidate | automated: `harness/release.py` `check_notices` requires them, the release notes and the whole `Training` folder in the Source, Windows and Web packages (`test_package_content.py`, `test_integrator_scripts.py`); nothing recorded for a release candidate |
| [ ] Source digest and commands recorded in the ledger | open | HC-41 | Candidate acceptance | candidate | `harness/release.py` writes provenance when run ([CI package job](https://github.com/02perstack/under-new-management/actions/runs/48705265241/job/149719773665)); nothing recorded for a release candidate |
| [ ] No saves, credentials, personal factory data or provider billing in any package | open | HC-41 | Candidate acceptance | candidate | automated name and content check `check_private` in `harness/release.py` (`test_package_content.py`), which also reads the game pack file list; the website export in `pages.yml` gets the same check through `check_site` (#1021); needs human sign-off on the candidate |

## 3. Human checks

Items marked *owner-reported* were reported done on 2026-12-07; **no evidence record is linked, so none counts as verified**. To convert one, attach a signed review (reviewer, build digest, observations) and run the gates above.

| Item | Status | Source | Owner | Depends on | Evidence |
|---|---|---|---|---|---|
| [ ] Exact Windows ZIP, clean system, real controls | owner-reported, no evidence record | PX-096 | Candidate acceptance | Windows candidate | owner-reported, no evidence record |
| [ ] Web export parity | owner-reported, no evidence record | PX-097 | Candidate acceptance | Web candidate | owner-reported, no evidence record. Separately, `harness/web_smoke.py` (CI `package` job) checks boot, save, reload, import and export on the exported files at a local subpath; it is not parity and not the hosted address |
| [ ] Maximum-site FPS and responsiveness | owner-reported, no evidence record | PX-099 | Candidate acceptance | candidate | owner-reported, no evidence record. Release-build timings on one machine are in [PERFORMANCE.md](PERFORMANCE.md); they are not acceptance |
| [ ] Fresh player's first 90 seconds, timed; player explains a Ghost comparison | owner-reported, no evidence record | PX-002, PX-006 | Live and review | candidate | owner-reported, no evidence record |
| [ ] Owner visual review of art, motion, equipment tiers | open | HC-25, HC-26, HC-29 | Owner | candidate | needs human sign-off |
| [ ] Screen reader, owner Spanish verification, touch, physical controller | owner-reported, no evidence record | HC-30, AUD-08 (claim set by #42/#10: V1 claims keyboard and mouse only) | Art, accessibility, sound | candidate | owner-reported, no evidence record |
| [ ] Visible window sizes 640×360 and 800×600 | owner-reported, no evidence record | PX-095 | Candidate acceptance | candidate | owner-reported, no evidence record |
| [ ] Blind first sessions, voluntary replay, stoppage diagnosis | owner-reported, no evidence record | PX-091, PX-092, PX-093 | Candidate acceptance | candidate | owner-reported, no evidence record |
| [ ] Independent facilitator session and learning transfer; player journey through the leadership debrief | open | PX-100, PX-080, HC-40, PX-073 (implemented), PX-050 (implemented) | Ghost and Workshops | candidate; independent facilitator | needs human sign-off; implementation of PX-073/PX-050 is not acceptance |
| [ ] Hosted browser and installed Windows: save and resume, import and export, keyboard-only muted play at claimed sizes (audit A16) | open | PX-095, PX-096, PX-097, HC-42 | Candidate acceptance | candidates | needs human sign-off; source tests only: `keyboard_journey_tests.gd`, `document_exchange_tests.gd`, `packaging_tests.gd` |
| [ ] Input responsiveness on the real renderer at high speed with Ghost; wall-clock assertions classified in the concurrency plan (audit A16) | open | PX-099, HC-32, AUD-12 | Candidate acceptance | candidate | needs human sign-off; `performance_tests.gd` and `market_performance_tests.gd` run alone, but the timing assertions in `people_surface_tests.gd` and `speed_tests.gd` are not yet classified |
| [ ] Class save host on two computers: save in one browser, open in another, stale upload refused, revoked code refused; SELF_HOSTING.md steps followed as written | open | ACC-2340, ACC-2343, ACC-2344 | Classroom | candidate | needs human sign-off; source test: `save_host_tests.gd` (one computer, simulated browsers) |
| [ ] Audible QA on exact Windows and Web builds | open | PX-090 | Art, accessibility, sound | candidate | needs human sign-off |
| [ ] Owner review: hero workshop, sectors, crew legibility, process motion, machine recognition | open | PX-021, PX-022, PX-024, PX-026, HC-25, HC-26, HC-29, HF-25 | Art, accessibility, sound | candidate | needs human sign-off |
| [ ] Role and benchmark reviews; specialist scenarios checked with subject experts | open | HC-34, HC-37, HC-38, HC-39, AUD-11 | Ghost and Workshops; Live and review | candidate; subject experts | needs human sign-off; record game benchmarks on the [equivalent-task worksheet](BENCHMARK_TASKS.md) |

## 4. Other V1 ledger rows still to accept

| Item | Status | Source | Owner | Depends on | Evidence |
|---|---|---|---|---|---|
| [ ] Distinct viable strategies per origin, lasting customer and crew consequences, solvency and recovery, changed finale | open | HC-01, HC-08, HC-09, HC-35 | Growth and general management | candidate | needs human sign-off; source tests: `campaign_end_to_end_tests.gd`, `commercial_tests.gd`, `finance_tests.gd`, `regional_network_tests.gd` |
| [ ] Rush Order and Guided First Shift journeys from clean profiles on Windows and Web | open | HC-31, PX-001 | Live and review | candidates | needs human sign-off; source tests: `proof_campaign_tests.gd`, `guided_shift_tests.gd`, `shell_navigation_tests.gd` |
| [ ] One batch stays findable from receiving to dispatch at normal zoom | open | PX-005 | Live and review | candidate | needs human sign-off; source tests: `ui_tests.gd` |
| [ ] Scaled floor from a plan: edit cells, route equipment, round-trip and undo on claimed inputs | open | HC-44 | Build and Sandbox | candidate | needs human sign-off; source tests: `measured_planner_tests.gd`, `site_editor_tests.gd`, `scenario_layout_tests.gd`, `physical_belt_tests.gd` |
| Area templates: route ports and building, aisle, rack, bin hierarchy: moved to V2, not needed for V1 (owner, 21 Dec 2026, #1044) | open, V2 | HF-22 | Build and Sandbox | none for V1 | partial in source (ACC-1507); no evidence for the missing parts |
| [ ] Power-circuit outage takes only the affected machines offline | implemented, not accepted | MF-029 | People, safety and continuity | none | implemented in source: `utility_interruption_tests.gd`, `operations_desk_tests.gd`; no human playtest |

## 5. Owner decisions and scope reconciliation

Recorded answers (decisions, not acceptance):

| Decision | Source | Link | Remaining |
|---|---|---|---|
| Utility loss: power only in V1 | MF-029 | [#5](https://github.com/02perstack/under-new-management/issues/5#issuecomment-7395878541) | MF-029 reworded to power only (owner decision on #78) and marked implemented; air, extraction and waste routes are outside V1 |
| Empty-workshop catalogue: retain balance, explain when each machine pays off | see decision | [#4](https://github.com/02perstack/under-new-management/issues/4#issuecomment-7396009067) | Verify the actual catalogue experience |
| AUD-05 title-origin cancellation | AUD-05 | ledger: implemented | Exact candidate navigation needs acceptance |
| Removed-module decisions and approved methods | see links | [BACKLOG.md](BACKLOG.md), [decision reconciliation](programme/decision-reconciliation.json) | Recorded scope, not new approval |
| Multiplayer, online/cloud saves, rival AI restored at product level | #100, #103 | [#100](https://github.com/02perstack/under-new-management/issues/100#issuecomment-7398208463), [#103](https://github.com/02perstack/under-new-management/issues/103#issuecomment-7398209011) | V1 allocation of each affected variant is not inferred; V2 player profiles deferred; local learner record ([#141](https://github.com/02perstack/under-new-management/issues/141#issuecomment-7443761986)) is separate |
| V1 input claim is keyboard and mouse | HC-30 | [#10](https://github.com/02perstack/under-new-management/issues/10#issuecomment-7395881962) | Screen reader, controller, touch are separate claims |
| V1 includes all open issues (owner, 15 Dec 2026) | HC-43, #78 | [#78](https://github.com/02perstack/under-new-management/issues/78) | Replaces the earlier 1.0/1.x/2 split proposed in `docs/planning/road-to-release.md`; release still needs every gate here |
| Training providers host their own server (owner, 15 Dec 2026) | #1014, #563 | [#1014](https://github.com/02perstack/under-new-management/issues/1014) | The project ships self-hosting instructions; it runs no hosted service |
| Pass marks set per assessment from research, not one universal mark (owner, 15 Dec 2026) | #1016, #102 | [#1016](https://github.com/02perstack/under-new-management/issues/1016) | Research and per-assessment values still to do; instructor override not decided |
| No paid code signing; the launch guide explains the Windows warning (owner, 15 Dec 2026) | #1022 | [#1022](https://github.com/02perstack/under-new-management/issues/1022) | Launch guide updated |
| First release is version 1.0.0 (owner, 15 Dec 2026) | #1018, #1019 | [#1018](https://github.com/02perstack/under-new-management/issues/1018) | `project.godot` stays `build20-dev` until the release freeze; documents then name 1.0.0 |
| All artwork is AI-made (ChatGPT and Claude) and approved for use (owner, 16 Dec 2026) | HC-41, #1020 | [#1020](https://github.com/02perstack/under-new-management/issues/1020#issuecomment-7761898192), [Art/PROVENANCE.md](../Art/PROVENANCE.md) | AI images may not be protected by copyright in some countries; the licence grants only the rights the project holds |

Outstanding gates (leave unchecked until evidence/approval exists):

| Item | Status | Source | Owner | Depends on | Evidence |
|---|---|---|---|---|---|
| [ ] Reconcile original requirement wording, bounded V1 scope, expanded capabilities and the 24 affected generic targets | open | HC-43, #78 | Candidate acceptance | owner release allocation | needs human sign-off |
| [ ] Release-specific evidence: V2/V3 freeze dependencies neither mistaken for V1 evidence nor bypassed | implemented in source, not release-certified | HC-43 | Candidate acceptance | none | test: `harness/tests/test_release_gates.py` (V1 passes with later gates blocked; V2 needs a frozen V1; malformed policy, missing/duplicate gate, stale digest, wrong type, changed package fail closed) |
| [ ] Publishing approval for the exact frozen V1 source/artifacts | open | HC-42, #48 | Owner | all of sections 1–3 | needs human sign-off: an owner-approved `release-freeze` record |

`python -m harness release-check` is expected to stay blocked: all four V1 gates (GAME-ROUTE, GAME-ACCEPTANCE, ARTIFACTS, PLATFORMS) are `open` in `harness/release-gates.json` and no typed evidence record exists.

## 6. Documents

| Item | Status | Source | Owner | Depends on | Evidence |
|---|---|---|---|---|---|
| [ ] [RELEASE_NOTES.md](RELEASE_NOTES.md) and [KNOWN_LIMITATIONS.md](KNOWN_LIMITATIONS.md) read by the owner | open | HC-41 | Owner | final text | needs human sign-off |
| [ ] THIRD_PARTY_NOTICES.md covers every shipped font, art and audio source | open | HC-41 | Candidate acceptance | candidate | automated path cover check (`uncovered_assets`, `test_package_content.py`); origin and licence of each file need human sign-off; the AI artwork decision is recorded (#1020) |
| [ ] LAUNCH_GUIDE.md and SUPPORT_GUIDE.md match the shipped version label | open | HC-41 | Candidate acceptance | candidate | automated: `check_versions` in `harness/release.py` refuses to package unless the release notes, known limitations, launch guide and support guide name the `project.godot` version, and the manifest records it (`test_integrator_scripts.py`, `test_package_content.py`; #1019, #1018); whether each instruction is right needs human sign-off on the candidate |
| [ ] V2 not started until v1 is verified and frozen | rule | HC-43 | Owner | V1 freeze | enforced by `release_status(release='v2')` |
