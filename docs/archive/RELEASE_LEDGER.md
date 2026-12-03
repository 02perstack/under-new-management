# Work in Motion release ledger

> **Archived 2026-12-03.** Superseded by [BACKLOG.md](../BACKLOG.md) (development work) and [V1_RELEASE_CHECKLIST.md](../V1_RELEASE_CHECKLIST.md) (person checks). Kept for history; links to files that no longer exist are left as they were.

Baseline r21. Open items below retain the source requirements in DESIGN_BACKLOG.md, PROJECT_BRIEF.md, RELEASE_CANDIDATE.md, PLAYTEST_CHECKLIST.md, the role and game reviews, and the approved release brief. A package is a checkpoint. An item closes when its acceptance evidence is recorded.

| ID | Source and area | Owner | Dependencies | Acceptance and status |
|---|---|---|---|---|
| CAM | Brief, AUD-05/09, Good Company review | Integration | Playable origin and sector rules | All three paths have chapter objectives, unlocks and optional mastery. Play the finale and replay a saved campaign. Open. r21 has origin records, a contract close, and the complete Rush Order case. |
| UX | Brief, AUD-04/08, interaction review | Shell and integration | Common save, focus and inspector controls | Navigate title, campaign, workshop, planner, Live, Build, Logistics and alerts with keyboard and mouse. Restore context on Back. Verify large text, narrow windows and high DPI. Open. |
| ART | Brief, AUD-08, Good Company review | Integration | Simulation states for batches, equipment and crew | Follow a single batch on the floor through normal play, pause, fast-forward and reload. Verify legibility with reduced motion and original environments. Open. |
| AUDIO | Brief, AUD-08 | Integration | Event cues and packaged runtime | Verify transitions, active mix, mute, per-channel settings and browser playback. Open. Four score contexts and volume controls exist. |
| OPS | Brief, AUD-09/11, management catalogue | Simulation | Shared production and inventory model | Demonstrate shared tooling and component constraints, timed flow measures, sustained improvement, commissioning dependencies, supervised sign-off, delegated authority and returns. Open. |
| QUALITY | Brief, AUD-02/11 | Simulation and UI | Lot ledger and hold states | Verify simulated measurement, disposition and corrective action across shifts with stock and cash conservation and a visible audit trail. Open. r21 ships manual sampling and unissued scrap. |
| SITE | Brief, AUD-03/06/07 | Planner and scenario timeline | Geometry, pathfinder and versioned scenario | Author zones and supply/demand changes, replay them, inspect crossings and congestion, validate units and provenance. Open. |
| GHOST | Brief, AUD-10 | Integration | Named and exported snapshot validators | Replay exported comparison from UI, reject malformed data, cancel safely and confirm unchanged live state. Open for exact-package UI verification. |
| TRAIN | Brief, AUD-11 | Integration and facilitator | Core simulation and workshop routes | Run guided shifts through prediction, recovery, debrief and replay. Observe independent learning transfer. Open. |
| QA | Brief, AUD-01/12 | Integration | Integrated candidate | Run all suites, campaign matrix, large-site performance and real-control verification. Fix or reproduce relaunch shader issue. Open. |
| WEB | Brief, AUD-12 | Integration | Export and accessible browser | Serve exact export at subpath. Verify rendering, input, persistence, fullscreen, audio, downloads and Ghost. Open. |
| HUMAN | Brief, PLAYTEST_CHECKLIST | Fresh players and independent facilitator | Integrated candidate and rehearsal worksheets | Observe choice, navigation, replay and transfer to second case. Open, external evidence required. |
| RELEASE | Brief, AUD-12 | Integration | QA and approved gates | Matching Windows, Web and source archives with checksums, docs and tested builds. GitHub Pages requires authorised account access. Open. |

## r22 integration evidence

