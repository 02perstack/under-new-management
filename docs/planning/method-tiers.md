# Method tiers and build order

> **Working note.** Written by an AI coding agent for the project owner during planning. Kept for background; it is not approved scope.

Planning only. No game code changed. Date: 2026-12-11. Draft for owner approval.

This turns the 395 methods in `methods-catalogue.md` into tiers and a build order, using the bar in `college-level-standard.md`. Every method is taught at college level; the tier only sets how much material (A = full module, B = focused module, C = short lesson). Nothing here is reviewed by a subject expert. Every module stays "draft, not reviewed" until outside people check it.

## How the columns were chosen

- **Tier** is my judgement of how many distinct decisions and scenarios the method needs, not how important it is. A = core method of a role with three or more rising scenarios. B = sits inside a larger topic. C = narrow or specialist; one tight scenario.
- **Mainly trains** is the role most likely to use the method. Many methods serve more than one role; the first listed is the main one.
- **Player decision and result** is the one thing the player does and sees. Where the repo already models the consequence I used it (maintenance.gd, hazards.gd, inventory_policy.gd, investment_appraisal.gd, capital_plan.gd, scheduling.gd, standard_work.gd, risk_register.gd, skills_matrix.gd and others). Where it does not, the decision is what the new module would need. Several rows in the later groups are short because I wrote them quickly; the owner standard needs each rewritten into a full scenario brief before build.
- **Wave** is build order. Wave 1 is the owner's priority list plus the few lessons it cannot work without. Wave 2 is methods the repo partly has or that sit on systems we already have. Wave 3 needs new shared systems. Wave 4 is strategy, enterprise and soft-skill methods that are hard to mark fairly.
- **Needs first** names other methods (for example criticality before FMECA and RCM; payback before NPV) and shared systems. System tags: **RPACK** regional pack switch (laws, units, currency, spelling), needed by every Australia, Canada and USA method; **REG** register/table builder where the player enters and ranks rows; **STAT** statistics and chart engine with worked-example tests; **SCHED** scheduling and roster; **FIN** finance ledger and cost model; **FLOW** measured flow metrics; **GRAPH** network or diagram builder. Every row also needs the case builder and the rubric engine (see risks), so those are not repeated.
- **What the repo has** comes from opening the real file where I say so. Where I write "name appears in N files; I did not open them", the catalogue's name search found it but I did not check depth.

## Counts

| Wave | Tier A | Tier B | Tier C | Total |
|---|---|---|---|---|
| 1 | 13 | 7 | 3 | 23 |
| 2 | 20 | 78 | 8 | 106 |
| 3 | 2 | 86 | 64 | 152 |
| 4 | 0 | 27 | 87 | 114 |
| All | 35 | 198 | 162 | 395 |

Tier A 35, tier B 198, tier C 162. Wave 1 23, wave 2 106, wave 3 152, wave 4 114. Counts are produced by a script from the rows below and add up to 395 (391 in the first draft; SA25 to SA28 were added on 21 December 2026 for the plant hazard rebuild). EV12 and EV13, added on 29 December 2026 for #1763 and #1760, are not in these counts.

## Wave 1 build order

Owner order: maintenance family, hierarchy of controls and risk assessment, standard work/takt/line balancing, inventory rules and forecasting, payback and NPV. A few small lessons are in wave 1 because those methods use them (MTBF and availability for RCM and condition monitoring; Pareto and histogram for nearly everything; eight wastes as a warm-up).

1. MA1 Asset Criticality Analysis (tier A)
2. MA12 MTBF, MTTR and failure rate (tier B)
3. MA3 FMECA (tier A)
4. MA2 Reliability-Centred Maintenance (tier A)
5. MA4 Risk-Based Maintenance and Inspection (tier B)
6. MA7 Condition-based maintenance (tier A)
7. MA10 Run-to-failure decision (tier C)
8. SA1 Hierarchy of controls (tier A)
9. SA2 Risk matrix and risk assessment (tier A)
10. SA3 Job safety analysis (tier B)
11. LE13 Takt time and line balancing (tier A)
12. LE4 Standard work (tier A)
13. LE16 Overall equipment effectiveness (tier A)
14. SU3 Demand forecasting (tier A)
15. SU4 Forecast accuracy and bias (tier B)
16. SU1 Reorder point, safety stock and EOQ (tier A)
17. SU2 ABC and XYZ inventory classification (tier B)
18. FI4 Contribution margin and break-even analysis (tier A)
19. FI5 Capital budgeting (tier A)
20. DA1 Pareto analysis (tier B)
21. DA2 Histogram, run chart and scatter plot (tier B)
22. QU9 Pareto, fishbone and scatter analysis (tier C)
23. LE2 The eight wastes (tier C)

## Regional methods

The 32 methods in the Australia, Canada and USA groups each belong to one jurisdiction and need a regional pack switch before they can be taught. Their build order follows the jurisdiction profiles in PR 555 (issue 439, open at time of writing): only New South Wales and federal OSHA general industry have a profile. So the Australia and USA methods that rest on those profiles (duty of care, officer due diligence, consultation, notification, method statements; OSHA records, lock-out/hazard communication/guarding, forklift certification) are wave 3, and all other regional methods, including every Canadian one, are wave 4 until a profile exists. I did not read the profile source register; legal claims are "source to be confirmed" and need qualified review.

## What the repo already has, in short

I opened the headers and key functions of about 35 files in `game/sim/` and the method cases. The strongest existing floors are PDCA (locked prediction), A3 (evidence links), 8D (containment before cause), theory of constraints, standard work and the investment appraisal. None meets the standard: each has one scenario, no player-built analysis beyond a form, no instructor material, and unverified or missing sources. Several files say in their own comments that a definition was not checked against its source.

The brief mentioned `Training/role-days.json`. It does not exist in this checkout. The nearest things are `Training/cases/leadership-cases.json`, `Training/cases/learning-cases.json` (roles, short leadership cases) and the `Training/*.json` scenarios. I did not find a file of role days, so I did not grade one.

## Sources

