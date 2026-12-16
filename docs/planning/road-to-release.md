# Under New Management: road to release

> **Working note.** Written by an AI coding agent for the project owner during planning. Kept for background; it is not approved scope.

**Status on 16 December 2026: a dated snapshot, not kept up to date.** Its items became issues #1014 to #1047 (see each issue for current state). On 15 December the owner put all open issues in V1 (#78), which replaces the 1.0, 1.x and 2 split proposed below. The counts below are from 10 December.

Written 10 December 2026 from `main` after pull request 407. Human testing is out of scope for this note.

## Where you are

- **The game:** a free, isometric factory management game that also teaches management. You build a workshop, lead named people, keep customer promises, grow the business, and use Ghost to compare decisions.
- **Issues:** 196 closed, 81 open.
- **Requirement ledger:** 690 rows, 589 marked built, 101 still marked open. Of those 101, only 25 need code (part 3).
- **Releases published:** none. All four version 1 release gates are open.
- **In progress now:** five work sessions and pull request 408 (not merged).

## Decide first: what is "version 1"?

Your records pull two ways. Online play, cloud saves and rival firms were brought into the product, but not assigned to a version. Seventeen expansion topics are proposals you have not approved.

**My recommendation:**
- **Version 1.0:** parts 1 to 4 below (finish, fix, ship the Windows and browser game).
- **Version 1.x:** part 5 (training-provider and online features).
- **Version 2 and later:** part 6 (expansion).

## 1. Finish features already started

| Issue | What is left | Status |
|---|---|---|
| #155 clean electronics | Lot split and excursion case; cleanroom look and sound | Session working |
| #156 heavy fabrication | Two jobs sharing one crane | Session working |
| #157 food plant | Label-change check, batch clearance record; look and sound | Session working |
| #158 plastics moulding | Material weight balance, regrind tracking; look and sound | Session working |
| #159 medical cleanroom | Release unit by unit; look and sound | Session working |
| #160 warehouse | Picks drive customer orders; one picker per pick face | Session working |
| #14 edit preview | Racks and docks preview connections, access and affected work | Session working |
| #69 what changed | Most refusal messages still give no advice | Session working |
| #71 ask the floor | Highlight changed numbers, one wording for orders, plain times | Session working |
| #75 own units | Scenario editor still in centimetres; some "$" labels | Session working |
| #83 translated events | Several hundred message patterns left | Session working |
| #80 panel clean-up | Most panels still depend on the main screen | Only after the four above |
| #226 interface sounds | Refusals in planner editors are silent | Session working |
| #21 revisioned order | Check against its criteria and finish | Session working |
| #31 compare decisions | Same | Session working |
| #34 viable commitment | Same | Session working |
| #36 Rush Order showcase | Same | Session working |
| #129 rival firms, #166 run a firm | Same | Session working |
| #136 trace any figure | Same | Session working |
| #144 certificates, #146 level tracks | Same | Session working |
| #27 worker wishes | Merge pull request 408 | Waiting for you |

## 2. Fix known faults

| Fault | Checked today? |
|---|---|
| Some damaged save files are accepted and later crash | No (found in the last audit) |
| Saving gets slower as a game gets longer (history is never trimmed) | No |
| Comparison and team result files stop working past a 16 MB limit | No |
| A test script that crashes can run forever | No |
| Installing a translation pack can leave a half-written file | Yes, still true |
| Built but unreachable by the player: invoice a shipment, skip an operation, compare layouts, set a shift change, add an order revision | Yes, no caller in the game |
| Leftover unused code (`slip_text`, `ghost_differs`) | Yes |
| A market decision copies the whole factory even with nothing bought | No |
| Older list in the known-limitations page: upgrade button shows the wrong price, upkeep gaps, some text ignores large-text size, four keys can't be remapped, small dialog text at 800×600 | No, not re-checked since an early build |
| No sound for newer equipment; overhead crane is only a picture | Partly being worked |

## 3. Requirement list: checked

All 101 rows still marked "open" were checked against the code on `main` (read, not run).

| Result | Rows | What it needs |
|---|---|---|
| Already built | 38 | Only the status changed |
| Built, needs a person | 38 | Playtests, reviews, sign-off (left out of this plan) |
| Partly built | 25 | Code work: 12 small, 13 medium |
| Not started | 0 | |

### The 25 real code gaps

**Building and layout**

