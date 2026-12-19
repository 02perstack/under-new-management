# Playtest audit · 19 December 2026

**Blocked.** The Windows execution session disconnected before runtime verification. No capture, timing, audio, accessibility or acceptance results are available. [Triage snapshot](audit/triage-2026-12-19.md) covers 340 issues. Next restore the isolated checkout at 5111145c and prove save isolation before launching the game.

## Recovery

- The owner's local 37626f25 was the sole commit above main. It changes game/ui/shell.gd so market and market_standings use open_previous(). Preserve unrelated unstaged HUD, localisation and test edits. Drive both routes with Back and Escape separately and assert the previous page and keyboard focus.
- For #1346, reconcile the three-speed text with the requested 60× step. Test the first click with the modal present and after dismissal. Log the receiving control, focus owner, mouse filter and pause state before changing input routing.
- Run the status tool read-only and reconcile parent links. #1044 has a V2 remainder despite its label. No new requirement IDs allocated for documentation.
- Set APPDATA, LOCALAPPDATA and XDG data, config and cache roots under harness/runtime/ for every process, including import. Confirm the resolved user directory stays inside the test root. Use synthetic saves only. Capture windowed to scratch outside Git.

## Capture register

Each cell covers a separate language pass. No scores or filenames assigned. Enumerate additional origins from the live selector. Check 960×600, 1152×720 and 1440×900, normal and reduced motion, 1× and 2× text.

| Screen | English | Spanish |
|---|---|---|
| Title | Not captured | Not captured |
| Continue card | Not captured | Not captured |
| Learn | Not captured | Not captured |
| Play and campaign origin selector | Not captured | Not captured |
| Turnaround | Not captured | Not captured |
| Functioning shop | Not captured | Not captured |
| Rush Order | Not captured | Not captured |
| Other origins pending enumeration | Not captured | Not captured |
| Train | Not captured | Not captured |
| Create | Not captured | Not captured |
| Planner | Not captured | Not captured |
| Settings | Not captured | Not captured |
| Credits | Not captured | Not captured |
| Load | Not captured | Not captured |
| First-run floor | Not captured | Not captured |
| Mid-shift floor | Not captured | Not captured |
| Order dialog | Not captured | Not captured |
| Machine inspector | Not captured | Not captured |
| Crew file | Not captured | Not captured |
| Operations desk | Not captured | Not captured |
| Stock terminal | Not captured | Not captured |
| Inventory | Not captured | Not captured |
| Alert board | Not captured | Not captured |
| Build catalogue | Not captured | Not captured |
| Shipping | Not captured | Not captured |
| Machine board | Not captured | Not captured |
| Pause menu | Not captured | Not captured |
| Guided first shift | Not captured | Not captured |
| Site designer | Not captured | Not captured |
| Shift report | Not captured | Not captured |
| End-of-shift debrief | Not captured | Not captured |
| Ghost comparison | Not captured | Not captured |
| Market | Not captured | Not captured |
| Market standings | Not captured | Not captured |
| Save panel | Not captured | Not captured |
| Workshop sessions | Not captured | Not captured |

For each capture record filename, strengths, failure, remedy, cost and impact. Score lighting, contact shadows, sheen, materials, silhouette, atmosphere, grading, sharpness, motion, feedback, sound cues, typography, hierarchy, accessibility and measured frame time. Record unmeasured fields explicitly. Skip 3D geometry, ray tracing, volumetrics, skeletal physics, temporal upscaling and GPU-only effects because this is a 2D GL Compatibility project.

## Provisional reproduction order

These are reported symptoms and requests. No visual ranking is possible yet. The first ten checks prioritise save loss, blocked play and unreliable controls. All ten are blocked on runtime access. Re-rank from observed evidence before implementing visual changes.

