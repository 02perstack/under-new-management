# Known limitations

**For players, trainers and reviewers who want to know what is unfinished before they rely on the game.** Version: build20-dev, a development preview and not a release. Edited on 25 December 2026. Points that rest on an older check give its date. V1 means the first release, 1.0.0.

**The short version**

- Large sites run slowly in the browser.
- No subject expert has reviewed the lessons, and no classroom trial is recorded.
- The Spanish has not been checked by a native speaker.
- Ten method modules are held to a [plain-language level](METHOD_MODULES.md#plain-language); the others are not. No newcomer to the subject has read them yet, and no expert has checked the new wording.
- Only keyboard and mouse on one Windows 11 computer have been exercised, in Windows, Chrome and Edge.
- Only a [development preview for browsers](https://02perstack.github.io/under-new-management/) is public. It is not a release, and there is no download.

Checks that need a person are in the [version 1 checklist](V1_RELEASE_CHECKLIST.md). Records of earlier re-checks are in the [archive](archive/limitations-rechecks-2026-12.md).

## How progress is counted

Two separate measures, never combined into a completion figure: **implementation** (`harness/requirements.json`: 2046 rows, 1988 marked implemented, 58 open) and **acceptance** (revision-bound harness records plus human review; no V1 release gate is verified). Some human checks are owner-reported as done on 2026-12-07 with no evidence record; they are not counted as verified.

## Speed on a large site
Measured on one developer machine only; figures and method in [PERFORMANCE.md](PERFORMANCE.md). No worker count is claimed as supported, and no minimum hardware is established.

Since 31 December 2026 the floor shows less detail, step by step, before the game gets slow. What each step gains has not been measured in a browser, so the figures below are from before.

The largest sample site (50 workers) **does not hold 60 frames a second in the browser** while running: about 25 to 36 at 1× and 14 at 60×, in a release build on a machine with integrated graphics (paused it does). At 60× game time passes far slower than the setting says. The Windows release build has been timed only without a renderer, where the simulation work for one frame at 60× alone (median 44 ms) is already too slow for 30 frames a second.

## Browser edition compared with Windows
- Saves live in the browser's storage for one web address. Clearing site data, private windows or a changed address lose them. Windows and browser saves are separate; move one with **Export portable save…** and **Import portable save…**.
- Where Windows opens a file window, the browser downloads the file, and opening a file shows a small "Open JSON file" box on the page first.
- The browser's title menu has no **Quit**.
- The realistic floor pictures (**Settings → Window and performance → Floor pictures**) are a download of their own in the browser version, about 90 MB, because they would make the first download about three times as large. The browser fetches them when you first choose **Realistic** and keeps them with your saves; clearing the site's data removes them, and a new version of the pictures is downloaded again.
- If the browser blocks storage, the page says so and saves are lost when it closes.
- The game itself is a large first download: 84 MB of files, about 44 MB on a server that compresses them, or 15 minutes at 400 kbit/s. The page says so and asks first. After one visit it opens again without a connection if the browser had room for a copy.
- One short lesson, on waiting time in a sewing workshop, is made for a small touch screen and needs no game: `lesson.html` beside the browser game, or `Training/Phone-Lesson.html` in the package. It is a draft. **No real phone has been tried** and nobody who runs a small workshop has checked it ([#1682](https://github.com/02perstack/under-new-management/issues/1682)).
- **Tested at the public address** on 25 December 2026, by a script on one Windows 11 computer, in Chrome 159 and Edge 159: the first shift, save, reload, **Continue**, export and import, and one case file, method module and the role day list. One role day was opened in Chrome. The smoke test of every change uses Chrome only, at a local address.
- **Not tested:** Firefox, Safari, phones, tablets, touch and sound.
- In a window that is squarer than 16:10, such as half a screen, bands stay free above and below the game.

## Partly finished features
These pass their tests, but a player can use only part of them ([#1041](https://github.com/02perstack/under-new-management/issues/1041)).
- **Role days:** All 42 roles can be played from **Learn → Role days**. Each day is a simplification with a few decisions, not training for the job. Nobody who does any of these jobs has checked its day ([ROLE_DAYS.md](ROLE_DAYS.md), [#451](https://github.com/02perstack/under-new-management/issues/451)).
- **3D floor, first person and model library** (**Lenses**): a machine larger than its tiles is drawn smaller, buildings outside are scenery, sector decoration is left out, and nobody has reviewed the models' technical accuracy. First person by touch and by controller was tested with simulated input only, not on a real phone or controller. The free 3D view is for looking only.
- **Several things at once on the running floor:** only machines form a group there; a room or another site item is changed alone. Machines of a group move one after another, so two that would trade places are refused.
- **Walls and looks of rooms:** only a room drawn on the floor in Build can be pulled or given a look, and a painted shape that is no rectangle cannot be pulled. Doors and windows are put in on the running floor; the site designer keeps and shows them. Each site has its own company colour, and carriers' trucks keep theirs. Nobody has looked at these on a rendered floor yet.
- **Layout challenges between players:** they take plain plans only, without belts, painted floors, rooms or drawings. There are four changes of the demand beside the first orders, and the same one can come back. The suite checks one pair of layouts that should change places when the demand changes; other halls are not checked, and no two players have tried it. The game shows who made the better layout, not who made the file.
- **Estimate in the site designer:** the line about steps that follows a machine over the plan takes one order through three stages by the shortest ways. It leaves out waiting, breaks, who is free and orders that skip a stage. On 8 of 10 plans in `tests/builder_outlook_tests.gd` it points the same way as the played shift; it was wrong where the last or second machine moved next to the exit or into the middle. **Test this layout** plays the whole shift.
- **Realistic floor** (new players on Windows see it first, in the browser it is a choice; **Floor pictures** in Settings changes it): the pictures were made on a computer from the project's own models. They show no real maker's machine, and nobody has reviewed their technical accuracy. The site designer and the pictures beside saves keep the drawn style. The floor needs about 440 MB of graphics memory on the largest sample site.
- **Safety management:** all ten tabs, including emergency drills ([#448](https://github.com/02perstack/under-new-management/issues/448)) and the safety walk ([#533](https://github.com/02perstack/under-new-management/issues/533)), open from **Menu → Safety and quality desk → Safety management**. No person is recorded as having played the six newest. The content is a draft that no qualified person has reviewed.
- **Emergency drills that the player leads** ([#1517](https://github.com/02perstack/under-new-management/issues/1517)): the walking pace, the reach of a voice and the hesitations are assumptions, not measurements. The replay draws today's floor, so machines that were moved after the drill stand at their new place. Nobody who knows emergencies has reviewed the texts, and no adviser has checked the exercise about the week after an accident. In a repeated drill the other hour is played, not taken from the roster, and only the first minute changes its hour.
- **Assessed role days:** the game opens them from a file that a trainer keeps, and holds none itself. The file is plain text and not locked, so a learner who has it can read the answers. The learner record is a file on the learner's own device and is not proof of who played.
- **Versions of a role day:** two of the 42 days have numbered versions, one shows reasoning apart from the result, and one has a result that arrives on another day. The range over 12 versions describes this game, not the odds in a real workplace. Results that arrive on another day follow the clock of the device.
- **Going on after a power cut:** case files, lessons, role days and dilemmas open at the last decision ([#1689](https://github.com/02perstack/under-new-management/issues/1689)). A shift on the floor, the Guided First Shift included, goes back to its last save; the game saves by itself about every hour of the shift. Tested by killing the game, not by cutting the power of a real computer.
- **Learner record:** finished case files, method modules, role days and dilemmas are listed with their date and result. The answers given in them are not kept there. Lessons finished before this was added are not there.
- **Trial kit:** the [plan, test and sheets](trial/README.md) are drafts. No trial has been run, and nobody has checked that the two versions of the test are equally hard.
- **Results by group and follow-ups:** they describe one class from the records it handed over. They show scores only from at least 10 learners, and never two figures on one page whose difference would be the score of fewer; the counts of people are always shown. Two pages, or one page before and after somebody joins or leaves, can together still give away one score, so do not publish both. The cohort page itself lists every learner's own scores for the trainer. They say nothing about causes, and do not know about learners whose record is missing. A learner counts as stopped only if they opened the follow-up case on the computer their record comes from.
- **Hazard lessons:** each answer is written to the learner record, without a score. Answers given before this was added are not there. A hazard lesson stays hidden until it records three checked sources from universities or professional institutes ([#1224](https://github.com/02perstack/under-new-management/issues/1224)). All 32 do, so all 32 can be opened. No qualified person has reviewed any of them.
- **The company's books:** no accountant has checked them. There is no income or sales tax, suppliers are paid when the order is placed, wages are paid minute by minute, missing deliveries are a loss at once, and a machine starts to lose value in the week after its purchase. [One week worked out beside the game](books/README.md) shows what each of these does to the figures.
- **Drawing your operations** ([#989](https://github.com/02perstack/under-new-management/issues/989)) lets the player re-order operations and add their own. Work the customer pays for cannot be taken out, a customer order runs one operation at a time, and a product joined from subassemblies keeps its own order.

## Seen in scripted play, not yet checked by a person
Most of these come from automated play on 14 December 2026 ([proposals, section 11](planning/player-fun-and-safety-proposals.md)). A person may find something different.
- Difficulty (Supported, Standard, Hard) changes starting cash, the orders needed on time each shift, crew morale thresholds, the credit leaving customers get, how long announced problems last, and what happens when the cash runs out. It does not change breakdowns, order volume or the due dates of regular orders.
- Shift events become rare after the third or fourth shift for a competent player.
- Maintenance work orders need someone with the maintenance role, and an ordinary campaign cannot hire one yet. The page says so and does not offer them.
- The temperature sensor of a machine uses invented numbers, and only one machine on a floor can have one. The sound of the machine is described in words; it is not played.
- Closing the game during a quarter or year in the market loses that round. The market reopens at the end of the last finished one, and a quarter keeps the answer you chose ([#166](https://github.com/02perstack/under-new-management/issues/166)).
- Only scenario shifts can be replayed with a late supplier; Friday Rush keeps no opening, so it offers no different question ([#435](https://github.com/02perstack/under-new-management/issues/435)).
- Campaign and Market orders delivered after their promise pay 70% of their price ([#1359](https://github.com/02perstack/under-new-management/pull/1359)); other modes still pay in full.
- Today's challenge passes with no input. Whether the First Shift does is not settled.

## Not verified (needs a person)
- Screen reader, physical controller and touch screen. V1 claims keyboard and mouse only. One shift was played with simulated controller and finger input; [what still needs a mouse or a keyboard](ACCESSIBILITY.md#what-still-needs-a-mouse-or-a-keyboard).
- Spanish: a pilot not yet verified by the owner, who is the Spanish reviewer under the [review policy](REVIEW_POLICY.md). No native speaker has checked the wording, including the facilitator notes and the names on the floor. Names typed into a case, such as orders and people, stay as written.
- Fresh-player sessions, facilitator session and learning transfer, balance (checked by scripted runs only).
- Owner review of art, motion, equipment tiers, crew legibility and sound.
- The exact Windows ZIP on a clean system. Only Windows 11 on the developer's machine has been exercised.
- The visible 640×360 and 800×600 window sizes.

## Scope (owner decisions)
- Out of V1: procedural generation (the seeded challenge stays), player XP, a separate research tree, voice acting, spatial audio, live ops. Player profiles are deferred to V2.
- Utility loss affects power only ([#5](https://github.com/02perstack/under-new-management/issues/5#issuecomment-7395878541)).
- **Playing together** (#209) works in a web browser on your own network, with a plain floor plan and the core of a campaign. No group of players has tried it yet. See [Play together](PLAY_TOGETHER.md).
- Online play, online saves and rival firms are in scope for the product (#100, #103), but not all of it is assigned to a version.
- On 15 December 2026 the owner put all open issues in V1. On 16 December screen reader support, languages other than English and Spanish, and later releases moved to V2.

## Open in the requirement register
The open rows (their number is above) are mostly acceptance by a person on a release candidate. Some wait for people from outside the project until after the launch, and HF-22 (area templates), which is only partly built, was moved to V2 by the owner on 21 December 2026. All open rows are listed in the [V1 checklist](V1_RELEASE_CHECKLIST.md).
