extends "res://tests/test_case.gd"
## #312: pressing Run in the guided shift, after the relocation tool, leaves the floor camera where it was
## (no pan or zoom change, no jump to a corner).

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.start_guide()
	game.selected_station=1
	await process_frame
	game.fork_baseline()
	await process_frame
	check(game.model.place(1,Vector2i(4,3),1).begins_with("Layout updated"),"Assembly relocates next to Cutting")
	await process_frame
	var pan: Vector2=game.pan
	var zoom: float=game.zoom
	var origin: Vector2=game.origin
	game.play_button.pressed.emit()
	for frame in 6: await process_frame
	check(game.running,"Run starts the shift")
	check(game.pan==pan and is_equal_approx(game.zoom,zoom) and game.origin==origin,"Run leaves the camera alone: pan %s zoom %s" % [game.pan,game.zoom])
	game.play_button.pressed.emit()
	await process_frame
	check(game.pan==pan and is_equal_approx(game.zoom,zoom),"pausing leaves it alone too")
	if failures.is_empty():
		print("PASS: run camera %d checks: Run and pause leave pan, zoom and origin unchanged in the guided shift." % checks)
		quit(0)
	else:
		print("FAIL: %d run camera checks failed." % failures.size())
		quit(1)