The approved source list is in [METHOD_MODULES.md](../METHOD_MODULES.md#approved-sources) (owner decision, 17 December 2026, #990); the rest of this paragraph is from before it. I name no textbook per row. The standard requires named sources with edition; I am not confident enough of editions to list them row by row, so each row's source is **source to be confirmed** by whoever writes that module. Standards I am confident exist and would be starting points: ISO 55000, ISO 45001, ISO 9001, ISO 14001, ISO 50001, ISO 31000, ISO 22301, IEC 60812 (FMEA), IEC 61882 (HAZOP), IEC 61511 and IEC 61508 (functional safety), SAE JA1011 (RCM criteria), ISO 12100 (machinery safety), ISO 10012 and ISO/IEC 17025 (measurement and calibration). The NIST/SEMATECH e-Handbook of Statistical Methods exists and is already cited in `maintenance.gd`. Editions and clause numbers to be confirmed.

## Maintenance and asset management (29)

| ID | Method | Tier | Wave | Mainly trains | Player decision and result | Needs first | What the repo has, and does it meet the bar |
|---|---|---|---|---|---|---|---|
| MA1 | Asset Criticality Analysis (ACA) | A | 1 | maintenance planner, operations manager | Score each machine on safety, output, quality and repair cost, rank them, then watch the ranking decide where planned-service hours go | REG | Draft module built (`Training/modules/ma1-asset-criticality.json`), not reviewed. |
| MA2 | Reliability-Centred Maintenance (RCM) | A | 1 | maintenance planner, engineer | For each failure mode of a critical press pick PM, condition check, redesign or run-to-failure and see a month of downtime, cost and safety results | MA1 Asset Criticality Analysis, MA3 FMECA, MA12 MTBF, MTTR and failure rate | Draft module built (`Training/modules/ma2-rcm.json`), not reviewed. |
| MA3 | FMECA | A | 1 | maintenance planner, quality manager | Build the failure-mode table for one machine, score severity, occurrence, detection, and see the top-ranked modes drive which tasks cut breakdowns | MA1 Asset Criticality Analysis, MA12 MTBF, MTTR and failure rate, REG | Draft module built (`Training/modules/ma3-fmeca.json`), not reviewed. |
| MA4 | Risk-Based Maintenance and Inspection | B | 1 | maintenance planner, safety manager | Set an inspection interval from a risk score instead of the calendar and see missed failures against wasted inspection hours | MA1 Asset Criticality Analysis, MA3 FMECA, SA2 Risk matrix and risk assessment | Draft module built (`Training/modules/ma4-risk-based-inspection.json`), not reviewed. |
| MA5 | Total Productive Maintenance (TPM) | A | 2 | maintenance planner, production supervisor | Choose which TPM pillars to fund and see the six big losses and OEE move | LE16 Overall equipment effectiveness, MA6 Autonomous maintenance, MA29 Operator care and equipment history | Draft module built (`Training/modules/ma5-tpm-six-losses.json`), not reviewed. |
| MA6 | Autonomous maintenance | B | 2 | production supervisor, maintenance planner | Hand cleaning and inspection checks to operators and see early faults found against production minutes lost | MA5 Total Productive Maintenance, LE3 5S and 6S | Draft module built (`Training/modules/ma6-autonomous-maintenance.json`), not reviewed. |
| MA7 | Condition-based maintenance | A | 1 | maintenance planner | Set an alarm limit on a wear reading and see false alarms against late catches before failure | MA12 MTBF, MTTR and failure rate, MA3 FMECA, STAT | Draft module built (`Training/modules/ma7-condition-based.json`), not reviewed. |
| MA8 | Predictive maintenance (vibration, thermography, oil analysis) | B | 2 | maintenance planner, engineer | Pick a technique (vibration, thermography, oil) per failure mode and see warning lead time against cost | MA7 Condition-based maintenance | Draft module built (`Training/modules/ma8-monitoring-technique.json`), not reviewed. |
| MA9 | Preventive maintenance optimisation | B | 2 | maintenance planner | Cut, merge or move PM tasks from a task list and see compliance, breakdowns and labour hours change | MA2 Reliability-Centred Maintenance, MA28 Maintenance KPIs and PM compliance | Draft module built (`Training/modules/ma9-pm-optimisation.json`), not reviewed. |
| MA10 | Run-to-failure decision | C | 1 | maintenance planner, finance manager | Decide which low-consequence assets to let fail and compare the cost with the planned-service policy | MA1 Asset Criticality Analysis | maintenance.gd compare_policies runs planned against breakdown on the same orders. Partial: no criticality or cost-of-failure input, one comparison only. Draft module built (`Training/modules/ma10-run-to-failure.json`), not reviewed. |
| MA11 | Reliability block diagrams and availability | B | 2 | engineer, maintenance planner | Draw series and parallel blocks for a line, add a standby unit and see line availability and its cost | MA12 MTBF, MTTR and failure rate | Draft module built (`Training/modules/ma11-reliability-block-diagrams.json`), not reviewed. |
| MA12 | MTBF, MTTR and failure rate | B | 1 | maintenance planner | Work out MTBF, MTTR and availability from a failure log that includes units still running, and see how a plain average misleads | STAT | Draft module built (`Training/modules/ma12-mtbf-mttr.json`, draft, not reviewed; checks in `tests/maintenance_modules_tests.gd`). Not yet checked by a subject expert. |
| MA13 | Weibull analysis | B | 2 | maintenance planner, engineer | Fit shape and scale to failure ages, read wear-out against random failure and set a service interval | MA12 MTBF, MTTR and failure rate, STAT | The wear hazard is a Weibull form (cites the NIST handbook) inside the model. Draft module built (`Training/modules/ma13-weibull-analysis.json`), not reviewed. |
| MA14 | Fault tree analysis | B | 3 | maintenance planner, safety manager, quality manager | Build an AND/OR tree for a top event, compute its probability and choose which cut set to attack | MA12 MTBF, MTTR and failure rate, SA2 Risk matrix and risk assessment | Nothing built. |
| MA15 | Root cause analysis (5 whys, fishbone) | A | 2 | production supervisor, quality manager, maintenance planner | Run 5 whys and a fishbone against pinned evidence and see whether the repeat failure stops | DA16 Root cause with data | rca_evidence.gd lets a learner pin a shift event as evidence for a hypothesis. Draft module built (`Training/modules/ma15-root-cause-analysis.json`), not reviewed. |
| MA16 | Spares criticality (VED, ABC) and min-max stock | B | 2 | maintenance planner, buyer | Classify spares by criticality and value, set min-max, and see stock-outs against cash tied up | MA1 Asset Criticality Analysis, SU1 Reorder point, safety stock and EOQ, SU2 ABC and XYZ inventory classification, FIN | Draft module built (`Training/modules/ma16-critical-spares-min-max.json`), not reviewed. |
| MA17 | Planned shutdowns and turnarounds | B | 3 | maintenance planner, project manager | Plan scope, critical path and contractors for a turnaround and see overrun cost and restart quality | PJ1 Critical path method, MA18 Work planning and scheduling, MA27 Contractor management | Name appears in 6 files; I did not open them, so I cannot say it meets the bar. |
| MA18 | Work planning and scheduling (wrench time) | A | 2 | maintenance planner | Plan jobs (parts, permits, time) before scheduling them and see wrench time and backlog change | SCHED, MA19 Backlog management | Draft module built (`Training/modules/ma18-work-planning-and-scheduling.json`), not reviewed. |
| MA19 | Backlog management | B | 2 | maintenance planner | Prioritise and trim a work backlog and see its age and the emergency share | MA18 Work planning and scheduling, MA1 Asset Criticality Analysis | Name appears in 25 files; I did not open them, so I cannot say it meets the bar. |
| MA20 | CMMS and data quality | B | 2 | maintenance planner | Repair failure codes in a history table and see which analyses become possible | REG | Nothing built. |
| MA21 | Life-cycle costing | B | 2 | finance manager, maintenance planner, buyer | Compare purchase options on whole-life cost and see the ranking flip against price alone | FI5 Capital budgeting, FI14 Depreciation and asset valuation | Nothing built. |
| MA22 | Asset management system (ISO 55000) | C | 4 | executive, maintenance planner | Link asset objectives to decisions and find the gaps in an audit sample | MA1 Asset Criticality Analysis, ST11 Capital allocation | Name appears in 1 files; I did not open them, so I cannot say it meets the bar. |
| MA23 | Repair-or-replace analysis | B | 2 | maintenance planner, finance manager | Decide repair or replace as repair costs rise and find the economic life | MA21 Life-cycle costing, FI5 Capital budgeting | Nothing built. |
| MA24 | Lubrication management | C | 3 | maintenance planner | Set oil type, interval and contamination control and see bearing life change | MA12 MTBF, MTTR and failure rate | Name appears in 2 files; I did not open them, so I cannot say it meets the bar. |
| MA25 | Calibration management | C | 3 | quality manager, maintenance planner | Set calibration intervals from drift history and see measurement risk against cost | QU3 Measurement system analysis | Name appears in 12 files; I did not open them, so I cannot say it meets the bar. |
| MA26 | Obsolescence management | C | 4 | maintenance planner, engineer, buyer | Plan a last-time buy or redesign for a part the maker will drop | MA16 Spares criticality, EG13 ERP and master data governance | Nothing built. |
| MA27 | Contractor management | B | 3 | maintenance planner, safety manager, project manager | Select, induct and review a contractor on a shutdown and see safety and quality results | SA20 Contractor and visitor safety, PJ14 Procurement for projects and contractors | Nothing built. |
| MA28 | Maintenance KPIs and PM compliance | B | 2 | maintenance planner, operations manager | Pick a KPI set and see how a chosen target can be gamed and what it hides | MA18 Work planning and scheduling, DA14 Data quality and KPI design | Nothing built. |
| MA29 | Operator care and equipment history (bad actors) | C | 2 | maintenance planner, production supervisor | Rank equipment by lost time and pick the bad actors to attack | DA1 Pareto analysis, MA12 MTBF, MTTR and failure rate | Nothing built. |

## Safety and risk management (24)

| ID | Method | Tier | Wave | Mainly trains | Player decision and result | Needs first | What the repo has, and does it meet the bar |
|---|---|---|---|---|---|---|---|
| SA1 | Hierarchy of controls | A | 1 | safety manager, production supervisor | Choose a control for each hazard from eliminate down to PPE and see residual exposure and cost over time | REG | hazards.gd has apply_control and compare_control per hazard, but the hierarchy is not named or ranked. A base to build on; not the method. Draft module built (`Training/modules/sa1-hierarchy-of-controls.json`), not reviewed. |
| SA2 | Risk matrix and risk assessment | A | 1 | safety manager, production supervisor | Rate likelihood and consequence for a set of hazards with the same scale and see where raters disagree | SA1 Hierarchy of controls | Draft module built (`Training/modules/sa2-risk-matrix.json`), not reviewed. |
| SA3 | Job safety analysis (JSA, JHA, SWMS) | B | 1 | safety manager, production supervisor | Break a task into steps, hazards and controls and see the incident the missed step would have caused | SA1 Hierarchy of controls, SA2 Risk matrix and risk assessment | Draft module built (`Training/modules/sa3-job-safety-analysis.json`), not reviewed. |
| SA4 | Bow-tie analysis | B | 3 | safety manager | Draw causes, barriers and consequences round one hazard and see which barrier failed in a replay | SA1 Hierarchy of controls, SA2 Risk matrix and risk assessment, GRAPH | Nothing built. |
| SA5 | HAZOP and what-if studies | B | 3 | safety manager, engineer | Apply guide words to process nodes and record deviations, causes and safeguards | SA2 Risk matrix and risk assessment, GRAPH | Nothing built. |
| SA6 | Layers of protection analysis (LOPA) | B | 4 | safety manager, engineer | Count independent safeguards against a target frequency and see the gap | SA5 HAZOP and what-if studies, SA2 Risk matrix and risk assessment, STAT | Nothing built. |
| SA7 | Lock-out tag-out and isolation | B | 2 | safety manager, maintenance planner | Build an isolation plan for a job and see the energy you missed | SA1 Hierarchy of controls, SA3 Job safety analysis | Draft module built (`Training/modules/sa7-energy-isolation.json`), not reviewed. |
| SA8 | Permit to work | B | 3 | safety manager, maintenance planner | Issue, hand over and close a permit and see the clash between two jobs | SA3 Job safety analysis, SA7 Lock-out tag-out and isolation | Draft module built (`Training/modules/sa8-permit-to-work.json`), not reviewed. |
| SA9 | Management of change (safety) | B | 3 | safety manager, project manager | Review a change request before it removes a protection and see the incident it would have caused | SA2 Risk matrix and risk assessment, PJ17 Management of change | Nothing built. |
| SA10 | Incident investigation (ICAM, TapRooT, timeline) | A | 2 | safety manager, production supervisor | Build a timeline, find system causes and choose actions that do not blame a person | MA15 Root cause analysis, SA13 Safety culture and just culture | Draft module built (`Training/modules/sa10-incident-timeline.json`), not reviewed. |
| SA11 | Near-miss reporting | B | 2 | safety manager, production supervisor | Set up a reporting scheme and see how blame or slow feedback cuts reports | SA13 Safety culture and just culture | Draft module built (`Training/modules/sa11-near-miss-reporting.json`), not reviewed. |
| SA12 | Behaviour-based safety and safety observations | C | 3 | safety manager, production supervisor | Run observation rounds and see whether they find system faults or breed blame | SA13 Safety culture and just culture | Nothing built. |
| SA13 | Safety culture and just culture | B | 2 | safety manager, executive | Handle a mistake with just-culture rules and see reporting, trust and repeat risk | PE16 Teamwork and team development | Draft module built (`Training/modules/sa13-just-culture.json`), not reviewed. |
| SA14 | Safety management system (ISO 45001) | B | 4 | safety manager, executive | Run a plan-do-check-act cycle for safety and pass or fail a sample audit | SA2 Risk matrix and risk assessment, CP1 Internal audit programme | Nothing built. |
| SA15 | Lagging and leading safety indicators | B | 2 | safety manager, operations manager | Choose indicators and see which ones forecast injury and which ones are gamed | DA14 Data quality and KPI design | Draft module built (`Training/modules/sa15-leading-lagging-indicators.json`), not reviewed. |
| SA16 | Ergonomic assessment (RULA, REBA, NIOSH lifting) | C | 3 | safety manager, production supervisor | Score a task with a posture or lifting method and redesign it | SA1 Hierarchy of controls | Name appears in 2 files; I did not open them, so I cannot say it meets the bar. |
| SA17 | Noise, dust and chemical exposure assessment | C | 3 | safety manager | Measure an exposure against a limit and pick controls by hierarchy | SA1 Hierarchy of controls | Nothing built. |
| SA18 | Fatigue risk management | B | 2 | safety manager, HR / team leader, production supervisor | Build a roster and overtime plan and see fatigue, errors and cost | PE16 Teamwork and team development, PE10 Rostering, shift patterns and overtime | Name appears in 14 files; I did not open them, so I cannot say it meets the bar. |
| SA19 | Emergency response and drills | B | 2 | safety manager, production supervisor | Plan a drill, run it and review the gaps | SA2 Risk matrix and risk assessment | Name appears in 10 files; I did not open them, so I cannot say it meets the bar. |
| SA20 | Contractor and visitor safety | C | 3 | safety manager | Induct and supervise outsiders and see the hazard they bring | SA8 Permit to work | Nothing built. |
| SA21 | Psychosocial risk management | C | 4 | safety manager, HR / team leader | Find work-design causes of stress in a case and choose design fixes | SA13 Safety culture and just culture, PE14 Employee engagement and culture | Nothing built. |
| SA22 | Workers' compensation and return to work | C | 4 | HR / team leader, safety manager, finance manager | Manage an injury claim and return to work and see cost and recovery | SA13 Safety culture and just culture | Mentioned in docs or tests only; nothing built. |
| SA23 | Safety committees and worker representation | C | 4 | safety manager, HR / team leader | Run consultation and see which concerns reach action | SA13 Safety culture and just culture | Nothing built. |
| SA24 | Machinery guarding and functional safety | B | 3 | safety manager, engineer | Choose a guard, interlock or safe-stop design for a machine and test it with a bypass attempt | SA1 Hierarchy of controls, SA6 Layers of protection analysis | Draft module built (`Training/modules/sa24-machine-guarding.json`), not reviewed. |
| SA25 | Electrical safety at work | B | 3 | safety manager, production supervisor | Find what is live, decide who may work on it and plan the dead, tested state before anyone touches it | SA1 Hierarchy of controls, SA7 Lock-out tag-out and isolation | Added 21 December 2026 for the plant hazard rebuild (#499); the module replaces a fixed-choice case. Draft module built (`Training/modules/sa25-electrical-safety.json`), not reviewed. |
| SA26 | Work at height | B | 3 | safety manager, production supervisor | Plan a job at height from avoiding it down to fall arrest and rescue, and see what each choice leaves exposed | SA1 Hierarchy of controls, SA3 Job safety analysis | Added 21 December 2026 for the plant hazard rebuild (#501); the module replaces a fixed-choice case. Draft module built (`Training/modules/sa26-work-at-height.json`), not reviewed. |
| SA27 | Confined space entry | B | 3 | safety manager, production supervisor | Decide whether anyone needs to enter, then set the tests, isolation, attendant and rescue that must hold first | SA7 Lock-out tag-out and isolation, SA8 Permit to work | Added 21 December 2026 for the plant hazard rebuild (#502); the module replaces a fixed-choice case. Draft module built (`Training/modules/sa27-confined-space.json`), not reviewed. |
| SA28 | Lifting operations and lift planning | B | 3 | safety manager, production supervisor | Work out the load on each sling and the crane margin, and write the lift plan with its stop conditions | SA1 Hierarchy of controls, SA2 Risk matrix and risk assessment | Added 21 December 2026 for the plant hazard rebuild (#504); the module replaces a fixed-choice case. Draft module built (`Training/modules/sa28-lifting-operations.json`), not reviewed. |

## Quality management (24)

| ID | Method | Tier | Wave | Mainly trains | Player decision and result | Needs first | What the repo has, and does it meet the bar |
|---|---|---|---|---|---|---|---|
| QU1 | Statistical process control (SPC) | A | 2 | quality manager, production supervisor | Draw and read control charts on a live process and tell a real shift from noise | STAT, DA3 Control charts and variation | No control-chart tool found. dmaic_method.gd and pdca_method.gd use a 3-sigma noise check and quality_gates.gd samples orders; that is not an SPC floor. Draft module built (`Training/modules/qu1-control-charts.json`), not reviewed. |
| QU2 | Process capability (Cp, Cpk) | A | 2 | quality manager | Compute Cp and Cpk against tolerance and decide whether to centre, tighten or widen | QU1 Statistical process control, STAT | Draft module built (`Training/modules/qu2-process-capability.json`), not reviewed. |
| QU3 | Measurement system analysis (gauge R&R) | B | 2 | quality manager | Run a gauge study and see whether the gauge or the process causes the spread | STAT, QU1 Statistical process control | Draft module built (`Training/modules/qu3-gauge-study.json`), not reviewed. |
| QU4 | Failure mode and effects analysis (FMEA) | B | 2 | quality manager, engineer | Build a process FMEA and rank risk priority and see the detection gap | MA3 FMECA, REG | Draft module built (`Training/modules/qu4-process-fmea.json`), not reviewed. |
| QU5 | Control plans | C | 2 | quality manager | Write a control plan from an FMEA and see what an unplanned check misses | QU4 Failure mode and effects analysis | Name appears in 3 files; I did not open them, so I cannot say it meets the bar. |
| QU6 | APQP and PPAP | B | 4 | quality manager, project manager, engineer | Run a product launch through APQP phases and PPAP evidence and see the late finding | QU4 Failure mode and effects analysis, QU5 Control plans, PJ5 Stage gates and business cases | Nothing built. |
| QU7 | 8D problem solving | B | 2 | quality manager, production supervisor | Contain, find the cause and the escape point, and verify later | MA15 Root cause analysis, QU13 Non-conformance and corrective action | eightd_method.gd (containment before cause, escape point, later verification) plus a method case. Good mechanism; one case, no pack. |
| QU8 | Cost of poor quality | B | 2 | quality manager, finance manager | Split quality cost into prevention, appraisal and failure and see the shift after spending on prevention | FIN | Draft module built (`Training/modules/qu8-cost-of-poor-quality.json`), not reviewed. |
| QU9 | Pareto, fishbone and scatter analysis | C | 1 | quality manager, production supervisor | Sort defect data, pick the vital few and see a wrong grouping hide them | DA1 Pareto analysis | Draft module built (`Training/modules/qu9-pareto-fishbone-scatter.json`), not reviewed. |
| QU10 | Acceptance sampling (AQL) | C | 3 | quality manager | Choose a sampling plan and see risk to buyer and seller | STAT | Mentioned in docs or tests only; nothing built. |
| QU11 | Inspection and test planning | C | 3 | quality manager | Plan what to inspect, where and how often, and see cost against escapes | QU4 Failure mode and effects analysis, QU5 Control plans | Mentioned in docs or tests only; nothing built. |
| QU12 | Supplier quality management | B | 2 | quality manager, buyer | Rate suppliers, set incoming checks and see escapes | SU7 Supplier selection and scorecards, QU10 Acceptance sampling | Name appears in 6 files; I did not open them, so I cannot say it meets the bar. |
| QU13 | Non-conformance and corrective action (CAPA) | A | 2 | quality manager, production supervisor | Disposition a non-conformance and pick a corrective action that prevents repeat | MA15 Root cause analysis | lot_corrective_action.gd and returns exist; name appears in 15 files, not all opened. Draft module built (`Training/modules/qu13-nonconformance-and-capa.json`), not reviewed. |
| QU14 | Quality management system (ISO 9001) | B | 4 | quality manager, executive | Map an ISO 9001 system to processes and pass a sample audit | CP1 Internal audit programme | Nothing built. |
| QU15 | Internal and external audits | B | 4 | quality manager | Run an audit, grade findings and follow them to closure | CP1 Internal audit programme | Nothing built. |
| QU16 | Design of experiments (DOE) | B | 3 | quality manager, engineer | Plan a factorial test, run it and read main effects and interactions | STAT, DA5 Hypothesis testing and sample size | Nothing built. |
| QU17 | Quality function deployment | C | 4 | quality manager, engineer, commercial manager | Translate customer needs into design targets | CM8 Voice of the customer and NPS | Nothing built. |
| QU18 | Traceability and recall | B | 3 | quality manager, warehouse manager | Trace a lot forward and back during a recall and see the size of the recall | WA5 FIFO, FEFO and lot control | Name appears in 4 files; I did not open them, so I cannot say it meets the bar. |
| QU19 | Customer complaints handling | C | 3 | quality manager, commercial manager | Triage a complaint and answer with facts and a fix | CM9 Complaint recovery | Name appears in 2 files; I did not open them, so I cannot say it meets the bar. |
| QU20 | Six Sigma | C | 3 | quality manager | Place a project in DMAIC with belt-level tools and check its sigma claim | LE8 DMAIC, QU2 Process capability | Mentioned in docs or tests only; nothing built. |
| QU21 | Poka-yoke (mistake-proofing) | B | 2 | production supervisor, quality manager | Design a mistake-proofing device and see the defect it prevents | QU4 Failure mode and effects analysis | poka_yoke.gd exists; its own comment says the definition is unverified. Below the bar: one device scenario. |
| QU22 | Quality circles | C | 4 | quality manager, HR / team leader | Set up a circle and see what happens when management ignores it | PE14 Employee engagement and culture | Nothing built. |
| QU23 | Food safety (HACCP) and allergen control | B | 3 | quality manager | Identify critical control points and set limits and corrective actions | SA2 Risk matrix and risk assessment, QU9 Pareto, fishbone and scatter analysis | Name appears in 3 files; I did not open them, so I cannot say it meets the bar. |
| QU24 | Medical device and GMP controls (ISO 13485, 21 CFR 820) | C | 4 | quality manager | Control a design change and a record for a regulated product | CP3 Document and record control, EG13 ERP and master data governance | Mentioned in docs or tests only; nothing built. |

## Lean and continuous improvement (29)

| ID | Method | Tier | Wave | Mainly trains | Player decision and result | Needs first | What the repo has, and does it meet the bar |
|---|---|---|---|---|---|---|---|
| LE1 | Value stream mapping | A | 2 | production supervisor, operations manager | Map current state from measured flow and draw a future state | LE2 The eight wastes, FLOW | Draft module built (`Training/modules/le1-value-stream-mapping.json`), not reviewed. |
| LE2 | The eight wastes | C | 1 | production supervisor | Walk a process and sort the waste found by type | nothing | Draft module built (`Training/modules/le2-eight-wastes.json`), not reviewed. |
| LE3 | 5S and 6S | B | 2 | production supervisor | Run 5S in a work area and see time saved and the decay without sustain | nothing | five_s.gd covers the five steps with crew-time cost. Below the bar: it says the term origin is unverified; one bench, no instructor pack. |
| LE4 | Standard work | A | 1 | production supervisor | Write the work sequence for a station against takt and see variation when it is not followed | LE13 Takt time and line balancing | standard_work.gd has takt, element sequence and adherence-driven variation: closest existing floor to the bar. Still lacks line balancing across stations, sources and a second scenario. Draft module built (`Training/modules/le4-standard-work.json`), not reviewed. |
| LE5 | Kaizen events and daily kaizen | B | 2 | production supervisor, HR / team leader | Run a time-boxed improvement and see whether the gain lasts | LE3 5S and 6S, LE7 PDCA and the improvement kata | kaizen_event.gd is a time-boxed team event on the 5S bench. Below the bar: single scenario, not a real five-day event, no follow-through test. |
| LE6 | A3 problem solving | A | 2 | production supervisor, quality manager | Fill an A3 with evidence-linked cause and measured follow-up | MA15 Root cause analysis | a3_method.gd checks evidence links from current condition to follow-up, plus a method case. Draft module built (`Training/modules/le6-a3-problem-solving.json`), not reviewed. |
| LE7 | PDCA and the improvement kata | B | 2 | production supervisor | Predict a result before a trial, run it and judge against noise | STAT | pdca_method.gd locks the prediction before the change and judges against baseline noise, plus a method case. Strong mechanism; one scenario, no pack. |
| LE8 | DMAIC | A | 2 | quality manager, production supervisor | Take a problem through define to control with measured evidence | QU1 Statistical process control, QU2 Process capability | dmaic_method.gd (75 lines) plus a method case. Draft module built (`Training/modules/le8-dmaic.json`), not reviewed. |
| LE9 | SMED (quick changeover) | A | 2 | production supervisor | Split changeover tasks into internal and external and see lot sizes and flow change | LE13 Takt time and line balancing | Draft module built (`Training/modules/le9-faster-changeovers.json`), not reviewed. |
| LE10 | Kanban and pull systems | A | 2 | production supervisor, warehouse manager | Size a card loop and see stock-outs against inventory | SU1 Reorder point, safety stock and EOQ, LE13 Takt time and line balancing | Draft module built (`Training/modules/le10-kanban-loops.json`), not reviewed. |
| LE11 | CONWIP and DBR (drum-buffer-rope) | C | 3 | production supervisor | Cap work in process with a card count and see throughput | LE10 Kanban and pull systems, LE25 Little's law and queueing | Nothing built. |
| LE12 | Theory of constraints | A | 2 | production supervisor, operations manager | Find the constraint from measured flow, then exploit and subordinate it | FLOW | constraint_analysis.gd finds the constraint from measured flow; method case 'The faster machine'. Good base; one case, no sources opened. Draft module built (`Training/modules/le12-bottleneck.json`), not reviewed. |
| LE13 | Takt time and line balancing | A | 1 | production supervisor | Compute takt from demand and time, balance work elements across stations and see idle and overload | nothing | Draft module built (`Training/modules/le13-takt-line-balancing.json`), not reviewed. |
| LE14 | Heijunka (levelled production) | B | 2 | production supervisor | Level a mixed order book and see lead time and changeover trade-off | LE13 Takt time and line balancing, LE9 SMED | Name appears in 8 files; I did not open them, so I cannot say it meets the bar. |
| LE15 | Jidoka and andon | B | 3 | production supervisor, engineer | Set stop-and-call rules and see defects caught at source against stoppages | QU21 Poka-yoke | Nothing built. |
| LE16 | Overall equipment effectiveness (OEE) | A | 1 | production supervisor, maintenance planner | Compute availability, performance, quality and OEE from machine minutes and see which loss to attack | STAT | Draft module built (`Training/modules/le16-oee.json`), not reviewed. |
| LE17 | Cellular manufacturing and layout | B | 3 | production supervisor, engineer | Lay out a U-cell against a functional layout and see travel and flow | LE13 Takt time and line balancing, PJ15 Layout and facility planning | Nothing built. |
| LE18 | Visual management | C | 2 | production supervisor | Design a board that shows abnormal at a glance | LE4 Standard work | Mentioned in docs or tests only; nothing built. |
| LE19 | Gemba walks | B | 2 | production supervisor, operations manager | Walk the floor, observe and verify before deciding | nothing | gemba_walk.gd follows one order upstream with observations computed from the model; operator answers are authored. A claim about a waiting order can be checked on any floor (`game/ui/claim_hunt.gd`). No module. Draft module built (`Training/modules/le19-go-and-see.json`), not reviewed. |
| LE20 | Hoshin kanri (policy deployment) | B | 4 | executive, operations manager | Cascade a few objectives to owned targets with review dates | ST1 Strategic planning | hoshin.gd plus method case 'Seventy to ninety'. Below the bar: its own comment says the definition is unverified against any source. |
| LE21 | Catchball and daily management | C | 3 | operations manager, executive | Negotiate targets between levels and see what is lost if one level is skipped | LE20 Hoshin kanri | Name appears in 7 files; I did not open them, so I cannot say it meets the bar. |
| LE22 | Training Within Industry (job instruction, methods, relations) | B | 3 | production supervisor, trainer | Instruct a job, check and fix a method and handle a people problem | TR2 Job instruction | Nothing built. |
| LE23 | Lean accounting | C | 4 | finance manager | Value stream costing against standard costing and see decisions flip | FI2 Standard costing and variance analysis, LE1 Value stream mapping | Nothing built. |
| LE24 | Lean office and administrative flow | C | 4 | operations manager | Map an office process and cut hand-offs | LE26 Process mapping | Nothing built. |
| LE25 | Little's law and queueing | B | 2 | production supervisor, operations manager | Use WIP, throughput and lead time to predict and test a change | FLOW | Draft module built (`Training/modules/le25-littles-law.json`), not reviewed. |
| LE26 | Process mapping (SIPOC, swimlane) | C | 2 | production supervisor | Draw a swimlane or SIPOC for a cross-role process | nothing | Nothing built. |
| LE27 | Strategy deployment X-matrix | C | 4 | executive | Fill an X-matrix and check it links goals to actions | LE20 Hoshin kanri | Mentioned in docs or tests only; nothing built. |
| LE28 | Set-based and 3P design (production preparation process) | C | 4 | engineer, project manager | Keep several designs alive in a project and see rework avoided | EG1 Design for manufacture and assembly | Mentioned in docs or tests only; nothing built. |
| LE29 | Lean in healthcare and services (flow cells) | C | 4 | operations manager | Apply flow-cell ideas to a service process | LE12 Theory of constraints | Nothing built. |

## Production planning and control (18)

| ID | Method | Tier | Wave | Mainly trains | Player decision and result | Needs first | What the repo has, and does it meet the bar |
|---|---|---|---|---|---|---|---|
| PR1 | Sales and operations planning (S&OP) | A | 3 | operations manager, commercial manager, finance manager | Reconcile a demand plan with capacity and cash in a monthly cycle | SU3 Demand forecasting, PR4 Rough-cut capacity planning, FI3 Budgeting and rolling forecasts | Mentioned in docs or tests only; nothing built. |
| PR2 | Master production scheduling | B | 3 | operations manager, production supervisor | Build a master schedule against forecast and orders and see the effect of freezing | PR1 Sales and operations planning, SCHED | Draft module built (`Training/modules/pr2-master-schedule.json`), not reviewed. |
| PR3 | Material requirements planning (MRP) | A | 3 | production supervisor, buyer | Explode a bill of materials into timed purchase and make orders and see a late-part effect | PR2 Master production scheduling, EG5 Product lifecycle management and bills of material, SU1 Reorder point, safety stock and EOQ | Draft module built (`Training/modules/pr3-bill-of-materials.json`), not reviewed. |
| PR4 | Rough-cut capacity planning | B | 2 | operations manager | Check the plan against bottleneck hours before it is released | nothing | Draft module built (`Training/modules/pr4-rough-cut-capacity.json`), not reviewed. |
| PR5 | Finite and infinite scheduling | B | 3 | production supervisor | Schedule with and without capacity limits and see which plan is real | SCHED | Name appears in 1 files; I did not open them, so I cannot say it meets the bar. |
| PR6 | Dispatching rules (EDD, SPT, critical ratio) | B | 2 | production supervisor | Pick a dispatch rule and see lateness against flow time | SCHED | Draft module built (`Training/modules/pr6-dispatch-rules.json`), not reviewed. |
| PR7 | Batch sizing and lot sizing | B | 2 | production supervisor, buyer | Choose lot sizes and see setup against inventory cost | SU1 Reorder point, safety stock and EOQ, LE9 SMED | Draft module built (`Training/modules/pr7-lot-sizes.json`), not reviewed. |
| PR8 | Shop floor control and production reporting | C | 3 | production supervisor | Report progress and see how late reports hide problems | EG12 Manufacturing execution systems and data | Nothing built. |
| PR9 | Order promising (available-to-promise) | C | 3 | commercial manager, production supervisor | Promise a date from capacity and stock and see the broken promise | PR4 Rough-cut capacity planning | Mentioned in docs or tests only; nothing built. |
| PR10 | Rescheduling and expediting | C | 3 | production supervisor | Reschedule after a breakdown and weigh expedite cost against delay | PR6 Dispatching rules | Nothing built. |
| PR11 | Work in process control | B | 2 | production supervisor | Set WIP limits and see queues and lead time | LE25 Little's law and queueing | Draft module built (`Training/modules/pr11-wip-limits.json`), not reviewed. |
| PR12 | Yield and scrap management | B | 2 | production supervisor, quality manager | Track yield by step, find where scrap starts and cost it | QU9 Pareto, fishbone and scatter analysis, FIN | Draft module built (`Training/modules/pr12-yield-and-scrap.json`), not reviewed. |
| PR13 | Learning curves and standard times | C | 3 | production supervisor, HR / team leader | Forecast time per unit for a new job and see the cost of expecting too much | PE16 Teamwork and team development | Name appears in 2 files; I did not open them, so I cannot say it meets the bar. |
| PR14 | Method study and motion analysis | C | 3 | production supervisor, engineer | Film or time a manual task, cut needless motion, and see the new cycle time against the standard | LE4 Standard work | Nothing built. |
| PR15 | Capacity utilisation versus flow | B | 2 | operations manager, production supervisor | Raise utilisation on a flow line and see queues blow up | LE25 Little's law and queueing | Draft module built (`Training/modules/pr15-load-and-queues.json`), not reviewed. |
| PR16 | Make-to-stock, make-to-order, engineer-to-order choices | B | 4 | operations manager, commercial manager | Choose a customer-order decoupling point and see stock against delay | PR1 Sales and operations planning | Nothing built. |
| PR17 | Postponement and mass customisation | C | 4 | operations manager, commercial manager | Delay a variant step and see forecast risk fall | PR16 Make-to-stock, make-to-order, engineer-to-order choices | Nothing built. |
| PR18 | Outsourcing and subcontracting capacity | B | 3 | operations manager, buyer | Buy overflow capacity and see cost, quality and delay | SU10 Make-or-buy analysis | Name appears in 2 files; I did not open them, so I cannot say it meets the bar. |

## Supply chain and procurement (23)

| ID | Method | Tier | Wave | Mainly trains | Player decision and result | Needs first | What the repo has, and does it meet the bar |
|---|---|---|---|---|---|---|---|
| SU1 | Reorder point, safety stock and EOQ | A | 1 | warehouse manager, buyer | Set reorder point, safety stock and order size from demand, lead time and costs and see stock-outs against stock held | STAT | Draft module built (`Training/modules/su1-reorder-eoq.json`), not reviewed. |
| SU2 | ABC and XYZ inventory classification | B | 1 | warehouse manager, buyer | Classify items by value and variability and assign a different rule to each class | SU1 Reorder point, safety stock and EOQ | Draft module built (`Training/modules/su2-abc-xyz.json`), not reviewed. |
| SU3 | Demand forecasting (moving average, smoothing, bias) | A | 1 | warehouse manager, buyer, operations manager | Forecast with moving average and smoothing, choose the weights and see bias and error | STAT | Draft module built (`Training/modules/su3-demand-forecasting.json`), not reviewed. |
| SU4 | Forecast accuracy and bias (MAPE) | B | 1 | warehouse manager, buyer, operations manager | Measure MAPE and bias and see why a good-looking error hides a bias | SU3 Demand forecasting | Draft module built (`Training/modules/su4-forecast-accuracy.json`), not reviewed. |
| SU5 | Bullwhip effect | B | 3 | buyer, operations manager | Change an ordering policy and see order swings grow upstream | SU3 Demand forecasting, SU1 Reorder point, safety stock and EOQ | bullwhip.gd is a four-tier chain where amplification comes from the ordering policy. Good model; uses fictional teaching numbers and one scenario. |
| SU6 | Vendor-managed inventory and consignment | C | 4 | buyer, warehouse manager | Share stock data with a supplier and see its effect on stock and trust | SU1 Reorder point, safety stock and EOQ, SU7 Supplier selection and scorecards | Nothing built. |
| SU7 | Supplier selection and scorecards | B | 2 | buyer | Score suppliers on cost, delivery and quality and see the weights flip the choice | DA10 Multi-criteria decision analysis | Draft module built (`Training/modules/su7-supplier-scorecard.json`), not reviewed. |
| SU8 | Supplier relationship management | C | 4 | buyer | Handle a supplier problem as a partner or an adversary and see the outcome | SU7 Supplier selection and scorecards | Nothing built. |
| SU9 | Total cost of ownership | B | 2 | buyer, finance manager | Add freight, quality, stock and risk to price and see the ranking flip | SU7 Supplier selection and scorecards, FI12 Relevant costing and special orders | Draft module built (`Training/modules/su9-total-cost.json`), not reviewed. |
| SU10 | Make-or-buy analysis | B | 3 | buyer, finance manager, operations manager | Compare in-house and bought cost with capacity and risk | SU9 Total cost of ownership, FI12 Relevant costing and special orders | Nothing built. |
| SU11 | Strategic sourcing (Kraljic matrix) | B | 4 | buyer | Place items on a Kraljic grid and choose a sourcing approach for each | SU2 ABC and XYZ inventory classification, SU15 Supply risk and dual sourcing | Nothing built. |
| SU12 | Negotiation and contracts | B | 4 | buyer, commercial manager | Prepare, trade and close a supplier deal with other side's interests | SU9 Total cost of ownership | Nothing built. |
| SU13 | Tendering and bid evaluation | C | 4 | buyer | Write evaluation criteria and score bids fairly | SU7 Supplier selection and scorecards, DA10 Multi-criteria decision analysis | Nothing built. |
| SU14 | Procure-to-pay controls and three-way match | B | 2 | buyer, finance manager | Match order, receipt and invoice and stop a bad payment | FI18 Internal controls and segregation of duties | Draft module built (`Training/modules/su14-invoice-matching.json`), not reviewed. |
| SU15 | Supply risk and dual sourcing | B | 3 | buyer, operations manager | Weigh dual sourcing cost against a supply loss | SU7 Supplier selection and scorecards, ST6 Enterprise risk management | Name appears in 1 files; I did not open them, so I cannot say it meets the bar. |
| SU16 | Lead time and variability management | B | 2 | buyer, warehouse manager | Measure lead-time variation and set stock against it | SU1 Reorder point, safety stock and EOQ | Draft module built (`Training/modules/su16-lead-time-variation.json`), not reviewed. |
| SU17 | Inventory accuracy and cycle counting | B | 2 | warehouse manager | Plan cycle counts and find causes of record errors | SU2 ABC and XYZ inventory classification | Draft module built (`Training/modules/su17-cycle-counting.json`), not reviewed. |
| SU18 | Supply chain mapping and visibility | C | 3 | buyer | Map tiers and find single points of failure | SU15 Supply risk and dual sourcing | Name appears in 1 files; I did not open them, so I cannot say it meets the bar. |
| SU19 | Logistics network design | C | 4 | operations manager, warehouse manager | Choose sites and routes for cost against service | WA8 Transport management and carrier selection | Nothing built. |
| SU20 | Incoterms and customs | C | 4 | buyer | Pick a term and see who bears cost and risk | SU12 Negotiation and contracts | Nothing built. |
| SU21 | Reverse logistics and returns | B | 3 | warehouse manager | Process returns and decide repair, scrap or resell | QU13 Non-conformance and corrective action | returns.gd handles delivery exceptions and returns (receive, inspect, decide). Partial: a process, not a taught method with cost trade-offs. |
| SU22 | Sustainable and ethical sourcing | C | 4 | buyer, environment / compliance manager | Weigh price against supplier conduct | SU7 Supplier selection and scorecards, EV3 Waste hierarchy and resource recovery | Nothing built. |
| SU23 | Purchasing price variance and savings tracking | C | 3 | buyer, finance manager | Track price variance and see savings that do not reach the books | FI2 Standard costing and variance analysis | Mentioned in docs or tests only; nothing built. |

## Warehouse and distribution (16)

| ID | Method | Tier | Wave | Mainly trains | Player decision and result | Needs first | What the repo has, and does it meet the bar |
|---|---|---|---|---|---|---|---|
| WA1 | Slotting and pick-face design | B | 2 | warehouse manager | Place fast items near the dock and see travel time fall | SU2 ABC and XYZ inventory classification | Draft module built (`Training/modules/wa1-slotting.json`), not reviewed. |
| WA2 | Picking methods (batch, wave, zone, cluster) | B | 3 | warehouse manager | Compare batch, wave and zone picking on a day's orders | WA1 Slotting and pick-face design | Draft module built (`Training/modules/wa2-picking-methods.json`), not reviewed. |
| WA3 | Cross-docking | C | 4 | warehouse manager | Pass goods dock to dock and see storage saved against timing risk | WA6 Dock scheduling and yard management | Nothing built. |
| WA4 | Putaway and replenishment rules | B | 2 | warehouse manager | Set putaway and replenishment rules and see pick shortages | WA1 Slotting and pick-face design | Draft module built (`Training/modules/wa4-putaway-replenishment.json`), not reviewed. |
| WA5 | FIFO, FEFO and lot control | B | 2 | warehouse manager, quality manager | Rotate stock by date and lot and see expired stock | SU17 Inventory accuracy and cycle counting | Draft module built (`Training/modules/wa5-stock-rotation.json`), not reviewed. |
| WA6 | Dock scheduling and yard management | C | 3 | warehouse manager | Book dock slots and see queue and detention cost | SCHED | Nothing built. |
| WA7 | Load planning and cube utilisation | C | 3 | warehouse manager | Pack a truck for cube and weight and see freight cost | nothing | Nothing built. |
| WA8 | Transport management and carrier selection | B | 3 | warehouse manager, buyer | Pick carriers and modes and see cost against service | WA7 Load planning and cube utilisation | Name appears in 48 files; I did not open them, so I cannot say it meets the bar. |
| WA9 | Warehouse management system and labour management | C | 4 | warehouse manager | Use labour standards and see how they are gamed | WA1 Slotting and pick-face design | Mentioned in docs or tests only; nothing built. |
| WA10 | Material handling equipment selection | B | 3 | warehouse manager, engineer | Pick equipment for a flow and see the cost per move | FI5 Capital budgeting | Name appears in 28 files; I did not open them, so I cannot say it meets the bar. |
| WA11 | Warehouse safety (forklift and pedestrian separation, racking inspection) | B | 2 | warehouse manager, safety manager | Separate forklifts and people and inspect racking | SA1 Hierarchy of controls | Draft module built (`Training/modules/wa11-mobile-plant-and-people.json`), not reviewed. |
| WA12 | Order accuracy and perfect order measures | C | 3 | warehouse manager | Measure perfect order and find the weak step | DA14 Data quality and KPI design | Nothing built. |
| WA13 | Returns, damages and claims handling | C | 3 | warehouse manager, commercial manager | Settle a damage claim and see carrier cost | SU21 Reverse logistics and returns | Name appears in 5 files; I did not open them, so I cannot say it meets the bar. |
| WA14 | Cold chain and hazardous goods storage | C | 4 | warehouse manager, quality manager | Control temperature and segregate hazardous goods | SA1 Hierarchy of controls | Nothing built. |
| WA15 | Peak planning and temporary labour | C | 3 | warehouse manager, HR / team leader | Plan temporary labour for a peak and see errors and cost | PE10 Rostering, shift patterns and overtime | Nothing built. |
| WA16 | Automation and robotics business case | B | 3 | warehouse manager, finance manager | Build a business case for automation with NPV and risk | FI5 Capital budgeting, DA13 Cost-benefit and sensitivity analysis | Name appears in 6 files; I did not open them, so I cannot say it meets the bar. |

## Finance and costing (25)

| ID | Method | Tier | Wave | Mainly trains | Player decision and result | Needs first | What the repo has, and does it meet the bar |
|---|---|---|---|---|---|---|---|
| FI1 | Activity-based costing | B | 2 | finance manager | Allocate overhead by activity drivers and see product margins shift | FI9 Overhead absorption and allocation | activity_costing.gd: the learner declares two activity pools and drivers are counted from a week's orders. Below the bar: two pools only, no comparison to volume-based costing, no sources. |
| FI2 | Standard costing and variance analysis | A | 2 | finance manager, production supervisor | Set a standard, analyse price and usage variance and decide what to chase | FIN | Draft module built (`Training/modules/fi2-standard-costing-and-variances.json`), not reviewed. |
| FI3 | Budgeting and rolling forecasts | B | 2 | finance manager, operations manager | Build a budget and a rolling forecast and see variance | FI2 Standard costing and variance analysis | budget_variance.gd freezes a monthly budget and compares with the ledger. Partial: no rolling forecast. |
| FI4 | Contribution margin and break-even analysis | A | 1 | finance manager, commercial manager, operations manager | Compute break-even and contribution and see a decision flip with the cost split | FIN | Draft module built (`Training/modules/fi4-break-even.json`), not reviewed. |
| FI5 | Capital budgeting (payback, NPV, IRR) | A | 1 | finance manager, project manager, executive | Compute payback first, then NPV and IRR for a capital option, and see the choices differ | FI4 Contribution margin and break-even analysis | Draft module built (`Training/modules/fi5-capital-budgeting.json`), not reviewed. |
| FI6 | Working capital and cash conversion cycle | B | 2 | finance manager | Change terms and stock and see the cash cycle | FI7 Cash flow forecasting, SU1 Reorder point, safety stock and EOQ | Name appears in 1 files; I did not open them, so I cannot say it meets the bar. |
| FI7 | Cash flow forecasting | A | 2 | finance manager, executive | Forecast cash weekly and see the dip that profit does not show | FIN | cash_outlook.gd separates revenue, receipts and upcoming payments. Partial: a view, not a forecasting exercise. Draft module built (`Training/modules/fi7-weekly-cash-forecast.json`), not reviewed. |
| FI8 | Cost-volume-profit and pricing | B | 2 | finance manager, commercial manager | Set price and volume and see profit and risk | FI4 Contribution margin and break-even analysis | Name appears in 1 files; I did not open them, so I cannot say it meets the bar. |
| FI9 | Overhead absorption and allocation | B | 2 | finance manager | Absorb overhead with a rate and see under or over absorption | FI1 Activity-based costing | Name appears in 12 files; I did not open them, so I cannot say it meets the bar. |
| FI10 | Throughput accounting | C | 3 | finance manager, operations manager | Use throughput per bottleneck hour to pick a product | LE12 Theory of constraints, FI4 Contribution margin and break-even analysis | Nothing built. |
| FI11 | Make-or-buy and outsourcing costing | B | 3 | finance manager | Cost an outsourcing with avoidable and sunk cost | FI12 Relevant costing and special orders | Nothing built. |
| FI12 | Relevant costing and special orders | B | 2 | finance manager, commercial manager | Accept or refuse a special order using only relevant cost | FI4 Contribution margin and break-even analysis | Draft module built (`Training/modules/fi12-special-order.json`), not reviewed. |
| FI13 | Lease versus buy | C | 3 | finance manager | Compare lease and buy by cash and tax | FI5 Capital budgeting | Mentioned in docs or tests only; nothing built. |
| FI14 | Depreciation and asset valuation | B | 2 | finance manager | Apply straight-line depreciation and see its effect on profit and tax and asset value | FIN | Depreciation is named in 6 files; the owner chose straight-line (decision not yet posted to GitHub per project memory). I did not open the code. |
| FI15 | Inventory valuation (FIFO, weighted average) | C | 3 | finance manager, warehouse manager | Value stock by FIFO or average and see profit move | FI14 Depreciation and asset valuation | Mentioned in docs or tests only; nothing built. |
| FI16 | Financial ratio analysis | B | 3 | finance manager, executive | Read ratios from statements and diagnose a firm | FIN | Nothing built. |
| FI17 | Earned value and project cost control | B | 3 | project manager, finance manager | Track planned, earned and actual cost on a project | PJ1 Critical path method | Nothing built. |
| FI18 | Internal controls and segregation of duties | B | 3 | finance manager | Separate duties and see a fraud route | SU14 Procure-to-pay controls and three-way match | Nothing built. |
| FI19 | Fraud detection and ethics | C | 4 | finance manager, executive | Spot red flags and handle an ethics breach | FI18 Internal controls and segregation of duties | Nothing built. |
| FI20 | Credit control and debtor management | B | 3 | finance manager, commercial manager | Set credit terms and chase debt and see bad debt | FI7 Cash flow forecasting | Name appears in 6 files; I did not open them, so I cannot say it meets the bar. |
| FI21 | Insurance and risk transfer | C | 4 | finance manager, executive | Choose retention and cover and see a loss | ST6 Enterprise risk management | Nothing built. |
| FI22 | Tax, grants and incentives | C | 4 | finance manager | Apply an incentive and see its conditions | FI5 Capital budgeting | Name appears in 2 files; I did not open them, so I cannot say it meets the bar. |
| FI23 | Energy cost management and tariffs | C | 3 | finance manager, environment / compliance manager | Shift load against a tariff and see the bill | EV2 Energy management | Nothing built. |
| FI24 | Zero-based and priority-based budgeting | C | 4 | finance manager, operations manager | Rebuild a budget from need | FI3 Budgeting and rolling forecasts | Name appears in 2 files; I did not open them, so I cannot say it meets the bar. |
| FI25 | Balanced scorecard and KPIs | B | 3 | executive, operations manager | Pick measures across four views and see a perverse incentive | DA14 Data quality and KPI design | Name appears in 1 files; I did not open them, so I cannot say it meets the bar. |

## Commercial and customer (14)

| ID | Method | Tier | Wave | Mainly trains | Player decision and result | Needs first | What the repo has, and does it meet the bar |
|---|---|---|---|---|---|---|---|
| CM1 | Customer segmentation and profitability | B | 3 | commercial manager, finance manager | Rank customers by profit after cost to serve | FI1 Activity-based costing | Nothing built. |
| CM2 | Pricing strategy and bid margin | B | 3 | commercial manager, finance manager | Set a bid margin and see win rate against profit | FI8 Cost-volume-profit and pricing | Name appears in 7 files; I did not open them, so I cannot say it meets the bar. |
| CM3 | Quotation and estimating | B | 3 | commercial manager, production supervisor | Estimate a quote from routings and see the margin that erodes | FI2 Standard costing and variance analysis, PR4 Rough-cut capacity planning | quote_model.gd builds a quote from routing and wage; name appears in 19 files. Partial: no margin-erosion or estimating-error exercise opened. |
| CM4 | Contract review and risk | B | 3 | commercial manager | Find risk in terms and see the penalty | CM5 Service level agreements | Nothing built. |
| CM5 | Service level agreements | C | 3 | commercial manager, operations manager | Set a service level and see its cost | SU1 Reorder point, safety stock and EOQ | Draft module built (`Training/modules/cm5-service-level.json`), not reviewed. |
| CM6 | Order management and customer communication | C | 3 | commercial manager | Keep customers informed and see trust effects | PR9 Order promising | Nothing built. |
| CM7 | Key account management | C | 4 | commercial manager | Balance one big customer against others | CM1 Customer segmentation and profitability | Nothing built. |
| CM8 | Voice of the customer and NPS | C | 3 | commercial manager, quality manager | Collect and act on feedback and see NPS limits | nothing | Mentioned in docs or tests only; nothing built. |
| CM9 | Complaint recovery | C | 3 | commercial manager, quality manager | Recover a customer and see the cost | QU19 Customer complaints handling | Nothing built. |
| CM10 | Market analysis and competitor review | C | 4 | commercial manager, executive | Read a market and rival and decide | ST1 Strategic planning | Mentioned in docs or tests only; nothing built. |
| CM11 | Product mix and portfolio decisions | B | 3 | commercial manager, operations manager, finance manager | Choose a mix under a bottleneck | FI10 Throughput accounting | Mentioned in docs or tests only; nothing built. |
| CM12 | Capacity versus sales commitments | B | 3 | commercial manager, operations manager | Stop a sale that capacity cannot meet | PR4 Rough-cut capacity planning | Nothing built. |
| CM13 | Warranty and after-sales service | C | 4 | commercial manager, quality manager | Set a warranty reserve and handle claims | QU13 Non-conformance and corrective action | Mentioned in docs or tests only; nothing built. |
| CM14 | Tender compliance and probity | C | 4 | commercial manager, environment / compliance manager | Answer a tender within rules | SU13 Tendering and bid evaluation | Nothing built. |

## Project and change management (18)

| ID | Method | Tier | Wave | Mainly trains | Player decision and result | Needs first | What the repo has, and does it meet the bar |
|---|---|---|---|---|---|---|---|
| PJ1 | Critical path method (CPM) and PERT | A | 2 | project manager | Build a network, find the critical path and see float and a delay | GRAPH | Draft module built (`Training/modules/pj1-critical-path.json`), not reviewed. |
| PJ2 | Gantt and resource levelling | B | 2 | project manager | Level resources on a plan and see the clash | PJ1 Critical path method | Nothing built. |
| PJ3 | Earned value management | B | 3 | project manager, finance manager | Report and forecast cost and schedule performance | PJ1 Critical path method, FI17 Earned value and project cost control | Nothing built. |
| PJ4 | Risk register and contingency | B | 2 | project manager | Rate risks, plan responses and see contingency use | SA2 Risk matrix and risk assessment | risk_register.gd: ordinal likelihood and impact 1-5, owner, controls, before and after. Good base; no scoring-scale exercise. |
| PJ5 | Stage gates and business cases | B | 3 | project manager, executive | Decide go or stop at a gate with a business case | FI5 Capital budgeting | Nothing built. |
| PJ6 | Work breakdown structure and scope control | B | 2 | project manager | Break scope down and control creep | nothing | Nothing built. |
| PJ7 | Stakeholder analysis and RACI | C | 3 | project manager | Map stakeholders and plan engagement | nothing | Nothing built. |
| PJ8 | Change management (Kotter, ADKAR) | B | 3 | project manager, HR / team leader | Plan a change using Kotter or ADKAR and see adoption | PJ7 Stakeholder analysis and RACI | Nothing built. |
| PJ9 | Commissioning and handover | B | 2 | project manager, engineer | Test and hand over equipment with a checklist | nothing | Name appears in 31 files; I did not open them, so I cannot say it meets the bar. |
| PJ10 | Pilot, trial and rollout | B | 2 | project manager | Pilot a change and decide to roll out | LE7 PDCA and the improvement kata | Name appears in 39 files; I did not open them, so I cannot say it meets the bar. |
| PJ11 | Benefits realisation | C | 3 | project manager, finance manager | Track whether benefits arrived | FI5 Capital budgeting | Nothing built. |
| PJ12 | Agile and Scrum basics for improvement teams | C | 4 | project manager | Run short sprints on an improvement backlog | nothing | Mentioned in docs or tests only; nothing built. |
| PJ13 | Lessons learned and post-project review | C | 3 | project manager | Hold a review and record lessons | nothing | Nothing built. |
| PJ14 | Procurement for projects and contractors | C | 3 | project manager, buyer | Pick contract type and see risk allocation | SU12 Negotiation and contracts | Nothing built. |
| PJ15 | Layout and facility planning (systematic layout planning) | B | 3 | project manager, engineer | Plan a layout by flow and closeness | LE17 Cellular manufacturing and layout | Nothing built. |
| PJ16 | Capital project governance | B | 4 | project manager, executive | Govern a project through approvals | PJ5 Stage gates and business cases | Nothing built. |
| PJ17 | Management of change (engineering and process) | B | 3 | engineer, project manager | Control a process change before it is made | SA9 Management of change | Nothing built. |
| PJ18 | Programme and portfolio management | C | 4 | project manager, executive | Choose among projects on a limited budget | FI5 Capital budgeting | Nothing built. |

## People, leadership and supervision (29)

| ID | Method | Tier | Wave | Mainly trains | Player decision and result | Needs first | What the repo has, and does it meet the bar |
|---|---|---|---|---|---|---|---|
| PE1 | Situational leadership | B | 3 | HR / team leader, production supervisor | Match leadership style to a worker's skill and will and see output and morale | PE16 Teamwork and team development | Mentioned in docs or tests only; nothing built. |
| PE2 | Coaching conversations (GROW) | A | 2 | HR / team leader, production supervisor | Hold a GROW conversation with a worker and see their growth and trust | PE3 Giving feedback and difficult conversations | Draft module built (`Training/modules/pe2-grow-coaching.json`), not reviewed. |
| PE3 | Giving feedback and difficult conversations | A | 2 | HR / team leader, production supervisor | Deliver feedback on a mistake and see how it lands for different workers | nothing | difficult_conversation.gd logs a talk with one worker, trust and voice safety; feedback effect is non-monotonic. Good base; one worker type at a time, no rubric. Draft module built (`Training/modules/pe3-feedback-on-a-mistake.json`), not reviewed. |
| PE4 | Delegation and span of control | B | 2 | production supervisor, operations manager | Delegate a task by skill and risk and see quality and trust | PE6 Skills matrix and competency management | delegation.gd is delegated site roles with an audit trail, not the management method of delegating by skill and risk. Below the bar for this method. |
| PE5 | Performance management and goal setting | B | 3 | HR / team leader, operations manager | Set goals and rate fairly and see the effect of bias | PE3 Giving feedback and difficult conversations, DA19 Cognitive bias and decision traps | Nothing built. |
| PE6 | Skills matrix and competency management | B | 2 | HR / team leader, production supervisor | Build a matrix, find single points of failure and plan cover | nothing | skills_matrix.gd shows the matrix, single points of failure, cover and a training suggestion. Draft module built (`Training/modules/pe6-skills-matrix.json`), not reviewed. |
| PE7 | Training needs analysis and evaluation (Kirkpatrick) | B | 3 | trainer, HR / team leader | Find a skill gap and judge whether training worked using Kirkpatrick levels | PE6 Skills matrix and competency management, TR5 Spaced practice and retrieval | Nothing built. |
| PE8 | Mentoring and apprenticeships | C | 3 | HR / team leader, trainer | Pair mentor and apprentice and see knowledge pass on | PE6 Skills matrix and competency management | Name appears in 10 files; I did not open them, so I cannot say it meets the bar. |
| PE9 | On-the-job training and sign-off | B | 2 | trainer, production supervisor | Train and sign off a worker and see quality during learning | PE6 Skills matrix and competency management, TR2 Job instruction | Name appears in 21 files; I did not open them, so I cannot say it meets the bar. |
| PE10 | Rostering, shift patterns and overtime | A | 2 | HR / team leader, production supervisor | Build a roster with overtime and see cover, fatigue and cost | SCHED | Draft module built (`Training/modules/pe10-rosters-and-overtime.json`), not reviewed. |
| PE11 | Absence and attendance management | B | 2 | HR / team leader, production supervisor | Respond to absence patterns fairly and see the cost | PE18 Discipline, grievance and fair process | Name appears in 22 files; I did not open them, so I cannot say it meets the bar. |
| PE12 | Recruitment and selection | B | 3 | HR / team leader | Choose a hire from imperfect evidence and see the outcome | PE20 Diversity, inclusion and fair work | Name appears in 5 files; I did not open them, so I cannot say it meets the bar. |
| PE13 | Onboarding and induction | C | 3 | HR / team leader, production supervisor | Induct a new starter and see early leaving | PE9 On-the-job training and sign-off | Name appears in 4 files; I did not open them, so I cannot say it meets the bar. |
| PE14 | Employee engagement and culture | B | 3 | HR / team leader, executive | Act on a survey and see morale and output | PE3 Giving feedback and difficult conversations | Name appears in 6 files; I did not open them, so I cannot say it meets the bar. |
| PE15 | Conflict resolution and mediation | B | 3 | HR / team leader, production supervisor | Mediate a dispute between two workers | PE3 Giving feedback and difficult conversations | Nothing built. |
| PE16 | Teamwork and team development (Tuckman) | C | 3 | HR / team leader, production supervisor | Guide a team through formation stages | nothing | Nothing built. |
| PE17 | Industrial relations and enterprise agreements | B | 4 | HR / team leader, executive | Bargain on an agreement and see strike risk | PE22 Pay, bonus and incentive design | Mentioned in docs or tests only; nothing built. |
| PE18 | Discipline, grievance and fair process | B | 3 | HR / team leader, production supervisor | Run a fair disciplinary process and see the legal and trust effect | PE3 Giving feedback and difficult conversations | Nothing built. |
| PE19 | Workforce planning and succession | B | 4 | HR / team leader, executive | Plan numbers and succession for growth and retirement | PE6 Skills matrix and competency management | Mentioned in docs or tests only; nothing built. |
| PE20 | Diversity, inclusion and fair work | C | 4 | HR / team leader | Remove a bias in a process and see who it helps | PE12 Recruitment and selection | Nothing built. |
| PE21 | Wellbeing and employee assistance | C | 3 | HR / team leader | Offer support and see its effect on absence | PE11 Absence and attendance management | crew_wellbeing.gd models fatigue, morale and retention. A model, not a taught support method. |
| PE22 | Pay, bonus and incentive design | B | 4 | HR / team leader, finance manager | Design an incentive and see it backfire | DA14 Data quality and KPI design | Nothing built. |
| PE23 | Communication: shift handover, huddles, tier meetings | B | 2 | production supervisor | Run handover and huddles and see what is lost | nothing | handover.gd keeps business facts apart from the checklist; huddle.gd runs the start-of-shift huddle. Good base; one scenario each. |
| PE24 | Meeting effectiveness | C | 2 | production supervisor | Run a meeting with agenda and actions and see follow-through | nothing | Name appears in 6 files; I did not open them, so I cannot say it meets the bar. |
| PE25 | Time management and prioritisation (Eisenhower) | C | 3 | production supervisor, operations manager | Prioritise a day's demands and see what slips | nothing | Nothing built. |
| PE26 | Decision making under pressure | B | 3 | production supervisor, operations manager | Decide in a fast event with imperfect data | DA19 Cognitive bias and decision traps | Nothing built. |
| PE27 | Ethics and speaking up | B | 3 | production supervisor, operations manager | Face a pressure to cut a corner and see the effect of speaking up | SA13 Safety culture and just culture | Nothing built. |
| PE28 | Managing remote and contract workers | C | 4 | production supervisor, HR / team leader | Manage contractors and shift staff you rarely see | PE23 Communication: shift handover, huddles, tier meetings | Nothing built. |
| PE29 | Handling a variety of languages and literacy on the floor | C | 3 | production supervisor, HR / team leader | Instruct across language barriers and see errors | TR10 Language and literacy support | Nothing built. |

## Strategy, governance and executive (22)

| ID | Method | Tier | Wave | Mainly trains | Player decision and result | Needs first | What the repo has, and does it meet the bar |
|---|---|---|---|---|---|---|---|
| ST1 | Strategic planning (SWOT, PESTEL) | B | 3 | executive | Use SWOT and PESTEL for a firm and see how each shapes a choice | nothing | Nothing built. |
| ST2 | Porter's five forces and competitive position | C | 4 | executive | Assess forces in an industry | ST1 Strategic planning | Nothing built. |
| ST3 | Portfolio and growth choices (BCG, Ansoff) | C | 4 | executive | Choose growth options using BCG and Ansoff | ST1 Strategic planning, CM11 Product mix and portfolio decisions | Nothing built. |
| ST4 | Scenario planning | B | 4 | executive | Plan for several futures and see a robust choice | ST1 Strategic planning, DA8 Monte Carlo and risk analysis | Nothing built. |
| ST5 | OKRs | C | 4 | executive, operations manager | Set objectives and key results and see gaming | LE20 Hoshin kanri | Nothing built. |
| ST6 | Enterprise risk management (ISO 31000) | B | 3 | executive | Rate enterprise risks and choose treatments | SA2 Risk matrix and risk assessment, PJ4 Risk register and contingency | Nothing built. |
| ST7 | Board governance and director duties | C | 4 | executive | Handle a director duty issue | FI19 Fraud detection and ethics | Name appears in 1 files; I did not open them, so I cannot say it meets the bar. |
| ST8 | Financial reporting for executives | B | 3 | executive, finance manager | Read statements and report to a board | FI16 Financial ratio analysis | Name appears in 4 files; I did not open them, so I cannot say it meets the bar. |
| ST9 | Mergers, acquisitions and integration | C | 4 | executive | Value and integrate an acquisition | FI5 Capital budgeting, ST8 Financial reporting for executives | Mentioned in docs or tests only; nothing built. |
| ST10 | Business model and value proposition | C | 4 | executive | Test a value proposition | ST1 Strategic planning | Mentioned in docs or tests only; nothing built. |
| ST11 | Capital allocation | B | 3 | executive, finance manager | Allocate scarce capital across projects | FI5 Capital budgeting, PJ18 Programme and portfolio management | Name appears in 1 files; I did not open them, so I cannot say it meets the bar. |
| ST12 | Organisation design and structure | C | 4 | executive, HR / team leader | Choose a structure and span of control | PE4 Delegation and span of control | Nothing built. |
| ST13 | Corporate social responsibility and ESG | C | 4 | executive, environment / compliance manager | Weigh ESG choices | EV4 Carbon accounting | Nothing built. |
| ST14 | Regulatory compliance and licence to operate | B | 4 | executive, environment / compliance manager | Hold a licence and respond to a breach | CP5 Legal register and obligations | Nothing built. |
| ST15 | Crisis management and communication | B | 3 | executive | Run a crisis response and communication | SA19 Emergency response and drills, ST16 Business continuity and disaster recovery | Mentioned in docs or tests only; nothing built. |
| ST16 | Business continuity and disaster recovery (ISO 22301) | B | 3 | executive, operations manager | Plan for an outage and test recovery | ST6 Enterprise risk management | maintenance.gd also holds a business-continuity section (outage, fallback, controlled shutdown). Partial: no ISO 22301 structure. |
| ST17 | Innovation and R&D portfolio | C | 4 | executive, engineer | Pick R and D bets | ST3 Portfolio and growth choices | Mentioned in docs or tests only; nothing built. |
| ST18 | Digital transformation and Industry 4.0 | C | 4 | executive, engineer | Choose digital steps in the right order | EG13 ERP and master data governance | Nothing built. |
| ST19 | Intellectual property and know-how | C | 4 | executive | Protect know-how | nothing | Mentioned in docs or tests only; nothing built. |
| ST20 | Public affairs and community relations | C | 4 | executive | Handle community concern | EV11 Noise, dust and odour with the community | Nothing built. |
| ST21 | Exit, sale and succession of the business | C | 4 | executive | Plan a sale or succession | ST9 Mergers, acquisitions and integration | Nothing built. |
| ST22 | Benchmarking | C | 3 | executive, operations manager | Benchmark honestly and avoid copying blindly | DA18 Benchmarking and best practice | Name appears in 1 files; I did not open them, so I cannot say it meets the bar. |

## Environment, energy and sustainability (11)

| ID | Method | Tier | Wave | Mainly trains | Player decision and result | Needs first | What the repo has, and does it meet the bar |
|---|---|---|---|---|---|---|---|
| EV1 | Environmental management system (ISO 14001) | B | 4 | environment / compliance manager, executive | Run a plan-do-check-act cycle for environmental aspects | CP1 Internal audit programme | Nothing built. |
| EV2 | Energy management (ISO 50001) | B | 3 | environment / compliance manager, operations manager | Find big energy users and act | FI23 Energy cost management and tariffs | Nothing built. |
| EV3 | Waste hierarchy and resource recovery | C | 3 | environment / compliance manager | Choose a waste path by hierarchy | SA1 Hierarchy of controls | Nothing built. |
| EV4 | Carbon accounting (scopes 1, 2, 3) | B | 3 | environment / compliance manager, finance manager | Count scopes 1, 2, 3 for a plant | nothing | Name appears in 5 files; I did not open them, so I cannot say it meets the bar. |
| EV5 | Water management | C | 4 | environment / compliance manager | Cut water use and discharge | nothing | Nothing built. |
| EV6 | Spill response and containment | B | 3 | environment / compliance manager, safety manager | Respond to a spill and contain it | SA19 Emergency response and drills | Name appears in 7 files; I did not open them, so I cannot say it meets the bar. |
| EV7 | Hazardous waste and chemical management | C | 3 | environment / compliance manager, safety manager | Store and label chemicals | SA17 Noise, dust and chemical exposure assessment | Nothing built. |
| EV8 | Circular economy and product take-back | C | 4 | environment / compliance manager, commercial manager | Plan take-back | SU21 Reverse logistics and returns | Nothing built. |
| EV9 | Life-cycle assessment | C | 4 | environment / compliance manager, engineer | Compare product life cycles | EV4 Carbon accounting | Nothing built. |
| EV10 | Environmental incident reporting | C | 3 | environment / compliance manager | Report an incident to the regulator | CP4 Regulatory inspections and enforcement | Nothing built. |
| EV11 | Noise, dust and odour with the community | C | 4 | environment / compliance manager | Handle a community complaint | SA17 Noise, dust and chemical exposure assessment | Nothing built. |
| EV12 | Checking green claims | C | 3 | environment / compliance manager, commercial manager | Sort claims from true to not true, name the proof and answer a customer who checks a false one | nothing | Draft module built (`Training/modules/ev12-check-a-green-claim.json`, #1763), not reviewed. |
| EV13 | Winning support for a cleaner method | C | 3 | environment / compliance manager | Choose whom to ask first and see what a small trial changes | nothing | Draft module built (`Training/modules/ev13-win-support-cleaner-method.json`, #1760), not reviewed. |

## Engineering, design and technology (18)

| ID | Method | Tier | Wave | Mainly trains | Player decision and result | Needs first | What the repo has, and does it meet the bar |
|---|---|---|---|---|---|---|---|
| EG1 | Design for manufacture and assembly | B | 3 | engineer | Redesign a part to cut cost and parts | QU4 Failure mode and effects analysis | Mentioned in docs or tests only; nothing built. |
| EG2 | Design FMEA and tolerance stack-up | B | 4 | engineer, quality manager | Stack tolerances and find a design risk | QU4 Failure mode and effects analysis | Nothing built. |
| EG3 | Value engineering and value analysis | C | 4 | engineer, finance manager | Cut cost without cutting function | FI12 Relevant costing and special orders | Nothing built. |
| EG4 | Engineering change control and revisions | B | 2 | engineer, production supervisor | Control a change and its revisions | PJ17 Management of change | Name appears in 28 files; I did not open them, so I cannot say it meets the bar. |
| EG5 | Product lifecycle management and bills of material | B | 2 | engineer, production supervisor | Keep a correct bill of materials | EG4 Engineering change control and revisions | Name appears in 16 files; I did not open them, so I cannot say it meets the bar. |
| EG6 | Process capability and equipment qualification (IQ, OQ, PQ) | B | 3 | engineer, quality manager | Qualify equipment with IQ OQ PQ | QU2 Process capability | Name appears in 14 files; I did not open them, so I cannot say it meets the bar. |
| EG7 | Prototyping and testing | C | 3 | engineer | Test a prototype and learn | LE7 PDCA and the improvement kata | Name appears in 1 files; I did not open them, so I cannot say it meets the bar. |
| EG8 | TRIZ and creative problem solving | C | 4 | engineer | Solve a contradiction | nothing | Nothing built. |
| EG9 | Reliability engineering and testing | B | 4 | engineer, maintenance planner | Test life of a part and predict failure | MA13 Weibull analysis | Nothing built. |
| EG10 | Automation and controls basics (PLC, SCADA) | C | 3 | engineer | Read PLC logic basics | nothing | Mentioned in docs or tests only; nothing built. |
| EG11 | Operational technology cyber security | C | 4 | engineer | Protect plant controls | EG10 Automation and controls basics | Nothing built. |
| EG12 | Manufacturing execution systems and data | C | 4 | engineer, production supervisor | Use shop-floor data | EG13 ERP and master data governance | Name appears in 1 files; I did not open them, so I cannot say it meets the bar. |
| EG13 | ERP and master data governance | B | 3 | engineer, operations manager | Govern master data and see errors spread | nothing | Mentioned in docs or tests only; nothing built. |
| EG14 | Digital twins and simulation modelling | C | 4 | engineer | Test a plan in a model | DA7 Discrete-event simulation | Mentioned in docs or tests only; nothing built. |
| EG15 | Industrial IoT and sensors | C | 3 | engineer, maintenance planner | Choose sensors and data | MA7 Condition-based maintenance | Name appears in 7 files; I did not open them, so I cannot say it meets the bar. |
| EG16 | Machine vision and inline inspection | C | 4 | engineer, quality manager | Set an inspection camera and see false rejects | QU1 Statistical process control | Nothing built. |
| EG17 | Additive manufacturing and tooling decisions | C | 3 | engineer | Pick print or machine a part | FI12 Relevant costing and special orders | Name appears in 22 files; I did not open them, so I cannot say it meets the bar. |
| EG18 | Standards and codes (ISO, ASTM, AS, EN) | C | 3 | engineer, quality manager | Find and apply a standard | nothing | Name appears in 20 files; I did not open them, so I cannot say it meets the bar. |

## Data, analysis and decision methods (19)

| ID | Method | Tier | Wave | Mainly trains | Player decision and result | Needs first | What the repo has, and does it meet the bar |
|---|---|---|---|---|---|---|---|
| DA1 | Pareto analysis | B | 1 | quality manager, production supervisor | Build a Pareto from raw data and decide where to act | nothing | Draft module built (`Training/modules/da1-pareto-analysis.json`), not reviewed. |
| DA2 | Histogram, run chart and scatter plot | B | 1 | quality manager, production supervisor | Draw run chart, histogram and scatter and read each | nothing | Draft module built (`Training/modules/da2-run-chart.json`), not reviewed. |
| DA3 | Control charts and variation | A | 2 | quality manager, production supervisor | Set limits and apply run rules | DA2 Histogram, run chart and scatter plot | Draft module built (`Training/modules/da3-control-limits-run-rules.json`), not reviewed. |
| DA4 | Regression and correlation basics | C | 3 | quality manager, engineer | Fit a line and see a false link | DA2 Histogram, run chart and scatter plot | Name appears in 1 files; I did not open them, so I cannot say it meets the bar. |
| DA5 | Hypothesis testing and sample size | B | 3 | quality manager, engineer | Test a change and size a sample | DA2 Histogram, run chart and scatter plot | Name appears in 1 files; I did not open them, so I cannot say it meets the bar. |
| DA6 | Design of experiments | B | 3 | quality manager, engineer | Run a factorial test | DA5 Hypothesis testing and sample size | Nothing built. |
| DA7 | Discrete-event simulation | B | 4 | operations manager, engineer | Build and run a queue model | DA8 Monte Carlo and risk analysis | Nothing built. |
| DA8 | Monte Carlo and risk analysis | B | 3 | operations manager, finance manager | Simulate risk of a project | DA7 Discrete-event simulation | Nothing built. |
| DA9 | Decision trees and expected value | C | 3 | operations manager, finance manager | Weigh expected value | nothing | Name appears in 1 files; I did not open them, so I cannot say it meets the bar. |
| DA10 | Multi-criteria decision analysis (weighted scoring) | B | 2 | buyer, operations manager | Score options with weights and test sensitivity | nothing | Nothing built. |
| DA11 | Linear programming and product mix optimisation | B | 4 | operations manager, finance manager | Find the best product mix | FI10 Throughput accounting | Nothing built. |
| DA12 | Queueing and capacity analysis | B | 3 | operations manager, production supervisor | Size a service point | LE25 Little's law and queueing | Mentioned in docs or tests only; nothing built. |
| DA13 | Cost-benefit and sensitivity analysis | B | 2 | finance manager, operations manager | Test an assumption on a decision | FI5 Capital budgeting | Nothing built. |
| DA14 | Data quality and KPI design | B | 2 | operations manager | Design a KPI and see it gamed | nothing | Draft module built (`Training/modules/da14-kpi-design.json`), not reviewed. |
| DA15 | Dashboards and visual reporting | C | 3 | operations manager | Build a dashboard and see a misleading one | DA14 Data quality and KPI design | Mentioned in docs or tests only; nothing built. |
| DA16 | Root cause with data (comparison, is/is-not analysis) | B | 2 | quality manager, production supervisor | Compare is and is-not facts | DA1 Pareto analysis | Draft module built (`Training/modules/da16-is-is-not.json`), not reviewed. |
| DA17 | Trend, seasonality and demand sensing | B | 3 | warehouse manager, operations manager | Split trend from season | SU3 Demand forecasting | Name appears in 1 files; I did not open them, so I cannot say it meets the bar. |
| DA18 | Benchmarking and best practice | C | 4 | operations manager | Compare to peers fairly | DA14 Data quality and KPI design | Name appears in 1 files; I did not open them, so I cannot say it meets the bar. |
| DA19 | Cognitive bias and decision traps | B | 3 | executive, operations manager | Spot bias in a past decision | nothing | Nothing built. |

## Training, competence and learning design (11)

| ID | Method | Tier | Wave | Mainly trains | Player decision and result | Needs first | What the repo has, and does it meet the bar |
|---|---|---|---|---|---|---|---|
| TR1 | Competency frameworks and sign-off | B | 2 | trainer, HR / team leader | Build a competency framework and sign off | PE6 Skills matrix and competency management | Name appears in 28 files; I did not open them, so I cannot say it meets the bar. |
| TR2 | Job instruction (show, tell, do, review) | B | 2 | trainer, production supervisor | Show, tell, do and review a job | nothing | Draft module built (`Training/modules/tr2-job-instruction.json`), not reviewed. |
| TR3 | After-action reviews and debriefs | B | 2 | trainer, production supervisor | Run a debrief and find lessons | nothing | debrief_data.gd and debrief_board.gd exist; name appears in 17 files. Partial: not graded in depth. |
| TR4 | Case method and role play | C | 3 | trainer | Run a case and role play | nothing | Nothing built. |
| TR5 | Spaced practice and retrieval | C | 3 | trainer | Plan spaced review | nothing | Nothing built. |
| TR6 | Simulation-based assessment | B | 3 | trainer | Assess in a simulation with a rubric | TR1 Competency frameworks and sign-off | run_rubric.gd exists; name appears in 23 files. Not graded; owner's standard needs a rubric with levels and unfamiliar follow-up. |
| TR7 | Mentoring and coaching programmes | C | 4 | trainer, HR / team leader | Run a programme | PE8 Mentoring and apprenticeships | Nothing built. |
| TR8 | Cross-training and flexible workforce | B | 2 | trainer, production supervisor | Cross-train for cover and see skill decay | PE6 Skills matrix and competency management | Name appears in 10 files; I did not open them, so I cannot say it meets the bar. |
| TR9 | Knowledge capture from retiring experts | C | 4 | trainer, production supervisor | Capture a retiring expert's know-how | TR2 Job instruction | Nothing built. |
| TR10 | Language and literacy support | C | 3 | trainer | Support low literacy | nothing | Mentioned in docs or tests only; nothing built. |
| TR11 | Career paths and certifications | C | 4 | trainer, HR / team leader | Map a career path | TR1 Competency frameworks and sign-off | Name appears in 26 files; I did not open them, so I cannot say it meets the bar. |

## Compliance, audit and assurance (10)

| ID | Method | Tier | Wave | Mainly trains | Player decision and result | Needs first | What the repo has, and does it meet the bar |
|---|---|---|---|---|---|---|---|
| CP1 | Internal audit programme | B | 3 | quality manager, environment / compliance manager | Plan and run an audit programme | nothing | Nothing built. |
| CP2 | Management review | C | 3 | executive, quality manager | Review a system's performance | CP1 Internal audit programme | Nothing built. |
| CP3 | Document and record control | B | 3 | quality manager | Control documents and records | nothing | Nothing built. |
| CP4 | Regulatory inspections and enforcement | B | 3 | environment / compliance manager, safety manager | Face an inspection | CP5 Legal register and obligations | Nothing built. |
| CP5 | Legal register and obligations | C | 3 | environment / compliance manager, safety manager | Keep a legal register | nothing | Nothing built. |
| CP6 | Product compliance and labelling | C | 3 | quality manager, commercial manager | Label and comply | nothing | Name appears in 3 files; I did not open them, so I cannot say it meets the bar. |
| CP7 | Supplier audits | C | 3 | quality manager, buyer | Audit a supplier | CP1 Internal audit programme, SU7 Supplier selection and scorecards | Mentioned in docs or tests only; nothing built. |
| CP8 | Data privacy and records | C | 4 | environment / compliance manager, HR / team leader | Handle personal records | nothing | Mentioned in docs or tests only; nothing built. |
| CP9 | Whistleblower and speak-up systems | C | 4 | environment / compliance manager, HR / team leader | Run a speak-up line | PE27 Ethics and speaking up | Nothing built. |
| CP10 | Certification audits (ISO 9001, 14001, 45001) | B | 4 | quality manager, environment / compliance manager | Prepare for a certification audit | CP1 Internal audit programme | Nothing built. |

## Operations communication and daily management (7)

| ID | Method | Tier | Wave | Mainly trains | Player decision and result | Needs first | What the repo has, and does it meet the bar |
|---|---|---|---|---|---|---|---|
| OP1 | Tiered daily meetings | B | 2 | production supervisor, operations manager | Run tiers of daily meetings and escalate | PE23 Communication: shift handover, huddles, tier meetings | huddle.gd runs a start-of-shift huddle from real exceptions. One tier only on the floor. Draft module built (`Training/modules/op1-daily-meetings.json`), not reviewed. |
| OP2 | SQDCP boards | B | 2 | production supervisor, operations manager | Build a board of safety, quality, delivery, cost and people | OP1 Tiered daily meetings | Draft module built (`Training/modules/op2-daily-board.json`), not reviewed. |
| OP3 | Shift handover and logbooks | B | 2 | production supervisor | Pass a clear handover | PE23 Communication: shift handover, huddles, tier meetings | handover.gd (see PE23): the player writes a handover on the floor. Draft module built (`Training/modules/op3-shift-handover.json`), not reviewed. |
| OP4 | Escalation and andon response | B | 2 | production supervisor | Escalate fast | OP1 Tiered daily meetings | Draft module built (`Training/modules/op4-andon-escalation.json`), not reviewed. |
| OP5 | Visual job and status boards | C | 2 | production supervisor | Show job status | LE18 Visual management | Draft module built (`Training/modules/op5-job-status-boards.json`), not reviewed. |
| OP6 | Standard meeting agendas and action tracking | C | 2 | production supervisor | Track actions | PE24 Meeting effectiveness | Draft module built (`Training/modules/op6-agendas-and-actions.json`), not reviewed. |
| OP7 | Problem-solving huddles | B | 2 | production supervisor | Run a quick problem huddle | MA15 Root cause analysis | huddle.gd (see OP1). Draft module built (`Training/modules/op7-problem-huddles.json`), not reviewed. |

## Regional compliance: Australia (11)

**Regional group: Australia (profile in PR 555: New South Wales only).** Every method below belongs to this jurisdiction and needs the regional pack switch (laws, units, currency, spelling) before it can be taught. Unsupported jurisdictions must say so, as issue 439 requires.

| ID | Method | Tier | Wave | Mainly trains | Player decision and result | Needs first | What the repo has, and does it meet the bar |
|---|---|---|---|---|---|---|---|
| AU1 | Officer due diligence under work health and safety law | B | 3 | executive, safety manager | Gather evidence that an officer knew the risks, resourced controls and checked they worked, then face a regulator's questions | SA14 Safety management system, SA10 Incident investigation, RPACK | Nothing built. |
| AU2 | Primary duty of care and reasonably practicable test | B | 3 | safety manager, production supervisor | Judge which controls are reasonably practicable for a hazard given cost, knowledge and severity, and defend the choice | SA1 Hierarchy of controls, SA2 Risk matrix and risk assessment, RPACK | Nothing built. |
| AU3 | Consultation with workers and health and safety representatives | C | 3 | safety manager, HR / team leader | Consult representatives before a change and see what happens when you skip it | SA23 Safety committees and worker representation, PJ17 Management of change, RPACK | Nothing built. |
| AU4 | Notifiable incidents and regulator contact | C | 3 | safety manager, production supervisor | Decide whether an event must be notified, to whom and by when, and see the penalty for a late call | SA10 Incident investigation, RPACK | Nothing built. |
| AU5 | Principal contractor and multi-employer duties | C | 4 | safety manager, project manager | Split duties between a principal and two contractors on a shared site and find the gap | SA20 Contractor and visitor safety, MA27 Contractor management, RPACK | Nothing built. |
| AU6 | Safe work method statements for high-risk work | B | 3 | safety manager, production supervisor | Write and enforce a method statement for a high-risk task and see the near miss when a step is skipped | SA3 Job safety analysis, SA8 Permit to work, RPACK | Nothing built. |
| AU7 | Mine and resources site safety rules | C | 4 | safety manager, environment / compliance manager | Apply the extra rules of a resources site to a plant decision | AU2 Primary duty of care and reasonably practicable test, RPACK | Nothing built. |
| AU8 | Awards, enterprise agreements and fair work rules | C | 4 | HR / team leader, finance manager | Apply award or agreement pay, roster and leave rules to a week's roster and see the underpayment | PE10 Rostering, shift patterns and overtime, PE17 Industrial relations and enterprise agreements, RPACK | Nothing built. |
| AU9 | Modern slavery reporting | C | 4 | buyer, executive | Screen a supplier chain for labour risk and write the statement | SU22 Sustainable and ethical sourcing, RPACK | Nothing built. |
| AU10 | National greenhouse and energy reporting | C | 4 | environment / compliance manager, finance manager | Report energy and emissions against a scheme threshold | EV4 Carbon accounting, RPACK | Nothing built. |
| AU11 | Australian Standards and codes of practice | C | 4 | engineer, safety manager | Find and apply the standard a regulator would cite | EG18 Standards and codes, RPACK | Nothing built. |

## Regional compliance: Canada (10)

**Regional group: Canada (no profile yet; provinces and federal differ).** Every method below belongs to this jurisdiction and needs the regional pack switch (laws, units, currency, spelling) before it can be taught. Unsupported jurisdictions must say so, as issue 439 requires.

| ID | Method | Tier | Wave | Mainly trains | Player decision and result | Needs first | What the repo has, and does it meet the bar |
|---|---|---|---|---|---|---|---|
| CA1 | Joint health and safety committees | C | 4 | safety manager, HR / team leader | Run a joint committee meeting and handle a recommendation | SA23 Safety committees and worker representation, RPACK | Nothing built. |
| CA2 | Right to refuse unsafe work | B | 4 | safety manager, production supervisor | Handle a refusal: investigate, avoid reprisal and keep the work moving safely | SA13 Safety culture and just culture, SA10 Incident investigation, RPACK | Nothing built. |
| CA3 | Due diligence defence and criminal negligence (Westray) | B | 4 | executive, safety manager | Show a due diligence record and see where personal liability lands | SA14 Safety management system, RPACK | Nothing built. |
| CA4 | WHMIS and safety data sheets | C | 4 | safety manager, production supervisor | Label and train for a hazardous product from its data sheet | SA17 Noise, dust and chemical exposure assessment, EV7 Hazardous waste and chemical management, RPACK | Nothing built. |
| CA5 | Provincial and federal rules (Canada Labour Code) | C | 4 | safety manager, HR / team leader | Decide which jurisdiction's rules apply to a site | CP5 Legal register and obligations, RPACK | Nothing built. |
| CA6 | Bilingual and French-language workplace requirements | C | 4 | HR / team leader, production supervisor | Meet language rules in signs, training and documents | PE29 Handling a variety of languages and literacy on the floor, RPACK | Nothing built. |
| CA7 | Indigenous consultation and community agreements | C | 4 | project manager, executive | Plan consultation for a project and see delay from skipping it | PJ7 Stakeholder analysis and RACI, RPACK | Nothing built. |
| CA8 | Canadian standards (CSA) and certification | C | 4 | engineer, quality manager | Use a CSA standard and certification in a purchase decision | EG18 Standards and codes, RPACK | Nothing built. |
| CA9 | Temporary foreign worker and apprenticeship rules | C | 4 | HR / team leader | Staff within immigration and apprenticeship rules | PE12 Recruitment and selection, RPACK | Nothing built. |
| CA10 | Carbon pricing and environmental reporting | C | 4 | environment / compliance manager, finance manager | Cost and report emissions under a carbon price | EV4 Carbon accounting, RPACK | Nothing built. |

## Regional compliance: USA (11)

**Regional group: United States (profile in PR 555: federal OSHA general industry only).** Every method below belongs to this jurisdiction and needs the regional pack switch (laws, units, currency, spelling) before it can be taught. Unsupported jurisdictions must say so, as issue 439 requires.

| ID | Method | Tier | Wave | Mainly trains | Player decision and result | Needs first | What the repo has, and does it meet the bar |
|---|---|---|---|---|---|---|---|
| US1 | OSHA recordkeeping and injury logs | B | 3 | safety manager, HR / team leader | Classify injuries as recordable or not, log them and compute rates | SA15 Lagging and leading safety indicators, SA22 Workers' compensation and return to work, RPACK | Mentioned in docs or tests only; nothing built. |
| US2 | Process safety management (PSM) and risk management plans | B | 4 | safety manager, engineer | Run a PSM element set for a chemical process and find the gap | SA5 HAZOP and what-if studies, SA6 Layers of protection analysis, SA9 Management of change, RPACK | Nothing built. |
| US3 | Lock-out, hazard communication and machine guarding rules | B | 3 | safety manager, production supervisor | Apply the lock-out, hazard communication and guarding rules to a job and find the violation | SA7 Lock-out tag-out and isolation, SA24 Machinery guarding and functional safety, RPACK | Mentioned in docs or tests only; nothing built. |
| US4 | Powered industrial truck (forklift) certification | C | 3 | warehouse manager, trainer | Train, evaluate and certify a forklift operator and see the incident from a lapsed one | WA11 Warehouse safety, TR1 Competency frameworks and sign-off, RPACK | Nothing built. |
| US5 | EPA reporting and spill rules | C | 4 | environment / compliance manager | Decide whether a release must be reported and by when | EV6 Spill response and containment, EV10 Environmental incident reporting, RPACK | Mentioned in docs or tests only; nothing built. |
| US6 | Hours of service and driver rules (FMCSA, DOT) | C | 4 | warehouse manager | Plan a driver's day inside hours limits and see the delay or fine | WA8 Transport management and carrier selection, SA18 Fatigue risk management, RPACK | Name appears in 5 files; I did not open them, so I cannot say it meets the bar. |
| US7 | FDA food safety (FSMA) and device rules (21 CFR) | B | 4 | quality manager | Prove food or device controls with records an inspector would accept | QU23 Food safety, QU24 Medical device and GMP controls, RPACK | Name appears in 1 files; I did not open them, so I cannot say it meets the bar. |
| US8 | Labour law: union organising, bargaining and grievances (NLRA) | B | 4 | HR / team leader, executive | Respond to an organising drive without an unfair practice | PE17 Industrial relations and enterprise agreements, PE18 Discipline, grievance and fair process, RPACK | Draft module built (`Training/modules/lr35-union-organizing-decision.json`), not reviewed. |
| US9 | Wage, overtime and accommodation rules (FLSA, ADA) | C | 4 | HR / team leader, finance manager | Classify workers, pay overtime and handle an accommodation request | PE10 Rostering, shift patterns and overtime, RPACK | Draft module built (`Training/modules/us9-overtime-pay.json`), not reviewed. |
| US10 | Tariffs, trade rules and Buy America | C | 4 | buyer, finance manager | Cost a purchase under tariffs and domestic-content rules | SU9 Total cost of ownership, SU20 Incoterms and customs, RPACK | Draft module built (`Training/modules/us10-tariff-cost.json`), not reviewed. |
| US11 | Workers' compensation by state | C | 4 | HR / team leader, finance manager | Handle one claim under two states' rules and see the cost change | SA22 Workers' compensation and return to work, RPACK | Draft module built (`Training/modules/us11-workers-comp-two-states.json`), not reviewed. |

## Human performance and added methods (12)

| ID | Method | Tier | Wave | Mainly trains | Player decision and result | Needs first | What the repo has, and does it meet the bar |
|---|---|---|---|---|---|---|---|
| HP1 | Human and organisational performance (HOP) | B | 3 | safety manager, production supervisor | Investigate an error as a system failure and choose fixes that change conditions, not the person | SA10 Incident investigation, SA13 Safety culture and just culture | Draft module built (`Training/modules/hop27-human-performance.json`), not reviewed. |
| HP2 | Safety-II and resilience engineering | C | 4 | safety manager, operations manager | Study why a task usually succeeds and see what adaptations keep it safe | HP1 Human and organisational performance | Draft module built (`Training/modules/hp27-safety-ii-resilience.json`), not reviewed. |
| HP3 | Serious injury and fatality precursors | B | 3 | safety manager, operations manager | Classify events by potential severity and find the precursor pattern before a serious injury | SA2 Risk matrix and risk assessment, SA15 Lagging and leading safety indicators | Draft module built (`Training/modules/hp3-precursor-severity.json`), not reviewed. |
| HP4 | Critical control verification | B | 3 | safety manager, production supervisor | Pick the few controls that prevent a fatality, verify them in the field and see one failed | SA1 Hierarchy of controls, SA2 Risk matrix and risk assessment | Draft module built (`Training/modules/hp4-critical-control-verification.json`), not reviewed. |
| HP5 | Demand-driven MRP (DDMRP) | B | 4 | buyer, operations manager | Place buffers by position and variability and compare with MRP under a demand swing | SU1 Reorder point, safety stock and EOQ, PR3 Material requirements planning, SU3 Demand forecasting | Draft module built (`Training/modules/hp5-demand-driven-buffers.json`), not reviewed. |
| HP6 | Kepner-Tregoe problem analysis | B | 3 | quality manager, production supervisor | Specify is and is-not facts to locate a cause and test each candidate against them | DA16 Root cause with data, MA15 Root cause analysis | Draft module built (`Training/modules/hp27-problem-analysis.json`), not reviewed. |
| HP7 | Crew resource management and team communication under pressure | C | 4 | production supervisor, safety manager | Speak up and decide as a team in a fast event and see the cost of staying silent | PE15 Conflict resolution and mediation, OP3 Shift handover and logbooks | Draft module built (`Training/modules/crm1-crew-resource-management.json`), not reviewed. |
| HP8 | Psychological safety and delivering bad news | C | 4 | HR / team leader, production supervisor | Deliver bad news up and down and see what gets reported next | PE3 Giving feedback and difficult conversations, SA13 Safety culture and just culture | Draft module built (`Training/modules/hp8-bad-news-up.json`), not reviewed. |
| HP9 | Operator-driven reliability | C | 2 | maintenance planner, production supervisor | Give operators a share of the maintenance plan and see early faults found | MA6 Autonomous maintenance, MA5 Total Productive Maintenance | Draft module built (`Training/modules/hp9-operator-early-fault-finding.json`), not reviewed. |
| HP10 | Process safety culture case studies (Texas City, Longford, Bhopal) | C | 4 | safety manager, executive | Read a public investigation report and find the management failures behind it | SA10 Incident investigation, SA13 Safety culture and just culture | Draft module built (`Training/modules/sa4-human-performance-learning.json`), not reviewed. |
| HP11 | Trade-off decisions across safety, quality, cost and delivery | B | 2 | operations manager, production supervisor | Decide when safety, quality, cost and delivery collide and defend the choice with evidence | DA10 Multi-criteria decision analysis, PE26 Decision making under pressure | Draft module built (`Training/modules/hp11-safety-quality-cost-tradeoff.json`), not reviewed. |
| HP12 | Measure gaming and Goodhart effects | B | 2 | operations manager, HR / team leader | Set a target, watch it get gamed and redesign the measure | DA14 Data quality and KPI design, PE22 Pay, bonus and incentive design | Draft module built (`Training/modules/hp12-target-gaming.json`), not reviewed. |

## Biggest build risks

1. **Case builder and rubric engine.** The standard asks for three scenarios, imperfect data, misconceptions, a rubric with levels, an unfamiliar follow-up and an instructor pack for every method. The repo's cases today are one-off JSON files with four graded questions. Without a shared case builder (scenario data, answer checking, rubric, evidence record, instructor export) each module repeats that work 391 times. This is the first thing to build and every wave depends on it.
2. **"The player does the method" needs a register/table builder (REG).** FMECA, criticality, risk matrix, JSA, control plan, skills matrix and about 40 more have the player build and rank rows. A checked, editable table UI with accepted alternative answers is one shared piece; get it wrong and every Wave 1 maintenance method suffers.
3. **Statistics engine with worked-example tests (STAT).** MTBF, Weibull, SPC, Cpk, EOQ, forecasting error, sampling, DOE and regression all need correct, tested calculations matching published worked examples. Today the repo has hand-checkable formulas but no shared library or worked-example tests. About 60 methods need it.
4. **Scheduling and roster (SCHED).** Work planning, backlog, rostering, dispatching, dock slots, shutdowns and S&OP all sit on scheduling.gd, which is "model and schema". Changes there touch many saves and replays.
5. **Finance model (FIN).** Payback, NPV, life-cycle cost, repair-or-replace, make-or-buy, cost of poor quality and the capital cases need one finance model. investment_appraisal.gd has no tax or salvage and capital_plan.gd has its own option list; two models would conflict. The owner's depreciation choice (straight-line) is not yet posted to GitHub.
6. **Expert review cannot come from us.** Tier 2 modules ship before review, labelled "research-based, not reviewed by a qualified person"; tier 1 and 3 follow docs/REVIEW_POLICY.md. The word "reviewed" needs a named reviewer from outside the project; reviewers are not yet named, so this may be the real limit on the schedule.
7. **Volume.** 395 methods, even with 162 short lessons, is a multi-year content effort. Wave 1 is 23 methods; I would not plan beyond wave 2 until wave 1 has been played and marked.
8. **Regional packs.** The regional methods need a pack switch that changes laws, units, currency and spelling together, plus qualified legal review per jurisdiction. Without it they cannot be taught honestly. Wrong or stale law is worse than none, so they come last.
9. **Soft-skill methods** (negotiation, conflict, coaching, ethics) are hard to mark without luck or opinion affecting the score, which the standard forbids. They are placed late for that reason.

## Dependencies worth noting

Criticality (MA1) before FMECA (MA3), RCM (MA2), risk-based maintenance (MA4) and spares (MA16). MTBF (MA12) before condition monitoring, Weibull and RCM. Hierarchy of controls (SA1) and risk matrix (SA2) before JSA, bow-tie, HAZOP, LOPA, permit to work and almost every safety method. Takt (LE13) before standard work, SMED, heijunka, kanban and cells. Payback and break-even (FI4, FI5) before life-cycle cost, lease, make-or-buy and automation cases. Forecasting (SU3) before reorder rules, S&OP and bullwhip.

## Decisions the owner must make

1. Approve the tier sizes, or move particular methods up or down.
2. Approve Wave 1 as the first build, and decide whether to pause after it for play and marking.
3. Approve building the case builder, rubric engine, register builder and statistics engine before any Wave 1 module.
4. Decide how to find outside subject experts for post-release review (open in docs/REVIEW_POLICY.md).
5. Decided on 17 December 2026 (#990): see the approved sources in [METHOD_MODULES.md](../METHOD_MODULES.md#approved-sources).
6. Confirm the finance model: one model for payback, NPV and life-cycle cost, with the straight-line depreciation decision posted.
7. Decide whether the 162 tier C lessons wait until all A and B methods of a role are done, or ship alongside.
8. Decide the rule for soft-skill methods: scored by rubric on evidence only, or marked as unscored practice.
9. Decide whether existing floors (PDCA, A3, 8D, TOC, standard work and others) are upgraded in place or rebuilt on the new case builder.
10. Decide the first regional packs (PR 555 has New South Wales and federal OSHA) and whether Canada waits for a profile.