- QUALITY: held-batch remake preserves original issued lot references, customer due time and cash. The replacement consumes an available lot. The lot suite passed malformed-state, reconciliation and serialized round-trip checks. Simulated measurements, external return handling and cross-shift corrective actions are open.
- OPS: quick-change adoption records observed baseline counts and minutes and a later-shift review. Broader project workflow and shared tooling remain open.
- SITE: zones, pedestrian route overlap and opposing crossings, supply delays and rush orders have authoring and regression coverage. Planner traffic measures potential conflicts, since workers can pass through one another. Belt and pedestrian crossing rules remain open.
- UX: shell focus and text were exercised graphically at 800×500 and 640×360. In-session HUD and high DPI remain open.
- QA: 27 automated suites passed on r22. Extracted Windows play, save and backup recovery passed. The Intel Iris Xe OpenGL driver 32.0.101.7085 logged three cache-initialization errors on second launch even with pre-rendered textures. r23 disables the runtime shader cache for a follow-up check.
- WEB: Chrome is installed (157.0.8103.52), but the Playwright driver did not start in this run. The loopback HTTP socket returned Windows error 10013. The in-app browser timed out and the Chrome automation surface was unavailable. Browser export built; runtime remains open.

Continue with production shared resources, commissioning and campaign progression after current inspector and file exchange integration. Preserve earlier archives as verification baselines.


## r23 and r24 integration evidence

- QA: r23 passed 29 suites. On Intel Iris Xe OpenGL 3.3, driver 32.0.101.7085, both extracted Windows launches, save and backup recovery passed with no shader initialization errors after disabling the runtime shader cache. A second machine and interactive regression are still open.
- CAM: authored chapters and recovery finale exercised with all three origins and all three difficulties in the full campaign test, plus three legacy paths. Optional electrical mastery shortens the simulated outage by ten minutes. Manual campaign and replay journeys remain open.
- UX: inspector Back restores camera, selection, scroll and focus. Scenario open/save and comparison open use the platform file exchange helper. Real native file-picker and Web interaction are open.
- OPS: shared tool reservations, flow reports and cash/receivable handling for returns are implemented. Component subassemblies and project governance still require implementation.
- QUALITY: deterministic lot measurements and held-batch replacement are covered by focused tests. The held shipment adds a workshop case. Cross-shift corrective-action verification and delegated stop-work need completion.
- TRAIN: The revised ETA demonstrates a verified trade-off, both electrical orders on time with Express for $210 less closing cash. Fresh-player and facilitator evidence is pending.

Next implementation: commissioning resource and acceptance records, component assembly, guided training, gameplay HUD and animated material handoffs. External gates remain open.

## r24 exact-artifact verification

The 33 suites and extracted Windows play, save, restart and backup recovery passed. Both Windows logs were free of shader errors on Intel Iris Xe. The extracted Web ZIP was served under /work-in-motion/ in an isolated Chrome 157.0.8103.52 test session. WebGL rendering, mouse navigation, keyboard run/pause, and Guided First Shift to minute 16 passed. Save persistence, actual downloads, file chooser, fullscreen and audio still need evidence. The local-only network approval allowed this test without public hosting.

## r25 exact-artifact verification

All 35 suites passed. The extracted Windows package played, saved and recovered its backup after relaunch. No shader-cache errors were logged. The exact Web ZIP loaded under /work-in-motion/ in Chrome 157.0.8103.52. Mouse menu selection, keyboard play/pause, manual save, page reload and Continue restored minute 13. The browser console recorded no runtime errors in that journey. Download, fullscreen, audio output and browser picker acceptance remain open.

New work tested after the checkpoint: saved batch tracking and Guided First Shift UI progress, station stop-work controls and qualification checks. Continue with these changes in the next integrated package.

## r26 exact-artifact verification

