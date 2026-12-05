# Development support toolkit — opt-in execution

Start with [CLAUDE-QUICKSTART.md](CLAUDE-QUICKSTART.md) and CONTRIBUTING.md in the actual project. These tools are additive research support, not a replacement for Cairn, the existing harness or approved source changes. They do not authorize coding, change production state or certify a release.

## Current drift since the research baseline

**Current authority:** live native issues and current source; start with [the development entry point](../../../CLAUDE.md) and [programme drift overlay](../../programme/research-scope-drift-2026-12-05.json). The 4 December delta is itself historical. D02 is owner-resolved, the 19 architecture records are current at the delta, and the original four regression candidates have corresponding merged fixes. Use [regression-delta-001.md](regression-delta-001.md) and [regression-delta-002.md](regression-delta-002.md) for remaining source-derived gaps.

Main observed at `14b939b24fdc465683a391c6c724000a8c2938f0`, two commits ahead of `923125d8a5ae0ca5d39887c912a56bb446650b8d`. The comparison retrieved on 4 December 2026 shows the harness config change and rename to `tests/core_model_tests.gd` (including UID). #86 was observed closed. Current config has 153 registered Godot suites, up from 152 at the snapshot. No game-model changes in that comparison. Do not start #86 again. Existing research counts remain historical; refresh selected issue and source before coding. A strict context preflight may flag the changed config even when selected game modules are unchanged: inspect the actual diff and record disposition rather than bypassing it. The focused runner reads current config, not the old inventory.

## Quick start

Use the real project checkout and review the scripts first. Use the consolidated checkout and committed HEAD. Node and Python 3.11+ are sufficient for the support utilities; actual focused checks additionally need the configured Godot console engine. Use a dedicated worktree per task. Do not run two verifiers concurrently in the same worktree; the import cache is shared. Keep credentials, personal saves and real client data out of logs/commits.

```powershell
$ref = "HEAD"
$dir = "docs/research/implementation-readiness"
git show "${ref}:$dir/context.mjs" | node --input-type=module - 32 --live
git show "${ref}:$dir/reference-check.mjs" | node --input-type=module -
git show "${ref}:$dir/reference-check.mjs" | node --input-type=module - --fixture WIM-VSM-REF-002 --detail
```

### Partial development verification

```powershell
git show "${ref}:$dir/focused_verify.py" | python - --list
git show "${ref}:$dir/focused_verify.py" | python - flow_metrics_tests.gd --budget 600
```

The helper selects registered suites by exact basename and preserves configured order, completion patterns and per-suite timeout. It uses the current harness's source manifest, trace, engine-version check, isolated profiles, import and execute functions. The budget limits selected subprocesses; preparatory filesystem/version checks also take time. It runs serially and refuses to proceed after trace/engine/import failure. Reports and full logs are under a unique `harness/runtime/focused-*/` directory, deliberately **outside** the full evidence directory. It never runs harness unit tests or all suites unless individually selected; even all selected suites remain partial. Exit 0 = selected checks passed with unchanged source, 1 = partial check failure, 2 = input/tool failure. A source change invalidates partial success. No full or release evidence is created.

For a previously generated report (partial or full), retrieve bounded failure excerpts rather than reading entire logs:

```powershell
git show "${ref}:$dir/focused_verify.py" | python - --summary "harness/runtime/focused-<run>/report.json" --max-lines 10
```

This is a **summary of a recorded report**, not fresh verification. It limits output to eight failed gates and ten lines per gate by default, detects hash mismatch in retrieved failure logs and preserves originals. Inspect a complete log where necessary. A report with failed or missing gates is not repaired by the summarizer. The canonical full verification remains:

```powershell
python -m harness trace
python -m harness verify
```

Use CONTRIBUTING.md and the actual release procedure. Do not create competing evidence formats or skip full verify before automated-source acceptance.

### Write ownership and session continuity

[native-task-ownership.json](native-task-ownership.json) covers all 22 historical native tasks, marking #86 closed, separating existing paths from proposed new paths and flagging central contracts. It is a starting point, not a preapproved write set. Declare exact permitted files after inspecting current source and agreeing shared ownership; do not assume a read lead is a write target.

```powershell
$start = (git rev-parse HEAD).Trim()
# Record $start before the first edit; retain it through the task.
git show "${ref}:$dir/session-check.mjs" | node --input-type=module - 32 --base $start --allow game/sim/flow_metrics.gd --allow tests/flow_metrics_tests.gd --strict --next "Run focused flow suite"
```

