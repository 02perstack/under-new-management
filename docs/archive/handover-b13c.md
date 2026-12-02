# Build 13C hand-over: art and animation pass

Branch `b13c-build13`. Requirements touched: HC-25, HC-26, HC-29, HF-25, PX-021, PX-022, PX-025, PX-026, PX-029 (all stay **open**: appearance needs owner review). New acceptance: ACC-180..185 in `art_vocabulary_tests.gd`.

## What changed
- `motion_art.gd` (new): eight stage motions (saw, press, scan, form, spindle, weld, spray, solder), drawn only while a station is Working. With motion off the part sweeps once with job progress, so early and late frames differ.
- `crew_look.gd`: `shapes(worker, pose, motion)` takes an optional `{swing, lift}`; walking workers now step (the procedural figure never did), carried cargo lowers at pickup and putdown, reduced motion snaps to before/after. Figures are baked once per look/pose/motion and drawn with one canvas transform.
- `sector_art.gd` (new): fabrication, electrical and industrial each get three signature storage props on the yard apron, never on floor tiles or near receiving/dispatch/yard truck.
- `screen_art.gd` (new): title, campaign, Sandbox and Review illustrations from UiTheme tokens and one shared frame (data layers, drawn by `ScreenArt.draw(canvas, rect, kind)`).
- `floor_painter.gd`: calls the above; the old three-stage `draw_machine_cycle` was replaced by `MotionArt.draw`.

## Hook requests for 14B (main.gd / shell.gd / wall_view.gd are not mine)
1. **PX-029**: show `ScreenArt` on the title, campaign, Sandbox and Review screens, e.g. a `Control` whose `_draw` calls `ScreenArt.draw(self, Rect2(Vector2.ZERO, size), "title"|"campaign"|"sandbox"|"review")`.
2. **PX-025**: machine-to-worker handoff (a crate lifted off the machine output onto the worker) needs the simulation to expose the pickup/putdown tick; today only the worker side (lift/steps) is animated.
3. **Performance**: `wall_view.gd` `segments()`+`draw()` costs about 22 ms of the ~60 ms frame in the mature workshop (largest remaining item). `floor_art.draw_fixtures` ~5 ms; per-worker name `draw_string` ~3 ms.

## Owner review
Contact sheets in `work/dev-b13c-review/`: stage motion stills, crew poses, screen illustrations, and a mature-workshop floor capture per sector. Sector props sit on the back (north) edge for fabrication and electrical and can be hidden by back walls in Up/Cutaway wall modes.

## Performance (performance_tests.gd, headless dummy renderer, loaded machine so noisy)
Floor draw default zoom mean/p95: 113.8/157.1 ms -> 61.1/64.6 ms; max zoom: 89.4/109.5 -> 64.0/70.7 ms. The idle frame also fell (53.6 -> 31.7 ms) because other sessions were running, so the net draw cost is about 60 -> 29 ms at default zoom. Cause: `CrewLook.shapes` rebuilt ~70 dictionaries per worker per frame.
