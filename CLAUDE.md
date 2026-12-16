# Under New Management: A Matter of Process — development entry point

Keep this file short. Read only the selected issue, relevant architecture and source/test leads. This is a navigation and safety contract, not a second backlog or release authority.

| Question | Authority |
|---|---|
| What to deliver | Live native GitHub issue, native children and current Cairn architecture |
| Approved scope | Recorded owner decisions and applicable release policy; [dated decision index](docs/programme/decision-reconciliation.json) is a lookup |
| What exists | Exact current source and `harness/requirements.json` implementation status |
| What is verified | Revision-bound harness acceptance records, exact artifact evidence and applicable human review |
| Review rules | [docs/REVIEW_POLICY.md](docs/REVIEW_POLICY.md): tiers for mechanics, legal and safety content, and other languages. Tier 2 ships before review, labelled; the "reviewed" label needs a named reviewer |
| Development workflow | [CONTRIBUTING.md](CONTRIBUTING.md), [harness README](harness/README.md) |
| Support | [Programme index](docs/programme/README.md), [priority packets](docs/programme/priority-context-packets.json), [historical research tools](docs/research/implementation-readiness/CLAUDE-QUICKSTART.md) |
| Expansion | [Planning proposals](docs/planning/cairn-expansion/README.md); never automatically approved |

1. Check live issue/parent/children, owner decisions, current HEAD, active PRs and actual local worktrees. Do not restart closed work.
2. For current context, use `node docs/research/implementation-readiness/context.mjs ISSUE --current --cairn-provider ABSOLUTE_PATH` with the trusted installed Cairn GitHub provider path resolved by Cairn. This returns only the live issue and ancestors with comments, native children and closing changes; it does not replace Cairn checks. Retrieve one relevant historical packet, source symbols and fixture IDs only as needed. For old packets use `node docs/research/implementation-readiness/context.mjs ISSUE --strict` (read-only Git/gh). Exit 3 or unavailable checks require review; unknown/new issues require current Cairn context. Never bypass drift as approval.
3. Declare requirement IDs, bounded acceptance and exact write set; coordinate central simulation, persistence and UI integration owners. No duplicate model or unrelated edits.
4. Run trace, isolated focused checks, full harness verify; retain real logs and source digest. Record human/platform gates separately. No invented evidence.
5. Request independent review and explicit approval of the exact integration or publication candidate. No force push, destructive cleanup or automatic release.

For finance use [current handover](docs/programme/financial-handover.md); #167 is closed; #168–172 extend accrual. For research integrity use `node docs/programme/validate.mjs` and `node docs/research/implementation-readiness/reference-check.mjs`. Neither is runtime proof. Do not load the full 316-item audit or 301-item crosswalk into each implementation session.
