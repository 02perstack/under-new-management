# Fun review and safety-training review

## How I played, and what I could not do
- I cannot sit and feel a game as a person does. I played with bots and scripts on the real simulation (the same code the game runs), and looked at real screenshots of the Play menu, the Casual Factory order board, and the floor mid-run.
- **Played by bot:** Campaign (empty-site origin, all three difficulties, three skill levels: do nothing, buy stock but never service machines, and competent), Casual Factory (all four challenges), Friday Rush, Sandbox start state, Today's challenge (three seeds).
- **Not played:** Market vs rivals, Industry Circuit, Learn/guided path, the facilitator/session mode, the other two campaign origins, audio. Nothing here covers sound or how it feels in the hand. Greedy-bot results for Casual are about my bot as much as the game, and I say where.
- Standards are checked against what the game cites and against my searches. I am not a qualified safety professional, and the game itself says its safety content is "not reviewed by a qualified person".

---
# PART 1. FUN

## What already works
1. **It looks and reads well.** The isometric floor, the crew badges, floating "+$900 / ON TIME" labels, the truck at DISPATCH and the "YOU" marker give clear, charming feedback when an order lands (screenshot of the casual floor).
2. **Skill matters in the campaign.** Doing nothing fails; buying stock without servicing machines starts failing by shift 2 (machines sit broken for 21 minutes of shift 2 and all 220 of shift 3); servicing at the right moment (2 to 4 services a shift) keeps 7 to 8 of 8 orders on time. The cause and effect is real and teachable.
3. **Friday Rush is a real test.** Run with no input it misses the rush order (2 of 3 late). It is the one scenario where the first run punishes a passive player.
4. **The first Casual contract explains itself** ("Accept a job to start the line. Follow the order to dispatch. Upgrade after delivery."), and a machine upgrade is offered right at the first decision.
5. **There is room for more modes** (six on the Play menu), so the casual split you wanted slots in.

## What hurts fun (with numbers)
| # | Finding | Evidence |
|---|---|---|
| F1 | **Difficulty levels barely change play.** Supported, Standard and Hard differ by about $1,000 of starting cash. Every later shift gives the same cash change, on-time count and events. | Competent bot: shift-by-shift cash change identical across all three; final cash $40,113 / $38,113 / $37,113 |
| F2 | **Competent play snowballs smoothly with no tension.** Cash grows $3,000 to $5,000 every shift, 6 to 8 of 8 on time, no risk of failing. After shift 4 the run logged no events at all, so there are no stories to tell. | Events per shift: 129, 146, 29, then 0 |
| F3 | **The first shift passes with zero input.** A player who does nothing delivers 8 of 8 on time and earns $5,832. The first win does not feel earned. | Idle bot, shift 1 |
| F4 | **"Today's challenge" is not a challenge.** Doing nothing delivers 3 of 3 on time, and different daily seeds differ by about $200 of cash ($10,000 vs $10,200). Same seed twice is identical, which is right, but the seeds are too similar to feel like a different day. | Seeded runs, 3 seeds |
| F5 | **Failure is slow and quiet.** The idle player loses $728 a shift and has 44 orders piled up at shift 8 with $2,000 to $5,000 left. No game over, nothing forces a decision, and the broken-machine run just limps on. (I did not check whether the interface raises alarms.) | Idle and naive bots |
| F6 | **Casual is barely a game yet.** First Workshop is won with three Accept clicks (goal met at 295 simulated minutes, $8,710 cash). The decision is "pick a contract"; my greedy bot always took the highest price and it was fine. | Casual bot |
| F7 | **Lateness costs little.** Lean Start was won with 1 of 3 on time. In Express Orders my bot delivered 12 jobs with 0 on time and still held $26,220. (Bot-limited, but it shows late work is not a heavy penalty.) | Casual bot |
| F8 | **Money inflates with nothing to spend it on.** Packaging Changeover reached $48,050 by minute 1,500 while the goal was not yet met. | Casual bot |
| F9 | **A modal order dialog interrupts the floor.** Every contract goes through a large pop-up before the line starts; the screen you came to look at is behind it. | Screenshot of order board |
| F10 | **Layout glitch:** the toast "Order 01 delivered / paid +$900" prints over the "Alerts" and "What is happening?" buttons. | Screenshot, floor at minute 80 |
| F11 | **The Play menu gives six modes equal weight** and still calls Casual "Casual Factory"; the fun-first game you described is not separate yet. | Screenshot of Play menu |

