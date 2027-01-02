# Documentation

**For anyone looking for a page beyond the [main README](../README.md).** Pick the row that describes you, or use the full list below.

| You are | Start with | Then |
| --- | --- | --- |
| A player | [Launch guide](LAUNCH_GUIDE.md) | [Support guide](SUPPORT_GUIDE.md), [known limitations](KNOWN_LIMITATIONS.md) |
| A trainer or educator | [Training overview](TRAINING.md) | [Workshop pack](../Training/Workshop.md), [75-minute session plan](INTRO_SESSION.md) |
| A training provider or IT lead | [Self-hosting](SELF_HOSTING.md) | [Classroom delivery](CLASSROOM.md), [privacy](PRIVACY.md), [switching the network off](DEPLOY.md#switch-off-every-network-feature), [market security self-assessment](SECURITY_REVIEW_MARKET.md) |
| An engineer or technical reviewer | [How it is built](TECHNICAL.md) | [Performance](PERFORMANCE.md), [harness](../harness/README.md) |
| A contributor | [Your first change](../CONTRIBUTING.md) | [Rules for larger changes](CONTRIBUTOR_RULES.md), [roadmap](ROADMAP.md), [open issues](https://github.com/02perstack/under-new-management/issues) |
| A subject expert or reviewer | [Review policy](REVIEW_POLICY.md) | [Method modules](METHOD_MODULES.md), [pass marks](PASS_MARKS.md) |

## Current pages

These describe `main` and are meant to stay true. If one is wrong, please [open an issue](https://github.com/02perstack/under-new-management/issues/new/choose).

**Playing**

| Page | What it gives you |
| --- | --- |
| [Launch guide](LAUNCH_GUIDE.md) | How to install, start and back up the Windows or web build once one is published |
| [Support guide](SUPPORT_GUIDE.md) | Fixes for problems with saves, settings, the browser and language, and how to report a bug |
| [Release notes](RELEASE_NOTES.md) | What is in the current source build |
| [Play together](PLAY_TOGETHER.md) | How two to six players run one factory on their own network |
| [Known limitations](KNOWN_LIMITATIONS.md) | What is unfinished, slow or not checked |
| [Who should not use it](WHO_IT_IS_NOT_FOR.md) | What the game does not show, who gains most and what to use instead |
| [Accessibility](ACCESSIBILITY.md) | What is supported, what proves it and what is missing |
| [Sessions with disabled players](ACCESS_SESSIONS.md) | Who to invite, what everybody tries, what is written down. A draft; none was held |
| [Accessibility report](ACCESSIBILITY_REPORT.md) | WCAG 2.2 rule by rule, with the failures. A self-assessment |
| [Changelog](../CHANGELOG.md) | Merged changes, grouped by theme |

**Training**

| Page | What it gives you |
| --- | --- |
| [Training overview](TRAINING.md) | What a trainer can use today and how far to trust it |
| [Introductory session](INTRO_SESSION.md) | A 75-minute draft plan with record sheets and a paper fallback |
| [Classroom delivery](CLASSROOM.md) | How to run a class market, or put one case in a learning platform |
| [Self-hosting](SELF_HOSTING.md) | How a provider serves the browser edition and keeps learner saves |
| [Role days](ROLE_DAYS.md) | How the 42 job roles are written, and how one becomes playable |
| [Pass marks](PASS_MARKS.md) | Draft marks for each assessment, with reasons and sources |
| [Method modules](METHOD_MODULES.md) | How to write a lesson, for module authors |
| [Review policy](REVIEW_POLICY.md) | What "reviewed" means and who may say it |

**Trust and technology**

| Page | What it gives you |
| --- | --- |
| [How it is built](TECHNICAL.md) | Architecture, testing, use of AI and weak spots |
| [Two cases](cases/README.md) | One decision of the project, and one paper process before and after it became software |
| [Performance](PERFORMANCE.md) | Measured frame rates, memory and sizes |
| [Shared cases](SHARED_CASES.md) | The cases that come with the game to share, how to make one ready, and the rules proposed for them |
| [Write a case with the people it is about](WRITING_TOGETHER.md) | How to share the writing and the decisions, with a sheet for credit and consent. A draft that nobody has used yet |
| [Trial kit](trial/README.md) | How to find out whether the game teaches anything. No trial has been run |
| [Beside other ways to learn](COMPARISON.md) | The game, a course, a book and a good supervisor, with the case for something else |
| [Privacy](PRIVACY.md) | What the game stores and what can leave your computer |
| [Security policy](../SECURITY.md) | How to report a vulnerability |
| [Class market security self-assessment](SECURITY_REVIEW_MARKET.md) | Findings and accepted risks. AI-assisted, not independent |
| [Outside security test](SECURITY_TEST_SCOPE.md) | Draft scope and rules. No test has been done |
| [Third-party assets](THIRD_PARTY_ASSETS.md) | The licence and source of every font, picture and sound |
| [Build and publish](DEPLOY.md) | How to build and test the packages |
| [Rules for larger changes](CONTRIBUTOR_RULES.md) | Set-up, code rules, folders and planning, for when the [first page](../CONTRIBUTING.md) is not enough |
| [Maintenance guide](MAINTENANCE.md) | What the maintainer does for each pull request, month and release |

**Direction**

| Page | What it gives you |
| --- | --- |
| [Roadmap](ROADMAP.md) | What is planned and in what order |
| [Version 1 release checklist](V1_RELEASE_CHECKLIST.md) | What must be true before the first release |
| [Benchmark worksheet](BENCHMARK_TASKS.md) | A blank sheet for comparing the game with three others |

## Working papers and records

These are kept for traceability. They are proposals, dated snapshots or blank templates. **They are not promises, and later decisions replace them.**

| Folder | What it holds |
| --- | --- |
| [planning](planning) | Proposals and research, such as the [college-level standard](planning/college-level-standard.md), the [methods catalogue](planning/methods-catalogue.md), [language research](planning/language-research.md) and the [10 December code review](planning/code-review.md) |
| [research](research/implementation-readiness/README.md) | A dated research handover and its tools |
| [programme](programme/README.md) | A dated comparison of audit findings, decisions and scope (5 December 2026) |
| [demand](demand/README.md) | Blank interview templates and draft papers for finding out who needs the game |
| [investment](investment/README.md) | Blank registers for development cost |
| [archive](archive/README.md) | The original design brief, early backlogs, old release notes, dated triage and playtest notes, and past test records |

## IDs you will meet

Issues, documents and code comments use short IDs to trace work. They are bookkeeping, not product names.

| Prefix | Meaning |
|---|---|
| `#123` | A GitHub issue or pull request |
| `HC-`, `HF-`, `PX-`, `ACC-`, `HAR-` | Rows in the requirement list `harness/requirements.json` (core requirements, human factors, player experience, acceptance checks, harness) |
| `AUD-`, `MF-`, `WIM-` | Findings from earlier audits and research, kept in `docs/programme`, `docs/research` and `docs/archive` |
| `MA`, `SA`, `QU`, `SU`, `LE`, `FI`, `PE`, `DA`, `HP`, `PR`, `WA`, `CM` and other letters plus a number | A method in the [methods catalogue](planning/methods-catalogue.md) (maintenance, safety, quality, supply, lean, finance, people, data, human performance, production planning, warehouse, customers) |
| `US`, `CA`, `AU` plus a number | A regional compliance method (United States, Canada, Australia) |
| Review tier 1, 2, 3 | Review classes in the [review policy](REVIEW_POLICY.md): mechanics, legal and safety, other languages |
| Module size A, B, C | How large a method module is (labels `tier-a/b/c`). Unrelated to review tiers |
