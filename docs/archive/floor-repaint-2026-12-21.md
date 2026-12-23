# Floor repaint measurements, 21 December 2026

> **Archived 22 December 2026.** The full record behind the short summary in [performance](../PERFORMANCE.md#a-report-of-a-frozen-floor). Kept as written.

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

### All speeds, and with the window unfocused or covered, 2026-12-21 (#1354)

Same computer, native Windows editor build, 960x600 window, commit `823369c4`, with up to two other Godot processes running. Each case ran for 5 seconds with nothing over the floor. "Unfocused": another program's window had the focus. "Covered": an always-on-top window hid the whole game window. "Small" is `rush-order.json` (four people, 3 stations); "large" is `mature-workshop.json` (50 workers, 22 stations), the largest shipped workplace file by workers and stations.

Each cell reads: minutes simulated / redraws the floor loop asked for / floor draw callbacks / frames rendered / longest gap between floor draws.

| Factory, speed | Focused | Unfocused | Covered |
|---|---|---|---|
| Small, 1x | 16 / 300 / 301 / 300 / 39 ms | 16 / 298 / 299 / 298 / 44 ms | 16 / 300 / 301 / 300 / 41 ms |
| Small, 4x | 66 / 300 / 304 / 300 / 38 ms | 66 / 297 / 301 / 297 / 40 ms | 66 / 298 / 302 / 298 / 39 ms |
| Small, 12x | 201 / 223 / 247 / 300 / 125 ms | 201 / 218 / 243 / 294 / 113 ms | 199 / 208 / 231 / 285 / 109 ms |
| Small, 60x (shift ended after 1.2 to 1.5 s) | 217 / 50 / 68 / 66 / 102 ms | 217 / 48 / 63 / 61 / 108 ms | 217 / 34 / 51 / 45 / 196 ms |
| Large, 1x | 16 / 207 / 209 / 207 / 70 ms | 16 / 157 / 159 / 157 / 125 ms | 16 / 114 / 116 / 114 / 155 ms |
| Large, 4x | 66 / 151 / 151 / 151 / 133 ms | 61 / 94 / 94 / 94 / 526 ms | 63 / 88 / 88 / 88 / 164 ms |
| Large, 12x | 187 / 45 / 77 / 132 / 139 ms | 103 / 44 / 44 / 85 / 145 ms | 117 / 41 / 51 / 91 / 144 ms |
| Large, 60x | 225 / 51 / 53 / 150 / 136 ms | 168 / 44 / 77 / 116 / 148 ms | 119 / 41 / 48 / 93 / 190 ms |

- **No stall in any of these cases.** The longest gap was about half a second. The middle of the game's own picture was different in every one-second sample.
- Draw callbacks exceed the floor loop's requests because refreshing the screens also redraws the floor. At 12x and faster the floor loop asks at most ten times a second, by design, unless a mark is fading or the foreman is moving.
- The other work on the computer varied between runs, so differences between the columns are not an effect of focus or cover.
- The project sets no low-processor mode (it read as off in the run) and has no setting that stops drawing a covered window.
- `speed_tests.gd` fails when neither the floor loop nor the screen refresh redraws at 12x, and passes while either still does.

**Hypotheses, none of them tested:** the playtest window was minimised (this was possible then; the shift now pauses); the stall needs a run longer than these few seconds; it belongs to the browser build or to another graphics driver; Windows did not show pictures the game had rendered (only the game's own picture was read, not the screen); a panel or dialog hid the floor.
