# Reference factories

The two fixtures extend Fabrication Shop with electrical assembly and heavy equipment customer flows. All layouts, times, dimensions and costs are fictional estimates authored for the exercise. The shared model uses Cutting, Assembly and Inspection as operation categories.

| Factory | Floor challenge | Finish condition |
| --- | --- | --- |
| Electrical Assembly Plant | Hold the twelve drive kit units at check-in. Record a passing inspection, release the held lot and put it away in Stock rack. Assemble the cabinet shell and drive harness as separate jobs before joining the control cabinet. | Deliver and collect payment on the control cabinet, service harnesses and test lead kit. |
| Heavy Equipment Works | Check in the steel transfer and put it away. Match the skid frame and rail batch to the long-bed saw. Verify finished load mass and dimensions against the carrier limit. | Deliver and collect payment on the compressor skid, pump guard kit and mounting rail batch. |

After loading a fixture, run until the inbound vehicle has unloaded. Use Receiving to check in the delivery. For Electrical Assembly Plant, select the held lot and record the sample before release. Use Warehouse to move the received lot to Stock rack. Continue running. Use order history and Business to confirm delivery and payment. Compare a plan that protects the large customer order with the initial due-date priority before committing a layout change.

The initial configuration deliberately leaves the largest assembly close to a carrier cutoff. The automated reference run records delivery and collection across all orders. Handling geometry and operating procedures should be calibrated before using the cases with actual facilities.
