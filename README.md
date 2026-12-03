# Work in Motion

**Factory game & management training simulator**

Build an isometric workshop, lead a crew, and compare operating decisions with Ghost. The project was formerly called Factory / Fork.

## Play

Extract the Windows ZIP and open **WorkInMotion.exe** with **WorkInMotion.pck** beside it. The standalone build includes its Godot runtime. To run from source, import `project.godot` into Godot 4.7.2 and press F5. See [DEPLOY.md](docs/DEPLOY.md) for browser setup.

From the title, choose **New game → Guided First Shift**, a campaign origin, **Design a site**, or **Workshop scenarios**. The [workshop guide](Training/Workshop.md) includes facilitation and case instructions.

For the warehouse and shipping exercise, choose **Workshop scenarios → Two Loads, One Dock**. For a custom layout, open **Design a site → Warehouse**.

1. Click **Fork baseline** while the shift is paused.
2. Click the teal assembly station, choose **Relocate**, then a clear tile closer to receiving and cutting. Relocation costs $100; its front service tile must remain reachable.
3. Press **Run**. Try 4× or 12×.
4. Click any order for a current explanation. Compare your deliveries, late deliveries, travel and cash with the untouched baseline.
5. Restart to experiment with a second assembly station, a different WIP limit, dispatch priorities or cross-training.

Space pauses/runs. F toggles owner walking mode. In walking mode, click an open tile. Escape cancels placement. Arrow keys pan; mouse wheel zooms; Home resets the view. The field guide explains the operating assumptions.

## Implemented

**Planning and visibility.** Negotiate payment terms in Business for the next shift's new orders. Early payment trades a discount for faster collection, and extended payment earns a premium. The blueprint library holds up to 32 layouts and reads the old single-slot blueprint. Grid contrast and reduced motion preferences are saved on this PC.

**Product configurations.** In a campaign, open **Products** to choose a compatible module and 1–3 units per order for the next shift. Configurations show the required materials and station route. Modules can require multiple types of stock, skip cutting when using pre-cut hardware, or add post-assembly cutting for reinforcement. Industrial equipment uses an additional Cutting operation. Committed orders retain their original revision and route. Stations switching among designs use extra setup time.

**Products and people.** In a new campaign, use Products to configure upcoming orders. Modules and batch quantity change material requirements and processing. The staffing panel offers hiring, paid breaks, and observations about current operating problems.

**Workplace scenarios.** Use **Design a site** to edit floor shape, entry and dispatch, machines, belts, aisle directions, lane counts and disruptions. Open an existing JSON case to reuse its layout and inputs. Scenarios can include custom routes, a qualified roster, process times and provenance for measured, estimated or assumed inputs. The traffic study compares layouts over the same horizon, and Ghost compares complete operating plans.

**Delivery and cash.** New business campaigns queue completed batches for dispatch. Transit, invoicing and payment are separate events. The shift report shows finished stock, work in transit, and receivables. In-transit orders and outstanding invoices carry forward.

**Blueprints and navigation.** Save a named floor blueprint and rebuild it on an empty site. The game checks access and charges the full installation cost. Ctrl+Z can undo the rebuild before time advances. Use the order search to find a batch by number, name, or status. The Field guide walks through layout, Ghost, purchasing, and quality.

**Quality containment.** Use the Business panel to hold new order release and new Assembly assignments while existing assignments finish. Once Assembly drains, run the 12-minute review, then lift the hold to restart work with the revised setup check. Release pause is separate and lets work already on the floor continue.

**Supplier experiments.** Completed trials are archived as readable HTML reports. The Report panel opens the experiment library and exports readable comparisons alongside JSON. Reports include detected differences in purchasing, layout, work release and training, plus the minimum and maximum differences across the five paired delivery-delay cases. These ranges describe the tested cases.

**Saved games.** Save offers three manual slots with optional names. Load also lists the autosave, which updates at 60-minute simulation intervals and shift transitions. Each slot can recover its preceding backup if the latest save is unreadable.

Open **New game → Campaign** to choose a starting factory and difficulty. The empty site requires all three stations, the functioning shop has equipment and working capital, and the turnaround starts with work in progress and less cash. Read the chapter brief in Business or Review. Fulfil its commitment, then advance to the next shift. With enough trust and cash, fund an expansion and complete two qualifying shifts with the equipment, materials and crew ready. Prior results can shape the district recovery finale.

