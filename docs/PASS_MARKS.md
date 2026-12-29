# Pass marks

**For instructors and assessment specialists.** This page lists the pass mark for each assessment in the game, the reason for it and the source.

**Draft, not reviewed by an assessment specialist.** These are recommendations, first written on 15 December 2026. They are not an approved assessment policy, an accreditation or proof of competence.

**In short**

- A case in a learning platform is **practice**: the package sends completion and score, not pass or fail, because a learner can change what a browser sends. Whoever builds the package can ask for the mark, 80% or more of the orders on time and better than doing nothing, and must accept that risk.
- For a result that counts, use the [supervised route](CLASSROOM.md#record-an-assessed-result-in-a-supervised-room).
- A course level passes on how the learner reasoned, not on the game result: a mean of 75 out of 100 (80 for the MBA level), with no case below 50.
- Lessons with eight points pass at 6, with no question at zero.
- Method modules pass at 60% today. This page recommends 70%, and 80% for safety.

Each assessment has its own mark, set from research (owner decision, [#1016](https://github.com/02perstack/under-new-management/issues/1016)). Whether instructors may override a mark is **not decided**, so the game has no screen for it. A package sends a mark only with `--pass-mark case` (the mark below) or `--pass-mark` and a number, together with `--i-accept-that-learners-can-change-it`. A learning platform can also apply its own mastery score to the score it receives.

The values in use are in [`game/data/pass_marks.json`](../game/data/pass_marks.json).

## Rules that hold everywhere

- **Not assessed is never zero.** A missing or unassessed result never counts towards or against a pass (#102, #142, #143).
- **A display never decides.** Scores are compared unrounded; the SCORM bridge cuts to two decimals and never rounds up (#1016).
- **First, latest and best are always shown; the best assessed attempt decides a pass** (#102 decision). The instructor's cohort view can still count first, latest or best for its means.
- **Safety-critical items are not compensated.** A strong total must not hide a failed critical step (see conjunctive standards below).
- **Outcome is not process.** A simulation result can be lucky; the course levels pass on the assessed reasoning score, not on the game result (#142).

## How pass marks are normally set

Formal standard setting uses one of two families ([AoMRC guidance](https://aomrc.org.uk/publication/guidance-for-standard-setting); [NUS TAPS guide](https://medicine.nus.edu.sg/taps/?p=72909); [ETS cut scores primer](https://www.ets.org/Media/Research/pdf/Cut_Scores_Primer.pdf)):

- **Test-centred:** Angoff and Ebel. Trained judges estimate, item by item, how a just-competent ("borderline") candidate would do. They need several trained judges and time.
- **Examinee-centred:** borderline group (the median score of candidates judged borderline) and contrasting groups (the score where the competent and not-competent groups' distributions cross). They need real candidates; the result depends on the cohort.
- **Compromise:** Hofstee combines judges' views with the actual fail rate.

None of these can be run honestly yet: there are no trained judges and no pilot learners. So this draft uses:

1. **A measured "not competent" reference for every case.** The repository's passive policy (`economy_balance.gd:run_scenario`: no decisions, machines serviced) is run on every case; a pass must need at least one more on-time order than that. This is the lower half of a contrasting-groups study. The upper half (a group judged competent) does not exist: the scripted "attentive manager" policy often does no better than the passive one, so it is not a competent reference.
2. **Published conventions** for the size of the bar: mastery learning commonly uses 80–90% (Bloom, B. S. (1968), "Learning for Mastery", *Evaluation Comment* 1(2); Slavin, R. E. (1987), "Mastery Learning Reconsidered", *Review of Educational Research* 57(2), 175-213), and guidance on competency-based standards recommends no lower than 80% and no higher than 90% unless the task is critical ([Winget and Persky, via PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC10159400/)). Undergraduate courses usually pass at a D (60–65%) but major and prerequisite courses often need a C- or C, about 70% ([Northwestern Weinberg](https://weinberg.northwestern.edu/undergraduate/courses-registration-grades/c--and-d-grades.html); [CU Boulder Aerospace](https://www.colorado.edu/aerospace/current-students/academic-standards)). Graduate programmes usually require a B (3.0) average to stay in good standing ([Florida Atlantic](https://www.fau.edu/graduate/current-students/academic-policies.php); [CUNY Lehman](https://lehman-graduate.catalog.cuny.edu/graduate-programs-and-policies/academic-probation/good-academic-standing)).
3. **Compensatory versus conjunctive.** A compensatory total is more reliable than its parts, but a conjunctive rule (a minimum on each part) stops a strength hiding a failed essential; examiners often prefer a partly compensatory rule ([Möltner et al., reliability of multi-component pass/fail](https://pmc.ncbi.nlm.nih.gov/articles/PMC4606479/); [AoMRC](https://aomrc.org.uk/publication/guidance-for-standard-setting)). In conjunctive scoring the least reliable part decides, so floors are set lower than the overall mark.
4. **Short tests misclassify near the line.** With few items, error around the cut score is large ([Schauber and Homer, Challenging the norm](https://eprints.whiterose.ac.uk/id/eprint/226675)). Eight-point tests therefore keep retries and a moderate bar, and are not used for high-stakes decisions.
5. **Safety.** OSHA requires workplace evaluation of knowledge and skill (for example forklift operators, 29 CFR 1910.178(l)) but sets no numeric pass mark ([OSHA powered industrial trucks training](https://www.osha.gov/etools/powered-industrial-trucks/training)). Industry practice often requires every critical item; a validated young-worker safety test used a cut score of 74% ([CDC young worker assessment](https://stacks.cdc.gov/view/cdc/43323)).
6. **Learning platform.** In SCORM 1.2 the platform reads a mastery score from the manifest or `cmi.student_data.mastery_score` and may override the status the content sends ([SCORM run-time reference](https://scorm.com/scorm-explained/technical-scorm/run-time/run-time-reference/); [SCORM.com on mastery score ambiguity](https://scorm.com/blog/anatomy-of-scorm-minutiae-mistake/)). So the package leaves out the mastery score for a case with no mark.

## Every assessed thing, and its recommended mark

| Assessment | Where | Recommended rule | Applied here? |
|---|---|---|---|
| Case result sent to a learning platform (SCORM) | `harness/scorm.py`, `harness/scorm_bridge.js` | Practice by default: completion and score only. If a mark is asked for: at least 80% of orders on time **and** at least one more order than a passive run. Case with nothing to beat: completed, no pass or fail. Table below. | Yes |
| Course levels (practice record, not a certificate) | `game/sim/cohort_view.gd`, `Training/course-rule.json` | Mean assessed process score of the level's cases, best attempt each: frontline 75, manager 75, executive 75, MBA 80; no mandatory case below 50. | Yes |
| Run rubric, nine criteria 0–2 (#142) | `game/sim/run_rubric.gd` | No pass mark of its own; it feeds the course levels. Partly assessed stays pending. | No change |
| Method learner cases, 4 questions 0–2 (8) | `game/sim/method_cases.gd` | Keep: no question at 0 and at least 6 of 8 (75%); retries allowed. | No change needed |
| Improvement projects (8) | `game/sim/project_record.gd` | Keep: closed, no criterion at 0, at least 6 of 8. | No change needed |
| Name-after cases: Gemba walk, Kaizen event (8) | `game/sim/gemba_walk.gd`, `kaizen_event.gd` | Keep: no zero, at least 6 of 8; Kaizen also needs its follow-up. | No change needed |
| Name-after cases: 5S, poka-yoke, Hoshin checklists | `five_s.gd`, `poka_yoke.gd`, `hoshin.gd` | Keep: every required step shown (100%, conjunctive). | No change needed |
| Name-after cases with one computed answer (p-chart, kanban cards, heijunka, takt) | `name_after_cases.gd` | Keep: the exact computed answer. | No change needed |
| Method modules, weighted rubric | `Training/modules/*.json` `rubric.pass`, `game/sim/rubric_engine.gd` | Raise `min_pct` from 60 to 70 for college-level modules and to 80 for safety modules. Keep `min_each_level` 1, the unfamiliar (transfer) case and the rule that every case is done (docs/METHOD_MODULES.md, Rubric). | **Not yet.** Every module still uses 60. |
| Plant hazard lessons | `game/ui/plant_hazard_ui.gd`: a lesson screen with no scored check yet | When a check is added: every safety-critical item right (non-compensatory), at least 80% overall, retries allowed. | **Not yet.** Nothing is scored. |
| Scenario stars, campaign chapter mastery, industry campaign stages | `scenario_stars.gd`, `campaign_chapters.gd`, `industry_campaign.gd` | Game ratings and goals shown to the player, not assessments. No pass mark. | Out of scope |

### Why these values

- **Case result, 80% and beat the passive run.** 80% is the lower end of the mastery range, the right end for a result that includes chance. "Beat the passive run" stops a learner passing by doing nothing, which a flat 75% would allow on 15 cases (for example the passive run already ships 5 of 6 on time in showcase-food-packaging). Marks are whole numbers, `floor(100 × orders needed ÷ orders)`, so they sit exactly between one order too few and enough. Fourteen cases (seven of the eight method cases among them) already ship everything on time when left alone; their result cannot show a pass, so they report "completed" with the score. Their assessment is the method case questions, not the outcome.
- **Course levels 75 and MBA 80.** A run rubric criterion at level 1 is "partly", 2 is "shown". A 75 mean means most criteria shown, between the college C (70) and the mastery bar (80); it was also the existing provisional mark. MBA is graduate level, where a B (80) average is the usual standard. The floor of 50 (every criterion at least "partly" on average) makes the rule partly compensatory: one strong case cannot hide a case with no reasoning shown.
- **Eight-point tests at 6 of 8, no zero.** On eight points the only choices near the conventions are 5 (62.5%), 6 (75%) and 7 (87.5%). 6 plus "no zero" is a partly compensatory rule; 7 of 8 on four questions would make one misread question a fail, and short tests misclassify most near the line. Retries remain.
- **Method modules 70, safety 80.** The modules are intended to reach the college-level bar (a draft standard no module meets yet), so a C-level 70% replaces the D-level 60%. Safety modules use the 80% competency bar; each keeps its per-outcome floor.

### Case result marks (game/data/pass_marks.json)

Orders: the case's orders. Passive: orders on time when the case is left alone. Mark: the percentage the bridge compares with. Needs: orders on time to pass.

| Case | Orders | Passive | Mark | Needs |
|---|---|---|---|---|
| assurance-release | 2 | 2 | — | no mark (completed only) |
| belt-clearance | 8 | 2 | 87 | 7 of 8 |
| cash-commitment | 5 | 2 | 80 | 4 of 5 |
| control-panel-build | 5 | 0 | 80 | 4 of 5 |
| electrical-reference | 3 | 0 | 100 | 3 of 3 |
| fabrication-shop | 3 | 3 | — | no mark (completed only) |
| first-shift-away | 6 | 1 | 83 | 5 of 6 |
| fit-check | 6 | 1 | 83 | 5 of 6 |
| heavy-equipment-reference | 3 | 1 | 100 | 3 of 3 |
| held-shipment | 3 | 3 | — | no mark (completed only) |
| inherited-opening | 2 | 2 | — | no mark (completed only) |
| late-kit | 6 | 3 | 83 | 5 of 6 |
| live-regional-network | 3 | 1 | 100 | 3 of 3 |
| machined-pump-parts | 4 | 0 | 100 | 4 of 4 |
| mature-workshop | 17 | 17 | — | no mark (completed only) |
| method-drifting-gate | 3 | 3 | — | no mark (completed only) |
| method-go-and-see | 3 | 0 | 100 | 3 of 3 |
| method-mix-and-the-clock | 3 | 3 | — | no mark (completed only) |
| method-six-minutes-a-unit | 3 | 3 | — | no mark (completed only) |
| method-the-bench-that-eats-minutes | 3 | 3 | — | no mark (completed only) |
| method-the-kaizen-event | 3 | 3 | — | no mark (completed only) |
| method-two-cards-short | 3 | 3 | — | no mark (completed only) |
| method-wrong-part | 3 | 3 | — | no mark (completed only) |
| night-shift-fabrication | 2 | 0 | 100 | 2 of 2 |
| packaging-changeover | 3 | 1 | 100 | 3 of 3 |
| parts-at-the-bench | 2 | 2 | — | no mark (completed only) |
| picking-shift | 6 | 1 | 83 | 5 of 6 |
| plastics-tooling | 3 | 3 | — | no mark (completed only) |
| regional-supply-relay | 3 | 1 | 100 | 3 of 3 |
| revised-eta | 4 | 2 | 100 | 4 of 4 |
| revisioned-parts | 2 | 1 | 100 | 2 of 2 |
| rush-order | 6 | 3 | 83 | 5 of 6 |
| sector-cleanroom | 3 | 0 | 100 | 3 of 3 |
| sector-electronics | 5 | 0 | 80 | 4 of 5 |
| sector-esd-excursion | 3 | 0 | 100 | 3 of 3 |
| sector-fabrication | 5 | 1 | 80 | 4 of 5 |
| sector-food | 4 | 0 | 100 | 4 of 4 |
| sector-moulding | 3 | 0 | 100 | 3 of 3 |
| sector-warehouse | 2 | 0 | 100 | 2 of 2 |
| sheet-metal-enclosures | 3 | 0 | 100 | 3 of 3 |
| short-delivery | 3 | 0 | 100 | 3 of 3 |
| showcase-distribution-centre | 6 | 4 | 83 | 5 of 6 |
| showcase-electronics-assembly | 5 | 1 | 80 | 4 of 5 |
| showcase-food-packaging | 6 | 5 | 100 | 6 of 6 |
| showcase-heavy-fabrication | 5 | 1 | 80 | 4 of 5 |
| showcase-small-fabrication | 4 | 1 | 100 | 4 of 4 |
| two-loads-cart-transfer | 3 | 0 | 100 | 3 of 3 |
| two-loads-forklift-transfer | 3 | 0 | 100 | 3 of 3 |
| two-loads-mixed-fleet | 3 | 0 | 100 | 3 of 3 |
| two-loads-one-dock | 3 | 0 | 100 | 3 of 3 |
| two-loads-routed-receiving | 3 | 0 | 100 | 3 of 3 |
| two-loads-split-shipment | 3 | 0 | 100 | 3 of 3 |
| two-loads-staffed-fleet | 3 | 0 | 100 | 3 of 3 |
| two-loads-staffed-loading | 3 | 0 | 100 | 3 of 3 |
| two-loads-staffed-receiving | 3 | 0 | 100 | 3 of 3 |
| two-loads-timed-loading | 3 | 0 | 100 | 3 of 3 |
| two-loads-yard-approach | 3 | 0 | 100 | 3 of 3 |
| wrong-bottleneck | 8 | 1 | 87 | 7 of 8 |

Any case not listed gets the type default of 80. `tests/pass_marks_tests.gd` re-runs every case passively, so a case edit that changes its passive result fails the suite until the mark is re-derived.

### Method module marks (not yet applied to the module files)

These were set for the modules that existed on 15 December 2026. Modules added since then have no recommendation yet; the same rule (70%, or 80% for safety) is the starting point.

| Module | Now | Recommended |
|---|---|---|
| fi4-break-even, fi5-capital-budgeting, le13-takt-line-balancing, le16-oee, le2-eight-wastes, le4-standard-work, ma1-asset-criticality, ma10-run-to-failure, ma12-mtbf-mttr, ma2-rcm, ma3-fmeca, ma4-risk-based-inspection, ma7-condition-based, su1-reorder-eoq, su2-abc-xyz, su3-demand-forecasting, su4-forecast-accuracy | 60%, each outcome ≥ 1 | 70%, each outcome ≥ 1 |
| sa1-hierarchy-of-controls, sa2-risk-matrix, sa3-job-safety-analysis | 60%, each outcome ≥ 1 | 80%, each outcome ≥ 1 |
| framework-example | 60%, each outcome ≥ 1 | unchanged (an authoring example, not taught) |

## Limits and open questions for the owner

1. Accept, change or reject each value above. Until then every mark is a draft.
2. Whether instructors may override a mark (not decided; nothing built).
3. Real standard setting: run a borderline-group study with pilot learners once there are some, and an Angoff panel for the hazard lessons and safety modules.
4. Fourteen cases have no outcome mark. If the owner wants every packaged case to pass or fail, those cases need a harder setup or a process-score mark sent instead.
5. Whether every per-case mark is reachable by a good player has not been checked; only the passive lower bound is measured.
