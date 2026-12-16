# Accessibility

What the game supports today, what proves it and what is missing. "Tested" means an automated suite in `tests/` checks it headless, with injected input and measured text sizes. No person who relies on assistive technology has reviewed the game. Nothing here claims conformance with any standard.

## Tested

| Feature | Evidence |
|---|---|
| Keyboard-only core loop: title, Sandbox practice, floor cursor select and inspect, build, run, review, save, resume | `tests/keyboard_journey_tests.gd` |
| Remapping keys | `tests/keyboard_journey_tests.gd` |
| Focus moves into dialogs and tab cycles stay inside them | `tests/keyboard_journey_tests.gd` |
| Largest menu text (24 px, from 16, 20 or 24), large floor text and reduced motion on together, with no clipped buttons or labels | `tests/accessibility_combined_tests.gd` |
| Smallest and largest supported window (960 × 600 up to 1920 × 1200) | `tests/accessibility_combined_tests.gd` |
| Catalogue and crew panels reachable without a mouse | `tests/catalogue_access_tests.gd`, `tests/crew_access_tests.gd` |
| English and Spanish text, numbers and money | `tests/localization_tests.gd`, `localization_coverage_tests.gd`, `localization_money_tests.gd` |
| Theme button text at 4.5:1 contrast in every state, and the focus ring at 3:1 | `tests/theme_contrast_tests.gd` |
| Menus, HUD and five panels have no unnamed focusable control | `tests/screen_reader_tests.gd` |

## Built, with no dedicated test

- Reduced motion holds crew poses during travel and keeps visible work and cargo states ([Art/README.md](../Art/README.md)). Its only test use is inside the combined suite above.
- A Back button in a fixed corner on every menu and floor panel (pull request 303).

## Partly covered

- **Controller:** `tests/controller_tests.gd` injects controller button events. That is not a physical controller. The V1 claim is keyboard and mouse only ([known limitations](KNOWN_LIMITATIONS.md)).
- **Spanish:** a pilot not yet verified by the owner (the Spanish reviewer under the [review policy](REVIEW_POLICY.md)). Some screens still show English.

## Gaps (not built or not verified)

- **Screen reader:** the status line is a polite live region, the keyboard floor cursor names what is under it, and a floor reader lists every machine with its tile and state. Nobody has tried it with a real screen reader, so there is no claim ([#231](https://github.com/02perstack/under-new-management/issues/231)).
- **Physical controller and touch:** not tested.
- **Colour-blind or high-contrast mode:** none exists. Colour is used with pictograms and text on the floor. Theme buttons are checked for contrast; floor colours are not.
- **Sound as the only cue:** sound captions exist, but no review with deaf or hard-of-hearing players has been done.
- **Text sizes above 24 px,** zoom of the floor drawing, and dyslexia-friendly fonts: not offered.
- **Browser edition:** only desktop Chrome is exercised by the automated smoke test. Phones and tablets are not verified.
- **Windows below 960 × 600:** the visible 640 × 360 and 800 × 600 sizes are not verified.

To report a barrier, open an [issue](https://github.com/02perstack/under-new-management/issues/new/choose) and say what you use and what stopped you.
