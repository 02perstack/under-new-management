# Save fixtures

`baseline-2026-11-18-campaign-save.json` is a real save envelope written by the source at tag
`baseline-2026-11-18-handoff` (build `r67-dev`, three stages, save format 1). It was produced
headlessly with an isolated profile:

1. `git archive baseline-2026-11-18-handoff` into `harness/runtime/econ-baseline-src/`.
2. A one-off script there opened a Standard campaign on a functioning shop with chapters, set a
   three-entry crew plan, and ticked until two orders were delivered (minute 113). It then wrote
   `{"version":1, "build":"r67-dev", "current":…, "ghost":…}` exactly as `main.gd` `save_game` does.

No player profile was read or written. `save_format_tests.gd` (ACC-015) loads this file, migrates it
to the current format and validates it.

`build4-crew-r2-campaign-save.json` is a real save envelope written by `main.gd save_game` at tag
`candidate-build4-crew-r2` (build `build4-dev`, three stages, no `save_format`/`stage_count`, no station
cost, crew wellbeing and rapport already present). It was produced headlessly:

1. `git archive candidate-build4-crew-r2` into a scratch directory outside the project, then a Godot
   import there.
2. A one-off script instantiated `main.tscn`, started a Standard functioning-shop campaign with
   chapters, forked the Ghost, set a crew plan, played shift 1, opened shift 2, ticked until two
   orders were delivered plus 20 minutes (minute 277), and called `save_game(1, "Build 4 crew campaign")`.
3. The resulting `user://save_2.json` (isolated APPDATA, LOCALAPPDATA, XDG_* and TEMP/TMP under
   `harness/runtime/`) was copied here unchanged. Its opening shift is empty, as written by that build.

`save_integrity_tests.gd` (ACC-040) writes both fixtures to a slot file in the isolated user profile
and loads them through `read_slot` and `parse_save_text`.

`format2-training-save.json`, `format2-sandbox-save.json` and `format2-workplace-save.json` (#91) are
made from current saves, because no older build of these modes is tagged. They were produced headlessly:

1. A one-off script started each mode with the model alone: a new training model, `start_sandbox(0)`,
   and the workplace from `scenario_io.gd` `template()`. It ticked each one to minute 60.
2. It undid what `migrate_state()` adds below format 3 and 4. It removed `mode`, set `save_format` to 2,
   removed each station `cost` that equals its stage price, and, for a business without a workplace,
   removed worker `wellbeing` and `crew_rapport`. It kept `stage_count`, so jobs keep their stages.
3. It wrote a version-1 envelope with no Ghost, build `format2-fixture`, as `main.gd` `save_game` does.

These are reconstructions, not saves written by a real older build. `save_format_tests.gd` writes each
one to a slot in the isolated user profile, loads it through `read_slot`, and expects its mode back.
