# What the best games and training programs teach us, area by area

## How to read this
- **[S]** = supported by a source found in this session's searches (listed at the end; mostly reviews, interviews, design blogs, a few papers, so opinion-grade unless stated).
- **[B]** = from my background knowledge of the game or method. Not checked this session; verify before relying on it.
- **Priority** P1 = do soon, P2 = next, P3 = later.
- "Every part of our game against every top game" is not literally possible in one pass. This covers 18 areas of the game (taken from its code: `game/ui` screens and ~140 `game/sim` modules) and about 40 benchmark games and programs. The 11 targeted searches earlier plus 12 for this list found nothing on several games I would have liked to cite (Hades, Stardew, Civilization, Two Point Hospital's own menus, shapez, Sims 4 snapping); those are marked [B] or omitted.

---
## A. First minutes and onboarding
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Teach one idea per tutorial step, in a few lines, optional | Factorio | S | Learn path: one concept per step, skippable, replayable | P1 |
| Teach the core loop first, defer the rest until relevant | Apple/Roblox onboarding guidance | S | Hide advanced desks (Hoshin, Regional network) until shift 3+ | P1 |
| The game teaches through its levels, not text | Celeste, Baba Is You | S (named) | First shift scenario should force the lesson (e.g. a bottleneck you can see) | P2 |
| New player makes something first | Capitalism "Quick Start", management-game guides | S | "Start your first shift" built (title); first machine placed within 60 s | P1 |
| Bookmark Continue, living title | Half-Life 2, Animal Crossing | S | Built: Continue with floor thumbnail | done |

## B. Building and placing (layout)
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Buildings made with the same tools the player has | The Sims | S | Our shipped scenarios use the site designer tools | P3 |
| Powerful tools that break creative flow when pieces don't fit | Planet Coaster (critique) | S | Snap rules must be consistent: tile-based, no per-object grids | P1 |
| Building is systems-driven: power, water, staff must connect | Prison Architect | S | Placement should show missing needs (power, access) live | P1 |
| Downloadable blueprints/shared builds | Planet Coaster Workshop | S | Scenario packs and layout sharing (exists as packs) | P3 |
| Ghost placement, copy, undo, rotate | Factorio, The Sims | B | Ghost preview exists; add copy/paste of a cell; make undo universal | P2 |
| Rooms auto-detect from walls | The Sims | B | Tile-painted rooms with fair rules (planned round 1) | P1 |

## C. Seeing what is happening (overlays and feedback)
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| One overlay, one question; avoid overlay sprawl | Oxygen Not Included forum feedback | S | Our Lenses: limit to 5 clear lenses, each with one hotkey | P1 |
| Highlight the relevant objects inside an overlay | ONI, Cities: Skylines | S | In each lens dim everything not relevant | P1 |
| Colour-code consistently (each line its own colour) | Cities: Skylines transit | S | One colour per flow/product across all views | P2 |
| Great zoom to find where a problem sits | Factorio | S | Smooth zoom to a stalled machine from an alert | P1 |
| Bottleneck alerts show where the whole line is held up | Factorio mods (Bottleneck) | S | We have constraint analysis; surface it as a live marker | P1 |
| Hover shows breakdown of a number | Two Point Hospital | S | Cash and on-time hover breakdown | P2 |

## D. Flow, logistics, optimisation
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Finding a first solution is easy; the joy is optimising | Opus Magnum | S | First shift is easy to pass; reward "shorter, cheaper, tighter" afterwards | P2 |
| Histogram vs community results is a major motivator | Opus Magnum | S | Local histogram of your past runs, optional class histogram for facilitators | P2 |
| Looping replay of a solution is satisfying and shareable | Opus Magnum | S | We have sandbox replay; add a 10-second loop export | P3 |
| Cost / cycles / area as separate scores | Opus Magnum | S | Show three clear scores per shift (cost, time, space) not one | P2 |
| Level editor lets players entertain themselves | Opus Magnum | S | Site designer plus scenario pack (exists) | P3 |
| Players learn the bullwhip by living it, then a debrief ties it to theory | MIT Beer Game | S | Our bullwhip module should have a short "play, then reveal" pair | P2 |

## E. People and crew
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Needs-driven cascades create stories (breakup, sadness, drinking, fire) | RimWorld | S (informal) | Crew wellbeing chains: stress to errors to a near-miss you can trace back | P2 |
| Name each person and show how choices affect them | Frostpunk | S | Every crew member with a face, voice line, and a personal result in the debrief | P1 |
| Don't make cruelty cheaper than kindness | Papers, Please, Frostpunk | S | Check our rewards: skipping safety or training must not score higher | P1 |
| Avoid morality meters that quantify every choice | Frostpunk dev interview | S | Show consequences in stories, not a "ethics score" | P2 |
| Moral engagement needs focus, sensitivity, judgement, action | Philosophy of games paper | S | Design difficult-conversation scenes to cover all four | P3 |

## F. Events, pacing, risk
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Storyteller aims for rising and falling pacing, doesn't pile on struggling players | RimWorld | S | Shift events should ease after a failure (adaptive in Pocket Factory, fixed in training) | P1 |
| Design conflicts decided in favour of story, not just game balance | RimWorld (Sylvester) | S | Decide which wins in training: realism wins; note it | P2 |
| Emergent narrative risks few interesting stories | Academic abstract | S | Seed some authored "set pieces" (Rush Order) among generated events | P2 |
| Danger telegraphed, outcomes readable | Into the Breach | B | Show next-hour forecasts for orders and breakdowns | P2 |

## G. Money and market
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Don't pile tables on screen; let depth be found | Two Point Hospital | S | Finance desk summary first, "more" fold for ledgers | P1 |
| Rival AI makes the market feel alive | Capitalism, Offworld Trading | B | We have market rivals; show their moves in a news ticker | P3 |
| One clear cash number plus a forecast | most tycoons | B | Cash outlook shown always in HUD | P2 |

## H. Methods and training content (PDCA, DMAIC, 8D, A3, 5S, kaizen...)
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Simulations work better with other instruction, multiple sessions, groups | Serious-game meta-analyses | S | Pair every method module with a facilitator guide and a repeat session | P1 |
| Brief, play, debrief structure | AACSB teaching with business sims | S | Standard 3-step wrapper for every case | P1 |
| Experience alone doesn't change group performance unless partners can coordinate | Beer Game study (Katok) | S | Team modes must allow coordination; test an uncoordinated vs coordinated run | P2 |
| Executives do no better than students in the Beer Game | MIT (Repenning) | S | Don't assume seniority = skill; calibrate rubrics per role | P3 |

## I. Debrief, reflection and assessment (the training core)
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Structured debrief in phases: scene, reactions, description, analysis, application | PEARLS | S | Rebuild our debrief board in these five phases | P1 |
| Evidence for debrief effectiveness is thin; fidelity to a model is what is measured | PEARLS studies | S | Measure whether our debriefs change next-run behaviour, not just completion | P2 |
| Immediate debrief can be risky in some settings | Cochrane 2002 note | S | Offer "debrief now or later" | P3 |
| Assess unobtrusively from play logs using an evidence model | Shute, stealth assessment | S | Rubric engine should define what evidence counts as each skill before building tasks | P1 |
| Evidence-centered design is the most cited model in game assessment | 2024 review | S | Document the claim, evidence, task for each skill | P2 |
| Vendors claim individual assessment (Comp-XM) | Capsim | S (vendor) | Our learner record needs per-person scores in group play | P2 |

## J. Facilitator and classroom
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Online version works remote, in-person and hybrid | MIT Beer Game online | S | Session mode must run all three ways | P2 |
| Role-play stations with limited communication create the insight | Beer Game | S | Role-based session: Frontline / Manager / Executive stations | P2 |

## K. Casual / Pocket Factory (the tycoon)
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Numbers escalate with multipliers and workers; pacing prolongs initial euphoria | Incremental games guidance | S | Early upgrades quick and visible | P1 |
| A definite ending and a theme with meaning | Universal Paperclips | S | Give it a finish line and a message about process | P2 |
| Idle progress plus simple random events | Cookie Clicker | S | Offline income, one event type per upgrade | P2 |
| Genre grew from parody of gamification; prestige resets are a crutch | Deterding; critics | S | No streak guilt, no loss nudges | P1 |
| Don't repeat Cow Clicker: mechanics that compel without joy | Bogost | S | Review each loop: is the player glad they played? | P1 |

## L. Accessibility
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Three tiers: basic (save settings, difficulty range, readable font, adjustable speed), intermediate (contextual help, change difficulty mid-game), advanced | Game Accessibility Guidelines | S | Audit against the basic list first; we have many already (ACC-xxx) | P1 |
| Document accessibility features in-game | same | S | An "Accessibility" page listing what exists | P1 |
| Separate per-mechanic difficulty plus 4+ presets | Xbox guideline 108 | S | Presets + Custom (planned) | P1 |

## M. Visual style, audio, feel
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| One art style everywhere (the "naive" look) | Two Point Hospital | S | Pause menu done, Operations desk next | P1 |
| Sound carries much of game feel; latency matters | Game-feel practitioners | S | Press sounds and stamp sounds; test latency | P2 |
| Diegetic UI strengthens fiction but not always | Killer7; counter-view | S | Paper only where it's a document | P2 |
| A host voice can add warmth | Detroit | S | Optional foreman line | P3 |

## N. Menus, settings, saving
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Continue first and selected by default | Kotaku, game-wisdom | S | Done | done |
| Settings: Audio, Video, Controls, no path deeper than 3 | menu guides | S | Settings tabs (planned) | P1 |
| Save all settings; presets for new games | GAG; SnowRunner idea | S | Remember last setup; saved presets | P2 |
| Defaults must reflect a recommendation | Default-effect meta-analysis | S | Recommended chip on every preset | P1 |

## O. Things I have no evidence for yet (honest gaps)
- Performance at scale (50-worker floor) vs Factorio/Satisfactory: [B] only.
- Localisation quality benchmarks; right-to-left; Spanish review by a native speaker.
- Xapi/SCORM best practice (search returned nothing); our SCORM export is untested against an LMS.
- Real industrial training programs (TWI, TPM, VR plant training): not searched yet.
- Overjustification of stars and leaderboards: no source returned.
- Hades/Slay the Spire style meta-progression, Into the Breach telegraphing: background only.

## P. Top 12 to do first (all P1 across the list)
1. Five-phase debrief board (PEARLS).
2. Per-skill evidence model written down (claim, evidence, task) for the rubric engine.
3. Remove any incentive where skipping safety or training scores higher.
4. One concept per Learn step; hide advanced desks until later.
5. Lenses: one question each, dim irrelevant objects, one hotkey.
6. Live bottleneck marker using constraint analysis; zoom-to-problem.
7. Placement shows missing needs live; consistent snap rules.
8. Summary-first finance and crew screens with a "more" fold.
9. Presets with a Recommended chip; Settings in tabs.
10. Accessibility page and audit against the Game Accessibility Guidelines basics.
11. Named crew with personal consequences in the debrief; no morality meter.
12. Brief-play-debrief wrapper on every training case.

## Sources
- Factorio reviews and analysis: https://bit-tech.net/reviews/factorio-review/1/ , https://thinkygames.com/features/a-satisfactory-result-how-factory-builders-use-logic-puzzles-to-revolutionise-the-management-genre/
- RimWorld: https://gamedeveloper.com/design/how-i-rimworld-i-fleshes-out-the-i-dwarf-fortress-i-formula , https://rimworldwiki.com/wiki/AI_storytellers
- ONI overlays: https://forums.kleientertainment.com/forums/topic/89800-overlay-suggestions-and-criticisms/
- Opus Magnum: https://www.engadget.com/2018/07/09/opus-magnum-zachtronics-irl/ , https://www.pcgamer.com/perfectly-solving-opus-magnums-puzzles-is-impossible-but-thats-ok
- Frostpunk/Papers Please: https://www.gamepressure.com/editorials/fifth-dont-kill-on-moral-dilemmas-in-video-games/zf4b9 , https://gamedeveloper.com/design/ethically-designing-unethical-worlds
- Incremental games: https://eprints.whiterose.ac.uk/146788/1/25_Deterding_draft_final_180515_SDE.pdf , https://gamezebo.com/reviews/universal-paperclips-review-filling-office-space/
- PEARLS: https://pubmed.ncbi.nlm.nih.gov/25710312/ , https://case.edu/nursing/sites/default/files/2018-05/Article-Eppich-PEARLS.pdf
- Beer Game: https://news.mit.edu/2012/manufacturing-beer-game-0503 , https://personal.utdallas.edu/~ekatok/learn_post.pdf
- Business sims: https://aacsb.edu/industry/simulations , https://www.capsim.com/academic
- Accessibility: https://gameaccessibilityguidelines.com/ , https://learn.microsoft.com/en-us/gaming/accessibility/guidelines
- Building sims: https://mcvuk.com/?p=63184 , https://rog.asus.com/articles/gaming/prison-architect-wgc/
- Stealth assessment: https://myweb.fsu.edu/vshute/pdf/GBA.pdf
- Earlier docs in this folder: menu-psychology-research.md, entryways-review.md, ui-style-research.md

---
# Gaps filled (second research round, 12 more searches)
Same grading: [S] = found this session. Several sources are blog or reference-site grade; I say so. Still not covered: shapez, Sims 4 snapping specifics, Civilization, game-telemetry event schemas, performance and localisation benchmarks.

## Q. Real training programs
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Short repeatable routines: Job Instruction (teach a task), Job Methods (improve a task), Job Relations (treat people as individuals) | Training Within Industry, 1940-45 | S | Our three role tracks map onto these; each case is a routine with a fixed shape. Caution: sources show reach (about 1.0m, 245k, 490k certified), not measured effect; claims of lineage to Toyota are contested | P2 |
| Improvement is a practised habit: daily repetition + coaching + corrective feedback, about 20 minutes a day | Toyota Kata (Rother) | S | A "daily 20 minutes" practice mode and a coach role in sessions | P2 |
| Evaluation mostly stops at reaction and learning; transfer to the job and pre-measures are the weak spots | Kirkpatrick critiques | S | Learner record: add a baseline before and a follow-up task after, not just completion | P1 |
| Interactive practice beats watching: video-only training showed a significant drop in retention two weeks later; VR assembly training matched or beat conventional training in small studies | VR assembly studies (small n, no meta-analysis found) | S | Include a retention re-test 1 to 2 weeks later; do not rely on watch-only content | P1 |
| Fidelity beyond a point does not raise transfer; instructional strategy and training to proficiency matter more; poor fidelity can cause negative transfer | Flight simulator transfer research (FAA, DTIC; older reports) | S | Do not chase realism for its own sake; gate progress on proficiency; audit places where our sim teaches a habit that is wrong on a real floor | P1 |

## R. Records and analytics
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| SCORM stores data in the LMS; xAPI sends Actor-Verb-Object statements to a record store; cmi5 adds launch rules, completion and an Abandoned statement if a session ends without Terminated | ADL, xapi.com, vendor guides | S (vendor/standards bodies) | Our SCORM export: add cmi5/xAPI statements and an Abandoned event; check which standard the customers' LMS needs before building | P2 |
| Nothing found on what game events to record | n/a | gap | Use evidence-centered design (see I): record only events that map to a skill claim | P2 |

## S. Rewards, stars, leaderboards (resolves the earlier gap)
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Expected, tangible, loosely performance-linked rewards reduced intrinsic motivation across 128 studies; positive verbal feedback increased it (d about 0.3). One rival analysis (Cameron and Pierce) found the harm limited; contested | Deci, Koestner, Ryan 1999 | S | Treat stars as information ("you cut walking by a third"), not prizes promised in advance; use specific praise in debriefs | P1 |
| Gamification gives small positive learning effects (g about 0.26); competition combined with collaboration, and game fiction, helped behaviour outcomes; motivation effects less stable | Sailer and Homner 2019 and later meta-analyses | S | Team vs team challenges inside one class; keep the fiction | P2 |
| Public leaderboards may raise motivation; anonymous ones related to better learning, from a single cited study | review citing Bai et al. 2021 | S (tentative) | Default to anonymous or team boards in Training Sim; opt-in public | P2 |

## T. Information, pacing, failure
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Show what is coming (type, target, timing); consistent icons; tune for understandable uncertainty, not perfect prediction | Slay the Spire, Into the Breach (mostly blog/guide sources; one developer interview) | S | An upcoming-events strip: next orders due, likely breakdowns, with fixed icons | P1 |
| A separate progression track caps the sting of failure; narrative makes failure worth it; critics note heavy time cost | Hades | S (journalism) | A bad shift always earns something (a skill note, a case unlocked); never feels wasted | P1 |
| Time cap per day forces trade-offs; long optional goal (Community Center) gives autonomy | Stardew Valley | S (blog/secondary) | Shift clock already caps; give Pocket Factory one optional long goal | P2 |
| Star tiers per scenario ramp difficulty; trait-based personalities create situations; snap to grid by default; "for everybody, but can be played as a serious sim" | Two Point Hospital interviews | S | 1/2/3-star tiers on each case; crew traits; keep tile snap | P1 |

## Updated top list (changes in bold)
1. Five-phase debrief board (PEARLS).
2. Per-skill evidence model (claim, evidence, task).
3. **Learner record with baseline, follow-up and retention re-test.**
4. No incentive where skipping safety or training scores better.
5. **Stars as informational feedback, anonymous/team boards by default.**
6. **Upcoming-events strip with consistent icons.**
7. One concept per Learn step; hide advanced desks.
8. Lenses: one question each; dim the rest.
9. Live bottleneck marker, zoom-to-problem.
10. **Proficiency gates; audit for wrong habits taught.**
11. Placement shows missing needs live.
12. Summary-first finance and crew screens.
13. Presets with Recommended chip; tabbed Settings.
14. Accessibility page and audit.
15. **A bad shift always earns a skill note.**

## Sources added
- https://en.wikipedia.org/wiki/Training_Within_Industry · https://www.nist.gov/node/1696541
- https://arxiv.org/html/2507.21070v1 · https://www.frontiersin.org/journals/virtual-reality/articles/10.3389/frvir.2021.597487/epub
- https://xapi.com/cmi5/comparison-of-scorm-xapi-and-cmi5/ · https://adlnet.gov/news/2016/01/08/cmi5-and-the-xapi-scorm-profile
- https://pubmed.ncbi.nlm.nih.gov/10589297/ (Deci, Koestner, Ryan)
- https://link.springer.com/article/10.1007/s10648-019-09498-w · https://pmc.ncbi.nlm.nih.gov/articles/PMC8037535
- https://gamedeveloper.com/game-platforms/road-to-the-igf-subset-games-i-into-the-breach-i- · https://www.avclub.com/hades-and-failure
- https://www.pcgamesn.com/two-point-hospital/two-point-hospital-developer-interview · https://www.pcgamer.com/au/two-point-hospital-hands-on-theme-hospital-fans-are-getting-the-exact-game-they-want-with-a-few-twists
- https://www.pcgamesn.com/stardew-valley/map-design
- https://apps.dtic.mil/sti/pdfs/ADA493584.pdf · https://www.faa.gov/data_research/research/med_humanfacs/oamtechreports/1960s/1969/196924
- https://en.wikipedia.org/wiki/Toyota_Kata · https://www.td.org/content/newsletter/whos-afraid-of-kirkpatricks-four-levels

---
# Rounds 3 and 4 (16 more searches)
Same grading. [S] = found this session; many are blog or reference grade, flagged.

## U. How people learn (applies to every training case)
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Retrieval practice beats restudy (g about 0.5 to 0.7); spaced beats massed (g about 0.3, up to 0.7 for spaced retrieval). Weak when the learner can't recall and gets no feedback; shaky in maths | Rowland 2014, Adesope 2017, later meta-analyses | S | "Recall before reveal" in every debrief: ask the learner to predict the cause first, then show. Re-test key ideas on later shifts | P1 |
| Segment moving content into learner-paced chunks; cue what matters | Mayer multimedia principles (the sources didn't cover worked examples) | S | Step-by-step replays with Next; highlight the one thing to watch | P1 |
| Error management training (encourage exploring and making errors, with explicit error-handling advice) beats error-avoidant training for transfer to new tasks | Keith and Frese 2008 meta-analysis (effect sizes not seen) | S | A "break it safely" sandbox with error-handling hints; don't over-prevent mistakes in Training Sim | P1 |
| Difficulties help only when the learner can succeed with effort; interleaving, spacing, tests as learning events. Feedback timing claim is contested | Bjork and Bjork | S | Mix problem types across shifts; give immediate feedback to novices, thinner to advanced learners | P2 |
| Deliberate practice's explanatory power is disputed | Ericsson vs Macnamara | S | Don't claim "10,000 hours"; claim structured practice with feedback | P3 |

## V. Teams and safety culture
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Better teams report more errors, not fewer; psychological safety links to learning behaviour and reporting | Edmondson 1999 and hospital studies | S | Reward reporting near-misses (poka-yoke, incidents). Never penalise the reporter in score | P1 |
| CRM and team training: large effects on attitudes and behaviour, medium on knowledge; link to safety outcomes not established | O'Connor 2008, Salas reviews | S | Measure behaviour in-game, don't claim safety results | P2 |
| Co-op needs shared constraints plus time pressure; the layout forces talking | Overcooked, PlateUp | S (essays) | Multi-learner sessions: give each a different part of the floor so they must talk | P2 |

## W. Retention hooks and ethics
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| One puzzle a day plus a spoiler-free shareable result gave Wordle its reach; streaks motivate but hurt when broken and cause anxiety | Wordle commentary | S (articles) | Daily Challenge with a no-answer share card (seeded challenge exists); no streak penalty | P2 |
| Streaks drive opening the app, not necessarily learning; streak freezes and lower bars soften it. Vendor numbers unverified | Duolingo critiques | S (blog) | Offer "streak-free" learning; reward depth (a method completed) over count | P1 |

## X. Genre craft
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Standard shortcuts (copy, paste, cut, save) make a builder feel like software | shapez 2 reviews | S | Ctrl+C/V/Z/X in the floor designer | P1 |
| Strip theme clutter to the core loop; clear trade-offs between options; analysis tools for options | Factory-builder genre analysis | S | Casual: core loop only; Training: compare layout A vs B side by side | P2 |
| Failures compound; optimise to prevent them | Factorio (Goonhammer) | S | Show a failure chain in the debrief (one stall caused the next) | P2 |
| Interesting decisions; customisation (naming) builds attachment; "the player is always the star" | Sid Meier, Johnson | S | Let learners name machines and crew; check each choice has a real trade-off | P2 |
| Redesigning UI for newcomers can lose clarity for veterans (sidebars replaced by cards, extra clicks, no back button) | Football Manager 26 reviews | S | Our title/menu rework: keep a fast path and a working Back; keep veteran shortcuts | P1 |
| A tutorial added after years, play-tested with someone who had never played | Dwarf Fortress Steam | S | Playtest Learn with 3 true novices before release | P1 |

## Y. Tech quality
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Pseudo-localisation finds overflow and hard-coded text early; budget about 30% extra width; test real text in-engine. Godot has built-in pseudolocalization | Godot and Unity docs | S | Turn on Godot pseudolocalization in a test run; add a screenshot pass in Spanish | P1 |
| xAPI-SG model: log completables (started/progressed/completed), accessibles, alternatives (choices), game objects, using generic verbs; event-based vs state snapshots | e-UCM / ADL serious-games profile | S | Define our xAPI events from these four types and map each to a skill claim | P2 |

## Z. Still not researched
Performance at scale (no source found), Sims 4 snapping specifics, Factorio blueprint/undo specifics, Civilization advisors, colour-blind palettes beyond the guidelines, audio mixing, Kahoot-style facilitator tools, real employer-reported outcomes of training sims.

---
# CONSOLIDATED BACKLOG (deduplicated from all rounds)
**Training core (P1)**
1. Five-phase debrief board (scene, reactions, description, analysis, application) with "predict before reveal".
2. Skill evidence model: claim, evidence, task per skill.
3. Learner record: baseline, follow-up task, retention re-test after 1 to 2 weeks.
4. Audit: no incentive where skipping safety or training scores better; reporting near-misses is rewarded.
5. Error-safe sandbox with error-handling hints; proficiency gates; audit habits our sim teaches that are wrong on a real floor.
6. Stars and boards as information; anonymous or team boards by default; no streak guilt.
7. Brief, play, debrief wrapper on every case; facilitator guide and repeat session per method.
**Teaching UX (P1)**
8. One concept per Learn step; hide advanced desks until later; segment replays; playtest with 3 novices.
9. Upcoming-events strip with fixed icons; a bad shift always earns a skill note.
10. Named crew with personal consequences; no morality meter.
**Floor and feedback (P1)**
11. Lenses: one question each, dim irrelevant objects; live bottleneck marker with zoom-to-problem.
12. Placement shows missing needs live; consistent tile snap; Ctrl+C/V/Z/X; fair room rules.
**Menus and polish (P1)**
13. Summary-first finance and crew screens; presets with Recommended chip; tabbed Settings; keep a fast path and Back.
14. Accessibility page and audit against Game Accessibility Guidelines basics.
15. Pseudolocalization run plus Spanish screenshot pass.
**P2**
16. xAPI/cmi5 events from completables, accessibles, alternatives, game objects; Abandoned event.
17. Interleave problem types; thinner feedback for advanced learners; "daily 20 minutes" mode and coach role.
18. Three scores per shift (cost, time, space); local histogram of past runs; side-by-side layout compare.
19. Multi-learner sessions with split floors; anonymous class histogram for facilitators.
20. Failure chain shown in debrief; Daily Challenge with spoiler-free share card; naming machines and crew.
21. Pocket Factory: early quick upgrades, a finish line, one optional long goal, no loss nudges.
**P3**
22. Optional foreman voice; replay loop export; shared layout packs; "debrief now or later" option.

## Sources added in rounds 3 and 4
- https://pmc.ncbi.nlm.nih.gov/articles/PMC10950551 · https://link.springer.com/10.1007/s10648-020-09572-8
- https://www.humanw.tu-darmstadt.de/media/orgpsy/preversioneffectivenessoferrormanagement.pdf
- https://pubmed.ncbi.nlm.nih.gov/16884057/ · https://pmc.ncbi.nlm.nih.gov/articles/PMC5234826
- https://bjorklab.psych.ucla.edu/wp-content/uploads/sites/13/2016/04/EBjork_RBjork_2011.pdf
- https://www.aamc.org/news-insights/why-psychologically-safe-workplaces-lead-fewer-medical-errors · https://pmc.ncbi.nlm.nih.gov/articles/PMC8685887
- https://medium.com/super-jump/overcooked-how-design-creates-teamwork-ed55215261b2
- https://www.pcgamesn.com/shapez-2/release-reviews · https://leafwing-studios.github.io/Emergence/high-level/genre-analysis.html
- https://www.operationsports.com/football-manager-26-is-proof-that-aiming-for-wider-audiences-isnt-always-good/
- https://www.pcgamer.com/uk/the-pcs-most-infamously-complex-game-gets-a-tutorial-after-16-years/
- https://docs.godotengine.org/en/stable/tutorials/i18n/pseudolocalization.html
- https://adlnet.gov/news/2016/12/09/a-serious-games-profile-for-xapi
- https://mobbin.com/blog/streaks-are-about-losing-a-study-of-859-streak-designs · https://www.northeastern.edu (Wordle: https://news.northeastern.edu/2022/01/21/what-makes-wordle-so-g-r-e-a-t/)
- https://gamedeveloper.com/design/gdc-2012-sid-meier-on-how-to-see-games-as-sets-of-interesting-decisions

---
# Round 5 (9 more searches)

## AA. Building and editing (fills the Factorio/Sims gap)
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Undo's axiom: "anything you do will be undone"; undoing a blueprint cancels its ghosts and marks built parts for removal; redo was requested for years; undo should cover settings changes and wiring, not just placement | Factorio Friday Facts #255, #412 | S (developer posts; full text not seen) | One undo stack covering placement, paint, settings, connections; redo too | P1 |
| Players keep asking for half-tile walls and a way to switch snap off; furniture snap cycles full/half/quarter (F5), Alt = free; room detection fails after walls are removed; no grid-line visibility control | Sims 4 forums (player reports, not EA analysis) | S (anecdotal) | Snap levels with a visible key; free-place modifier; show grid lines; re-detect rooms after every edit and say why a room isn't valid | P1 |

## AB. Colour, sound, scale
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| No essential information by a fixed colour alone (basic level); pair with shape, position, text; let players pick colours for key elements; test with a simulator | Game Accessibility Guidelines, Xbox, Creative Assembly | S | Our "colour for machines you can buy" and lens colours need a shape or label too; add a colour-blind simulator pass | P1 |
| Sound effects give a consistent benefit; added effect of music is uncertain; liked music raised engagement, disliked music lowered it | Game audio review, Tetris study | S | Prioritise click/stamp/placement sounds; let players mute or choose music | P2 |
| Feedback loop on input is where "feel" lives (Peggle) | Game Developer essay | S (opinion) | Audit every press, place, delete for a response within one frame | P2 |
| At 3,000 agents the bottlenecks were sorting, rendering and separation, not pathfinding; flow fields cost the same however many agents share a goal; throttle path requests | Flow-field write-up, Planet Coaster crowds (developer-style write-up) | S (blog) | Profile first; don't rewrite path code unseen; share paths per destination if the floor grows | P2 |

## AC. Teacher and economy tools
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Live class view during play; after play a per-question breakdown with a "difficult questions" list that builds the next game from the hardest items. Outcome evidence is vendor-published; nothing found on teacher workload | Kahoot | S (vendor) | Facilitator view: live class status, then "hardest decisions" list that seeds the next session | P1 |
| Anno 1800: functional design to cut cognitive load; but opaque stats made over/under-production hard to balance; a trend arrow can mislead when stock and production are mixed | Anno 1800 reviews | S | Show stock and production rate separately in our flow views | P1 |
| Short charming loop, a "one more game" hook, real experimentation (tech tree); risk is thin feedback and a narrow audience | Kairosoft, Game Dev Tycoon reviews | S | Pocket Factory: every run must say why it did well or badly | P1 |
| Offworld: you control only part of the market and depend on rivals | PC Gamer review | S | Rival interplay in market module; we can't confirm how its UI shows chains | P3 |

## Backlog additions
23. One undo/redo stack for every edit type (P1).
24. Snap levels, free-place modifier, grid-line toggle, room re-detection with reason when invalid (P1).
25. Shape or label on every colour cue; colour-blind simulator pass (P1).
26. Facilitator live view plus "hardest decisions" list (P1).
27. Stock vs production shown separately in flow views (P1).
28. "Why did this run go well or badly" line on every Pocket Factory run (P1).
29. Sound priority on click, stamp, place; music choice; one-frame feedback audit (P2).
30. Profile before touching path code (P2).

## Sources added
- https://factorio.com/blog/post/fff-255 · https://factorio.com/blog/post/fff-412
- https://forums.ea.com/discussions/the-sims-4-feedback-en/build-mode/13856568 · https://www.pcgamer.com/sims-4-build-tips
- https://gameaccessibilityguidelines.com/ensure-no-essential-information-is-conveyed-by-a-fixed-colour-alone/ · https://devdocs.xbox.com/gaming/accessibility/xbox-accessibility-guidelines/103
- https://gamedeveloper.com/audio/game-audio-analysis---tetris-effect · https://gamedeveloper.com/design/the-single-most-useful-advice-i-can-give-for-making-any-game-better-feedback
- https://epheria.github.io/en/posts/FlowFieldOptimization3Kto10K.en · https://gamedeveloper.com/audio/game-design-deep-dive-creating-believable-crowds-in-i-planet-coaster-i-
- https://kahoot.com/study/game-based-learning
- https://www.pcgamer.com/anno-1800s-clean-easy-to-use-interface-masks-a-fiendishly-compulsive-city-builder · https://www.pcgamer.com/offworld-trading-company-review
- https://www.pcgamer.com/uk/game-dev-story-leads-kairosofts-irresistible-sim-lite-games-onto-steam

---
# Round 6 (9 more searches)

## AD. Evidence of real-world results (honest finding)
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| No independent study quantifying ROI or error reduction from manufacturing simulation training was found; claims are vendor material with no figures | SimTutor, Autodesk, Siemens pieces | S (vendor) | Don't claim outcomes we haven't measured; build the baseline and follow-up measurement (item 3) so we can publish our own | P1 |
| Lego lean games show positive learning and motivation in small single-course studies, mostly self-reported and short-term; some concepts (takt time, setup reduction) missed the learning goal even then | 3L study, Spanish university study | S | Check which of our method modules teach hardest concepts (takt, setup) and give those extra practice | P1 |
| Physical simulations are assumed more effective than computer ones, but no comparison result was seen | ASEE paper (abstract) | S (weak) | Don't promise equivalence; offer a printable table version of key exercises | P3 |

## AE. Dashboards for facilitators
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Learning dashboards: negligible-to-small effects on achievement (38 studies), larger on engagement; most teacher dashboards raise awareness but lack actionable guidance; many lack evaluation | Kaliisa et al. reviews | S | Cohort view must say what to do ("3 learners stuck at the same step: replay it") not just show numbers; evaluate it with real teachers | P1 |

## AF. Teaching without text and story
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Introduce exactly one new idea per level; remove tutorial text once a level can be done with that idea plus earlier knowledge | Portal and others (blog-grade) | S | Each case introduces one new concept; delete hint text that players no longer need | P1 |
| Fail states still deliver story; failure can be the theme; developers and players agreed mistakes and ownership matter | Disco Elysium papers (nothing found on Kentucky Route Zero) | S | Failed method steps produce an in-world consequence line, not just a red mark | P2 |
| Minimal, tactile interaction folded into the game itself; limited tile stack creates challenge; low-pressure entry | Mini Metro, Dorfromantik (review-grade) | S | Casual mode: one verb at a time, limited resources as the challenge, no pressure timers | P2 |

## AG. First session and saving
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Mobile retention is low: D1 about 25 to 29%, D28 about 1 to 6%; median session 5 to 6 minutes, top quartile 8 to 9; D7/D1 below 0.30 points to a first-session problem. One vendor, different years, genre matters | GameAnalytics benchmarks | S (vendor) | Pocket Factory first session fits in 5 to 6 minutes and ends on an unfinished goal; track D1 and D7 if released. Nothing found on idle/offline progress | P1 |
| Save anytime so the player can stop without losing progress; keep older saves so corruption doesn't wipe a run; don't overwrite silently on conflicts; warn before exit during upload; cap autosave count | Meta, Google, Microsoft docs, Game Developer | S | Audit our save: atomic write, rotating backups, load-from-autosave option, conflict prompt on import | P1 |

## Backlog additions
31. Don't publish outcome claims; measure our own baseline and follow-up first (P1).
32. Extra practice for the hardest concepts (takt time, setup reduction) (P1).
33. Cohort view gives a recommended action, evaluated with real teachers (P1).
34. One new concept per case; delete hints once not needed (P1).
35. Pocket Factory first session of 5 to 6 minutes, ending on an open goal (P1).
36. Save audit: atomic write, rotating backups, choose save or autosave, conflict prompt (P1).
37. Consequence line for every failed method step (P2).
38. Printable table version of key exercises (P3).

## Sources added
- https://simtutor.com/resources/why-smarter-training-saves-more-than-money/ · https://www.autodesk.com/blogs/design-and-manufacturing/factory-simulation-roi/
- https://arxiv.org/pdf/2312.15042 · https://link.springer.com/10.1186/s41239-023-00394-6
- https://www.gamedeveloper.com/design/inside-teaching-through-level-design · https://www.gameinformer.com/opinion/2025/04/22/super-mario-64-and-portal-mastered-the-tutorial-and-modern-games-should-study
- https://dl.digra.org/index.php/dl/article/download/3125/3109/3170
- https://gameanalytics.com/reports/mobile-games-benchmarks-q1-2024 · https://gamedev.net/blogs/entry/2298160-the-d7d1-retention-ratio-for-mobile-games-a-complete-guide
- https://www.redalyc.org/journal/3967/396751067004/html · https://peer.asee.org/26281.pdf
- https://gamesradar.com/have-you-tried-a-city-builder-without-the-chaos-of-well-cities-in-dorfromantik
- https://www.gamedeveloper.com/design/saving-the-day-save-systems-in-games · https://learn.microsoft.com/en-us/gaming/gdk/docs/features/common/game-save/game-saves-best-practice

---
# Round 7 (9 more searches)

## AH. Casual / idle (fills the idle gap)
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Offline earnings plus a "welcome back" screen is a satisfying moment; Egg Inc caps offline play at 2 hours and uses prestige to push active play; check-in rhythm stretches from hourly to weekly so upgrade timers should lengthen | GDC idle talks, design essays | S (mixed, blog-grade) | Pocket Factory: welcome-back summary; a sensible offline cap; longer timers later | P1 |
| Costs grow exponentially, production roughly linearly; too slow loses players, too fast removes tension. Prestige is criticised as a redo crutch; change the rules on prestige instead of repeating the loop | GDC "Quest for Progress", critics | S | If we add a reset, make the second run play differently (new methods, new constraints) | P2 |

## AI. Safety and technical training evidence
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Safety training: more engaging methods (behavioural modelling, hands-on) beat lectures, pamphlets, videos across 95 studies (n about 21,000); the 2020s update found training improved every outcome (d from 0.25 for safety participation to 0.87 for knowledge); many studies are quasi-experimental | Burke 2006, later Safety Science update, NIOSH review | S | Strong support for our hands-on safety work; note knowledge gains are larger than behaviour/participation gains, so measure behaviour not just quiz scores | P1 |
| Goldratt's Dice Game: pre/post tests suggest strong learning on bottlenecks in large classes; evidence mostly self-reported, small settings; it is a simple serial line and may not generalise | Luo and Munson 2022, others | S | Our constraint module should include a dice-style "you feel the bottleneck" round before the formal method | P2 |

## AJ. Scenarios, difficulty
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Shared daily seed = community of play; variants add constraints; players learn to spot repeating landmarks, which limits replay | Spelunky, Slay the Spire dailies, Derek Yu | S (essays) | Seeded challenge: add weekly constraint twists so the seed doesn't go stale | P2 |
| Adaptive difficulty: risk of rubber-banding; some say hide it, with little empirical evidence that matching challenge to skill works; may raise immersion | CHI PLAY 2015, DDA reviews | S | In Training Sim, show any adaptation openly and let the facilitator turn it off; Pocket Factory may adapt quietly but gently | P2 |

## AK. People sims
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Staff can gain qualifications and skills; room quality (size, ornament) raises morale; personalities and specialisations; cleaner UI than Theme Hospital but notifications about unhappy staff still weak | Two Point Hospital reviews | S | Crew: show why someone is unhappy in the alert itself; link room quality to morale; skills visible on the person | P1 |

## AL. UI input and legibility
| Lesson | From | Ev. | For us | P |
|---|---|---|---|---|
| Xbox: text size measured as body height with defaults and a scale option; a platform magnifier doesn't count; letter spacing at least 0.12 and word spacing at least 0.16 of font size; small text is the top Steam Deck complaint | Xbox Accessibility Guidelines, Steam forums | S | Test at 1280x800; UI scale option; check our small labels and the catalogue's tiny print | P1 |
| Focus order should match visual layout and be consistent; grid menus shouldn't wrap; show a bright border on the selected slot; offer a mouse-style mode on map-like screens; set focus neighbours explicitly in Godot | Xbox 112, Microsoft, Android, Godot docs | S | Keyboard journey for the floor designer and catalogue grids; explicit focus neighbours on every new screen | P1 |

## Backlog additions
39. Pocket Factory welcome-back screen and offline cap (P1).
40. Safety work measured by behaviour, not only quizzes (P1).
41. Crew alerts say why someone is unhappy; room quality affects morale (P1).
42. Test at 1280x800; UI scale; text-size audit incl. catalogue print (P1).
43. Explicit focus neighbours and visible focus on grids and floor designer (P1).
44. Dice-style bottleneck round before the formal constraint method (P2).
45. Weekly constraint twist on seeded challenges (P2).
46. Adaptive difficulty visible to facilitator and switchable (P2).
47. Second run of any reset plays differently (P2).

## Sources added
- https://gamedeveloper.com/design/the-math-of-idle-games-part-i · https://www.slideshare.net/slideshow/quest-for-progress-gdc-europe-2016/65405507
- https://pmc.ncbi.nlm.nih.gov/articles/PMC1470479 · https://www.cdc.gov/niosh/blogs/2010/workplace-training.html
- https://pubsonline.informs.org/doi/10.1287/ited.2021.0267
- https://gamedeveloper.com/design/the-24-hour-ticket-examining-daily-runs-
- https://www-users.york.ac.uk/~pc530/pubs/Denisova_CHIPLAY15.pdf · https://en.wikipedia.org/wiki/Dynamic_game_difficulty_balancing
- https://www.pcgamesn.com/two-point-hospital/two-point-hospital-review
- https://devdocs.xbox.com/gaming/accessibility/xbox-accessibility-guidelines/101 · https://devdocs.xbox.com/gaming/accessibility/xbox-accessibility-guidelines/112
- https://docs.godotengine.org/en/4.7/tutorials/ui/gui_navigation.html

---
# Round 8: playtest and safety review (see fun-and-safety-review.md)
Backlog additions from playing the game by bot and screenshot, and from reviewing the safety training against AU and US standards.

## Fun (P1 unless noted)
48. Make difficulty real, not only starting cash.
49. First shift needs one real decision to pass.
50. Shift-to-shift variance and authored events (logs were empty from shift 4).
51. Today's challenge punishes doing nothing and differs by day.
52. Soft-fail and rescue states with visible alarms.
53. Late delivery matters; re-test with a smarter bot.
54. Casual contracts need real trade-offs.
55. Fix toast overlapping the Alerts and "What is happening?" buttons.
56. In-world order board for repeat contracts (P2).
57. Money sinks in long runs (P2).
58. Play menu: one recommended path, group modes (P2).

## Safety training
59. Wire the eight plant hazard cases into play (no in-game loader found).
60. Shuffle options; add tempting or trade-off cases (answer pattern is guessable).
61. Label controls by hierarchy level in AU and US wording.
62. Qualified AU and US safety review, recorded in the register.
63. Standards map page: ISO 45001 and ANSI/ASSP Z490.1 mapping (P2).
64. Licence and competency beats: HRWL, white card, forklift operator evaluation, LOTO training tiers (P2, verify first).
65. Missing hazard families: chemicals/SDS, noise, manual tasks, emergency, PPE, notification and recordkeeping (P2).
66. Jurisdiction selector with honest fallback; more states (P2).
67. Safety walk mini-game: find hazards, real vs false alarms (P2).
68. Story consequences for choices; no graphic harm (P2).

## Sources added
- https://www.osha.gov/machine-guarding/standards · https://www.law.cornell.edu/cfr/text/29/1910.147
- https://www.safeworkaustralia.gov.au/safety-topic/managing-health-and-safety/identify-assess-and-control-hazards/managing-risks · https://worksafe.vic.gov.au/hierarchy-control
- https://store.standards.org.au/product/as-nzs-iso-45001-2018 · https://www.commerce.wa.gov.au/sites/default/files/atoms/files/241265_gl_involvementworkers.pdf
- https://webstore.ansi.org/standards/asse/ansiasspz4902024 · https://blog.ansi.org/ansi/ansi-assp-z490-1-2024-safety-health-training/
- https://www.safework.nsw.gov.au/licences-and-registrations/licences/high-risk-work-licences · https://www.asqa.gov.au/construction-induction-white-card

## Round 8b: second playtest pass (see fun-and-safety-review.md Part 4)
69. Make Learn a real path (guided shift, method modules, role days, leadership cases, hazard cases) (P1).
70. Wire in the role days; nothing in the game references them (P1).
71. Surface method modules and Case files from Learn and Train others (P1).
72. Confirm sources for the three draft safety modules; label in-sim controls by hierarchy level (P1).
73. Check the eleven two-loads scenarios teach different things (P2).
74. Scenarios that pass with no input: show the analysis is scored, or add stakes (P2).
75. Grow curriculum beyond eight cases; add AU and US safety tracks (P2).
76. Reuse the guided shift's "compare two layouts" idea; chunk tutorial text (P2).
77. Give Market a real playthrough (not verified) (P1).

---
# Round 9 (8 searches)
| Lesson | From | Ev. | For us |
|---|---|---|---|
| Serious games improve comprehension of safety procedures; simulated risk scenarios with immediate feedback help; evidence on long-term retention and injuries is thin, studies are small and inconsistent | 2025 PRISMA review, Gao 2018, Safety Science 2024 | S | Claim comprehension and hazard-spotting gains only; measure retention ourselves |
| Hazard identification is among the better-supported areas for virtual safety learning | Springer 2017 review | S | Lead with a hazard-spotting walk (PF-61) |
| Gamified VR risk assessment helped students on exposure assessment (27 students, noise only) | AssessVR | S (small) | Keep claims narrow |
| Safety training usability problems: limited accessibility, lack of context, lack of consequence, no practicum | NIOSH-hosted gamification analysis | S | Our cases need consequence and practice (PF-63, PF-51) |
| Near-miss reporting barriers sit mostly at management level; fix with training and visible corrective action | Kentucky Transportation Cabinet report | S | PF-62 |
| OSHA training booklet: over 100 standards contain training duties; recommends keeping training records; some standards require verifying comprehension; revise training if goals are missed | OSHA 2254 | S | PF-59 |
| SWMS: required for high-risk construction work, prepared with workers, specific to the site, completed before work; emergency plan and first aid duties apply to all workplaces | Safe Work Australia, state regulators | S | PF-57, PF-58 |
| Celeste: granular assist options beat one difficulty setting; naming matters ("Cheat Mode" felt judgmental); options only help if players know they exist | Celeste coverage | S | Difficulty sliders under presets; visible, non-judgmental labels |
| Bartle types came from observed behaviour; factor analysis did not find the Explorer type; Quantic Foundry's 11 motivations come from 140,000 players but the instrument is proprietary; no evidence found that using the models improves design | Player-type literature | S | Do not build personalisation on player-type quizzes |
| Economies: faucets and sinks; idle games use intentional inflation; exponential costs against linear income; events that inject currency without sinks cause lasting inflation; track sink-to-faucet ratio and days of currency on hand | Practitioner guides (blog and vendor) | S | PF-10: track these in our economy tests |

Repo doc: `docs/planning/player-fun-and-safety-proposals.md` on branch `docs/player-fun-and-safety-proposals` (proposal only, not approved scope).

---
# Round 10 (5 searches; closes four of the listed gaps)
| Lesson | From | Ev. | For us |
|---|---|---|---|
| Offworld Trading Company: players asked for more charts, colour used better to read dense market data, and market actions folded into the resource view; no designer UI interview found | Stardock/Sorcerer King forums | S (forum) | Keep price/stock charts beside the item, not in a separate tab (PF-102). Low-grade evidence |
| Planet Zoo and Planet Zoo 2: menu-heavy, poorly explained tools, busywork; staff mostly wander on their own with optional work zones; players ask for staff to take extra duties as they train | GameSpot, Game Informer, Kotaku, PC Gamer, Frontier forum | S | Crew should auto-handle routine work; manager overrides are optional zones. Keep nested menus shallow (PF-103) |
| Teachers: barriers are lack of time, short class periods, curriculum mismatch, weak tech prep, little admin support; 74% of K-8 teachers surveyed use digital games, 55% weekly. No study found measuring prep or facilitation time | KQED, MSU dissertation (116 teachers), Greek pre-service study | S | Design each case to fit one class period, aligned to a stated outcome; ship a ready facilitator pack. Still need our own measurement of prep time (PF-36, PF-120) |
| Left 4 Dead Director cycles build-up, peak, relax from player stress and adjusts items and spawns; RE4 hidden rank scales enemies subtly so players don't feel patronised | Valve AI talk, GDC-style write-ups, Game Maker's Toolkit coverage | S (secondary) | Shift pacing: calm after a crunch. If we adapt difficulty, do it subtly, but show it to facilitators (PF-14, PF-03) |
| Steam Deck text: 9 px minimum, 12 px recommended at 1280x800, readable at 30 cm. Only secondary sources; Valve's own page not read | Blendogames, a Steam Deck guide | S (unverified primary) | Audit the catalogue's smallest print against 12 px at 1280x800 (PF-125) |

Remaining open gaps: independent measurement of facilitation prep time, simulation hazard-recognition outcomes with control groups, long-term retention of safety games, real employer-reported results.

---
# Round 11 (5 searches)
| Lesson | From | Ev. | For us |
|---|---|---|---|
| No occupational-safety game RCT with a multi-month retention follow-up was found. Closest: an Italian gamified occupational safety field RCT (77 people) whose authors call for long-term study; a mould-prevention game RCT (120 people) with better long-term retention than video; evacuation VR games better at one week. A review notes occupational RCTs often show no clear effect | Italian RCT, JMIR, evacuation review | S | Same conclusion as before: claim nothing on retention; build our own 1-2 week re-test (PF-32) |
| Lockout/tagout: evidence is weak. Vendor case (20 people): +40% compliance, +59% retention day 1 to 3, not peer reviewed. NIOSH-hosted small-business study: 82% of incidents failed to fully de-energise, isolate or dissipate energy | Training Industry case, CDC/Parker | S | The stored-energy case should centre on the full de-energise, isolate, dissipate, verify sequence; do not quote vendor figures |
| Factory builders: Satisfactory praised for onboarding; shapez 2's soft tutorial seen as boring but necessary, progress carries into the real save; Factory Town criticised for sparse instruction; vague early puzzles lose buyers; players want self-paced visual tutorials. Evidence is review digests, not postmortems | Review summaries, forum threads | S (weak) | Carry guided-shift progress into the real save; offer click-through at own pace (PF-70, PF-77) |
| Australian model WHS Regulations are published as at 1 December 2026; plant duties cover safe plant and safe use; hazardous manual task duties sit in Part 4.2; training, information and instruction duties sit in several parts. Exact guarding and supervision wording not read | Safe Work Australia | S (partial) | Cite the 1 Dec 2026 text in the register once reviewer reads it; add manual task case (PF-57) |
| UI audio: randomise sounds to avoid repetition, keep a sound hierarchy, separate frequencies so sounds do not mask each other, decide what the player should feel rewarded or punished for | GDC Civ VII and 2025 talks, Audiokinetic | S | PF-128: pitch/variation on stamp and place, sound priority list |

Still open: independent facilitation-time data, control-group hazard-recognition outcomes, employer-reported results, primary text of Valve's text rule, Safe Work Australia plant guarding code wording.

---
# Round 12 (5 searches)
| Lesson | From | Ev. | For us |
|---|---|---|---|
| Australian plant code: Safe Work Australia's Nov 2024 model code has a guarding section (4.1), adopted state by state with older editions still published in places. Text of guarding rules still not read | SWA, ACT, NSW | S (partial) | Reviewer must read the Nov 2024 text; register should record which state edition (PF-54) |
| OSHA 1910.147(c)(7): retraining is event-driven, not annual, after a job change, a new hazard from a machine or process change, a changed procedure, inspection deviations, or suspected knowledge gaps; employer certifies training with names and dates; tagout training must cover tag limitations. Source: OSHA eTool and secondary guides, not the regulation text | OSHA eTool | S (secondary) | Add retraining triggers to the learner record: change shift role or machine, retrain (PF-32, PF-59). Verify on eCFR |
| Overcooked-type games work as a team-communication testbed because of forced role asymmetry and time pressure; supportive peer talk produced more action-oriented, factual statements than neutral talk; no study tests Overcooked as formal training | NSF CHAOPT, arXiv 2511.17513, eScholarship | S | Split-floor sessions (PF-122): give each learner a different view or role |
| Beer Game vs lecture, controlled, ~200 students: strongly teaches its central message but may lead students to dismiss other material; student perceptions favour games; lean-specific outcome studies thin | Warwick McMahon, OM studies | S | The debrief must connect the game's lesson to the broader material, not let one message dominate (PF-30, PF-37) |
| Alert overload in management games: players ask to filter or suppress alerts by type and object, group repeats, drop stale ones, never let alerts cover controls; Civ VII shows under-notification also hurts (no clear "build finished" notice) | Steam, Civ, Timberborn, Sims 4, ONI threads | S (forums) | Alerts: group, expire, per-type mute with a warning that muting hides problems; fixes the toast covering buttons (PF-08) |

Still open: facilitation prep-time data, control-group hazard-recognition results, employer-reported results, primary text of the guarding clause and 1910.147(c)(7).

---
# Round 13 (5 searches)
| Lesson | From | Ev. | For us |
|---|---|---|---|
| Transfer of training: peer and supervisor support relate most strongly to sustained use (2019 Human Factors meta-analysis); supervisor support works mostly indirectly, through transfer climate and trainee motivation (169 trainees). Nothing safety-specific found | Meta-analyses (32 studies, N=5,487; Human Factors 2019) | S | Give the facilitator a "after the session" kit: what a supervisor does in week one to keep the habit. Debrief ends with a workplace action, owned by the learner (PF-30, PF-39) |
| Papers, Please treated as ludonarrative harmony: restrictive gameplay gives focused lessons. Frostpunk: players drift to authoritarian choices unintentionally; named citizens with jobs make decision costs concrete | 2026 Aalborg thesis, GamePressure editorial | S | Our crew already has names; tie each safety shortcut to a named person's consequence, non-graphic (PF-40, PF-63) |
| Late-game boredom: expansion mechanics that work early stop working at scale; interface built for early game collapses under large numbers; fixes are scenario structure late in the game, asymmetric goals, fewer individual units to micromanage. Evidence is 4X and strategy discussion, not management sims | CivFanatics, Game Developer, PCGamesN | S (weak) | Late campaign shifts need a structured scenario or new goal, and the crew screen must scale to 20+ workers (PF-10, PF-104) |
| Toolbox talks: scripted, brief talks raise frequency and site-specific discussion; narrative plus discussion questions raised knowledge gain; few studies of effectiveness; ceiling effect at strong-culture sites; authors suggest measuring over months. Construction-heavy, little manufacturing evidence | CDC/NIOSH, Safety Science, SHRM | S | A 5-minute "pre-shift huddle" card per shift: one hazard story plus two discussion questions, generated from the day's real events (PF-120) |
| Westrum-Hudson culture ladder: pathological, reactive, calculative, proactive, generative; cannot skip rungs; organisations slip back. Maturity models do not measure culture | NEB, UK HSE, Safe Work Australia transcript | S | Optional facilitator lens: where did the player's crew end up on the ladder? Not a score (PF-33, PF-62). Needs care: it is a framework, not validated for grading |

Still open: facilitation prep-time data, control-group hazard-recognition results, employer-reported results, primary text of guarding clause and 1910.147(c)(7), just-culture/reporting-culture sources.

---
# Round 14 (5 searches)
| Lesson | From | Ev. | For us |
|---|---|---|---|
| Just culture (Reason 1997): ask what went wrong, not who; three categories (human error: console and redesign the system; at-risk behaviour: coach; reckless: discipline). Evidence is weak: most material urges adoption, with no clear evidence it increases reporting or cuts incidents | Wikipedia summary, HSE Ireland, VHA review, trade review | S (weak) | Use the three categories to frame crew incident outcomes. Do not claim it improves reporting (PF-33, PF-62) |
| Pre-shift huddle evidence: no outcome study found. Case: a huddle held in a hazardous traffic area was itself dangerous. Travelers: first-year manufacturing employees are 31% of injuries | SafetyNow, Travelers via Supply Chain 24/7 | S (vendor and insurer) | Huddle card (round 13) should say where to hold it. New-hire emphasis fits our Frontline track (PF-76). Do not quote 31% without the source report |
| OSHA 1910.212: one or more guarding methods protect against point-of-operation, ingoing nip points, rotating parts, flying chips and sparks; guards fixed to the machine where possible and must not themselves be a hazard; point of operation must be guarded; hand tools must not replace guards. Read from eCFR and Cornell snippets | eCFR, Cornell LII | S | Machine-guarding case wording can be checked against this; the guard-creates-new-hazard point is a good case twist (PF-51) |
| Manufacturing training games: randomised trial (Li 2017, 20 workers): game beat paper manual for procedural knowledge, no difference for factual knowledge, higher engagement. Lean-game and OEE-game studies use surveys and one company's data. Authors note evidence in manufacturing education is scant | Li et al. 2017, Fraunhofer 2020, Perini 2018 | S | Best design evidence we have: games help procedures, not facts. Put procedure practice (lockout order, startup checks) in the game; keep facts in the debrief (PF-34, PF-38) |
| Session-end design: players plan to stop and resume; stopping points show where a loop fails; cozy design removes pressure; 1-2 hour sessions suit some games | arXiv 2406.00189, design essays | S (weak) | Shift end is a natural stopping point; save and show "pick up here" summary (PF-21, PF-24, PF-123) |

Still open: facilitation prep-time data, control-group hazard-recognition outcomes, employer-reported results, 1910.147(c)(7) and Australian guarding clause primary text.

---
# Round 15 (5 searches): legal and delivery context
Not legal advice; none of this has been reviewed by a lawyer.
| Lesson | From | Ev. | For us |
|---|---|---|---|
| Australia: the Privacy Act employee-records exemption is narrow and OAIC says it is unlikely to cover organisations supplying training services to employers under contract, so a vendor would probably fall under the Australian Privacy Principles. Reform to remove the exemption was recommended; legislated status not checked. US state employee-data rules and record retention periods not covered | OAIC, ALRC | S | Learner record: collect the minimum, say what is stored, allow export and delete. Get a lawyer to check before any employer-contracted use (PF-32, PF-123) |
| US schools: FTC says a school can consent for a parent only for educational use, with no other commercial use of the data; FERPA "school official" route needs the school's direct control of data; data minimisation advised. Current COPPA rule text and enforcement not read | FTC FAQ, IAPP, EdWeek | S (secondary) | If used with under-13 students, ship with no accounts, local-only records and no analytics by default; state it in docs/PRIVACY.md (PF-32). Verify with FTC |
| Accessibility: US Section 508 applies to e-learning for US government; Australian Public Service requires WCAG 2.2 AA for its learning materials; the DDA does not name WCAG (my background knowledge, not verified) | TD.org, APS Academy | S for 508 and APS; B for DDA | A WCAG 2.2 AA-style checklist for the menus and documents is the common benchmark; a game cannot claim conformance without testing (PF-127) |
| Spacing is the well-supported finding (Cepeda 2006, 317 experiments, via secondary summaries); short-session advantages are mostly vendor claims; ATD warns micro-sessions alone do not build fluency | Blinkist, AWorld, ATD, Düsseldorf dissertation | S (secondary) | Design for repeated short shifts plus an occasional longer case. Do not market "microlearning" outcomes (PF-39) |
| Multilingual training: OSHA expects training in a language and vocabulary workers understand; practitioner advice favours demonstration, pictures and colour coding, and a comprehension check; no controlled study found. Vendor figures (69% higher fatal rates, 25% of accidents) are second-hand | SHRM, EHS Today, WSPS, UL | S (weak) | Spanish is already supported; add icons with every safety instruction and a teach-back check. Do not quote the second-hand statistics (PF-124) |

Still open: facilitation prep-time data, control-group hazard-recognition outcomes, employer-reported results, 1910.147(c)(7) and Australian guarding clause primary text, US state employee-data privacy and record retention.
