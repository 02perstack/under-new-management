# Case pairs and facilitator rubrics

> Codes in brackets, such as PX-071 or ACC-290, link this text to rows in the project's requirements ledger. Build numbers such as "build 17C" name the development build that added a feature. See [IDs you will meet](../docs/README.md#ids-you-will-meet).

Data lives in `Training/cases/`; `case_pairs_tests.gd` runs every case on the existing Training scenarios, so each statement below is measured, not asserted.

## Two credible responses per core case (PX-071)

`cases/core-cases.json` documents the starting information and two responses for each core case (rush order, belt clearance, late kit, wrong bottleneck, fit check, cash commitment, first shift away). Both responses use only player actions, both deliver every order under the authored policy, and they differ in on-time delivery, closing cash or lowest cash.

## Prediction against result (PX-072)

Record a prediction before the first intervention (minute 0, nothing bought, delegated or placed). The debrief shows the prediction, the measured on-time count and closing cash, and the prompt: explain the difference.

## Setup reduction and lot size (PX-074)

Fit check, run at original lots and half lots, with and without the Assembly fit fixture. Compare average queue, on-time delivery, closing cash and rework minutes (lost productive time). Setup improvement helps at both lot sizes; smaller lots alone do not.

## Rework and the repeat cause (PX-075)

With promise dates set in `cases/learning-cases.json`, rework saves the Precision enclosure promise, the same unverified complex setup then fails Precision housing, and the cause stays on the order record. The preventive fixture, under the same orders and policy, removes the repeat.

## Corrective action across shifts (PX-076, partly)

An early review cannot close a lot corrective action, an ineffective later review leaves it open, and later evidence closes it. Owner assignment is not yet a field of the action, so PX-076 stays open.

## Design verification and diagnosis (PX-077)

Design verification (belt clearance, Inspection moved) is checked against declared requirements. Diagnosis (wrong bottleneck) uses observed waiting orders by stage to find the constraint. The two cases use different scenarios and methods.

## Local incentive backfire (PX-078)

Reward "orders released" and the WIP limit goes to 8: work in process and queues rise and fewer promises are met. Debrief chain: bonus -> release everything -> queue before Assembly -> late promises. Balanced alternative: hold the limit at 4 and add Assembly and Inspection capacity.

## Role evidence and rubric (PX-079)

Operations, quality, logistics, people and finance each get measured evidence, one question and a four-criterion rubric (0-2 each). One debrief reconciles the roles. Review notes for each manager type, worker type and the catalogue choices are in `cases/learning-cases.json`.

## Plant hazard scenarios (#497-#504)

`plant-hazards/plant-hazard-cases.json`: machine guarding, stored energy, electrical hazard, mobile plant and people, work at height, confined space, hot work and heavy lift. Each has a three-fact evidence trail, two defensible responses and one that is not, a debrief, an unfamiliar follow-up, Spanish text and New South Wales and federal OSHA sources. `plant_hazard_cases_tests.gd` plays each response through the safety report book and measures exposure and held minutes. Every case is labelled "not reviewed by a qualified person"; clause numbers are not cited because the NSW regulation was remade in 2025 and was not re-read. Electrical, height and confined space borrow a nearby hazard label until the report book has its own. Jurisdiction fields migrate to the #439 mechanism.
