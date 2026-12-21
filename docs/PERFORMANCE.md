# Release-build performance and size

Measurements of one machine, not thresholds a player can rely on and not acceptance of PX-099 or HC-32. No worker count is claimed as supported.

## Method
`python -m harness.perf_release --target web --sizes <real export folder>` exports a staging copy of the game as a **release** build with `tests/performance_tests.gd` as its main loop, and runs it on `Training/mature-workshop.json` (50 workers, 22 stations). The game packages hold no benchmark. `--target windows` does the same for Windows and needs the Windows export template.

## Browser release build, 2026-12-11
Headless Chrome 158, 1440×900, Intel Iris Xe (Direct3D11), Windows 11. 50 workers, 22 stations. "Before" is commit `50567ed`, "after" is `943c437`, run back to back. A leftover test process was using one processor core during both; the machine was otherwise quiet (1–7% load at the start of each run). Frames are timed over up to 15 seconds.

| Median (p95) | Before | After |
|---|---|---|
| Frame to frame, paused | 21.6 ms (159.6) | **16.7 ms (24.1)** |
| Frame to frame, running at 1× | 183.3 ms (235.9) | **27.4 ms (49.6)** |
| Frame to frame, running at 60× | 207.6 ms (385.1) | **71.5 ms (105.8)** |
| Floor draw, default zoom (CPU side) | 19.3 ms (25.2) | 13.3 ms (17.8) |
| One simulation tick | 4.4 ms (11.8) | 5.4 ms (14.8) |
| Save | 72.3 ms | 69.4 ms |
| Load and restore | 149.2 ms | 156.2 ms |

- **60 frames a second (16.7 ms) is reached only while paused.** At 1× the median is about 36 frames a second and at 60× about 14. An earlier run of the same code on a busier machine gave 16.6 ms paused, 26.7 ms at 1× and 44.7 ms at 60×, so the 60× figure varies widely.
- **60× is not really 60×.** The game asks for 200 game minutes a second. Before, it ran about 36; after, 21–27, because ticking now stops after 10 ms of a frame so that the picture keeps moving.
- Not measured: input delay, GPU time, a visible browser window, any other browser or machine.

## Where the time went
- In WebGL, Godot gives every circle, polygon, outline and smooth line its own buffer and GPU call. `game/render/batched.gd` draws them as batched triangles; floor screenshots before and after differ by more than a quarter of full brightness in under 0.06% of pixels. `tests/frame_cost_tests.gd` fails if a floor file goes back to the direct calls.
- Finding where to draw each worker scanned the whole crew twice per worker (about 8 ms a redraw).
- While running, the screens refresh and (at 12× and faster) the floor redraws at most ten times a second, and the periodic autosave also waits a minute of real time. Headless suites are not paced; the same suite checks that pacing leaves the shop's state unchanged.

## What is left
- With the floor redraw switched off entirely, a frame at 1× **still took about 19 ms** in an instrumented browser run, so redrawing less cannot alone reach 60 frames a second at 50 workers: the amount drawn by the floor and the screens together has to shrink, or be cached as pictures.
- Giving each worker and machine its own canvas item (moved, not repainted) was **not built**. In the instrumented run, taking all worker drawing script out saved about 11 ms of a 46 ms frame at 1×; about 8 ms of that was the position scan above, since fixed, so little is left to gain for workers.
- At 60× a tick (median about 5 ms, up to 38) is the limit on how fast game time can pass.

## Peak memory in release builds
Release builds count no static memory, so `harness.perf_release` measures the process from outside: in the browser, the size of the game's WebAssembly memory (it only grows, so its size at the end is the peak of the run); on Windows, the process's peak working set and peak private bytes.

