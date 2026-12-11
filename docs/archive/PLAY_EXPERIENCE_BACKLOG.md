# Work in Motion play experience backlog

> **Archived 2026-12-03.** Superseded by [BACKLOG.md](../BACKLOG.md) (development work) and [V1_RELEASE_CHECKLIST.md](../V1_RELEASE_CHECKLIST.md) (person checks). Kept for history; links to files that no longer exist are left as they were.

Baseline: r34. The 100 entries keep their review rank. Each is open until its specific acceptance check has evidence in the [playtest checklist](PLAYTEST_CHECKLIST.md) or release ledger (`RELEASE_LEDGER.md`, in git history). Several build on features already shipped in r34.

Use these entries within the corresponding [design backlog](DESIGN_BACKLOG.md) packages. Implement and verify shared workflows once. A single run can close several related entries when it demonstrates each check. PX-001 is the integration milestone for the first polished scenario. Use the individual entries as acceptance checks for that journey and apply the resulting patterns across modes.

## 1–10 · Highest-impact improvements

Shared work: AUD-04, AUD-05, AUD-06, AUD-08, AUD-10, AUD-11.

| ID | Improvement | Acceptance check |
|---|---|---|
| PX-001 | Finish The Rush Order as the showcase from campaign map through floor, results and replay. | Run the complete journey on Windows and Web. The brief, live commitment, final outcome and replay all refer to the same two customer promises. |
| PX-002 | Give the player a consequential operating choice in the first 90 seconds. | Time a fresh player from entering the scenario to committing to a plan. They can name the promise and trade-off before time advances. |
| PX-003 | Give the factory most of the screen with a compact HUD, one-click drawers and badges for important alerts. | Live opens with the floor clear, secondary panels closed and time, cash, main promise and playback controls reachable. Alerts identify the affected drawer. |
| PX-004 | Answer why production stopped in two selections or fewer. | From a warning or stalled object, reach the immediate cause, affected work and available response within two deliberate selections. |
| PX-005 | Make one batch visually traceable from receiving through dispatch. | Follow one identified batch across storage, pickup, transit, processing, queues and dispatch. Its current location and state remain findable at normal zoom. |
| PX-006 | Make Ghost a signature side-by-side plan comparison. | Baseline and trial show identical elapsed time, paired commitments, decisive events and the cost or service difference. The player can explain what changed. |
| PX-007 | Make Build satisfying with responsive placement previews, copy, rotation and atomic undo. | Reconfigure a populated work cell and reverse each committed edit in a single undo step. Invalid previews leave the site and cash intact. |
| PX-008 | Give the crew personalities grounded in operating evidence. | Workers offer recognisable advice in their own voices and point to a real observation, skill gap or production event. The player can inspect the evidence. |
| PX-009 | Make Sandbox interactive first, with a live site preview and JSON under advanced tools. | Create and validate a factory from visible controls. Advanced import/export round-trips the same layout and assumptions. |
| PX-010 | Close the shift with a decisive result and a replay that retains the previous outcome. | See which promises were kept, the biggest trade-off and the next action immediately. Starting a replay preserves a labelled previous result for comparison. |

## 11–20 · Navigation, menus and decisions

Shared work: AUD-01, AUD-04, AUD-05, AUD-08, AUD-11.

| ID | Improvement | Acceptance check |
|---|---|---|
| PX-011 | Pin the active customer promise, including in authored scenarios. | The Live view shows the chosen order, due time and current risk. Selecting it opens the matching order. Authored cases can designate their own commitment. |
| PX-012 | Make alerts open the affected entity and a relevant action. | Trigger stock, staffing, quality and equipment alerts. Each takes the player to the affected item and an available response or an explanation of who can act. |
| PX-013 | Reuse one inspector pattern for orders, machines, batches and people. | Each presents identity, status, cause, evidence and actions in a consistent order, with navigation between related entities. |
| PX-014 | Restore the full investigation context on Back. | A nested investigation returns to the previous entity, selection, camera, scroll and keyboard focus. |
| PX-015 | Give Live, Build and Review layouts suited to their jobs. | Live emphasises the floor and commitments, Build prioritises tools and placement, and Review opens on the result with detail available. Mode changes preserve useful context. |
| PX-016 | Group Business by decisions the player can make. | Buying, hiring, bids, projects and financing are easy to locate by intent. Actions show eligibility, cost and immediate consequence. |
| PX-017 | Make the campaign map directly interactive. | Select sites or chapters from the map by mouse and keyboard. Map selection, briefing and launch agree. |
| PX-018 | Make the workshop library searchable and scannable. | Find a case by problem or role. Cards show purpose, estimated duration, difficulty and focus before launching. |
| PX-019 | Enrich Continue with save metadata, thumbnail and backup status. | From title, distinguish mode, site, shift, time and last save for the recommended file. A recovered backup is clearly identified and resumes the displayed state. |
| PX-020 | Handle cancellation and return safely across modes. | Cancel setup, import or a replacement confirmation and return to the invoking screen. An active shift and its save remain intact. |