- Windows x64, Web and source bundles were produced from the r26 integration snapshot. All 35 automated suites passed. The campaign matrix covers nine authored origin/difficulty combinations and three legacy Standard runs.
- Extracted Windows play, save, relaunch and backup recovery passed. Neither launch logged the earlier shader errors on Intel Iris Xe driver 32.0.101.7085. Clean-machine and high-DPI visual QA remain open.
- The exact Web ZIP was served from /work-in-motion/ on localhost and tested in Chrome 157.0.8103.52. Mouse and keyboard input, manual save, page reload, Continue and JSON, HTML and CSV downloads passed. No browser runtime errors were logged in that run.
- External rehearsal instructions are included. No independent player, facilitator, workplace data or deployment evidence has been collected.

Next: verify browser scenario picker, fullscreen, audio output and Ghost replay/cancellation using a real input run. Continue with responsive gameplay HUD, event sound and animation polish, and quality follow-up across shifts. The persistent Goal remains active.

## r27 implementation evidence

- QUALITY: a failed lot check in Campaign can open a corrective action with an evidence review in a later shift. Failed reviews can be followed up at a later minute. A successful review closes the action without releasing a held lot. Focused tests covered early rejection, repeated review and serialized state validation.
- UX: Windows graphical checks at 800×500 and 640×360 reached Manage with Tab, opened Business, returned focus to Manage with Escape and inspected Cutting using the keyboard floor cursor. Secondary floor buttons, totals and status were enlarged after that review. Remaining work includes high-DPI checks and readability inside the station drawer.
- AUDIO and WEB: in the extracted r26 Web build, Chrome 157.0.8103.52 entered and exited fullscreen. The browser audio context ran and its clock advanced. This checks startup. Audible mix, clipping and repetition still require listening checks. r27 adds normal-speed machine processing and fault cues.
- WEB: Chrome cancelled the old canvas-triggered file picker even though the click had user activation. The r27 picker uses a keyboard-focusable HTML dialog with a native file control. The development export passed opening, cancelling, reopening, selecting the revised ETA JSON and starting it in the planner. Exact package and Ghost replay checks follow.
- TRAIN: the Windows rehearsal and fresh-player worksheets include case checkpoints, report export paths and a facilitator rubric. Five focused training and exchange suites passed. Independent session results remain open.

## r27 exact-artifact verification

- All 35 suites passed. The extracted Windows x64 package saved and relaunched, then recovered its backup on Intel Iris Xe driver 32.0.101.7085. Neither launch logged the earlier shader errors.
- Chrome 157.0.8103.52 loaded the exact Web ZIP under `/work-in-motion/`. The native file chooser opened, cancelled and reopened, and the bundled revised ETA scenario launched with its starting cash and four orders. A long Ghost trial cancelled while leaving the live clock and cash unchanged. A completed Ghost trial exported JSON with aligned snapshots. Replaying that file reproduced identical JSON. Malformed JSON was rejected in the interface and logged a parser error. The next revision handles the rejection without a console error.

## Work after r27

- OPS: supervised practice now reserves both workers, pauses when either is unavailable and requires an available qualified reviewer to sign off. Existing courses and legacy mentoring saves retain their behavior. Focused tests passed for calendar, shift carryover, qualification, save recovery and the campaign matrix.
- GHOST: larger trials now yield to the interface based on elapsed work time. Verify completion and cancellation on the next exact package.
- SITE: compare two versions of a layout over the same simulated horizon. Hotspots distinguish measured station and belt wait from potential walking conflicts. Graphical 24×24 and focused checks passed. Pedestrian right-of-way and observed workplace data remain open.

## r28 exact-artifact verification

- The versioned Windows x64, Web and source ZIPs were built from the same r28 snapshot. All 36 suites passed. Extracted Windows play, save, restart and backup recovery passed on the Intel Iris Xe machine with no shader-cache diagnostics.
- Chrome 157.0.8103.52 tested the extracted Web ZIP under `/work-in-motion/`. It launched the bundled revised ETA through the file chooser. Ghost rejected malformed JSON in the game, opened the valid trial export and produced identical JSON on replay. A separate run cancelled a six-case trial with Escape and kept the live minute and cash. No runtime errors were logged in the replay session.
- Remaining local work includes full gameplay keyboard and display QA, finer handoff animation and audible mix checks, the complete improvement-project and commissioning journeys, and pedestrian capacity rules. Fresh-player sessions, an independent facilitator, a separate Windows environment, observed operations data and authorised publishing remain external gates.

