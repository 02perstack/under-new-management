# Accessibility report, rule by rule

**For buyers, administrators and players with access needs.** How the game compares with a recognised standard, with the failures as visible as the passes.

| | |
|---|---|
| Version | build20-dev, a development preview, commit `938e19b6ab` |
| Date | 28 December 2026. The changes of [#1511](https://github.com/02perstack/under-new-management/issues/1511) of the same day are included |
| Tested later | 1.4.13 and 3.2.2, on 31 December 2026, on commit `37263e8b66`. The other rules were not tested again on that commit |
| Standard | WCAG 2.2, levels A and AA (proposed, see [below](#which-standard-and-why)) |
| Edition | The Windows game. The browser edition is the same program, drawn on one canvas. |
| Who | A self-assessment by an AI tool (Claude Code) for the project. **No disabled person and no accessibility specialist has tested the game.** |

**Result: the game does not conform.** Of 55 rules it supports 7, partly supports 29 and does not support 4. 1 was not tested and 14 do not apply. This is not a certificate and not a claim of conformance.

**What will stop people most:** text grows to 150% and not to 200%, no screen reader has been tried, and the focus is hard to see.

## How to read the table

- **Supports:** no fault known, and the reason or the test is given.
- **Partly supports:** works in the places named, and fails or was not checked in others.
- **Does not support:** fails.
- **Not tested:** nobody knows. Read it as a failure until somebody has tried.
- **Not applicable:** there is nothing in the game that the rule is about.

**How it was checked:** **A** an automated suite in `tests/`, on a computer without a screen. **S** the names and roles that the source gives to the engine, checked by a suite, without a screen reader. **R** reading the source and using the game. **W** the W3C note on programs. The suites are named in [Accessibility](ACCESSIBILITY.md#tested). All of it ran on Windows 11 with a keyboard and a mouse.

## The rules

| Rule | Level | Result | Why | How | Issue |
|---|---|---|---|---|---|
| 1.1.1 Non-text content | A | Partly supports | Buttons with a picture have a name, tested in menus, the top bar and five panels. The floor is a picture; a floor reader lists each machine in words. Nobody has tried either with a screen reader. | S | [#1690](https://github.com/02perstack/under-new-management/issues/1690) |
| 1.2.1 Audio-only and video-only | A | Not applicable | The game has no recorded speech and no video that carries information. | R | – |
| 1.2.2 Captions (prerecorded) | A | Not applicable | No video with sound. Alert sounds have captions all the same. | A | – |
| 1.2.3 Audio description or alternative | A | Not applicable | No video. | R | – |
| 1.2.4 Captions (live) | AA | Not applicable | No live sound. | R | – |
| 1.2.5 Audio description | AA | Not applicable | No video. | R | – |
| 1.3.1 Info and relationships | A | Partly supports | Controls have names and roles from the engine. Reports are plain text, so headings and tables in them are not marked as such. | R | [#1690](https://github.com/02perstack/under-new-management/issues/1690) |
| 1.3.2 Meaningful sequence | A | Partly supports | The Tab order goes round each tested dialog in reading order. The order inside long desks was not checked. | A | [#42](https://github.com/02perstack/under-new-management/issues/42) |
| 1.3.3 Sensory characteristics | A | Partly supports | No text of the game points by a colour alone; a suite reads them all. Words such as "on the right" and the texts of the lessons were not checked. | A | [#1687](https://github.com/02perstack/under-new-management/issues/1687) |
| 1.3.4 Orientation | AA | Not applicable | A desktop window. Phones and tablets are not claimed. | R | [#545](https://github.com/02perstack/under-new-management/issues/545) |
| 1.3.5 Identify input purpose | AA | **Does not support** | The learner may type a name, and nothing tells the system that the field is a name. | R | [#1690](https://github.com/02perstack/under-new-management/issues/1690) |
| 1.4.1 Use of colour | A | Partly supports | Every place in the game that picks a colour by a state is on a [list](ACCESSIBILITY.md#colour-is-never-alone) and has a shape, a pattern or a word; a suite keeps the list complete. Pictures in the lessons were not checked, and nobody who sees colours differently has looked. | A | [#1687](https://github.com/02perstack/under-new-management/issues/1687) |
| 1.4.2 Audio control | A | Supports | Sound can be switched off in the settings, and the whole core loop was played with it off. | A | – |
| 1.4.3 Contrast (minimum) | AA | Partly supports | Text on every button of the theme has at least 4.5:1. The numbers on the parts of a chart have at least 4.5:1 too. Text drawn on the floor was not measured. | A | [#42](https://github.com/02perstack/under-new-management/issues/42) |
| 1.4.4 Resize text | AA | **Does not support** | Menu text grows from 16 to 24 points, which is 150%, not 200%. The desks grow with it, except the captions under key figures, which grow by two points. At 200%, tried once, the materials and experiment pages were wider than the window. | A | [#42](https://github.com/02perstack/under-new-management/issues/42) |
| 1.4.5 Images of text | AA | Partly supports | Text is drawn as text. Signs in the pictures of the realistic floor were not checked one by one. | R | [#1687](https://github.com/02perstack/under-new-management/issues/1687) |
| 1.4.10 Reflow | AA | Partly supports | Menus and dialogs scroll down in a window of 960 × 600. Tables and the floor need both directions. The narrow width that the rule names was not tried. | A | [#62](https://github.com/02perstack/under-new-management/issues/62) |
| 1.4.11 Non-text contrast | AA | Partly supports | The focus ring has at least 3:1 on the panels. So have the lines of the charts on their paper. Icons and floor marks were not measured. | A | [#42](https://github.com/02perstack/under-new-management/issues/42) |
| 1.4.12 Text spacing | AA | Not applicable | Written for pages whose text style a reader can change. The game has no such page. | R | – |
| 1.4.13 Content on hover or focus | AA | **Does not support** | A hint closes as soon as the pointer leaves its button, so nobody can point at the hint itself, for example to read it with a magnifier. The engine (Godot) closes the hint before the game hears of the movement, so a repair needs hints of the game's own in place of the engine's. The rest holds: it stays while the pointer rests, and Escape closes it. The same Escape also closes the desk under it. | A | [#42](https://github.com/02perstack/under-new-management/issues/42) |
| 2.1.1 Keyboard | A | Partly supports | The core loop, the catalogue and the crew panels work by keyboard alone. Not every desk was tried, and Space does not always run the shift. | A | [#42](https://github.com/02perstack/under-new-management/issues/42) |
| 2.1.2 No keyboard trap | A | Supports | Tab leaves every text box; before this version some kept it. Tested dialogs go round and close with Escape. | A | – |
| 2.1.4 Character key shortcuts | A | Partly supports | Keys can be changed in the settings. Whether that holds for every single-key shortcut was not checked. | A | [#42](https://github.com/02perstack/under-new-management/issues/42) |
| 2.2.1 Timing adjustable | A | Supports | The clock can be stopped at any time and no answer has a time limit. In a class market the instructor decides when a round ends. | R | – |
| 2.2.2 Pause, stop, hide | A | Partly supports | The floor stands still while paused, and motion can be reduced. Whether every small animation stops was not checked. | R | [#42](https://github.com/02perstack/under-new-management/issues/42) |
| 2.3.1 Three flashes | A | **Not tested** | No flashing effect is known. Nobody has measured the picture. | – | [#1690](https://github.com/02perstack/under-new-management/issues/1690) |
| 2.4.1 Bypass blocks | A | Not applicable | Written for sets of pages. The W3C note calls sets of programs extremely rare. | W | – |
| 2.4.2 Page titled | A | Supports | The window and the browser tab name the game. | R | – |
| 2.4.3 Focus order | A | Partly supports | Focus moves into each tested dialog and stays there. Long desks were not checked. | A | [#42](https://github.com/02perstack/under-new-management/issues/42) |
| 2.4.4 Link purpose | A | Partly supports | Buttons say what they do. Links in lesson packs are the author's. | R | [#1690](https://github.com/02perstack/under-new-management/issues/1690) |
| 2.4.5 Multiple ways | AA | Not applicable | Written for sets of pages. | W | – |
| 2.4.6 Headings and labels | AA | Partly supports | Panels and controls have labels. No person has judged whether they are clear. | R | [#1690](https://github.com/02perstack/under-new-management/issues/1690) |
| 2.4.7 Focus visible | AA | Partly supports | There is a ring with enough contrast. In play it was hard to see. | A | [#42](https://github.com/02perstack/under-new-management/issues/42) |
| 2.4.11 Focus not obscured | AA | Partly supports | In the menus, the top bar, Build and five panels, a part of the focused control is always on screen with nothing over it, in two window sizes. Every scroll area follows the focus. Dialogs and the site planner were not checked. | A | [#62](https://github.com/02perstack/under-new-management/issues/62) |
| 2.5.1 Pointer gestures | A | Supports | Everything with the pointer works with one finger or button; no gesture with a path is needed. | R | – |
| 2.5.2 Pointer cancellation | A | Partly supports | Buttons act when released. Placing something on the floor was not checked. | R | [#42](https://github.com/02perstack/under-new-management/issues/42) |
| 2.5.3 Label in name | A | Partly supports | On the same screens the name of a button holds the text on it, in English and Spanish. Dialogs, desks and lessons were not compared. | A | [#1690](https://github.com/02perstack/under-new-management/issues/1690) |
| 2.5.4 Motion actuation | A | Not applicable | Nothing works by moving a device. | R | – |
| 2.5.7 Dragging movements | AA | Partly supports | A machine can be moved with its Move button, and a room can be drawn tile by tile with clicks. Not every tool of the site planner was checked. | A | [#42](https://github.com/02perstack/under-new-management/issues/42) |
| 2.5.8 Target size | AA | Partly supports | Buttons of the theme are 44 points high, more than the 24 that the rule asks for. Marks on the floor get smaller with the view. | R | [#42](https://github.com/02perstack/under-new-management/issues/42) |
| 3.1.1 Language of page | A | Partly supports | English or Spanish is a setting. Whether a screen reader is told which one was not tried. | R | [#1690](https://github.com/02perstack/under-new-management/issues/1690) |
| 3.1.2 Language of parts | AA | **Does not support** | Foreign words, such as Japanese method names, are not marked as another language. | R | [#1690](https://github.com/02perstack/under-new-management/issues/1690) |
| 3.2.1 On focus | A | Partly supports | On the menus, the top bar, Build and five panels, moving the focus changes neither the factory nor the screen. In the catalogue it shows the card and its page. Dialogs and lessons were not checked. | A | [#42](https://github.com/02perstack/under-new-management/issues/42) |
| 3.2.2 On input | A | Partly supports | On five menu pages (title, Play, Settings, Display and Pause), the top bar, Build and five panels, changing a field, a tick, a number or a list opens nothing, starts nothing and keeps the focus in the same row, also when the page is built again. Other menu pages, dialogs, the site planner and the lessons were not checked. | A | [#42](https://github.com/02perstack/under-new-management/issues/42) |
| 3.2.3 Consistent navigation | AA | Not applicable | Written for sets of pages. | W | – |
| 3.2.4 Consistent identification | AA | Not applicable | Written for sets of pages. | W | – |
| 3.2.6 Consistent help | A | Not applicable | Written for sets of pages. | W | – |
| 3.3.1 Error identification | A | Partly supports | A refused step says why in words. Not every form was checked. | R | [#1690](https://github.com/02perstack/under-new-management/issues/1690) |
| 3.3.2 Labels or instructions | A | Partly supports | Fields have labels. No person has judged whether they are enough. | R | [#1690](https://github.com/02perstack/under-new-management/issues/1690) |
| 3.3.3 Error suggestion | AA | Partly supports | Many refusals say what to do instead. Not every form was checked. | R | [#1690](https://github.com/02perstack/under-new-management/issues/1690) |
| 3.3.4 Error prevention | AA | Not applicable | The game makes no legal or financial commitment and submits no test answers. It asks before it replaces or discards a save. | R | – |
| 3.3.7 Redundant entry | A | Supports | Nothing has to be typed twice in one process. | R | – |
| 3.3.8 Accessible authentication | AA | Supports | No sign-in. The codes of a class market can be pasted. | R | – |
| 4.1.2 Name, role, value | A | Partly supports | Menus, the top bar and five panels have no unnamed control. Nobody has tried them with a screen reader. The browser edition draws its own controls, so a screen reader may find nothing there. | S | [#1690](https://github.com/02perstack/under-new-management/issues/1690) |
| 4.1.3 Status messages | AA | Partly supports | The status line announces itself through the engine. Nobody has heard it with a screen reader. | S | [#1690](https://github.com/02perstack/under-new-management/issues/1690) |

## Which standard, and why

**Proposed, not confirmed by the owner (#1800).** Sources read on 28 December 2026.

| Buyers | What they ask for | Source |
|---|---|---|
| Australia | AS EN 301 549 or WCAG 2.1 level AA. Queensland asks for a conformance report less than 18 months old. | [Queensland Government](https://www.forgov.qld.gov.au/service-design-and-delivery/design-public-services/digital-accessibility/buy-accessible-ict-products-and-services), updated 1 December 2026 |
| European Union | EN 301 549. Version 4.1.1 of September 2026 uses WCAG 2.2. In September, version 3.2.1 was still the one that counted in law. | [AccessibleEU](https://accessible-eu-centre.ec.europa.eu/content-corner/news/european-accessibility-standard-en-301-549-has-been-updated-2026-09-07_en), 7 September 2026 |
| United States, federal | Section 508, which uses WCAG 2.0 levels A and AA, for programs too | [US Access Board](https://www.access-board.gov/ict/) |

**Proposal:** WCAG 2.2 A and AA. It holds every rule of 2.0 and 2.1 that is still in force, so one table answers all three. The rule it dropped, 4.1.1 Parsing, is about the code of web pages. A buyer who needs a form gets the international edition of the [VPAT 2.5Rev](https://www.itic.org/policy/accessibility/vpat) (April 2025), filled in from this table. EN 301 549 and Section 508 also have rules beyond WCAG, for example about documents, support and system settings. **Those were not assessed.**

**Rules for web pages, applied to a game.** WCAG speaks of pages. The W3C note [WCAG2ICT](https://www.w3.org/TR/wcag2ict-22/) (11 December 2025) explains how to read it for programs: "page" becomes "program". The note guides, it does not bind. Section 508 leaves out 2.4.1, 2.4.5, 3.2.3 and 3.2.4 for programs; this table does the same, and treats 3.2.6 alike.

## Next

- Disabled players try the game with their own equipment, after [this plan](ACCESS_SESSIONS.md) ([#1690](https://github.com/02perstack/under-new-management/issues/1690)).
- Players who see colours differently look at the shapes and words that now stand beside each colour ([#1687](https://github.com/02perstack/under-new-management/issues/1687)).
- The report is made again before a new version claims a result. A result holds only for the commit named at the top.
