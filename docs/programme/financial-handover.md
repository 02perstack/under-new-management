# Financial implementation handover — bounded delta

Source: main `a85258381cfdb574a3cfe7f41915771c11890d26`. Read-only review of the listed issue bodies and source anchors. No execution, no new financial correctness claim. Recheck revision and active work before implementation.

## Reuse; do not rebuild

PR #214 closed #167. #135 has six native task children; #168–172 remain open. `game/sim/ledger.gd` provides `open` (L33), `migrate` (L44), `balance` (L47), `post` (L51), `post_state` (L55), `move` (L86), `post_accruals` (L119), `reconciles` (L155). It stores integer cents, event references, pending spending, and sub-cent residuals; opening migration only includes cash and receivables in the reviewed source. Existing ledger tests exercise balanced and refused posts. Reuse the owner accrual decision linked by #169.

## Implementation order and bounded contexts

| Task | Focus | Source anchors at baseline | Dependency / acceptance |
|---|---|---|---|
| #168 | Route material/direct labour to accrual inventory accounts | simulation.gd: spend L816, receive_material L993, receive_stock L1015, issue_material L1167; ledger.gd: SPEND_ACCOUNT, move | Coordinate #169's custody mapping before posting; reconcile cash and receivables in campaign, sandbox, import. |
| #169 | Physical and financial custody | inventory_policy.gd: issue L259, complete L283, ship L307, customer_return L324, receive L362, disposition L418, return_to_supplier L437, reconcile L669; item_inventory.gd: issue L55, receive L176; simulation.gd: advance_inventory_ledger L3173 | #168; reuse lot cost, no duplicate custody valuation; check WIM-INV-COST-REF-002 and WIM-FIN-REF-001 from issues. |
| #170 | Per-minute reconciliation | simulation.gd: validate_state L3384; ledger.gd: reconciles L155 | Requires #169 custody model; verify assets/liabilities/equity, cash, receivables, payables, inventory; intentional omitted posting must fail. |
| #171 | Migration | simulation.gd: migrate_state L2175 and ledger registry L3345; ledger.gd: open/migrate; save_validation.gd | Requires custody valuation and reconciliation; no duplicate migration. |
| #172 | Weekly statements | ledger.gd; game/ui/finance_surface.gd: show_cash L170 | Use authoritative reconciled journal; validate statements against one another, keyboard flow; avoid UI accounting rules. |

These are suggested engineering sequencing and read anchors, not exclusive write permission. #168–171 share ledger.gd/simulation.gd; do not run as independent concurrent writers. Coordinate #172 interface before UI work; read-only fixture work can proceed independently.

## Observed posting entry points, not a complete economic event audit

| Event | Observed baseline path | Current debit / credit |
|---|---|---|
| General spending | simulation.gd L817 | SPEND_ACCOUNT / cash (material/labour expense routing still needs #168) |
| Invoice | L857, L899 | receivables / revenue; order or order + shipment identity |
| Cash sale | L862 | cash / revenue |
| Return | L916 | revenue / receivables |
| Collection | L933, L940 | cash / receivables |
| Bridge and recovery | L1346, L1378 | cash / loans |
| Repayment | L1485 | loans / cash |
| Shift reset | L1487 | cash / equity |

Do not infer these postings are economically correct from balanced entries alone. Supplier liabilities, cost of sales, direct labour, abnormal loss, returns, migration, period boundaries and journal growth require explicit acceptance. The task references and numerical fixtures already exist; read their original comments before creating another fixture. Use `python -m harness trace`, the isolated focused suite procedure in CONTRIBUTING.md, and `python -m harness verify` for integrated evidence. No tests run here.
