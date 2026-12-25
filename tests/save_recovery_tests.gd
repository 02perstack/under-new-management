extends SceneTree

func _initialize() -> void:
	if preload("res://tests/test_case.gd").isolated_profile(self): call_deferred("run_test")

## Synthetic paths only. Never point the engine at a player profile, even for the refusal case.
func check_profile_boundaries() -> void:
	const Profile=preload("res://game/automation_profile.gd")
	var runtime: String=ProjectSettings.globalize_path("res://harness/runtime")
	var profile: String=runtime.path_join("probe")
	var user_dir: String=profile.path_join("Godot/app_userdata/fixture")
	var env: Dictionary={}
	for key in Profile.KEYS: env[key]=profile
	assert(Profile.permits(runtime,env,user_dir),"Isolated suite accepted")
	for path in [runtime+"-old/probe",profile+"/../../outside",runtime.get_base_dir()+"/other/harness/runtime/fake"]:
		assert(not Profile.permits(runtime,env,path),"Reject unrelated or escaping user directory")
	assert(not Profile.permits(runtime,env,runtime.path_join("other_suite/user")),"Reject a different suite")
	for key in Profile.KEYS:
		env[key]=""
		assert(not Profile.permits(runtime,env,user_dir),"Reject missing "+key)
		env[key]=runtime.get_base_dir().path_join("outside")
		assert(not Profile.permits(runtime,env,user_dir),"Reject external "+key)
		env[key]=profile

## #1350 (ACC-4045): the real game started with --qa and one profile folder outside harness/runtime stops before play.
## The bad folder is made up, and it is one this system never uses, so nothing is written outside the checkout.
func check_unsafe_start() -> void:
	var key: String="XDG_CACHE_HOME" if OS.get_name()=="Windows" else "LOCALAPPDATA"
	var outside: String=ProjectSettings.globalize_path("res://harness").path_join("outside-runtime")
	var kept: String=OS.get_environment(key)
	OS.set_environment(key,outside)
	var output: Array=[]
	var code: int=OS.execute(OS.get_executable_path(),["--headless","--path",ProjectSettings.globalize_path("res://"),"--","--qa"],output,true)
	OS.set_environment(key,kept)
	assert(code==1 and "".join(output).contains("refusing automated play outside an isolated profile"),"An unsafe profile is refused: %d %s" % [code,"".join(output).right(400)])
	assert(not DirAccess.dir_exists_absolute(outside),"Nothing is written to the unsafe folder")

func run_test() -> void:
	check_profile_boundaries()
	check_unsafe_start()
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var slot=100000+int(Time.get_unix_time_from_system())
	var paths=game.slot_paths(slot)
	game.fork_baseline()
	game.save_game(slot,"Usable backup")
	assert(game.read_slot(slot).backup=="none","#90: a first save has no backup yet")
	var first: String=game.shell.save_description(game.read_slot(slot))
	assert(not first.contains("No backup") and first.split("\n").size()==2 and not first.ends_with(" · "),"G-005: a first save is no reason for a warning: "+first)
	for i in range(12):
		game.model.tick()
		game.ghost.tick()
	assert(game.has_unsaved_progress(),"twelve minutes would be lost")
	game.save_game(slot,"Newest")
	assert(not game.has_unsaved_progress(),"G-012: right after saving nothing would be lost")
	game.model.tick()
	game.ghost.tick()
	assert(game.has_unsaved_progress(),"G-012: one more minute would be")
	assert(range(3).all(func(place): return game.read_slot(place).is_empty()),"this profile starts without saves")
	game.save_game(0,"First place")
	game.open_save_panel(true)
	assert(game.save_selector.selected==1,"G-011: saving offers the first empty slot")
	game.save_selector.select(0)
	game.save_action.pressed.emit()
	var asked: ConfirmationDialog=game.get_children().filter(func(child): return child is ConfirmationDialog)[-1]
	assert(asked.dialog_text.contains("First place"),"G-011: the question names the save it replaces: "+asked.dialog_text)
	asked.canceled.emit()
	game.save_panel.hide()
	var backup: String=FileAccess.get_file_as_string(paths[1])
	assert(not backup.is_empty(),"Second save creates a usable backup")
	assert(game.read_slot(slot).backup=="kept","#90: a second save keeps a valid backup")
	var description: String=game.shell.save_description(game.read_slot(slot))
	assert(description.begins_with("Newest · First Shift · Shift 1 · Minute 12") and description.ends_with("Backup kept"),"#90: Continue shows the mode, time and backup: "+description)
	var primary: Dictionary=game.read_candidate(paths[0])
	primary.current.stations[0].rotation=75
	write_save(paths[0],primary)
	assert(game.read_slot(slot).recovered and game.read_slot(slot).name=="Usable backup","Malformed nested primary cannot supply menu metadata")
	assert(game.read_slot(slot).backup=="recovered","#90: a damaged primary reports recovery from backup")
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
	recovery_in_every_mode(game,slot)
	print("PASS: defensive slot metadata, nested save rejection, aligned Ghost, and backup rotation; every mode keeps its last valid save and a refused recovery keeps the live shift.")
	quit()

