# Work in Motion — implementation readiness handover

**Snapshot:** 4 December 2026; source commit `923125d8a5ae0ca5d39887c912a56bb446650b8d` (main at start). Research-only branch. No production code, tests, requirement status, issue closure, release or Cairn registration changed by this package.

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
| [fixture-catalog.json](fixture-catalog.json) | 39 normalized additional reference datasets, four protocol pointers, 102 selected independent arithmetic/structural checks; not executed in Godot |
| [cairn-audit.json](cairn-audit.json) | 19 epic architecture marker/coverage audit, native task-child and ordered acceptance reconciliation |
| [cairn-registration-drafts.json](cairn-registration-drafts.json) | Six refreshed candidate architecture drafts, ready for actual Cairn recheck; not posted with registration markers |
| [decision-register.md](decision-register.md) | Confirmed owner answers, genuinely outstanding decisions, recommended engineering choices and empirical gates |
| [regression-plan.md](regression-plan.md) | Integrated waves, parallel write-ownership rules, local validation commands, acceptance and release gates |

## Minimal context procedure (Claude / Copilot)

From a repository checkout, fetch the research branch without merging:

```powershell
git fetch origin research/implementation-readiness-2026-12-04
$ref = "origin/research/implementation-readiness-2026-12-04"
$path = "docs/research/implementation-readiness"
$issue = 21
git show "${ref}:$path/feature-packets.jsonl" | python -c "import sys,json; n=int(sys.argv[1]); print(json.dumps(next(x for x in map(json.loads,sys.stdin) if x['issue']==n),indent=2))" $issue
gh issue view $issue --comments
```

For a native task, retrieve the task from `issue-context-index.json` by number and retrieve its parent feature packet. Read only that packet's selected source files, regression leads and fixture IDs. Refresh parent architecture and recorded answers, then task status and any newer PR before editing. For a fixture, read its row from `fixture-catalog.json` or `source-fixtures.json`, not the entire document into the agent context.

Example: `git show "${ref}:$path/fixture-catalog.json" | python -c "import sys,json; a=json.load(sys.stdin); print(json.dumps(next(x for x in a['normalized_fixtures'] if x['fixture_id']==sys.argv[1]),indent=2))" WIM-RECALL-REF-002`

### Implementation prompt template

> Implement only the selected feature/native task. Use the packet and live issue/architecture/owner answers as the context boundary. Confirm current code and named tests before proposing replacements. Reuse the authoritative model and existing interfaces; no second ledger, inventory, calendar, event log, scoring system or simulation engine. Select one or more applicable reference cases and show actual positive, refusal and recovery tests. Follow the shared contract ownership and report files changed. Stop on an unresolved design conflict, stale/missing Cairn architecture, or failed prerequisite; do not mark any requirement verified without evidence. Run focused suites then trace/integrated verification. Keep PR draft/reviewable and do not merge/publish without explicit human approval. Report exact test commands, outcomes, requirement IDs, limitations and source/artifact evidence.

## Audit boundaries

- Register: 475 rows, 381 marked implemented, 94 open; 462 V1 rows, 368 marked implemented. All 94 open IDs explicitly referenced by open issues. This is not commercial acceptance.
- All 154 open issues and 277 comments retrieved and scanned. Issue context file contains pointers and referenced existing paths, not a full source call graph; the focused entry points are curated starting points, not asserted future write sets.
- 13/19 epic architectures current by upstream marker and title-hash rules; six missing (#97, #98, #99, #102, #103, #104; 43 features). Nine features have native child tasks; #13, #129 and #135 criteria match native order; six have supporting/partial children; 103 have no native children, not automatically a defect.
- Existing engine/harness config declares Godot 4.7.2 and 152 registered suites. The package references 111 of those as focused regression leads; no suite was run here.
- Fixture catalog is proposed reference data with assumptions; arithmetic/structure was checked in preparation, not game behavior. Some older issue comments contain additional unnormalized examples; their source pointers remain indexed. Do not blindly import the reference JSON into the scenario schema.
- Scope/register/acceptance are separate sources. 230 original requirements and 1435 detailed review targets cannot be added to 475 implementation rows. No human, domain, platform, performance or security acceptance claimed.
- Actual Cairn adapter and Godot runtime unavailable in this research connector workflow. The status comparison reproduced upstream marker/title rules, not CLI execution. Recheck against current repository and Cairn installation before posting any architecture or decomposing tasks.

Do not load this entire directory into a single model prompt. Refresh against main; if source or issue body changes materially, inspect the diff and update only affected packet(s). This branch is a research snapshot; no merge is required to read it.

