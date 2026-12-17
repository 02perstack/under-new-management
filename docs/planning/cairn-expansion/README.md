# Consolidated scope proposals

This package preserves the 4 December planning branch. Its 301 candidate rows, 109 amendments and 112 feature drafts are proposed design inputs, not authorised implementation or release scope. Consult [current reconciliation](../../programme/research-scope-drift-2026-12-05.json) and [decision index](../../programme/decision-reconciliation.json). Planning D01–D08 are separate from research D01–D08.

Use [candidate crosswalk](candidate-crosswalk.json), [shared architecture](shared-architecture.md) and [experience design](experience-design.md) selectively. Existing issue owners and native Cairn workflow take precedence. Review semantic duplication and the 17 unregistered epics before creating children.

`register.mjs` defaults to read-only dry run with the installed Cairn root. Apply is restricted to a single selected parent/amendment with an explicit recorded approval reference; operator must verify scope and fresh issue state. Never use bulk mutation to resolve unknown scope, or recover an orphan by blindly creating a duplicate. Actual adapter execution and concurrent mutation recovery remain unverified. No registration was performed by repository consolidation.

## Status on 16 December 2026

- The 17 epics exist (#193 to #209). None of the 106 feature drafts in `new-epics.json` has been registered as an issue, and 15 of the epics still have no features (#199, #205 and #208 have other children).
- Only 1 of the 109 amendments in `existing-issue-amendments.json` can be found on its target issue. 89 of the targets are now closed, so an unapplied amendment there has no open issue to land on. It needs a new feature or an owner decision to drop it.
- None of the 6 extra features has an issue.
- Cairn reports no architecture on 58 open epics, including these 17.
