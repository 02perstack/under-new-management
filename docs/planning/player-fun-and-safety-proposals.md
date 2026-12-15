# Player fun, training depth and safety: consolidated proposals

**Status: proposal. Not approved scope, not a backlog and not release authority.** Live GitHub issues and recorded owner decisions decide what is built (see CLAUDE.md). Each proposal below needs its own issue, requirement IDs and write set before work starts. Nothing here claims a feature exists.

**Where this came from:** a long review session on 2026-12-14 that combined (1) design work on building, the machine catalogue, menus and visual consistency, (2) research on about 100 games, training programmes and standards bodies, (3) bot play of every mode I could drive and screenshots of the real screens, and (4) a safety-training review against Australian and US practice. Evidence labels: **S** = a source was found in that session, **B** = background knowledge not checked, **P** = observed by playing or reading this repo. Many sources are blogs, reviews or vendor pages; the working notes mark which.

**Limits to keep in mind:** bots and scripts played the game, not a human, so feel, audio and pacing in the hand are unjudged. Market, Industry Circuit, build-mode feel, facilitator mode and the other two campaign origins were not validly played. No safety content here has been reviewed by a qualified person, and nothing here is legal advice.

Priority: **P1** next, **P2** after, **P3** later.

---
## 1. Core loop: make it fun to play (all observed, P)
| ID | Proposal | Pri | Evidence |
|---|---|---|---|
| PF-01 | Difficulty must change play, not only starting cash. Supported, Standard and Hard currently give the same per-shift cash, on-time and events. Vary breakdown rate, order volume, promise tightness and supplier delay. | P1 | P: competent bot, final cash $40.1k / $38.1k / $37.1k |
| PF-02 | The first shift needs one real decision to pass. Doing nothing delivers 8 of 8 on time (+$5,832). | P1 | P |
| PF-03 | Add shift-to-shift variance and a small set of authored events (late supplier, rush order, absent worker, fault). The log is empty from shift 4 for a competent player. | P1 | P: events 129, 146, 29, 0 |
| PF-04 | Today's challenge must punish doing nothing and differ visibly by day (daily twist or constraint). An idle run delivers 3 of 3 and seeds differ by about $200. | P1 | P; daily seeds S (Spelunky, Slay the Spire) |
| PF-05 | Add soft-fail and rescue states with visible alarms (cash crunch, rescue plan, rebuild chapter). Failure is slow and quiet today. | P1 | P; Hades S |
| PF-06 | Late delivery must cost something real (trust, repeat business, penalties that scale with difficulty). Re-test with a smarter bot. | P1 | P (bot-limited) |
| PF-07 | Casual contracts need real trade-offs (rush vs margin vs risk) so "highest price" is not always right. | P1 | P |
| PF-08 | Fix the delivery toast printing over the Alerts and "What is happening?" buttons. | P1 | P: screenshot |
| PF-09 | Replace the modal on every repeat contract with an in-world order board; keep the big dialog for the first one. | P2 | P |
| PF-10 | Give money sinks in long runs (expansion goals, upgrades with trade-offs). One mode reached $48k with nothing to buy. | P2 | P; sinks and faucets S |
| PF-11 | Show the next hour's forecast (orders due, likely faults) with consistent icons; add "why did this run go well or badly" to every run. | P1 | S: Slay the Spire, Into the Breach |
| PF-12 | Every bad shift earns something (a skill note, an unlocked case). | P1 | S: Hades |
| PF-13 | Three scores per shift (cost, time, space), a local histogram of past runs, and side-by-side layout compare. | P2 | S: Opus Magnum |
| PF-14 | Weekly constraint twists on seeded challenges so a seed does not go stale; adaptive difficulty, if used, is visible and switchable by the facilitator. | P2 | S: Spelunky dailies, DDA reviews |

## 2. Pocket Factory (the fun-first tycoon, separate from the Training Sim)
Working name only; the owner has not confirmed it. Alternatives were Little Workshop and Tycoon Floor.
| ID | Proposal | Pri | Evidence |
|---|---|---|---|
| PF-20 | Split it into its own button, colour and rules. Core loop only, phone-level depth, still carrying the philosophies. No reports, learner record, MBA content or campaign in it. | P1 | Owner decision; P |
| PF-21 | First session fits in 5 to 6 minutes and ends on an unfinished goal. Early upgrades are quick and visible. | P1 | S: mobile benchmarks (vendor, one source) |
| PF-22 | Welcome-back summary of earnings with a sensible offline cap; upgrade timers lengthen over time. | P1 | S: idle design essays |
| PF-23 | A finish line and one optional long goal. No streak guilt or loss nudges. If a reset exists, the second run plays differently. | P2 | S: Universal Paperclips, Stardew, critics of prestige |
| PF-24 | Every run says why it went well or badly. | P1 | S: Kairosoft and Game Dev Tycoon reviews |

