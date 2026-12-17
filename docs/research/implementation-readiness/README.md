# Work in Motion — implementation readiness handover

**Original snapshot (historical):** 4 December 2026; source commit `923125d8a5ae0ca5d39887c912a56bb446650b8d` (main at start). Research-only branch. No production code, production tests, requirement status, issue closure, release or Cairn registration changed by this package. The approved #169 issue wording was corrected separately.

## Read before using this historical package

Use [the consolidated development entry point](../../../CLAUDE.md), [current programme drift](../../programme/research-scope-drift-2026-12-05.json), [decision reconciliation](../../programme/decision-reconciliation.json) and [targeted priority packets](../../programme/priority-context-packets.json). The 4 December snapshots below are immutable historical leads; #32 is PDCA only, #168 is accrual routing, and #167 is closed. Do not treat the 19-epic snapshot as current. The helpers default to committed `HEAD` after consolidation. Use the selected live issue and current Cairn architecture; strict drift failure requires review, not bypass.

## Historical automated check (AI agent, no human reviewer) — 4 December 2026

Reviewed main `da2bf3dc65cb887b5e354fb7f57de18da4d0ba30`. The current delta supersedes stale status assertions below: 150 open issues; all 19 architectures registered and 112 open-feature coverage hashes matched; 153 registered Godot suites; GitHub source verification succeeded. Four additional tasks closed since original snapshot. No independent Godot or Cairn adapter run. Read the delta and selected issue rather than rerunning the original broad audit.

| Current resource | Purpose |
|---|---|
| [current-delta.json](current-delta.json) | Current status, closed tasks, active production PRs and architecture coverage |
| [acceptance-PX019.md](acceptance-PX019.md) | #13 parent acceptance gaps; do not reopen completed children |
| [regression-delta-001.md](regression-delta-001.md) | Shipment order identity, return capacity and split-invoice returns |
| [regression-delta-002.md](regression-delta-002.md) | Workforce replay, target-shift feasibility, overtime save invariants and ordinary Ghost comparison integrity |
| [accounting-implementation-delta.md](accounting-implementation-delta.md) | Source-grounded posting map and #167–172 acceptance sequence |
| [fixture-catalog.json](fixture-catalog.json) + [reference-check.mjs](reference-check.mjs) | 52 datasets; 376 passing reference checks, including 53 for WIM-FIN-WEEK-002. These are not production tests. |

The context helper consumes the delta, suppresses closed work, and exposes the new accounting fixture to relevant tasks. Historical source anchors, snapshot metadata and proposed prerequisites still need live verification. The previously unresolved WIP recognition conflict is resolved by the owner: raw → WIP → FG → COGS at declared sale/delivery.

## Start here

**New executable development support:** [Development toolkit](DEVELOPMENT-TOOLKIT.md) — independent reference checks, focused harness verification, failure summaries, proposed Godot regression candidates, task write-set coordination and session checkpoints. Read this before using the older command examples.

**Claude-specific entry:** [Lean development workflow](CLAUDE-QUICKSTART.md). A read-only [context utility](context.mjs) assembles one feature or native-task brief, exact acceptance and decision references, selected [source symbols](symbol-index.json), fixture IDs and optional live drift checks. The refreshed [issue snapshot](live-context-snapshot.json) retains exact issue bodies and comment metadata for deterministic retrieval. Do not load these entire files into Claude. The original handover remains below for human review.

Use the issue number to retrieve **one** feature packet, not all research files. GitHub remains authoritative; this package is a compact index, candidate dependency graph, numerical oracle library and execution plan. It does not replace existing issues, native children, owner answers or source tests.

