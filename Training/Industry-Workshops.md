# Industry Workshops

These scenarios use fictional batches, durations, dimensions and freight inputs. The floor and event log use the shared process names Cutting, Assembly and Inspection. The station names give those operations their meaning in each shop.

| Workshop | Goal | Compare two plans |
| --- | --- | --- |
| Food Packaging | Deliver the breakfast and family pouch batches through the same filling and labelling line. The scheduled line clearance closes the line from minute 34 through minute 58. | Run Due date and High value from the same prepared floor. Compare the first two delivery promises and explain which customer absorbs the wait. |
| Plastics Moulding | Deliver the wide access panel alongside clips and spacers. The small press cannot accept the wide panel and the presses share one tool pool. | Compare using the shared tool pool with configuring dedicated tooling for the wide press. Compare actual delivery minutes and metres walked. The dedicated setting models a tool already available on site. It has no purchase cost. |
| High-Assurance Assembly | Complete the chassis and harness, join them into the telemetry assembly and deliver through independent test. The test operator is absent during an upcoming dispatch window. | Run adaptive assignment and an Inspection crew preference for Nico. Inspect occurrence and handover evidence, time lost, and whether all customer commitments held. |

The Food Packaging outage represents a scheduled line clearance. Actual allergen separation, cleaning verification and label checks are outside this fixture. The Plastics processing times aggregate the moulding cycle. High-Assurance Assembly uses the game's component traveller and qualified crew rules as a simplified training exercise.

- [FDA food allergen controls](https://www.fda.gov/food/nutrition-food-labeling-and-critical-foods/food-allergies)
- [Autodesk Moldflow cycle phases](https://help.autodesk.com/cloudhelp/2018/ENU/MoldflowInsight/files/GUID-0D68C3B7-B64C-419C-B114-C5DABF71FECA.htm)
- [NASA workmanship implementation requirements](https://standards.nasa.gov/node/285)
