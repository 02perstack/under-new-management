# Code review: better ways to do things, and the Rust question

> **Working note.** Written by an AI coding agent for the project owner during planning. Kept for background; it is not approved scope.
**Status on 16 December 2026:** each finding below now has an issue. Fixed and closed: 1 (#1024), 2 (#1025), 3 (#1026), 4 (#1027), 6 (#1029), 7 (#1030), 8 (#1031), 9 (#1032), 12 (#1033). Still open: 5 drawing shapes (#1028), 10 screens depend on the main script (#80), 11 history is never trimmed (#1034), and the Rust decision from measurements (#1043). The text below is the 10 December review, unchanged.

Written 10 December 2026 from `origin/main` at `a1107c5`. Timings come from `docs/PERFORMANCE.md` on `claude/integrate-batch7` (pull request 426). Nothing was run, and no code, issues or pull requests were changed. Line numbers are from `origin/main`; your local folder is on another branch, so a link may open a few lines off.

**How far this review went.** I read the main loop, the simulation tick, walking routes, save and load, the main floor drawing, the new class-market server and the web and CI settings. I did **not** read every line: most screens (`game/ui`, `game/planner`) and most of the Python harness were only searched or not opened.

## Rust: not yet

**No Rust now.** The slow part is drawing the floor, and Rust would not make that faster.

### Where the time goes (50 workers, browser release build)

| Part | Time | How sure |
|---|---|---|
| One running frame at 1× | 224 ms | Measured |
| One simulation tick | 8.4 ms | Measured |
| Building the floor's draw commands | 34 ms | Measured |
| Other cost paid only when the floor is redrawn (likely handing new shapes to the browser's graphics) | roughly 150 ms or more | **Inferred**, not measured |

Why I infer it: a paused frame is usually 30 ms, but the slow 5% take 223 ms. While paused, the floor is still redrawn every 250 ms (finding 4), and those slow frames match a running frame, which always redraws. The machine was busy with other work, so treat all figures as rough.

- If the tick were free, 1× would go from 224 ms to about 216 ms.
- At 60×, eight ticks cost 60 of 320 ms. Free ticks would still leave about 4 frames a second.
- Rust code calls the same Godot drawing functions, so the browser's drawing work stays the same.
- Frames that do not redraw still show the whole floor and take about 30 ms. So **keeping** shapes is far cheaper than **making them again**. The best fix is to make each machine and worker its own item, drawn once and then only moved.

### What Rust could speed up later

Only the simulation: mainly route searches. But the whole factory is one Godot `Dictionary` (`model.s`). Rust reading it pays a conversion cost on every access, so moving single functions may gain little. A large gain needs the state rebuilt as Rust types. `game/sim` is about 32,000 lines.

### What it would cost

| Area | Cost |
|---|---|
| Web export | `export_presets.cfg` has extensions and threads both off. Extensions must be turned on, with a different export template. godot-rust web support is [officially experimental](https://godot-rust.github.io/book/toolchain/export-web.html): nightly Rust plus Emscripten. A crash in Rust stops the game. |
| Threads and special headers | Not needed **if** built without threads (a second build option). With threads, the web server must send two [cross-origin headers](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html). |
| SCORM and GitHub Pages | Fine without threads. With threads, you cannot count on a school's learning platform sending those headers. |
| Windows | An extra unsigned DLL to build and ship. The release content checks must learn about it. |
| CI | Rust for Linux (tests), Windows and web. Today CI only downloads Godot and its templates. |
| Saves | A Rust copy of the rules must give the same results to the last digit, on every platform. Cash uses decimals, and saves hold written text. Ghost compares two runs, so any difference shows. |

Not checked: that Godot 4.7.2's web template works with the Emscripten version godot-rust recommends. A one-day trial build would answer that.

### What would change my answer

All of these, measured on a release build:

1. Drawing is fixed.
2. The cheaper tick fixes below are done.
3. A tick with 50 workers is still over about 3 ms in the browser (what 60× at 30 frames a second needs), **or** you want several times more than 50 workers.
4. A profile shows the time is in plain calculation, such as route search, not in reading the dictionary.

Then move only that one part, and compare results against the GDScript version in tests.

### Earlier discussion

The only record in the repository is your decision on [issue 47](https://github.com/02perstack/under-new-management/issues/47): measure release performance before choosing Rust, C++ or a renderer rewrite. An architecture note also says to stay in GDScript and Godot (quoted by an earlier session; I did not open it). This review agrees with both.

## Findings

Sizes: **S** = under half a day, **M** = a few days, **L** = weeks.

### A. Correctness and data safety

**1. Closing the window loses unsaved work.** (S)
- Case: pause, rearrange machines for ten minutes, close the window. Continue loads the last autosave; the changes are gone, with no warning.
- Why: nothing handles the window-close message. Autosave runs on each game hour while running, at shift and order events, and on pause only in Casual mode ([main.gd:1405](../../game/main.gd)). The menu's Quit asks first; the window's X does not.
- Smallest fix: autosave on pause in every mode, and on `NOTIFICATION_WM_CLOSE_REQUEST` when a shift is open. A closing browser tab may not give that message, so also autosave after leaving Build.

**2. A calibration file is written in place.** (S)
- [scenario_calibration_editor.gd:76](../../game/planner/scenario_calibration_editor.gd) writes `user://calibration.json` directly. If writing fails halfway, the old file is already gone.
- Fix: write to a temporary file, then rename, as saves do.

Pull request 426 already holds fixes for six other save and file faults, so they are not repeated here. In the class-market server (not yet on `main`) I found size limits, time limits, random codes and safe page output, and no serious fault.

### B. Speed

**3. Autosave will become the next big stall.** (S) **Fix this together with the drawing fix.**
- Autosave happens every 60 game minutes ([main.gd:1878](../../game/main.gd), run at 1923). A save takes 148 ms in the browser.
- At 60× on a smooth game, 60 game minutes pass in 0.3 seconds. That is about three saves a second, or roughly half of all time spent saving. At 1× it is a hitch every 18 seconds.
- Today slow frames hide this.
- Fix: also require, say, 60 real seconds since the last periodic autosave. Keep the saves at shift end and other events.

**4. A paused game keeps redrawing.** (S)
- [main.gd:1946](../../game/main.gd) redraws every 250 ms (`PAUSED_REDRAW_MS`) even when nothing changed. If one redraw is about 200 ms, a paused browser game is busy most of the time.
- Also, every paused frame hashes the whole save and the Ghost to look for changes ([floor_painter.gd:313](../../game/render/floor_painter.gd)).
- Fix: raise the safety redraw to a few seconds, and compute that hash a few times a second instead of every frame.

**5. Drawing: try cheaper shapes before any rewrite.** (S to try)
- `diamond()` ([floor_painter.gd:193](../../game/render/floor_painter.gd)) draws a polygon plus a smoothed outline, and is used for many tiles. About 55 line, arc and circle calls in `game/render` ask for smoothing.
- My understanding is that Godot's web renderer groups simple rectangles and primitives far better than polygons and smoothed lines. **Not verified here.**
- Test: turn smoothing off, then use `draw_primitive` in `diamond()`, and measure each. If it helps, also draw still things (machine bodies, floor marks) on a layer that redraws only on change, as the backdrop already does.

**6. Every frame walks every order ever made.** (S)
- `floor_signals.watch()` runs each frame ([main.gd:1842](../../game/main.gd)). For each delivered or paid order it builds and translates a message, then throws it away because it was already shown ([floor_signals.gd:225](../../game/ui/floor_signals.gd)).
- The cost grows the longer a game lasts. The 50-worker test is short, so it does not show this.
- Fix: check "already told" before building the text, and run `watch()` only when the clock or orders change.

**7. The tick rebuilds the same lookups again and again.** (S to M)
- In a site with rooms, each walking worker each minute calls `blocked()` and `walking_step_allowed()` ([simulation.gd:3443](../../game/sim/simulation.gd)). `blocked()` rebuilds the belt map and scans every machine; the other rebuilds the one-way map and hashes the room list.
- `assign_work` searches a fresh route from each free worker for each waiting batch ([simulation.gd:3594](../../game/sim/simulation.gd)).
- Fix: build `path_context()` once per tick and check steps against it; keep each worker's search for the rest of that tick. Routes stay the same.
- This comes from reading the code, **not from a profile**. Time `advance_crew` and `assign_work` first.

**8. Loading and saving check the layout the slow way.** (S)
- `valid_layout()` ([simulation.gd:3019](../../game/sim/simulation.gd)) calls `path_between` for every machine, worker and batch, rebuilding the map each time. Save and load run it for the current shift, the Ghost and the opening shift.
- Fix: one `path_context()` and `route_in()`, which already exist. This should cut much of the 148 ms save; measure it.

**9. Keep the frame rate even when ticks are slow.** (S)
- The loop runs up to eight ticks per frame whatever they cost ([main.gd:1864](../../game/main.gd)), twice that with a Ghost.
- Fix: stop after a time limit (for example 10 ms) and carry the rest over. At 60× the clock then runs a little slower instead of the picture stuttering. This is the cheapest way to meet "no frame rate drop" for the simulation part. It is a change in behaviour, so it is your call.

### C. Structure and duplication

**10. Screens depend on the main script.** (L) `game/ui`, `game/render` and `game/planner` refer to `main.` about 3,400 times. This is already [issue 80](https://github.com/02perstack/under-new-management/issues/80). Not worth doing before release.

**11. History is never trimmed.** (M) Orders, their traces and ledger entries only grow, so saves, loads and some per-frame work slow down in long games. Already on your road-to-release list. Measure a 100-shift save before deciding.

**12. Small repeats.** (S) `SECONDS_PER_TICK` is defined in three files (`main.gd`, `floor_painter.gd`, `floor_camera.gd`). Changing one would break smooth movement. Keep one.

## Suggested order

1. Drawing (findings 4, 5; the profiling session owns the redraw fix) **with** autosave (3).
2. Window close (1).
3. Frame time limit (9), then tick and layout lookups (7, 8) after timing them.
4. Orders loop and calibration file (6, 2).
5. Measure again. Only then look at Rust.
