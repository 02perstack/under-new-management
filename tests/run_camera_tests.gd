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
	# #1305: photo mode hides the interface and stops the clock, saves a picture and changes nothing in the model.
	game.running=true
	var before: String=JSON.stringify(game.model.s)
	var shown: Array=game.get_children().filter(func(node): return node is Control and node.visible and node!=game.floor_backdrop)
	game.floor_camera.enter_photo_mode()
	check(not game.running and shown.all(func(node): return not node.visible) and game.floor_camera.photo_caption_label.visible,"photo mode pauses and hides every interface panel, keeping only the caption")
	check(game.floor_backdrop.visible and not game.floor_camera.photo_caption_label.text.ends_with("· "),"#62: the picture keeps the ground and the caption has no loose end")
	check(game.floor_camera.photo_caption_label.text.contains("Shift %d" % int(game.model.s.get("business",{}).get("shift",1))),"the caption names the shift: "+game.floor_camera.photo_caption_label.text)
	var path: String=game.floor_camera.save_photo(Image.create(8,8,false,Image.FORMAT_RGB8),"test")
	check(not path.is_empty() and FileAccess.file_exists(path),"the picture is written to the user folder: "+path)
	DirAccess.remove_absolute(path)
	check(game.floor_camera.save_photo(null,"test").is_empty(),"no picture, no file")
	# G-218: from the pause menu, through Settings, photo mode starts on the floor.
	game.floor_camera.leave_photo_mode()
	game.shell.enter_session()
	game.shell.open_pause()
	game.shell.open_settings()
	game.shell.open_display_settings()
	var entry: Array=game.shell.menu_box.get_children().filter(func(node): return node is Button and node.text.begins_with("Photo mode"))
	entry[0].pressed.emit()
	check(not game.shell.is_open() and game.floor_camera.photo_hidden.size()>0 and not game.play_button.is_visible_in_tree(),"G-218: photo mode from the Settings page hides the menu and the interface")
	game.floor_camera.leave_photo_mode()
	check(shown.all(func(node): return node.visible) and game.floor_camera.photo_hidden.is_empty() and JSON.stringify(game.model.s)==before,"leaving restores the interface and the model is identical")
	if failures.is_empty():
		print("PASS: run camera %d checks: Run and pause leave pan, zoom and origin unchanged in the guided shift." % checks)
		quit(0)
	else:
		print("FAIL: %d run camera checks failed." % failures.size())
		quit(1)
