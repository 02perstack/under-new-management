# Under New Management: A Matter of Process workshop pack

Use these single-shift cases with managers, supervisors, and executives. Allow 30–45 minutes per case. On Windows, extract the ZIP and open **UnderNewManagement.exe** with its PCK beside it. From the title choose **Train others → Workshop scenarios**, select the case, then choose **Start selected case**. For a custom case, use **Business → Workplace scenario import → Open scenario JSON…**, select the file, then choose **Start scenario**. Both routes capture a Ghost baseline at the opening minute. The cases use illustrative costs and timings. Some define their own roster.

1. **Brief (5 minutes).** Assign roles: operations owns delivery, supply owns stock, quality owns containment, and finance owns cash. Give each role its own concern. Ask the group to agree on two measures and one constraint before making a change.
2. **Predict (5 minutes).** Write the intervention, why it should work, what it could worsen, and what result would change your mind. Record the baseline minute.
3. **Run (10 minutes).** Advance both timelines to the same minute. Pause once to inspect an order history and a queue. Repeat from a fresh import with a second plausible intervention.
4. **Debrief (10 minutes).** Compare delivery, open orders, quality, stock, receivables and cash as relevant. Trace one result to an event. Ask which assumption matters most and which information was missing.
5. **Transfer (5 minutes).** Choose one small real-world test, its owner, check-in date, and measures. Treat the scenarios as discussion exercises. To use them for operational planning, replace illustrative inputs with observations and check the model against actual outcomes.

To check whether learning carries over to a new case, use the [transfer session facilitator pack](Transfer-Session.md).

| Case | Decision | Debrief |
| --- | --- | --- |
| [Your First Shift Away](first-shift-away.json) | Buy kits directly or delegate purchasing and manage an Assembly outage. | Did authority improve delivery? Which delays still needed a different response? |
| [The revised ETA](Revised-ETA.md) | Compare Standard and Express before a supplier disruption and a rush order. | When is the Express premium worthwhile, and which arrival would make it ineffective? |
| [The late kit](late-kit.json) | Order electrical kits immediately or protect cash and release only ready orders. Compare purchase timing and WIP limits. | Which commitments were held by stock, release, or capacity? If supplier lead time changes, does your preference change? |
| [The short delivery](short-delivery.json) | Check in a partial delivery, contain the uninspected units and decide whether to buy more or work around the shortage. | When did each load become usable? Which delay came from the supplier, receiving or inspection? |
| [Two Loads, One Dock](two-loads-one-dock.json) | Make room for a second shipment, verify a safety hold and plan around fixed carrier pickups. | Which delays came from receiving, warehouse space, Assembly or the carrier? Which commitment did each decision protect? |
| [Mixed Fleet](two-loads-mixed-fleet.json) | Follow the hand cart and forklift through separate loads and use Shipping to inspect their assignments. | Which load needs the forklift? Where does waiting for an occupied tile affect the delivery promise? |
| [Parts at the Bench](parts-at-the-bench.json) | Complete the enclosure and harness in parallel, reopen the restricted aisle and plan for a cancelled carrier. | Where did the cabinet wait? Which equipment could handle the enclosure and what did the pickup cancellation change? |
| [Night Shift Fabrication](night-shift-fabrication.json) | Hand the open cut to qualified cover after clock-in. Track the order across midnight. | What stayed with the order when the operator changed? Which hours generated wages? |
| [Industry Workshops](Industry-Workshops.md) | Sequence food packs, allocate mould tooling and schedule test coverage. | Compare delivery times, flow and cash for two approaches. |
| [Regional Supply Relay](Regional-Supply-Relay.md) | Compare waiting for the district depot transfer with buying a local buffer. | Which promise did the buffer protect, and what did it cost? |
| [Cash and preventive maintenance rehearsal](Cash-and-Maintenance.md) | Use Parts at the Bench to schedule inspection service before or after a booked receipt. | When did service actually start, and what happened to cash and customer promises? |
| [The wrong bottleneck](wrong-bottleneck.json) | Buy a third cutter, add Assembly capacity, or relocate Assembly and change the WIP cap. | Follow two late orders. Where was the actual constraint, and did it move? Was faster local output useful? |
| [Tempting upgrade, transfer and cover options](Tempting-Upgrade-and-Transfer.md) | Spend on Cutting or Assembly; then diagnose The short delivery with no hints; compare training, practice and deferral. | Which measure improved locally versus for the customer? What carried over to the new shop? Built, not yet proven. |
| [The fit check](fit-check.json) | Compare coaching or a fit fixture with containment and review. | What evidence connected complex setups to rework? What did intervention cost in downtime, cash, or delivery? How would you check the fix next shift? |
| [The cash commitment](cash-commitment.json) | Buy the kits needed for the larger contract or stage purchases around receipts. | When did cash leave and arrive? Which orders shipped but were still unpaid? Was the revenue opportunity financeable? |