| File | Purpose |
|---|---|
| [feature-packets.jsonl](feature-packets.jsonl) | 112 focused feature packets (one JSON object per line), with source entry points, registered regression leads, prerequisites, fixture selection, native child order, decision links and implementation steps |
| [issue-context-index.json](issue-context-index.json) | 154 open issue bodies/comments indexed: 19 epics, 112 features, 22 tasks, 1 audit; 277/277 comments retrieved; full text remains on GitHub |
| [dependency-map.json](dependency-map.json) | 14 shared contracts, 158 proposed feature prerequisite edges, zero detected cycles, 111 referenced registered suites and likely shared file hotspots |
| [source-fixtures.json](source-fixtures.json) | 12 verbatim structured reference payloads from issue comments, with provenance |
| [fixture-catalog.json](fixture-catalog.json) | 40 normalized additional reference datasets, four protocol pointers, 102 historical arithmetic/structural checks; current executable checker has 376 checks; not executed in Godot |
| [cairn-audit.json](cairn-audit.json) | 19 epic architecture marker/coverage audit, native task-child and ordered acceptance reconciliation |
| [cairn-registration-drafts.json](cairn-registration-drafts.json) | Six historical candidate architecture drafts; corresponding architectures are now registered; do not repost |
| [decision-register.md](decision-register.md) | Confirmed owner answers, genuinely outstanding decisions, recommended engineering choices and empirical gates |
| [regression-plan.md](regression-plan.md) | Integrated waves, parallel write-ownership rules, local validation commands, acceptance and release gates |

## Minimal context procedure (Claude / Copilot)

From the consolidated repository checkout, retrieve one historical packet:

```powershell
$ref = "HEAD"
$path = "docs/research/implementation-readiness"
$issue = 21
git show "${ref}:$path/feature-packets.jsonl" | python -c "import sys,json; n=int(sys.argv[1]); print(json.dumps(next(x for x in map(json.loads,sys.stdin) if x['issue']==n),indent=2))" $issue
gh issue view $issue --comments
```

For a native task, retrieve the task from `issue-context-index.json` by number and retrieve its parent feature packet. Read only that packet's selected source files, regression leads and fixture IDs. Refresh parent architecture and recorded answers, then task status and any newer PR before editing. For a fixture, read its row from `fixture-catalog.json` or `source-fixtures.json`, not the entire document into the agent context.

Example: `git show "${ref}:$path/fixture-catalog.json" | python -c "import sys,json; a=json.load(sys.stdin); print(json.dumps(next(x for x in a['normalized_fixtures'] if x['fixture_id']==sys.argv[1]),indent=2))" WIM-RECALL-REF-002`

### Implementation prompt template

> Implement only the selected feature/native task. Use the packet and live issue/architecture/owner answers as the context boundary. Confirm current code and named tests before proposing replacements. Reuse the authoritative model and existing interfaces; no second ledger, inventory, calendar, event log, scoring system or simulation engine. Select one or more applicable reference cases and show actual positive, refusal and recovery tests. Follow the shared contract ownership and report files changed. Stop on an unresolved design conflict, stale/missing Cairn architecture, or failed prerequisite; do not mark any requirement verified without evidence. Run focused suites then trace/integrated verification. Keep PR draft/reviewable and do not merge/publish without explicit human approval. Report exact test commands, outcomes, requirement IDs, limitations and source/artifact evidence.

## Original snapshot audit boundaries (historical; current delta above takes precedence)

- Register: 475 rows, 381 marked implemented, 94 open; 462 V1 rows, 368 marked implemented. All 94 open IDs explicitly referenced by open issues. This is not commercial acceptance.
- All 154 open issues and 277 comments retrieved and scanned. Issue context file contains pointers and referenced existing paths, not a full source call graph; the focused entry points are curated starting points, not asserted future write sets.
- 13/19 epic architectures current by upstream marker and title-hash rules; six missing (#97, #98, #99, #102, #103, #104; 43 features). Nine features have native child tasks; #13, #129 and #135 criteria match native order; six have supporting/partial children; 103 have no native children, not automatically a defect.
- Existing engine/harness config declares Godot 4.7.2 and 152 registered suites. The package references 111 of those as focused regression leads; no suite was run here.
- Fixture catalog is proposed reference data with assumptions; arithmetic/structure was checked in preparation, not game behavior. Some older issue comments contain additional unnormalized examples; their source pointers remain indexed. Do not blindly import the reference JSON into the scenario schema.
- Scope/register/acceptance are separate sources. 230 original requirements and 1435 detailed review targets cannot be added to 475 implementation rows. No human, domain, platform, performance or security acceptance claimed.
- Actual Cairn adapter and Godot runtime unavailable in this research connector workflow. The status comparison reproduced upstream marker/title rules, not CLI execution. Recheck against current repository and Cairn installation before posting any architecture or decomposing tasks.

Do not load this entire directory into a single model prompt. Refresh against main; if source or issue body changes materially, inspect the diff and update only affected packet(s). This branch is a research snapshot; no merge is required to read it.

