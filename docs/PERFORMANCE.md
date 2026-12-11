# Release-build performance and size

Measurements of one machine, not thresholds a player can rely on and not acceptance of PX-099 or HC-32. No worker count is claimed as supported.

## Method
`python -m harness.perf_release --target web --sizes <real export folder>` exports a staging copy of the game as a **release** build with `tests/performance_tests.gd` as its main loop, and runs it on `Training/mature-workshop.json` (50 workers, 22 stations). The game packages hold no benchmark. `--target windows` does the same for Windows and needs the Windows export template.

## Browser release build, 2026-12-10
Commit `62ff60a`, build20-dev. Headless Chrome 158, 1440×900, Intel Iris Xe (Direct3D11), Windows 11. Other development work was running on the machine, which inflates and spreads the figures.

| Measure | Median | p95 | Max |
|---|---|---|---|
| Frame to frame, paused | 30.5 ms | 223.4 ms | 256.1 ms |
| Frame to frame, running at 1× | 224.0 ms | 287.4 ms | 317.5 ms |
| Frame to frame, running at 60× | 320.4 ms | 579.6 ms | 585.4 ms |
| One simulation tick | 8.4 ms | 21.8 ms | 44.7 ms |
| Eight ticks (one frame's worth at 60×) | 60.4 ms | 139.8 ms | 155.9 ms |
| Floor draw, default zoom (CPU side) | 33.8 ms | 54.2 ms | 86.6 ms |
| Save | 147.9 ms | 155.8 ms | 155.8 ms |
| Load and restore | 143.1 ms | 149.4 ms | 149.4 ms |

- **This site is not responsive in the browser.** The medians are about 4 frames a second at 1× and 3 at 60×. A 60 frames-a-second budget is 16.7 ms and 30 is 33.3 ms; running play misses both by a wide margin. At 60×, 240 game minutes passed in 15 seconds.
- An earlier run the same day on the uncommitted tree was slower: 450 ms median frame at 60× and 12.0 ms median tick.
- Not measured: input delay, GPU time, memory (release builds report none), a visible browser window, any other browser or machine. How fast headless Chrome would pace an empty page was not checked.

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
