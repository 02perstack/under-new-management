# WIM-REG-DELTA-001 — post-merge regression candidates

Pinned source da2bf3dc65cb887b5e354fb7f57de18da4d0ba30. Source-reviewed candidates, not executed GDScript. Extend the existing tests, not a new harness. Recheck current main and active Claude write sets before implementing. These cases deliberately do NOT repeat PR #179's cumulative return cap or PR #189's existing split collection happy path.

## R1 — Same-revision wrong-order invoice (issue #21 / HC-14, HC-15; priority high)

Source: game/sim/simulation.gd uninvoiced_shipped(), invoice_shipment(), add_shipment_invoice() lines 865–900. game/sim/inventory_policy.gd ship() lines 295–301 retains work_order and shipment on a shipped lot. The invoice guard currently sums by shipment and item revision; it does not bind the customer order to that work order or outbound line. The first call may also establish ledger_item and ordered_units from caller arguments. The check prevents double counting aggregate quantity, not allocation to the correct customer.

Existing test: tests/finance_tests.gd ship_through_ledger() and check_split_shipments() lines 148–207. The current two main orders deliberately use different revisions, and existing refusal of A1 after it was invoiced tests reuse, not wrong ownership before invoicing.

Candidate extension WIM-BOM-REF-001-OWNERSHIP:
- Start business, pause releases, create two distinct accepted orders A (job 0, customer A, guard@1, ordered 4, contract 400 source-money units) and B (job 1, customer B, guard@1, ordered 4, contract 720).
- Bind each frozen order to its own real work-order and outbound line using existing #21 release/packing interfaces. The helper currently makes a synthetic work_order from lot count; do not treat that as a customer-order identity or assume job id equals work_order id.
- Complete and ship A's single physical unit as SHIP-A. Call invoice_shipment(B.id,"SHIP-A",1,4,"guard@1") **before** any successful invoice. Expected refusal, unchanged normalized full state (including jobs, finance, ledger, traces, completion and cash).
- Correct A invoice: 100 receivable; B remains zero. Replaying A invoice or changing caller ordered quantity from 4 to 1 is refused. At due time: A collection 100, AR 0, cash +100; save/reload and rerun due minute cannot collect again. B contract value remains 720.
- If a truck carries multiple orders, allocate by frozen outbound line identity, not globally unique truck/shipment id alone. Preserve existing synthetic final remainder behaviour only where authoritative physical delivery is established; never let it become proof of an unrelated delivery.
- Corrupt serialized shipment identities, amounts or duplicate lines while reconciling simple AR totals: expect validator refusal, not merely a balanced sum. Extend tests/save_integrity_tests.gd expect_rejected() after authoritative binding implemented.

Expected arithmetic: A first unit 400/4=100; incorrect B first unit 720/4=180. Correct contract conservation only after all four actual units delivered. Independent arithmetic verified; runtime finding is source-derived, not executed.

## R2 — Hard returns-zone capacity (issues #18/#25; priority high)

Source: inventory_policy.gd zone_used() 126–136 counts actual and inbound reserved space; OFF_FLOOR excludes only consumed/shipped, so returned stock occupies space. customer_return() 311–321 checks zone kind and remaining shipped quantity, then changes sources, creates lot and logs movement without capacity preflight. return_to_supplier() 420–434 likewise changes state, location, purchase credit and movement without preflight. Existing receive() and complete() have capacity refusals. reconcile() reports over-capacity; allowing the mutation first is not a safe refusal.

Smallest regression: extend tests/warehouse_tests.gd ledger_warehouse_acceptance(), using ledger_model() and ledger_script() to produce SHIP-12 (8 shipped, 2 already returned, 6 still with customer). Configure Returns capacity 3 before the script, not by modifying a live ledger after setup. At minute 160 request 2 further units: remaining quantity allows it, available capacity only 1. Expected refusal with unchanged deep state (lot array, source counts, moves, credits, queue); no over-capacity. Request 1: accepted, used=3, returned=3, net shipped=5, reconcile empty. Next valid-quantity request 1: refuse at full capacity. Round-trip using existing JSON migration/validation and repeat.
- Full-sized independent fixture: capacity 10, existing 8, another legitimate shipment has at least 5 unreturned units. Request 5: refuse or explicit waiting with customer still holding all five; request 2: accept, used=10. No implicit partial receipt. The refusal contract is a recommended engineering choice consistent with receive()/complete(), not an invented owner approval; if existing queue design is selected, test its separate identity and no custody transition until receipt.
- Supplier path: valid held purchased lot qty=2 and remaining Returns capacity=1; return_to_supplier() must refuse before credit/state/move. If source already occupies destination, count only incremental capacity. Explicit supplier credit timing versus dispatch is an accounting contract; keep physical and financial events linked without duplicate credit.
- Do not use raw trace-history shipped sums as net physical custody. Test current physical stock, source returned totals, and historical genealogy separately.

## R3 — Split returns and credits (issues #21/#25/#169; priority high, depends on R1 and accrual tasks)

Source simulation.gd accept_customer_return() 902–915 only accepts legacy Delivered jobs with payment_due; split-shipment jobs carry shipments[] and explicitly lack payment_due (see PR #189 and save_validation.gd valid_jobs()). advance_logistics() 917–935 collects each split amount; cash_outlook.gd project() includes unpaid shipment amounts. There is no source evidence that this legacy return command reverses split invoices.

Extend WIM-INV-COST-REF-002 (5 finished units carrying 30 each; sale price 50 each) and its owner-approved accrual policy. Ship 3 units on two distinct invoice lines (one unit on A1, two on A2). Collect A1=50; A2 remains unpaid=100. Accept one unit returned against A2: approved credit reduces AR to 50, reverses revenue 50, and eligible inspected recovery restores cost 30; A1 remains paid. Then return A1 paid unit: refund 50, reverse revenue 50 and restore cost 30 only on eligible recovery. Final net customer custody 1, eligible FG=4 valued 120, net revenue=50, net COGS=30, gross profit=20, AR=50, net customer cash=0. No credit/refund on unreceived goods or duplicated return. Unrecoverable returns must not restore saleable stock; separately record the approved loss/disposition policy.

Integrate with finance_tests.gd, warehouse_tests.gd and future ledger_tests.gd; include cash forecast, period crossing, historical invoice links, refund/credit amount, physical acceptance and independent financial checks. For #169 use original carrying cost, not current PO replacement price. Until ledger tasks land, these figures are independent accrual targets, not assertions about legacy cash-only model. Do not introduce a parallel accounting engine.

## Release of these candidates

R1 and R2 are narrow source-derived defects; R3 is a confirmed missing integration slice. No tests have run locally and no claim that a proposed regression already fails in Godot is made. Claude must bind actual fixture order/work-order identities, run focused suites and full verification. Keep the three features open pending end-to-end acceptance.
