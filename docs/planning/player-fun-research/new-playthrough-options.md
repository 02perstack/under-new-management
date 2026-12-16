# New playthrough: options per type, and how to show them

## What the game offers today (from `shell.gd`)
- Campaign: pick 1 of 4 starts (Empty site, Functioning shop, Turnaround, The Rush Order) + **Difficulty** (Supported / Standard / Hard). That is all.
- Seeded challenge: a number (seed). Today's challenge: fixed by date.
- Sandbox: no options (`launch(1,true)`). Casual challenges: pick a card.
- Workshop case: a case file, objectives, timer. Site designer: shape, machines, routes (advanced).
- Global: language, units, currency, text size, simple/full interface (set in Settings, not at start).
Everything marked **new** below is a proposal; I haven't checked whether the sim can already take it as a parameter.

## Research on setup screens (convention, blog/forum level)
- **Preset + Custom**: choose Easy/Normal/Hard and the detailed options are locked until you pick Custom (Revolutionary Games design thread).
- **Per-mechanic difficulty** next to an overall one, with 4+ presets (Microsoft accessibility guideline 108).
- A **creative/sandbox mode** that removes threats is not a difficulty setting; keep it separate (same guideline).
- **Basic options first, advanced hidden** so novices aren't confused (OpenTTD GUI draft).
- **Saved custom presets** so you don't redo setup each time (SnowRunner community idea).
- **Scenario template + difficulty template**, both editable afterwards (Manor Lords).

## Rule for all types
One screen, three zones: **What** (the scenario, picture + one line) → **How hard / how it plays** (preset chips, "Custom" opens the rest) → **Start** (big button, with a one-line summary of everything chosen: "Manager · Functioning shop · Standard · seed 4821"). No more than 5 visible choices; the rest sit under "Custom".

## Per playthrough type

### 1. Learn (by role) — a learner who has never played
Needs: almost no choices. Role (4 cards), then Start.
Options: Role · Language and text size (shown once, first run) · Voice of the guide (short / full). Hidden: nothing else.
Show: role cards, then straight in. No difficulty. Summary line only.

### 2. Training Sim: Campaign
Options: Start (4 cards with picture of the site) · Difficulty preset: Supported / Standard / Hard / Custom · **new** Role lens (Frontline / Manager / Executive: changes which decisions are yours) · **new** Coach: hints on/off, post-shift debrief on/off · Name your business.
Custom opens: starting cash, order pressure, breakdown frequency, crew size, how much the game explains.
Show: left = 4 start cards, right = brief + chips, Start.

### 3. Training Sim: Industry Circuit
Options: Industry (8, shows which are done with stars) · order of play: guided / free · difficulty preset.
Show: a map or ring of 8 industry tiles, click one, chips, Start.

### 4. Training Sim: Today's / Seeded challenge
Options: Today (no options, shows date and your best) · Seeded: seed number, **new** "Random seed" button, **new** share/copy seed code, same rules lock (rules are part of the seed so scores compare).
Show: compact: big seed box, Random, Start. Rankings are local (current behaviour).

### 5. Training Sim: Sandbox
Options: Site (templates or your own) · Starting cash (preset: Normal / Rich / Unlimited) · Orders: realistic / light / none · Breakdowns, accidents, staff mood: each On/Off · Unlock all machines · Clock speed lock.
Custom is the main mode here, so show all in 3 groups (Money, Pressure, Unlocks) with a "Reset" and **saved presets**. Warn once that sandbox results don't count towards a learner record.

### 6. Training Sim: Market
Options: Rivals (1 to 3, difficulty each) · Industry · Length of game · Starting cash.
Show: rival cards with a difficulty chip on each.

### 7. Run a session (facilitator)
Options: Case · Roles in the room · Learners (count) · Timer on/off and length · **new** Observer mode (screen for the facilitator) · Debrief template · Brand pack.
Show: left case list, right preview with these as a form; "Start session" generates a session code if learners join (check: not verified that joining exists).

### 8. Build (author)
Options: Start from template or blank · Floor shape and size · Machines available · Orders source (generated / pack) · Save as scenario pack.
Show: step strip across the top: Shape > Machines > Orders > Test > Save.

### 9. Pocket Factory (tycoon)
Options: **almost none by design**. Name the factory, pick a theme (toy palette), and Start. Difficulty is not offered; the game adapts. Settings: sound, haptics.
Show: one tap from the title to playing; the name box is optional and skippable.

### 10. Load / Continue
Options: none at start; changing difficulty mid-run is allowed only in Sandbox and Pocket Factory (training records stay honest).

## Presenting the options
- **Preset chips with a line each**: "Supported: forgiving, hints on", "Standard", "Hard: no hints, tight cash". Selected chip shows exactly what it changes in a small list underneath.
- **Custom** is a chip, not a different screen. Choosing it unfolds sliders/toggles in the same panel; changing any one flips the chip to Custom.
- **Plain words, no jargon** (say "How often machines break", not "MTBF").
- **Defaults always valid**: Start is enabled from the first moment.
- **Summary bar** above Start repeats the choices in one sentence; it is also what Continue shows later.
- **Remember last choice** per mode; **Save preset** only in Sandbox, Campaign and Session.
- **Locked in training**: anything that would make scores incomparable is disabled with a reason ("Scores count for your record only on Standard rules").
- Keyboard and controller: chips are a radio row (left/right), Custom opens with Down, Enter starts.

## Order to build
1. Shared "setup sheet" component (what + chips + custom + summary + Start).
2. Use it for Campaign (replaces the difficulty drop-down) and Seeded.
3. Sandbox custom options (needs sim parameters; check which exist).
4. Session and Build forms.

## Not verified
The sim may not expose crew size, breakdown frequency or order pressure as parameters; each "Custom" item needs a code check before it is promised. No player testing.