## Work after r28

- OPS: sector commissioning now displays individual stock, equipment and qualification checks, blocks acceptance while required equipment is unavailable, and stores a readiness snapshot when the expansion is accepted. Core simulation, all campaign matrix combinations and save recovery passed. Integrate into the next revision with the improvement project work.
- OPS: the quick-change tooling project connects a measured baseline, a paid intervention tested on a Ghost copy, an explicit adoption decision and later-shift benefits observation. The UI suite verified that the Ghost trial preserved the live cash ledger, then adoption spent $360 and retained baseline measurements. Broader project types and graphical project rehearsal remain open.

## r29 exact-artifact verification

- All 36 suites passed. Extracted Windows x64 play and save, restart and backup recovery passed on Intel Iris Xe driver 32.0.101.7085. The matching source ZIP includes the GitHub Pages workflow and the three SHA-256 entries match the archives.
- Edge 157.0.4341.60 verified the r28 Web scenario picker, cancellation and launch. Chrome remains the primary exact-package replay check.
- Chrome 157.0.8103.52 verified the exact r29 Web archive at `/work-in-motion/`. Scenario picker cancellation and import, malformed Ghost file rejection, valid export and replay all passed. The aligned snapshots and trial results matched across both exported JSON files, and the browser reported no runtime errors.
- Graphical Godot mixer probe against r29 source captured PCM for all four score contexts, crossfades and layered cues. Busy peak stayed under 0.34 of full scale across both runs. Music attenuation, channel mute and ambience pause passed. This leaves speaker output, subjective repetition and full packaged settings interaction open.
- A separate Chrome r29 session saved, reloaded and used Continue, then downloaded JSON, HTML and CSV comparison files with no runtime errors.

Next local sequence: finish a keyboard walkthrough of the campaign and crew tools, instrument audio output and visual handoffs, and implement pedestrian capacity with a planner setting and backward-compatible default. Use the external rehearsal worksheets for independent evidence.

## Work after r29

- ART: internal dispatch crates now follow the route used to price the transfer time. The route survives save/reload and the tracked batch marker follows it to dispatch. Finance, workshop ETA, UI and Ghost focused suites passed. Graphical verification remains open for this source change.
- SITE: marked aisles can limit how many workers enter a tile per simulated minute. Workers wait and retry, the order records the delay, and the study shows aisle wait hotspots and reference deltas. Zero is the default for older files. The rule measures entry throughput. Physical occupancy, directional right-of-way and aisle width are still open. Focused planner, scenario and UI suites passed.

## r30 exact-artifact verification

- All 36 automated suites passed. The extracted Windows package played, saved, relaunched and recovered a damaged primary from its backup. The Intel Iris Xe launch and relaunch logs contained no shader diagnostics.
- The exact r30 Web ZIP loaded under `/work-in-motion/` in Chrome 157.0.8103.52. Scenario chooser cancellation and import, malformed Ghost file rejection and an identical Ghost replay export passed without browser runtime errors. All three r30 archive hashes were independently rechecked.
- A source-build graphical probe showed the dispatch crate and tracking label advancing at 1440×900. The source probe emitted an object-lifetime warning at exit. The extracted Windows smoke runs did not emit that warning.
- Next local work: complete the interactive Windows campaign and crew journey, review high-DPI and full keyboard paths, check dispatch and recovery animation across save and reload, and extend aisle direction and campaign progression. Keep the independent rehearsal and calibration gates open.

## r31 integration evidence

