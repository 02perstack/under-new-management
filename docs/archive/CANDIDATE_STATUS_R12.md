# Work in Motion r12 verification and open work

This ledger groups overlapping requirements. DESIGN_BACKLOG.md and the source bundle’s Design research folder preserve the original reviews. All changes below are local.

| Scope and source | Owner | Evidence in r12 | Open acceptance work |
|---|---|---|---|
| Shell and saves (project brief, release gate) | Integration | UI, save recovery and training tests | Rehearse the complete menu, cancel, restart and quit flow by hand on a clean Windows account. Exercise older saves from actual player builds. |
| Live/Build (UX benchmark, interaction design, role reviews) | Integration | UI suite and order/worker inspector wiring | Complete inspector history, keyboard-only operation, remapping, text scaling and narrow/high-DPI checks. Exercise placement and undo with mouse and keyboard. |
| Art and sound (visual references, release gate) | Art and audio | Audio playback probe and UI suite | Finish modelled machine assets, crew portraits and batch handoff animation. Observe whether players can trace a batch at normal zoom. Verify browser audio. |
| Planner and situation trainer (sandbox requirements, role reviews) | Site editor | Editor, layout and scenario suites validate transactional edits, imports and scheduled outage/absence authoring | Finish visual supply and demand event editing, physical belt placement and congestion, clearance analysis and qualified recovery. Validate unit-labelled reports with sample sites before using observed factory data. |
| Factory, crew, quality, commercial and campaign (design backlog, role reviews) | Simulation | Automated seven-shift campaign runs for all three origins plus dedicated people, product, quality, finance and commercial suites | Deepen buffers, shared tooling, component assembly, mentoring, relationships, sampling and corrective action. Verify capacity-aware quoting, commissioning and alternate strategies across sectors and difficulties. |
| Ghost and workshops (design backlog, facilitator guide) | Experiment | Configured severity, reproducibility, isolation, aligned order evidence, guided shift and five workshop cases exercised by automated suites | Add named saved variants and cancellable experiments. Observe a facilitator leading an independent case and learners applying the same reasoning to a second case. |
| Distribution (release gate, deployment guide) | Integration | Godot 4.7.2 Compatibility, Windows x64 and single-threaded Web presets | Verify clean Windows and browser matrix, including import, download, reload, fullscreen, scaling, audio and larger Ghost runs. Publish only when repository access is restored. |

## External sessions

- Give a fresh player the launch guide and no coaching. Record the first meaningful choice, stalls, whether they can explain the trade-off, and whether they choose to replay. Watch a second player run Your First Shift Away through disruption, recovery, review and reload.
- Give a facilitator the workshop guide and two fictional cases. Observe setup, comparison, export and debrief. Ask the learner to apply the reasoning to the second case.
- Ask an operations or safety specialist to inspect assumptions and units against observed site data before claiming predictive or safety validity. The included cases are illustrative.
- On a clean Windows account extract the ZIP into a path with spaces. Launch, play, save, quit, relaunch and Continue. Repeat with a damaged primary save and intact backup. Record Windows version, display scale, result and logs.

## Exact artifact checks

- All 19 Godot 4.7.2 headless test scripts passed. The campaign test ran seven shifts for each of three origins. The training test ran all five included cases.
- The Windows x64 ZIP was extracted to a path with spaces. The executable passed play/save and a second-process resume from an intact backup after intentional primary-save corruption. This used a separate application-data folder on the build machine. The second launch logged OpenGL shader initialization errors before passing the functional check. A clean-machine visual run is pending.
- The Web export completed. The browser preview timed out, and a local HTTP probe was denied socket access. Rendering, input, save reload, import, downloads and audio remain unverified for r12.
- The source ZIP includes the Pages workflow and design research. GitHub publishing remains pending account access.
