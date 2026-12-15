# Visual consistency review (against the new catalogue)

Screens captured at 1440x900: main menu, workshop floor + HUD, Crew (staff file), Operations desk, pause menu. Not captured: Inventory, Report, Save, Orders, Settings, shift summary, workshop/training screens.

## What already holds together
- Cream cards with a thick ink outline and hard drop shadow, orange primary, teal secondary. The catalogue now uses the same buttons, tab outlines and palette.
- Crew "staff file" already has a physical idea (clipboard, ruled paper). It is the closest sibling to the catalogue.

## Gaps, most visible first
1. **Pause menu / dialogs are plain.** "Shift paused" is a flat cream box with seven identical full-width buttons. No paper, no hierarchy: Resume should be the orange button, Quit last and quiet. Biggest gap from the catalogue.
2. **Operations desk and other report screens are flat grey panels** with the same button everywhere ("Materials and purchasing" looks identical to "Back to floor"). Needs section headings in the serif/print voice, one primary action per section, "Not now" text as muted notes not body copy.
3. **Two type voices.** Baloo headings plus Nunito body in the game; the catalogue uses STIX serif. Either keep serif only for "paper" things (catalogue, order forms, job tickets, staff file) or pick one. Suggest: serif for anything that is a printed document.
4. **Floor HUD is the strongest piece but has loose ends:** the Job Ticket is a dark box with tiny text (should be the paper ticket from the catalogue's order slip); the two bottom buttons "Alerts" / "What is happening?" are oversized plain cream bars; the hint line under them is a separate pill; speed buttons 1x..60x are washed out when paused.
5. **Crew screen:** body text in the right panel is small and dense; the four stat cards use icons in different colours without a clear rule; rule lines don't align with the text rows.
6. **Main menu:** good. Small issues: the "Continue" save thumbnail is a dark nearly-empty tile, and "Learn/Play/Train/Create" use four different tints with no legend.
7. **The new catalogue is now the most detailed screen in the game.** Reusing its pieces (paper texture, slip, stamp, tabs) for Orders, Business and shift summary would make the set feel like one world.

## Suggested order
1. Shared "paper" helpers (move catalogue_print.gd's slip/paper/stamp into UiTheme).
2. Pause menu and dialogs.
3. Job ticket and HUD bottom bar.
4. Operations desk / Business / Orders as ledger pages.
5. Crew polish.
