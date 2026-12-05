# Work in Motion — experience design contract

Status: proposed product design, not a rendered build or human playtest. Source snapshot `210b388c5b4e3f6dc1d7455788124d9959d52b07`. Canonical implementation ownership is in new-epics.json, existing-issue-amendments.json and candidate-crosswalk.json. This document is guidance and acceptance detail, not an additional backlog.

## Experience objective

The player operates a company, not a software application. A supervisor sees a live floor, clipboard, people and huddle; an engineer sees a drawing, maintenance history and workbench; an executive sees board decisions, a corporate overview and drill-down. They operate the same simulation. The default live view is visually quiet, with all depth available through progressively disclosed context. No mandatory paperwork, travel, reflection, decorative animation or repeated clicks in entertainment mode. Assessed learning can intentionally constrain authority, information, time and hints. Safety and required evidence are never hidden.

## Source-grounded current surface inventory

The following is a source review, not a claim that every control is playable or independently visually tested. The prior review sampled the main shell and core domain surfaces at the pinned snapshot; a complete label-level capture and human walk is an acceptance task, not completed here.

| Current surface / source | Existing behaviour | Design direction | Owner |
|---|---|---|---|
| game/ui/shell.gd | Landing, Continue, New game, Casual Factory, Industry Circuit, Load, Settings, Credits, Quit; pause includes Resume, save/load, settings, restart, title, quit | One clear new-game mode chooser; continue card with company/site/date/status; pause/settings distinct from operational actions; safe destructive confirmation | #37 #57 #13 |
| game/main.gd:280–307, 453–498, 531–668 | Fixed logical rectangles for toolbar, compact Manage fallback, Run, 1/4/12/60x, Crew, Business, Review, Fork baseline, Menu; Orders, Machines, Receiving, Warehouse, Shipping, Safety; camera/overlay controls, alerts and status | Responsive HUD with time/control, one objective, attention count, context/role, selected object, compact Build/Review/Workspaces; optional pins and no permanent button wall | #68 #43 #204 |
| game/main.gd:549–582, 1244–1269 | Menu mixes Save, Load, Restart, Field guide, scenario, motion, grid, advance order, Inventory ledger, docks, scheduling rules, flow, outbound, Ghost, finance, people, safety/quality | Session controls separated from operating desks; direct world/context access and global command search; do not remove deep tools | #37 #68 #204 |
| game/main.gd:747–830 | Business panel mixes starting/replacing sessions, contracts, payment terms, bids, authority, coaching, fixtures, quality holds, release, bridge financing, next shift, import/library | Each command has an owner and one route; session-changing actions in shell, operational decisions in relevant desk, risk and impact preview, explicit role authority | #37 #69 #204 #205 |
| game/ui/floor_hud.gd | Cash/time/on-time chips, overlay chips, walls/camera, worker cards and captions | Role-appropriate summary, selected-object card, accessible floor status, optional analytical lens; preserve actual state | #40 #68 #73 |
| game/ui/hud_panels.gd | People panel, conversation, training/qualification, breaks, weekly roster, people desk, inventory, supplier comparisons, bids, machine inspections, priorities, maintenance, release rule | Clipboard for crew, roster board, procurement terminal, equipment work card; preserve domain commands and direct object references | #27 #97 #119 #204 |
| game/ui/desk_page.gd; session_panels.gd | Shared management page fills report_text and buttons; current labelled STOCK TERMINAL / OPERATIONS DESK / CREW CLIPBOARD | Reuse shared components but replace long flat text and generic link lists with role-specific structured cards, boards, records and tables; one accessible plain rendering | #61 #62 #204 #205 #80 |
| game/ui/production_surface.gd; shift_plan_ui.gd | Production route/release, item/work timeline, plans, shift allocation | Planner's dispatch board with jobs, lanes, constraints, release and schedule; click job to work order | #21 #120 #193 #204 |
| game/ui/inventory_surface.gd; item_inventory_ui.gd | Ledger, receiving, hold, inspection, move, reserve, count, docks, scheduling rules, constraint/flow | WMS-like terminal with tabs for receiving/putaway/stock/pick/dispatch/returns; map location and scanned labels; no duplicate stock engine | #18 #25 #194 #204 |
| game/ui/freight_surface.gd; regional_network_ui.gd | Outbound desk, loads, orders and network | Dispatch board and route map; carrier booking, staging, load custody, ETA and proof of delivery; network drill-down | #21 #22 #121 #195 #204 |
| game/ui/operations_desk.gd | Reports, hazards, traffic, quality, maintenance, continuity | Quality audit file, HSE risk clipboard, maintenance bench/CMMS, operating board; preserve cause links | #109 #115 #118 #198 #199 #200 |
| game/ui/finance_surface.gd | Quotes, actuals, cash, capital, daily actions and review | Financial workstation with reconciled statements, forecast, budget, costing, approvals and event drill-down; no separate report arithmetic | #34 #101 #135–140 #204 |
| game/ui/people_surface.gd | Delegation, audit, cases, roster, walk, advice, handling, overnight, follow-up | HR desk, crew clipboard, staff conversations, development record, coverage and follow-up; respect access to personal info | #27 #97 #119 #201 #205 |
| game/ui/report_dialogs.gd | Alerts, order/batch trace, material lots, receiving, warehouse, shipping, safety, supplier comparison, corrective action, debrief, assumption and event log | Structured contextual report/inspector; filters, provenance and one-click world navigation; plain and print variants | #58 #69 #136 #205 |
| game/ui/build_catalogue_ui.gd; placement_tool.gd; game/planner/layout_tools.gd | Catalogue tabs/filter/search, cards, comparison, build preview, selection and blueprint controls | Build mode owns ghost placement, multi-select, copy, upgrade, cost/clearance preview, blueprint library and undo. Live mode remains clean | #14–17 #43 |
| game/ui/floor_camera.gd; wall_view.gd; floor_callouts.gd | Camera, grid, wall modes, floor labels and callouts | Scale-aware camera, layer/roof/cutaway, minimap, selected entity follow, cinematic/photo mode, non-colour-only overlays | #40 #43 #206 |
| game/ui/experiment_ui.gd; ghost_evidence_ui.gd; ghost_plan_compare.gd; ghost_promise_review.gd | Fork, paired trials, archive, comparison import, hypothesis, decision, evidence | Ghost lab with branch tree, aligned horizons, side-by-side floor, experiment cards, traceable divergence and export | #31 #59 #208 |
| game/ui/casual_mode.gd; campaign_progress_ui.gd; workshop_guide.gd; field_guide.gd | Casual scenarios, workshop library, import, campaign progress, guidance | Curated mode cards, optional learning, career history, challenge browser, prompt-free entertainment | #35 #57 #70 #72 #146 #207 |
| game/planner/site_editor.gd, scenario_planner.gd, scenario_*_editor.gd, warehouse_editor.gd, planner_terrain_editor.gd | Scenario/site/roster/timeline/receiving/shipping/safety/parts/warehouse editing and validation | No-code editor grouped by intent with progressive steps, schema preflight, preview and reversible edits. #148 owns authoring; #207 owns game content packaging | #16 #20 #148 #207 |
| game/ui/ui_theme.gd, localization.gd, localization_es.gd, status_vocabulary.gd, dialog_fit.gd, nodes.gd, inspector_history.gd, gamepad_input.gd | Shared styles, locale, layout, history and input | Central tokens, typography, semantic status, responsive layouts, shared input/focus and label inventory; controller claims withheld until verified | #42 #61 #62 #75 #80 |