- **Browser release build, 2026-12-17:** WebAssembly memory peaked at **198.8 MB** for the 50-worker, 22-station benchmark (main `234e84f`; headless Chrome 158, Intel Iris Xe, one run). This is the whole heap: engine, scripts, scene and game state.
- The editor (debug) suite's 249 MB limit counts something else: allocations Godot tracks in a debug build, whose peak comes mostly from compiling about 250 scripts at startup (`localization.gd` alone takes the peak from 25 to 205 MB in the editor build). The two numbers cannot be compared directly.
- **Limits (owner decision 2026-12-17, #1093):** release-build peak memory is held to the measured baseline times 1.5 in `MEMORY_LIMITS` in `harness/perf_release.py`, and a breach fails the run. Browser: 198.8 MB, limit 298.2 MB. Headless Windows release (CI runner, higher of two runs): peak working set 276.0 MB (limit 414.0) and peak private bytes 242.8 MB (limit 364.2). The editor suite's peak static memory now only warns (`EDITOR_WARNINGS` in `tests/performance_tests.gd`), because it mostly measures compiling scripts in a debug build.

## Thresholds per build (#47)
`tests/performance_tests.gd` holds one regression baseline per build and applies the one for the build it runs in; the report names that build. A threshold is the baseline times 2 (2.5 for single maxima, 1.5 for save size and memory). They catch large regressions on the machine they were recorded on; they are not frame-rate targets.

- **Editor (debug) build:** the slowest of four local headless runs (see the comment above `budgets()`).
- **Headless release build:** the slowest of three CI headless Windows release-export runs on main, 2026-12-15 (commits `0ac491f`, `d371b50`, `35bf0f8`; shared runner, Xeon Platinum 8370C, 4 logical CPUs, no GPU). Tick mean 5.20 ms, p95 9.85 ms, max 21.84 ms; eight ticks p95 52.74 ms; floor draw p95 17.31 ms (default zoom) and 18.82 ms (max zoom); save 27.98 ms; load 65.61 ms; save 107,602 bytes. Static memory and the Ghost frame are not recorded for this build: release builds count no static memory, and the CI report did not print the Ghost row (it does now).
- **Browser and rendered Windows release builds:** no threshold recorded; their reports say so. The 2026-12-11 browser numbers above are one run on one machine.

## Sizes of the real browser export
| File | Size |
|---|---|
| `index.wasm` | 37.68 MB |
| `index.pck` | 10.17 MB |

The pack was 12.54 MB before `docs/` and the save fixtures were left out of it. A save of this site is 107,602 bytes.

## Windows release build, headless, 2026-12-10
[CI package job](https://github.com/02perstack/under-new-management/actions/runs/48729775275/job/149802519580) of the pull request (merge commit `7fefddf`): shared runner, Xeon Platinum 8573C, 4 logical CPUs, **no GPU and no renderer**.

| Measure | Median | p95 | Max |
|---|---|---|---|
| One simulation tick | 4.4 ms | 12.7 ms | 23.8 ms |
| Eight ticks (one frame's worth at 60×) | 44.3 ms | 71.8 ms | 86.6 ms |
| Floor draw, default zoom (CPU side) | 17.5 ms | 23.4 ms | 25.4 ms |
| Save | 102.2 ms | 114.2 ms | 114.2 ms |
| Load and restore | 113.2 ms | 119.6 ms | 119.6 ms |

These are not frame rates. The simulation work for one frame at 60× alone is over the 33.3 ms budget for 30 frames a second. A rendered Windows run on a player-like computer is still needed; the CI job repeats the headless one and keeps `report.md` in its `release-record` artifact.

## Floor repaint at 12x, 2026-12-21 (#1354)

Report: the floor looked frozen for about 100 seconds at 12x while minutes kept passing. Measured in an isolated 1152x720 window (Godot 4.7.2, Windows 11, Intel Iris Xe, frame pacing on, other work running on the computer, so frame times are pessimistic).

| Phase at 12x | Seconds | Minutes simulated | Floor draw callbacks | Frames presented | Longest gap between draws |
|---|---|---|---|---|---|
| First Workshop, window visible | 10.3 | 207 | 273 | 330 | 306 ms |
| Mature workshop, visible | 12.1 | 361 | 218 | 245 | 491 ms |
| Casual Factory, visible | 12.0 | 473 | 259 | 697 | 339 ms |
| Mature workshop, window minimised | 6.0 | 129 | 81 | **0** | 237 ms |
| Same shift, window restored | 4.0 | 104 | 71 | 77 | 110 ms |

- **Reproduced:** with the window minimised, the shift keeps running and the floor keeps asking to be drawn, but the engine presents no frame. A capture of the window then shows an old picture. It recovers when the window is restored. **Since 21 December 2026 (owner decision, #1354) the shift pauses when the window is minimised and says why; the table above was measured before that.**
- **Not reproduced:** a stall in a visible window. The longest gap was half a second.
- **Not established:** that the playtest window was minimised or covered. That is a hypothesis; the original profile was not kept.
- No drawing code was changed. `speed_tests.gd` now checks that a running floor is drawn repeatedly at 12x; the paused-floor redraw limit is unchanged and still tested.
