# Start menu: option-by-option design

## What exists now (from `game/ui/shell.gd`)
Title: Continue (if a save exists) · Learn · Play · Train others · Create · Load game · Settings · Credits · Quit.
- Every page is the same shape: a column of identical buttons. Nothing looks like what it does.
- **Play** is a flat list of 7 unrelated modes (First shift, Casual, Campaign, Industry Circuit, Today's challenge, Sandbox, Market).
- **Create** mixes the site designer, scenario packs and Brand pack (a branding setting, not a creation).
- **Settings** is 11 rows mixing language, currency, lengths, translation packs and "Save problem report". **Display** is ~12 cycling buttons ("Frame limit: 60").
- Depth is up to 3 levels (title > door > mode > start). Conventional limit is 3.

## Research (conventions, not controlled studies)
- Continue is first when a save exists and is the dominant button (Kotaku "ten commandments", Apple WWDC 2017 on a dominant primary action).
- Keep the menu lean; no one should wade through menus on first play (GameAnalytics).
- Settings group into Audio / Video / Controls; no path deeper than 3 levels (menu guides).
- Frostpunk-style games split story/scenarios from a sandbox where you pick a location and change conditions.
Sources: gamesradar.com main-menu article, kotaku.com ten commandments of video game menus, xsolla.com 5 words for menus, gamedeveloper.com settings checklist, pcgamer.com Frostpunk scenarios, gamepressure.com Frostpunk 2 modes. Evidence is blog-level; I found nothing on Two Point Hospital's own new-game screen.

## Principle
The title screen answers one question: "what do I want to do right now?" in four verbs. Each verb opens a *scene*, not a list: cards with a picture, one line, and a state (new / in progress / stars / locked). Settings are a separate corner, not a verb.

## Title screen
```
 UNDER NEW MANAGEMENT
 [ CONTINUE  First Shift · Shift 3 · 2 days ago   (thumbnail) ]   <- big, orange
 [ Learn ]  [ Play ]  [ Run a session ]  [ Build ]                <- 4 verbs, 2x2
 Load · Settings · Credits · Quit                                 <- small row
```
- "Start here" badge on Learn until the first shift is finished (exists).
- No save: Continue is replaced by a big "Start your first shift".
- Rename: "Train others" to **Run a session** (what facilitators do); "Create" to **Build** (sites and packs).

## Each option
### Continue
Sub options: none. One click resumes. Secondary link "Other saves" goes to Load. Shows thumbnail, shift, how long ago.

### Learn
Purpose: first-timers and refreshers. Display: **a path**, not a list: numbered stepping stones (First shift > Change a layout > Read a report > Run an order), each showing done / next / locked. Sub options: the guide steps, plus "Glossary" and "Field guide" which currently sit elsewhere.

### Play
Purpose: modes you replay. Display: **cards in three rows**, with a progress line each:
1. *Story*: Campaign (Manufacturing district), Industry Circuit (8 industries, stars).
2. *Quick*: Casual Factory (challenge cards with stars), Today's challenge (date + your best), Seeded challenge.
3. *Free*: Sandbox, Market (vs three rivals).
Click a card opens a **detail sheet on the right** (like the catalogue's order slip): goal, length (minutes), difficulty, best result, big Start button. No extra page for Start.

### Run a session (Train others)
Purpose: facilitators. Display: left list of cases (Workshop scenarios), right preview with objectives, timer, number of learners, and a "Run" button. Sub options: Run a case, Replay a scenario, Import pack (moved here), Brand pack (moved here, because it is a provider setting).

### Build (Create)
Purpose: authors. Display: two big tiles: *Design a site*, *Scenario packs*. Mark Advanced once, on the page, not on each item. Brand pack leaves.

### Load game
Display: save slots as **cards with thumbnails** (already have thumbnails), sorted newest first, with Delete as a small secondary action and a confirm. Autosave and backup marked.

### Settings (one page, five tabs)
Tabs on the left like the catalogue's index tabs:
- **Display**: window mode, size, text size, motion, grid contrast, factory finish (look). Frame limit and VSync under "Advanced" fold.
- **Sound**: master, music, workshop sounds, alerts as sliders (not "Master sound: On").
- **Controls**: key list, reset.
- **Language & units**: language, lengths, currency, translation packs.
- **Help**: problem report, interface mode (Simple/Full).
Use real controls: toggles, sliders, dropdowns; one **Apply / Restore defaults** pair. Cycling buttons that read "Frame limit: 60" go.

### Credits / Quit
Credits: a scrolling page on the paper style. Quit: small, last; confirm only if there is unsaved work.

## How windows should look
- Title and pages share one frame: the game's cream card, ink outline, hard shadow (done for the HUD and catalogue). Scenes with documents (Learn path, Load, Credits) use the paper style.
- Left = choices, right = detail + one big action. Same layout on Play, Session, Settings, Load, so the player learns it once.
- Back is always top-left, Escape always goes back, the same key everywhere.
- Controller/keyboard: arrows move across cards, Enter opens the detail, second Enter starts.

## Order of work
1. Retitle and regroup (Play rows, Brand pack move, Settings tabs). Small code, mostly `shell.gd`, needs Spanish strings.
2. Card + detail-sheet layout shared by Play, Session, Load.
3. Learn path with progress.
4. Settings with real controls.

## Not verified
No usability testing; grouping is from convention and from reading the current code. Counts (7 modes, 11 settings rows) come from the code lines above.

---
# Update: two products in one menu

## Positions you can learn: sub-menu, not a drop-down
The game already has four roles: Frontline, Manager, Executive, MBA (`ROLE_NAMES` in workshop_library.gd). Picking one is a big choice that changes what you play, so it gets a **screen of cards**, not a drop-down. Drop-downs hide the options and suit settings, not decisions.
- Learn opens four role cards side by side: picture, "you run the bench / the shift / the business", minutes, how many cases done.
- Choosing a card opens that role's path (stepping stones, done / next / locked) with one big "Continue training".
- A small "Switch role" link on the path goes back to the cards. Remember the last role so the title's Learn button resumes it.
- The existing role filter on the Workshop library stays, as a drop-down, because it is a filter over a list.

## Casual becomes its own game
It is a pure fun tycoon/incremental management sim that carries the same philosophies at phone depth. It must not sit inside Play next to the training modes.
- **Name:** it should not be "Casual". Options: **Pocket Factory** (my pick: says phone-sized, friendly), Little Workshop, Tycoon Floor. Needs your choice.
- **Own button** on the title, same size as the training buttons but a different colour (bright, toy-like), so the two products are visibly separate.
- **Own rules and standards** (write them down once and test against them):
  1. Sessions of 2 to 5 minutes; fine to quit any time, progress always kept (auto-save).
  2. One number goes up: the main screen shows income per second and one "next upgrade" button.
  3. Philosophies appear as upgrades and events, one idea each (queues, quality at source, changeover), explained in one sentence and one picture. No tables, no reports.
  4. No failure screen: bad choices cost money or time, never end the run. Offline progress while away.
  5. Big touch-friendly targets, one hand, no keyboard needed, minimal text.
  6. Its own save, stars and progress, separate from training records; training data never reads from it.
  7. Same art and outline as the main game but its own simpler HUD (cash, rate, upgrade).
- **Not in it:** campaign, Industry Circuit, reports, MBA content, learner records.

## Training: strictly real
Everything else keeps the real-sim standard: accurate numbers, consequences, debriefs, learner record.
- **Learn** (by role), **Campaign**, **Industry Circuit**, **Today's challenge**, **Seeded challenge**, **Sandbox**, **Market** all live under one button called **Training Sim**, grouped Story / Quick / Free as before.
- **Run a session** and **Build** stay as the facilitator and author buttons.

## Revised title
```
 [ CONTINUE  (whichever you played last, with thumbnail) ]
 [ POCKET FACTORY ]   fun, 2-minute sessions          <- toy colour
 [ TRAINING SIM  ]   learn a role, campaign, sandbox   <- teal
 [ Run a session ]  [ Build ]                          <- small, for trainers
 Load · Settings · Credits · Quit
```
Continue must say which product it resumes ("Pocket Factory, 12 min ago" vs "Training: Manager, Shift 3").

## Cost and risk
The tycoon needs its own simple simulation loop (income, upgrades, events) rather than reusing the full shift sim: new code, its own tests, its own Spanish strings. The existing "Casual Factory" challenges (goal + stars on the real sim) are training content in disguise: keep them under Training Sim as "Quick challenges" and build Pocket Factory as a new thing, otherwise it will not feel like a phone game.