The checkpoint includes committed differences from the starting commit, staged/unstaged changes, nonignored untracked paths, central-file warnings, next action, blocker and evidence pointer. Exact path matching prevents silent directory-wide permission. Renames count both paths. Strict exit 3 flags unexpected changes, central changes or a known closed task; it is deliberately a review signal, not a lease or approval mechanism. GitHub live state, actual cross-branch ownership and tests must still be checked. Optional --blocker and --evidence strings are annotations, not verified results. Save the compact JSON in an ignored runtime location or task notes; do not paste full logs into the next Claude session.

## Reference checks vs Godot regression candidates

[reference-check.mjs](reference-check.mjs) validates all 52 catalog records, including WIM-FIN-WEEK-002; the latest recorded checker result is 376 reference checks. It checks arithmetic and provenance presence, not validity of every field, manufacturing compliance, permissions or actual simulator behavior. Its output defaults to failure details only. #169 follows the recorded owner-approved accrual boundary; detailed costing, migration and reversal policies still require implementation evidence.

[reference-candidates.gd.txt](reference-candidates.gd.txt) contains four source-bound GDScript model regression candidates. They are **not** registered tests and have not been compiled/run by Godot. Review, port each relevant method into the existing appropriate suite in the isolated implementation worktree, preserving existing completion markers and assertions. Do not add the whole text as a new suite by default.

| Candidate | Existing source | Integration lead | Intended behavior |
|---|---|---|---|
| #32 / WIM-VSM-REF-002 | flow_metrics.gd | flow_metrics_tests.gd | Reject overlapping elapsed intervals even if total fits |
| #25 / WIM-RECALL-REF-002 | inventory_policy.gd | locate current policy-ledger test, not legacy lot tests alone | Reject cumulative returns beyond external custody |
| #119 / WIM-LABOUR-REF-002 | people.gd | people_tests.gd | Refuse stale overtime plan without partial booking |
| #31 / WIM-GHOST-REF-002 | experiment.gd | ghost_evidence_tests.gd | Reject unsupported sweep values, keep valid bounds |

These are narrower than their full research cases. After actual baseline execution confirms failure, implement against the contract, rerun positive/refusal/recovery checks, and record exact source/runtime evidence. If an expected failure does not occur, investigate current source and fixture assumptions rather than forcing a failure. No new game code was changed here.

## Verification of these support tools

- Reference checker: 51 records, 47 with arithmetic subsets, 323 total checks passed; deliberately altered recall total rejected. Pure evaluator executed using repository data; actual local Git/Node invocation not yet performed.
- Focused verifier: exact committed Python blob `88db23a5bee2a6f9ab85500d8ba3a667d23408ed` compiled in Python. Eight tests in [test_focused_verify.py](test_focused_verify.py) passed using a simulated harness, test blob `7e510721b2123c3a66bec1e36de4ffa83ce34f3b` matched the executed local copy. Covers registered selection, isolation arguments, completion/timeout forwarding, trace/engine/import refusal, changed source, log tampering/path checks and exhausted budget. Actual Godot and real harness integration not run.
- Session checkpoint: exact committed CLI evaluated against seven simulated Git-process scenarios (including unexpected untracked path, central path, divergent base, closed task, traversal), all passed. No real worktree integration executed.
- Cairn: exact upstream `architecture.js` pure check function, blob `00d396a4f3b0630f5a52865779e202a863fed834`, accepted all six candidate drafts; removing Interfaces was rejected. This is actual upstream function validation, not a registered architecture or adapter invocation. Keep D01/D02 unresolved until owner decision; the formal six registrations remain outstanding.
- No actual Claude usage benchmark, full Godot suite, human acceptance, PR merge, or release. Review the scripts and run one real task pilot in the project before expanding adoption.

## Highest-value remaining work

1. Run the helpers on a real isolated checkout and capture actual tool/engine compatibility.
2. Port and execute the four candidate model regressions, then translate additional fixtures only when their feature is active.
3. Complete formal Cairn registration and resolve applicable scope/valuation decisions; no invented owner approval.
4. Measure Claude usage per accepted implementation slice against the previous selective workflow. Keep only tools that reduce observed rework/context without lowering quality.

