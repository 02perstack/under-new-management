# Method floors, cases and role days graded against the college-level standard

Issue [#991](https://github.com/02perstack/under-new-management/issues/991). Graded on 21 December 2026 from the files named below against the ten points of the [college-level standard](college-level-standard.md) (draft). This is a reading of the code and data by a coding agent, not a subject-expert review, and nothing was played for it. **Nothing here is college level**, and no grade says so.

Grades: **met** (the point is shown in the files), **partial** (some of it is), **gap** (it is missing), **not established** (the files do not settle it).

Points: 1 outcomes, 2 named sources, 3 correct models, 4 decision depth, 5 the player does the method, 6 misconceptions, 7 assessment and follow-up, 8 instructor material, 9 review, 10 honest scope.

**Owner decision B, 17 December 2026:** keep the interactive method floors and rebuild only the fixed-choice cases as modules. A module that already covers a method is not itself reviewed or graded here.

Point 9 is a gap everywhere: no named reviewer has signed any item. Point 8 is at most partial for a floor or case: the facilitator notes in `Training/cases/notes/` give objectives and debrief questions, not a timed session plan.

## Method floors

| Item | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | Owner choice | Evidence | Biggest gap |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| PDCA (#32) | partial | gap | partial | partial | partial | partial | partial | gap | gap | partial | Keep (interactive floor) | `game/sim/pdca_method.gd`, `game/ui/project_panel.gd`, `tests/project_panel_tests.gd` | No named source, and no unfamiliar follow-up case. |
| DMAIC (#232) | partial | gap | partial | partial | partial | partial | partial | gap | gap | partial | Keep (interactive floor) | `game/sim/dmaic_method.gd`, `tests/dmaic_method_tests.gd` | No named source for the gauge and equal-mix rules. |
| A3 (#233) | partial | gap | partial | partial | partial | partial | partial | gap | gap | partial | Keep (interactive floor) | `game/sim/a3_method.gd`, `tests/a3_method_tests.gd` | A typed follow-up value is accepted as measured evidence. |
| 8D (#234) | partial | gap | partial | partial | partial | partial | partial | gap | gap | partial | Keep (interactive floor) | `game/sim/eightd_method.gd`, `tests/eightd_method_tests.gd` | No named source; the verification window is a fixed game rule. |
| Theory of constraints (#236) | partial | gap | partial | gap | partial | partial | gap | gap | gap | partial | Keep (interactive floor) | `game/sim/constraint_analysis.gd`, `tests/constraint_tests.gd` | The floor reports the constraint; the player builds no analysis of their own. |
| Value stream map (#237) | partial | gap | partial | gap | gap | gap | gap | gap | gap | partial | Keep (interactive floor) | `game/sim/value_stream.gd`, `tests/value_stream_tests.gd` | The game draws the map; the player does not. |
| TPM (#239) | partial | partial | partial | gap | partial | partial | gap | gap | gap | partial | Keep (interactive floor) | `game/sim/maintenance.gd` (failure hazard, cites the NIST/SEMATECH handbook without an edition) | No assessment of a TPM decision on the floor. |
| Hoshin Kanri (#245) | partial | gap | partial | gap | partial | partial | partial | gap | gap | partial | Keep (interactive floor) | `game/sim/hoshin.gd`, `game/ui/finance_surface.gd`, `tests/hoshin_tests.gd` | The file says its description of the method is unverified. |
| SPC (#244) | partial | partial | partial | partial | partial | partial | partial | partial | gap | partial | Keep (interactive floor) | `tests/spc_practice_tests.gd`, `game/ui/operations_desk.gd`, `Training/cases/notes/name-after-cases.json` | Reference limits are computed independently, not taken from a published worked example. |
| Kanban (#246) | partial | partial | partial | gap | partial | partial | partial | partial | gap | partial | Keep (interactive floor) | `game/sim/release_policy.gd`, `tests/kanban_tests.gd` | Source is named but not recorded as read; one authored scenario. |
| Heijunka (#242) | partial | partial | partial | gap | partial | partial | partial | partial | gap | partial | Keep (interactive floor) | `game/sim/release_policy.gd`, `tests/heijunka_tests.gd` | One authored scenario on an idealised one-machine line. |
| Standard work (#247) | partial | partial | partial | gap | gap | partial | partial | partial | gap | partial | Keep (interactive floor) | `game/sim/standard_work.gd`, `tests/standard_work_tests.gd` | On the floor the sequence is a fixed reference; the player does not build it. |
| 5S (#240) | partial | partial | partial | gap | partial | partial | partial | partial | gap | partial | Keep (interactive floor) | `game/sim/five_s.gd`, `tests/five_s_tests.gd` | One bench; the floor-library walk skips this page. |
| Poka-yoke (#241) | partial | partial | partial | gap | partial | partial | partial | partial | gap | partial | Keep (interactive floor) | `game/sim/poka_yoke.gd`, `tests/poka_yoke_tests.gd` | The file says its definition is unverified against its source. |
| Kaizen (#235) | partial | partial | partial | gap | partial | partial | partial | partial | gap | partial | Keep (interactive floor) | `game/sim/kaizen_event.gd`, `tests/kaizen_gemba_tests.gd` | One bench and one event; no rising difficulty. |
| Gemba walk (#243) | partial | partial | not established | gap | partial | partial | partial | partial | gap | partial | Keep (interactive floor) | `game/sim/gemba_walk.gd`, `tests/kaizen_gemba_tests.gd` | Operator answers are authored, and no published worked case is used. |
| SMED (#238) | partial | gap | partial | gap | partial | partial | gap | gap | gap | partial | Keep (interactive floor) | `game/sim/route_model.gd` (external setup), `tests/changeover_live_tests.gd` | No rising scenarios and no independent transfer case. |
| Standard change (HF-30) | partial | gap | partial | partial | partial | partial | partial | gap | gap | partial | Keep (interactive floor) | `game/sim/standard_change.gd`, `game/sim/project_record.gd` | No named source; a review can read no due orders as no deterioration. |
| Investment appraisal (#122) | partial | partial | partial | gap | gap | gap | gap | gap | gap | partial | Keep (interactive floor) | `game/sim/investment_appraisal.gd`, `game/ui/finance_surface.gd`, `tests/investment_appraisal_tests.gd` | The screen fixes the rate and receipts; the player only approves. |

## Fixed-choice cases

Each asks the player to pick from written options (`Training/cases/method-cases.json`, four questions; `Training/cases/name-after-cases.json`, one choice), so point 5 is a gap. Tests: `tests/method_cases_tests.gd`, `tests/name_after_cases_tests.gd`. The 5S, poka-yoke, kaizen and gemba name-after cases are judged from what the player did on the floor, so they are graded with their floors above.

| Item | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | Owner choice | Evidence | Module that covers it | Biggest gap |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| PDCA (#32): the_trial_that_proved_nothing | partial | gap | partial | gap | gap | partial | partial | partial | gap | partial | Rebuild as a module | `Training/cases/method-cases.json` | no module yet | The player picks an answer and builds nothing. |
| DMAIC (#232): the_gain_that_vanished | partial | gap | partial | gap | gap | partial | partial | partial | gap | partial | Rebuild as a module | `Training/cases/method-cases.json` | no module yet (`qu3-gauge-study` covers the gauge check only) | The player picks an answer and builds nothing. |
| A3 (#233): the_late_kit_meeting | partial | gap | partial | gap | gap | partial | partial | partial | gap | partial | Rebuild as a module | `Training/cases/method-cases.json` | no module yet | The player picks an answer and builds nothing. |
| 8D (#234): the_customer_return | partial | gap | partial | gap | gap | partial | partial | partial | gap | partial | Rebuild as a module | `Training/cases/method-cases.json` | no module yet (`hp27-problem-analysis` covers cause analysis only) | The player picks an answer and builds nothing. |
| Theory of constraints (#236): the_faster_machine | partial | gap | partial | gap | gap | partial | partial | partial | gap | partial | Rebuild as a module | `Training/cases/method-cases.json` | no module yet | The player picks an answer and builds nothing. |
| Value stream map (#237): where_the_week_goes | partial | gap | partial | gap | gap | partial | partial | partial | gap | partial | Rebuild as a module | `Training/cases/method-cases.json` | no module yet (`le2-eight-wastes` covers waste only) | The player picks an answer and builds nothing. |
| TPM (#239): the_machine_that_keeps_stopping | partial | gap | partial | gap | gap | partial | partial | partial | gap | partial | Rebuild as a module | `Training/cases/method-cases.json` | `ma5-tpm-six-losses` | The player picks an answer and builds nothing. |
| Hoshin Kanri (#245): seventy_to_ninety | partial | gap | not established | gap | gap | partial | partial | partial | gap | partial | Rebuild as a module | `Training/cases/method-cases.json` | no module yet | The player picks an answer and builds nothing. |
| SPC (#244): name-after `spc` | partial | partial | partial | gap | gap | partial | partial | partial | gap | partial | Rebuild as a module | `Training/cases/name-after-cases.json` | `qu1-control-charts` | The player picks an answer and builds nothing. |
| Kanban (#246): name-after `kanban` | partial | partial | partial | gap | gap | partial | partial | partial | gap | partial | Rebuild as a module | `Training/cases/name-after-cases.json` | no module yet | The player picks an answer and builds nothing. |
| Heijunka (#242): name-after `heijunka` | partial | partial | partial | gap | gap | partial | partial | partial | gap | partial | Rebuild as a module | `Training/cases/name-after-cases.json` | no module yet | The player picks an answer and builds nothing. |
| Standard work (#247): name-after `standard_work` | partial | partial | partial | gap | gap | partial | partial | partial | gap | partial | Rebuild as a module | `Training/cases/name-after-cases.json` | `le4-standard-work` | The player picks an answer and builds nothing. |

## Plant hazard cases

**Owner decision, 21 December 2026:** the rebuild in decision B includes these eight cases. Each becomes a method module; none has been rebuilt yet.

Fixed responses to one authored situation each (`Training/plant-hazards/plant-hazard-cases.json`, `tests/plant_hazard_cases_tests.gd`). Their sources are law, regulator and code documents, none from a university or professional institute, so point 2 is partial. The screen labels them draft, not reviewed. `sa1-hierarchy-of-controls`, `sa2-risk-matrix` and `sa3-job-safety-analysis` teach general methods; none is a module for one of these hazards. The draft files beside this one hold cases outside this grading.

| Item | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | Owner choice | Evidence | Module that covers it | Biggest gap |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| machine-guarding (#497) | partial | partial | not established | gap | gap | partial | partial | gap | gap | partial | Rebuild as a module | `plant-hazard-cases.json` | no module yet | One case with three fixed responses; the player writes no risk assessment. |
| stored-energy (#498) | partial | partial | not established | gap | gap | partial | partial | gap | gap | partial | Rebuild as a module | `plant-hazard-cases.json` | no module yet | The player chooses a response but never plans the isolation decision. |
| electrical-hazard (#499) | partial | partial | not established | gap | gap | partial | partial | gap | gap | partial | Rebuild as a module | `plant-hazard-cases.json` | no module yet | The floor models the hazard only in part (`sim_gap` in the file). |
| mobile-plant-and-people (#500) | partial | partial | not established | gap | gap | partial | partial | gap | gap | partial | Rebuild as a module | `plant-hazard-cases.json` | no module yet | The player draws no traffic plan. |
| work-at-height (#501) | partial | partial | not established | gap | gap | partial | partial | gap | gap | partial | Rebuild as a module | `plant-hazard-cases.json` | no module yet | Not simulated on the floor (`sim_gap`); two sources. |
| confined-space (#502) | partial | partial | not established | gap | gap | partial | partial | gap | gap | partial | Rebuild as a module | `plant-hazard-cases.json` | no module yet | Not simulated on the floor (`sim_gap`); two sources. |
| hot-work (#503) | partial | partial | not established | gap | gap | partial | partial | gap | gap | partial | Rebuild as a module | `plant-hazard-cases.json` | no module yet | Two sources, neither from a university or professional institute. |
| heavy-lift (#504) | partial | partial | not established | gap | gap | partial | partial | gap | gap | partial | Rebuild as a module | `plant-hazard-cases.json` | no module yet | The player makes no lift plan. |

## Role days

`Training/roles/role-days.json`, run by `game/sim/role_day.gd` and checked by `tests/role_day_tests.gd` and `tests/role_cases_tests.gd`. Decision B names floors and fixed-choice cases, not role days. They act on the simulation instead of answering a question, so they are recorded here as kept; **the owner should confirm that**.

| Item | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | Owner choice | Evidence | Biggest gap |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Production operator (#452) | gap | partial | not established | gap | partial | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | One played day with fixed choices; no rubric, follow-up case or instructor guide. |
| Team leader (#461) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | None of its 4 listed sources is recorded as read; the day is scripted. |
| Plant manager (#488) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | None of its 3 listed sources is recorded as read; the day is scripted. |
| Warehouse manager (#466) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | None of its 3 listed sources is recorded as read; the day is scripted. |
| Maintenance manager (#467) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | None of its 3 listed sources is recorded as read; the day is scripted. |
| Quality manager (#468) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | None of its 3 listed sources is recorded as read; the day is scripted. |
| Finance controller (#483) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | None of its 4 listed sources is recorded as read; the day is scripted. |
| Operations director (#489) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | None of its 3 listed sources is recorded as read; the day is scripted. |
| Chief financial officer (#490) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | None of its 5 listed sources is recorded as read; the day is scripted. |
| Board director (#495) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | None of its 3 listed sources is recorded as read; the day is scripted. |
| New starter (#453) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 1 source(s) recorded as read; the player builds nothing. |
| Worker safety representative (#459) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 1 source(s) recorded as read; the player builds nothing. |
| Shift supervisor (#462) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 1 source(s) recorded as read; the player builds nothing. |
| Internal auditor (#485) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 1 source(s) recorded as read; the player builds nothing. |
| Apprentice tradesperson (#454) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 2 source(s) recorded as read; the player builds nothing. |
| Maintenance technician (#455) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 2 source(s) recorded as read; the player builds nothing. |
| Quality inspector (#456) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 2 source(s) recorded as read; the player builds nothing. |
| Procurement officer (#473) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 2 source(s) recorded as read; the player builds nothing. |
| Supply chain manager (#474) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 2 source(s) recorded as read; the player builds nothing. |
| Storeperson (#457) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 3 source(s) recorded as read; the player builds nothing. |
| Dispatch coordinator (#458) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 2 source(s) recorded as read; the player builds nothing. |
| Department manager (#463) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 2 source(s) recorded as read; the player builds nothing. |
| Production planner (#464) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 2 source(s) recorded as read; the player builds nothing. |
| Continuous improvement lead (#465) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 2 source(s) recorded as read; the player builds nothing. |
| Process engineer (#470) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 2 source(s) recorded as read; the player builds nothing. |
| Project manager (#472) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 2 source(s) recorded as read; the player builds nothing. |
| Estimator (#477) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 2 source(s) recorded as read; the player builds nothing. |
| Sales representative (#479) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 2 source(s) recorded as read; the player builds nothing. |
| Customer service officer (#480) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 2 source(s) recorded as read; the player builds nothing. |
| Commercial manager (#481) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 2 source(s) recorded as read; the player builds nothing. |
| Accounts officer (#482) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 2 source(s) recorded as read; the player builds nothing. |
| Environmental officer (#476) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 2 source(s) recorded as read; the player builds nothing. |
| People adviser (#484) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 2 source(s) recorded as read; the player builds nothing. |
| Chief people officer (#491) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 2 source(s) recorded as read; the player builds nothing. |
| Small business owner (#486) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 1 source(s) recorded as read; the player builds nothing. |
| Chief commercial officer (#492) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 1 source(s) recorded as read; the player builds nothing. |
| Chief technology officer (#493) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 1 source(s) recorded as read; the player builds nothing. |
| Chief executive officer (#494) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 1 source(s) recorded as read; the player builds nothing. |
| Product design engineer (#471) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 1 source(s) recorded as read; the player builds nothing. |
| Systems manager (#475) | gap | partial | not established | gap | gap | gap | gap | gap | gap | partial | Keep (to be confirmed) | `role-days.json` | Scripted day with 1 source(s) recorded as read; the player builds nothing. |