## 21–30 · Art direction, animation and status

Shared work: AUD-04, AUD-08, AUD-09.

| ID | Improvement | Acceptance check |
|---|---|---|
| PX-021 | Finish one hero workshop with consistent stylised art, scale and lighting. | Capture the opening and a busy minute at default zoom. Materials, shadows, furnishings, people and active work fit one visual style and remain legible. |
| PX-022 | Give each sector a distinct industrial silhouette and environment. | Identify sectors from unlabelled floor captures using equipment shapes, fixtures and materials as well as colour. |
| PX-023 | Give equipment tiers distinct shapes that communicate the upgrade. | Place each tier side by side. Players can see the changed tooling, capacity or automation and confirm the actual benefit in the inspector. |
| PX-024 | Make crew role and progression legible at play zoom. | Distinguish the owner, operators, leads and trainees through silhouette, workwear, tools or readable markers. Role cues also work without colour. |
| PX-025 | Animate batch pickup, handoffs, putdown and workstation actions. | The material and worker move together at each handoff. Fast-forward and reduced motion retain a readable before and after state. |
| PX-026 | Give each major production process its own motion. | Cutting, assembly and inspection show distinct motion only while working. Outage, pause and idle states stop it correctly. |
| PX-027 | Make machine states recognisable on the floor. | At play zoom, distinguish working, starved, blocked, failed and serviced using a shared visual vocabulary with accessible equivalents. |
| PX-028 | Declutter dense station labels and overlapping alerts. | At the largest site and common zoom levels, the selected entity and urgent alerts stay legible without covering critical controls or neighboring stations. |
| PX-029 | Give title, campaign, Sandbox and Review distinct illustrations within one UI system. | Each screen signals its purpose through composition, illustration and information hierarchy. Buttons, icons, type and focus remain familiar across screens. |
| PX-030 | Offer cosmetic factory styles that reward ownership. | Change a finish or theme and save it. Costs, machine function, contrast and status cues stay consistent. |

## 31–40 · Build, logistics and Sandbox

Shared work: AUD-03, AUD-04, AUD-06, AUD-07, AUD-09.

| ID | Improvement | Acceptance check |
|---|---|---|
| PX-031 | Add a searchable equipment catalogue and compare view. | Filter by process, footprint or tier and compare speed, price, upkeep, staffing and ports before placing equipment. |
| PX-032 | Offer editable starter cells. | Place a sample cell and adjust its equipment, orientation and logistics. The starter obeys the same placement and cost rules as manual construction. |
| PX-033 | Make partial blueprints atomic across machines, orientations and compatible local links and zones. | Duplicate a selected sub-layout into a second location. Compatible links rotate with it. Conflicts are previewed and one undo reverses the complete paste. |
| PX-034 | Preview the impact of placement, rotation or removal. | Before committing, see footprint, cost, connectivity, access and affected work. The preview agrees with the committed result. |
| PX-035 | Resolve overlapping object selection and allow cycling. | With several objects projected onto the same screen area, select each intended object by mouse and keyboard. Show which object is active. |
| PX-036 | Route belts directly with endpoint validation and explicit fallback. | Draw and edit a path, see direction and compatible service points, and confirm what happens when a path fails or a batch falls back to manual handling. |
| PX-037 | Put logistics diagnosis on the selected belt, link or aisle. | Select the object to see queues, throughput, contention and affected work. The information agrees with recorded transfer events. |
| PX-038 | Model constrained crossings and priorities with comparable evidence. | Two layouts with the same orders show how crossing design and priority change waiting and routing. The result identifies the relevant crossings. |
| PX-039 | Offer useful Sandbox goal presets. | Start with layout efficiency, logistics, staffing, disruption or another supported objective. Edit the preset and retain its metric definitions after save and reload. |
| PX-040 | Give Sandbox an actionable visual preflight. | Find invalid endpoints, unreachable work, clearance issues or missing qualifications. Select each warning to highlight its location and correct it before the run. |