## 3. Training core
| ID | Proposal | Pri | Evidence |
|---|---|---|---|
| PF-30 | Five-phase debrief board (scene, reactions, description, analysis, application) with "predict before reveal". | P1 | S: PEARLS; retrieval practice meta-analyses |
| PF-31 | A skill evidence model: for each skill a claim, the evidence and the task, before building tasks. | P1 | S: evidence-centred design |
| PF-32 | Learner record with a baseline, a follow-up task and a retention re-test one to two weeks later. | P1 | S: Kirkpatrick critiques; video-only retention drop |
| PF-33 | Audit that skipping safety or training never scores better, and that reporting near-misses is rewarded, never penalised. | P1 | S: Edmondson; Papers Please and Frostpunk analyses |
| PF-34 | Error-safe sandbox with error-handling hints; proficiency gates; audit habits the sim teaches that are wrong on a real floor. | P1 | S: error management training meta-analysis; flight sim transfer |
| PF-35 | Stars and boards as information, not promised prizes; anonymous or team boards by default. | P1 | S: Deci, Koestner, Ryan; gamification meta-analyses |
| PF-36 | Brief, play, debrief wrapper on every case, with a facilitator guide and a repeat session per method. | P1 | S: serious-game meta-analyses; AACSB |
| PF-37 | Extra practice on the concepts that Lego-style lean games miss (takt time, setup reduction); a dice-style "feel the bottleneck" round before the formal constraint method. | P1 | S: 3L study; Goldratt dice game |
| PF-38 | Do not publish outcome claims. Measure our own baseline and follow-up first. No independent ROI evidence for manufacturing sims was found. | P1 | S |
| PF-39 | Interleave problem types across shifts; thinner feedback for advanced learners; a "daily 20 minutes" mode and a coach role. | P2 | S: Bjork; Toyota Kata |
| PF-40 | Failure chain in the debrief (one stall caused the next); named crew with personal consequences; no morality meter. | P2 | S |

## 4. Safety training: Australia and the USA
Today the game cites NSW (model WHS laws) and US federal OSHA general industry, and labels everything "not reviewed by a qualified person". It has a hazard simulation, a source register and eight hazard cases, plus three draft safety modules.
| ID | Proposal | Pri | Evidence |
|---|---|---|---|
| PF-50 | Wire the eight plant hazard cases into play and the learner record. No loader under `game/` was found; only a test uses them. | P1 | P |
| PF-51 | Shuffle options, vary their number, and add tempting or trade-off cases. In all eight cases the unsafe option is last, seven of eight share one order, and two of three are defensible. | P1 | P |
| PF-52 | Label every in-sim control by hierarchy level (eliminate, substitute, isolate, engineer, administrative, PPE) in Australian and US wording, and show rank in the compare-control result. Administrative controls and PPE are the least effective. | P1 | S: Safe Work Australia, state regulators |
| PF-53 | Confirm sources for the three draft modules (hierarchy of controls, risk matrix, job safety analysis), then get them reviewed. Their source line reads "to be confirmed". | P1 | P |
| PF-54 | Qualified Australian and US safety professionals review all safety content; record reviewer and date in the register. | P1 | P: review outstanding on every lesson |
| PF-55 | A standards and practice map page for facilitators: ISO 45001 worker participation, ANSI/ASSP Z490.1 training criteria (needs analysis, delivery, evaluation, documentation). | P2 | S |
| PF-56 | Licence and competency beats: white card and high risk work licence (Australia, state regulators), forklift operator training and evaluation, lockout/tagout training tiers (US). Verify wording with the reviewer first. | P2 | S for AU licences; B for US detail |
| PF-57 | Missing hazard families: hazardous chemicals and safety data sheets, noise limits, manual tasks, emergency plans and first aid, PPE selection, incident notification and recordkeeping. | P2 | S for AU emergency plan, first aid; B for the rest |
| PF-58 | A safe work method statement exercise for high-risk work, prepared in consultation with workers and specific to the site. | P2 | S |
| PF-59 | Record training evidence and check comprehension, not only attendance. OSHA's training booklet recommends records and says some standards require verifying employees understood. | P2 | S |
| PF-60 | Jurisdiction selector with an honest "not covered" fallback; extend to other states and to OSHA State Plan rules over time. Keep "not legal advice". | P2 | P |
| PF-61 | Safety walk mini-game: find hazards on your own floor, scored on real finds vs false alarms, then compare with the evidence-by-machine view. | P2 | S: hazard-spotting studies (small) |
| PF-62 | Near-miss reporting loop: fast acknowledgement and visible corrective action, since barriers sit mostly at management level. | P1 | S: Kentucky transport report; Edmondson |
| PF-63 | Story consequences for choices, with no graphic harm. | P2 | P |

