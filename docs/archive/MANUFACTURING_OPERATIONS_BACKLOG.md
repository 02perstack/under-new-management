# Work in Motion manufacturing operations backlog

> **Archived 2026-12-03.** Superseded by [BACKLOG.md](../BACKLOG.md) (development work) and [V1_RELEASE_CHECKLIST.md](../V1_RELEASE_CHECKLIST.md) (person checks). Kept for history; links to files that no longer exist are left as they were.

Baseline: r34. The biggest gap is physical flow outside the three core workstations. A purchase becomes usable stock when its timer expires. A finished job can progress to dispatch on a timed rule. The factory can display storage and handoff zones, but their capacities and inventory do not drive putaway and picking. The next simulation layer should make those transitions real work that a manager can see, delegate and improve.

Read this alongside the [design backlog](DESIGN_BACKLOG.md) and [play experience backlog](PLAY_EXPERIENCE_BACKLOG.md). The MF entries refine the existing work. Implement them using the same placement, inventory, lot, event, crew and reporting systems. Keep all entries open pending their acceptance checks.

## What r34 represents

| Area | r34 baseline | Main gap |
|---|---|---|
| Inbound | Three inventory categories, timed supplier lots and purchase costs, receipt records, lot allocation and hold | Purchase-order lines, partial or rejected receipts, dock work, incoming inspection gates and putaway |
| Storage | Configurable receiving and dispatch points, painted storage and handoff tiles, aisles and station buffers | Stock at a named physical location, finite staging and racks, reservations, pick and replenishment tasks, physical quarantine |
| Production | Limited product bills of materials, configurable routes through Cutting/Assembly/Inspection, tooling and timed handoffs | Arbitrary part and operation definitions, approved substitutes and alternatives, component jobs that can run in parallel and merge |
| Outbound | Ready to dispatch, internal transfer, transit, delivery, customer returns and collections | Packing, load dimensions and constraints, shipping docks, scheduled carriers, partial shipments and customer receiving exceptions |
| Safety and reliability | Clearance and traffic estimates, stop-work, timed incident absences and outages, handover, wear, maintenance and spares | Hazard sources and controls, separation of vehicles and pedestrians, near-miss investigation, controlled restart, resource-based maintenance |
| Management | Qualified coverage, delegation, purchasing authority, bid/terms, commissioning and shift reports | Cross-department staffing, integrated capacity and working capital, performance by loss reason, supplier and carrier decisions, continuity and risk management |

The model findings are grounded in [receive, dispatch and lot logic](../../game/sim/simulation.gd), [scenario validation](../../game/sim/scenario_io.gd), [catalogue and bills of materials](../../game/sim/product_catalog.gd), [zones](../../game/sim/planner_zones.gd) and [scenario events](../../game/sim/scenario_timeline.gd).

## 1. Suppliers, receiving and inventory