- SITE: author and inspect per-tile lane counts and one-way travel. Shared routing respects directions for workers, dispatch and clearance detours. Aisle capacity scales by lane count and admits longer-waiting requests first. Focused checks cover capacity, routing, rejected layouts, import, cancellation and reset. The aisle dialog was graphically checked on a 24×24 site. Physical occupancy and measured widths remain open.
- CAM: each origin has distinct decision prompts and optional mastery based on cash reserve, first-pass quality or invoice collection and bridge balance. Business and Review show the brief and Review shows closing evidence. Existing in-progress chapter records without the new rule keep their original scoring.
- QA: the extracted r30 source snapshot ran graphically on Windows at 1280×800. Input events through the normal controls opened Functioning Shop, ran to minute 3, saved, quit and resumed through Continue in a second process. Native input approval timed out on the extracted executable. The exact Windows package smoke test is a separate check.
- QA: all 37 suites passed. The extracted r31 Windows executable played, saved, relaunched and recovered the backup on the test machine. The extracted r31 browser ZIP passed scenario chooser cancellation and import, malformed Ghost rejection and identical replay in Chrome 157.0.8103.52.
- ART: a graphical r31 source-build check followed a production batch into dispatch under fast-forward, paused at minute 51, saved and restored its route and tracking marker, resumed with reduced motion and delivered at minute 62.

## Work after r31

- UX: Crew now shares the scroll and focus behavior of Business, Materials and Review. It opens on the roster, keeps Tab within the panel, restores floor focus on Escape, and explains when a learner must finish work before sign-off. The focused 640×360 large-text test passed. A graphical 800×500 keyboard-only rehearsal paused release, completed practice, cancelled sign-off, restored focus, and then signed off the learner. Windows reported 192 DPI on the active display with display scale 1.0. An independent scaling sweep is still open.
- UX: the floor overlay picker adds selectable Flow, Capacity, Quality and Logistics views using the existing station, lot, belt, route and aisle data. Focused UI and Back-navigation checks passed. Graphical overlay review follows.

## r32 exact-artifact verification

- The floor overlays opened by keyboard and rendered in a graphical Windows source run at 1280×800. The Capacity view showed a configured output limit. Logistics showed a one-way aisle arrow. The qualified sign-off dialog now follows the Crew font size.
- All 37 suites passed. The extracted Windows x64 executable played, saved and recovered its backup after restarting. The exact browser archive at `/work-in-motion/` imported a scenario, rejected a malformed Ghost file, and exported the same valid result after replay in Chrome 157.0.8103.52.

## Work after r32

- TRAIN and RELEASE: the Field guide now has a searchable glossary linked to the simulated workflows. Focused UI checks passed. The updated launch and mode instructions are ready to include in the next archives.
- QA: a 24×24 site with 32 machines, six workers and 64 orders completed a 220-minute traffic study in 342 ms and six paired 220-minute Ghost trials in 3.88 s on the local Godot 4.7.2 host. Both inputs stayed unchanged. This is a headless model measurement. Graphical frame-time and independent hardware remain open.
- UX: Windows Display settings can select a persistent window size. The game constrains the size to the usable screen and keeps browser dimensions under browser control. Focused shell, UI and panel checks passed.

## r33 exact-artifact verification

- All 37 suites passed. The extracted Windows executable saved and restarted, then recovered the backed-up shift. Both launches were clean on the local Intel Iris Xe driver. The Windows and Web ZIPs now include the updated README and workshop materials.
- Chrome 157.0.8103.52 verified the exact r33 Web ZIP under `/work-in-motion/`. The chooser opened and cancelled, the revised ETA scenario imported, malformed Ghost JSON was rejected, and a valid replay produced identical results. All three archive hashes match.
- A graphical Windows source check selected 1920×1200 using the keyboard on the 192 DPI display. A second process restored that size. The first reload probe emitted an object-lifetime warning. Repeating with orderly teardown was clean.
- Next local items: improve distinct site presentation and status animation, extend the actual-controls walkthrough through campaign results and the workshop, and measure rendered performance at maximum site size. Keep external validation and publishing gates open.
- The graphical maximum-size r33 source probe exposed a frame-time issue. At 1440×900 with 32 machines, 64 orders and paired 12× play, a sample ending at shift close averaged 14.5 fps with 79.7 ms p95. The end-of-shift transition was included. Profile the floor during a fixed active window and retest after reducing render and hidden-panel work.

