# Under New Management external release rehearsal

Use one exact Windows and Web version and record the SHA-256 files alongside results. Use a separate Windows account or machine. Record system version, GPU and driver, display scale, window size and input device. On Web, record browser version, URL and display scale. Use fictional cases for the playtest.

## Clean Windows session

1. Extract to a path with spaces and open `UnderNewManagement.exe`. Start **New game → Guided First Shift**. Select a machine, fork Ghost, record a prediction, and make a layout edit. Follow a batch from its order history. Save to a named slot at a known minute using **Menu → Save**.
2. Quit, relaunch, and select **Continue**. Check the saved minute, layout, guide progress, batch marker, and aligned baseline. Check that the camera frames the site after reload. Separately, open an inspector from the floor and check that Back restores its previous camera and selection.
3. Run the workshop and sandbox journeys at 100% and an enlarged system scale. Capture before and after screenshots and any shader log. Record input, actual window size, and the first clipped or unreachable control.
4. On a disposable Windows test profile, save the same manual slot twice. Verify the backup is readable before corrupting the primary. Relaunch, load that slot, and record whether the game reports backup recovery and restores the first save's minute. Keep participant saves outside this test.

## Fresh player session

Use the [fresh-player tasks and worksheet](Fresh-player-rehearsal.md). Keep those results separate from the platform check and the facilitated exercise.

## Facilitator session

Give the facilitator only the extracted build and [Workshop guide](Workshop.md). Have a separate observer record results without coaching the facilitator. A facilitator who needs help opening the case, interpreting the controls, or exporting evidence should record the step and the intervention.

| Task | Evidence to capture |
|---|---|
| Open **Your First Shift Away** and lead the briefing | Opening minute and Ghost present. Learner's prediction and decision recorded before the first run. |
| Run through both pauses | At minute 72, the learner describes the effect of the outage. At minute 92, they explain their recovery response and name an affected order. Record which order evidence they used. |
| Debrief the shift | Learner compares aligned on-time deliveries and cash. Facilitator applies the four-criterion rubric and retains JSON and readable comparison. Check that the JSON contains the workshop notes. |
| Replay the opening | Same initial stock, orders, outage, and Ghost baseline. Record the alternative the learner chooses and their reason. |
| Transfer to **The revised ETA** | Learner predicts an arrival and delivery consequence for Standard or Express before seeing the reference results. After the run, ask what changes if Express is ordered at minute 6. Record whether they identify that the minute-18 delay now catches the Express shipment. Score this case separately. |

| Session | Build and setup | Task | Expected | Observed | Time, help, or error | Evidence |
|---|---|---|---|---|---|---|
| | | | | | | |

Attach the participant evidence to the candidate record with the build hash. Automated checks and developer rehearsals provide separate evidence. Leave the independent player and facilitator gates open until their sessions are recorded.

## Workplace validity

Collect anonymised observed route lengths, order releases, setup and processing distributions, delivery and rejection logs, roster and incident timing from the site owner. Have a qualified reviewer agree on assumptions and compare the model against held-out shifts. Report measured error and intended decision scope. Safety suitability needs separate site and specialist review.
