# Tempting upgrade, transfer exercise and cover options

> Codes in brackets, such as PX-071 or ACC-290, link this text to rows in the project's requirements ledger. Build numbers such as "build 17C" name the development build that added a feature. See [IDs you will meet](../docs/README.md#ids-you-will-meet).

## A measured tempting upgrade (PX-073)

Open **Train others → Workshop scenarios → The wrong bottleneck**, then **Business → Shift report → Compare equipment upgrades**. The comparison runs the saved opening four ways for the same 240 simulated minutes. It discloses its shared purchasing, cover-training and material-handling policy. It leaves the live factory unchanged and exports a JSON comparison. Existing Ghost controls remain available to test the player's own intervention.

| Alternative | Investment | Delivered | On time | Closing cash | Lowest cash | Cutting process time |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| No upgrade | $0 | 4 | 1 | $12,820 | $9,308 | 8m |
| Upgrade Cutting | $500 | 5 | 2 | $12,320 | $8,808 | 7m |
| Upgrade Assembly | $500 | 5 | 1 | $12,320 | $8,812 | 8m |
| Add Assembly and Inspection | $3,600 | 8 | 8 | $12,980 | $5,730 | 8m |

These are measured development-source results, covered by `case_pairs_tests.gd`; final integrated proof belongs to the harness report. Cutting process time uses the same opening order, so the local benefit is explicit. All runs also report average queue and work in process. The prior unmeasured claim that an Assembly upgrade would necessarily outperform Cutting was false for this geometry and has been corrected. Added capacity improves customer results but requires a much lower cash floor. Do not describe that as an equal-budget comparison.

Debrief: which metric improved locally, which improved for the customer, and which investment can this factory afford? What would you change to test whether travel, cover or capacity is limiting the result? A deterministic trial does not prove that a learner can diagnose it independently.

## Predictions before intervention (PX-072)

Record the prediction before changing operations or advancing time. Predictions are locked after either occurs, including a purchase at minute zero or a change made while the note dialog is open. Notes and facilitator scores do not themselves close the window. Recorded predictions survive save/load and remain beside the measured debrief. Put later explanations in the debrief, rather than rewriting the prediction.

## Independent transfer exercise (PX-080)

Run *The short delivery* with no hints after the diagnosis case. Learners predict, find the limiting resource from observed waiting, change only that, then say what carried over and what did not. The four-line rubric in `cases/learning-cases.json` is scored 0–2 by a facilitator. No automated check substitutes for learner or facilitator evidence.

## Paid training, supervised practice or deferral (PX-045)

The crew panel's **Compare training options** control runs all three choices on copies of the current shift, disclosing fees, time away, output and qualification/sign-off state. Supervised practice requires its stated sign-off. This path existed in Build 18; the older claim that it was only Field guide prose was stale.