## 41–50 · Crew, responsibility and leadership

Shared work: AUD-02, AUD-04, AUD-07, AUD-08, AUD-11.

| ID | Improvement | Acceptance check |
|---|---|---|
| PX-041 | Build a roster board for tasks, qualifications, absences and coverage. | Identify who is working, who is available and who covers each station without opening four individual profiles. |
| PX-042 | Forecast qualified coverage gaps next shift. | Planned absences, training and reserved work show the time of each coverage gap and eligible replacements. |
| PX-043 | Delegate by responsibility with limits and a named backup. | Set a qualified delegate, spending or authority limit and fallback. Simulate an absence and verify the backup observes the same rules. |
| PX-044 | Give every delegated action an audit trail. | Inspect who acted, when, what authority they used and what order, budget or decision changed. |
| PX-045 | Compare paid training, supervised practice and deferral. | Before choosing, see qualification timing, wage or course cost, lost production time and shift coverage. Review the observed impact afterward. |
| PX-046 | Schedule sign-off windows. | Allocate candidate and assessor time, warn about conflicts and record completion or a missed window in the roster and shift history. |
| PX-047 | Give the player a qualified handover decision during interruption. | Compare waiting with an authorised handover. Existing material and work stay consistent and the choice appears in the event trail. |
| PX-048 | Show visible effects of workload, fatigue and experience. | The floor and roster display meaningful changes in availability, task speed or error exposure that are traceable to the model. |
| PX-049 | Make floor walks useful for diagnosis and relationships. | A visit or conversation uncovers a timely observation, explanation or crew concern connected to a current operating choice. |
| PX-050 | Write leadership cases with multiple credible approaches. | Coach, delegate or intervene directly in comparable conditions. Each route has a plausible benefit and cost documented in the debrief. |

## 51–60 · Campaign, growth and commercial decisions

Shared work: AUD-04, AUD-05, AUD-08, AUD-09, AUD-11.

| ID | Improvement | Acceptance check |
|---|---|---|
| PX-051 | Make all three campaign starts distinct in the first minute. | Empty Site begins with a layout/cash choice, Functioning Shop with an improvement/service choice, and Turnaround with a recovery priority. |
| PX-052 | Give each chapter a new management responsibility. | A chapter changes what the player plans, approves, delegates or monitors. Its result demonstrates the new responsibility in action. |
| PX-053 | Preserve achievements, staff and customer story, and replay on the campaign map. | The map recalls meaningful milestones after save/reload and opens completed chapters for replay while retaining earned progress. |
| PX-054 | Make the finale reflect earlier operating choices. | Play two materially different histories. Relevant staffing, project, customer or quality decisions change the finale briefing or conditions and are visible in the result. |
| PX-055 | Unlock capabilities when an operating need makes them useful. | A new machine, process or authority answers a visible constraint and the player can see why it is now available. |
| PX-056 | Offer competing investment choices with different payoffs. | Under a limited budget, compare two viable purchases or projects using capacity, cash, resilience and commissioning implications. |
| PX-057 | Show the impact of accepting a bid and compare quote with actual. | Preview labour, machine load, materials, due date and cash implications. After fulfilment, reconcile the estimate with the actual cost, time and margin. |
| PX-058 | Give customers persistent relationships. | A promise kept, renegotiated or missed has a visible, traceable effect on later terms, trust or opportunity. |
| PX-059 | Make cash timing visible and warnings actionable. | Cash forecasts distinguish earned revenue from receipts and upcoming payments. A shortage warning identifies its date, cause and available action. |
| PX-060 | Make commissioning a capability project. | Plan dependencies, owner, downtime, acceptance criteria and readiness. Prove the capability in operation and review the benefit after launch. |