For cross-functional training, let each person inspect one perspective first, then ask them to share evidence before the group decides. Score the four criteria below for each run. Discuss differences in reasoning before comparing scores.

| Criterion | 0 | 1 | 2 |
| --- | --- | --- | --- |
| Prediction | Missing or entered after the run | Directional prediction made before running | Names a commitment or measure, the expected change, and a condition that could reverse it |
| Evidence | No evidence cited | Cites a result without its cause | Links a named order or measure to a dated event and checks the aligned Ghost |
| Trade-off | Gives a preferred action alone | Names a general cost or risk | Quantifies the cost and identifies the delivery, cash, or quality outcome affected |
| Follow-up | No test proposed | Suggests trying another plan | States a specific change, who will test it, and the next measure or decision threshold |

Keep the first score and score the transfer case separately. Record the learner's explanation in their own words and any hint needed to produce it.

These original exercises draw on the [MIT Sloan Beer Game](https://mitsloan.mit.edu/teaching-resources-library/mit-sloan-beer-game-online) for delayed supply decisions, [Littlefield Technologies](https://trial.responsive.net/littlefield/intro.html) for capacity and queues, Everest (Wharton) for competing role priorities, [Capsim Capstone](https://www.capsim.com/product-catalog/business-simulations/capstone) for cross-functional trade-offs, and the [Toyota Production System](https://global.toyota/en/company/vision-and-philosophy/production-system/) for flow and quality at the source. The late-kit case models one factory, so it cannot reproduce the upstream bullwhip effect across multiple supply-chain tiers. This project has no affiliation with, or endorsement from, these products or their owners.
## Your First Shift Away

Open **Train others → Workshop scenarios → Your First Shift Away**. Ask the owner, production lead and commercial observer to predict the effect of delegation on on-time delivery and closing cash.

1. Before running, use **Record prediction** to name a delivery promise or cash outcome. In **Business**, use **Rotate dispatch lead** to appoint a lead and **Change lead purchasing limit** to set their budget. To buy directly, open **Materials and purchasing**. Use **Record decision** to capture the choice and the commitment it protects.
2. Assembly stops at minute 72 and returns at minute 92. The workshop pauses at both checkpoints. Inspect the kit order to distinguish stock shortage, fit failure and downtime. Use **Record recovery** to explain the response and then run to shift close.
3. In **Review**, compare on-time deliveries, closing cash and rework with Ghost. Inspect the electrical orders and use **Record debrief** to link a result to an event and name a follow-up measure. Export the evidence before reopening or replacing the shift.
4. Use **Replay from shift opening** for another plan under identical conditions. Save the completed run first if you want to return to it. Choose **Transfer exercise · The revised ETA** to test the same reasoning with a supplier delay and new order. Ask learners how earlier information or authority would change their action.

## Export evidence and replay a comparison

- At shift close, open **Review → Export comparison JSON**. Windows opens the game data folder containing `factory_comparison.json`. The browser downloads the file. This captures the current factory and Ghost. Workshop notes are in the current factory snapshot when exporting the shift review.
- Use **Review → Export readable comparison** for the HTML report. On Windows this also writes `factory_comparison.csv` to the game data folder. On Web use **Download comparison CSV** separately. Keep the JSON and your notes with the report. Rename or copy the evidence before a second export uses the same file names.
- To export a repeatable trial, use **Review → Run Ghost experiment** during an aligned shift with time remaining, run the trial, then select **Export comparison JSON** from its results. This file includes the trial starting state and stress settings. To replay it, open **Run Ghost experiment → Replay exported comparison → Open JSON file…** during an aligned business or workshop shift with time remaining. Select the file and choose **Replay**. A shift-close export is an outcome record. Use **Replay from shift opening** to repeat the workshop itself.

## The Rush Order

Open **Train others → Workshop scenarios → The Rush Order**. A customer is offering $1,980 for a control module by minute 190. Electrical kits are missing. Assembly goes offline between minutes 48 and 64, and Sam is unavailable between minutes 65 and 90. Ren is the only person initially qualified for Assembly and can also inspect. Ask the group to decide which promises to protect and how much cash and crew time to commit.

1. Before unpausing, predict delivery, unfinished work, and closing cash. Choose whether to conserve cash, buy standard or express kits, cross-train Jules for Assembly, or shorten a handoff by moving Assembly.
2. Pause during the outage and after Sam returns. Check whether Assembly is waiting for material, unavailable, or occupied. Inspect the rush order and one regular order. Record any change in priority or intervention.
3. Compare at shift end with the original Ghost. In a reference run, express kits plus starting Jules’s training at minute zero delivered the rush order at minute 179. An express-only run delivered at minute 206. The combined plan delivered the rush order on time and left the guard batch unfinished, while the original shift delivered the guard batch. Ask what buying earlier could solve and what needed more qualified capacity.
4. Replay from a fresh import with one changed assumption. Compare standard and express supply with the same staffing plan, or change Sam’s absence window in the authoring tools. Ask whether the same decision still works and which signals would trigger a different response.
5. Transfer the reasoning to **The wrong bottleneck**. Ask learners to identify the constraint, justify one intervention, and predict what would move the constraint somewhere else.

Record whether learners connect the delivery outcome to both material and labour availability, recognise the cost of training during a live shift, and identify a regular commitment that moved.

## Sandbox traffic and access exercise

1. Open **Create → Design a site (advanced)**. Mark a storage area, a handoff area and a walking aisle. Identify one place where someone carrying a batch may meet another worker. The zone marks describe the intended use of the floor.
2. Open **Study traffic** and run 120 simulated minutes. Select a shared-route or overlap tile. Record loaded and unladen steps, how many people occupied the tile at once, and any opposing crossings.
3. Close the study, move one station in **Machines**, and rerun the same duration. Compare the traffic counts and check the detour to that station in **Check clearance**. Record whether the change moved a problem to another aisle.
4. Start the revised scenario and compare delivery and travel with the original layout in a separate run. Explain where the layout helped, which commitments changed, and what measurements you would take on a real shop floor.

Use **Aisle rules** to set one-way travel and lane counts. Enter a nonzero **Entries/lane** limit to model how many workers can enter each lane per simulated minute. The longest-waiting worker enters first. Repeat the same study horizon and compare worker-minutes delayed, delivery and crossings. The lane count is a simulation input. Physical width, vehicle clearance and real operating limits require site measurements and specialist review.

## The short delivery

Two loads share one receiving dock. At minute 8, Harbour Controls brings seven of ten expected kits. At minute 10 a sheet-stock delivery arrives and queues. Open **Receiving** once its badge signals the first load is ready. Check in the counted quantity. Put uninspected units on hold and record the simulated receiving sample through the linked lot. Only release the lot when the recorded check passes. The exercise gives you control over the sample result. Agree on the same outcome before comparing responses.

Run until the second load unloads, then check it in. Decide whether to buy replacement kits or protect the higher-priority commitment with the usable stock. For the first run, Ghost shows what happens when the loads are left unattended. To compare two active responses, replay the same scenario and complete receiving in both runs. Record dock queue time, available versus held stock, the commitments kept and cash spent.


## The held shipment

Open **The held shipment**. Inspect opening sheet stock under Inventory, hold the lot, and sample a unit. This fictional exercise uses deterministic dimensional offsets in micrometres. A passing sample alone cannot establish that an entire lot conforms.

For the first run, contain at minute zero and order replacement sheet. For the second, let one batch start before holding the lot. Wait for any active work to reach a stopping point, inspect its order, and choose Scrap batch and remake. Compare what was scrapped, which due date moved into risk, and how much purchasing cost. Use Ghost to expose the delivery and cash trade-offs, and discuss how a real supplier containment plan would be verified.

## Two Loads, One Dock

1. Assign one person to protect the two carton orders and another to track the larger crate. Predict which promise will be hardest to keep.
2. Harbour Controls arrives with five of the eight expected kits. After the load unloads, hold all five and put them away at the **Components rack**. Record the inspection and release the lot once the exercise result passes. That move frees intake space for the eight sheet units. Check them in and put them on the **Sheet rack**. Follow a worker collecting the reserved stock.
3. At minute 38, open **Safety** to review why Assembly stopped. From minute 46, document the control checked and use qualified verification to restart. Discuss what evidence an actual site would require.
4. Open **Shipping** to check load sizes, staging and the next carrier. Shipments leave only at pickup slots, so a finished batch can still miss a delivery date. The crate takes both carrier slots.
5. At close, link one delivery result to a dock, rack, incident or carrier event. **Replay this shift** to test a different plan. The opening Ghost remains unattended unless you capture a new baseline after setting up common decisions.

## Parts at the Bench

1. Inspect **Drive cabinet** before running. Compare the enclosure and harness routes. Choose which qualified operators should work in parallel and predict when the cabinet can start.
2. Run to minute 22. Identify the spill restriction and see which routes still work. From minute 27, record the checks required by the exercise and verify restart with a qualified worker. Compare the actual interruption with your plan.
3. Use **Shipping** to identify the next valid departure. The minute-90 pickup is cancelled. At the end of the shift trace the carton and crate from production to delivery. Compare which choices preserved each promise.
4. Replay with different crew preferences or move the long-bed cutter closer to assembly. Compare two active plans that record the same restart evidence. Discuss whether a shorter walk changed the customer outcome or moved the waiting somewhere else.

## Night Shift Fabrication

1. Open **Night Shift Fabrication** from Workshop scenarios. Run to minute 12 and pause. Select the Frame cutter. Mara has clocked out, so processing stops and the reserved order remains on the machine.
2. Try **Assign qualified cover** before minute 20. No qualified incoming worker is on shift. Run to minute 20, pause, and assign Jules to the cutter. Inspect the order traveller to confirm what moved and what processing remained.
3. Save, reload, and follow the frame through the overnight welding and inspection window. The customer deadline spans midnight. Compare the handover against Ghost, where the cutter has no owner intervention.
4. Follow Saturday's bracket order. It is released at day 6, 00:05, and Sam covers Cutting and Inspection. Open **Receiving** after minute 7207 and check in two units from the scheduled shipment. Compare the delivery promises, reported shortage and wages charged for rostered minutes in Review. The scenario closes at minute 7500.
5. For transfer, try a shorter overlap between the two Cutting operators. Explain how a late arrival, inaccessible machine, or unqualified replacement changes the handoff decision.

Use **Basics** to set a horizon from 220 through 10,080 simulated minutes. In **Weekly roster**, select a worker and list their repeating shifts by weekday and 24-hour time. An earlier end time covers the following day. The dialog splits Sunday overnight at the week boundary. Select **Edit scheduled paid breaks** to block out paid time inside a rostered shift. A break pauses assigned work unless cover takes over. **Receiving** accepts scheduled arrivals anywhere before the scenario closes, and **Maintenance** can book service within the same horizon.

In workplace JSON, the horizon is `run_minutes`, weekly shifts are `weekly_availability`. Use `weekly_breaks` for paid breaks and `weekly_unpaid_breaks` for unpaid breaks. Both types must fit inside work hours and cannot overlap. The Weekly roster control can edit either type. Store shifts and breaks as sorted `[start, end]` minute pairs. Midnight on Monday is minute 0 in the roster. The scenario opens Monday at 08:00. Absolute availability and incident absences still apply. When weekly and absolute availability are both present, both must allow the minute. The cash outlook uses scheduled paid minutes, including breaks. This exercise uses fictional operating and pay assumptions.

To compare staffing plans during play, open **Crew → Weekly roster** in a live session. Changes take effect at the current minute. An operator who clocks out retains the active assignment until they return or qualified cover arrives. Existing campaign shift boundaries still close for review, with open work and the weekly roster carrying into the next shift. Fork a baseline before changing the live roster to compare the two plans.

## Crew development follow-up

Open a crew member's clipboard and set a three-operation goal in a process they already know. Use the crew plan to direct upcoming work while keeping production and coverage commitments. The goal records the order and time of each completed operation, including operations finished after handover by the person who actually completed them. Use each evidence link to review the order traveller. After the third operation, record the agreed next step. The record carries forward across campaign shifts and saves. To extend the exercise, use supervised practice and sign-off first, then set a goal in the new qualification.

### Rush assessment and transfer

Open Review while paused to record your prediction and decision rationale. For a named Ghost comparison, adopt a plan and check the scheduled follow-up in Review. At shift close, record the evidence behind your outcome and what you would check next. Score prediction, evidence, trade-off and follow-up separately. Give each criterion 0 for absent, 1 for a partial response, or 2 for a specific response tied to a customer promise or observed operating result.

Use **Export rush assessment** to keep the two customer outcomes, Ghost result, assumptions, notes, score and adoption follow-up together. **Transfer exercise - The revised ETA** tests the same reasoning against a supplier delay and a new order. Record the trade-off and follow-up for the new case, score it separately and export the paired assessment. Save or export your report before replaying.