Shared work: AUD-03/06/07/09/11, PX-005/034/037/040/057. Receipt, inspection and putaway are separate activities when the product or supplier calls for them. Support simple direct receipts in small shops too. [Oracle Receiving receipt routes](https://docs.oracle.com/en/cloud/saas/supply-chain-and-manufacturing/26d/famli/receipt-routing.html)

| ID | Add to the simulation | Manager decision and acceptance |
|---|---|---|
| MF-001 | Item master with raw materials, purchased parts, subassemblies, consumables, packaging, finished goods and spares. Track revision, unit of measure, lot or serial policy and load characteristics. | Two lookalike parts with different revisions cannot fill the same requirement unless an approved substitution exists. Cases, pieces and lengths reconcile to their defined units. |
| MF-002 | Purchase-order lines, promised quantities, delivery windows, suppliers and expected receipts. Include partial, short, wrong, damaged or early shipments. | Order 100, receive 70, hold 10 of those, and see 60 usable, 10 held and 30 still outstanding. The supplier decision links to the affected jobs and cash. |
| MF-003 | Dock appointments, unloading, receiving checks, staffing and bounded inbound staging. Add fast receiving for simple sites. | Two trucks arrive together while the dock is busy. Reschedule a truck or move a qualified worker and see the change in dock dwell and usable-stock arrival. |
| MF-004 | Incoming inspection, conditional receipt, quarantine, disposition and supplier returns or credit. | A receipt requiring inspection cannot be picked before release. Split accepted and rejected quantities and keep both attached to the supplier lot. |
| MF-005 | Physical storage and holding zones with capacity and load compatibility. Include raw stock, kitting, work in process, quarantine, finished goods, returns, scrap and outbound staging. | Quarantine, production buffers and finished goods take different locations. When one fills, work queues and the floor highlights the specific location. |
| MF-006 | Putaway, picking, kit assembly, line-side replenishment and stock reservation. Support FIFO or expiry-based selection when relevant. | A part present in the warehouse still takes time to reach the machine. Reserving a kit prevents double allocation. The player can choose the stock position and see travel change. |
| MF-007 | Shortage forecasting, reorder settings, alternate suppliers and approved parts, stock discrepancy and cycle counting. | A late supply or inaccurate count makes the affected order visible. Choose between expediting, substitution, adjusting the plan or accepting a later promise. |
| MF-008 | Traceable split, merge, return and transfer movements across bins, work orders and loads. | Trace a suspect lot forward to stock, work in process and customer shipments. Trace a customer return backward to its materials, route and shipment. Quantities reconcile after save, reload and Ghost replay. |

The trace should record the actual receipt, movement, transformation, packing and shipping events. A manager should be able to answer who moved what, when and where from the same history. [GS1 Global Traceability Standard](https://ref.gs1.org/standards/global-traceability/2.0.0/)

## 2. Process routing, equipment and quality

Shared work: AUD-02/03/06/07/09/11, PX-022/023/031/034/064–067/073–077. Define the bill of materials and the work instructions independently. A bill lists what a product needs. A route says what happens, in which order, on what equipment and with which qualifications. A component can have its own bill and route. [Oracle manufacturing work definitions](https://docs.oracle.com/en/cloud/saas/supply-chain-and-manufacturing/25d/faumf/overview-of-work-definitions.html)

| ID | Add to the simulation | Manager decision and acceptance |
|---|---|---|
| MF-009 | Revisioned bills of materials with purchased and made parts, issue by operation, expected yield and approved substitutions. | Changing a revision applies to eligible future work orders. In-flight jobs retain their controlled definition. Missing hardware blocks the operation that needs it. |
| MF-010 | Named operations with predecessors, alternate sequences, repeated operations, optional checks and a defined rework route. | Author two products that visit stations in different sequences. Add an intermediate test and see a failure route back to the right operation. |
| MF-011 | Independently scheduled subassemblies, transfer batches and an assembly merge that consumes components. | Make frames and controls in parallel, stage them separately and merge them only when both are available. A shortage identifies the specific component and next operation. |
| MF-012 | Equipment capability by dimensions, mass, fixture, tool, tolerance class, operator qualification and batch range. | A long frame cannot enter a small cutter or packing line. An eligible machine or alternate route is offered with the changed cost and ETA. |
| MF-013 | Sequence-dependent changeovers, shared tooling, first-piece approval, queue time and outsourced steps. | Compare grouping similar jobs with protecting due dates. An outside process has its own send/return status and lead time. |
| MF-014 | Capacity-aware scheduling across machines, people, tooling, components, docks and packing. Surface release limits, dispatch priorities and assignment separately. | Changing one policy affects only its intended decision. A planner can tell whether the capacity problem is a shift, resource or material dependency. |
| MF-015 | In-process and final inspection gates, sampling, calibration status, nonconformance, rework, scrap and customer containment. | Follow a failed test to affected stock and orders. Authorised disposition preserves genealogy and records the cost and capacity used. |
| MF-016 | Maintenance work orders, planned downtime, technician and spare availability, repair completion and verified restart. | Compare planned service with waiting for a breakdown using the same orders. A stopped asset remains unavailable until the scenario's restart checks pass. |

## 3. Pack, stage, ship and deliver

Shared work: AUD-03/04/06/07/09/10, PX-005/034/037/038/057/063. Use the same physical dimensions, inventory and handling rules from receiving through dispatch.

| ID | Add to the simulation | Manager decision and acceptance |
|---|---|---|
| MF-017 | Packaging specifications for carton, tote, pallet and custom crate, with dimensions, weight, materials, protection, stackability and pack quantity. | A small bracket can go through the carton line. A heavy pump skid requires an appropriate crate and lifting equipment. Missing packaging blocks the right shipment. |
| MF-018 | Packing stations with realistic capability, capacity, staff and consumables. Include inspection, label verification, repack and packaging shortages as scenarios. | Choose a compatible packing route and see its timing. An incorrect label holds the affected load without losing its contents or source lots. |
| MF-019 | Finished-goods picking, order consolidation, outbound staging and load building. | Two orders can share an allowed shipment. A full staging area blocks release from packing and creates a visible decision about space or pickup. |
| MF-020 | Carrier schedules, cutoff, dock and vehicle capacity, missed pickup, split shipments, expedites and proof of delivery. | A missed carrier slot changes customer ETA, freight cost and the promise outcome. Compare holding, partial shipping and booking an alternative. |
| MF-021 | Damage, refusal, wrong-address or wrong-order exceptions, returns inspection, warranty replacement and credit. | Tie a return to the customer and shipped load. Route it to inspection and authorised disposition, then reconcile replacement, credit and freight. |
| MF-022 | Distinguish produced, packed, staged, loaded, shipped, delivered and paid. Add on-time-in-full and customer-specific terms. | Five of ten units arriving on time shows a partial delivery. Production, service and collections remain independently measurable. |

## 4. Safety, facilities and disruption response

Shared work: AUD-02/03/06/07/08/11, PX-004/027/038/040/047/064/076/093. Model how managers recognise hazards, listen to workers, stop or isolate affected work, introduce controls and verify recovery. Safety mechanics are illustrative. Any use with an actual site requires competent local review and validated site data. [OSHA warehousing hazards](https://www.osha.gov/warehousing) · [OSHA hazard identification](https://www.osha.gov/safety-management/hazard-identification) · [OSHA hierarchy of controls](https://www.osha.gov/safety-management/hazard-prevention)

| ID | Add to the simulation | Manager decision and acceptance |
|---|---|---|
| MF-023 | Pedestrian, cart and powered-vehicle paths with separate access, vehicle turning space, blind crossings and dock interaction. | A congested crossing is visible before an incident. Separate paths or change traffic timing and compare exposure, travel and service under identical demand. |
| MF-024 | Marked emergency egress, temporary obstructions, access around equipment, working envelopes, housekeeping and load stability. | A misplaced pallet or moved machine produces a named preflight warning and can trigger a stop. Relocating it clears the relevant condition. |
| MF-025 | Work-area hazards and controls for lifting and repetition, noise or dust, spills, hot work, machine guarding and stored energy. Use sector-appropriate examples. | A player identifies what is exposed and can choose a design or workflow control. Measure the simulated change without labelling the result as an engineering or compliance assessment. |
| MF-026 | Worker hazard reports, near misses, stop-work authority and role-based escalation. | A worker raises a concern. Affected activity pauses while safe work continues. Reports remain visible and carry no reporting penalty. |
| MF-027 | Scriptable injuries or absences, equipment failure, utility loss and emergency response. Track response, staffing, area restriction and production recovery. | Author an incident with an explicit trigger or time, affected area, qualified cover and recovery conditions. Replay it in Ghost with the same starting event. |
| MF-028 | Incident investigation, corrective action, restart authorisation and later verification. | Assign an owner and an evidence check. A stopped zone stays stopped until its conditions are met. The next shift can verify that the correction held. |
| MF-029 | Layout-linked utilities, infrastructure and waste routes where relevant. | A power, compressed air or extraction outage takes only the affected assets offline. Waste staging consumes space and safe disposal changes cost. |

## 5. General manager and operations manager decisions

Shared work: AUD-04/07/09/10/11, PX-008/016/041–060/070–080.

| ID | Add to the simulation | Manager decision and acceptance |
|---|---|---|
| MF-030 | Plan demand, promised dates, production and staffing together. Include day-to-day schedule changes, shift overlap, overtime, absences and contractors. | Compare overtime, outsourcing, moving work between shifts or renegotiating a date. Show cost, qualified coverage and the consequences for other orders. |
| MF-031 | Run a short daily management meeting with exceptions, owners, due dates and handovers. Delegate routine responses inside agreed limits. | The GM sees the few decisions requiring intervention. The operations manager can trace each owned action to a job or floor condition and review it next shift. |
| MF-032 | Review the economics of material, yield, labour, freight, downtime and inventory tied up in cash. | A profitable-looking order can strain cash or consume a scarce resource. Explain the change in margin, receipts and capacity with the same shift ledger. |
| MF-033 | Balance safety, quality, delivery, cost and people. Add throughput, queue time, first-pass yield, schedule attainment and losses by reason. | An improvement in machine utilisation that creates excess inventory or misses more promises appears clearly in the balanced review. |
| MF-034 | Supplier and carrier performance, alternate sourcing, capacity contracts and disruption plans. | Compare a cheap unreliable supplier with a dependable alternative under the same demand. Use observed lead time, quality, cash and service. |
| MF-035 | Product introduction and engineering change, ramp-up, capex and verified commissioning. | Approve a revision or machine investment with training, qualification, transition stock and readiness gates. Review whether the planned benefit materialised. |
| MF-036 | Sector-specific scenarios built on shared rules. Include traceability, supplier quality, safety, waste and maintenance themes as appropriate. | Run one fabrication case, one electrical assembly case and one heavy-equipment case. Their flow differs because parts, processes and loads differ. The shared model and editor run all three. |
| MF-037 | Labour planning across operators, material handlers, quality staff, maintenance and supervisors. Include onboarding, restricted duties, fatigue and retention. | A surge plan stays within qualified coverage and available hours. The next shift can see the consequences of repeated overtime or a neglected training gap. |
| MF-038 | Site budget and capital allocation across labour, inventory, maintenance, equipment and facilities. Distinguish operating expense, capital spending and cash. | Compare repair, replacement, leasing or a second shift. Explain which promise or capability the spend protects and when its costs hit. |
| MF-039 | Supplier qualification, engineering and quality approval of deviations, customer complaints and a scoped recall drill. | Isolate affected inventory and shipments, name the decision owner and reconcile unaffected product so work can resume where appropriate. |
| MF-040 | Business continuity during a systems outage, utilities disruption, transport disruption or loss of a key supplier. | Compare manual fallback, shifting work or controlled shutdown. Recover with the same quantities, authorisations and customer commitments intact. |
| MF-041 | Resource and environmental trade-offs for energy, water, waste, yield, storage and outsourced processes where relevant. | A lower-scrap route reduces simulated waste and changes cost, time or resource use. Document the assumptions and surface exceptions. |
| MF-042 | Continuous improvement across departments. Record the baseline, experiment, change owner, adoption and later review of standard work. | Verify a local improvement against the whole system and check that the gains persist over a later shift without new safety, quality or service problems. |

## Build sequence and first playable case

1. **Make physical flow authoritative.** Build the item and lot ledger, locations and bounded staging, inbound receipt and inspection, putaway/pick and outbound load states first. Keep a single quantity and location for each portion of stock. Existing r34 scenarios should load with compatible defaults.
2. **Make the layout and route matter.** Add equipment and package capabilities, component jobs, alternate routes, and shared handling resources. Connect movements to existing belts, aisles and floor tracking. Show warnings and access controls as soon as those movements are modelled.
3. **Make management visible.** Give the GM the exceptional choices and let the crew execute approved work. Extend Ghost and Review with linked events and before/after service, safety exposure, labour and cash.

Use **Two Loads, One Dock** as the first integrated case. A delivery brings sheet stock, electrical components and the wrong quantity of a critical part. One lot awaits inspection. Small brackets can ship in cartons. A heavy skid needs a crate, an available lifting resource and a different loading slot. A pedestrian near miss closes a crossing used by both flows. Compare two credible plans, such as resequencing and moving staging versus rearranging appointments and delegating an alternate supply or freight plan.

The case passes when the player can follow both loads on the floor, identify why each stopped, act on a safe alternative, explain which customer promises survived, and replay with the same disruptions. A save during quarantine or outbound staging must preserve location, inventory and authorisation. Verify a human player can make the first decision and explain the result using the game alone.
