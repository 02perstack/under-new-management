# WIM-REG-DELTA-002 — staffing commitment and ordinary Ghost evidence integrity

Pinned main: `da2bf3dc65cb887b5e354fb7f57de18da4d0ba30`. Source inspection only; candidate snippets have not been compiled or executed in Godot. Do not repeat PR #180's atomic overtime-cap refusal, #184's maximum-flow allocation, #181's sweep validation, #183's sweep elapsed-time fields or #187's sweep presentation. Recheck main and active write sets before coding.

## R4 — Replayed, expired or no-longer-feasible labour plans (#119, MF-037)

Source: [people.gd lines 217–251](https://github.com/02perstack/work-in-motion-/blob/da2bf3dc65cb887b5e354fb7f57de18da4d0ba30/game/sim/people.gd#L217-L251), [275–397](https://github.com/02perstack/work-in-motion-/blob/da2bf3dc65cb887b5e354fb7f57de18da4d0ba30/game/sim/people.gd#L275-L397), [449–462](https://github.com/02perstack/work-in-motion-/blob/da2bf3dc65cb887b5e354fb7f57de18da4d0ba30/game/sim/people.gd#L449-L462), [577–591](https://github.com/02perstack/work-in-motion-/blob/da2bf3dc65cb887b5e354fb7f57de18da4d0ba30/game/sim/people.gd#L577-L591). Existing tests: tests/people_tests.gd optimal_labour_allocation(), stale_labour_plan(), labour_plan_across_roles().

**Source-derived finding:** apply_labour_plan() trusts the saved within_coverage flag and overtime map, preflights approve_overtime() on a cloned model, then replays those bookings on the live model. approve_overtime() checks index, departure, current onboarding, positive minutes and per-shift cap (120), but not plan identity, target-shift expiry, qualifications, changed leave/availability or role coverage. An exact retry of a small valid plan therefore can append a second booking while still below cap. Existing stale-plan test exhausts the second worker's cap and cannot expose this case. valid_labour() validates individual entries but does not sum entries by shift to enforce the cap on crafted saves.

### Candidate test (append to existing people_tests.gd; review actual signatures after refresh)
```gdscript
func labour_plan_replay_candidate() -> void:
    var model=Model.new()
    model.start_business(1)
    model.s.release_paused=true
    model.s.workers[3].role="maintenance"
    var window: Array=People.next_shift_window(model)
    var regular: int=People.available_minutes(model,model.s.workers[3],window)
    var plan: Dictionary=People.labour_plan(model,{"maintenance":regular+20})
    check(plan.within_coverage and plan.overtime=={3:20},"Fixture has one 20-minute overtime booking")
    if not plan.within_coverage or plan.overtime!={3:20}: return
    var shift: int=int(plan.shift)
    check(People.apply_labour_plan(model,plan).contains("applied"),"First commitment accepted")
    check(People.overtime_minutes(model.s.workers[3],shift)==20,"First booking is 20 minutes")
    var committed: Dictionary=model.s.duplicate(true)
    People.apply_labour_plan(model,plan)
    check(model.s==committed,"Exact replay has no second mutation")
    check(People.overtime_minutes(model.s.workers[3],shift)==20,"Replay does not book 40 minutes")
```
This deliberately uses the existing test's maintenance-role assignment and derives regular availability from model state. Check the fixture precondition rather than assuming worker index or regular minutes are universally fixed. The expected replay result is no additional effect; an explicit duplicate refusal or idempotent already-committed receipt is acceptable. No claim this candidate currently compiles or has failed in Godot.

### Extend the same fixture in separate clean copies
| Case | Expected outcome |
|---|---|
| Same request, two attempts | 20 booked once; duplicate adds zero minutes/events/cost. Distinct legitimate plan must not be mistaken for a replay merely because its minutes equal 20. |
| Save/reload after first acceptance; retry | Durable committed identity prevents duplicate. JSON key normalization cannot change worker identity. |
| Worker leaves, loses maintenance role or applicable qualification | Refuse stale plan atomically; replan against current crew. |
| Worker unavailable for the planned window, restricted or onboarding at target shift | Recalculate actual next-shift capacity/eligibility; refuse or request a new feasible plan. Do not treat overtime headroom alone as availability. |
| Advance to or past target shift before apply | Reject expired next-shift proposal; no retroactive overtime or fatigue evidence. |
| Two workers, one stale | Both remain unchanged; retain #180's existing test. |
| Crafted overtime_log entries 80 + 80 for same shift | Individually legal, aggregate 160 > 120; refuse malformed save without replacing valid backup. |
| Different shifts 80 each | Valid; per-shift total, not global total. |

### Proposed integration contract
Use the existing authoritative worker identity, shift calendar, commitments and model validation. Store stable proposal/commitment identity with target shift, demand, assignments, and evidence needed to revalidate current feasibility. Preserve exact identity across save/reload and ghost copies; do not make an ephemeral UI button flag authoritative. Recheck all proposed bookings before mutation; deduplication and validation apply to the command boundary, not only UI. Define replan/replacement semantics explicitly (a different plan does not automatically cancel a previous approval). Worker availability and qualifications must be evaluated at the target shift, not current shift. Present stale/refused and already-committed results distinctly. Existing time-off and overtime policy must determine any permitted overtime interval; no invented policy overrides. For legacy saves without plan identities, preserve legitimate historical overtime and document migration; do not synthesize commitments that could cause duplicate cost.

## R5 — Ordinary paired Ghost trials report requested rather than actual advancement (#31, PX-062/PX-068 as applicable)

Source: [experiment.gd 35–101](https://github.com/02perstack/work-in-motion-/blob/da2bf3dc65cb887b5e354fb7f57de18da4d0ba30/game/sim/experiment.gd#L35-L101), [238–249](https://github.com/02perstack/work-in-motion-/blob/da2bf3dc65cb887b5e354fb7f57de18da4d0ba30/game/sim/experiment.gd#L238-L249), [372–393](https://github.com/02perstack/work-in-motion-/blob/da2bf3dc65cb887b5e354fb7f57de18da4d0ba30/game/sim/experiment.gd#L372-L393), [experiment_ui.gd 296–379](https://github.com/02perstack/work-in-motion-/blob/da2bf3dc65cb887b5e354fb7f57de18da4d0ba30/game/ui/experiment_ui.gd#L296-L379), [experiment_report.gd 6–30](https://github.com/02perstack/work-in-motion-/blob/da2bf3dc65cb887b5e354fb7f57de18da4d0ba30/game/sim/experiment_report.gd#L6-L30) and [68–82](https://github.com/02perstack/work-in-motion-/blob/da2bf3dc65cb887b5e354fb7f57de18da4d0ba30/game/sim/experiment_report.gd#L68-L82).

**Source-derived finding:** threshold sweeps now measure elapsed minutes in append_sweep_trial(). Ordinary run_cases()/append_trial() still retain only requested minutes and outcome metrics; summarize() and preference_changes() consume every trial. The asynchronous UI repeats this ordinary runner through begin_run/prepare_pair/append_trial/finish_run; it clamps the requested duration using the plan's remaining time, not both branch horizons, and replay overrides that clamp. HTML explicitly says both timelines ran report.minutes. Thus model-level, UI and exported evidence need a common contract. Existing sweep-only fixes do not prove ordinary trials. Separately, finish_sweep() still derives on_time_range from all trial differences including unmatched ones; any consumer presenting this as comparable evidence must be audited. Do not infer a defect in an unseen consumer.

### Candidate test (reuse tests/ghost_evidence_tests.gd sweep_horizons setup)
```gdscript
func ordinary_horizons_candidate(game) -> void:
    var error: String=game.start_workplace_case(Scenario.template())
    check(error.is_empty(),"Workshop loads")
    if not error.is_empty(): return
    game.fork_baseline()
    game.model.s.minute=game.model.shift_limit()-10
    game.ghost.s.minute=game.ghost.shift_limit()-10
    var before: Dictionary=game.model.s.duplicate(true)
    var ghost_before: Dictionary=game.ghost.s.duplicate(true)
    var trial: Dictionary=Experiment.run_configured(game.model,game.ghost,"Horizon","Control",30,{})
    check(trial.minutes==30,"Requested duration retained")
    check(trial.trials.size()==1,"One control trial")
    if trial.trials.size()==1:
        var row: Dictionary=trial.trials[0]
        check(row.get("plan_minutes",-1)==10 and row.get("baseline_minutes",-1)==10,"Both branches advanced exactly ten minutes")
        check(not row.get("unmatched",true),"Equal truncated horizons remain matched for their actual duration")
    check(game.model.s==before and game.ghost.s==ghost_before,"Live branches untouched")
```
Proposed result contract uses the existing sweep field names; add explicit requested duration if preserving minutes for legacy UI compatibility. Equal truncated observations must be disclosed as 10/30, not full requested duration. If the study requires a full horizon, mark the result incomplete. Existing replay export retains branch states; preserve them and add actual horizon/validity evidence rather than create a second format.

### Additional cases and numerical oracle
- Reuse existing unequal-clock sweep setup (10/5 remaining, 30 requested) for direct ordinary runner. Either reject misaligned starting clocks or produce unmatched evidence with actual durations, no winner. UI already rejects misaligned starting clocks; model APIs should not silently report comparable results.
- Also test aligned starting clocks with different *valid* run limits (use authored scenarios within supported schema). Expected unequal actual horizon is not a tie. No preference, no comparable range contribution, no false claim that stresses or results are equivalent. Keep observed raw values available.
- Synthetic aggregate inputs: matched trial with delta on-time +2, cash +100; unmatched trial with +9, cash +900; matched trial with delta -1, cash -50. Comparable on-time range [-1,2], cash [-50,100], comparable count 2 of 3. If every trial is unmatched, comparable range is absent, not [0,0] or a fabricated winner. Avoid comparing preference changes across noncomparable trials or treating a missing control as a tie.
- Test zero trials and invalid/nonpositive duration with an explicit refusal/empty result rather than null min/max formatting crash. Preserve current bounded UI constraints.
- Verify ordinary UI path, HTML archive, JSON replay and any CSV summaries. Do not report attempted tick loop index as actual elapsed time. On cancellation no live state mutation or completed result publication. Older saved reports lacking actual horizons should say unknown, not pretend full duration.
- Keep equal but differently timed calendar observations distinct: equal duration alone is not proof of equal starting period or matching disturbance target. Existing #31 target-identity research still applies.

### Validation boundary
Both cases are static source findings with deterministic expected arithmetic. The 20 + 20 replay is within 120, and 80 + 80 exceeds 120. The matched-trial aggregate excludes the +9/+900 observation. No local Godot run, full verify, UI rendering or runtime reproduction performed. Production owner should implement and register/extend focused tests, then run the existing full harness before any acceptance change. No new owner policy, requirement status or production code changes.
