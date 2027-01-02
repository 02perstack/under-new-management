# Version 1 release checklist

**For the owner, and for anyone asking how close the first release is.** It lists what must be true before version 1.0.0 is published, who can confirm each item and what evidence exists.

**Where it stands:** the game is a development preview. A browser preview is public, nothing has been released and no release gate has been passed. Automated checks run on every change to the game, but nearly every item below also needs a person to check a finished release candidate.

- Current counts of implemented and open requirements are in [known limitations](KNOWN_LIMITATIONS.md). They count work, not acceptance.
- Every open requirement must appear on this page; `harness/tests/test_release_gates.py` fails if one is missing.
- Work is tracked in [GitHub issues](https://github.com/02perstack/under-new-management/issues). This page does not decide scope, and passing a check does not authorise a release. The owner decides that.
- Older status notes are in the [archive](archive/release-status-2026-12-16.md).

## What moved to version 2

Decided by the owner on 16 December 2026, except where dated. These issues carry the label `v2-deferred`.

- Later releases (#1048, #1049).
- Screen reader support (#231). Version 1 claims keyboard and mouse only.
- Languages other than English and Spanish (#83, #562, #999, #1002, #1006 to #1013, #1062).
- The rest of area templates (HF-22): route ports per area, and the building, aisle, rack and bin hierarchy (21 December 2026, #1044). The part already built stays in version 1.

Not yet decided: multiplayer, online or cloud saves and rival firms at product level (#100, #103); player profiles (the local learner record, #141, is separate and stays in version 1); and physical controller and touch support.

## How to read it

- `[x]` means there is recorded evidence. No item has it yet.
- **owner-reported** means the owner said it was done, but no report, log or signed review is linked. It stays `[ ]` and never counts as verified.
- **needs human sign-off** means no record exists and only a person can make one.
- **Source** is the requirement ID ([what the prefixes mean](README.md#ids-you-will-meet)). **Owner** is the work stream, or the owner in person. **Depends on** is what must come first.
- Evidence can be a harness report, a named test suite, or a signed human review that names the reviewer, the build and what they saw.

The CI links below are dated examples, mostly for `main` at `f090814`. They show that the jobs ran there, not that a release candidate was accepted.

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
| [ ] Screen reader, owner Spanish verification | owner-reported, no evidence record | HC-30, AUD-08 (claim set by #42/#10: V1 claims keyboard and mouse only) | Art, accessibility, sound | candidate | the owner reported both checks on 2026-12-07 without a record of the screen reader, the pages or the result; open until a named person, a date and what was tried are noted in [ACCESSIBILITY.md](ACCESSIBILITY.md) |
| [ ] Touch screen, physical controller | owner-reported, no evidence record | HC-30, #2181 and #2182 criteria 3 and 4 | Art, accessibility, sound | candidate; after the launch | the owner reported a check on 2026-12-07 without a record of the device or the result; open until a named person, a device and a date are noted in [ACCESSIBILITY.md](ACCESSIBILITY.md) |
| [ ] Visible window sizes 640×360 and 800×600 | owner-reported, no evidence record | PX-095 | Candidate acceptance | candidate | owner-reported, no evidence record |
| [ ] Blind first sessions, voluntary replay, stoppage diagnosis | owner-reported, no evidence record | PX-091, PX-092, PX-093 | Candidate acceptance | candidate | owner-reported, no evidence record |
| [ ] Independent facilitator session and learning transfer; player journey through the leadership debrief | open | PX-100, PX-080, HC-40, PX-073 (implemented), PX-050 (implemented) | Ghost and Workshops | candidate; independent facilitator | needs human sign-off; implementation of PX-073/PX-050 is not acceptance |
| [ ] Hosted browser and installed Windows: save and resume, import and export, keyboard-only muted play at claimed sizes (audit A16) | open | PX-095, PX-096, PX-097, HC-42 | Candidate acceptance | candidates | needs human sign-off; source tests only: `keyboard_journey_tests.gd`, `document_exchange_tests.gd`, `packaging_tests.gd` |
| [ ] Input responsiveness on the real renderer at high speed with Ghost; wall-clock assertions classified in the concurrency plan (audit A16) | open | PX-099, HC-32, AUD-12 | Candidate acceptance | candidate | needs human sign-off; `performance_tests.gd` and `market_performance_tests.gd` run alone, but the timing assertions in `people_surface_tests.gd` and `speed_tests.gd` are not yet classified |
| [ ] Class save host on two computers: save in one browser, open in another, stale upload refused, revoked code refused; SELF_HOSTING.md steps followed as written | open | ACC-2340, ACC-2343, ACC-2344 | Classroom | candidate | needs human sign-off; source test: `save_host_tests.gd` (one computer, simulated browsers) |
| [ ] Audible QA on exact Windows and Web builds | open | PX-090 | Art, accessibility, sound | candidate | needs human sign-off |
| [ ] Owner review: hero workshop, sectors, crew legibility, process motion, machine recognition | open | PX-021, PX-022, PX-024, PX-026, HC-25, HC-26, HC-29, HF-25 | Art, accessibility, sound | candidate | needs human sign-off |
| [ ] Role and benchmark reviews; specialist scenarios checked with subject experts | open | HC-34, HC-37, HC-38, HC-39, AUD-11 | Ghost and Workshops; Live and review | candidate; subject experts | needs human sign-off; record game benchmarks on the [equivalent-task worksheet](BENCHMARK_TASKS.md) |
| [ ] Worker representatives check the case *A copy, please* (#1626, criterion 3) | open | ACC-6800 (implemented) | Training design | needs people who represent workers, and a lawyer for the rule | nobody has checked it; source test: `people_right_tests.gd` |
| [ ] A person who has organised at work checks the case *The table at the gate* (#1634) | open | ACC-6804 (implemented) | Training design | needs a named person who knows the subject | draft by an AI tool, nobody has checked it; source test: `people_right_tests.gd` |
| [ ] A person who has mediated between groups at work checks the case *The list on the door* (#1642) | open | ACC-6805 (implemented) | Training design | needs a named person who knows the subject | draft by an AI tool, nobody has checked it; source test: `people_right_tests.gd` |
| [ ] A qualified adviser on harassment reads the case *After the evening shift*, its warning and the page *Where to find real help* (#1628, criterion 1) | open | ACC-6801 (implemented) | Training design | needs a qualified adviser; the draft was written before one was found | nobody has read it; source test: `hard_scene_tests.gd`. Services in Latin America and other regions are missing, and for 016 in Spain it is open whether harassment at work belongs to it |
| [ ] A qualified adviser approves the list of painful scenes, their warnings and the words of the way out (#1641, criterion 3) | open | ACC-6802 (implemented) | Training design | needs a qualified adviser, for exposed staff a clinical one | nobody has read it; source test: `painful_scene_tests.gd`. The list is in [ROLE_DAYS.md](ROLE_DAYS.md) |
| [ ] A case on unequal chances, written with people who have lived it (#1630, criterion 3), who also read the page *Who got which chance* | open | ACC-6803 (implemented) | Training design | needs people who have lived it | no case has been written, and nobody has read the page; source test of the page: `chances_tests.gd` |
| [ ] A fitter checks the three marks on the failed bearing ring and their causes (`game/sim/failed_part.gd`) | open | ACC-6871, #1688 | Learning | a fitter | needs a person; source test: `failed_part_tests.gd` |

## 4. Other V1 ledger rows still to accept

| Item | Status | Source | Owner | Depends on | Evidence |
|---|---|---|---|---|---|
| [ ] Distinct viable strategies per origin, lasting customer and crew consequences, solvency and recovery, changed finale | open | HC-01, HC-08, HC-09, HC-35 | Growth and general management | candidate | needs human sign-off; source tests: `campaign_end_to_end_tests.gd`, `commercial_tests.gd`, `finance_tests.gd`, `regional_network_tests.gd` |
| [ ] Rush Order and Guided First Shift journeys from clean profiles on Windows and Web | open | HC-31, PX-001 | Live and review | candidates | needs human sign-off; source tests: `proof_campaign_tests.gd`, `guided_shift_tests.gd`, `shell_navigation_tests.gd` |
| [ ] One batch stays findable from receiving to dispatch at normal zoom | open | PX-005 | Live and review | candidate | needs human sign-off; source tests: `ui_tests.gd` |
| [ ] Realistic floor: owner looks at it in a release candidate. Decided on 27 December 2026: a new player on Windows sees it first, and the browser version gets it as a download of its own | open | ACC-5719 (implemented) | Live and review | candidate | needs human sign-off; source test: `real_floor_tests.gd` |
| [ ] First hour: the two scenes without a purpose (the choice of site after The Rush Order, two first buttons on the title) are removed or kept on purpose | open | ACC-6360 | Interface | the owner's decision in #1693 | both still stand, see the [storyboard](planning/first-hour-storyboard.md#scenes-without-a-purpose); source test: `first_hour_words_tests.gd` |
| [ ] Trace a drawing in the browser: the browser test `traced-drawing` opens a drawing, refuses one over the limit and sees nothing leave the page | open | ACC-6531 | Build and Sandbox | a browser build on GitHub | has not run in a browser yet; `harness/web_smoke.py` checks it on GitHub; source tests: `trace_drawing_tests.gd`, `test_web_smoke.py` |
| [ ] A container terminal with 2,000 containers and 100 vehicles stays smooth in the browser | open | ACC-6610 | Interface | a named computer that does nothing else | not measured in a browser; the scene is `tests/terminal_busy.gd`, the command and the desktop figures are in [performance](PERFORMANCE.md#a-busy-container-terminal-2027-01-01) |
| [ ] Two crews race on two computers in one room: one number, two days, the files exchanged, the board read on both | open | ACC-6903 | Candidate acceptance | needs two crews | nobody has done this yet; source test: `crew_race_tests.gd` |
| [ ] A person captures the title, floor and report pictures with a real renderer and approves the first set | open | ACC-6423 | Harness | needs a person | source test: `test_visual.py` |
| [ ] Scaled floor from a plan: edit cells, route equipment, round-trip and undo on claimed inputs | open | HC-44 | Build and Sandbox | candidate | needs human sign-off; source tests: `measured_planner_tests.gd`, `site_editor_tests.gd`, `scenario_layout_tests.gd`, `physical_belt_tests.gd` |
| Area templates: route ports and building, aisle, rack, bin hierarchy: moved to V2, not needed for V1 (owner, 21 Dec 2026, #1044) | open, V2 | HF-22 | Build and Sandbox | none for V1 | partial in source (ACC-1507); no evidence for the missing parts |
| [ ] Power-circuit outage takes only the affected machines offline | implemented, not accepted | MF-029 | People, safety and continuity | none | implemented in source: `utility_interruption_tests.gd`, `operations_desk_tests.gd`; no human playtest |

## After the launch: not needed for 1.0.0

Decided by the owner on 31 December 2026: testers, customers and other outside people come after the launch. These rows stay open and are listed here, but **none of them is a condition for version 1.0.0**.

| Item | Status | Source | Owner | Depends on | Evidence |
|---|---|---|---|---|---|
| The owner authorises a channel, people are heard and the problem table is filled without names | open, after the launch | ACC-6460 | Product | owner's yes; people from outside the project | needs people; materials: `docs/demand/`, `test_demand_documents.py` |
| Each part of a first session is timed and the estimated cost range replaced | open, after the launch | ACC-6463 | Product | a real session | needs people; estimate: `docs/demand/full-cost.md` |
| One volunteer manager agrees consent and keeps the return diary over months | open, after the launch | ACC-6464 | Product | owner finds a volunteer | needs people; blank diary: `docs/demand/return-diary.md` |
| Testers say which moment surprised them, and what they remember the next day | open, after the launch | ACC-6362 | Interface | testers who played the first session | needs people; questions: `Training/Playtest-feedback.md` |
| Finished tasks are recorded with model, result, repeats and time | open, after the launch | ACC-6481 | Harness | a delivery lead records tasks | needs people; blank register: `docs/investment/task-register.csv` |
| Both ways of working are run on the six tasks and every try is recorded | open, after the launch | ACC-6483 | Harness | owner runs the pilot; a reviewer not told the way | needs people; plan: `docs/investment/PILOT.md` |
| One shared case is finished together with the people it is about, who also correct the guide; the owner decides whether co-writers can be paid | open, after the launch | ACC-6084 | Community | people from outside the project | needs people; source tests: `case_library_tests.gd`, `test_contributor_pages.py` |
| A few outsiders react to one unfinished part, and what changed because of it is published | open, after the launch | ACC-6085 | Community | owner decides on showings | needs people; source test: `test_contributor_pages.py` |
| A trainer agrees or changes the five daily habits and reads the situations | open, after the launch | ACC-6313 | Training | a trainer from outside the project | needs people; drafts: `game/data/daily_habits.json` |
| An adviser who supports people after accidents checks the exercise about the week after | open, after the launch | ACC-6708 | Safety management | a named adviser from outside the project | needs a person; draft texts: `game/data/emergency_rehearsal.json`, source test: `week_after_tests.gd` |
| A person who knows fraud by message checks the three false messages and their answers | open, after the launch | ACC-6752 | Training | a named person from outside the project | needs a person; draft texts: `Training/cases/false-messages.json`, source test: `false_message_tests.gd` |
| A person who knows planning software checks the six automatic suggestions and their facts | open, after the launch | ACC-6764 | Training | a named person from outside the project | needs a person; draft texts: `Training/cases/automatic-suggestions.json`, source test: `suggestion_check_tests.gd` |
| A person who knows workplace monitoring checks the case about measuring people | open, after the launch | ACC-6767 | Training | a named person from outside the project | needs a person; draft texts: `Training/cases/watch-agreement.json`, source test: `watch_agreement_tests.gd` |

## 5. Owner decisions and scope reconciliation

Recorded answers (decisions, not acceptance):

| Decision | Source | Link | Remaining |
|---|---|---|---|
| Utility loss: power only in V1 | MF-029 | [#5](https://github.com/02perstack/under-new-management/issues/5#issuecomment-7395878541) | MF-029 reworded to power only (owner decision on #78) and marked implemented; air, extraction and waste routes are outside V1 |
| Empty-workshop catalogue: retain balance, explain when each machine pays off | see decision | [#4](https://github.com/02perstack/under-new-management/issues/4#issuecomment-7396009067) | Verify the actual catalogue experience |
| AUD-05 title-origin cancellation | AUD-05 | ledger: implemented | Exact candidate navigation needs acceptance |
| Removed-module decisions and approved methods | see links | [archived backlog](archive/BACKLOG.md), [decision reconciliation](programme/decision-reconciliation.json) | Recorded scope, not new approval |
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
