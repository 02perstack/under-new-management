# Known limitations

Position on 2026-12-20 (build20-dev, integrated game tree from #1383, `c3c0855`; dates of individual observations are retained below). This is not a release. Native GitHub issues are the backlog; the [V1 checklist](V1_RELEASE_CHECKLIST.md) holds the person checks and gates. Earlier findings and sweep history are in this file's git history.

Two separate measures, never combined into a completion figure: **implementation** (`harness/requirements.json`: 1128 rows, 1089 marked implemented, 39 open) and **acceptance** (revision-bound harness records plus human review; no V1 release gate is verified). Some human checks are owner-reported as done on 2026-12-07 with no evidence record; they are not counted as verified.

## Speed on a large site
Measured on one developer machine only; figures and method in [PERFORMANCE.md](PERFORMANCE.md). No worker count is claimed as supported, and no minimum hardware is established.

The largest sample site (50 workers) **does not hold 60 frames a second in the browser** while running: about 36 at 1× and 14 at 60×, in a release build on a machine with integrated graphics (paused it does). At 60× game time passes far slower than the setting says. The Windows release build has been timed only without a renderer, where the simulation work for one frame at 60× alone (median 44 ms) is already too slow for 30 frames a second.

## Browser edition compared with Windows
- Saves live in the browser's storage for one web address. Clearing site data, private windows or a changed address lose them. Windows and browser saves are separate; move one with **Export portable save…** and **Import portable save…**.
- Where Windows opens a file window, the browser downloads the file, and opening a file shows a small "Open JSON file" box on the page first.
- The browser's title menu has no **Quit**.
- If the browser blocks storage, the page says so and saves are lost when it closes.
- Only Chrome is exercised by the automated smoke test (keyboard, software rendering, local address). Edge, Firefox, Safari, phones, tablets, touch, sound and a hosted address are not verified. No public browser address exists yet.

## Built but not reachable from a menu
These exist in the source and pass their tests, but a player cannot open them from a menu yet ([#1041](https://github.com/02perstack/under-new-management/issues/1041)).
- **Role days:** 40 roles run as data. The production-operator day is playable from **Learn → Role days (draft, not reviewed)**. The other 39 do not yet have interactive decision moments and are not on that menu ([ROLE_DAYS.md](ROLE_DAYS.md), [#451](https://github.com/02perstack/under-new-management/issues/451)).
- **Safety manager systems:** all ten tabs, including emergency drills ([#448](https://github.com/02perstack/under-new-management/issues/448)) and the safety walk ([#533](https://github.com/02perstack/under-new-management/issues/533)), open from **Safety and quality desk → Safety management**. Nobody has played the six newest. Safety content is draft; automated UI tests are not qualified safety review.
- **Module and plant hazard attempts** are not written to the learner record. Case files and method modules open from **Learn**. **Plant hazard lessons** are hidden until each records three checked university or professional-institute sources ([#1224](https://github.com/02perstack/under-new-management/issues/1224)); today 24 do, and none has been reviewed by a qualified person.
- **Drawing your operations** ([#989](https://github.com/02perstack/under-new-management/issues/989)) lets the player re-order operations and add their own. Work the customer pays for cannot be taken out, a customer order runs one operation at a time, and a product joined from subassemblies keeps its own order.

## Seen in scripted play, not yet checked by a person
Bots and scripts played these on 2026-12-14 ([proposals, section 11](planning/player-fun-and-safety-proposals.md)). A human playtest may differ.
- Difficulty (Supported, Standard, Hard) changes starting cash, crew morale thresholds and the cash bridge, but not breakdowns, order volume, due dates or supplier delay.
- Shift events become rare after the third or fourth shift for a competent player.
- Maintenance work orders need someone with the maintenance role, and an ordinary campaign cannot hire one yet. The page says so and does not offer them.
- Closing the game during a quarter or year in the market loses that round. The market reopens at the end of the last finished one ([#166](https://github.com/02perstack/under-new-management/issues/166)).
- Only scenario shifts can be replayed with a late supplier; Friday Rush keeps no opening, so it offers no different question ([#435](https://github.com/02perstack/under-new-management/issues/435)).
- Campaign and Market orders delivered after their promise now pay 70% ([#1359](https://github.com/02perstack/under-new-management/pull/1359)); other modes retain full payment.
- Today's challenge and two of the three Industry Circuit districts pass with no input. Whether the First Shift does is disputed and needs a re-check.

## Not verified (needs a person)
- Screen reader, physical controller and touch. V1 claims keyboard and mouse only.
- Spanish: a pilot not yet verified by the owner, who is the Spanish reviewer under the [review policy](REVIEW_POLICY.md). No native speaker has checked the wording, including the facilitator notes and the names on the floor. Some screens still show English, and names typed into a case, such as orders and people, stay as written.
- Fresh-player sessions, facilitator session and learning transfer, balance (checked by scripted runs only).
- Owner review of art, motion, equipment tiers, crew legibility and sound.
- The exact Windows ZIP on a clean system. Only Windows 11 on the developer's machine has been exercised.
- The visible 640×360 and 800×600 window sizes.

## Scope (owner decisions)
- Out of V1: procedural generation (the seeded challenge stays), player XP, a separate research tree, voice acting, spatial audio, live ops. Player profiles are deferred to V2.
- Utility loss affects power only ([#5](https://github.com/02perstack/under-new-management/issues/5#issuecomment-7395878541)).
- Multiplayer, online saves and rival AI were brought into scope at product level (#100, #103); the owner has since put all open issues in V1 (15 December 2026).

## Earlier limitations re-checked (#1039)
Re-checked on main at 8f4d3d9 (2026-12-15); each is fixed and covered by a passing headless suite, so none is listed above. Automated checks only, not a person's review.
- Upkeep on upgrades and site items: `tests/core_build10_tests.gd` (invested value and carrying cost include upgrades and site items).
- Floor text that ignored Larger floor text: `tests/floor_look_tests.gd` (vehicle, dock and truck captions) and `tests/polish_ui_tests.gd` (station, badge, door and dispatch captions).
- Site keys M, Delete, `[` and `]` that could not be remapped: `tests/polish_ui_tests.gd` (remappable with W, Q and E; pushed key events follow the new key).
- Small preflight text at 800×600: `tests/scenario_preflight_tests.gd` (text at least 16 px at 800×600). Seeing it at that window size still needs a person (above).

## Re-check for #1019 (2026-12-17, `main` at `ccc9c61`)
Source reading and headless suites on one Windows 11 computer, by an AI agent. Not a release build and not a person's review.
- Re-checked and corrected above: role-day count; layout comparison (reachable from the site designer's traffic study) and shift change time (reachable from the shift plan, `tests/shift_plan_tests.gd`), both removed from the unreachable list; case files and modules on Learn (`tests/learn_path_tests.gd`).
- Re-checked and unchanged: role days and safety manager systems have no screen; item revision has no caller; module attempts are not recorded; the browser title menu has no Quit; a late market order pays 70%. The four suites named under #1039 pass again.
- Re-checked for #1041 (2026-12-19, `main` at `5111145`, AI agent): item revision now has a route (New revision on production routing, `tests/revision_editor_tests.gd`) and is removed from the unreachable list.
- Re-checked on 2026-12-20 against #1383: the role-day menu exposes the production-operator day (one of 40; `role_day_screen_tests.gd` and the role data). The Safety management page exposes authorised work, resource recovery, work design and ergonomics (`safety_management_tests.gd`, `safety_recovery_screen_tests.gd`, `safety_psychosocial_screen_tests.gd`, `safety_ergonomics_screen_tests.gd`); these suites passed in the full integration verify (368/368). Emergency drills and the safety walk still have no dedicated menu route. No human review is claimed.
- Not re-checked here: every frame rate and timing figure, browser behaviour in a browser, the scripted-play findings, and everything under "needs a person". Each limit still has to be re-checked on the frozen release build.

## Open in the requirement register
Of the 39 open rows, 38 are V1: mostly acceptance by a person on a release candidate. The other is HF-22 (area templates), which is only partly built and was moved to V2 by the owner on 21 December 2026. All 39 are listed in the [V1 checklist](V1_RELEASE_CHECKLIST.md).
