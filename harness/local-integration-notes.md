# Local build integration

_Formerly `harness/BUILD2.md`._

This revision fixes blocked dispatch reachability and the stale finance/controller
test fixtures, and adds exact artifact checks for the exported packages.

`python -m harness verify` runs all harness tests and 68 game suites. The source report
must show `source_unchanged: true` before it is accepted. `python -m harness.artifacts`
checks exported Windows/Web assets, matching packs, verified ZIP extraction and an
isolated Windows executable startup. These are separate from full product acceptance.

The derived scope index assigns the 230 original IDs to bounded v1 behavior, preserving
later v2 expansion and v3 refinement. review-targets.json adds the seven omitted freight
variants with ten open perspectives each: 1435 targets total. Historical observations
and original indexes remain unchanged. No generic suite pass closes these targets.

Build completion requires the local source gates and artifact evidence. Full Work in
Motion v1/v2/v3 completion also requires the original gameplay and platform contract.
Those gates stay open wherever no executed acceptance exists. Browser automation in
this host timed out starting the Playwright runtime; no browser runtime success follows
from exporting Web assets. GitHub is excluded from this local work.

Current implementation commands:

```text
python -m harness verify
python -m harness.artifacts --help
python -m harness release-check
```

Read retained reports for actual results. release-check evaluates the open gate policy
against source-bound evidence and returns nonzero while product acceptance is open.
