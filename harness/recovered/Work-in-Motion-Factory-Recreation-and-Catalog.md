# Work in Motion · Factory recreation and catalog design

## The answer today

A worker could recreate the rough arrangement of a small shop in r41. They could name equipment, place it on a grid, change some footprints and cycle times, add stock racks, mark aisle rules and run sample orders. Most workers could not recreate their own station in enough detail for its work, routes and constraints to feel familiar.

r41 has three machine behaviours, Cutting, Assembly and Inspection, across three campaign sectors. The stock model has three generic material types. The campaign names nine products and offers five product modules. A workplace import accepts a floor up to 24×24 tiles, 3–32 machines, 1–6 custom workers, and 1–64 opening customer orders. Scenario routes have up to eight steps and can only inspect at the end. Machine fit uses one length and one mass limit. The art includes three machine silhouettes in three tiers, baked into isometric sprites. Adding a label for a press brake does not give it the geometry, tool changes or bending rules of a brake.

Define three kinds of fidelity so a player understands what they have built.

| Fidelity | What a player can recreate | Evidence required |
|---|---|---|
| **Recognisable** | Their building, station, tooling, access points, parts, pallets and people at the right locations. | Scaled drawing or measured dimensions, editable generic models and an owner who recognises the result. |
| **Operationally representative** | The way a part actually moves, waits, changes shape, gets inspected and ships, including who does the work and when. | A work definition, resource and shift calendars, a traceable baseline and observed case outcomes. |
| **Calibrated for a specific decision** | A bounded question such as whether moving a rack improves the second shift or a bigger dock can protect a particular cutoff. | Measured inputs, checks against held-out shifts, documented error and uncertainty, and a site reviewer. The operating and safety assumptions need to match the intended use. |