- HC-11 (medium): Naming, size and process work, but machines are only rectangles up to 6x6; no true shape drawing.
- HF-20 (small): Ramps, yards, saved underlay exist; no independent second-distance check, dimension lock or plan-vs-isometric test
- HF-21 (medium): Body/work/service/install checks exist; no infeed/outfeed ports, utilities, attachment states or long-stock rule
- HF-22 (medium): Templates paint only storage/handoff/aisle; no per-area stock, capacity, permissions or building-to-bin hierarchy
- HF-24 (medium): No utility or compatibility overlay; picking a door/crossing finding does not list affected loads, people or operations
- HC-24 (small): Mouse place, drag, rotate, zoom work; no drag-to-pan on the floor (keys or minimap only).
- AUD-06 (small): Planner compare shows no separate dispatch measure; compare_layouts() has no UI caller
- PX-024 (small): Owner (YOU), trainee and department dress show, but a lead has no floor marker; then legibility review.
- PX-037 (small): Traffic study shows tile counts only; selected belt/aisle lacks throughput and affected orders (diagnosis has no UI).

**Handling and the factory clock**

- HC-13 (medium): Belts route, block walking and buffer; no belt-specific safety effect (guarding, stop, incident).
- HC-16 (medium): Vehicles move live loads; manual-handling limits are report-only and cranes only shorten setups.
- HF-14 (medium): No player action sends a vehicle to feed a machine (only truck unloads request moves); load location trail never shown
- HC-19 (small): Calendar, attendance, office, break room work; the day/night dimming (floor_painter.gd) has no test.
- HF-18 (medium): No unattended overnight run or configured unmanned operation (issue #28 scope); floor day/night tint has no test

**Management and finance**

- HF-30 (medium): Projects, Ghost adoption, Hoshin are separate; no one record with effort, approval, trial, adoption and later review
- MF-041 (small): Energy/waste screen exists; nothing shows or tests a lower-scrap route cutting waste and changing cost or time
- MF-042 (medium): No later-shift review that checks a local gain against safety, quality and service across departments
- AUD-09 (small): No player journey comparing two Ghost strategies on the finance desk against the same shift ledger
- PX-055 (small): Campaign board lists need and reason, but nothing is actually unlocked or prompted; actions are always available.

**Menus, results and sound**

- PX-010 (small): Replay discards the finished result: no labelled previous attempt to compare against afterwards.
- PX-016 (medium): Business desk is a flat list of about 20 buttons (main.gd); not grouped by buying, hiring, bids, projects, finance.
- PX-018 (medium): Library is a dropdown with briefings; no search or role filter, no duration, difficulty or focus shown.
- PX-019 (small): Mode, place, shift, time and backup status are shown (shell.gd); the save thumbnail is not built.
- PX-089 (medium): Adaptive crossfades work; shift-to-shift variety missing: one short loop per mood.

**Release**

- AUD-12 (small): No packaged-build test from a Unicode path with save/resume/recover; clean-machine run is a person check

Some gaps are strict readings of broad wording, so you could accept them as done instead (HC-11 true machine shapes, HC-13 belt safety).

## 4. Ship version 1

**Build and checks**
- Test the packaged Windows build, including folders with spaces and non-English letters (#45).
- Automatic browser smoke test (#46).
- Speed test on the release build, including a large site and 50 workers in the browser (#47).
- Set minimum computer requirements.
- Make one frozen version with matching Windows, browser and source packages and a version number.

**Documents and rights**
- Release notes, launch guide, support guide and known limitations that match that version.
- Check that third-party notices cover every font, picture and sound.
- Confirm no saves or private data are in any package.

**Publish**
- Browser preview and play link on the GitHub page (#56).
- Turn on the browser edition and attach the Windows download to a GitHub release (#48).
- Get past your own release gates: each needs an evidence record and an independent reviewer. Without that the publish step is blocked.

**My additions, not in your issues**
- The Windows program is unsigned, so Windows will warn players. Signing costs money.
- Write down whether old saves keep working in later versions.

**Languages and access**
- Finish Spanish (many strings in the planner screens were still English when last measured).
- Screen-reader labels on every screen (#231). Version 1 only claims keyboard and mouse.

## 5. Training-provider and online features (need hosting)

- Team play on the instructor's computer (#132). You chose no cloud for this. The market must also save to disk.
- Learning-platform package (#145). Needs no hosting of your own.
- Client seats (#151), browser sessions (#152), client data privacy (#153), central saves (#230). **You need to choose hosting first.**

## 6. Expansion (not approved, needs planning)

Seventeen topics (#193 to #209) with feature drafts are listed in appendix B. Monthly capacity planning (ACC-321) is also marked after version 1.

Six more topics (#258 to #263) are about running the project rather than the game: test evidence, release provenance, delivery efficiency, investment control, market demand and employer assessment.

**Already ruled out:** random map generation, player XP, a research tree, voice acting, positional sound in version 1, live operations. Player profiles are deferred to version 2.

## Suggested order

1. Merge the sessions now running.
2. Close the parent issues that become complete.
3. Mark the 38 built rows as built (#78).
4. Fix the faults (part 2).
5. Close the 25 code gaps in part 3, moving any you do not want to a later version.
6. Release checks and documents.
7. Freeze, your testing, publish.

## Decisions only you can make

1. Is the version 1 line above right?
2. Which of the 25 gaps in part 3 stay in version 1?
3. Do you want to pay to sign the Windows program?
4. Which hosting, and when, for part 5?
5. Which expansion topics, if any, come after release?

## Not in this plan

Human checks (out of scope here): playtests, listening, visual sign-off and classroom trials (#33, #38, #39, #42, #61, #74).

---

## Appendix A: the 101 rows and what each one needs

### Partly built (25)

- **HC-11**: Draw, name and place machines matching their actual shape, size and use. Recreate a specific workplace. *Naming, size and process work, but machines are only rectangles up to 6x6; no true shape drawing.*
- **HC-13**: Custom belts or automation between machines or areas, with real layout, logistics and safety effects. *Belts route, block walking and buffer; no belt-specific safety effect (guarding, stop, incident).*
- **HC-16**: Realistic human handling and usable pallet jacks, forklifts, cranes and other equipment. *Vehicles move live loads; manual-handling limits are report-only and cranes only shorten setups.*
- **HC-19**: A continuous multi-day factory with a shared clock, day/night, shift attendance, office work and real break-room use. *Calendar, attendance, office, break room work; the day/night dimming (floor_painter.gd) has no test.*
- **HC-24**: Full mouse play, with grab and drag, straightforward placement, contextual action cards and comfortable camera controls. *Mouse place, drag, rotate, zoom work; no drag-to-pan on the floor (keys or minimap only).*
- **HF-14**: Give carts, manual/powered pallet jacks, lift trucks, tuggers, conveyors and cranes distinct footprint, load compatibility, access, occupancy and time profiles. Reserve pickup and destination and capture the load's actual location through every transfer. *No player action sends a vehicle to feed a machine (only truck unloads request moves); load location trail never shown*
- **HF-18**: Use one continuous clock. Plan and record clocks in/out, roster overlap, breaks and location-dependent duties. Allow configured unattended operations and overnight transit where appropriate. A valid worker task requires one actor, destination, resources and calendar. *No unattended overnight run or configured unmanned operation (issue #28 scope); floor day/night tint has no test*
- **HF-20**: Draw orthogonal or custom floor outlines, walls, doors, columns, ramps and yard areas. Snap and lock dimensions. Add a scaled image underlay with known-distance calibration and an independent check. Keep vector and CAD exchange as supported formats are verified. *Ramps, yards, saved underlay exist; no independent second-distance check, dimension lock or plan-vs-isometric test*
- **HF-21**: Separate the machine body, work envelope, handling paths, infeed/outfeed, operating and service clearances, installation route, utilities and attachment states. Let a site author draw or edit footprints and ports and map them to an existing behaviour. *Body/work/service/install checks exist; no infeed/outfeed ports, utilities, attachment states or long-stock rule*
- **HF-22**: Provide area templates with a purpose, allowed stock, capacity, permitted people/equipment, tasks, route ports and visual identity. Support functional zones and overlays such as hazards or vehicle access. Include location hierarchy from building to aisle, rack and bin. *Templates paint only storage/handoff/aisle; no per-area stock, capacity, permissions or building-to-bin hierarchy*
- **HF-24**: Use layout overlays for loaded route and swept envelope, worker path, congestion, clearance, compatibility, occupancy, utilities and egress. Classify findings as proven by inputs, scenario warnings or unknown. Link each result to the objects and assumptions. *No utility or compatibility overlay; picking a door/crossing finding does not list affected loads, people or operations*
- **HF-30**: Keep longer projects and operating policies on the same clock. Save baseline, measures, intervention effort, owner, approvals, trial, adoption and later review. Compare policies under shared external disturbances and reproducible timing. *Projects, Ghost adoption, Hoshin are separate; no one record with effort, approval, trial, adoption and later review*
- **MF-041**: Resource and environmental trade-offs for energy, water, waste, yield, storage and outsourced processes where relevant. *Energy/waste screen exists; nothing shows or tests a lower-scrap route cutting waste and changing cost or time*
- **MF-042**: Continuous improvement across departments. Record the baseline, experiment, change owner, adoption and later review of standard work. *No later-shift review that checks a local gain against safety, quality and service across departments*
- **AUD-06**: Direct placement, zoning, clearance and route previews, copy/paste and undo. Add physical paths, aisle direction/width, crossings, congestion, handling capacity, stock buffers and separate labour/transfer/dispatch measures. *Planner compare shows no separate dispatch measure; compare_layouts() has no UI caller*
- **AUD-09**: Model committed and upcoming load, skills, setups and uncertainty in quotes. Extend supplier performance, customer consequences, costs and overhead, budgets, receivables ageing, quote versus actual, and project dependencies and benefits. Develop different starts and sector constraints. *No player journey comparing two Ghost strategies on the finance desk against the same shift ledger*
- **AUD-12**: Profile the 24×24 floor, fast-forward and Ghost batches. Cache static rendering where measured. Verify exact ZIP, checksum, release manifest, migrations, restart and recovery. Cover clean Windows, high DPI, small displays, keyboard input, Unicode paths and ordinary save folders. *No packaged-build test from a Unicode path with save/resume/recover; clean-machine run is a person check*
- **PX-010**: Close the shift with a decisive result and a replay that retains the previous outcome. *Replay discards the finished result: no labelled previous attempt to compare against afterwards.*
- **PX-016**: Group Business by decisions the player can make. *Business desk is a flat list of about 20 buttons (main.gd); not grouped by buying, hiring, bids, projects, finance.*
- **PX-018**: Make the workshop library searchable and scannable. *Library is a dropdown with briefings; no search or role filter, no duration, difficulty or focus shown.*
- **PX-019**: Enrich Continue with save metadata, thumbnail and backup status. *Mode, place, shift, time and backup status are shown (shell.gd); the save thumbnail is not built.*
- **PX-024**: Make crew role and progression legible at play zoom. *Owner (YOU), trainee and department dress show, but a lead has no floor marker; then legibility review.*
- **PX-037**: Put logistics diagnosis on the selected belt, link or aisle. *Traffic study shows tile counts only; selected belt/aisle lacks throughput and affected orders (diagnosis has no UI).*
- **PX-055**: Unlock capabilities when an operating need makes them useful. *Campaign board lists need and reason, but nothing is actually unlocked or prompted; actions are always available.*
- **PX-089**: Give the score adaptive transitions and shift-to-shift variety. *Adaptive crossfades work; shift-to-shift variety missing: one short loop per mood.*

### Already built (38)

- **HC-02**: All three starts: build from empty, take over a functioning workshop, rescue an inherited operation. *Three origins launch from the campaign menu; game/ui/shell.gd, tests/campaign_end_to_end_tests.gd.*
- **HC-03**: Overhead play plus a physical owner who walks the floor, observes work and speaks with employees. *Owner avatar walks and talks (floor_camera.gd, people_surface.gd); tests/owner_observation_tests.gd.*
- **HC-04**: Named employees with ambitions, preferences, relationships, workplace trust, selective personal stories and life events. *Ambitions, rapport, time-off requests, notice talks (crew_wellbeing.gd, hud_panels.gd); crew_wellbeing_tests.gd.*
- **HC-05**: Start hands-on and progressively appoint leads and managers with decision rights. Staff act on rules and qualifications. Player can override. *People desk delegation, qualifications, owner override; tests/people_surface_tests.gd (ACC-280, ACC-287).*
- **HC-06**: Recoverable difficulty by default, possible closure in harder play. *Bridge and recovery plan, closure only on Hard (simulation.gd solvency); tests/finance_surface_tests.gd.*
- **HC-07**: Configurable products, custom work alongside repeat orders, ongoing customers, negotiable contracts, sector readiness and development projects. *product_ui.gd, quotes in finance_surface.gd, commissioning in campaign_progress_ui.gd; product_tests.gd.*
- **HC-10**: Change the building's shape, size and layout from the start. Draw a real floor plan in imperial or metric. *Site designer: cell shape, ft or metric, plan underlay (site_editor.gd); measured_planner_tests.gd.*
- **HC-12**: Assign areas and locations that look like their intended use and actually perform it. *Work rooms with floor finish and effects (room_abilities.gd, floor_art.gd); room_abilities_tests.gd.*
- **HC-14**: Each product has its own route and time at each operation. Products can bypass stations. *Per-product routes and operation times with bypass (product_catalog.gd); measured_planner_tests.gd.*
- **HC-15**: Parts and finished goods have real dimensions and mass, with different packaging, pallet and transport needs. *Mass, size, cartons, pallets, pickups (shipping.gd, site shipping editor); physical_freight_tests.gd.*
- **HC-21**: A customizable situation trainer with programmable injuries or absence, unplanned maintenance and realistic hazards. *Designer sets absences, outages, safety hazards (site_editor.gd); site_editor and operations_editor tests.*
- **HC-28**: Clipboards, terminals and clickable printed reports with meaningful labels or graphics throughout the game. *Styled clipboards, terminals, linked reports (session_panels.gd); tests/people_surface_tests.gd.*
- **HC-30**: Full keyboard and display accessibility, settings and normal game controls. *Remappable keys, text size, contrast, motion (shell.gd); tests/accessibility_combined_tests.gd.*
- **HC-33**: Lean/TPS, Kaizen, DMAIC, project management and other approaches must affect the factory. *PDCA, DMAIC, A3, kaizen, TPM etc. have desks and floor effects; kaizen_gemba and method tests.*
- **HC-36**: Ghost as the signature tool and a learning experience with evidence. *Ghost evidence and plan adoption (ghost_evidence_ui.gd, ghost_plan_compare.gd); ghost_evidence_tests.gd.*
- **HF-23**: Make Build mouse-complete with direct drag, rotation, dimensions, snapping and accurate preview. Provide copy and partial blueprints, atomic undo/redo, keyboard equivalents and a visible reason for an invalid edit. *game/ui/placement_tool.gd; tests/planner_preview_tests.gd (ACC-149), proof_crowded_build_tests.gd*
- **MF-035**: Product introduction and engineering change, ramp-up, capex and verified commissioning. *game/ui/production_surface.gd, finance_surface.gd; tests/plant_gap_tests.gd, finance_surface_tests.gd (scope #24)*
- **MF-039**: Supplier qualification, engineering and quality approval of deviations, customer complaints and a scoped recall drill. *game/ui/inventory_surface.gd recall_block; tests/plant_gap_tests.gd (V1 recall scope #25)*
- **ACC-301**: One improvement-project record saves a method's steps, evidence links, process score and outcome score *game/ui/project_panel.gd; tests/project_record_tests.gd (note: no archive action once 8 projects exist)*
- **ACC-330**: PDCA locks the prediction before the change and scores process apart from outcome *game/sim/pdca_method.gd via project_panel.gd, method_cases_ui.gd; tests/project_record_tests.gd*
- **ACC-331**: DMAIC catches a false improvement from a mix shift and judges the control window against the target *game/sim/dmaic_method.gd via project_panel.gd; tests/dmaic_method_tests.gd*
- **ACC-332**: A3 keeps links from current condition through cause and countermeasure to a measured follow-up *game/sim/a3_method.gd via project_panel.gd; tests/a3_method_tests.gd*
- **ACC-333**: 8D contains first, separates occurrence from escape cause and verifies in a declared later window *game/sim/eightd_method.gd via project_panel.gd; tests/eightd_method_tests.gd (NCR id is typed text)*
- **ACC-310**: Two short leadership cases (teach the next operator; covering the gap) reach their debrief within 15 simulated minutes *game/ui/hud_panels.gd rehearsal links; tests/leadership_timing_tests.gd*
- **ACC-321**: Monthly capacity plan: required hours from the open order book against available roster hours, utilisation and queue-growth warning near saturation (#120, capacity side only) *game/ui/people_surface.gd show_capacity; tests/capacity_plan_tests.gd*
- **PX-009**: Make Sandbox interactive first, with a live site preview and JSON under advanced tools. *game/planner/site_editor.gd visual setup, JSON behind a toggle (casual_mode.gd); tests/site_editor_tests.gd.*
- **PX-015**: Give Live, Build and Review layouts suited to their jobs. *game/ui/placement_tool.gd set_build_mode; tests/hud_strip_tests.gd workspace_journey.*
- **PX-017**: Make the campaign map directly interactive. *game/render/campaign_map_art.gd hotspots; tests/campaign_map_tests.gd mouse and keyboard.*
- **PX-031**: Add a searchable equipment catalogue and compare view. *game/ui/build_catalogue_ui.gd search, stage tabs, fit filter, compare; tests/planner_preview_tests.gd.*
- **PX-032**: Offer editable starter cells. *game/planner/layout_tools.gd starter cell buttons; tests/planner_preview_tests.gd.*
- **PX-033**: Make partial blueprints atomic across machines, orientations and compatible local links and zones. *Region capture, rotate, preview, one undo: layout_tools.gd; tests/partial_blueprint_ui_tests.gd.*
- **PX-034**: Preview the impact of placement, rotation or removal. *site_placement.gd placement and removal previews in placement_tool.gd; tests/planner_preview_tests.gd.*
- **PX-035**: Resolve overlapping object selection and allow cycling. *site_placement.gd objects_at with click and C cycling; tests/planner_preview_tests.gd ACC-142.*
- **PX-038**: Model constrained crossings and priorities with comparable evidence. *site_editor.gd traffic study: aisle rules, keep reference, compare waits; tests/site_editor_tests.gd.*
- **PX-039**: Offer useful Sandbox goal presets. *game/planner/scenario_case_editor.gd goal presets; tests/case_builder_tests.gd.*
- **PX-054**: Make the finale reflect earlier operating choices. *campaign_progress_ui.gd finale conditions and summary; tests/campaign_chapters_tests.gd.*
- **PX-070**: Lead Review with the outcome and decision before detailed analysis. *report_dialogs.gd leads with headline, Ghost and next step; tests/shift_glance_tests.gd.*
- **PX-080**: Add an independent learning transfer exercise. *Revised ETA transfer exercise from Rush results (workshop_guide.gd); tests/rush_assessment_tests.gd.*

### Needs a person (38)

- **HC-01**: Fictional modular, isometric factory across several sectors. Solve hard operating problems, manage a living team, grow a business, and make a beautiful, efficient layout. *All pillars are in code; fun, beauty and distinct viable strategies per origin need a played judgement.*
- **HC-08**: Good Company-style growth that changes the player's responsibilities, with a map, distinct settings, mastery, a satisfying finale and replay. *Chapters, map, mastery, finale, replay are built and tested; whether it is satisfying needs a player.*
- **HC-09**: Big Ambitions ownership and Football Manager shift preparation, delegation and review. *Ownership, shift plan, delegation and review desks exist; whether they deliver the intended feel needs play.*
- **HC-25**: Good Company-inspired original stylised 3D detail and clean reference-game compositions. *Art is in and mechanically tested; owner visual sign-off of the style is outstanding.*
- **HC-26**: Visually logical equipment progression and crew status, roles and advancement. *Equipment stages and crew looks differ in code; owner must judge that they read logically.*
- **HC-29**: Quick, satisfying animation and sound that reinforce what the player did. *Motion and audio cues are wired and tested; quick and satisfying needs watching and listening.*
- **HC-31**: Make onboarding, Sandbox and replay genuinely enjoyable and easy to discover. *Guide, Sandbox and replay exist; enjoyable and easy to discover needs fresh players.*
- **HC-32**: Improve performance as well as visuals. *Headless budgets exist (performance_tests.gd); real frame rate on Windows and Web needs measuring.*
- **HC-34**: Use the full management catalogue, with coherent choices about which ideas belong in the game. *Methods and catalogue choices are recorded; owner or expert review of what belongs is outstanding.*
- **HC-35**: One real GM and executive simulation covering safety, quality, delivery, people, cash and investment. *Safety, quality, delivery, people, cash, investment desks exist; GM realism needs expert review.*
- **HC-37**: Review every listed manager and every kind of worker for gameplay, learning and UI, then implement worthwhile findings. *Role rubrics and review notes exist; reviewing every role and facilitator transfer scoring is human.*
- **HC-38**: 100-game UI benchmark, at least 50 detailed comparisons, Big Ambitions, Football Manager, Factorio, The Sims and full Good Company campaign/menu review. *Desk benchmarks reused (Training/Benchmark-Reuse-Build19.md); Good Company hands-on review not done.*
- **HC-39**: Have 20 or 100 developers/testers review the game and source, and use expert lenses for the 100 improvements. *The multi-developer and tester review needs people; no record of it in the repo.*
- **HC-40**: Verify fun, navigation, accessibility, campaign balance and training with fresh players and a facilitator. *Fresh-player and facilitator sessions have no evidence record.*
- **HC-41**: One versioned standalone Windows candidate and matching Web and source packages with launch guide, workshop materials, feedback and release notes. Verify the actual builds. *Packaging script exists (harness/release.py); exact builds still need making and clean-system checks.*
- **HC-42**: Publish browser edition in a new GitHub repository and attach the Windows release. *Pages workflow exists; publishing waits on release gates and owner approval.*
- **HC-43**: One reconciled checklist with status, source, owners, dependencies and evidence. Keep working past interim packages. *V1_RELEASE_CHECKLIST.md exists; evidence, signed reviews and approval are outstanding.*
- **HC-44**: Make the sandbox usable for realistic factory decisions. *Sandbox, designer and Ghost exist; whether they support realistic factory decisions needs a user.*
- **HF-25**: Make machine families and areas recognisable in isometric art using their real functional parts. Use visible action for processing, holding, transport, repairs, packing, loading and breaks, with short cues and labels that work when muted. *Art exists; owner must confirm CNC, press brake, dock and break room are recognisable*
- **MF-029**: Layout-linked utilities, infrastructure and waste routes where relevant. *Power-only outage built (V1 decision #5); owner must reconcile wording on air, extraction and waste (#78)*
- **AUD-08**: Factory-wide text and layout scaling, keyboard navigation, focus and remapping. Consistent visual hierarchy, selectable layers and non-colour cues. Add orientation-aware art, workwear/portraits, zones and animated material and machine states. Add ambience, effects and alert channels with matching visible cues. *Keyboard, large text, reduced motion tested; following a batch and muted-warning comprehension need a person*
- **AUD-11**: Add qualified staffing, mentoring and broader delegation, batch genealogy, sampling, disposition, scrap and corrective-action verification. Teach through scenario decisions with at least two viable responses. Add briefs, prediction, evidence, decision, owner, follow-up and a facilitator rubric. *Features and First Shift Away plus transfer tested (workshop_guide_tests); subject-expert review left*
- **PX-001**: Finish The Rush Order as the showcase from campaign map through floor, results and replay. *Journey and replay are coded and tested; someone must play it through on the Windows and Web builds.*
- **PX-002**: Give the player a consequential operating choice in the first 90 seconds. *Opening choices exist; a fresh player must be timed and asked to name the promise and trade-off.*
- **PX-005**: Make one batch visually traceable from receiving through dispatch. *Follow this batch tags it on the floor; watch one end to end at normal zoom (no tag before release or after leaving).*
- **PX-006**: Make Ghost a signature side-by-side plan comparison. *Paired Ghost comparison is built and tested; whether a player can explain what changed needs a person.*
- **PX-021**: Finish one hero workshop with consistent stylised art, scale and lighting. *Art is in; owner must review opening and busy-minute captures.*
- **PX-022**: Give each sector a distinct industrial silhouette and environment. *Sector props differ; owner must identify sectors from unlabelled captures.*
- **PX-026**: Give each major production process its own motion. *Stage motions run only while working (motion_art.gd, art_vocabulary_tests); owner visual sign-off.*
- **PX-090**: Perform audible QA on exact releases. *Listen to the exact Windows and Web releases.*
- **PX-091**: Observe blind first sessions. *Observe fresh players in blind first sessions.*
- **PX-092**: Measure voluntary replay. *Observe whether players choose to replay.*
- **PX-093**: Observe real stoppage diagnosis. *Observe players diagnosing a stoppage.*
- **PX-095**: Regress crowded Build controls and placement. *Headless checks exist; crowded Build must be seen at the supported window sizes.*
- **PX-096**: Verify the exact Windows ZIP through actual controls on a clean system. *Run the exact Windows ZIP on a clean machine.*
- **PX-097**: Verify parity on the frozen Web export. *Verify the frozen Web export at its hosting path.*
- **PX-099**: Measure maximum-site FPS and control responsiveness. *Measure frame rate and responsiveness on recorded Windows and Web hardware.*
- **PX-100**: Observe an independent facilitator session. *Observe an independent facilitator running the workshop.*

## Appendix B: expansion topics and draft features (proposals only)

### Manufacturers can operate different production models (#193)
- A manufacturing manager can choose a fulfilment policy
- A manufacturing manager can manage customer-specific engineering release
- A manufacturing manager can operate a job shop
- A manufacturing manager can operate a paced production line
- A manufacturing manager can operate batch production
- A manufacturing manager can operate continuous production
- A manufacturing manager can operate a remanufacturing process

### Warehouse managers can operate a complete distribution business (#194)
- A warehouse manager can optimise storage assignment
- A warehouse manager can maintain pick-face availability
- A warehouse manager can choose a picking strategy
- A warehouse manager can consolidate outbound freight
- A warehouse manager can investigate inventory discrepancies
- A warehouse manager can determine the disposition of a returned product
- A warehouse manager can manage multiple client accounts

### Supply-chain managers can coordinate an industrial network (#195)
- A supply-chain manager can negotiate a supplier agreement
- A supply-chain manager can design a sourcing strategy
- A supply-chain manager can establish a replenishment policy
- A supply-chain manager can plan material requirements
- A supply-chain manager can outsource a production operation
- A supply-chain manager can select a transport strategy
- A supply-chain manager can design a distribution network
- A supply-chain manager can collaborate with a supplier

### Commercial managers can develop profitable markets (#196)
- A commercial manager can develop a sales pipeline
- A commercial manager can negotiate a customer service agreement
- A commercial manager can segment customers
- A commercial manager can allocate marketing investment
- A commercial manager can launch a new product
- A commercial manager can manage a product lifecycle
- A commercial manager can evaluate customer relationships
- A commercial manager can manage after-sales obligations

### Project managers can deliver industrial change (#197)
- A project manager can establish a project baseline
- A project manager can schedule dependent activities
- A project manager can allocate project resources
- A project manager can manage a project variation
- A project manager can evaluate project performance
- A project manager can demonstrate realised capital-project benefits

### Quality managers can maintain a controlled production system (#198)
- A quality manager can establish a control plan
- A quality manager can evaluate process capability
- A quality manager can evaluate quality costs
- A quality manager can conduct a process audit
- A quality manager can anticipate process failure modes
- A quality manager can maintain controlled work instructions

### Safety managers can reduce workplace risk (#199)
- A safety manager can assess workplace hazards
- A safety manager can select a risk control
- A safety manager can manage authorised work
- A safety manager can investigate an incident
- A safety manager can improve ergonomic conditions
- A safety manager can rehearse an emergency response
- A safety manager can develop a resource-recovery strategy

### Maintenance managers can manage industrial assets throughout their life (#200)
- A maintenance manager can assess asset criticality
- A maintenance manager can manage a maintenance backlog
- A maintenance manager can investigate a recurring failure
- A maintenance manager can evaluate condition monitoring
- A maintenance manager can plan a major shutdown
- A maintenance manager can evaluate asset replacement

### Workforce managers can develop a sustainable organisation (#201)
- A workforce manager can forecast staffing requirements
- A workforce manager can establish a recruitment strategy
- A workforce manager can develop a career pathway
- A workforce manager can establish a succession plan
- A workforce manager can conduct a development review
- A workforce manager can lead organisational change
- A workforce manager can choose a labour model

### Executives can govern an industrial enterprise (#202)
- An executive can establish corporate objectives
- An executive can align departmental incentives
- An executive can govern delegated authority
- An executive can prioritise an investment portfolio
- An executive can lead a business turnaround
- An executive can resolve a governance dilemma

### Managers can modernise industrial operations (#203)
- A modernisation manager can introduce digital stock tracking
- A modernisation manager can introduce warehouse management capabilities
- A modernisation manager can introduce production information systems
- A modernisation manager can configure automated material flow
- A modernisation manager can establish conditional operating rules
- A modernisation manager can introduce automated inspection
- A modernisation manager can evaluate technology adoption

### Managers can operate through role-specific workspaces (#204)
- A manager can switch responsibility within a company
- A manager can inspect work through its physical context
- A manager can use a specialist operating workspace
- A manager can navigate across operating scales
- A manager can find a business action quickly
- A manager can resume an interrupted planning activity

### Managers can coordinate through workplace communication (#205)
- A manager can receive a prioritised business correspondence inbox
- A manager can record a workplace observation
- A manager can hold a cross-department decision meeting
- A manager can request an authorised decision
- A manager can follow a business commitment
- A manager can read an appropriate workplace artefact

### Players can create a distinctive industrial company (#206)
- A player can personalise a company identity
- A player can design a distinctive industrial facility
- A player can explore a factory in detail
- A player can capture a factory showcase
- A player can review a company history
- A player can build in a creative sandbox

### Players can create reusable industrial challenges (#207)
- A player can configure a custom product
- A player can assemble a custom campaign
- A player can exchange a content package
- A player can maintain installed content

### Professionals can trust simulation evidence (#208)
- A professional can inspect a model assumption
- A professional can compare a model with an independent reference case
- A professional can recognise unsupported model conditions
- A professional can select a reviewed training case

### Players can operate a cooperative company (#209)
- A player can build a shared factory
- A player can specialise in company responsibilities
- A player can coordinate a shared decision
- A player can observe a shared company
- A player can resume a cooperative company
