# Work in Motion integrated implementation backlog

> **Archived 2026-12-03.** Superseded by [BACKLOG.md](../BACKLOG.md) (development work) and [V1_RELEASE_CHECKLIST.md](../V1_RELEASE_CHECKLIST.md) (person checks). Kept for history; links to files that no longer exist are left as they were.

The [design backlog](DESIGN_BACKLOG.md), [100 play experience items](PLAY_EXPERIENCE_BACKLOG.md) and [42 manufacturing operations items](MANUFACTURING_OPERATIONS_BACKLOG.md) provide the requirements and individual acceptance checks. This queue assigns every PX and MF ID to one implementation package. Reuse existing AUD systems and record evidence in the [playtest checklist](PLAYTEST_CHECKLIST.md) and release ledger (`RELEASE_LEDGER.md`, in git history).

The [50-game design review](../../Work-in-Motion-50-Game-Design-Review.md) links benchmark decisions to navigation, floor readability, planning and independent playtest checks. The [whole-chat scope audit](../../Work-in-Motion-Scope-Audit.md) adds the original approvals and later requests to the r41 evidence. The [high-fidelity manufacturing specification](../../Work-in-Motion-High-Fidelity-Manufacturing-Spec.md) defines the required product, handling, freight and layout behavior. Use the following crosswalk with the PX, MF and AUD work to avoid implementing the same behavior twice.

## Build sequence

| Package | Scope and ownership | Dependencies | Integrated evidence |
|---|---|---|---|
| 1. Receiving and inventory | MF-001–008. One ledger for receipts, locations, reservations, holds, issue and trace. | Existing materials, lots, scenario and save validation. | A short load queues, enters the dock, splits into usable, held and rejected quantities, then moves into storage and issue. Save and Ghost agree at each stage. |
| 2. Live and review | PX-001–006, 008, 010–020, 070. One contextual navigation and report pattern. Deliver the Rush Order showcase in increments while material flow advances. | Existing simulation events and presentation. Use package 1 events as they become available. | Both commitments and the next decision are easy to find. Linked results explain the outcomes and lead directly to replay. |
| 3. Build and Sandbox | PX-007, 009, 031–040. Shared editor, placement preview, belts, site checks and reusable cells. | Existing site geometry. Use package 1 locations and package 4 capabilities. | Build and undo a cell, route a handoff, detect clearance and compatibility failures and round-trip the scenario. |
| 4. Production and shipping | MF-009–022, PX-064–067. Routes, resources, subassembly, quality, maintenance, packing and carrier flow. | Package 1 item and location contracts. Package 3 exposes layout changes. | Follow two products through different routes, merge components, pack distinct loads and preserve shipment and payment outcomes. |
| 5. People, safety and continuity | MF-023–029, 037, 040, PX-041–050. Crew roles and authorities, planned cover, restricted access and incident recovery. | Packages 1 and 4 for actual material, work and asset state. | Resume permitted work after an incident without duplicate assignments or stock. Compare prevention, containment and recovery. |
| 6. Growth and general management | MF-030–036, 038–039, 041–042, PX-051–060. Capacity, people, budgets, customer commitments, improvement and commissioning. | Packages 1, 4 and 5 supply operational evidence. | Campaign origins offer distinct choices. Decisions carry through service, quality, labour, safety and cash across shifts. |
| 7. Ghost and workshops | PX-061–063, 068–069, 071–080. Named plans, event evidence, sensitivities, adoption, scenarios and transfer. | Package 2 result surfaces and sample scenarios allow early work. Integrate events as packages land. | Compare credible plans under the same disruption, explain a reversal, replay an export and verify a follow-up shift. |
| 8. Art, accessibility and sound | PX-021–030, 081–090. Shared state cues, sector art and animation, focus, display scaling, reduced motion and audio. | Package 2 UI patterns and state interfaces from the operating packages. | Trace the same work by sight, keyboard and muted play at normal and enlarged display settings. Hear and verify exact-build audio. |
| 9. Candidate acceptance | PX-091–100. Local regression and independent sessions across the exact Windows and Web exports. | Integrated candidate. Begin measuring and rehearsing on earlier slices. | Verify packaging, save/recovery, performance, parity, independent facilitator transfer and voluntary replay. |

## Original approvals and high-fidelity requirements

