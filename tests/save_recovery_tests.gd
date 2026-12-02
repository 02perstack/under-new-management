extends SceneTree

func _initialize() -> void:
	call_deferred("run_test")

func run_test() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var slot=100000+int(Time.get_unix_time_from_system())
	var paths=game.slot_paths(slot)
	game.fork_baseline()
	game.save_game(slot,"Usable backup")
	for i in range(12):
		game.model.tick()
		game.ghost.tick()
	game.save_game(slot,"Newest")
	var backup: String=FileAccess.get_file_as_string(paths[1])
	assert(not backup.is_empty(),"Second save creates a usable backup")
	var primary: Dictionary=game.read_candidate(paths[0])
	primary.current.stations[0].rotation=75
	write_save(paths[0],primary)
	assert(game.read_slot(slot).recovered and game.read_slot(slot).name=="Usable backup","Malformed nested primary cannot supply menu metadata")
	game.load_game(slot)
	assert(game.model.s.minute==0 and game.ghost.s.minute==0,"Load restores backup without throwing")
	game.save_game(slot,"Recovered")
	assert(FileAccess.get_file_as_string(paths[1])==backup,"An invalid primary must not replace a good backup")
	primary=game.read_candidate(paths[0])
	primary.current.workers[0].station=90
	write_save(paths[0],primary)
	assert(game.read_slot(slot).recovered,"Invalid worker station reference is rejected")
	primary.current.workers[0].station=-1
	primary.ghost.minute+=1
	write_save(paths[0],primary)
	assert(game.read_slot(slot).recovered,"Mismatched Ghost clocks are rejected")
	for path in paths:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("PASS: defensive slot metadata, nested save rejection, aligned Ghost, and backup rotation.")
	quit()

func write_save(path: String, payload: Dictionary) -> void:
	var file=FileAccess.open(path,FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify(payload))
	file.close()
