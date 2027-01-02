extends "res://tests/test_case.gd"
## ACC-1275 (#125): culture measures move with the crew events behind them and open to those events.
const Model=preload("res://game/sim/simulation.gd")
const Culture=preload("res://game/sim/culture.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const L=preload("res://game/ui/localization.gd")

func business():
	var model=Model.new()
	model.start_business(0,1,false)
	Wellbeing.ensure(model)
	return model

func run() -> void:
	measures()
	events()
	await desk()
	if failures.is_empty(): print("PASS: %d culture checks: measures from crew events, unavailable when empty, reload, dashboard." % checks)
	else: print("FAIL: %d of %d checks: %s" % [failures.size(),checks,"; ".join(failures)])
	quit(1 if not failures.is_empty() else 0)

func measures() -> void:
	var model=business()
	check(Culture.value(model,"commitments").percent==-1 and Culture.concerns(model).percent==-1,"no commitments is unavailable, not 100%")
	for i in 10: Culture.record(model,"Mara","kept" if i<8 else "broken")
	check(Culture.value(model,"commitments").percent==80 and Culture.events(model,"commitments").size()==10,"eight of ten kept is 80% and the two misses stay visible")

## The real crew paths record the events, and the measures move with them.
func events() -> void:
	var model=business()
	var worker: Dictionary=model.s.workers[0]
	worker.wellbeing.request={"shift":1,"text":"a medical appointment","start":model.s.minute+10,"end":model.s.minute+40,"status":"pending"}
	Wellbeing.respond_request(model,0,true)
	check(Culture.value(model,"requests").percent==100,"an approved request is recorded")
	model.s.workers[1].wellbeing.request={"shift":1,"text":"a medical appointment","start":0,"end":40,"status":"pending"}
	# A promise to rest that is kept, with morale near the top so the review has to clamp.
	worker.wellbeing.notice={"given_shift":1,"leave_shift":3,"cause":"long shift"}
	worker.wellbeing.morale=85
	Wellbeing.retention_talk(model,0,"rest")
	worker.wellbeing.fatigue=0
	check(Culture.open_commitments(model)==[worker.name],"an open promise is listed")
	var opening: int=worker.wellbeing.morale
	Wellbeing.close_shift(model)
	check(Culture.value(model,"commitments").percent==100 and Culture.value(model,"requests").percent==50,"the kept promise and the ignored request move the measures")
	check(int(worker.wellbeing.last_review.change)==int(worker.wellbeing.morale)-opening and "retention commitment kept" in worker.wellbeing.last_review.reasons,"the review states what morale actually did: %s" % str(worker.wellbeing.last_review))
	Wellbeing.depart(model,2)
	check(Culture.value(model,"resignations").count==1,"a departure is counted")
	var loaded=Model.new()
	loaded.s=JSON.parse_string(JSON.stringify(model.s))
	check(Culture.valid_state(loaded.s),"events survive a save")
	var file: Dictionary=SaveValidation.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(SaveValidation.problem(file)=="","the save loads: "+SaveValidation.problem(file))
	check(not business().s.has(Culture.KEY),"a save without events has no section")

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func press(game, text: String) -> void:
	for node in game.report_links.get_children():
		if node is Button and node.visible and node.text.begins_with(text):
			node.pressed.emit()
			await settle()
			return
	check(false,"the \"%s\" link is shown" % text)

func desk() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.model.start_business(0,1,false)
	Culture.record(game.model,"Mara","broken")
	game.people_surface.open_desk()
	await settle()
	await press(game,"Culture")
	check(game.report_text.text.contains("Promises kept: 0 of 1") and game.report_text.text.contains("no data yet"),"the dashboard shows counts and gaps: "+game.report_text.text)
	await press(game,"Promises kept")
	check(game.report_text.text.contains("Mara · promise broken"),"a measure opens to its events: "+game.report_text.text)
	await press(game,"All measures")
	check(game.report_text.text.contains("Counts of what happened") and game.report_text.text.contains("Promises kept: 0 of 1"),"and leads back to all of them: "+game.report_text.text)
	game.queue_free()
	await settle()