## Fun by mode (my read, 1 = weak, 5 = strong)
| Mode | Fun now | Why |
|---|---|---|
| Campaign | 3 | Real skill, real cause and effect; flat difficulty, no variance, no failure states |
| Casual Factory | 2 | Charming but too few decisions; late work barely hurts |
| Friday Rush | 4 | Short, tense, needs input |
| Today's challenge | 1 | Passes with no input; seeds too alike |
| Sandbox | 3 | $40,000 and 8 open orders; empty-site start gives no machines. Not tested deeper |
| Market, Industry Circuit, Learn | not rated | Not played |

---
# PART 2. SAFETY TRAINING AND SAFETY GAMING: AUSTRALIA AND USA

## What the game does about standards
- **A source register exists** (`safety_basis`): it labels each lesson with a jurisdiction, source type and "checked" date, says the game "certifies no compliance, qualifies nobody for hazardous work and gives no hazardous task procedure", and marks everything "not reviewed by a qualified person". That is honest and correct.
- **Jurisdictions supported:** New South Wales (model WHS laws) and US federal OSHA general industry. It names other states and territories, Comcare and OSHA State Plan states as unsupported.
- **Eight plant hazard cases** cite NSW codes of practice and OSHA standards: machine guarding (NSW plant code; 29 CFR 1910.212), stored energy and lockout (1910.147), electrical (1910.303), moving plant and forklifts (1910.178), work at height (1910.28), confined space (1910.146), hot work (1910.252), heavy lift (1910.176, 1910.179). That is a sensible first set.
- **A hazard simulation exists:** seven hazard kinds (lifting, noise, dust, spill, hot work, guarding, stored energy), each with a design control (costs money, causes an install outage) and a workflow control (costs minutes), an exposure index, and a "compare control" run that shows exposure, output and cost side by side. Also layout checks (blocked egress, access, aisles, stack height) that can stop a machine, a near-miss and concern reporting with escalation to floor lead, general manager and owner, and an evidence-by-machine view that says "No evidence recorded. That is not the same as safe."

## Does it hit AU and US standards and practices?
Grade: **Strong** = present and aligned, **Partial** = present but thin, **Gap** = missing. [S] = from this session's searches, [B] = from my background knowledge, verify before relying.

| Area | AU | US | Game today | Grade |
|---|---|---|---|---|
| Hierarchy of controls (eliminate, substitute, isolate, engineer, administrative, PPE; admin and PPE least effective) [S] | WHS guidance | OSHA/NIOSH practice [B] | Controls are tagged "design" or "workflow" only; "Hearing protection" and "rota" are lumped. Response choices such as "remove the need" echo elimination but the hierarchy is never named | Partial |
| Machine guarding [S] | Plant code | 1910.212 | Case plus interlock control (85% reduction) vs pre-use check (35%) | Strong |
| Hazardous energy / lockout [S] | Energy isolation guidance | 1910.147 (program, training, periodic inspection) | Case plus isolation and lockout controls. I found no modelling of authorised vs affected employee training or periodic inspection [B] | Partial |
| Worker consultation and participation [S] | WHS consultation duty | ISO 45001, ANSI Z10 stress it | Reports carry a "consulted" flag and escalation; not framed as a consultation duty | Partial |
| Incident investigation [S] | ISO 45001 clause on incidents | Z10 | Investigation records exist | Partial (depth not checked) |
| Safety training design [S] | Instruction, training, supervision duty | ANSI/ASSP Z490.1 (needs analysis, delivery, evaluation, documentation) | No reference to Z490.1 or ISO 45001; evaluation is in-game decisions only | Gap |
| Licences and competency [S] | White card for construction sites; high risk work licence for forklifts, cranes, scaffolding (state regulators) | Operator training and evaluation for powered industrial trucks (1910.178) [B] | The forklift case never mentions a licence or operator evaluation | Gap |
| Safe work method statements for high-risk work [B] | WHS Regulations | Job hazard analysis is practice, not a rule [B] | Not present | Gap |
| Hazardous chemicals and safety data sheets [B] | WHS Regulations | HazCom 1910.1200 | Spills are modelled; SDS and labelling are not | Gap |
| Noise limits, manual tasks, first aid, emergency plans, fire, PPE selection [B] | Regulations and codes | 1910.95, .132, .38, .157 | Noise and lifting appear as exposure indices only | Partial |
| Notification and recordkeeping [B] | Notifiable incidents | OSHA 300 log, reporting rules | Not modelled | Gap |
| Other jurisdictions | Vic, Qld, WA etc. | State Plan states | Explicitly "unsupported" | Gap (and honestly flagged) |
| Qualified-person review | | | Outstanding on every safety lesson | Gap (flagged) |

