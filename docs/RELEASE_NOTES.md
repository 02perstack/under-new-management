# Release notes: build20-dev (development preview, not a release)

Under New Management: A Matter of Process, formerly Work in Motion. Nothing has been published, and no V1 release gate is verified ([checklist](V1_RELEASE_CHECKLIST.md)). Read [KNOWN_LIMITATIONS.md](KNOWN_LIMITATIONS.md) before judging anything here. Earlier builds: [builds 10–17](archive/RELEASE_NOTES_BUILDS10-17.md).

## What is in the game
Each item below is in the source; none has been accepted by a person on a release candidate.

- **Learn:** Guided First Shift and a field guide.
- **Play:** Casual Factory, Campaign, Industry Circuit, a daily seeded challenge, Sandbox practice and a market against three computer rivals.
- **Train others:** a workshop scenario library and a timed workshop session for one case.
- **Case files:** method cases and draft method modules, opened from the Learn menu (not reviewed by a subject expert). Twenty-four draft hazard lessons are open; a lesson stays hidden until its three sources are recorded.
- **Instructor screens,** reached from the shift report: learner record, cohort view and a certificate at a pass level; a draft 75-minute introductory session plan ([INTRO_SESSION.md](INTRO_SESSION.md)).
- **Building:** build from the floor with a picture shelf, drag-drawn rooms and a mail-order catalogue.
- **Create:** the site designer and data-only scenario packs.
- Ghost comparisons of two plans under the same starting conditions, with exportable reports.
- Three save slots, an autosave, a backup copy, portable save export and import, and a problem report file.
- English and a Spanish pilot. Keyboard and mouse.
- **Role days:** the production-operator day is playable under Learn; 39 more role days run as data but are not yet interactive player days. All remain draft, not reviewed.
- **Safety management:** ten tabs on the Safety and quality desk: authorised work, resource recovery, work design, ergonomics, emergency drills, a safety walk, rebuilding an event, a team exercise, trying a control and worker ideas (see [KNOWN_LIMITATIONS.md](KNOWN_LIMITATIONS.md)).
- **Production routing:** draw which operations of your product must finish before which, and build new work orders that way.
- **Succession plan:** name and prepare a successor for each delegated duty, and see which minutes of the next shift are uncovered if someone is away.

## Saves from earlier versions
Promise approved by the owner on 19 December 2026 (#1023): every save ever made keeps loading in later versions. Current behaviour, tested in source:
- A save from an earlier format (the original 18 November 2026 campaign save, format 2 and format 3) is migrated to the current format 4 when it loads. Tests: `tests/save_format_tests.gd` with `fixtures/baseline-2026-11-18-campaign-save.json` and the three `fixtures/format2-*-save.json` saves, loaded through an empty slot.
- A save from a newer format is refused, not downgraded. Saves are not promised to open in older versions.
- Not checked on a release package: opening a save made by an earlier published build, because none has been published.

## Changes in the release packaging (2026-12-10)
- The Web page now says so when a game file fails to load, and when the browser blocks storage.
- The game packs no longer contain the project's `docs/` folder or the test save fixtures.
- Packages carry these notes, the known limitations and the whole `Training/` folder as loose files.

## Changes in the release packaging (2026-12-15)
- Packaging refuses to run unless these notes, the known limitations, the launch guide and the support guide name the version in `project.godot`; the manifest records that version.
- The website export gets the same notice and private-data check as the packages before it is uploaded.
- A learning-platform score just under the pass mark (for example 74.999 against 75) now fails instead of rounding up to a pass.
