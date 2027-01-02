# Under New Management: A Matter of Process — notes for AI coding agents

Claude Code reads this file automatically. People should start with the [README](README.md) and [CONTRIBUTING.md](CONTRIBUTING.md).

| Question | Where to look |
|---|---|
| What to build | The GitHub issue being worked on, its parent epic and their comments |
| What is approved | Owner decisions recorded on issues and in [docs/V1_RELEASE_CHECKLIST.md](docs/V1_RELEASE_CHECKLIST.md); review rules in [docs/REVIEW_POLICY.md](docs/REVIEW_POLICY.md) |
| What exists | The current source and the implementation ledger `harness/requirements.json` |
| What is verified | Harness reports from `python -m harness verify`, and human reviews that name the reviewer and date |
| How to work | [CONTRIBUTING.md](CONTRIBUTING.md) and the [harness README](harness/README.md) |

1. Check the live issue, open pull requests and current `main` first. Do not redo closed work.
2. Name the requirement IDs you cover and the files you will change. Do not duplicate a model or make unrelated edits. One exception, allowed by the owner on 31 December 2026 (#1849): the container terminal in `game/sim/terminal/` is a second simulation. It and the factory simulation never load each other.
3. Run `python -m harness trace`, the focused checks and `python -m harness verify`, and keep the real logs. Never invent evidence, and never label anything "reviewed" without a named person and date.
4. Ask for review before merging. No force pushes, no destructive clean-up and no releases: releases stay with the owner.

`docs/programme/` and `docs/research/implementation-readiness/` are dated records and research tools, not tasks. Finance work starts from [docs/programme/financial-handover.md](docs/programme/financial-handover.md).