Verdict: it is a **sound, honest first layer** on two jurisdictions with correct caveats, and a **long way from claiming alignment**. It teaches judgment under pressure well; it does not yet teach the rule set (licences, SWMS, chemicals, recordkeeping) or the training standard itself.

## Is it fun? (safety)
**Good:**
- Pressure is built into every case (a rush order, a deadline, "it's only five minutes"), which is how real safety decisions arrive. The follow-up principle "a workaround is evidence about the design of the work, not only about the person" matches the research on error and psychological safety.
- The compare-control run is a real toy: you try the cheap workflow fix against the expensive design fix and see output, cost and exposure change.
- Each response has a benefit, a cost and a debrief line, and none shows graphic harm (the test checks for it).

**Problems:**
- **S1. The eight cases appear unreachable in play.** I found no code in `game/` that loads the plant hazard cases; they are exercised only by a test. The project's own planning note rates them "Tier B at best: one scenario each, no player-built analysis, no instructor material".
- **S2. The answer pattern is guessable.** All eight cases have exactly three options, two defensible and one unsafe; in seven of eight the order is [best, good, bad], and the unsafe one is always last and named plainly ("Let it go ahead as a quick job"). I found no shuffling. A player who picks the longest or first option wins every time, so there is no learning from discrimination.
- **S3. The wrong answer is never tempting or even plausible,** so no tension. Real cases have a safe-looking option that fails, or two safe options with a real trade-off.
- **S4. Eight cases is about one sitting,** and the follow-up is one extra question per case.
- **S5. Training standard and licences are not part of the experience,** so a supervisor learns decisions but not what the law requires them to have in place.