func write_save(path: String, payload: Dictionary) -> void:
	var file=FileAccess.open(path,FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify(payload))
	file.close()

## #92: each mode, with and without a Ghost, keeps its last valid save through a damaged primary.
func recovery_in_every_mode(game, slot: int) -> void:
	var paths=game.slot_paths(slot)
	var setups: Dictionary={
		"training":func(): game.reset_shift(false); game.fork_baseline(),
		"training without Ghost":func(): game.reset_shift(false),
		"campaign":func(): game.reset_shift(false); game.model.start_business(1); game.fork_baseline(),
		"sandbox":func(): game.reset_shift(false); game.model.start_sandbox(0); game.fork_baseline(),
		"workplace":func(): assert(game.start_workplace_case(game.ScenarioIo.template())==""),
	}
	for label in setups:
		setups[label].call()
		if game.opening_shift.is_empty(): game.opening_shift=game.model.s.duplicate(true)
		var mode: String=game.model.mode()
		assert(label.begins_with(mode),"%s setup is in %s mode" % [label,mode])
		for i in range(12): advance(game)
		var a: Dictionary=game.parse_save_text(game.portable_save_text())
		game.save_game(slot,"A")
		for i in range(12): advance(game)
		game.save_game(slot,"B")
		var backup_a: String=FileAccess.get_file_as_string(paths[1])
		assert(game.read_candidate(paths[1]).name=="A","%s: second save keeps A as the backup" % label)
		var damaged: Dictionary=game.read_candidate(paths[0])
		damaged.current.minute=-5
		write_save(paths[0],damaged)
		var read: Dictionary=game.read_slot(slot)
		assert(read.recovered and read.backup=="recovered" and read.name=="A","%s: damaged primary recovers A" % label)
		game.load_game(slot)
		assert(game.model.mode()==mode,"%s: recovery keeps the mode" % label)
		assert(normalized(game.model.s)==normalized(a.current),"%s: recovered state matches A" % label)
		assert((game.ghost==null)==(a.ghost==null),"%s: Ghost presence survives recovery" % label)
		if game.ghost!=null: assert(normalized(game.ghost.s)==normalized(a.ghost),"%s: recovered Ghost matches A" % label)
		assert(normalized(game.opening_shift)==normalized(a.get("opening_shift",{})),"%s: opening shift survives recovery" % label)
		for i in range(12): advance(game)
		game.save_game(slot,"C")
		assert(FileAccess.get_file_as_string(paths[1])==backup_a,"%s: saving C after recovery keeps A's backup bytes" % label)
		assert(game.read_slot(slot).name=="C" and game.read_slot(slot).backup=="kept","%s: C round-trips with A kept" % label)
		# Both files damaged: the load is refused and the live shift and Ghost stay as they were.
		write_save(paths[0],damaged)
		var broken_backup: Dictionary=game.read_candidate(paths[1])
		broken_backup.current.minute=-5
		write_save(paths[1],broken_backup)
		var live_model=game.model
		var live_ghost=game.ghost
		var live_state: String=normalized(game.model.s)
		var live_ghost_state: String=normalized(game.ghost.s) if game.ghost!=null else ""
		game.load_game(slot)
		assert(game.model==live_model and game.ghost==live_ghost and normalized(game.model.s)==live_state,"%s: refused recovery keeps the live shift" % label)
		assert(game.ghost==null or normalized(game.ghost.s)==live_ghost_state,"%s: refused recovery keeps the live Ghost" % label)
		for path in paths:
			if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func advance(game) -> void:
	game.model.tick()
	if game.ghost!=null: game.ghost.tick()

## Saved state as the load path sees it, without wall-clock metadata (states carry none).
func normalized(state) -> String:
	return JSON.stringify(state,"",true)