Evidence note: serious games show gains in comprehension and in hazard identification in some studies; evidence for long-term retention and injury outcomes is thin, and studies are small and inconsistent.

## 5. Learn path and content reach
| ID | Proposal | Pri | Evidence |
|---|---|---|---|
| PF-70 | Make Learn a real path: guided first shift, method modules, role days, leadership cases and hazard cases, in order, with progress. Learn has one card today. | P1 | P |
| PF-71 | Wire in the role days. Nothing under `game/` references the role-day code. | P1 | P |
| PF-72 | Surface method modules and "Case files" from Learn and Train others; today they sit behind a link in the campaign progress report. | P1 | P |
| PF-73 | One concept per case or step; delete hint text once it is no longer needed; playtest Learn with three true novices. | P1 | S |
| PF-74 | Check the eleven `two-loads-*` scenarios each teach something different; merge into a pick-a-variant if not. | P2 | P |
| PF-75 | For scenarios that pass with no input, show that the analysis is the scored part, or add stakes. | P2 | P |
| PF-76 | Grow the curriculum beyond eight cases and add Australian and US safety tracks. | P2 | P |
| PF-77 | Reuse the guided first shift's "try two layouts and compare" idea; chunk the tutorial text and stop the job ticket truncating. | P2 | P |
| PF-78 | Give Market a real playthrough and check price, quality and on-time effects. Not verified. | P1 | verification task |

## 6. Menus, setup and onboarding
| ID | Proposal | Pri | Evidence |
|---|---|---|---|
| PF-80 | Regroup the Play menu under one recommended path; group other modes (story, quick, free). Retitle and regroup Settings into tabs; move Brand pack out of Create. | P2 | design notes |
| PF-81 | Shared setup sheet for new playthroughs: what it is, preset chips with a line each, Custom as a chip, one-sentence summary above Start, remembered last choice, locked options explained. | P2 | design notes; S: defaults and choice research |
| PF-82 | Learnable roles (Frontline, Manager, Executive, MBA) as cards on a sub-menu, not a drop-down. | P2 | owner decision |
| PF-83 | Keep a fast path and a working Back through any menu rework. | P1 | S: Football Manager 26 reviews |
| PF-84 | Built already: bookmark Continue with floor thumbnail, one first-shift button for new players, compact utility row. | done | P |

## 7. Building and machine placement
From the build-mode and machine-placement reviews (the Sims, Factorio, Two Point, Planet Coaster notes). Not tried by hand with a mouse.
| ID | Proposal | Pri | Evidence |
|---|---|---|---|
| PF-90 | Fix what is wrong first: the shelf covering the floor, the access marker drawn on the wrong tile for large machines, duplicate and stale messages. | P1 | P: code reading |
| PF-91 | One drawer with the floor always visible, replacing the two disagreeing price lists; cards with cycle time, load limit and size; recents. | P1 | design review |
| PF-92 | Real ghost with machine art, in and out arrows, and one short verdict at the cursor. | P1 | S: Factorio |
| PF-93 | One undo and redo stack covering placement, painting, settings and connections. | P1 | S: Factorio Friday Facts |
| PF-94 | Snap levels (full, half, quarter) with a visible key, a free-place modifier, a grid-line toggle, and room re-detection after every edit with the reason when a room is invalid. | P1 | S: Sims 4 player reports |
| PF-95 | Ctrl+C, V, X, Z in the floor designer; copy button visible. | P1 | S: shapez 2 reviews |
| PF-96 | Fair room rules: minimum sizes, capacity by size, reachable doors, no holes, nothing cut off. | P1 | design review |
| PF-97 | Drag to move, a small toolbar, free moves and full refunds until the shift starts (an owner decision, since it changes money rules). | P2 | design review |
| PF-98 | Edit finished rooms, wall brush, half walls, player-placed doors and windows; plan mode with live verdict and Ghost comparison. | P2 | design review |
| PF-99 | Placement shows missing needs live (power, access, flow). | P1 | S: Prison Architect |