Actual source locations are in [the pinned repository](https://github.com/02perstack/work-in-motion-/tree/210b388c5b4e3f6dc1d7455788124d9959d52b07/game/ui). The current source uses generic report text in desk_page.gd and multiple navigation routes to the same desks. The existing business menu has 23 enumerated actions in its loop plus separate materials/cash/finance/campaign controls, including destructive session changes. These are concrete reasons to redesign navigation, not proof of a runtime usability failure. The full live button census should be generated from the runtime scene tree, including dynamically built/localised entries, not guessed from static strings.

## Interface architecture

Three levels of information: (1) immediately visible state, (2) next relevant action/context, (3) complete evidence and advanced decisions. Context carries role, entity ID, site, selected layer, filters, current time and return path. Presentation never owns business state. A common command registry maps all visible buttons, shortcuts, contextual actions and artefact controls to the same validated commands, permission checks, preview, commit/refusal, feedback and evidence. Existing #80 dependency narrowing is prerequisite. A common document view renders one record in multiple skins, not a second data model. Make real physical desks clickable but also directly accessible by shortcuts/search; do not require avatar travel.

### Live layout (proposed, not a measured screenshot)

- Upper bar: company/site, role, time, run/pause and speed, concise target and critical alerts; optional pins (e.g. cash for owner, service for dispatch).
- Main canvas: factory always visible while inspecting; clear machine/worker/material state, zoom-dependent detail, route and risk markers; only active tool overlays shown.
- Context inspector: docked on selection, status -> reason -> primary action -> More -> evidence; secondary actions grouped by intent; close/escape restores focus.
- Bottom/side compact action strip: Build, Workspaces, Review/Ghost, map; search and quick actions available; no deep business menu permanently expanded.
- Critical alert tray: severity plus label/icon, source, timestamp, owner, next action and jump-to-cause; correspondence in #205 distinct from transient #69 feedback.
- Responsive variants: narrow width collapses panel into a navigable sheet; at large text wrap/reflow rather than shrinking below approved accessibility size; no mandatory control covered by overlays. Use real windows and keyboard/mouse journeys before release.

### Every control contract

Each button, menu entry, shortcut, drag action, picker and editable field has a stable action ID, plain action verb and noun, icon if useful, expected outcome, role/permission, prerequisite, disabled reason, price/time/resource consequence where relevant, preview where meaningful, explicit confirmation for irreversible or session-replacing actions, accessible name, focus order and return path, localisation key and test reference. Use a single primary action per context; show 3–5 frequent actions initially as a proposed design target, not a hard barrier; secondary and expert controls remain discoverable. Reversible actions have undo/redo only when business semantics permit. No decorative skin alters command meaning or hides hazards. Preserve error/success state and drafts. No silent commits.

## Operating workspace matrix

| Persona / physical artefact | At-a-glance | Primary interactions | Deep view and evidence |
|---|---|---|---|
| Operator / machine panel, job traveller | Current job, instruction revision, state, safety | Start/stop/acknowledge where authorised, report defect, request help | Work history, quality and procedure |
| Frontline supervisor / clipboard, huddle board, handwritten notes | Crew coverage, shift targets, hazards, queue | Assign, coach, stop work, escalate, huddle, handover | Skills, attendance, incident/decision evidence |
| Production planner / planning board, order book | Demand, WIP, schedule, lateness | Drag/reorder valid jobs, release, allocate, sequence | Finite capacity, BOM, alternate routes, plan vs actual |
| Warehouse / stock terminal, pick list, scanner-style screen | Receipts, stock, pick queues, docks | Receive, put away, replenish, pick, count, stage | Slotting, lot genealogy, discrepancy, client SLA |
| Procurement / purchasing terminal, supplier email | Shortages, POs, ETA, supplier risk | Quote, negotiate, approve within limits, expedite | Supplier history, contract, MRP, stock and cash |
| Logistics / dispatch board, load sheet | Doors, vehicles, staging, deadlines | Book dock, allocate fleet, load, dispatch, confirm | Route history, custody, cost and service |
| Quality / controlled file, lab clipboard | Holds, checks, defects, SPC | Sample, hold, disposition, investigate, approve | Genealogy, control plan, corrective actions |
| HSE / inspection clipboard, risk register | Hazards, stops, near misses | Report, stop, control, review, escalate | Evidence, exposure, risk history; simplified fictional rules |
| Maintenance / workshop bench, CMMS work orders | Faults, backlog, spares, condition | Prioritise service, reserve labour, schedule, verify | Asset history, reliability, shutdown and lifecycle cost |
| Engineering / drawing desk, revision file | Design readiness, tooling, change requests | Release revision, commission, test, approve | Engineering capacity, BOM, acceptance, controlled documents |
| Projects / project board, Gantt-style chart | Milestones, constraints, budget, variation | Schedule, allocate, approve, reforecast | Critical path, earned value, benefit review |
| Workforce / personnel office, roster and training records | Gaps, fatigue, qualifications, successors | Recruit, train, review, cover, develop | Role access, progression, retention, evidence |
| Commercial / CRM terminal, phone/email, proposal | Opportunities, customers, bids, demand | Negotiate, quote, accept/decline, launch | Margin, contracts, retention, warranties |
| Finance / ledger workstation, paper statement | Cash, forecast low, payable/receivable, margin | Review costs, fund, approve, investigate | Reconciled statements, variance, event provenance |
| Plant manager / control room, KPI board | Safety, quality, delivery, cost, people, constraints | Prioritise, review schedule, approve improvements | Trends, S&OP, department evidence and Ghost |
| GM/COO / executive office, inbox, planning meeting | Site performance, commitments, resources, risk | Delegate, resolve trade-offs, approve portfolio | Multi-site drill-down, scenario review |
| CEO/board / boardroom, dashboard and board pack | Strategy, financial position, customer and workforce risk | Set objectives, govern, allocate capital, decide | Evidence-linked board packs and stakeholder consequences |
| MBA participant / strategy desk, team meeting | Firm results, rivals, market, rounds | Forecast, allocate investment, compete, present | Comparable market data, ledger, reasoning and evidence |
| Instructor / session console, rubric/notes | Cohort status, time, cases and evidence | Launch, observe, intervene, score, debrief | Individual and team evidence, assessment separate from entertainment |

Every domain command remains with its existing or new canonical industrial feature. #204 owns shared role-aware navigation and operating context; #205 owns correspondence, artefact and decision coordination. #61 owns styling; #68 owns live HUD; #69 feedback; #42/#62 accessible variants. Different visual skins are not separate systems. Communications: crew speaks/notes; supervisors huddle and checklists; department managers receive queues, work orders and email; plant managers receive daily/weekly briefings; executives receive exception briefs and board packs. All can drill to a single actual event, record or approved action. No external email or voice acting implied.

## Benchmark matrix (curated 25 titles from prior design review)

Not a sales ranking, not a claim of hands-on test of each game. Compare equivalent tasks in #39; previously approved formal benchmark scope remains Factorio, Two Point Hospital, Production Line. The other 22 are design references until D08 is approved.

| Title | Transferable interaction principle | WIM application |
|---|---|---|
| Factorio | World-centred inspection, quickbar, blueprint, map/alt view | Direct object actions, compatible reusable cells |
| Satisfactory | Construction holograms, tools/hotbars | Show intent and compatibility before placement |
| Shapez 2 | Modular construction and scale transitions | Reuse cells and move from machine to site |
| Production Line | Production-slot detail, configuration | Inspect actual queue and change routing |
| Captain of Industry | Specialist overlays, recipe and vehicle controls | Separate physical overview from analytical tools |
| RimWorld | Individual people, priorities and schedules | Named staff, direct assignment and visible duties |
| Oxygen Not Included | Diagnostic overlays for invisible systems | Flow, utilities, quality, safety and fatigue lenses |
| Against the Storm | Bounded choices and variable constraints | Curated opportunity and challenge sets |
| Frostpunk | In-world policy documents and consequences | Distinct leadership decision artefacts |
| Prison Architect | Deployment and logistics lenses | Role/access and work queue overlays |
| Anno 1800 | Separate economic statistics with world context | Site totals drill to production entities |
| Cities: Skylines II | Relevant information views during construction | Contextual clearance, traffic and utilities |
| Workers & Resources: Soviet Republic | Configurable complexity, construction offices | Delegate work without deleting physical constraints |
| Transport Fever 2 | Route and fleet managers with world links | Dispatch board and network map |
| OpenTTD | Categorised toolbar, vehicle orders | Scalable fleet management without window clutter |
| Two Point Hospital | Room-focused interaction, staff clipboards | Approachable workplace areas and people |
| Two Point Campus | Simple primary controls, deeper management | Progressive disclosure and role-aware overview |
| Planet Zoo | Environmental heatmaps and individual inspection | Worker needs and environment overlays |
| Planet Coaster 2 | Creative building and reusable designs | Factory visual customisation and blueprint reuse |
| Farming Simulator 25 | Physical operations, delegation and machine context | Observe work or delegate management |
| Big Ambitions | In-world phone/business apps | Contextual commercial and operating devices |
| Software Inc. | Team/project phases and delegation | Project desk, management capability and progression |
| Project Hospital | Department-specific modes and individual records | Professional workspace identity and depth |
| Football Manager 2024 | Inbox, staff recommendations, Data Hub | Role-specific communications and action-led decisions |
| Civilization VI | Strategic map lenses | Switch strategic, industrial and logistics perspectives |

## Human operating acceptance

For each screen record source/commit, build version, role, entry path, controls, normal/large text and target window captures, keyboard focus and back path, empty/invalid/loading/blocked/error/success states, permissions and simulation-state effects. Use real 640x360, 800x600, 960x600 and 1920x1200 or approved supported sizes; do not claim untested hardware or input. Compare current vs candidate using equivalent tasks: identify first action, place/undo machine, assign cover, locate delay, receive held lot, replenish, dispatch, approve quote, investigate expense, review board figure, fork Ghost, return to context, resume save. Proposed measurement targets: first meaningful decision within 90 seconds per #38, no hidden required controls, fewer unnecessary steps than baseline, no unreadable labels, no duplicated command path semantics, no critical alerts suppressed, no lost context/drafts. Quantitative targets beyond #38 require baseline measurements and owner agreement. Capture human evidence (casual player, factory enthusiast, creative builder, supervisor, plant manager, warehouse specialist, executive/MBA, accessibility reviewer) separately from scripted checks. Rate first impression, learning, visual appeal, responsiveness, decision quality, build satisfaction, depth, progression, replayability, emotional engagement, realism, enjoyment. Record voluntary replay and unprompted goals; no invented tests.

## Gaming experiences and content coverage

One model, configurable entry points: guided first shift, relaxed Factory Builder, Industrial Tycoon, Turnaround Specialist, Factory Architect, Optimisation Master, Business Rivalry, Creative Sandbox, Shift Challenges, Cooperative Company, Professional Academy/MBA. Reuse existing campaign, sandbox and workshop mode implementations. Configurable challenge settings disclose pressure, disruption, complexity, assistance and competition; assessed settings locked. No XP, compulsive streaks, loot boxes, paid advantages, hidden difficulty changes, or professional accreditation by game rewards. Separate operational ratings, mastery achievements and learning assessments. Gameplay loop discover -> decide -> build -> observe -> improve. Proposed human design targets 5 min first success, 30 min constraint improvement, 2h ownership, 10h growth, 50h mastery, 100h optional advanced play; measure, do not claim current retention.

Curated scenario library (reuse shared mechanisms and existing cases, only author genuinely distinct cases): Garage to Global; Impossible Deadline; Factory in Crisis; Night Shift; Zero-Waste Challenge; Automation Revolution; Christmas Rush; Bottleneck Factory; Premium Brand; Bargain Manufacturer; Warehouse Maze; Skilled Workforce; Supplier Collapse; Million-Dollar Mistake; New Product Launch; Green Factory; Expansion Project; Competitor Arrives; Invisible Constraint; Industrial Masterpiece. Each has concrete initial conditions, objectives, comparable alternate decisions, operating evidence and optional debrief. No random content generator implied.

Achievement concepts under X02/#67: First Shift; Well-Oiled Machine; Bottleneck Hunter; Perfect Dispatch; Warehouse Wizard; Built From Nothing; Against the Odds; Industrial Empire; Sustainable Success; Customer First; Homegrown Leader; Knowledge Shared; Stronger Together; Safety by Design; Beat Your Ghost; Lean Thinking; Beyond the Obvious; Master Manufacturer. Each needs stable event-based criteria, compatibility, once-only evaluation, anti-exploit tests and explicit exclusions for creative/assessed runs. Existing stars and best records remain #72.

## Curriculum and industrial coverage

Current #32 approved fifteen methods plus Kanban/standard work are not replaced. D01 candidate library (methods, analytical tools and philosophies are not equivalent qualifications): Lean/TPS, Kaizen, PDCA, A3, 5S, VSM, Kanban, standard work, heijunka, poka-yoke, SMED, Gemba; DMAIC, DMADV, 8D, SPC, FMEA, root-cause, MSA, process capability, cost of quality; TOC, drum-buffer-rope, MRP, DDMRP, JIT, S&OP, IBP, ABC/XYZ, EOQ, safety stock, SCOR; TPM, RCM, predictive, risk-based, lifecycle; PMBOK-aligned practices, CPM, critical chain, EVM, Agile, Scrum, stage-gate, ADKAR-inspired, Kotter; Hoshin Kanri, balanced scorecard, OKR, SWOT, PESTLE, Five Forces, ABC costing, CVP, DCF, scenario planning, enterprise risk; situational, servant, transformational, transactional, coaching, participative, MBO, delegation, continuous feedback. Before advertising any concept require mechanism, scenario, multiple defensible responses, operating/financial consequences, objective, reference case, assessment, debrief and independent review as applicable. Formal qualifications not implied.

Industry packs: current six (electronics, fabrication, food, plastics, medical devices, distribution) remain #155–160. D03 candidate sectors: automotive, aerospace, defence, industrial equipment, furniture, appliances, job shops, electrical switchboards, building products/prefab; beverage, pharmaceutical, chemical, cosmetics, paper/pulp, textiles, paints/coatings, cement; 3PL, e-commerce, cold chain, wholesale, spare parts, cross-dock, automated high-bay, regional distribution; refurbishment, repair, remanufacture, recycling, contract manufacture, custom fabrication/installation. Build sector rules, recipes, equipment, hazards, measures, case and art over shared primitives; no independent engine per sector. Automotive and chemical scope explicitly deferred previously.

Capstone under X06: fictional 48 employees, 1 plant and 1 warehouse, $8m revenue, 4% margin, 78% on-time, 6% rejects, 24% annual turnover, 52% concentration and delayed capital project; new larger contract. Require supervisor/plant/procurement/warehouse/commercial/finance/executive decisions on one company with ledger, capacity, skill, stock and market effects, equal comparison horizons and individual reasoning. Inputs are illustrative proposals, not a calibrated company.
