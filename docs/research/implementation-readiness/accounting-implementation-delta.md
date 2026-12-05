# Accounting implementation delta — #135 / #167–172

Reviewed main: `da2bf3dc65cb887b5e354fb7f57de18da4d0ba30`. Research only; no production edits, task closure or new Cairn registration. Current issue and architecture remain authoritative.

## Approved constraints
- [Registered architecture #101](https://github.com/02perstack/work-in-motion-/issues/101#issuecomment-7404933092): one journal; integer cents; snapshot plus journal; weekly reporting; all business modes; no tax; expanded depreciation/simple interest as scoped.
- [#169](https://github.com/02perstack/work-in-motion-/issues/169): raw inventory → WIP → finished goods → COGS at declared sale/delivery boundary. Payment timing does not define profit. V1 has no depreciation.
- #167 journal foundation precedes #168 posting integration, #169 inventory valuation, #170 invariant checks, #171 migration and #172 statements. Follow actual Cairn native order and live dependencies, not this file alone.
- Use existing state/time and authoritative inventory; never add a competing operational ledger or independent week calendar.

## Selected source posting map

Paths below are under game/sim at reviewed commit. Line numbers are navigation hints; refresh function names and current write set before editing. Entries are proposed contracts, not evidence of implemented postings.

| Source entry point | Candidate debit / credit | Special consideration |
|---|---|---|
| simulation.gd start_business, start_sandbox; scenario_io.gd parse | cash / opening equity or migration opening | distinguish initial funding from loading and cloning; no new profit |
| simulation.gd buy_material, receive_material, receive_stock | prepayment / cash then raw / prepayment; or raw / AP for credit | existing prepay path must not post twice; choose policy for receipt before invoice |
| item_inventory.gd receive, schedule_delivery, check_in, return_lot; simulation.gd return_held_stock | raw/prepayment / cash or AP; inverse supported return | identify paid versus unpaid transaction and original cost; rejected receipt refund not revenue |
| inventory_policy.gd receive, issue, complete, complete_work_order | raw / settlement; WIP / raw; FG / WIP | ensure overlapping legacy and revisioned entry points post exactly once for same movement |
| simulation.gd issue_material, advance_supply_and_costs | WIP / raw; attributable direct labour WIP / cash | distinguish direct cost from idle/indirect expense; half-up accumulated cents at defined boundary |
| inventory_policy.gd ship; simulation.gd deliver_order, add_shipment_invoice | AR or cash / revenue; COGS / FG | post only at declared sale/delivery; bind actual outbound line to correct customer order; invoice amount separate from carrying cost |
| simulation.gd advance_logistics | cash / AR | no revenue on collection; retry/split safe |
| inventory_policy.gd customer_return, return_to_supplier; simulation.gd accept_customer_return | reverse revenue against AR/refund liability or cash; eligible FG / COGS; AP or refund receivable / inventory for supplier return | linked original cost, approval/inspection, zone capacity, no double credit; see R1–R3 |
| simulation.gd scrap_held_stock | approved loss expense / relevant inventory | no asset recovery for unusable returns; explicit policy required for abnormal versus normal loss |
| simulation.gd request_bridge_funding, agree_recovery_plan | cash / debt or equity under actual funding terms | identify loan versus equity; principal repayment not expense |
| simulation.gd fund_expansion, install_fixture, upgrade_equipment, place, dismantle_station, apply_layout_history | equipment / cash for capitalized eligible purchase; disposal reverses carrying cost and records difference | classify each event by existing economic meaning; history/undo must not double-post; not all layout spends are assets |
| simulation.gd start_preventive_service, buy_spare, train, improve_changeover, advance_supply_and_costs | expense or relevant asset / cash | separate stockable spares from consumed parts; no guessed capitalization |
| simulation.gd spend, next_business_shift | spend becomes event-specific posting boundary; next shift copies balances without posting | search all callers and direct cash assignments; cash derived from journal, not independent write path |

This is a selected source review, not an exhaustive whole-repository call graph. In particular audit every other module calling spend, cash assignments, scenario/experiment clones, reversal/undo, equipment and asset records before declaring #168 complete.

## Fixture and evidence

Use `WIM-FIN-WEEK-002` in fixture-catalog.json; it extends existing WIM-FIN-REF-001 without modifying that source. It specifies 12 balanced events over two weekly periods, two possible migration snapshots, and four proposed refusal classifications. The checker independently reconciles each trial balance, assets/liabilities/equity, profit and operating/investing/financing cash changes. It is not a Godot journal, and its refusal classifications are reference logic only, not assertions about the production API.

In an actual checkout:
```powershell
$ref = "origin/research/implementation-readiness-2026-12-04"
$path = "docs/research/implementation-readiness"
git show "${ref}:$path/context.mjs" | node --input-type=module - 169 --live
git show "${ref}:$path/reference-check.mjs" | node --input-type=module - --fixture WIM-FIN-WEEK-002 --detail
```

## Implementation acceptance sequence
1. #167: integer minor units; balanced known-account posting; stable event reference; atomic refusal; immutable historical records or explicit reversals; register the ledger suite and completion marker.
2. #168: map each economic event to a single posting; preserve operational outcomes across all modes; aggregate fractional wage cents with documented half-up boundary; no raw cash mutations remaining outside canonical derived synchronization/migration.
3. #169: reconcile quantity and valuation independently at each custody boundary; include concurrent revisions and partial outputs/returns; choose explicit legacy valuation rules and supported allocation/rounding policy.
4. #170: prove trial balance, accounting equation and derived cash; intentionally omit or duplicate posting in scratch tests and verify detection; include AR/AP and stock reconciliation, not just balance equality.
5. #171: format-4→5 if still applicable; same opening cash and balances, preserve current work and debt, idempotent migration, clean profile/recovery, all modes and Ghost clone isolation. Reconstruct known value; unknown historical cost requires documented migration decision/diagnostic. Do not replay historic revenue into first new week.
6. #172: read-only weekly P&L, balance sheet and cash-flow projection from ledger using current calendar. Assert collection at boundary is not revenue, earlier week's figures remain stable, zero-activity week carries balances, and keyboard operation. Interest cash classification is assumed operating only for this educational fixture, not a general policy approval.

External orientation: [IAS 2 inventory overview](https://www.ifrs.org/issued-standards/list-of-standards/ias-2-inventories/) and [IAS 7 cash flow overview](https://www.ifrs.org/issued-standards/list-of-standards/ias-7-statement-of-cash-flows/). These are background references, not a claim of IFRS compliance; project scope and owner policy govern.

Unresolved engineering choices: receiving settlement and GRNI/prepayment boundaries, normal/abnormal scrap, direct-cost allocation, legacy missing valuation, reversal identity, and exact debt/asset classification for particular operations. No implied owner approval of these proposals.
