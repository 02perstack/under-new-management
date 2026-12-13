# Under New Management: A Matter of Process — master project brief

Status: accepted direction plus explicitly labelled implementation proposals. The user authorised moving from planning into building on 13 November 2026 and chose Work in Motion as the name. Earlier builds and audits use Factory / Fork. On 5 December 2026 the owner selected Under New Management: A Matter of Process as the new public product name. Preserve historical names and identifiers where necessary for source provenance, links, packages and save compatibility. The naming decision is not a trademark clearance opinion.

## Public-access mission — 5 December 2026

The owner intends to distribute the game free of charge and make practical management education accessible across languages, industries and countries, particularly where relevant learning resources are difficult to access. Respect for workers, shared knowledge and safer, more effective workplaces guide that ambition. Broader language coverage, accessible distribution and local practitioner review require scoped delivery and validation through Cairn. This mission is not an approval of additional V1 features, an accreditation claim or evidence of learning or safety outcomes. Existing scope and release decisions remain authoritative.

## 1. Product intent

Create a highly enjoyable, usable isometric manufacturing-management game. Its operating behaviour should demonstrate thoughtful management and improvement principles. The player builds an organisation capable of keeping commitments, not simply a collection of productive machines. The first audience is factory/management-game players; experienced operations managers should recognise the trade-offs.

Priorities, in order: difficult operating problems; managing a living team; growing a business; beautiful and efficient layouts. Tone: demanding but forgiving, with pause, recovery options and unrestricted sandbox. Harder settings can permit business closure. Simulation rules remain consistent across difficulty settings.

## 2. Accepted decisions

- Owner-manager role with increasing delegation.
- Isometric presentation, overhead control and a physical owner character.
- Three starting conditions: empty site, small functioning business, struggling inherited operation.
- Fictional modular manufacturing spanning multiple sectors.
- Shared manufacturing foundations plus specialist sector branches.
- Both custom job-shop and repeat production, introduced progressively.
- Configurable products built from compatible modules, materials and specifications.
- Order-board work plus ongoing customer relationships and negotiable contracts.
- Sector expansion through demonstrated readiness and development projects.
- Named employees with skills, ambitions, relationships and selective personal stories.
- Gradual appointment of leads/managers with defined responsibility and authority.
- Player sets priorities, staffing and rules; qualified workers and supervisors organise daily work. Direct overrides remain possible.
- Workplace trust, mentoring, communication, competing targets and life events have coherent consequences.
- Difficulty-dependent recovery and bankruptcy outcomes.

The user accepted recommended options for questions 13–17 collectively. Remaining unasked details below are proposals, not user-approved facts.

## 3. Design principles

1. Make causality inspectable. Every significant delay or loss has a traceable chain of events.
2. Let methods work through mechanisms. A tidy tool area reduces modelled search or handling; no universal 'Lean bonus'.
3. Distinguish current state, available evidence and player knowledge.
4. Preserve flow and customer value as whole-system concerns. Busy resources are not inherently successful resources.
5. Treat employees as knowledgeable participants with agency, not interchangeable efficiency multipliers.
6. Make delegation reduce repetitive player effort. Managers act on their actual information, objectives and authority.
7. Keep improvement contextual. There is no universal optimum layout or policy for all product mixes.
8. Make failure understandable and recoverable at default difficulty.
9. Keep simulation independent of rendering, UI speed and camera state.
10. Prefer a small complete, tested operating loop over disconnected feature breadth.

## 4. Gameplay structure

Core loop: observe commitments and performance → investigate constraints → consult people → propose change → experiment → implement → monitor results. Short-loop satisfaction comes from visible work movement and cleared queues. Medium-loop satisfaction comes from solving an operating problem and growing team capability. Long-loop progression adds products, customers and organisational complexity.

Proposed first campaign chapter: a functioning small workshop with eight understandable orders and a poorly positioned assembly operation. Subsequent chapters introduce variation, setups, rework, maintenance and competing commercial commitments one at a time. Empty-site and turnaround starts must teach through different entry experiences while sharing the same rules.

## 5. Manufacturing model

Represent products through versioned bills of materials, compatible components, routes, quantities and quality requirements. Distinguish consumable stock, WIP, finished goods, scrap and rework. Model time for setup, processing, transport, waiting and inspection. Equipment must have explicit capacity, service points, required skills and availability.