Unfinished orders, work in progress, reservations and training continue into the next shift. Click an order to inspect its recent production history and total time waiting for assignment. With a Ghost baseline present, the report's **Export comparison JSON** button saves both timelines and opens the export folder.

New campaigns start with 16 sheet stock units. **Business → Materials and purchasing** buys additional stock or kits in lots of eight, with delivery in 28 simulated minutes. Order kits ahead of opening the next sector. Select an idle machine and click **Service selected** to take it offline for 16 minutes and clear wear. Worn machines take eight extra minutes per batch.

Repeat and custom contracts change the next shift's workload. On custom runs, the most complex configuration can fail inspection and return to Assembly. Coaching takes a qualified worker off the floor for 18 minutes and prevents that failure on subsequent assembly runs. The Ghost baseline resets at the start of each campaign shift. The Friday Rush scenario remains available from the top bar.

- Editable isometric floor, three station types and obstacle-aware route finding.
- Four named workers with explicit qualifications; automatic task assignment.
- Eight small-batch orders with receiving, carrying, processing and delivery.
- Limited work release; due-date or high-value dispatch policy.
- Paid waiting and training; materials, installation costs and order receipts.
- Thirty-minute training with temporary unavailability.
- Snapshot-based baseline simulation advancing alongside the changed factory.
- Save/load of both complete simulation timelines, locally in Godot's user-data folder.
- Optional owner movement as an observer, not a productivity boost.

## Honest boundaries

The campaign uses a bounded set of product modules, customers, and station types. Broader product authoring, deeper customer relationships, and physical congestion remain open.

The model is deterministic and uses illustrative costs and processing times. Marked aisles can constrain direction and entries per lane per minute. Workers can otherwise share tiles, and a station is reserved during pickup and transport. One order is one batch. Campaign and workshop fulfilment can model dispatch, transit and payment separately. Predictive use requires calibration against observed operations.

Ghost keeps an independent baseline and advances it alongside the current plan. Paired stress trials are deterministic sensitivity cases. Three manual saves and an autosave retain previous backups for recovery.

## Verification

Windows saves and settings keep the original Godot user-data folder, `%APPDATA%/Godot/app_userdata/Factory - Fork — First Shift`, so no move or rename is needed. Browser storage is separate and depends on the browser profile and hosting origin. This project does not sync progress between editions.

Run `godot --headless --path . --script tests/tests.gd` for deterministic simulation checks. Run `godot --headless --path . --script tests/ui_tests.gd` for scene loading and save/load checks (this writes the local prototype save slot; use a separate test user-data directory).

Checks cover unique reservations, floor access, cash reconciliation, full-order completion, fork independence, layout-sensitive travel, delayed training, WIP limits and save/load continuity. Gameplay balance and enjoyment still require human playtesting.

## Files

- `simulation.gd`: rendering-independent operating model.
- `main.gd`: procedural isometric presentation and controls.
- `PROJECT_BRIEF.md`: accepted design direction and staged master build brief.
- `tests.gd`, `ui_tests.gd`: regression checks.

See [BACKLOG.md](docs/BACKLOG.md) for the development backlog and [V1_RELEASE_CHECKLIST.md](docs/V1_RELEASE_CHECKLIST.md) for release gates.

## Documents

- [LAUNCH_GUIDE.md](docs/LAUNCH_GUIDE.md): run Windows and Web builds, requirements, saves and backup.
- [SUPPORT_GUIDE.md](docs/SUPPORT_GUIDE.md): common problems, exporting a save, reporting bugs.
- [RELEASE_NOTES_BUILD9.md](docs/archive/RELEASE_NOTES_BUILD9.md): what changed in builds 7-9.
- [RELEASE_NOTES_BUILDS10-17.md](docs/archive/RELEASE_NOTES_BUILDS10-17.md): what changed in builds 10-17.
- [BACKLOG.md](docs/BACKLOG.md): the single development backlog.
- [V1_RELEASE_CHECKLIST.md](docs/V1_RELEASE_CHECKLIST.md): v1 release gates, human checks and owner decisions.
- [KNOWN_LIMITATIONS.md](docs/KNOWN_LIMITATIONS.md): unverified items, open findings, owner exclusions.
- [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md): Godot, font and asset licences.
- [DEPLOY.md](docs/DEPLOY.md): build and publish.