## Work after r33

- QA and ART: floor geometry is cached and drawn in batches. Closed order and machine drawers skip per-row refresh, and distant station labels clear the layout view. In a matched Windows source-build test from simulated minute 40 to 100, the 24×24 fixture at 1440×900 and paired 12× play improved from 12.1 to 52.1 fps before the distant-label change. Frame p95 improved from 114.8 to 29.6 ms. Search verification now opens the Orders drawer before checking its rows, as a player does. Independent hardware and the final package browser render check remain open.

## r34 exact-artifact verification

- All 37 suites passed. The extracted Windows package played and saved, then relaunched and resumed from backup without the prior shader diagnostics. All three archive hashes were rechecked. The matching source includes the new floor renderer and the Pages workflow.
- The exact Web ZIP rendered the optimised floor in Chrome 157.0.8103.52, including both concrete tile shades. Scenario chooser cancellation and import, invalid Ghost rejection, and identical valid replay passed with no browser runtime errors.
- Remaining local sequence: graphical workshop and full campaign results walkthrough, further sector presentation and material handoff polish, and full packaged accessibility and sound control review. The separate Windows environment, fresh-player and facilitator sessions, observed factory data and publishing access remain external gates.

## r34 play experience and manufacturing review

- The r34 Windows source build ran The Rush Order through the campaign map, purchasing, batch tracking, shift results and replay using scripted controls. Separate model runs confirmed that express purchasing alone misses both promises and that training with high-value dispatch can keep both. Fresh-player discovery and voluntary replay remain open.
- The [play experience backlog](PLAY_EXPERIENCE_BACKLOG.md) tracks all 100 ranked suggestions. The [manufacturing operations backlog](MANUFACTURING_OPERATIONS_BACKLOG.md) tracks receiving through shipping and the related management decisions. The [fun and visual review](../../Work-in-Motion-r34-Fun-and-Visual-Review.md) records the play walkthrough and findings.

## r35 receiving preview

- The [integrated implementation backlog](IMPLEMENTATION_BACKLOG.md) assigns all 142 PX and MF suggestions once across nine packages. The first receiving and Live/Review changes are in [r35 release notes](RELEASE_NOTES_R35.md).
- All 38 automated suites passed. The focused check covered short receipts, rejected and held quantities, inspection gating, dock queue, invalid data rejection, save restoration and Ghost isolation. It also verified the direct purchasing path and replay in the Rush Order.
- The Windows executable passed the scripted launch, play, save and backup recovery journey. The exact exported Windows resource pack passed a graphical Short Delivery walkthrough through dock check-in. The Web export was built. Browser receiving checks and independent player checks remain open.

## r36 integrated preview

- Two Loads, One Dock connects receiving, physical rack capacity, whole-lot transfers, multi-rack picking, dimensioned cartons and crates, outbound staging, scheduled carrier dispatch and a scripted safety hold with a recorded restart check.
- The main menu and logo landing use original artwork. The campaign map is directly selectable. Warehouse setup is visual. Work clipboards, terminals and a printed shift report share keyboard focus, responsive layout and a consistent back path.
- The [50-game design review](../../Work-in-Motion-50-Game-Design-Review.md) covers gameplay, navigation and layout, design inferences and testable adaptations.
- The 39 automated suites passed. A graphical walkthrough exercised the warehouse and campaign, and an integrated run reached carton and crate dispatch after closing the safety hold. Independent play sessions, deeper configurable scenarios and expanded workplace validation remain open.
- The extracted Windows r36 executable passed launch, save and backup recovery. The extracted Windows resource pack passed a graphical landing and menu check and the complete dock-to-dispatch exercise. Chrome 157.0.8103.52 ran the exact Web ZIP at its subpath and verified landing, menu, Settings and Back with no runtime errors. Full browser workshop and save/reload are open.