Future routing supports alternate qualified resources and operation dependencies. Assembly consumes required components together. Lot sizing affects changeovers, WIP and responsiveness. Product configuration must validate manufacturability rather than silently inventing recipes. Sector capabilities must reuse shared foundations and clearly state specialist environmental, tooling and qualification needs.

## 6. Space and layout

Initial proposal: grid-aligned placement with isometric rendering, readable footprints and clear service access. Add safe placement previews, cancel, undo, rotation, copy/paste and saved cell blueprints before complex building tools. Surface walking distances and material movement through optional overlays.

Physical obstruction must match pathfinding. Later logistics can add aisle widths, vehicle access, transport capacity, utilities and maintenance clearances. Relocation should have cost and interruption where those effects are represented. Multi-floor construction, free rotation and outdoor networks are deferred design decisions.

## 7. People and leadership

Maintain distinct facts for skill evidence, qualifications, authority, availability, experience and preferences. Training consumes capacity and money before benefits arise; later versions require mentors, practical evidence and qualified assessment. People may propose improvements, disagree constructively and identify risks management has missed.

Trust and reactions must arise from explainable events. Avoid hidden personality penalties, deterministic stereotypes or treating personal circumstances as moral shortcomings. Personal stories should deepen attachment without overwhelming manufacturing decisions. Supervisors coordinate work within explicit authority; unresolved conflicts should surface with reasons.

Owner movement is an optional observation and conversation layer. Do not require walking to perform ordinary management UI tasks. Do not add magical productivity auras. Mandatory presence for particular events remains an open design question.

## 8. Commercial model

Separate revenue, contribution, operating profit, cash and asset investment. Explicitly account for materials, wages, overhead, inventory, debt, purchasing and payment timing when introduced. Customer requests specify scope, quantity, acceptable quality, delivery dates and commercial conditions. Quotes and schedule promises should draw on capacity assumptions.

Changes require visible impact on scope, delivery and cost. Long-term relationships develop through service and communication. Growth must create trade-offs in cash and organisational capacity. Banking, taxation and legal detail should remain fictional and bounded rather than pretending to represent real jurisdictions.

## 9. Improvement foundations

Lean/TPS: customer value, flow, pull, visible problems, quality at source and respect for people. Kaizen/PDSA: small experiments, study of results and refinement. Six Sigma/DMAIC: define problems, establish trustworthy measurements, investigate causes, test changes and sustain results. TOC: identify the system constraint, improve its effective use, align other work, elevate when needed and reassess. Project management: objectives, stakeholders, scope, dependencies, budget, risk, commissioning, adoption and benefits.

Additional candidates requiring focused research before mechanics are locked: queueing theory, Little's Law, setup reduction/SMED, standard work, visual management, poka-yoke, SPC, measurement-system analysis, TPM, reliability-centred maintenance, FMEA, systems thinking, human factors, situational leadership and strategy deployment. Do not claim these are all implemented or suitable without examination.

Methods should not always agree on local metrics. A player must be able to explain why a proposed change suits this operation. Do not imply certification, endorsement or full professional competence from playing the game.

## 10. Ghost mode

Fork full model state at a defined instant. Preserve baseline policies, resource states, cash, jobs and people. Let the alternate timeline carry explicit changes and their costs. Compare at the same time horizon and include incomplete work, lateness, cash, stock and resource demand. Never compare one branch after 200 minutes with another after 300 without explaining the mismatch.

The prototype is deterministic. Future randomness must separate external demand/disruption streams from action-dependent draws so divergent actions do not accidentally change unrelated external events. Repeated paired trials, uncertainty bounds, warm-up and sensitivity are later requirements before analytical claims. Baseline is a counterfactual model, not proof of real-world causation. Player knowledge of future events and campaign limits on forking need a deliberate design decision.

## 11. Usability and presentation

Aim for a readable miniature industrial world, expressive but restrained characters, distinguishable equipment and satisfying material movement. Support tooltips, clear state changes, a concise reason inspector and optional overlays. Avoid overwhelming default views with charts. Complex information should be discoverable from the affected job, person or resource.

Use text and shape in addition to colour. Plan adjustable text size, reduced motion, pause, remappable controls and sound sliders. Every mandatory control must be reachable without precise timing. Investigate camera occlusion, front/back selection, rotated machines and dense layouts with actual user tests. Sound should communicate operation, disruption and completion without becoming a constant alarm wall.

## 12. Integrity and metrics

Define units, time basis and aggregation for every metric. Conservation checks cover items, batch quantities, money and unique resource assignments. Finite resources cannot be double-counted. Missing evidence stays unknown. Rework cannot create product without consuming time/material. Final production is distinct from paid sales once dispatch/payment are introduced.

