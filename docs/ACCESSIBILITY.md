# Accessibility

**For players with access needs and the people who support them.** What the game supports today, what proves it and what is missing.

**In short:** the main steps of a shift can be played with the keyboard alone, but not comfortably yet: Space does not always run the shift, and the focus is hard to see. Text in the menus and on the desks can grow to 150%, not more. Motion can be reduced, sounds have captions and keys can be changed. No recorded test of a screen reader, a physical controller or a touch screen exists, and there is no colour-blind mode.

"Tested" means an automated suite in `tests/` checks it headless, with injected input and measured text sizes. No person who relies on assistive technology has reviewed the game. Nothing here claims conformance with any standard. The [rule-by-rule report](ACCESSIBILITY_REPORT.md) compares the game with WCAG 2.2 and shows where it fails.

## Tested

| Feature | Evidence |
|---|---|
| Keyboard-only core loop: title, Sandbox practice, floor cursor select and inspect, build, run, review, save, resume. | `tests/keyboard_journey_tests.gd`, and with sound muted `tests/muted_keyboard_tests.gd` |
| Remapping keys | `tests/keyboard_journey_tests.gd` |
| Focus moves into dialogs and tab cycles stay inside them | `tests/keyboard_journey_tests.gd` |
| Tab leaves every text box, so the keyboard is never stuck | `tests/accessibility_combined_tests.gd` |
| Several things are selected and changed without a drag, with the same keys in the site designer and in Build on the running floor: **A** (then **Enter** on each) or **Shift+Enter** adds what is on the tile in use, **L** selects between two corners, then **R** turns, **M** moves, **Ctrl+C** copies and **Delete** removes them; **Ctrl+Z** and **Ctrl+Y** undo and redo. Each has a button too: beside the plan in the designer, in the **Blueprints** window on the floor. On the running floor a group holds machines only. Keys chosen on the Controls page work in both builders | `tests/builder_actions_tests.gd` |
| **I** picks up a copy of what is on the tile in use, in the site designer and on the running floor; the designer has a button for it too. Each saved group is a picture with its name as text | `tests/builder_repeat_tests.gd` |
| The plan in the site designer grows to 300% with **+** and **-**, the wheel or two buttons, follows the arrow keys, and shows whole again with **Home** | `tests/site_plan_tests.gd` |
| The note about a tile in the site designer stands away from the pointer, also with text of 150% | `tests/site_plan_tests.gd` |
| Largest menu text (24 px, from 16, 20 or 24), large floor text and reduced motion on together: no clipped buttons or labels on the title, the floor, Build and the shift report, in English | `tests/accessibility_combined_tests.gd` |
| The same screens in the smallest and largest supported window (960 × 600, 1920 × 1200 and 1920 × 1080) | `tests/accessibility_combined_tests.gd` |
| The report, business, materials, crew and experiment panels grow with the menu text, and nothing on them is cut off at the largest size (960 × 600 and 1440 × 900). The captions under key figures grow by two points only | `tests/accessibility_combined_tests.gd` |
| Catalogue and crew panels reachable without a mouse | `tests/catalogue_access_tests.gd`, `tests/crew_access_tests.gd` |
| With reduced motion, first person moves in steps instead of gliding | `tests/floor_3d_tests.gd` |
| Captions for alert sounds, with a shape and a word, in English and Spanish | `tests/caption_soundscape_tests.gd` |
| A Back button on every menu except the title | `tests/back_button_tests.gd` |
| English and Spanish text, numbers and money ([limits](#partly-covered)) | `tests/localization_tests.gd`, `localization_coverage_tests.gd`, `localization_money_tests.gd` |
| Theme button text at 4.5:1 contrast in every active state. The colour of the focus ring is at least 3:1 against the cream and sand panels; whether people see it in play is not tested | `tests/theme_contrast_tests.gd` |
| An open page has the screen, the mouse and the keyboard to itself: Tab stays in it, no key changes the floor behind it, and Escape goes back to the floor with the focus on a control. Ten pages, the build catalogue and six pages for instructors, in four windows, in English and in Spanish with large text. The countdown of a team that prepares stays in view beside each of them | `tests/overlay_tests.gd` |
| What lies over the floor leaves its words whole: the words of a floor view, the names of areas, the message line, and the bottom row while a workshop runs. Three windows from 1440x900 to 800x500, English and Spanish, normal and large text. Measured from positions; [pictures of 31 December 2026](media/pages-and-floor.jpg) show three windows | `tests/floor_clear_tests.gd` |
| A control with the focus can be seen, moving the focus starts nothing, and the name of a button holds the text on it: menus, top bar, Build and five panels | `tests/focus_rules_tests.gd` |
| Changing a field, a tick, a number or a list opens nothing, starts nothing and keeps the focus in its row: five menu pages, top bar, Build and five panels. A hint stays while the pointer rests and closes with Escape | `tests/input_rules_tests.gd` |
| A room can be drawn with clicks instead of dragging | `tests/focus_rules_tests.gd` |
| No colour stands alone: each colour that depends on a state has a shape, a pattern or a word, and no text points by colour alone ([the places](#colour-is-never-alone)) | `tests/colour_cues_tests.gd` |
| Menus, HUD and five panels have no unnamed focusable control | `tests/screen_reader_tests.gd` |

## Container terminal with the keyboard

Tab and the arrow keys reach every lane, stack, the train and each waiting driver; Enter chooses and places. On the start page, the result and the journey of a container the up and down arrows also scroll the text, and on every menu page Page Up and Page Down do. `tests/terminal_keys_tests.gd` plays a whole shift from the Play page to the next shift with key events only. No person has tried it yet, and nobody has reviewed the Spanish of these pages ([#1906](https://github.com/02perstack/under-new-management/issues/1906)). The first shift gives one hint at a time, which a button switches off; in a small window a new hint stands in the line above the button, and moves above the yard when other words take that line. No new player has been watched ([#2248](https://github.com/02perstack/under-new-management/issues/2248)).

## Colour is never alone

Until December 2026 these places told something by colour only. Each now has a second sign ([#1687](https://github.com/02perstack/under-new-management/issues/1687)).

| Place | Before | Now also |
|---|---|---|
| Container terminal: the train of a container, and what is buried | new in January 2027 | the letter in the name and a shape before it (square, diamond, plus, triangle pointing up, two bars for the road), named on the page; a triangle with a number, “!”, “?”, a dot and a line through the name |
| A tile where a machine, a room or a pasted layout does not fit | red | a cross |
| Placement findings around a machine | green, gold, red | a cross for a problem, bars for the service side, a ring for the rest |
| Capacity view | red, gold | a cross for stopped or full, a ring for waiting for work |
| Services view | red | a cross, with the reason beside it; bars on the way out |
| Quality view | a coloured outline | the word INSPECTION |
| A belt that stands still | grey | a cross |
| Safety risk on the floor | yellow, red | `!` for medium, `!!` for high |
| Zones in the planner views | three tints | the letters S, H and A, explained in the legend |
| Walking routes | one colour for each person | the person's name on the route |
| Stripes of a machine that is being installed | another colour | they lean the other way |
| Lines and points in a chart | four colours | four markers: the fourth line had the same dot as the first |
| Parts of a bar | colours in the legend | the same number in the bar and in the legend |
| 3D views | the colour of the lamp | the state in words, beside the name of the machine |
| The emergency route in the 3D safety walk | "the green strip" | a strip inside a painted outline |
| A hazard kind that you have noted | another button colour | a tick |
| The box in hand in the diagram builder | another fill | a thicker outline |
| A working machine in the site plan's replay | another fill | the word Working |

All other places had a word, sign or shape already. The full list, line by line, is `PLACES` in `tests/colour_cues_tests.gd`. A new line of code that picks a colour by a condition fails that suite until it is in the list with its second sign.

**Not checked:** nobody who sees colours differently has looked at these marks. The pictures and texts of the lessons in `Training/` are not covered by the suite.

## Known barriers

Each barrier with its state and a way past it. This is the one public list: what a player reports with the [form](https://github.com/02perstack/under-new-management/issues/new?template=access_barrier.yml) becomes an issue, gets a priority and is added here. In the game, **Settings → Something stops me from playing…** gives you the text to paste. Tell us about the place and your equipment, not about yourself.

**Open:** nobody has solved it. **Not tried:** nobody knows whether it stops you. **Fixed:** changed in the current source, and still to be tried by somebody whom it stopped.

| Where | What stops you | Playing with | State | Way past it | Issue |
|---|---|---|---|---|---|
| The whole game | Whether a screen reader can be used at all | Screen reader | Not tried | None known. A reader's text for the floor exists | [#1690](https://github.com/02perstack/under-new-management/issues/1690) |
| Browser edition | It draws its own buttons, so a screen reader may find nothing | Screen reader | Not tried | Use the Windows game, which is not tried either | [#1690](https://github.com/02perstack/under-new-management/issues/1690) |
| The whole game | Flicker was never measured | Eyes sensitive to light | Not tried | None known. Ask somebody to look first. **Motion: Reduced** in the settings stops much of the movement, not all of it for certain | [#1690](https://github.com/02perstack/under-new-management/issues/1690) |
| The floor | Space does not always run the shift | Keyboard | Open | Press Tab until **Run** has the focus, then Enter | [#42](https://github.com/02perstack/under-new-management/issues/42) |
| The whole game | The mark around the control in use is hard to see | Keyboard | Open | None known | [#42](https://github.com/02perstack/under-new-management/issues/42) |
| The whole game | A hint closes when the pointer moves onto it, so a magnifier may not reach all of it | Large text | Open | None known | [#42](https://github.com/02perstack/under-new-management/issues/42) |
| Menus and desks | Text grows to 150%, not more | Large text | Open | A magnifier of the system, such as Windows key and + | [#42](https://github.com/02perstack/under-new-management/issues/42) |
| Lessons | Japanese and other foreign words are not marked as such | Screen reader | Open | None known | [#1690](https://github.com/02perstack/under-new-management/issues/1690) |
| The whole game | Controllers, switches and voice control | Anything but keyboard and mouse | Not tried | Equipment that acts as a keyboard may work | [#42](https://github.com/02perstack/under-new-management/issues/42) |
| Warnings, charts and routes | Some were told by colour only | Colour vision | Fixed | [What stands beside each colour](#colour-is-never-alone) | [#1687](https://github.com/02perstack/under-new-management/issues/1687) |
| Drawing a room | It seemed to need dragging | One switch or a shaky hand | Fixed | Click each tile, then **Build** | [#42](https://github.com/02perstack/under-new-management/issues/42) |
| Top bar, Spanish, small window | The cash and on-time boxes were cut off | Large text | Fixed | – | [#1423](https://github.com/02perstack/under-new-management/issues/1423) |

No session with disabled players has been held. The [plan for such sessions](ACCESS_SESSIONS.md) says who to invite, what everybody tries and what is written down.

## Partly covered

- **Controller and touch:** with simulated input only. `tests/controller_tests.gd` opens every pop-up menu on the floor and one question: A picks, B closes. `tests/device_shift_tests.gd` plays the guided first shift from the title to the last delivery, saves it and loads it, once with controller buttons and once with one finger. Prompts for placing, the floor cursor, photo mode, the 3D view and the first shift name what a finger or a controller has; the names of keys on buttons, as in **Run [Space]**, stay. The owner reported a check of touch and a controller on 2026-12-07 **without a record of the device or the result**, so it proves nothing. Criteria 3 and 4 of #2181 and #2182 stay open until a named person, a device and a date are written down. The V1 claim stays keyboard and mouse ([known limitations](KNOWN_LIMITATIONS.md)). [What still needs a mouse or a keyboard](#what-still-needs-a-mouse-or-a-keyboard) is listed below.
- **Spanish:** `localization_coverage_tests.gd` reads the source and fails when on-screen text has no Spanish entry. It also compares the main screens in both languages, but leaves out the text of the shift report, the status of materials and the crew notes, so English can still appear there. The game's own note in Settings says that reports and order lists are in English; nobody has gone through every screen to settle it ([#1004](https://github.com/02perstack/under-new-management/issues/1004)). The owner, who is the Spanish reviewer under the [review policy](REVIEW_POLICY.md), reported a check on 2026-12-07 without a record of what was read, so it proves nothing and stays open.

## What still needs a mouse or a keyboard

Read from the source for [#2181](https://github.com/02perstack/under-new-management/issues/2181) and [#2182](https://github.com/02perstack/under-new-management/issues/2182), not found by playing on a device. The guided first shift needs nothing from this list.

**Not possible without one of them:**

| What | Finger | Controller |
|---|---|---|
| Read a hint (the text that appears beside a resting pointer) | No | No |
| Take single tiles out of a room while drawing it (right click or Ctrl) | No: **Cancel placement** and draw again | No: the same |
| Type a name, a number or a search | Only with an on-screen keyboard of the system, which nobody has tried; the browser version opens none | No |
| Choose a file in the window of the system | Not tried | No |
| Change a key under **Controls and shortcuts** | No | No |
| Change the size of a room or area before it is placed, or move a wall of a room that stands (drag, or **[** and **]**) | Yes: by dragging | No: a room gets its usual size, and a wall stays where it is |
| Open the instructor's panel of a workshop session (Shift+F8, `game/ui/live_exercise_ui.gd`), also to give the controls back early | No | No |
| Point at the danger on a 3D model in a hazard lesson | Yes: a tap | No: **Show the danger** shows it |

**Every other use of the right button, the wheel, a resting or dragged pointer or a held key that was found in the source** has a second way:

| Mouse or held key | Second way | Source |
|---|---|---|
| Right click turns what you place | **Rotate** | `game/ui/floor_camera.gd` |
| The pointer over a tile shows what you place there and whether it fits | A finger's first tap shows it, a second tap on the same tile places it; the floor cursor shows it under itself | `game/ui/floor_camera.gd` |
| Holding Shift while placing keeps the same machine, item, room or copy in hand | Take it again: its picture on the shelf of **Build**, or **Copy** under **Blueprints** | `game/ui/floor_camera.gd`, `game/ui/placement_tool.gd` |
| Shift goes back through the things that share a tile | Going on leads round to the first again | `game/ui/floor_camera.gd` |
| Dragging the floor moves it | One finger; the floor cursor takes the view along | `game/ui/floor_camera.gd` |
| Holding Alt shows the numbers of a large crew on the floor | A tap on a person, or a choice in **Crew**, shows that person's number, one at a time | `game/render/floor_painter.gd` |
| Wheel, middle button | **+** and **−**; two fingers on the floor | `game/ui/floor_camera.gd`, `game/planner/site_editor.gd` |
| Shift and click adds to the selection | **Select several**, on the running floor under **Blueprints** | `game/ui/floor_camera.gd`, `game/planner/site_plan.gd` |
| Ctrl and drag copies a machine | **Copy** under **Blueprints** | `game/ui/floor_camera.gd` |
| Right click lets go in the site designer | Choosing another tool | `game/planner/site_plan.gd` |
| Resting on a mark on the floor names it | A tap, or the floor cursor and A, explains it | `game/ui/floor_signals.gd`, `game/ui/inventory_surface.gd` |
| Resting on **Remove** shows what goes | The mark is there while the button has the focus | `game/main.gd` |
| Resting on a word explains it | Pressing the word | `game/ui/glossary.gd` |
| Resting on a place, page or card lights it up | Nothing is lost: pressing it works | `game/render/campaign_map_art.gd`, `game/ui/build_catalogue_ui.gd`, `game/ui/catalogue_print.gd` |
| Wheel turns the pages of the catalogue | The page buttons | `game/ui/build_catalogue_ui.gd` |
| Dragging in the site designer draws, moves a machine, or brings a card to the plan | A finger drags too; with a controller choose the card, then A on the tile | `game/planner/site_plan.gd`, `game/planner/site_editor.gd` |
| Dragging, right button or wheel in the 3D views | One finger or **Turn left** and **Zoom in**; in first person the walking pad or the sticks | `game/ui/workshop_3d.gd`, `game/ui/floor_3d.gd` |
| Holding an arrow key or W A S D moves the 3D view | Two fingers, or the right stick of the first controller; in first person the walking pad or the left stick | `game/ui/workshop_3d.gd`, `game/ui/floor_3d.gd` |

`harness/tests/test_input_ways.py` fails when a source file starts to use one of these and is not named here. It looks at files, not at each use: a new use in a file that is already named is not noticed.

## Gaps (not built or not verified)

- **Screen reader:** the status line is a polite live region, the keyboard floor cursor names what is under it, and a floor reader lists every machine with its tile and state. The owner reported a check on 2026-12-07 without a record of the screen reader or the result. No record exists of a person who tried one, so nothing is claimed and the check stays open ([#231](https://github.com/02perstack/under-new-management/issues/231)).
- **Physical controller and touch screen:** the owner reported a check on 2026-12-07 without a record of the device or the result. No record exists of a person who tried one. The person, the device and the date will be written here.
- **Colour-blind or high-contrast mode:** neither exists; the only contrast setting is for the floor grid. Colour always has [a second sign](#colour-is-never-alone). Theme buttons and the lines of the charts are checked for contrast; floor colours are not.
- **Sound:** no review of the captions with deaf or hard-of-hearing players has been done.
- **Text sizes above 24 px (150%),** zoom of the floor drawing, and dyslexia-friendly fonts: not offered.
- **Browser edition:** only desktop Chrome is exercised by the automated smoke test. Phones and tablets are not verified. One short lesson, `Training/Phone-Lesson.html`, is laid out for a phone and one thumb; it was tried at simulated screens from 320 pixels wide and with text twice as large, not on a real phone.
- **Windows below 960 × 600:** the visible 640 × 360 and 800 × 600 sizes are not verified.
