# Known limitations

Position on 2026-12-16 (build20-dev). This is not a release. Native GitHub issues are the backlog; the [V1 checklist](V1_RELEASE_CHECKLIST.md) holds the person checks and gates. Earlier findings and sweep history are in this file's git history.

Two separate measures, never combined into a completion figure: **implementation** (`harness/requirements.json`: 807 rows, 768 marked implemented, 39 open) and **acceptance** (revision-bound harness records plus human review; no V1 release gate is verified). Some human checks are owner-reported as done on 2026-12-07 with no evidence record; they are not counted as verified.

## Speed on a large site
Measured on one developer machine only; figures and method in [PERFORMANCE.md](PERFORMANCE.md). No worker count is claimed as supported, and no minimum hardware is established.

The largest sample site (50 workers) **does not hold 60 frames a second in the browser** while running: about 36 at 1× and 14 at 60×, in a release build on a machine with integrated graphics (paused it does). At 60× game time passes far slower than the setting says. The Windows release build has been timed only without a renderer, where the simulation work for one frame at 60× alone (median 44 ms) is already too slow for 30 frames a second.

## Browser edition compared with Windows
- Saves live in the browser's storage for one web address. Clearing site data, private windows or a changed address lose them. Windows and browser saves are separate; move one with **Export portable save…** and **Import portable save…**.
- Where Windows opens a file window, the browser downloads the file, and opening a file shows a small "Open JSON file" box on the page first.
- The browser's title menu has no **Quit**.
- If the browser blocks storage, the page says so and saves are lost when it closes.
- Only Chrome is exercised by the automated smoke test (keyboard, software rendering, local address). Edge, Firefox, Safari, phones, tablets, touch, sound and a hosted address are not verified. No public browser address exists yet.

## Not verified (needs a person)
- Screen reader, physical controller and touch. V1 claims keyboard and mouse only.
- Spanish: a pilot not yet verified by the owner, who is the Spanish reviewer under the [review policy](REVIEW_POLICY.md). Some screens still show English.
- Fresh-player sessions, facilitator session and learning transfer, balance (checked by scripted runs only).
- Owner review of art, motion, equipment tiers, crew legibility and sound.
- The exact Windows ZIP on a clean system. Only Windows 11 on the developer's machine has been exercised.
- The visible 640×360 and 800×600 window sizes.

## Scope (owner decisions)
- Out of V1: procedural generation (the seeded challenge stays), player XP, a separate research tree, voice acting, spatial audio, live ops. Player profiles are deferred to V2.
- Utility loss affects power only ([#5](https://github.com/02perstack/under-new-management/issues/5#issuecomment-7395878541)).
- Multiplayer, online saves and rival AI were brought into scope at product level (#100, #103); the owner has since put all open issues in V1 (15 December 2026).

## Open in the requirement register
The 39 open rows are all V1 and are listed in the [V1 checklist](V1_RELEASE_CHECKLIST.md): mostly acceptance by a person on a release candidate, plus HF-22 (area templates), which is only partly built.