## 61–70 · Ghost, production and readable results

Shared work: AUD-03, AUD-04, AUD-06, AUD-07, AUD-09, AUD-10.

| ID | Improvement | Acceptance check |
|---|---|---|
| PX-061 | Compare more than two named Ghost variants. | Run three or more named plans under the same horizon and input schedule. Export and replay retains names and results. |
| PX-062 | Make changes and shared assumptions visible. | Before and after a run, inspect which inputs differ, which are held fixed, the horizon and the provenance of assumptions. |
| PX-063 | Add a linked event timeline to results. | Filter key events and jump from a delivery, outage, handoff or shortage to the matching order, resource and floor location. |
| PX-064 | Locate the constraint on the floor and identify its cause. | Demonstrate starvation, blockage, qualification shortage and limited processing capacity. The floor and report distinguish them and show the evidence. |
| PX-065 | Explain release, dispatch and assignment as separate rules. | Change each independently. A test case shows which work is allowed onto the floor, which eligible order goes next, and who takes it. |
| PX-066 | Give subassemblies independent production and staging. | Produce and stage components separately, then consume their tracked quantities at the parent operation. Missing components appear as a visible cause of waiting. |
| PX-067 | Report timed flow measures for unfinished work as well as shipped work. | Reconcile processing, queue, handling and other wait time at the chosen horizon. Open batches are counted and identified. |
| PX-068 | Show where a recommendation reverses. | Vary one input around an observed threshold and display the tested values, outcomes and uncertainty that change the preferred plan. |
| PX-069 | Let players adopt a successful Ghost trial and plan follow-up. | Apply selected changes with disclosed cost and downtime. Store the comparison and schedule a later review against the baseline. |
| PX-070 | Lead Review with the outcome and decision before detailed analysis. | At first glance, see which commitments were kept, what mattered most and the next choice. Detailed measurements and exports remain easy to find. |

## 71–80 · Training that plays like a game

Shared work: AUD-06, AUD-07, AUD-09, AUD-10, AUD-11.

| ID | Improvement | Acceptance check |
|---|---|---|
| PX-071 | Give every core case at least two credible responses. | Each case has documented starting information and two feasible choices with different advantages, costs or risks under a shared scenario. |
| PX-072 | Compare the player's prediction with the result. | Record an expectation before intervention. The debrief shows the prediction, measured result and a prompt to explain the difference. |
| PX-073 | Create a case with a tempting upgrade away from the constraint. | A plausible local upgrade improves its station metric. Players can use Ghost to discover where the real limit is and compare the system outcomes. |
| PX-074 | Teach setup reduction and smaller batches through a decision. | Compare at least two lot sizes with and without setup improvements. Show the effect on queueing, service and productive time. |
| PX-075 | Show a repeat failure after rework. | Reworking a batch can save one promise while leaving a recurring cause visible. A preventive response can be tested under comparable conditions. |
| PX-076 | Test corrective action across shifts. | Assign an owner and follow-up measure. Verify that an early review cannot close it and later evidence determines whether it holds or needs reopening. |
| PX-077 | Teach design verification separately from diagnosis of an existing process. | One case evaluates a new design against declared requirements. A second uses observed events to test causes and improve an existing process. |
| PX-078 | Create a case where a local incentive backfires. | Improving the rewarded local metric can worsen service, work-in-process or cash. The debrief traces the causal sequence and offers a balanced alternative. |
| PX-079 | Give facilitators role-specific evidence and a rubric. | Operations, quality, logistics, people and finance participants receive relevant evidence and can reconcile their decisions in one debrief. |
| PX-080 | Add an independent learning transfer exercise. | A learner applies a principle to a different case with reduced guidance and explains their choice using observed results. |

## 81–90 · Accessibility, sound and feedback

Shared work: AUD-04, AUD-08, AUD-12.

