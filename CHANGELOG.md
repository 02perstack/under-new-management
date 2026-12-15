# Changelog

Under New Management: A Matter of Process (formerly Work in Motion) is a development preview. There are no published releases and no release dates, so entries are grouped by theme, not by version. Each entry names the merged pull request (#number). The current source version string is `build20-dev`. Release notes for the current source are in [docs/RELEASE_NOTES.md](docs/RELEASE_NOTES.md); earlier builds are in [docs/archive](docs/archive/RELEASE_NOTES_BUILDS10-17.md).

## Method modules and brand art
- Plant hazard cases and the shared method module foundation (#558).
- Module player screen and saved module progress (#988).
- Draft method modules for finance, supply, safety, lean and maintenance, not reviewed by a subject expert (#1050, #1051, #1052, #1053, #1057, #1058).
- New menu art and wordmark (#1005); workshop visual overhaul and panel overlap fixes (#1063).

## Roles, safety and classroom
- Role days: data-driven roles with operator, team leader and plant manager pilots (#554). See [ROLE_DAYS.md](docs/ROLE_DAYS.md).
- Safety work: hazard evidence, controls, incident investigation, concerns, jurisdiction basis (#555); safety screens say what the exercise rests on (#549).
- SCORM 1.2 package for one case and a class market host on the instructor's computer (#437). See [CLASSROOM.md](docs/CLASSROOM.md).
- Self-hosting guide for training providers and a class save host with learner-code rosters (#230, #151). See [SELF_HOSTING.md](docs/SELF_HOSTING.md).
- Headless multi-firm market, computer rivals, quarter rounds, class seed, league table (#372, #389, #399); long-game saving and slow market rounds fixed (#401).
- Instructor cohort view, course rule, calibration fit, curriculum tracks (#367); instructor screens reachable (#382); completion record, shift debrief and class team comparison (#387).
- Learner record from finished runs and run scoring (#352); fixes for learner record, course rule and CSV formula injection (#370).

## Learning and methods
- Method learner cases that name the method only after assessment (#347, #348, #360); method practice floors in the workshop library (#373); PDCA, DMAIC, A3 and 8D projects from the screen (#374); finished method issues (#393).
- SMED, SPC p-chart, kaizen event and Gemba walk cases (#190, #191, #192, #360).
- Matched Ghost trials and two misconception cases (#384); case builder, calibration, timed workshops, translation packs (#398).
- Show what a player's change achieved at the end of a shift (#552); shift huddle and handover (#350); order amplification demo (#366).

## Simulation, finance and operations
- One double-entry ledger for every money movement (#214); direct labour in work in progress and accrual finance (#343, #351); standard cost variances and activity costing (#369); statement drill-down and period export (#375); budget against actual (#359).
- Plant tools, storage rules, supplier recall, cranes, zone capacity (#378, #394, #395); resize, renovate and demolish rooms while running (#361); factory edits and live changeover (#405).
- Keyed random draws, inventory and labour accrual (#344); power-only utility interruption and circuit screen (#345, #380).
- People: illness, morning report, case briefs (#385); skills matrix and demand forecast (#353); idle duties and qualified-only work (#381).
- Sites and markets: site market, relocation and second site (#368); both sites at once and site stock (#403); six playable sector floors (#402, #409, #410).
- A step that lists a part twice can no longer overdraw stock (#546).
- Executive pages: covenants, organisation chart, culture (#397); board pack drill-down and risk trial (#346, #362).

## Interface, floor and accessibility
- One labelled icon strip and docked floor panels (#330); shared inspector card for workers and machines (#331, #332, #335); compact layout in small windows (#337).
- Floor readability: fading labels, status marks, machine problems as pictograms (#339, #354, #390); floor feel, Ghost layer and living floor (#404).
- Back button in a fixed corner (#303); menus, grouped Business desk, searchable library, save thumbnail (#417); keyboard hints and alert inbox (#356).
- Time control in new scenarios (#547); floor summary fits the shift (#548); interface sounds and a problem report that sends nothing (#376, #388).
- Spanish pilot and shared accessibility focus rules (#279, #398).

## Performance and web
- 50-worker floor much faster in the browser, 60 frames a second only while paused (#550). See [PERFORMANCE.md](docs/PERFORMANCE.md).
- Browser smoke test, release timings, package checks (#424); web build parse error fixed (#340); Windows package job no longer needs unzip (#392).

## Saves and reliability
- Save recovery keeps the last valid save in every mode (#186); backup status on Continue and older saves load (#94); six save and file faults fixed (#423).
- The game names the broken rule when it refuses a save, scenario or plan (#54).
- Save-writing suites refuse to run outside an isolated profile (#213); paused floor no longer redraws every frame (#358).

## Project, licence and tooling
- MIT licence (#95); Godot licence files shipped in every package (#173).
- Repository identity and branding: Under New Management (#273, #275); public README and gameplay media (#93, #96, #342).
- Harness: parallel verify, focused checks planned from requirement IDs (#266), Cairn context retrieval (#264, #268), concise failure diagnostics (#277), integration scripts.
- Programme reconciliation and research handover (#176, #256, #257); removed build and sweep history from code comments (#427) and superseded status files (#428); upkeep rules for keeping main green (#363).
- Combined integration pull requests: #344, #379, #383, #386, #391, #400, #407, #414, #419, #426, #551, #557.