Save version, rules version, scenario version and random-stream states must be explicit. Fail safely on incompatible saves. Keep core computations reproducible and independently testable. Performance targets must be measured on target hardware, not asserted from an empty scene.

## 13. Technical direction

Provisional first target: Windows desktop, Godot 4, procedural 2D isometric rendering. This is an implementation choice for quick playtesting, not a user-locked platform or final art pipeline. Maintain a headless operating model, explicit command boundaries and serializable state. Prefer data-driven content after one complete loop is verified. Do not import entire existing repositories; evaluate reusable logic, dependencies and licences individually.

Later technical decisions: 2D versus 3D asset pipeline, supported hardware, maximum factory scale, threading, modding, shared scenarios and distribution. Multiplayer, cloud accounts and telemetry are not first-loop dependencies.

## 14. Milestones and acceptance

M0 — First Shift (current): one floor, three process types, four people, eight orders, editable layout, skill-based allocation, carrying time, release limits, training, cash, save/load and deterministic comparison. Test headlessly and inspect the real rendered application.

M1 — Usable factory building: robust undo, placement validation, selection, layouts, route visibility, differentiated machinery, smooth movement and informative inspectors. Acceptance: new players can build, diagnose and improve without developer guidance.

M2 — Operational depth: batches, setups, alternative routings, material stock, transport capacity, rework and maintenance. Add one subsystem at a time with conservation and known-case checks.

M3 — Living organisation: conversations, staff suggestions, training evidence, authority, leads and manageable delegation. Acceptance: delegation reduces routine actions and its decisions remain explainable.

M4 — Business and progression: multiple starting conditions, product configuration, markets, customer relationships and expansion projects. Balance recovery and challenge through playtests.

M5 — Experimentation and workplace relevance: paired uncertainty runs, scenario assumptions, exports and documented validation scope. Do not market the game as a validated digital twin without operation-specific evidence.

## 15. Validation strategy

Separate model correctness, numerical consistency, usability, fun and management authenticity. Use invariant checks, worked cases and regression tests for core rules. Use fresh-player sessions for learnability. Use experienced operators to review scenario plausibility and explanations. Record uncertainty and disagreement rather than silently tuning results to a preferred philosophy.

Initial automated evidence: deterministic replay, unique job reservations, cash reconciliation, all orders completing, training duration, WIP limit, reachable service tiles, changed layout affecting travel, isolated fork state and save/load continuity. No amount of passing tests establishes that players enjoy the game; collect that evidence directly.

## 16. Remaining decisions

Final name and branding; exact sector catalogue; art pipeline; session length; map scale; camera rotation; product editor boundaries; relationships detail; human-factors calibration; scenario progression; difficulty economics; disruption frequency; audio; controller support; modding; accessibility targets; multiplayer; commercial release model; staffing/budget; distribution and support. Use current defaults only where necessary for a bounded milestone and record changes here.

## 17. Master continuation prompt

Continue Under New Management from the existing working project. Read this brief and README first, inspect the current simulation and tests, and preserve accepted user decisions. State the next bounded milestone and its acceptance criteria. Implement complete gameplay paths rather than isolated screens. Keep operating rules independent of rendering and test resource conservation and state persistence whenever affected. Preserve deterministic comparisons, explain changes in operating terms, and label illustrative assumptions honestly. Do not silently claim future features as implemented. Treat the current procedural assets as a prototype art direction. Validate in the actual game and report both checks performed and limitations. Improve usability and enjoyment alongside technical depth; do not add named management methods as unexplained numerical bonuses. Update this brief and README to match the delivered behaviour.

## 18. Research starting points

These sources informed the planning conversation, not a claim of exhaustive market study:

- Toyota Production System: https://global.toyota/en/company/plant-tours/production-system/
- Lean Enterprise Institute: https://www.lean.org/explore-lean/what-is-lean/
- ASQ DMAIC: https://asq.org/quality-resources/dmaic
- Deming PDSA: https://deming.org/explore/pdsa/
- TOC five focusing steps: https://www.tocinstitute.org/five-focusing-steps.html
- PMI project-management foundations: https://www.pmi.org/
- Factory-game interaction references: https://wiki.factorio.com/Blueprint and https://coigame.com/

Future research should create a traceable matrix of source → principle → mechanic → test → limitations. Evaluate competing approaches and avoid claims that all market-leading programs have already been studied.
