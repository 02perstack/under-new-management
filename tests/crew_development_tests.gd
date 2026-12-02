extends SceneTree

const Crew=preload("res://game/sim/people.gd")
const Save=preload("res://game/sim/save_validation.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.reset_shift(false)
	game.shell.enter_session()
	game.save_game(0,"Prior shift")
	assert(game.read_slot(0).get("name")=="Prior shift")
	assert(game.model.set_crew_plan([0,-1,-1]).contains("saved"))
	game.talk_to_worker(0)
	await process_frame
	assert(game.report_text.text.contains("No development goal set"))
	var set_goal=report_button(game,"Set a development goal")
	assert(set_goal!=null)
	set_goal.pressed.emit()
	var goal=dialog(game,"Development goal")
	assert(goal!=null)
	goal.confirmed.emit()
	var mara: Dictionary=game.model.s.workers[0]
	assert(mara.development_goals.size()==1 and mara.development_goals[0].kind==0)
	assert(Crew.review_development_goal(game.model,0,"Too early").contains("Finish"))
	assert(Crew.start_development_goal(game.model,0,1).contains("qualify"))
	var ghost=game.model.copy_model()
	for minute in range(150):
		game.model.tick()
		if mara.development_goals[0].evidence.size()==Crew.DEVELOPMENT_TARGET: break
	assert(mara.development_goals[0].evidence.size()==3,str(mara.development_goals))
	assert(ghost.s.workers[0].development_goals[0].evidence.is_empty())
	game.talk_to_worker(0)
	assert(game.report_text.text.contains("Follow-up ready"))
	assert(report_button(game,"Evidence · Order")!=null)
	report_button(game,"Record development follow-up").pressed.emit()
	var followup=dialog(game,"Development follow-up")
	assert(followup!=null)
	followup.confirmed.emit()
	assert(not mara.development_goals[0].has("reviewed_at"))
	followup.get_child(0).get_child(0).text="Review setup variation before increasing the cap."
	followup.confirmed.emit()
	var development: Dictionary=mara.development_goals[0].duplicate(true)
	assert(development.note.begins_with("Review setup"))
	assert(game.valid_save_shape(game.model.s))
	var live_model=game.model
	game.save_game(0,"Crew goals")
	var saved: Dictionary=game.read_slot(0)
	assert(saved.get("name")=="Crew goals" and not saved.recovered)
	game.load_game(0)
	assert(game.model!=live_model and game.model.s.workers[0].development_goals[0]==development)
	var invalid: Dictionary=game.model.s.duplicate(true)
	invalid.workers[0].development_goals[0].evidence[1].order=999
	assert(not Save.check_state(invalid))
	invalid.workers[0].development_goals[0].evidence[1].order=1.5
	assert(not Save.check_state(invalid))
	var model=game.Model.new()
	model.start_business(1)
	assert(Crew.start_development_goal(model,0,0).contains("set a goal"))
	while not model.shift_ended(): model.tick()
	var recorded: Array=model.s.workers[0].development_goals.duplicate(true)
	assert(model.next_business_shift().begins_with("New shift started"))
	assert(model.s.workers[0].development_goals==recorded and Save.check_state(model.s))
	print("PASS: Crew Clipboard goal setup, actual operations, Ghost isolation, evidence links, follow-up, save/load, malformed evidence rejection.")
	await process_frame
	game.queue_free()
	await process_frame
	quit()

func report_button(game,prefix: String) -> Button:
	for child in game.report_links.get_children():
		if child is Button and child.text.begins_with(prefix): return child
	return null

func dialog(game,title: String) -> ConfirmationDialog:
	for child in game.get_children():
		if child is ConfirmationDialog and child.title==title and not child.is_queued_for_deletion(): return child
	return null
