# Release notes: build20-dev

**For players and trainers.** What is in the current development preview of Under New Management: A Matter of Process, formerly Work in Motion.

This is not a release. Only a [development preview for browsers](https://02perstack.github.io/under-new-management/) is public, and no check on the [version 1 checklist](V1_RELEASE_CHECKLIST.md) is complete. Each feature below is in the source, but no person has accepted it on a finished build. Please read the [known limitations](KNOWN_LIMITATIONS.md) too.

## What is in the game

**Play**
- A guided first shift and a field guide.
- Casual Factory, Campaign, Industry Circuit, a daily challenge, Sandbox practice and a market against three computer rivals.
- The Ghost: your shift beside the same factory with none of your decisions. You can compare two plans from the same start and export the result.

**Build and create**
- Build on the floor from a picture shelf or a mail-order catalogue, and draw rooms by dragging.
- Production routing: draw which operations must finish before which, and build new work orders that way.
- Put doors and windows into walls: **Build → Draw room** ends with a door and a window. Click a floor tile beside a wall; **R** or a right click chooses the next wall. People use a new door at once. A second click on a door walls it up, after a warning; the only way out of a room stays, also when you draw, move or pull another room or a wall in front of it. A door to the yard is still a dock door.
- Pull a wall of a finished room: select the room in Build, click it again, then **Pull the walls on the floor**. Price, minutes and whatever is in the way stand beside it before you press **Build**. Machines stay where they are.
- Watch the building work. While a room is made larger, renovated or taken down, its walls stand, rise or fall in three stages over the minutes that the price named, and nothing new can be put on those tiles. **Room works** names the stage, and **Run on until it is ready** takes the clock to the last minute; it still stops for anything that needs you. A machine or a room you buy counts at once, as before: it is only shown arriving for about a second, and any press ends that. With reduced motion everything stands at once and the walls change when the work is ready.
- Hear what the crew think of a room. While the clock runs, somebody in a room now and then says what they like or miss there: daylight, noise, space, the walk to the break room or the look. It is one sentence an hour at most, and the same one only once a day for a room. Press the sentence, or open **Room works**, to see the count behind it and what would help. The counts are windows to the outside as the drawn floor shows them (the realistic and the 3D floor place theirs a little differently), working machines, free tiles and steps in the game, not measurements of light or sound, and the limits are choices of the game.
- Choose the look of a place in **Room works**: a floor and a wall colour for the room, and one company colour for signs, vehicles and clothing. It is free, is saved with the site and changes nothing else. The company colour is under **Settings** too.
- Keep a gallery of finished places: **Settings → Display and accessibility → Gallery of finished places** takes a picture without the menus and keeps it with a name, the date and the results. The gallery is also under **Create**. An entry opens as a copy in the site designer, with sample orders; shelves and other loose items are not part of a plan. It holds 24 places, says when it is full and deletes nothing by itself. When another plan takes the place of yours in the site designer (a copy, a file, a template), yours is put aside: **New plan → Your earlier plans** opens it again.
- Trace a drawing in the browser too: in the site designer, **Drawings → Plan underlay → Load PNG or JPEG** opens a picture from your computer, with the limits of the desktop version (under 8 MiB, at most 4096 × 4096). The page reads it in place. A second drawing now takes the place of the first one also when the plan was already scaled to it.
- A site designer, scenario packs and a brand pack.
- While a machine follows the mouse in the site designer, arrows show where its work comes from and goes to, and one line estimates how many steps an order gains or loses.
- The site designer and the running floor have the same building keys. On the running floor you can now select several machines with **A**, **L** or **Shift** and a click, and move, turn, copy or remove them as one step, at the usual price of each. In the designer **L** now selects a box (it was **B**).
- **I** picks up a copy of what is under the mouse, in the site designer and on the running floor. The parts you placed last stand first on the shelf. Groups you save in one builder are on the shelf of the other, as pictures.
- After **Test this layout** in the site designer, **Look closer before you build** runs the plan through ten bad days of your choice, such as a blocked walkway or a double order, and names the first one that breaks it. **Walk one shift** follows one worker at eye height in the 3D floor and lists the three places that are hardest on them: out of sight, blind corners, long reaches and walking. It compares places in the game and is not a safety or ergonomic assessment. **What the crew says** puts what each person of the game likes and fears beside the figures of two versions, and prices the change now, on the drawing, and later, day by day on the finished floor. **Print one sheet** saves the plan as one A4 page for somebody who has never seen the game, with the open questions and what the model leaves out.

**Learn (drafts that no subject expert has reviewed)**
- Case files, method modules and hazard lessons. A hazard lesson stays hidden until three checked sources are recorded for it.
- Role days: play one day in one job, from new starter to chief executive. **Learn → Role days** lists all 42 jobs. All are drafts that nobody who does the job has checked.
- Safety management: ten tabs on the Safety and quality desk, covering authorised work, resource recovery, work design, ergonomics, emergency drills, a safety walk, rebuilding an event, a team exercise, trying a control and worker ideas.
- Succession plan: prepare a successor for each delegated duty, and see which minutes of the next shift are uncovered if someone is away.

**Train others**
- A workshop scenario library and a timed workshop.
- Learner record, cohort view and a provisional certificate at a pass level. It records practice and is not an accreditation.
- A draft [75-minute introductory session](INTRO_SESSION.md).

**Everywhere**
- Three save slots, an autosave, a backup copy, portable saves and a problem report file.
- English and Spanish (no native speaker has checked the Spanish). Keyboard and mouse.

## Saves from earlier versions
The aim, approved by the owner on 19 December 2026 ([#1023](https://github.com/02perstack/under-new-management/issues/1023)): every save keeps loading in later versions. What the tests show today:
- A save from an earlier format (the original 18 November 2026 campaign save, format 2 and format 3) is migrated to the current format 4 when it loads. Tests: `tests/save_format_tests.gd` with `fixtures/baseline-2026-11-18-campaign-save.json` and the three `fixtures/format2-*-save.json` saves, loaded through an empty slot.
- A save from a newer format is refused, not downgraded. Saves are not promised to open in older versions.
- Not checked on a release package: opening a save made by an earlier published build, because none has been published.

## Which files work with this version
| File | Version this game reads |
|---|---|
| Save | 1, holding a factory in format 4 (formats before it are upgraded) |
| Scenario | 1 |
| Layout | 1 |
| Layout challenge | 1 |
| Scenario pack | 1 to 2 |
| Assessed role day | 1 |
| Case from your own work | 1 |
| Session pack | 1 |
| Brand pack | 1 |
| Translation pack | 1 |
| Comparison export | 1 |
| Team result | 1 |
| Learner record | 1 |

A file with a higher number was made by a newer game: update the game and open it again. A file with a lower number that is not listed here still opens in the version that made it; saving it again there does not help, because that version writes the same number. In both cases the file is not changed. The game also keeps files for itself (practice notes, blueprints, the pack library, class and market sessions); they are not meant to be moved between versions, and a newer one is not promised to open.

## How the packages are made
- The Web page now says so when a game file fails to load, and when the browser blocks storage.
- The game files do not contain the project's `docs/` folder or test saves.
- Packages carry these notes, the known limitations and the whole `Training/` folder as loose files.
- Packaging refuses to run unless these notes, the known limitations, the launch guide and the support guide name the version in `project.godot`; the manifest records that version.
- The website export gets the same licence and private-data checks as the packages.
- A learning-platform score just under the pass mark (for example 74.999 against 75) fails. It is not rounded up.

Earlier builds: [builds 10 to 17](archive/RELEASE_NOTES_BUILDS10-17.md).