## 8. Seeing and understanding the floor
| ID | Proposal | Pri | Evidence |
|---|---|---|---|
| PF-100 | Lenses: one question each, dim irrelevant objects, one hotkey each, at most five. | P1 | S: Oxygen Not Included, Cities: Skylines |
| PF-101 | Live bottleneck marker using constraint analysis, with zoom-to-problem from an alert. | P1 | S: Factorio |
| PF-102 | Show stock and production rate separately in flow views; one colour per product everywhere. | P1 | S: Anno 1800 |
| PF-103 | Crew alerts say why someone is unhappy; room quality affects morale; skills are visible on the person. | P1 | S: Two Point Hospital |
| PF-104 | Summary-first finance and crew screens with a "more" fold. | P1 | S |

## 9. Visual consistency
From the visual consistency review. Built already: catalogue, build shelf, room signs, pause menu, title screen.
| ID | Proposal | Pri |
|---|---|---|
| PF-110 | Move the catalogue's paper, slip and stamp helpers into the shared theme. | P2 |
| PF-111 | Restyle the job ticket and bottom HUD buttons to the paper look. | P2 |
| PF-112 | Operations desk, Business and Orders as ledger pages with one primary action per section. | P2 |
| PF-113 | Crew screen polish (type size, icon colour rule, rule lines). | P3 |
| PF-114 | Decide where serif type is used (paper documents only) and keep to it. | P2 |
| PF-115 | Shape or label on every colour cue; a colour-blind simulator pass. | P1 |

## 10. Facilitators, records and quality
| ID | Proposal | Pri | Evidence |
|---|---|---|---|
| PF-120 | Facilitator live view during play, then a "hardest decisions" list that seeds the next session. The cohort view should recommend an action, not only show numbers, and be evaluated with real teachers. | P1 | S: Kahoot; dashboard reviews |
| PF-121 | xAPI and cmi5 events from completables, accessibles, alternatives and game objects, with an Abandoned event, each mapped to a skill claim. | P2 | S |
| PF-122 | Multi-learner sessions with split floors so they must talk; anonymous class histogram for facilitators. | P2 | S: Overcooked |
| PF-123 | Save audit: atomic writes, rotating backups, choose save or autosave, conflict prompt on import, no silent overwrite. | P1 | S |
| PF-124 | Pseudolocalization run and a Spanish screenshot pass; budget about 30% extra width. | P1 | S: Godot docs |
| PF-125 | Test at 1280x800; UI scale option; text-size and spacing audit including the catalogue's small print. | P1 | S: Xbox guidelines |
| PF-126 | Explicit focus neighbours and visible focus on grids and the floor designer. | P1 | S: Godot, Xbox |
| PF-127 | Accessibility page listing the features that exist; audit against the Game Accessibility Guidelines basics. | P1 | S |
| PF-128 | Sound priority on press, stamp and place; music choice and mute; a one-frame feedback audit. | P2 | S |
| PF-129 | Profile before touching path code; share paths per destination if floors grow. | P2 | S: flow field write-up (blog) |

## Open research
Not yet answered: how Offworld Trading Company shows supply chains, Planet Zoo staff systems, independent evidence on teacher workload, simulation hazard-recognition outcomes with controls, long-term retention of safety games, and real employer-reported results from training sims. Also unplayed: Market, Industry Circuit, build-mode feel, facilitator mode, other campaign origins, audio.

## Working notes
The full research notes and the play review are kept outside the repo (workspace of the review session). Key sources: Game Accessibility Guidelines, Xbox Accessibility Guidelines, Safe Work Australia and state regulators, OSHA 29 CFR 1910 standards and OSHA 2254, ISO 45001, ANSI/ASSP Z490.1, PEARLS, Deci, Koestner and Ryan 1999, Keith and Frese 2008, Burke 2006, Factorio Friday Facts 255 and 412, and the xAPI serious games profile.
