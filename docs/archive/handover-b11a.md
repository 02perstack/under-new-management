# 11A handover (incomplete: usage limit reached)

Done: proof_logistics_tests.gd (82 checks) and proof_save_tests.gd (38 checks) pass when run alone. They are NOT yet registered in harness/config.json or requirements.json (ACC-101/102 entries, completion patterns, status updates still to do).
Not done: proof_planner_tests.gd (HF-19/20/22) was not written. proof_crowded_build_tests.gd is uncommitted and WIP: after a Build-mode compound move (game.activate_floor_tile) then game.layout_history_step(false), station state stays moved even though the status says "Layout change undone." (model-level move + undo_layout works). Needs investigation: possible real defect in the in-game undo path, or a test setup issue.
Gaps found by reading source (no test can prove these yet): no "10 ft 6 in" parser or mm-precision storage (tile scale is integer cm) -> HF-19 stays open; blueprints only build on an empty floor, no sub-layout duplicate -> PX-033 open; no equipment reservation/location tracking and no "requires review" fit state -> HF-14, HF-11 open.
Setup note: a fresh worktree needs `godot --headless --editor --import --quit` (isolated env) before suites run.

## Update (resumed)
- proof_crowded_build_tests.gd and proof_planner_tests.gd now exist and pass. The earlier in-game undo "failure" was a test bug (int vs float cash in the signature), not a source defect.
- DEFECT (planner_area_templates.gd apply): the dock-overlap test `[x,y] in [site.receiving,site.get("dispatch",site.receiving)]` compares int arrays with the float arrays produced by JSON parsing, so it never matches. Repro: draft=JSON.parse_string(Scenario.template()); AreaTemplates.apply(draft,index_of("Dock access lane"),Vector2i(0,3),false) returns a draft with aisle tiles covering receiving (0,5) instead of the error "The template overlaps an existing area or dock." Fix owner: B12 planner session; then add the check to proof_planner_tests.gd.
