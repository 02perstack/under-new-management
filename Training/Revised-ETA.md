# The revised ETA

At the start of the shift, the shop has a control-harness order and no electrical kits. At minute 18 the supplier delays every electrical kit delivery still open by 36 minutes. A replacement order joins the queue at minute 32, due at minute 133. One kit lot can cover both electrical orders.

## Brief and predict

1. Start **Train others → Workshop scenarios → The revised ETA**, or paste [revised-eta.json](revised-eta.json) into the workplace scenario importer. Ghost captures the opening shift.
2. Choose a supplier in Inventory before starting the clock. Standard costs $840 with a 28-minute quoted lead time. Express costs $1,050 with a 12-minute quoted lead time. Economy costs $756 with a 48-minute quoted lead time. Predict when kits will actually arrive and whether both electrical orders can be delivered by their due minutes.
3. Run to minute 18, then check the supplier event and incoming inventory. Run to minute 32, then inspect the new customer order. At close, compare shipments, delivery timing, and cash with Ghost. Restart the scenario and test a second supplier under the same conditions.

## Debrief

| Minute-zero purchase | Kit receipt | Control harnesses due at 113 | Priority replacement due at 133 | Closing cash |
| --- | ---: | ---: | ---: | ---: |
| Standard | 64 | 130 | 153 | $7,818 |
| Express | 12 | 87 | 133 | $7,608 |
| Economy | 84 | 150 | 173 | $7,902 |

These are reference runs with no other interventions. Express buys two on-time deliveries for $210 more than Standard in this scenario. Ask what the premium buys, how little slack remains on the replacement order, and whether the choice changes when a customer values cash more than punctual delivery. Have learners identify why a delay at minute 18 affects Standard while an Express lot already in stock can be used as planned.

## Replay with a different question

At the end of the shift, choose **Play it again with a different question** in the report. This scenario has three questions of its own, with targets set from reference runs:

| Question | Targets | Reference runs that meet it |
| --- | --- | --- |
| Keep three promises | 3 orders on time, $7,500 cash | Express at minute 0 (4 on time, $7,607), or Standard at minute 0 with priority set to highest value first (3 on time, $7,817) |
| Every order on time | 4 orders on time | Express at minute 0, or Express at minute 20, after the delay |
| Three on time without the premium | 3 orders on time, $7,800 cash | Standard at minute 0 with priority set to highest value first |

A run with no decisions meets none of them (2 on time, $5,607). Each target is shown on its own and there is no combined score.

## Replay and transfer

Buy Express at minute 6 and predict its receipt before running. The quoted arrival is minute 18, and scheduled disruption is applied before that minute's receipt. Confirm which commitments now need a response. Then replay **The late kit** and ask learners to choose a supplier or change the release plan using the same reasoning.

Record the decision, prediction, one event that changed it, and an observable test for next shift. The scheduled arrivals and costs are illustrative inputs for comparison.
