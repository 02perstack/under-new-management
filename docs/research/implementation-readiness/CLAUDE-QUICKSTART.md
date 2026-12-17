# Claude Code — lean development workflow

This is an optional historical research support entry point, not a second build system or a replacement for Cairn, CONTRIBUTING.md or the existing harness. Use the smallest relevant context. No production files, root agent settings, permissions or release gates are changed.

## One-time setup in the actual project checkout

Start with [CLAUDE.md](../../../CLAUDE.md) and the [programme drift overlay](../../programme/research-scope-drift-2026-12-05.json). Historical 4 December delta is retained for provenance only. Current issue and Cairn decisions supersede it. Use committed HEAD in the consolidated checkout; the standard-library helper invokes Git and optionally authenticated gh for reads only.

```powershell
$ref = "HEAD"
$tool = "docs/research/implementation-readiness/context.mjs"
git show "${ref}:$tool" | node --input-type=module - --self-test
git show "${ref}:$tool" | node --input-type=module - 21 --strict
```

Use the actual Git checkout and existing authenticated gh client. Review helper source before executing. No login, install or permission changes are performed by the helper. If git/gh fails, do not infer freshness; review current source and GitHub manually. `--strict` is a preflight signal, not authorization: exit 3 means selected paths changed, selected live issue/children changed, an unavailable check, or missing/stale architecture. Expected source edits after implementation will cause drift; inspect changes and refresh relevant research before starting the next slice, not repeatedly after each edit. Exit 2 means input/tool failure. Live checks only compare the selected issue, its parent feature/epic, comments, and native children/order against the snapshot. They do not verify all dependencies, Cairn's adapter, policy or runtime.

## Select one live issue

Resolve the installed Cairn skill root using Cairn's own instructions. Pass the absolute path to its `providers/github.js` (not a downloaded or untrusted script):

```powershell
node docs/research/implementation-readiness/context.mjs 169 --current --cairn-provider "$cairnProvider" --pretty
```

This invokes the installed adapter's read-only `get-item` for the selected issue and its native ancestors, including their comments, children and closing changes. It works for issues absent from the historical snapshot. It does not load any snapshot files, rewrite issue data or register architecture. The result preserves comment text rather than trying to decide which owner decisions matter. Inspect only the relevant records. Closed selected issues return exit 3; incomplete reads and inconsistent ancestry fail with exit 2. Run actual Cairn architecture/structure checks and review source, dependencies and local worktrees separately. Use the independent reference lookup below for fixture IDs, or historical issue mode for source leads.

## Select relevant reference fixtures

After reading the live issue and its native feature, use the actual issue number to list explicit direct and related fixture links, including issues absent from the historical snapshot.

```powershell
node docs/research/implementation-readiness/context.mjs --fixtures-for 245
node docs/research/implementation-readiness/context.mjs --fixture WIM-HOSHIN-CASE-001
```

Both commands read only the two committed reference catalogue files at HEAD (or an explicit `--ref`); they do not load the six other historical context files. Results are reference data, not approval or current acceptance. An empty list is not evidence that the feature has no research. Use live Cairn records to resolve task ancestry; do not infer dependencies from related links.

## Select one historical issue

```powershell
git show "${ref}:$tool" | node --input-type=module - 169 --live
git show "${ref}:$tool" | node --input-type=module - --fixture WIM-RECALL-REF-002
```

The issue output includes the exact acceptance criteria, native task technical notes where applicable, recorded owner answers, decision-register IDs, source entry points, selected symbol anchors, regression leads, fixture references, and freshness report. Read a fixture only when it is relevant. Default output is compact JSON; add --pretty for human reading. The original issue/architecture comments remain authoritative. For related prerequisites check their live status and actual write sets; a green context preflight does not mean the feature is authorized or complete. Only if a fresh live check finds missing/stale architecture, follow the actual Cairn registration and task-decomposition workflow first; do not re-register architectures based on the historical audit. For #169, apply the owner-approved raw → WIP → FG → COGS policy at the declared sale/delivery boundary. Do not reopen the resolved recognition decision. Use the [updated financial handover](../../programme/financial-handover.md), historical accounting delta only as needed, and fixture WIM-FIN-WEEK-002 for #167–172. Check the [order/return regression leads](regression-delta-001.md) for #18/#21/#25/#169 and the [workforce/Ghost regression leads](regression-delta-002.md) for #119/#31; retrieve only the relevant section.

### Suggested single-task prompt

Implement native task #N (or feature #N if it is small enough for one focused change). Use the context helper once, inspect current Cairn architecture and applicable owner answers; read only the necessary source symbols and test sections. Confirm what already exists before extending it. State requirement IDs, bounded acceptance, intended file ownership and unresolved decisions. Do not invent a second model, rebuild existing features, expand scope or create duplicate native tasks. Use the relevant reference fixture(s), write/extend a positive, refusal and recovery regression as appropriate, implement and verify. Keep raw logs on disk and report only failures and final evidence links. Run the repository's trace, isolated focused checks, then full harness verify before declaring automated-source evidence. No hidden approval, merge, publishing or release-gate changes. If a new conflict prevents safe progress, stop that slice with precise evidence; do not restart broad research.

