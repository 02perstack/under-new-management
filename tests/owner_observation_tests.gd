extends SceneTree
const People=preload("res://game/sim/people.gd")
const Validation=preload("res://game/sim/save_validation.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
var failures: Array[String]=[]
func check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		printerr("FAIL: "+message)
func _initialize() -> void:
	if preload("res://tests/test_case.gd").isolated_profile(self): call_deferred("run")
func run():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	game.set_process(false)
	game.running=false
	var model=game.model
	for tick in 20:
		model.tick()
		game.ghost.tick()
	var origin: Vector2i=Vector2i(game.owner_pos)
	var destination: Vector2i=model.service_cell(0)
	var minute: int=model.s.minute
	var cash: float=model.s.cash
	var completed: int=model.s.completed
	game.people_surface.visit_station(0)
	for step in 100:
		game._process(0.13)
		await process_frame
		if game.owner_path.is_empty(): break
	await process_frame
	check(Vector2i(game.owner_pos)==destination,"owner reaches the selected machine through the floor path")
	check(model.s.minute==minute and model.s.cash==cash and model.s.completed==completed,"optional walk does not advance or boost production")
	check(model.s.get("floor_walks",[]).size()==1,"arrival records one observation")
	if model.s.get("floor_walks",[]).is_empty(): quit(1); return
	var original: Dictionary=model.s.floor_walks[0].duplicate(true)
	check(original.has("findings") and not original.findings.is_empty(),"record retains full observation and concern findings")
	game.people_surface.open_walk_response(0,false)
	var dialog: ConfirmationDialog=find_dialog(game,"Record floor follow-up")
	check(dialog!=null,"accountable follow-up dialog opens")
	if dialog==null: quit(1); return
	dialog.get_node("Response/Note").text="Check cover and review the queue after this batch."
	dialog.get_node("Response/Delay").value=1
	dialog.confirmed.emit()
	await process_frame
	check(model.s.floor_walks[0].follow_up.action.begins_with("Check cover"),"player records the response and named owner")
	var before: Dictionary=model.s.duplicate(true)
	check(People.review_walk_follow_up(model,0,"Too early",true).begins_with("Advance"),"review cannot close before its due time")
	check(model.s==before,"refused review is atomic")
	model.tick()
	game.ghost.tick()
	game.people_surface.open_walk_response(0,true)
	dialog=find_dialog(game,"Review floor follow-up")
	check(dialog!=null,"follow-up can be reviewed through its dialog")
	if dialog==null: quit(1); return
	dialog.get_node("Response/Note").text="The next batch has named qualified cover."
	dialog.get_node("Response/Complete").button_pressed=true
	dialog.confirmed.emit()
	await process_frame
	var record: Dictionary=model.s.floor_walks[0]
	check(record.follow_up.status=="closed" and record.follow_up.reviews.size()==1,"later evidence is appended and closes the follow-up")
	for key in original: check(record[key]==original[key],"review preserves original "+key)
	var saved: Dictionary=SaveValidation.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Validation.check_state(saved),"follow-up and observation form a valid persisted state")
	var invalid: Dictionary=saved.duplicate(true)
	invalid.floor_walks[0].follow_up.owner=999
	check(not Validation.check_state(invalid),"invalid accountable owner is rejected")
	invalid=saved.duplicate(true)
	invalid.floor_walks[0].follow_up.reviews[0].complete="yes"
	check(not Validation.check_state(invalid),"malformed review result is rejected")
	game.people_surface.return_from_visit()
	for step in 100:
		game._process(0.13)
		await process_frame
		if game.owner_path.is_empty(): break
	await process_frame
	check(Vector2i(game.owner_pos)==origin and not game.walking,"owner can return to the visit origin and management mode")
	game.save_game(3)
	check(game.read_slot(3).current.floor_walks[0]==saved.floor_walks[0],"new observation record was actually written to the save slot")
	game.load_game(3)
	check(game.model!=model,"load actually restores a new model rather than retaining live state")
	check(game.model.s.floor_walks[0]==saved.floor_walks[0],"observation, action and review survive actual save/load")
	# Viewing saved observations is pure and remains available without a physical visit.
	before=game.model.s.duplicate(true)
	game.people_surface.show_walk()
	check(game.model.s==before,"opening relationship history does not rewrite observations")
	for visit in People.MAX_WALKS:
		var result: Dictionary=People.floor_walk(game.model,0)
		check(result.record_index>=0,"completed observation can be evicted without losing unresolved follow-ups")
		check(People.assign_walk_follow_up(game.model,int(result.record_index),0,"Keep this pending action",1).begins_with("Follow-up recorded"),"pending action assigned")
	game.people_surface.show_walk()
	check(game.report_text.text.contains("Follow-up 1"),"old unresolved follow-ups remain reachable beyond the six recent observations")
	before=game.model.s.duplicate(true)
	var refused: Dictionary=People.floor_walk(game.model,0)
	check(refused.record_index==-1 and game.model.s==before,"full unresolved history is retained atomically without morale farming")
	check(Validation.check_state(SaveValidation.normalize(JSON.parse_string(JSON.stringify(game.model.s)))),"bounded pending history remains a valid save")
	if failures.is_empty(): print("PASS: owner observation journey")
	quit(0 if failures.is_empty() else 1)
func find_dialog(game, title: String) -> ConfirmationDialog:
	for child in game.get_children():
		if child is ConfirmationDialog and child.title==title: return child
	return null
