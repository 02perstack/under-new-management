# Decision register — 4 December 2026

Source baseline: `923125d8a5ae0ca5d39887c912a56bb446650b8d`. Read actual issue and later replies before implementation. This is a proposed coordination document, not a new scope decision. The owner answers below are historical recorded decisions; recommendations below are not approvals.

## A. Decisions already answered — do not ask again

| Area | Recorded answer | Source |
|---|---|---|
| V1 measured site and zones | Dimensions + underlay, no DXF import; enforce hard location/capacity | [#4](https://github.com/02perstack/work-in-motion-/issues/4#issuecomment-7394547538) |
| Equipment economics | Retain balance; explain benefit at bottleneck | [#4](https://github.com/02perstack/work-in-motion-/issues/4#issuecomment-7396009067) |
| Engineering change | Readiness (tooling, skills, materials) + dated review, no additional approval gate | [#5](https://github.com/02perstack/work-in-motion-/issues/5#issuecomment-7394548273) |
| Utilities, recall, environment | Power only; scripted AND supplier-triggered recall; waste, energy and labelled emissions | [#5](https://github.com/02perstack/work-in-motion-/issues/5#issuecomment-7395878541) |
| Crew | Fatigue, time off, skills, relationships, illness, family events, resignations | [#6](https://github.com/02perstack/work-in-motion-/issues/6#issuecomment-7394548960) |
| Continuity and authoring | Fully unattended night + morning report; configure built-in, author in-game and import trainer cases | [#6](https://github.com/02perstack/work-in-motion-/issues/6#issuecomment-7395879187) |
| Methods | 15 named V1 methods; Kanban/standard work as mechanisms; trainer-enabled optional questions | [#7](https://github.com/02perstack/work-in-motion-/issues/7#issuecomment-7395879873) |
| Bounded V1 finance | Cash, receivables, stock and WIP value; no depreciation | [#8](https://github.com/02perstack/work-in-motion-/issues/8#issuecomment-7395880565) |
| Benchmark | Factorio, Two Point Hospital and Production Line | [#9](https://github.com/02perstack/work-in-motion-/issues/9#issuecomment-7395881229) |
| V1 controls and art | Keyboard + mouse claims; redraw title in floor style and increase floor detail; #61/#73 one art pass | [#10](https://github.com/02perstack/work-in-motion-/issues/10#issuecomment-7395881962) |
| V1 distribution | GitHub Releases + Pages; approval of exact frozen candidate still mandatory | [#11](https://github.com/02perstack/work-in-motion-/issues/11#issuecomment-7395882660) |
| Ratings | Three stars: on-time orders, cash, waste; hidden in workshops | [#67](https://github.com/02perstack/work-in-motion-/issues/67#issuecomment-7395883999) |
| Product scope | Multiplayer and AI rivals restored, cloud/online saves restored | [#100](https://github.com/02perstack/work-in-motion-/issues/100#issuecomment-7398208463), [#103](https://github.com/02perstack/work-in-motion-/issues/103#issuecomment-7398209011) |
| Market implementation | Benchmark full model first; up to 30 firms; initial headless instructor LAN, hosted servers later | [#100](https://github.com/02perstack/work-in-motion-/issues/100#issuecomment-7404858908) |
| Expanded finance | One simulated week; one whole-cent journal across all business modes at migration | [#101](https://github.com/02perstack/work-in-motion-/issues/101#issuecomment-7404956254) and [architecture](https://github.com/02perstack/work-in-motion-/issues/101#issuecomment-7404933092) |
| D02 — accrual inventory valuation (resolved 2026-12-04) | Raw materials → WIP → finished goods → COGS at the declared sale or delivery boundary; no expense at material issue. Actual direct-cost allocation, migration and return mechanics remain engineering work. No change to V1 depreciation exclusion. | [Owner approval #169](https://github.com/02perstack/work-in-motion-/issues/169#issuecomment-7416206793), [#135](https://github.com/02perstack/work-in-motion-/issues/135#issuecomment-7416207248), [#98](https://github.com/02perstack/work-in-motion-/issues/98#issuecomment-7416207801), [#99](https://github.com/02perstack/work-in-motion-/issues/99#issuecomment-7416208289) |

## B. Decisions genuinely outstanding (owner or course/client authority)

| ID | Decision and why it matters | Recommendation — not approved | Blocks | Evidence |
|---|---|---|---|---|
| D01 | Release allocation of restored multiplayer/cloud/rival targets and persistent learner profiles. Product restoration does not approve every V1 checklist variant. | Keep the frozen V1 boundary; explicitly assign expanded capabilities and 24 affected distinct review targets to a later approved release or defer specific variants. Preserve V2 profile deferral until changed. | #78, #141, later scope gates | [#78](https://github.com/02perstack/work-in-motion-/issues/78#issuecomment-7405779051), [#141](https://github.com/02perstack/work-in-motion-/issues/141#issuecomment-7400312000) |
| D03 | Accepted network size, multi-year fidelity, interactive round-time and aggregation-error budget. The owner already chose benchmark-first. | Define realistic pilot workload and hardware; measure actual 10/20/30-firm quarter advancement. Set tolerances from measured performance and instructional needs. Prefer full factory reference; aggregate only if validated. | #98/#99 long horizons, #162 decision after benchmark, #118/#120/#121/#130 | [#100 answer](https://github.com/02perstack/work-in-motion-/issues/100#issuecomment-7404858908), [#162](https://github.com/02perstack/work-in-motion-/issues/162#issuecomment-7405039858), [#99 draft](https://github.com/02perstack/work-in-motion-/issues/99#issuecomment-7400659806) |
| D04 | First pilot LMS and integration standard. | Select one actual pilot (LTI 1.3 for institutional launch/grade use where required; otherwise evaluate its platform). Avoid three speculative adapters. | #145 | [#145](https://github.com/02perstack/work-in-motion-/issues/145#issuecomment-7400334014) |
| D05 | Course-specific pass/completion rules and cohort attempt policy. | Keep existing 0–2 rubric, separate unassessed, require declared mandatory cases and versioned pass criteria; show first/latest/best choice rather than silently choosing. No external accreditation. | #143/#144 | [#144](https://github.com/02perstack/work-in-motion-/issues/144#issuecomment-7400333319), [#142](https://github.com/02perstack/work-in-motion-/issues/142#issuecomment-7405491549) |
| D06 | Hosted pilot region, identity provider, budget and deployment constraints. | Establish client/pilot and cost ceiling first; minimal secure vertical slice, no premature vendor/microservice decision. LAN instructor host is already approved and is separate. | #103/#151/#152/#153 deployment | [#103 draft](https://github.com/02perstack/work-in-motion-/issues/103#issuecomment-7400662702) |
| D07 | Client retention, deletion, backup/recovery objectives, support permissions and consent. | Define data categories, retention/deletion obligations and RPO/RTO with client before real data. Two synthetic organisations and least privilege first. | #153/#152/#141 hosted data | [#153](https://github.com/02perstack/work-in-motion-/issues/153#issuecomment-7405689688), [#152](https://github.com/02perstack/work-in-motion-/issues/152#issuecomment-7405690551) |
| D08 | First additional languages and device/assistive-technology targets. | Preserve V1 keyboard/mouse claim; choose later languages and supported devices from pilot needs and verify on actual hardware. | #154, later accessibility claims | [#103 draft](https://github.com/02perstack/work-in-motion-/issues/103#issuecomment-7400662702), [#42](https://github.com/02perstack/work-in-motion-/issues/42#issuecomment-7405692194) |

D01/D02 should be explicitly resolved before affected release-policy/valuation changes. D03 is partly empirical, not a request to override the recorded benchmark decision. D04–D08 can wait until relevant delivery work. None prevents unrelated bounded V1 slices.

## C. Engineering choices — resolve inside the relevant architecture/feature, not by inventing owner approvals

| Contract | Proposed default | Related issue |
|---|---|---|
| Concurrent power/maintenance/report holds | Independent reason identity and OR composition; if overlaps unsupported, atomically refuse until support exists. Never clear unrelated hold. | #23/#109 |
| Report book and failed-verification history limits | Active safety protection independent of archive capacity; preserve unresolved records and selected evidence. | #109/#115 |
| Stable identities and event lifetime | Prefer stable source IDs and bounded selected snapshots; no permanent array indices or translated text. | #83/#115/#136 |
| Worker reassignment and failed coverage plan | Retain completed paired practice if valid, explicit reassign/cancel; atomically revalidate entire plan and no duplicated grant. | #107/#119 |
| Ghost horizons and flow boundaries | Actual paired advancement or explicit refusal/truncation; reservation-to-completion and start-to-completion separately named. | #31/#32 |
| Market missing decisions, ties and fairness | Explicit documented instructor default/wait/deadline; stable integer remainder tie rule; one commit per round. | #163/#164/#132 |
| Stars and daily challenge | Visible case-specific thresholds; missing waste unavailable; funding/unsafe shortcuts cannot be hidden; declared timezone. | #72 |
| Calibration | Separate measured input provenance, fit and holdout; declare thresholds before fit assessment. | #149 |
| Pack and attempt versioning | Immutable case identity/revision + canonical digest; preserve old opening snapshot; data-only allowlisted rules/assets. | #104/#148/#142 |
| Monetary rounding and trace | Integer cents, cumulative rounding, unique economic-event posting ID, independent operational reconciliation. | #168/#170 |

## D. Evidence gates, not owner decisions to guess

- Real Godot integration, source digest and registered suite results.
- Actual 30-firm runtime and memory on recorded hardware; compare full vs any proposed aggregate against held-out scenarios.
- Subject-expert review of fictional sector assumptions and equipment boundaries.
- Human game feel, first-session navigation, voluntary replay, art/audio recognition, accessibility and facilitator transfer.
- Exact clean Windows package, Web parity and actual browser/device tests; secure deployment penetration/authorization acceptance.
- Explicit owner approval of the exact frozen release, with matching hashes; no PR merge or publication assumed.

The six prepared architecture drafts (#97/#98/#99/#102/#103/#104) are in `cairn-registration-drafts.json`. Their coverage and required sections were checked against the recorded upstream logic. They are not registered architecture comments. Run the actual Cairn workflow with current native children and resolve applicable questions before formal task decomposition.


## Historical D02 record (superseded; retained for provenance)

| D02 | #169 says expense materials at issue; #101 keyed architecture says accrual and its reference fixture capitalises WIP/finished stock. Both cannot drive one journal without a declared boundary. | Use bounded accrual: raw → WIP → finished goods → COGS at delivery, direct attributable labour under explicit policy, linked return/scrap/rounding. Update #169 task and all dependent oracles together. Do not quietly change V1 #34 depreciation scope. | #169 and downstream financial correctness | [#101 architecture](https://github.com/02perstack/work-in-motion-/issues/101#issuecomment-7404933092), [#169 conflict](https://github.com/02perstack/work-in-motion-/issues/169#issuecomment-7405049686), [#169 oracle](https://github.com/02perstack/work-in-motion-/issues/169#issuecomment-7405608178) |