## Prioritize work that removes repeated reasoning

- Source navigation: use the pinned symbol index where available, then search current symbols by name. The twelve-module scan lists 537 declarations and 74 verified feature anchors; it is deliberately not a full call graph. The existing harness/symbols.py already supports symbol-bound review staleness. Reuse it rather than developing another semantic index.
- Test selection: use the existing `python docs/research/implementation-readiness/focused_verify.py --plan-requirement HF-28` (repeat `--plan-requirement ID` for other confirmed requirement IDs) to list direct registered suite leads and unresolved references. Review live issue/architecture and add needed suites manually; the plan does not expand dependencies or prove coverage. Run `python docs/research/implementation-readiness/focused_verify.py ledger_tests.gd finance_tests.gd --budget 600` for an explicitly selected partial run. The helper reuses trace, engine checks, isolated import, completion markers, timeouts and bounded failure summaries. Run from the repository root; do not overlap another verifier in this worktree. Full `python -m harness verify` remains mandatory for integrated automated-source evidence.
- Log filtering: store complete logs and report.json; send the model only gate name, exit status, timeout, completion failure, and a bounded excerpt near the first relevant error. Inspect full log on demand. Never suppress failures or count zero exit alone as pass.
- Do not add a new orchestration platform, embeddings, RAG server or auto-generated giant CLAUDE.md. The repo already has a harness and Cairn. If persistent agent rules are later installed, keep them short and link to CONTRIBUTING.md; keep this workflow in an opt-in skill or explicit prompt. Do not add an always-running hook or auto-approve commands without explicit review.
- Use a fresh session for unrelated slices; preserve concise checkpoint (task ID, source revision, changes, tests, blockers, next action). For a long coherent slice compact only after saving the checkpoint. Keep independent subagents for genuinely disjoint work; their context and usage still count. Choose routine coding model/effort appropriate to task; reserve higher reasoning for architecture, migrations, difficult regressions and cross-system integrity. Do not optimize away review or tests.

## Benchmark instead of guessing token savings

Use three currently open representative tasks with actual scope and prerequisites agreed; exclude closed #82 and any active Claude implementation or superseded research slice. Recheck the programme drift overlay and live issues before selecting each pilot. Start each comparison from the same baseline in isolated worktrees, same model/version/effort, same acceptance and verification, similar cache conditions; compare the old selective handover workflow against the new helper. Keep both changes as experiments, not two competing production PRs. Record actual Claude usage from /usage where supported, including input, output, cache read/write, wall time, number of tool calls, source files read, correction cycles, test results, diff scope and independent reviewer acceptance. On subscription plans record available plan-usage attribution rather than claiming API billing. Never paste sensitive account data. Do not equate context-character reduction with total tokens or dollars.

Primary measure: total measured usage per independently accepted slice. Secondary: elapsed time, failed retries, regressions, false approvals and context retrieval characters. A cheaper run that fails acceptance loses. Repeat representative pairs before drawing a conclusion; report median/range and limitations, not invented percentage savings. Prefer a single bounded pilot before changing the whole workflow.

Example local measurement record (blank values intentionally):
```json
{"issue":null,"baseline_commit":"","mode":"old_selective_or_helper","model":"","effort":"","cache_condition":"","input_tokens":null,"output_tokens":null,"cache_read_tokens":null,"cache_write_tokens":null,"wall_seconds":null,"tool_calls":null,"files_read":null,"correction_cycles":null,"focused_tests":"","full_verify":"","review_accepted":null,"notes":""}
```

## Validation status

The initial 4 December 2026 helper's pure core passed 16 checks over the real research snapshot (134 feature/task briefs, all 112 feature criteria and 22 task notes, 51 datasets, protocol selection, edit/child freshness checks). Its exact CLI was exercised with 12 mocked Git/gh process-response scenarios, including strict success, changed/dirty source, edited issue, new native child, unavailable authentication, missing architecture, fixture and invalid inputs; all passed. Actual Node execution in the user's checkout, authenticated gh requests, actual Godot runs, Cairn registration and measured Claude usage remain unverified. The helper does not change test status.

Updated automated check (AI agent, no human reviewer): the current exact pure core passes 17/17 checks across 134 historical briefs, with 52 reference datasets and verified delta filtering. The independent reference checker passes 376 checks, including 53 for the new weekly accounting fixture. Executed in the connector JavaScript environment; the revised CLI subprocess path, local Git/gh integration, Godot tests and Claude token benchmark remain unverified.

External references (retrieved 4 December 2026): [Claude Code cost management](https://code.claude.com/docs/en/costs), [best practices](https://code.claude.com/docs/en/best-practices), [context mechanics](https://code.claude.com/docs/en/how-claude-code-works). Project-local authority: [CONTRIBUTING.md](https://github.com/02perstack/work-in-motion-/blob/923125d8a5ae0ca5d39887c912a56bb446650b8d/CONTRIBUTING.md), [harness README](https://github.com/02perstack/work-in-motion-/blob/923125d8a5ae0ca5d39887c912a56bb446650b8d/harness/README.md), and [Cairn](https://github.com/maxfelker/cairn).
