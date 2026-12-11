extends "res://tests/test_case.gd"
## Guards the browser frame rate with 50 workers (docs/PERFORMANCE.md): the floor keeps to the batched shapes,
## and the frame pacing changes when the screens update, never what happens in the shop.
const Scenario=preload("res://game/sim/scenario_io.gd")
## Redrawn while a shift runs. In a browser each of these draw calls costs its own buffer and GPU call.
const FLOOR_FILES=["render/crew_look","render/dock_truck_art","render/floor_art","render/floor_painter","render/motion_art",
	"render/sector_art","render/vehicle_art","ui/floor_camera","ui/floor_hud","ui/floor_signals","ui/foreman_guide",
	"ui/inventory_surface","ui/placement_tool","ui/wall_view"]

func run() -> void:
	floor_uses_batched_shapes()
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	crowd_index_places_people_as_before(game)
	pacing_changes_no_result(game)
	if failures.is_empty():
		print("PASS: batched floor shapes, same worker positions, same shift under frame pacing (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

func floor_uses_batched_shapes() -> void:
	var slow:=RegEx.create_from_string("[.\\t ](draw_circle|draw_colored_polygon|draw_polygon|draw_polyline|draw_arc)\\(|draw_(dashed_)?line\\([^#\\n]*,true\\)|draw_rect\\([^#\\n]*,false[,)]")
	for file in FLOOR_FILES:
		var source: String=FileAccess.get_file_as_string("res://game/%s.gd" % file)
		check(not source.is_empty(),"%s.gd is read" % file)
		var found: RegExMatch=slow.search(source)
		check(found==null,"%s.gd draws shapes through batched.gd, not %s" % [file,found.get_string() if found else ""])

func fresh(game) -> void:
	game.restore_save_data({"current":Scenario.parse(FileAccess.get_file_as_string("res://Training/mature-workshop.json")).model.s,"ghost":null,"opening_shift":{},"guide_progress":{}})

func crowd_index_places_people_as_before(game) -> void:
	fresh(game)
	for minute in 90: game.model.tick()
	var workers: Array=game.model.s.workers
	workers[1].cell=workers[0].cell.duplicate()
	var scanned: Array=workers.map(func(w): return game.floor_camera.worker_screen_position(w))
	game.floor_camera.index_crowds()
	var indexed: Array=workers.map(func(w): return game.floor_camera.worker_screen_position(w))
	game.floor_camera.crowds=[]
	check(scanned==indexed,"the per-redraw tile index puts every worker where the full scan did")

## Plays the same 40 minutes at 60x with and without pacing; returns the saved state.
func play(game, paced: bool) -> String:
	fresh(game)
	game.paced=paced
	game.speed=60
	game.running=true
	game.accumulator=0.0
	var target: int=game.model.s.minute+40
	var frames: int=0
	while game.model.s.minute<target and frames<4000:
		frames+=1
		game.running=true
		game._process(game.SECONDS_PER_TICK/game.speed)
	game.running=false
	check(game.model.s.minute==target,"40 minutes were played (paced %s, reached %d of %d)" % [paced,game.model.s.minute,target])
	if game.ghost!=null: check(game.ghost.s.minute==game.model.s.minute,"Ghost is on the same minute as the live shop")
	return JSON.stringify(game.model.s)

func pacing_changes_no_result(game) -> void:
	check(not game.paced,"headless suites step exact tick counts")
	var plain: String=play(game,false)
	check(play(game,true)==plain,"pacing leaves the shop exactly as it was without it")
	# A long stall asks for far more ticks than fit; the paced loop runs some and does not owe the rest.
	fresh(game)
	game.paced=true
	game.speed=60
	game.running=true
	var before: int=game.model.s.minute
	game._process(5.0)
	var ran: int=game.model.s.minute-before
	check(ran>=1 and ran<=game.MAX_TICKS_PER_FRAME,"a stalled frame runs between 1 and %d minutes (%d)" % [game.MAX_TICKS_PER_FRAME,ran])
	check(game.accumulator<=game.MAX_TICKS_PER_FRAME*game.SECONDS_PER_TICK,"unplayed time is dropped, not owed")
	game.running=false