This is a game and a practical workplace trainer. The built-in catalog should cover common discrete manufacturing well and let a player extend it. The same layout can be calibrated later for a specific decision using measured observations. [NIST manufacturing digital twins](https://www.nist.gov/programs-projects/digital-twins-advanced-manufacturing) · [NIST discrete manufacturing simulation](https://www.nist.gov/services-resources/software/simprocesd)

## Catalog size I would build

These are proposed counts for the three current sectors. Each template must be placeable or authorable, have at least one genuine use and change a decision where appropriate. Counts describe the shipped library, not how many objects a factory can place.

| Catalog | First playable slice | Complete first catalog | What counts |
|---|---:|---:|---|
| Work areas | 15 | **12 categories, 30 templates** | A purpose with geometry, access, activity and capacity. Themed variants share the same rules. |
| Machines and process stations | 12 | **8 categories, 24 templates** | A distinct machine or bench with different capability, routing, setup, occupancy or qualification. Includes the three current generic roles as equivalents, so this is roughly 21 more meaningful choices. |
| Handling and support equipment | 12 | **6 categories, 24 templates** | Vehicles, material handling, storage, packaging, fixtures, utilities and safety assets. Portable gauges and fixture tools belong here, while dedicated inspection machines are process stations. |
| Parts and supplies | 30 | **8 classes, 64 sample records** | Stock, bought parts, components, assemblies and supplies. Players can define or import their own. |
| Finished products | 9 | **6 families, 24 sample recipes** | Products with different bills of material, routings or handling and shipping requirements. |
| Complete reference factories | 1 | **3 full examples** | One each for metal fabrication, electrical assembly and heavy equipment. Each includes a continuing calendar, workforce and at least one useful experiment. |

Release one complete path before expanding across the three sites. The recommended first path is a fabricator making **a guard bracket, a panel and a pump frame**. The small bracket and heavy frame force different equipment, route, packing and carrier decisions. Add an electrical cabinet cell and a heavy skid build once the same shared systems work. Treat process manufacturing, advanced electronics, plastics and regulated workflows as later extensions when their operating rules warrant them.

### 12 work-area categories · 30 templates

| Category | Templates | Why it exists |
|---|---|---|
| Yard and vehicle entry | Gatehouse, truck waiting lane, manoeuvring yard | Check-in, queueing, vehicle approach and route compatibility. |
| Docks | Inbound dock, outbound dock, shared dock | Appointment, bay occupancy, staffing and physical transfer. |
| Receiving and quality holds | Receiving check area, quarantine area, returns area | Receipt counts, release, rejection, segregation and disposition. |
| Storage | Raw material store, component store, finished-goods store | Capacity, compatibility, access and inventory location. |
| Production flow | Production cell, line-side supply, work-in-progress buffer, kitting area | Work sequence, replenishment, batching and blocked outputs. |
| Quality and rework | Inspection lab, rework area | Measurement, sign-off and repair loops. |
| Packing and dispatch | Packing area, outbound staging lane | Pack identity, supplies, staging and pickup eligibility. |
| Maintenance and utilities | Toolroom, maintenance bay | Service access, tooling and utility points. |
| People and welfare | Staff entrance and time clock, locker room, break room | Staff arrivals, changeover of crews, and breaks that happen in the room. |
| Offices and collaboration | Planning office, supervisor briefing and training area | Work that is actually done at a desk, briefing or training point. |
| Access and separation | Pedestrian route and crossing, vehicle lane and controlled crossing | Distinct route permissions and traffic effects. |
| Waste | Scrap and waste holding area | Capacity, segregation, collection and operating cost. |

Walls, columns, doors, roller shutters, windows, fire exits, floor levels, stairs and utility points are site geometry and infrastructure. They should remain editable in any work area. Toilets, first aid points, charging bays, cleanroom changing rooms and outdoor buffers can be variants or later functional templates as the scope requires. A zone may carry more than one attribute, such as forklift access and controlled quality storage, without two objects claiming the same physical space.

### 8 machine categories · 24 templates

| Category | Three starting templates | The difference a player should feel |
|---|---|---|
| Stock preparation and cutting | Horizontal band saw, sheet laser cutter, panel saw | Bar versus sheet versus panels, infeed length, nesting or cut plan, and offcut handling. |
| Forming | Press brake, punch press, roll former | Tooling, material or shape limits, feed orientation and different batch/changeover economics. |
| Machining | Vertical CNC mill, CNC lathe, drill/tap station | Axis or diameter/length limits, chuck or fixture, tool changes and different access. |
| Joining | Manual weld booth, spot-weld station, robotic weld cell | Labour, guarding, extraction, fixtures and throughput that scale differently. |
| Surface prep and finishing | Deburr station, parts washer, powder-coat booth with curing workflow | Handling, cleanup, batch wait and curing, with a visible destination for drying or cure. |
| Mechanical assembly | Manual assembly bench, torque-tool station, press-fit station | Operator skills, fixture and tool availability, setup, torque or force checks and rework. |
| Electrical assembly | Wire cut/strip/crimp machine, ESD assembly bench, connector insertion fixture station | Cable size, tooling, configuration, assembly evidence and different workpiece scales. |
| Inspection and test | Gauging bench, coordinate measuring machine, electrical test station | Fit, measurement envelope, fixtures, instrument readiness and release. |

The first 12 should be the band saw, sheet laser, press brake, CNC mill, CNC lathe, manual weld booth, deburr station, manual assembly bench, wire preparation machine, ESD bench, gauging bench and electrical test station. The CMM and heavy-equipment routes can follow with the lifting and metrology model. A fictional generic model is the default. Use manufacturer drawings as references and let site authors supply measured dimensions or their own permitted asset data. [Haas installation and layout reference](https://haascnc.com/pre-install-guide/vf-2) · [TRUMPF press-brake operator material](https://www.trumpf.com/filestorage/TRUMPF_US/Product_Brochures_and_publications/TRUMPF-US-Training-Catalog.pdf) · [Mitutoyo CMM capabilities](https://www.mitutoyo.com/products/coordinate-measuring-machines/standard-coordinate-measuring-machines/crysta-apex/) · [IPC assembly-process checklist](https://www.ipc.org/media/8964/download)

### 6 handling and support categories · 24 templates

| Category | Four starting templates |
|---|---|
| Mobile handling | Hand cart, pallet jack, counterbalance forklift, reach truck. |
| Fixed transport and lift | Belt conveyor, roller conveyor, overhead crane or hoist, tugger train. |
| Storage equipment | Bin shelf, pallet rack, cantilever rack, floor staging position. |
| Packing and freight equipment | Packing bench, pallet wrapper, weigh-and-label station, trailer or box truck. |
| Tooling and test aids | Workholding fixture, tool cabinet, portable gauge kit, reusable lifting or transport frame. |
| Utilities and site protection | Power or air service point, extraction unit, dock leveller and restraint assembly, barriers or crossing gate. |

A pallet, tote, carton, crate and skid are handling units or consumable stock, and the fork, rack, truck and wrapper are equipment. Use a common handling interface, with different turning, height, clearance, load dimensions, compatibility and qualifications. The geometry that matters is often the **loaded** vehicle and its approach, not just its parked footprint. [Toyota forklift aisle factors](https://www.toyotaforklift.com/resource-library/blog/warehousing-operations/calculating-forklift-aisle-width-minimums) · [OSHA warehousing hazards](https://www.osha.gov/warehousing/hazards-solutions)

### 8 item classes · 64 example records

Use eight representative records per class across the three starter sectors. These are item definitions, separate from actual counted stock and physical instances.

1. **Raw stock** — sheet, tube, bar, extrusion, wire and blanks.
2. **Purchased standard parts** — fasteners, bearings, seals and hardware.
3. **Purchased electrical parts** — connectors, terminals, relays, sensors and drives.
4. **Manufactured components** — cut blanks, formed brackets, machined mounts and cut cables.
5. **Subassemblies and kits** — frames, wire harnesses, enclosure kits and test-ready modules.
6. **Process consumables** — weld wire, adhesives, finishing materials and filters.
7. **Packaging and returnables** — cartons, pallets, skids, crates, totes and protective material.
8. **Spares and replaceables** — service parts, inserts, tips, probe consumables and forklift parts.

Treat work in progress, stock on hold, scrap, rework and returns as **states and dispositions of real item or lot records**. Use separate item definitions for material genuinely recovered or sold as scrap. Store unit of measure, revision and effectivity, supplier and substitute approvals, shape, dimensions, mass, pack quantity, storage needs, serial or lot policy and source. A released job keeps its approved revision when future work changes. The BOM is what it consumes. The route is what happens to it, at which steps and with which people, tools, machines and outputs. [Oracle manufacturing work definitions](https://docs.oracle.com/en/cloud/saas/supply-chain-and-manufacturing/25c/faumf/overview-of-work-definitions.html) · [Oracle item changes and substitutes](https://docs.oracle.com/en/cloud/saas/supply-chain-and-manufacturing/26b/faumf/how-you-process-item-structure-changes-to-work-definitions.html)

### 6 finished-product families · 24 examples

Use four recipes per family. Each one should earn its place through a distinct constraint.

| Family | Four starting examples |
|---|---|
| Sheet-metal parts and enclosures | Guard bracket, formed cover, wall enclosure, access panel. |
| Machined parts | Bearing mount, shaft collar, adapter plate, spacer block. |
| Fabricated frames and guards | Welded guard, equipment stand, access frame, pump support frame. |
| Electrical assemblies | Sensor harness, terminal module, control panel, junction cabinet. |
| Mechanical assemblies | Drive mount, roller assembly, actuator bracket assembly, bearing housing assembly. |
| Integrated equipment | Pump skid, packaged conveyor module, fan module, service fixture unit. |

A generic “large version” is worthwhile when it changes the machine, fixture, storage position, truck, batch size or work sequence. Let players name and author finished products outside these families. Later process manufacturing needs ingredients, batch formulas, yield, waste and co-products. Its workflow should be added explicitly when that sector comes into scope. [Oracle process work definitions](https://docs.oracle.com/en/cloud/saas/supply-chain-and-manufacturing/26b/faumf/create-a-work-definition-for-process-manufacturing-that-includes-a-formula.html)

## How close should each machine look and behave?

Build **one reusable definition per equipment type**. It supplies an isometric asset, an accurately scaled top view, placement and approach geometry, capabilities and the states that drive animation. A particular machine in a factory can override dimensions, name, door side, cycle times and options. A 3D model alone cannot change simulation behaviour.

| Record | What to model |
|---|---|
| Physical size | Width, depth, height, base, anchor and orientation. Keep the body separate from operating and service envelopes. |
| Dynamic space | Door or guard swing, part infeed/outfeed, long stock overhang, operator stance, maintenance access, reach and turning envelope. |
| Interfaces | Separate staff, material input/output, service, control and utility points. If the machine sits in a cell, expose the cell's connection points too. |
| Capability | Supported operations, workpiece length/width/height and mass, material or process limits, tool/fixture, accuracy requirement where applicable, batch capacity and setup. |
| Resources and calendar | Attended or authorised unattended phases, people and qualifications, tooling, consumables and utilities. Distinguish setup, cycle, load/unload, changeover, waiting, interruption and service time. |
| Visual states | Recognisable silhouette and service side. Show idle, loading, working, output blocked, held, servicing and commissioned states. Animate a true event in the work record. |
| Data and validation | Default, measured or estimated values and source, date and revision. Capacity and clearance checks use the same geometry that the player sees. Identify what has not yet been verified. |

For a vertical mill, show an enclosure with a loading door, pendant and chip bin. The floor plan exposes different loading and service zones. The model checks workpiece size and fixture, reserves the relevant worker for setup and records when the part was loaded, processed and moved. For a press brake, use a wider machine face with front support and long-sheet handling space. A long part may fit the tool but lack the space to turn into the cell. For a CMM, use a metrology envelope and a queue with distinct release status. For a robotic cell, use working reach, load and the configured protected area. Avoid treating a power rating, one mass limit or one “speed” number as the entire machine. [Haas mill and loader layout](https://www.haascnc.com/content/dam/haascnc/pdp_feed/mld/vf-2_ss_apl_mld_11_2024.pdf) · [Universal Robots payload and working area](https://www.universal-robots.com/pl/developer/hardware-and-motion/robot-motion-payload-and-working-area/) · [Mitutoyo CMM capabilities](https://www.mitutoyo.com/products/coordinate-measuring-machines/standard-coordinate-measuring-machines/crysta-apex/)

Use detailed source art and simplified rendered views as needed. At close zoom the player can see the pendant, fixture or open bay door. At overview zoom keep the shape, operating state and access points readable. Visual detail, simulation detail and shop size need separate performance budgets. Reuse art components, batch static props, keep geometry and inspection caches current, and reserve animation for relevant work. Validate large-floor behaviour before increasing the size limits.

## What the recreate-my-shop workflow is missing

1. **Start from dimensions.** Import a PNG or PDF-derived plan as an underlay, calibrate it against a known distance, and trace walls, posts, doors and boundaries. Offer metric or imperial entry and dimension labels. Use grid snap in play, fine snap and numeric coordinates in planner mode. Add DXF or CAD exchange after the measured underlay workflow works.
2. **Model the actual building.** Put staff entries, break room, desks, lockers, staging, truck yard, emergency routes and shared utilities on the same plan. Add height and rack levels where they affect a decision. Start with ground floor and exterior yard before adding general multilevel routing.
3. **Make the layout editable by hand.** Drag, rotate, draw, paint, multi-select, move a whole cell and undo. Switch between a dimensioned top view, the isometric view and a route overlay with the same selected asset and camera context.
4. **Build a custom template.** Pick the closest machine and resize it. Move its ports, select its functions, set workpiece and tool limits, add a reference photo or permitted visual, preview access, and save it to the user's library. A custom proxy should be labelled as such until its geometry and operation are verified.
5. **Import more than an image.** Preview a spreadsheet of item IDs, BOMs, routes, equipment, coordinates, durations and shift calendars. Map columns and units, flag errors and duplicates, preview the consequences and apply atomically. Keep data local by default and support an anonymised export for training.
6. **Match movement to work.** Workers go to the machine, rack, office or break room their task requires. Forklifts, carts and trucks move physical loads. Store inventory, WIP, finished goods and holds where they actually are. One continuing calendar connects task time, occupancy, break windows, handovers and freight appointments.
7. **Represent variability and exceptions.** Include actual setup and processing observations, queue times, downtime, supplier ETA ranges, skill coverage, returns and rework. Use a transparent default where the player lacks data. Show which assumptions drive the result before they trust an estimate.
8. **Run a baseline and a proposal.** Verify a small sample of moves by location and time. Compare the current and proposed layouts under the same calendar, staff, orders and disturbances. Track routes, labour, queues, space, service, cost and where the bottleneck moved. Validate against another shift for site-specific claims.
9. **Share a cell with its dependencies.** Export a unit such as a cutting cell or packing bay with footprint, ports, qualification, tooling and buffer needs. When placed in another layout, explain what links match and what needs to change. [Autodesk factory layout workflows](https://help.autodesk.com/cloudhelp/2025/ENU/FDU/files/About-Factory-Design-Utilities/FDU_About_Factory_Design_Utilities_Factory_Design_Utilities_Overview_html.html) · [Autodesk custom assets](https://www.autodesk.com/support/technical/article/caas/tsarticles/ts/7xaphBxBZI0yVV8Qd4wZm7.html) · [Asset spreadsheet exchange](https://help.autodesk.com/cloudhelp/2025/ENU/FDU/files/AutoCAD-Factory-Help/To-Work-with-Assets-INV/FDU_AutoCAD_Factory_Help_To_Work_with_Assets_INV_To_Export_Asset_Properties_AC_html.html)

## Ideas to keep adding as the build grows

| Idea | What makes it playable or useful |
|---|---|
| **Recreate my station wizard** | Ask for room dimensions, one machine, a part, where material arrives and where it goes. Finish with a running five-minute demonstration the player can personalise. |
| **Configurable machine options** | Long-bed variants, an added bar feeder or automation change the footprint, available throughput and service access. Show those changes before purchase. |
| **A route that changes with the load** | A long frame can go through a wide loading lane while a tote can use a short manual route. Compare travel, wait and congestion for both. |
| **Operator, material and equipment overlays** | Separate walks, truck routes, occupied spaces, loads and service zones. Select a cell to see what can enter and who can work there. |
| **Reposition tomorrow's work** | Drag a machine in a proposed plan, preview downtime, utilities and disrupted orders, schedule the move, and verify commissioning later. |
| **Temporary obstructions and changing access** | A pallet, service cart or gated-off area changes actual usable paths. A quick workaround changes one department's flow and can create another's queue. |
| **Running capacity vs calendar capacity** | Put setup, handling, unattended cycle, breaks and maintenance on the same schedule. Reveal which “available” machine actually lacks staff, a tool or a clear output. |
| **A custom packaging and truck builder** | Define cartons, trays, pallets, crates and trucks. Validate actual dimensions, weight and load acceptance. The game makes staging and dispatch policy visible. |
| **Two cuts through one site** | Player-facing isometric workshop and an engineer's overhead plan. Keep the same identifiers, locations and state, and allow switching mid-investigation. |
| **The design change story** | An old part revision fits the existing jig. A new one needs different tooling and instructions. Protect the orders already released while qualifying a new route. |
| **Local photographs and asset references** | Let users keep a reference image attached to a private asset, with an option to remove identifying material on export. A thumbnail helps find the actual cutter quickly. |
| **Walk a day in this role** | Select a picker, operator, inspector or supervisor and see their real tasks, destinations and queues. Compare floor and calendar before and after a change. |
| **Layout comparison beyond speed** | Show when a move reduces walking but blocks long loads or hurts break coverage. Keep delivery, safety exposure, cash, workload and stock as separate outcomes. |
| **A change review that lasts** | Save why the layout changed, the expected benefit, owner and review date. Check a later shift before making the result standard work. |

## A rule for every new asset

For each asset ask **What fits? Who can use it? What has to arrive first? Where does the output go? What can stop it? What does it look and sound like when that happens? How do we verify it?** If the asset only changes appearance, classify it as a prop or skin. If it changes a decision, give it a real operating definition, an on-floor state and a linked history record.

Before claiming a person can recreate their workplace, have an operator, material handler and supervisor independently rebuild the same representative cell from a real or anonymised measured plan. Ask each to verify their work area and trace one batch across a break, a shift change and an outbound pickup. Then compare simulated route distances, queues, service and load events with held-out observations and record discrepancies. Test building and editing at the advertised site size, on Windows and Web, with mouse and keyboard. The [continuous operations review](Work-in-Motion-r41-Factory-Realism-and-Calendar-Review.md) sets out the shared clock, people and freight requirements.

The counts and sequencing are design recommendations. The review used r41 as the baseline. Workplace calibration would require measured site data.
