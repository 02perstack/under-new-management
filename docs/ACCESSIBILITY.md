# Accessibility

**For players with access needs and the people who support them.** What the game supports today, what proves it and what is missing.

**In short:** the main steps of a shift can be played with the keyboard alone, but not comfortably yet: Space does not always run the shift, and the focus is hard to see. Larger text reaches the menus, not the desks. Motion can be reduced, sounds have captions and keys can be changed. Screen readers, physical controllers and touch have not been tried, and there is no colour-blind mode.

"Tested" means an automated suite in `tests/` checks it headless, with injected input and measured text sizes. No person who relies on assistive technology has reviewed the game. Nothing here claims conformance with any standard.

## Tested

| Feature | Evidence |
|---|---|
| Keyboard-only core loop: title, Sandbox practice, floor cursor select and inspect, build, run, review, save, resume. The test clears the focus before it presses Space ([faults](#known-faults)) | `tests/keyboard_journey_tests.gd`, and with sound muted `tests/muted_keyboard_tests.gd` |
| Remapping keys | `tests/keyboard_journey_tests.gd` |
| Focus moves into dialogs and tab cycles stay inside them | `tests/keyboard_journey_tests.gd` |
| Largest menu text (24 px, from 16, 20 or 24), large floor text and reduced motion on together: no clipped buttons or labels on the title, the floor, Build and the shift report, in English | `tests/accessibility_combined_tests.gd` |
| The same screens in the smallest and largest supported window (960 × 600 and 1920 × 1200) | `tests/accessibility_combined_tests.gd` |
| Catalogue and crew panels reachable without a mouse | `tests/catalogue_access_tests.gd`, `tests/crew_access_tests.gd` |
| With reduced motion, first person moves in steps instead of gliding | `tests/floor_3d_tests.gd` |
| Captions for alert sounds, with a shape and a word, in English and Spanish | `tests/caption_soundscape_tests.gd` |
| A Back button on every menu except the title | `tests/back_button_tests.gd` |
| English and Spanish text, numbers and money ([limits](#partly-covered)) | `tests/localization_tests.gd`, `localization_coverage_tests.gd`, `localization_money_tests.gd` |
| Theme button text at 4.5:1 contrast in every active state. The colour of the focus ring is at least 3:1 against the cream and sand panels; whether people see it in play is not tested | `tests/theme_contrast_tests.gd` |
| Menus, HUD and five panels have no unnamed focusable control | `tests/screen_reader_tests.gd` |

## Known faults

Found in play in December 2026 and confirmed in the source. They are tracked in [#42](https://github.com/02perstack/under-new-management/issues/42).

- **Space:** the Run button shows `[Space]`, but when another button has the focus, Space presses that button.
- **Speed:** no key changes the speed, and Tab reaches the speed button only after everything else.
- **Focus ring:** hard to see on the cream top bar.
- **Menu text:** the larger sizes change the menus and settings. The top bar, desks, crew and order pages keep their size.
- **Restore display defaults** resets the window, but not text sizes, motion or grid contrast.
- **Spanish in a small window:** the cash and on-time boxes are cut off ([#1423](https://github.com/02perstack/under-new-management/issues/1423)).

## Partly covered

- **Controller:** `tests/controller_tests.gd` injects controller button events. That is not a physical controller. The V1 claim is keyboard and mouse only ([known limitations](KNOWN_LIMITATIONS.md)).
- **Spanish:** `localization_coverage_tests.gd` reads the source and fails when on-screen text has no Spanish entry. It also compares the main screens in both languages, but leaves out the text of the shift report, the status of materials and the crew notes, so English can still appear there. The game's own note in Settings says that reports and order lists are in English; nobody has gone through every screen to settle it ([#1004](https://github.com/02perstack/under-new-management/issues/1004)). The owner, who is the Spanish reviewer under the [review policy](REVIEW_POLICY.md), has not verified it yet.

## Gaps (not built or not verified)

- **Screen reader:** the status line is a polite live region, the keyboard floor cursor names what is under it, and a floor reader lists every machine with its tile and state. Nobody has tried it with a real screen reader, so nothing is claimed ([#231](https://github.com/02perstack/under-new-management/issues/231)).
- **Physical controller and touch:** not tested.
- **Colour-blind or high-contrast mode:** neither exists; the only contrast setting is for the floor grid. Colour is used with pictograms and text on the floor. Theme buttons are checked for contrast; floor colours are not.
- **Sound:** no review of the captions with deaf or hard-of-hearing players has been done.
- **Text sizes above 24 px,** zoom of the floor drawing, and dyslexia-friendly fonts: not offered.
- **Browser edition:** only desktop Chrome is exercised by the automated smoke test. Phones and tablets are not verified.
- **Windows below 960 × 600:** the visible 640 × 360 and 800 × 600 sizes are not verified.

To report a barrier, open an [issue](https://github.com/02perstack/under-new-management/issues/new/choose) and say what you use and what stopped you.
