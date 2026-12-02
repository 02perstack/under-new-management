# Role review implementation map

## UI redesign scope

The current screen gives routine controls, contextual actions, and infrequent settings similar visual weight. Use **Live** and **Build** as the primary modes. Crew, Business, and Review open from Live. Preserve the selected entity and camera when switching.

| Location | Controls and information |
|---|---|
| Persistent header | Live and Build, shift clock, pause/run, compact speed picker, access to Crew, Business and Review, and a menu for Save, Load, Restart, settings, and help. |
| Floor status | Current commitment, delivery risk, and an exception count. Click the count to open the priorities drawer. |
| Floor canvas | Factory and selected route. One overlay picker for Flow, Capacity, Quality, or Logistics, with a contextual legend. |
| Left drawer | Priorities by default, searchable Orders on demand. Collapse it to widen the factory view. |
| Right inspector | Selected order, worker, machine, or queue. Show cause, affected commitments, linked entities, and relevant actions. Put irreversible or costly actions behind an explicit cost preview and confirmation. |
| Build mode | A temporary palette for station placement, rotation, blueprints, partial-cell copy/paste, cost, conflicts, access preview, undo and redo. |
| Crew | Shift plan, qualified cover, training, breaks, hiring, and delegation limits and history. |
| Business | Customers, bids, purchasing, products, cash, expansion, and scenario selection. |
| Review | Shift results, Ghost side-by-side comparison, order evidence, follow-up decision, and exports. |
| Settings and onboarding | Text scale, keyboard focus and remapping, contrast, reduced motion, and audio. Teach brief → plan → run → intervene → review in a playable first shift. |

For narrower windows, show one drawer at a time and preserve the factory canvas. Give each view one prominent next action. Keep secondary actions quiet and use labels plus symbols for state. Avoid opening a new modal for each step in an investigation.

### Sims-inspired additions

- **Direct interaction:** Click a worker portrait, machine, batch, or queue to open its context. Offer Centre camera, highlight the entity, and provide Back when following a linked entity. Keep the world visible during investigation.
- **A floor worth watching:** Show pickup, transport, setup, processing, queueing, inspection and handoff through distinct silhouettes, animation and optional sound. Show task and next assignment only when known. Preserve qualified worker autonomy under the player's rules.
- **People worth remembering:** Give named workers goals and short workplace stories tied to mentoring, qualification, responsibility and operational decisions. Keep routine actions available through Crew and Business.
- **Creative construction:** Add a searchable catalogue, style options for signs, surfaces and workbenches, partial-cell blueprints, and zones for receiving, inspection, storage and training. Show footprint, access, cost, coverage and requirements before placement. Keep decoration cosmetic unless it changes a physical condition.
- **Growth with a sense of place:** Give sectors and later sites distinct work and team challenges. Provide a site and trading-partner overview with a return path to the same floor selection.
- **Short playable episodes:** Teach one decision at a time using an authored shift, a named character and a clear commitment. Let players pause, speed up and investigate while waiting. Preserve open-ended campaign and practice play.

Verify that a new player can open a queue, identify a delayed order and inspect a credible response without losing their place. Also test placing and undoing a partial cell, finding a qualified backup, explaining a Ghost result, and completing onboarding with keyboard navigation and enlarged text. This section defines the target layout.

The 628 role reviews share operating needs. Implement each shared feature once and use role-specific scenarios, evidence and decisions to test it.

| Review groups | Shared design | Acceptance evidence |
|---|---|---|
| 1, 4, 12, 13 | Decision brief with commitments, capacity, cash, risk, and customer history | A manager can open an exception, see the affected orders, compare responses, and reconcile the cash consequence. Shift priorities now links overdue work, shortages, queues and rework to order history. Decision briefs and cross-linked commercial and finance evidence remain open. |
| 2, 3, 6, 7, 8, 14, 16 | Physical production, assets, materials, assurance and product revision evidence | Identify a constraint, follow a batch, choose a cause-specific response, and verify its result. Add finite buffers, tooling, sampling, disposal and rework costs, and separate safety and environmental controls. |
| 5, 11, 15, 17 | Project gates, staffing and authority, adoption, and benefit tracking | A team plans coverage, manages exceptions under stated authority, commissions an expansion and verifies the benefit. Current commissioning, crew planning and containment cover part of this. |
| 9, 10 | Scenario inputs, provenance, incident and change evidence, reproducible trials | An analyst reproduces a named comparison, identifies which orders changed, and tests independently selected stresses. IT scenarios need their own rules before being used for role-specific training. |
| 18 | Industry cases built on shared systems with explicit specialist constraints | Each case supplies its own brief, workflow, constraints, decision, and debrief. Specialist reviewers validate what transfers and what requires dedicated modelling. |
| All groups | Readable floor, coherent navigation, keyboard and text accessibility, optional motion and audio, hands-on onboarding | A fresh player completes a shift and explains a Ghost result without coaching. Verify controls across supported screen sizes and include players with accessibility needs. |

Use **Your First Shift Away** as an integration case: book a customer commitment, plan qualified cover, delegate purchasing and quality, respond to a late kit and fit failure, then explain the trade-off using a paired run. Test initial conditions, recovery and saved-game continuity. A clean Windows installation, fresh-player sessions and workplace calibration each need their own evidence.