- 1. **Brief 6** — Save safety: test and capture runs overwrote the owner's save twice. Confirm no run can write to the real save folder, and add a check that fails if one does.
- 2. **Brief 1** — Top-bar buttons (Build, Crew, Orders, Business, Menu) did not respond in play. Business opened once on a fresh shift. No click events in the logs. Find the cause and fix it, with a driven test.
- 3. **Brief 2** — Market screen soft-lock: Back and Escape do nothing. A fix exists as local commit 37626f25 on feature/1346-floor-topbar-order-dialog. Check it, rebase onto main, and open a PR.
- 4. **Brief 3** — Broken machines cannot be repaired in Functioning shop. The Stock Terminal has no spare-part item, and preventive service ($120, 16 minutes) has no button. Make the repair path reachable from the machine inspector and maintenance board, and show what can be bought in the Stock Terminal.
- 5. **Brief 4** — Clock pauses with no message (10:53, 13:39, 17:18 seen). Show the reason on screen, or remove the auto-pause.
- 6. **Brief 5** — Display freeze: the screen stopped repainting for about 100 seconds at 12x while the sim kept running. Find the cause and fix it, or document it.
- 7. **Brief 10** — Alert board: sub-buttons move after each click, so clicks land on the wrong action. Make the layout stable.
- 8. **Brief 22** — "Pick an order..." tooltip covers Build and Crew. Move it below the top bar.
- 9. **Brief 34** — Experiment panel: closes with one Escape press.
- 10. **Brief 14** — Title menu: cap the Continue save name at 4 lines with an ellipsis, so Settings, Credits and Quit stay visible at 1152x720 and 1440x900.
- 11. **Brief 7** — Late payments: a campaign pays late orders in full; Market pays 70%. Make the modes agree, and make lateness cost something.
- 12. **Brief 8** — Turnaround and Functioning shop give identical shift 1 results. Check whether campaign seeds are shared, and make each scenario distinct.
- 13. **Brief 9** — Rush Order has no difficulty selector. Add one consistent with the other origins.
- 14. **Brief 11** — Investigation view says "No action needed" but offers "Inspect Jules". Remove the contradiction.
- 15. **Brief 12** — End-of-shift report warns that sheet stock is needed but has no buy button. Add one.
- 16. **Brief 13** — Alert flood at shift start (9 to 52 alerts). Group or cap alerts.
- 17. **Brief 15** — Credits body is blank. Fix the render or fill it.
- 18. **Brief 16** — Load screen lists modes, not saves. List real saves with date, minute and mode.
- 19. **Brief 17** — Continue thumbnail is an empty dark square. Render the factory or show the shift number.
- 20. **Brief 18** — Settings: one row style; replace the black-blob display icon and the chat-bubble audio icon.
- 21. **Brief 19** — Learn, Train and Create cards repeat "(draft, not reviewed)". Show one note at the top of each hub instead.
- 22. **Brief 20** — First order dialog: remove the repeated $900 contract line. Reduce it to headline, three facts, Accept order and Not now, with a "More details" toggle.
- 23. **Brief 21** — Speed control: one chip cycling 1x, 4x, 12x, 60x (simple mode: 1x and 4x). Implement Escape (closes the dialog, returns focus to "Choose order") and Enter (accepts). Update the acceptance text to include 60x.
- 24. **Brief 23** — Pause menu: destructive actions (Restart, Return to menu, Quit) get a distinct style and a confirm step.
- 25. **Brief 24** — Operations desk: one caption style, tabs that do not wrap.
- 26. **Brief 25** — Stock terminal: scroll cue and right-aligned numbers.
- 27. **Brief 26** — Shift report: move "Delivery history" off the title bar, split the prose into labelled sections, and give the Ghost buttons context on an empty report.
- 28. **Brief 27** — Alert board empty state: a short all-clear message and a next step.
- 29. **Brief 28** — Build catalogue: one heading typeface for the whole game; shorter price cards.
- 30. **Brief 29** — Market panel: no clipped Contribution column; aligned money columns; checkboxes styled as checkboxes.
- 31. **Brief 30** — Machine board: replace "[ ] Available" with a status dot or icon; explain the grey frame.
- 32. **Brief 31** — Workers: readable at default zoom, with roles visible without clicking.
- 33. **Brief 32** — Label overlaps still open: machine names over callouts at 960x600, the Ghost summary line, the small-window title menu, and English text in the Spanish build.
- 34. **Brief 33** — Missing warnings: customer chasing (#71) and uneven-cycle warnings.
- 35. **Brief 35** — Plant-hazard answers: the shortest option should not be the defensible one by default.
