extends "res://tests/test_case.gd"

const Circuit=preload("res://game/sim/industry_campaign.gd")
const Investigation=preload("res://game/ui/investigation.gd")
const L=preload("res://game/ui/localization.gd")
const JobTicket=preload("res://game/ui/job_ticket.gd")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.open_door("Play")
	var entry: Button=game.shell.menu_box.get_children().filter(func(node): return node is Button and node.text.begins_with("Industry Circuit"))[0]
	DirAccess.remove_absolute(Circuit.PROGRESS)
	entry.pressed.emit()
	await process_frame
	# G-164: the door opens on the three districts, and only the first can be played.
	var districts: Array=game.shell.menu_box.get_children().filter(func(node): return node is Button)
	assert(game.shell.screen=="circuit" and districts.size()==3 and districts.map(func(card): return card.disabled)==[false,true,true])
	districts[0].pressed.emit()
	await process_frame
	for stage in Circuit.STAGES.size():
		assert(game.model.s.industry_circuit.stage==stage)
		assert(Circuit.valid(game.model.s) and Circuit.valid(game.ghost.s))
		if stage==1:
			game.model.s.release_paused=true
			run_until_close(game)
			assert(not Circuit.eligibility(game.model).passed)
			assert(game.report_text.text.contains("commitment missed"))
			assert(JobTicket.objectives(game.model,-1,game.casual_goal,game.casual_goal_met)[0].state=="missed","G-164: the ticket says that the district was missed.")
			game.restart()
			assert(game.model.s.industry_circuit.stage==1)
		var model=game.model
		if stage==0:
			model.s.policy="High value"
			line_clearance(game)
		if stage>0: await decide(game,["","tools","tester"][stage])
		run_until_close(game)
		var result=Circuit.eligibility(model)
		assert(result.passed,str(result))
		print("PASS district ",stage,": ",model.on_time()," on time, ",result.paid," paid, $",result.cash)
		if stage<Circuit.STAGES.size()-1:
			var continue_action: Button=game.session_panels.primary_action
			assert(continue_action.visible and continue_action.text.begins_with("Continue to"))
			continue_action.pressed.emit()
			await process_frame
			assert(game.model.s.cash==result.cash)
			assert(game.model.s.industry_circuit.history.size()==stage+1)
			game.load_game(3)
			assert(game.model.s.industry_circuit.stage==stage+1)
		else:
			assert(game.report_text.text.contains("Industry Circuit complete") and game.report_text.text.contains("The whole circuit: 3 districts"))
			assert(Circuit.passed_districts().size()==3)
			game.save_game(0,"Complete circuit")
			game.load_game(0)
			game.show_report()
			assert(game.report_text.text.contains("Industry Circuit complete"))
	game.shell.open_circuit()
	var next: Button=game.shell.menu_box.get_node("Recommended")
	assert(next.get_theme_stylebox("normal").content_margin_right>next.get_node("StartHere").size.x,"the text stops before the mark")
	for stage in Circuit.STAGES: assert(L.spanish_entry(stage.name)!="" and L.spanish_entry(stage.commitment)!="","a district has Spanish: "+stage.name)
	districts=game.shell.menu_box.get_children().filter(func(node): return node is Button)
	assert(districts.all(func(card): return not card.disabled and card.text.contains("Passed: ")),"G-164: the map shows the result of each district.")
	await undecided_districts(game)
	Circuit.open_district(game,2)
	assert(game.model.s.industry_circuit.stage==2 and Circuit.valid(game.model.s),"G-164: a passed circuit can be entered at its last district.")
	DirAccess.remove_absolute(Circuit.PROGRESS)
	print("PASS: three districts, failed-district replay, cash carryover, campaign save resume and finale.")
	quit()

## ACC-5732: the stop between two products on the food line says what it is, not that an assignment was interrupted.
func line_clearance(game) -> void:
	var model=game.model
	var at: int=-1
	while at<0 and not game.session_ended():
		game.model.tick()
		game.ghost.tick()
		at=model.s.stations.find_custom(func(station): return Circuit.clearing(model,station))
	assert(at>=0,"the first district stops a line for clearance")
	var row: Array=Investigation.alerts(game).filter(func(alert): return alert.entity=="machine" and alert.index==at)
	assert(row.is_empty() or (row[0].issue=="Line clearance" and row[0].category=="Quality"),str(row))
	var card: Dictionary=Investigation.card(game,"machine",at)
	assert(card.cause.contains("allergen") and card.cause.contains("No food safety expert has checked this text."),card.cause)
	assert(L.has_spanish(Circuit.CLEARANCE) and L.has_spanish("Line clearance"))

## G-165: a district asks its question before the clock starts, and the chosen answer is what the button does.
func decide(game, id: String) -> void:
	assert(Circuit.undecided(game.model))
	for window in game.find_children("DistrictDecision*","ConfirmationDialog",true,false): window.queue_free()
	await process_frame
	game.toggle_run()
	await process_frame
	assert(not game.running and game.model.s.minute==0,"Run asks first")
	var cash: float=game.model.s.cash
	var button: Button=game.find_child("DistrictDecision",true,false).find_child(id,true,false)
	button.pressed.emit()
	await process_frame
	var answer: Dictionary=Circuit.answers(game.model).filter(func(row): return row.id==id)[0]
	assert(game.model.s.industry_circuit.choice==id and game.model.s.cash==cash-int(answer.cost) and Circuit.valid(game.model.s))
	assert(Circuit.decide(game.model,id)!="","a decision is made once")
	assert(game.model.validate_state())

## G-165: pressing Run and nothing else no longer wins Plastics or Aviation, and only one answer keeps every promise.
func undecided_districts(game) -> void:
	var floors: Dictionary={}
	for stage in 3:
		Circuit.open_district(game,stage)
		floors[int(game.model.s.get("factory_finish",0))]=true
		for window in game.find_children("*","ConfirmationDialog",true,false): window.free()
	assert(floors.size()==3,"G-163: each district has its own floor colour")
	for stage in [1,2]:
		for answer in Circuit.CHOICES[stage].answers:
			Circuit.open_district(game,stage)
			await decide(game,answer.id)
			run_until_close(game)
			assert(Circuit.eligibility(game.model).passed==(answer.id in ["tools","tester"]),"%s: %s" % [answer.id,str(Circuit.eligibility(game.model))])
			if answer.id=="own": assert(game.report_text.text.contains("Jay built them and tested them too"))
			for text in [answer.name,answer.effect,Circuit.CHOICES[stage].question]: assert(L.has_spanish(text),text)
	game.model.s.industry_circuit.choice="other"
	assert(not Circuit.valid(game.model.s))
	TranslationServer.set_locale("es")
	Circuit.open_district(game,1)
	assert(game.status.text.begins_with(L.t(Circuit.STAGES[1].name)) and game.status.text.ends_with(L.t(Circuit.STAGES[1].commitment)),"the opening line of a district is in Spanish: "+game.status.text)
	TranslationServer.set_locale("en")
	for window in game.find_children("*","ConfirmationDialog",true,false): window.free()

func run_until_close(game) -> void:
	while not game.session_ended():
		game.model.tick()
		game.ghost.tick()
	game.show_report()