| ID | Improvement | Acceptance check |
|---|---|---|
| PX-081 | Complete the core journey using keyboard alone. | Start, navigate the floor, select a target, build, run, inspect, review, save and resume using the keyboard. |
| PX-082 | Unify focus and restore it across menus, dialogs and drawers. | Focus is visible, order follows the screen, dialogs keep navigation within their controls, and closing returns focus to the invoking action. |
| PX-083 | Reflow layouts for larger text, small windows and high DPI. | At supported extremes, important text and controls remain legible, reachable and unclipped across title, Live, Build, Sandbox and Review. |
| PX-084 | Add non-colour equivalents for status and warnings. | Distinguish operation, hold, outage, selection and severity in greyscale with readable icons, shapes or text. |
| PX-085 | Preserve operational information in reduced motion. | Every important movement or animated alert has a stable equivalent for batch position, work state and urgency. |
| PX-086 | Complete remapping prompts, conflict handling and reset. | Remap an action, resolve a conflict, verify all visible shortcuts update, then reset and confirm the defaults after relaunch. |
| PX-087 | Give distinct alerts distinct sounds and matching visible cues. | Identify urgent fault, completion, delivery and interface events by ear. Muted play provides equivalent meaning and timing. |
| PX-088 | Layer sound around the factory and camera. | At different zooms and locations, active machines and movement build a coherent soundscape. Busy shifts remain intelligible and volume controls work independently. |
| PX-089 | Give the score adaptive transitions and shift-to-shift variety. | Title, planning, active work, disruption and results transition smoothly. A long session avoids an obvious short repeat and respects audio settings. |
| PX-090 | Perform audible QA on exact releases. | Listen on Windows and Web through title, shift and results. Verify channel controls, browser audio unlock, persistent mute, absence of clipping and visible substitutes for alerts. |

## 91–100 · Acceptance with players and exact builds

Shared work: AUD-01, AUD-05, AUD-06, AUD-08, AUD-10, AUD-11, AUD-12.

| ID | Improvement | Acceptance check |
|---|---|---|
| PX-091 | Observe blind first sessions. | Give fresh players the build and a starting goal, then record time to first choice, navigation errors, prompts required and the player's explanation of their plan. |
| PX-092 | Measure voluntary replay. | Observe whether players choose to replay after results and what change they want to test. Record both replays and reasons to stop. |
| PX-093 | Observe real stoppage diagnosis. | During a believable stoppage, record the player's first click, total steps, diagnosis and proposed response without coaching. |
| PX-094 | Test two credible strategies per campaign origin and look for dominant play. | Compare at least two viable plans under identical conditions for each origin. Report service, cash and risk, and investigate a plan that consistently wins every measure. |
| PX-095 | Regress crowded Build controls and placement. | In a dense site, select and rotate objects, route links, inspect overlaps and undo a compound edit at several zooms and supported window sizes. |
| PX-096 | Verify the exact Windows ZIP through actual controls on a clean system. | Extract and launch from a normal path, play, save, quit, resume and recover a backup on a separate Windows setup. Keep version and input evidence. |
| PX-097 | Verify parity on the frozen Web export. | Use the exact ZIP at its hosting subpath. Cover core play, settings, persistence, import/export, Ghost, sound, keyboard and report expected platform differences. |
| PX-098 | Exercise destructive and invalid paths with isolated data. | Use disposable saves and imports to test malformed data, interrupted writes, recovery, destructive confirmations and cancelled work without affecting player data. |
| PX-099 | Measure maximum-site FPS and control responsiveness. | Record frame rate, frame time and responsiveness for representative 24×24 play, editing and comparisons on Windows and Web. Compare against recorded hardware and a fixed workload. |
| PX-100 | Observe an independent facilitator session. | A facilitator runs the workshop with the supplied materials, records interventions and learner explanations, and observes performance on a second case. |

## Integration order

1. Make the showcase journey work end to end. Start with PX-002 through PX-006 and PX-010 as the critical path. Bring the finished workshop and animation from PX-021, PX-025 and PX-026 into that same case.
2. Apply the shared inspector, placement and result patterns across Sandbox, campaign and workshops. PX-007, PX-009, PX-013, PX-034, PX-040, PX-063 and PX-070 share those systems.
3. Collect the exact-build and independent evidence in PX-090 through PX-100. Use the [external playtest procedures](PLAYTEST_CHECKLIST.md) for fresh-player and facilitator sessions. Keep local scripted evidence labelled with the build, inputs and test scope.