---
# PART 3. THE LIST TO ADD (continues the numbering at 48)
**Fun, core loop**
48. Make difficulty real: Supported, Standard and Hard change breakdown rate, order volume, promise tightness and supplier delays, not just starting cash (P1).
49. The first shift needs one real decision to pass (a fault, or two orders competing) so the first win is earned (P1).
50. Add shift-to-shift variance and a small set of authored events (late supplier, rush order, absent worker, fault); from shift 4 the logs were empty (P1).
51. Today's challenge must punish doing nothing and must differ visibly by day (a daily twist or constraint) (P1).
52. Add soft-fail and rescue states with visible alarms (cash crunch, rescue plan, rebuild chapter) so slow failure becomes a story (P1).
53. Make late delivery matter: lost trust, repeat business, penalties that scale with difficulty. Re-test with a smarter bot (P1).
54. Casual contracts need real trade-offs (rush vs margin vs risk) so "highest price" is not always right (P1).
55. Fix the toast overlapping the Alerts and "What is happening?" buttons (P1, polish).
56. Replace the per-contract modal with an in-world order board for repeat contracts, and keep the big dialog for the first one (P2).
57. Give money something to buy in long runs (expansion goals, upgrades with trade-offs) (P2).
58. Play menu: one recommended path first, other modes grouped; split out the fun-first game as planned (P2).
**Safety training**
59. Wire the eight plant hazard cases into the Play and Learn paths and the learner record (P1).
60. Shuffle option order, vary the number of options, and add tempting or trade-off cases where the obvious safe answer costs something real (P1).
61. Label every control by hierarchy level (eliminate, substitute, isolate, engineer, administrative, PPE) in both AU and US wording; show rank in the compare-control result (P1).
62. Get a qualified AU and US safety professional to review the content; record reviewer and date in the register (P1).
63. Add a standards and practice map page in-game for facilitators: which clauses and codes each case rests on, mapped to ISO 45001 worker participation and ANSI/ASSP Z490.1 training criteria (P2).
64. Add licence and competency beats: forklift high risk work licence and white card (AU), powered industrial truck operator evaluation and LOTO authorised vs affected training (US). Verify wording with the reviewer first (P2).
65. Add missing hazard families: hazardous chemicals and safety data sheets, noise limits, manual tasks, emergency plans and first aid, PPE selection, incident notification and recordkeeping (P2).
66. Add a jurisdiction selector with an honest "this state is not covered" fallback; extend to Victoria, Queensland, Western Australia and common OSHA State Plan rules over time (P2).
67. Safety walk mini-game: find hazards on your own floor, scored on real finds vs false alarms, then compare to the evidence-by-machine view (P2).
68. Story consequences for choices (a named crew member's week) instead of only an exposure index; no graphic harm (P2).

---
# PART 4. SECOND PASS (the modes I skipped)

## Correction to Part 2
I wrote that the hierarchy of controls is "never named". That is wrong for the learning content: three draft safety modules exist, `sa1` hierarchy of controls (rank six controls from 1 Eliminate to 5 PPE, work out residual exposure and cost per point avoided, and spot the "a check is as good as a guard" misconception), `sa2` risk matrix, and `sa3` job safety analysis. They are marked "draft, not reviewed" and their source line reads "to be confirmed". What is still true: the in-sim controls themselves are tagged only "design" or "workflow", and none of the three modules is tied to Australian or US wording or sources yet.

## What I played this round
- **53 scenario files, run with no input:** 11 of the `two-loads-*` variants, 6 `method-*` cases and the sector and showcase scenarios.
- **3 role days and 3 short leadership cases** (each leadership case is 13 minutes).
- **The Learn, Train others and Create screens and the guided first shift** (screenshots).
- **Market:** my script did not produce a valid round (the rival firms had no machines, so revenue was zero). I draw no conclusions about Market and it still needs a real playthrough.

## What I found
| # | Finding | Evidence |
|---|---|---|
| G1 | **The Learn door has one card** ("Guided First Shift"). Role days, leadership cases, method modules and hazard cases are not on it. | Screenshot of Learn |
| G2 | **Role days cannot be reached in the game.** Nothing under `game/` references the role-day code. | Search of game code |
| G3 | **Method modules and "Case files" sit behind a link in the campaign progress report,** labelled "draft, not reviewed". A new player would not find them. | Search of game code |
| G4 | **Leadership cases are reachable but only from inside shift panels.** | Search of game code |
| G5 | **The guided first shift is a good idea:** save a copy, move a machine, run both plans, compare. The player is doing an experiment, which is fun and teaches layout. The tutorial card is text-heavy and the job ticket truncates its long step list. | Screenshots |
| G6 | **Eleven `two-loads-*` scenarios give almost identical idle results** (cash $6,600 to $6,760, 0 delivered). They may teach different things, but the family looks samey. | Scenario runs |
| G7 | **Six `method-*` cases pass with no input** (3 of 3 on time, $7,230). That is fine if the scored part is the analysis, but then the sim itself has no stakes. | Scenario runs |
| G8 | **The curriculum has four tracks (frontline, manager, executive, MBA) over only eight cases,** and no safety track for Australia or the US. | Curriculum catalogue |
| G9 | **Leadership cases run 13 minutes each and all complete.** That is a good size for a lesson. | Leadership runs |
| G10 | **Role days are scripted decision lists,** so I could not judge how they feel to play. The plant manager role had 2 refused actions and 2 refused delegations; I did not check whether that is intended. | Role day runs |

## More list items (continues from 68)
69. Make Learn a real path: guided first shift, then a handful of method modules, role days, leadership cases and the hazard cases, in order, with progress shown (P1).
70. Wire in the role days (P1).
71. Surface method modules and "Case files" from Learn and Train others, not a campaign report link (P1).
72. Confirm the sources for `sa1`, `sa2`, `sa3` (Safe Work Australia, NIOSH and OSHA, ISO 45001 wording), get them reviewed, and label the in-sim controls with the same hierarchy levels (P1).
73. Check that the eleven `two-loads-*` scenarios each teach something different; merge or pick-a-variant if not (P2).
74. For scenarios that pass with no input, show that the analysis is the scored part, or add stakes to the sim (P2).
75. Grow the curriculum beyond eight cases and add an Australian and a US safety track (P2).
76. Keep the guided first shift's "try two layouts and compare" idea and reuse it across Learn; chunk the tutorial text and stop the job ticket truncating (P2).
77. Give Market a real playthrough and check price, quality and on-time effects; not verified here (P1, verification).