| Existing package | Audit and requirement IDs | First integrated proof |
|---|---|---|
| 1. Receiving and inventory | HC-17, HC-22 · HF-09, HF-26 | A truck checks in, is unloaded by assigned staff and equipment, and creates accepted and held loads with traced destinations. A short receipt survives the next shift. |
| 2. Live and Review | HC-23, HC-27–28, HC-31, HC-38 · HF-32 | Complete the visible First Shift lesson, diagnose a stoppage from its affected object, use each themed workspace and replay without losing the result. |
| 3. Build and Sandbox | HC-10–13, HC-24 · HF-19–24 | Draw a measured factory, switch units, place and move machinery, draw a loaded route, fix an access problem and undo an edit with mouse and keyboard. |
| 4. Production and shipping | HC-14–15, HC-18 · HF-01–08, HF-10–12, HF-27 | Two products use different routes and timings on shared equipment. Package a real load, handle a fit failure, then follow qualified loading and verified departure. |
| 5. People, safety and continuity | HC-03–05, HC-16, HC-19–21 · HF-13–18, HF-29 | A worker with a personal goal and defined authority raises an issue on a floor walk, takes a break in the break room, and hands over a physical task across a shift boundary. |
| 6. Growth and general management | HC-01–02, HC-06–09, HC-35 · HF-28 | Start distinct businesses, grow into a broader owner role, negotiate a customer commitment, commission capacity and compare recovery with hard-mode closure. |
| 7. Ghost and workshops | HC-33–34, HC-36–37 · HF-30 | Play two competing approaches, adopt a change, verify it on a later date and link the outcome to the role and management methods exercised. |
| 8. Art, accessibility and sound | HC-25–26, HC-29–30 · HF-25 | See who is doing what, recognise equipment and areas at normal zoom, and follow an exact-build dispatch, maintenance or crew progression event with accessible alternatives. |
| 9. Candidate acceptance | HC-32, HC-39–44 · HF-31 | Record platform and performance tests and retain independent people, facilitator, clean-machine, workplace evidence and publishing gates separately. |

Start measured geometry, the continuous calendar and revisioned production definitions on shared units and identifiers. Physical freight depends on handling and clearance. Train and compare the same operating events as each feature lands. Preserve the narrower r41 behavior for existing scenarios through versioned defaults.

## Implementation decisions

- Simulation state and event history drive the floor, inspectors and Ghost. Reports read the same state used by gameplay. Routine work is delegated where possible.
- Existing scenarios keep their behaviour with absent optional fields. Scenario import, save recovery and Ghost restore use the same state constraints. Validate older data before changing a saved state.
- Use small playable releases within the packages. Add one focused regression per new invariant and run the existing suites against each integrated slice.

## Current work

The r35 preview connects supplier arrival, bounded receiving staging, short receipt, inspection hold and the existing lot ledger. It covers part of MF-002–005 and MF-008. The Rush Order has a direct purchasing path and prominent replay as part of package 2. Automated checks cover both changes. The next package 1 slice is physical storage, putaway and picking. Product routes, packaging and carrier work follow through package 4.

r36 joins warehouse capacity, putaway, multi-rack collection, distinct packing requirements, staged carrier dispatch and a scripted safety hold in Two Loads, One Dock. The visual Warehouse editor, interactive district map, landing, title and themed information panels advance packages 2, 3 and 8. Product catalogue depth, configurable shipping and safety in the visual editor, broader management, full accessibility and external playtest remain open.

r37 adds visual Shipping and Safety setup, linked Live navigation, independent components, workpiece limits, safety zone restrictions, carrier cancellations, purchasing backup and clearer Ghost evidence. See the r37 acceptance record (`REMAINING_ACCEPTANCE_R37.md`, in git history) for each package's remaining implementation and independent checks.

r38 adds visual Orders and Receiving, supplier returns, a 30-minute coverage forecast, physical-key Build and machine inspection, and comparisons across saved Ghost plans. See the r38 acceptance record (`REMAINING_ACCEPTANCE_R38.md`, in git history).

r39 adds reusable layout files, planned preventive maintenance, a booked-cash outlook, a cash and maintenance exercise, responsive Ghost plan comparison, and visible crew walking, carry and work poses. See the r39 acceptance record (`REMAINING_ACCEPTANCE_R39.md`, in git history) for the remaining design and independent checks.

r40 adds selectable Sandbox preflight, compact setup, partial transfers with lot genealogy, and campaign funding, commissioning and upgrade cues. See the r40 acceptance record (`REMAINING_ACCEPTANCE_R40.md`, in git history).

r41 adds a visual Basics form, adjustable opening presets, one paid earlier carrier pickup and customer-promise comparisons in Shift Review. See the [r41 acceptance record](REMAINING_ACCEPTANCE_R41.md).
