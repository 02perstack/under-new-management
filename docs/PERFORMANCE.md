# Performance

**For players with large sites and for engineers.** How fast the game runs, how much memory it uses and what limits it.

**In short**

- The largest sample site (50 workers, 22 stations) reaches 60 frames a second in the browser only while paused. It runs at about 25 to 36 at normal speed and about 14 at 60× speed.
- The browser build peaked at 198.8 MB of game memory on that site.
- The public browser preview downloads about 43 MB. On one laptop it was ready in 10 to 20 seconds and held 60 frames a second on the first floor.
- A Windows build has been timed only without a screen, so its frame rate is unknown.

- The target is 30 frames a second at 1× with 50 workers in the browser. When the game comes close to missing it, the floor shows less detail, step by step. How much each step gains has not been measured yet.

These are measurements on single computers, not a promise for yours. No worker count is claimed as supported. No minimum hardware has been set.

## Computers the game was tried on

State on 28 December 2026. Every figure so far comes from **one laptop**. Anything that is not in the first table is untested, which is not the same as "does not work".

| Computer | System | Program | Version | Date | Largest sample site, at 1× |
|---|---|---|---|---|---|
| Laptop, Intel Iris Xe | Windows 11 | Chrome 159, no visible window | `6e0157a`, `6cced61` | 25 December 2026 | 25 frames a second |
| The same | Windows 11 | Edge 159, no visible window | `6e0157a`, `6cced61` | 25 December 2026 | 27 frames a second |
| The same | Windows 11 | Chrome 158, no visible window, floor only | `943c437` | 11 December 2026 | about 36 frames a second |

| Untested | |
|---|---|
| Any second computer | Older or slower laptops, computers with 4 GB, AMD and NVIDIA graphics |
| Other systems | Windows 10, macOS, Linux, ChromeOS, phones and tablets |
| Other browsers | Firefox and Safari |
| The Windows program in a visible window | Its frame rate has not been measured |

