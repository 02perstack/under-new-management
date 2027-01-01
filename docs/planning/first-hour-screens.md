# What a new player sees in the first hour

**For maintainers.** This page counts what stands on each main page, says what waits for a new player (#1699), and describes the small floor that stands before any lesson (#1702). No new player has been watched with it yet, so the choice of what waits is a guess.

## The count

Buttons on each page at a first launch on Windows, with no saved game. `tests/calm_start_tests.gd` holds the same numbers and fails when they change.

| Page | Buttons in all | A new player sees | Waits behind **Show everything** |
|---|---|---|---|
| Title | 9 | 6 | Create, Load game, Credits |
| Learn | 12 | 7 | Method modules, Role days, My next cases, My decisions and rules, My practice journal |
| Play | 8 | 4 | Industry Circuit, Today's challenge, Market, Play together |
| Train others | 8 | 5 | Run a live exercise, Cohort and course view, Team results |
| Create | 5 | 3 | Make a campaign, Brand pack |
| The floor in the first shift | 44 | 23 | The desks, Lenses, Undo, Redo and Friday Rush in the Menu, and what the lesson itself holds back |

The browser build has no **Quit** and no **Play together**, so both of these pages have one button fewer. Settings and the pause menu are left whole, because people open them to look for something.

## How a player gets the rest

- **Show everything** at the foot of a page brings its other buttons back, for good. It says how many there are.
- **Settings, Menu pages** switches between "only what a new player needs" and "everything" for all pages.
- The title page is whole as soon as there is a saved game, because **Load game** is what a returning player looks for.
- On the floor, **Menu, Full interface** brings everything back. Every game after the first shift has the full interface from the start.
- Somebody who had the game before this change sees no difference.

## Before anything is removed

Nothing has been removed. The game sends nothing home, so nobody can count what players open. To find out what nobody misses, ask players in a [test session](../ACCESS_SESSIONS.md), and let the owner decide. Hidden is not the same as unwanted.
