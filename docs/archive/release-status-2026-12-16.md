# Release checklist: status notes from December 2026

> **Archived 22 December 2026.** Dated status notes that used to open the [version 1 release checklist](../V1_RELEASE_CHECKLIST.md). Kept as written; issue and pull request states have changed since.

## Status, 2026-12-16 (what is done and what is left)

Plain status for the owner. The checklist items below are unchanged: nothing is ticked until evidence exists.

**Done today**
- Review policy approved and merged: `docs/REVIEW_POLICY.md` (tiers, cited sources, content ships before review).
- Every open issue carries a review-tier label: mechanics, legal and safety, or other languages.
- Merged to main: #1103, #1110 to #1123 (except those still open), #1126, #1132, #1138, #1151, #1158, #1161, #1162, #1165, #1166. #1165 changes how follow-up cases are graded.
- Issue #1034 investigated. Per-turn time does not grow with history; save time does. Save-history log is in PR #1172 (open, not merged).
- Issue #1041: customer-return route in PR #1169 (open, not merged); full Godot verify passed on its branch.

**Left for V1**
- Sections 1 to 6 below, unchanged. Notably: one full `verify` on the integrated candidate, Windows and Web packages, owner and expert checks, and the publishing approval.
- 646 open issues. 346 are human-gated. 100 are tier 2 legal and safety content (ships before review, labelled). 17 are tier 3 languages (labelled not reviewed).
- Open PRs needing decisions: #1144 and #1146 (follow-up structure), #1137 (waiting for real shift data from issue 972), #1172 (save log, behind main).
- Campaign test timeout: issue #1177, to fix the test rather than raise the limit.

**Decided for V2, after launch (owner, 16 Dec 2026).** Labelled `v2-deferred` on the issues.
- Publishing a V2 and a V3 release (#1048, #1049). These are later versions, not V1.
- Screen reader support (#231). V1 claims keyboard and mouse only.
- Languages other than English and Spanish (#83, #562, #999, #1002, #1006 to #1013). English and Spanish stay in V1, verified by the owner.
- The rest of area templates (HF-22): route ports per area and the building, aisle, rack and bin hierarchy. Confirmed by the owner on 21 Dec 2026 (#1044). The part already built stays in V1.

**Candidates for V2, not yet decided.** Owner to confirm.
- Multiplayer, online or cloud saves, and rival AI at product level (#100, #103).
- V2 player profiles (#141 local learner record is separate and stays in V1 scope).
- Physical controller and touch support (V1 claims keyboard and mouse only, per HC-30).

## How the checklist was reconciled

Reconciled 2026-12-10 (#78) against `harness/requirements.json` (then 743 rows: 704 implemented, 39 open). Re-counted 2026-12-16 on main `c3da8e1`: 807 rows, 768 marked implemented, 39 open, all 39 open rows V1 and listed below. Re-counted 2026-12-21: 1087 rows, 1048 marked implemented, the same number open (39). These are counts of ledger rows marked implemented, not product or release completion. `harness/tests/test_release_gates.py` (`test_checklist_names_every_open_requirement`) fails if an open row is missing here. Native GitHub issues are the operational backlog ([BACKLOG.md](BACKLOG.md) is a historical reference); this checklist holds person checks, owner decisions and release gates, and does not decide scope. A source run does not authorise a release; the owner decides publishing.