To add a computer, follow the [method](#method) and send the result with the model, the memory, the system and the version on the title screen. Four more ordinary computers are wanted ([#1563](https://github.com/02perstack/under-new-management/issues/1563)).

## Method
`python -m harness.perf_release --target web --sizes <real export folder>` exports a staging copy of the game as a **release** build with `tests/performance_tests.gd` as its main loop, and runs it on `Training/mature-workshop.json` (50 workers, 22 stations). The game packages hold no benchmark. `--target windows` does the same for Windows and needs the Windows export template.

The rendered run also times 1× at every [step of detail](#less-detail-before-the-game-gets-slow) and once with the game choosing the step itself. The report gives the draw calls of the last frame beside each time.

## Less detail before the game gets slow
For [#1698](https://github.com/02perstack/under-new-management/issues/1698).

**Target:** 30 frames a second at 1× on the largest sample site (50 workers, 22 stations) in the browser. **Test computer:** the Intel Iris Xe laptop with Windows 11 in the table above, in Chrome at 1440 × 900. It is an ordinary laptop without a graphics card of its own, and the only computer with earlier figures. 30 is a project target, not a standard: people and machines on the floor walk and turn, and 60 was out of reach on this laptop.

While a shift runs, the game counts its frames for three seconds at a time. Under 36 a second, before the target is missed, the floor loses one step:

| Step | What the floor leaves out |
|---|---|
| 0 | Nothing |
| 1 | The soft edges of the 3D floor |
| 2 | Its shadows too |
| 3 | The 3D picture has about half the points and is stretched |
| 4 | The floor is drawn at most 20 times a second |
| 5 | The floor is drawn at most ten times a second |

- The drawn and the realistic floor have no 3D edges or shadows, so they go straight to step 4.
- At steps 4 and 5 the arrow of the First Shift guide moves at the floor's pace too.
- **It does not swing.** A step comes back after about 30 seconds at 36 frames a second or more. If it has to go again, it stays away until you choose another speed or another kind of floor, or open a smaller site.
- **Detail that gains nothing comes back.** A browser does not tell the game how fast its screen is ([Godot](https://docs.godotengine.org/en/stable/classes/class_displayserver.html#class-displayserver-method-screen-get-refresh-rate) always answers -1 there), so a screen of 30 frames a second first looks like a slow computer and loses all five steps in about 15 seconds. When the last step is still slow, the best it reached becomes the limit for that speed, and the steps return one by one, in about two and a half minutes. Steps that did help stay away. Nobody has tried this on such a screen.
- **It does not count** the longest frame of each three seconds (a save, for example), a pause, an open menu, a hidden browser tab or your own limit of 30 frames a second.
- **It changes only the picture.** Labels, warnings and panels keep their full sharpness, and keys and clicks work as before. `tests/detail_steps_tests.gd` plays 30 minutes at every step on the 3D floor, paced as in a window but without a screen, and compares the whole state: all are the same.
- **You can switch it off:** Settings, Window and performance, **Detail of the floor**, **Always full**. The same page says when the floor shows less at the moment.

The most expensive part of a 3D picture, counted from the models without a graphics card (`tests/detail_steps_tests.gd` prints it). A surface is at least one draw call:

| 50 workers, 22 stations | Surfaces | Triangles |
|---|---|---|
| People | 662 | 327,136 |
| Building and surroundings | 214 | 425,052 |
| Machines | 149 | 96,124 |
| Lamps | 132 | 99,968 |
| Parts, racks and docks | 92 | 57,600 |
| All | 1,249 | 1,005,880 |
| The same again for the shadows | 1,249 | 1,005,880 |

The people need more than half of the draw calls, and the shadows can need everything a second time. The building has the most triangles. The edges go first because their loss shows least, not because they cost most. These are counts of the whole site, not times; a picture leaves out what is outside it.

**Not measured:** the frame rate at each step, in a browser or in a window, and so whether the target is reached. The older figures on this page were taken before the steps existed.

## The public browser preview, 2026-12-25
Measured at the public address (commits `6e0157a` and `6cced61`) in Chrome 159 and Edge 159, both without a visible window, at 1440 × 900 on one laptop (Intel Iris Xe), one run each.

| Measure | Chrome | Edge |
|---|---|---|
| Download (compressed) | 43 MB | 43 MB |
| First screen, nothing stored yet | 15.5 and 19.5 s | 9.7 and 11.4 s |
| Title screen and first floor, paused, at 1× and faster | 60 frames a second | 60 frames a second |
| 50 workers, paused | 60 frames a second | 60 frames a second |
| 50 workers at 1× | 25 frames a second | 27 frames a second |

A Market year (260 shifts, four firms) at commit `e7935fc` took just under 7 minutes in Chrome, with other programs busy on the laptop. The save is 9.4 MB, and the storage that Chrome reports for the site grew by 0.7 MB. After a reload the market was offered with all 260 shifts. Resuming it was not tried, and neither was a year in Edge.

The 50-worker figures are lower than the benchmark's 36 below: this is the whole game with its panels, not only the floor. Load time depends mostly on your connection.

## A first visit on a slow connection, 2026-12-29
Measured by `harness/web_smoke.py` in Chrome on one laptop, from a local server, with the line held to 400 kbit/s and 400 ms by Chrome's own setting. One run. No real slow line and no real phone was used.

| From opening the page | Time |
|---|---|
| The words, with the size of the game | 0.7 s |
| The phone lesson, ready to read, from its link | 0.6 s |
| The **Download and play** button | 7.8 s |
| The game: 84 MB of files as they are | 28 minutes, calculated |
| The game: 44 MB, compressed by the server | 15 minutes, calculated |

Nothing of the game is asked for before the player presses the button. The CI run writes the same measures to `slow_connection` in its report and fails when the words take 5 s or the lesson 10 s.

## The three kinds of floor, 2026-12-27
The whole game from source (debug build) in a window on one laptop (Intel Iris Xe), 50 workers and 22 stations, paused, with the floor drawn again every frame. One or two runs of 60 frames each: good for comparing the floors with each other, not a promise for another computer.

| Floor pictures | Time per frame, 1440 × 900 | Textures in graphics memory |
|---|---|---|
| 3D | 18.8 ms | not recorded |
| Drawn | 24.5 to 26 ms | 78 MB |
| Realistic | 25.4 ms (25.9 ms at 1920 × 1080) | 435 MB |

The realistic floor loads a picture when it is first needed and lets go of machine pictures that have not been drawn for 600 frames. Its pictures add about 86 MB to the Windows package. The browser version fetches them only when a player chooses them; its memory use and speed with them have not been measured.

## The first 3D picture in the browser, 2027-01-02
On a first visit the page stood still for 20 seconds or more when the workshop opened (#2267). Measured on the public preview `9edc37c` in the desktop app's built-in browser (Chromium 156) on one Windows 11 laptop, 1440 × 900, through **Start your first shift**. One run each, other programs open. For a first visit, every shader got a new number, so that the browser could not use one it had kept.

| Opening the workshop | Longest pause |
|---|---|
| First visit, before | 26.2 s, of which 25.2 s waiting for the browser to build shaders |
| First visit, without area and spot lights, put in by hand | 4.6 s |
| First visit, published build `697b211` with the change, two runs | 6.6 s and 2.5 s |
| Later visit, shaders kept by the browser | 0.9 s (before the change) |

- **Cause:** Godot builds every 3D material once with all its features, also those that a scene does not use. Ten such programs took about 3 seconds each; the ones the scene then draws with took 0.07 to 0.2 seconds. One of the ten, built alone, took 3.4 to 4.5 seconds, and 0.4 without area lights.
- **Change:** `game/web/page.html` sets the engine's own switches for area and spot lights, which the game does not have. The picture of the first floor looked the same. Two frames before the first 3D picture the game says in English or Spanish that it is preparing the workshop.
- **The start of the game** builds two of the same programs. Its longest pause was 13.6 and 15.3 seconds before, 10.0 seconds with the switches put in by hand, and 8.2 and 5.5 seconds in the published build; the rest was not looked into.
- **How:** the published build was measured in the same way, on the same laptop (Intel Iris Xe graphics) and in the same browser. Its message was on the screen before the pause began. Two runs differ by more than double, so read them as a range. **Not measured:** other browsers and computers, the Windows version, and a first 3D picture outside the workshop, which has no notice.

## Painting in the site designer, 2026-12-31

How long the game works on one painted tile, as the middle of nine strokes with the wall, the storage area and the floor tool. Measured without a renderer on the development laptop, so the time to draw the picture is not in it. Before this change every tile cost what the end of a stroke costs now, because each tile wrote and redrew the whole plan.

| Site | Things on it | One tile | The end of a stroke |
|---|---|---|---|
| 12 × 12 | 4 machines, 4 people | 0.5 ms | 20 ms |
| 16 × 16 | 32 machines, 30 people | 1.8 ms | 88 ms |
| 24 × 24, the largest | 32 machines, 50 people | 2.7 ms | 169 ms |

The estimate that follows a machine over the plan takes 3 ms for one tile on each of the two smaller sites and 6 ms on the largest, with 31 machines.

`tests/site_editor_speed_tests.gd` fails when one tile or one estimate takes longer than 16 ms. An older laptop has not been tried.

## A busy container terminal, 2027-01-01
For [#2224](https://github.com/02perstack/under-new-management/issues/2224). `tests/terminal_busy.gd` builds an invented yard with 667 stacks, 2,000 containers, 100 trucks at the gate and 8 cranes, far larger than the one in the game, and opens it on the page of the terminal. The same start gives the same yard every time.

**The browser has not been measured, so the target of 30 frames a second is open.** To measure it: `python -m harness.perf_release --target web --scene terminal`, which exports a release build and runs it in Chrome without a visible window. Name the computer and write the result here. That command has not been run yet.

What the desktop program showed: a debug build in a window of 2832 × 1770 pixels on the laptop with Intel Iris Xe and an i5-1235U, two runs. **Other work ran on the laptop at the same time, so the times are rough.**

| Median (p95) | Run 1 | Run 2 |
|---|---|---|
| Frame to frame, nothing happens | 16.7 ms (17.1) | 16.7 ms (16.9) |
| Frame to frame, scrolling | 16.7 ms (26.6) | 16.7 ms (17.3) |
| One step: a lift starts or an event happens, and the page shows it | 51.1 ms (70.9) | 49.4 ms (78.5) |
| The rules alone in such a step | 2.1 ms (13.0) | 1.9 ms (14.4) |
| A container is chosen, and all 667 stacks say what they cost | 110.5 ms (127.3) | 112.2 ms (130.8) |

Time stands still between two presses, so a step is one short pause and not a rate. Frames did not get shorter than 16.7 ms, so what lies below is not known.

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

## A site of 500 people, 2026-12-29
For [#1695](https://github.com/02perstack/under-new-management/issues/1695). `tests/large_site.gd` builds the site in memory: ten halls of the 50-person workshop, 500 people, 220 stations and 170 orders on 120 × 48 tiles. It is invented, and it is larger than the game lets anyone build, open or save.

The code before and after this change ran in turns, minute by minute, in one process on the Intel Iris Xe laptop (debug build, no window). **The laptop was shared with other work at the time, so the times are rough**; the counts do not depend on that.

| Lookups for each person and minute (40 minutes) | Before | After |
|---|---|---|
| 50 people | 15.9 | 5.4 |
| 500 people | 101.1 | 2.7 |

A lookup is one question about a tile or the place of a machine (`service_cell`, `station_cells`, `floor_has`). `tests/large_site_tests.gd` fails when 500 people need half as many again for each person as 50 do.

| One minute, mean (median, p95) | Before | After |
|---|---|---|
| 50 people, 480 minutes, run 1 | 19.1 ms (14.5, 38.6) | 10.5 ms (9.1, 17.4) |
| 50 people, 480 minutes, run 2 | 16.6 ms (12.6, 33.4) | 9.5 ms (8.2, 16.4) |
| 50 people, 480 minutes, run 3 | 17.0 ms (12.5, 37.1) | 9.6 ms (8.3, 16.4) |
| 500 people, 120 minutes, run 1 | 812.8 ms (616.7, 2016.6) | 107.2 ms (96.4, 197.1) |
| 500 people, 120 minutes, run 2 | 1025.1 ms (767.8, 2776.7) | 239.5 ms (122.6, 613.4) |
| 500 people, 120 minutes, run 3 | 634.5 ms (402.8, 2094.1) | 186.0 ms (52.8, 600.7) |

- Every tenth minute the whole states of both were compared: none differed.
- On 31 December 2026 the same comparison ran on 22 sample sites, each as it is and again with worn machines, one-way aisles and a closed area: 9,880 minutes, none differed.
- The time went into idle duties: each person who looked for one read every machine and every other person. The minute now reads them once for everybody, and route searches keep their results by tile number.
- Still not smooth: at 1× a minute lasts 300 ms, and with 500 people the simulation alone takes a large part of it. The picture of such a site has not been measured.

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

## A report of a frozen floor
In one playtest the floor stopped moving for about 100 seconds at 12× while the clock kept running ([#1354](https://github.com/02perstack/under-new-management/issues/1354)).

- **A minimised window reproduces it.** The shift kept running while no picture was shown. Since 21 December 2026 the shift pauses when the window is minimised, and says why.
- **A visible, unfocused or covered window does not.** In short runs at 1×, 4×, 12× and 60×, the longest gap between pictures was about half a second.
- **The cause of the original report is not proven.** The issue stays open.

The [full measurements](archive/floor-repaint-2026-12-21.md) are in the archive.
