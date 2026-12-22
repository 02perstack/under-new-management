# Known limitations: re-check records from December 2026

> **Archived 22 December 2026.** Records of who re-checked which limitation, and how. They used to be part of [known limitations](../KNOWN_LIMITATIONS.md). Kept as written; some points have changed since. For example, emergency drills and the safety walk now have a menu route.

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