## r37 integrated preview

- [r37 acceptance record](REMAINING_ACCEPTANCE_R37.md) covers each implementation package and independent evidence. Visual Shipping and Safety setup, parallel component work, workpiece constraints, linked shift events and purchasing backup are integrated.
- The 41 automated suites passed, including rechecks after fixing two test failures. The exact Windows resource pack passed menu and dock-to-dispatch checks. The extracted executable passed save, quit, relaunch and backup recovery.
- The exact r37 Web ZIP completed Two Loads, One Dock in Chrome 157.0.8103.52. The test covered receipt and lot inspection, both putaway moves, safety verification, three deliveries, full named save and Continue with both states preserved, direct trial export and identical replay, closed-snapshot feedback, and scenario JSON import/export. The browser reported no runtime errors.


## r38 and r39 exact-artifact verification

- All 43 r38 and 44 r39 source suites passed. The extracted Windows executables passed play, save, backup recovery and separate restart. Their resource packs passed the dock-to-dispatch case, component assembly, manual save/resume, Replay and keyboard Build and inspection.
- Chrome 157 verified the exact r38 Web ZIP. Two Loads, One Dock completed through receiving, lot checks, putaway, safety and shipping. IndexedDB restored the named save and its Ghost. Paired and named-plan comparison exports replayed with equal JSON.
- Chrome verified the exact r39 Web ZIP. It rejected an incompatible layout without changing the receiver, then previewed and applied a compatible file. The scenario export preserved the orders, logistics, workforce inputs and stock. A browser reload restored the named session, aligned Ghost and edited corner. The r39 designer clipped its bottom border at 1440×900, prompting the r40 responsive setup.
- The r38 maximum-site fixture used 24×24 tiles, 32 stations, six workers and 64 orders at paired 12× on the local Intel Iris Xe. Sequential results ranged from 33.9 to 53.7 fps mean and 29.0 to 50.0 ms p95. Performance varied across runs. The smoothness gate remains open.

## r40 exact-artifact verification

- All 45 source suites passed. The extracted Windows executable passed launch, play, save, backup recovery and restart. The resource pack passed the complete dock case, component assembly, keyboard Build, Electrical assembly commissioning and a two-unit warehouse transfer with lot history.
- The r40 Windows resource pack passed four score contexts, transitions, music volume, channel mute and layered cue checks at the audio mixer. The busy mix reached 0.30 peak and remained below clipping.
- Chrome 157 verified the exact r40 Web ZIP at 1440×900 and 800×500. The authored fixture displayed five preflight findings, opened the correct machine and highlighted its tile. Each browser size manually saved and reloaded the scenario with Ghost. Desktop also followed the logistics finding to its receipt. The compact Entries/lane field clipped, leading to the r41 label fix.
- The r40 maximum-site fixture sampled 60 simulated minutes at paired 12×, 1440×900. On the local Intel Iris Xe it averaged 57.7 fps with 27.5 ms p95. Previous runs varied on the same hardware. Traffic took 0.35 s and six paired 220-minute trials took 5.18 s in this run.

## r41 exact-artifact verification

- All 46 source suites passed. The extracted Windows executable passed play, save, backup recovery and a separate restart. The Windows resource pack passed the dock workflow, component assembly, manual save/resume, Replay, and keyboard Build. It also passed the extra collection quote and confirmation at 800×500 and the Rush Order promise comparison with trace and Back.
- Chrome 157 opened the exact r41 Web ZIP at 800×500. Sandbox showed the full Entries/lane control, edited the case name and opening resources through Basics, downloaded the updated draft and started it with the original three orders. The extra carrier booking charged $350 and survived named save, reload and Continue, while Ghost kept its original cash and carrier schedule.
- The r41 maximum-site Windows fixture completed at 24×24, 32 machines, six crew, 64 orders and paired 12×. Two measured runs averaged about 22 fps, with p95 frame times of 71–80 ms. Large-site smoothness remains an open issue.
