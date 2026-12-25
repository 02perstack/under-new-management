extends "res://tests/test_case.gd"
## ACC-1230 (#148): a case authored on the planner pages saves, reopens and plays as authored.

const Scenario=preload("res://game/sim/scenario_io.gd")
const Goals=preload("res://game/planner/scenario_planner.gd")
const CaseEditor=preload("res://game/planner/scenario_case_editor.gd")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.open_site_setup()
	await process_frame
	var panel: ConfirmationDialog=game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Sandbox site setup")[0]
	var opener: Button=panel.find_child("ScenarioCase",true,false)
	var editor=opener.get_parent().get_parent()
	# the 15-minute absence, on the draft the event timeline editor writes
	var draft: Dictionary=JSON.parse_string(editor.source.text)
	draft.workers[0].incident_absences=[[30,45]]
	editor.write_draft(draft)
	opener.pressed.emit()
	await process_frame
	var dialog=editor.get_children().filter(func(node): return node is CaseEditor)[0]
	dialog.brief_input.text="One person is away. Keep the promises."
	dialog.goal_picker.select(2) # delivered on time (%)
	dialog.goal_picker.item_selected.emit(2)
	dialog.target_input.value=75
	dialog.hints_input.text="x".repeat(Scenario.MAX_HINT+1)
	var before: String=editor.source.text
	dialog.apply()
	check(editor.source.text==before and not dialog.feedback.text.is_empty(),"an over-long hint is refused and the draft is kept")
	dialog.hints_input.text="Watch Cutting.\n\nCheck the roster.\n"
	dialog.source_pickers.cash.select(1)
	dialog.source_pickers.orders.select(3)
	dialog.apply()
	var saved: String=editor.source.text
	var authored: Dictionary=JSON.parse_string(saved)
	check(authored.get("objective",{}).get("preset")=="logistics" and authored.objective.target==75 and authored.hints.size()==2,"the case page writes the objective and hints")

	# T-113: a design that cannot start yet is kept and opened again; a file that is no design is refused.
	var unfinished: Dictionary=authored.duplicate(true)
	unfinished.stations.resize(1)
	check(Scenario.parse(JSON.stringify(unfinished)).has("error") and Scenario.draft_problem(JSON.stringify(unfinished)).is_empty(),"an unfinished design may be saved and opened")
	for bad in ["{","[]",'{"version":1}','{"version":1,"site":{"width":12,"height":10,"receiving":[0,5],"mask":["."]}}']: check(not Scenario.draft_problem(bad).is_empty(),"refused: "+bad)
	var save: Button=panel.find_children("*","Button",true,false).filter(func(button): return button.text=="Save scenario JSON…")[0]
	editor.write_draft(unfinished)
	save.pressed.emit()
	var files: Array=panel.find_children("*","FileDialog",true,false)
	check(files.size()==1,"saving an unfinished design asks where to put it")
	files[0].file_selected.emit("user://unfinished.json")
	await process_frame
	check(JSON.parse_string(FileAccess.get_file_as_string("user://unfinished.json"))==JSON.parse_string(editor.source.text),"the unfinished design is on disk")
	check(panel.find_children("*","Label",true,false).any(func(label): return label.text.begins_with("Unfinished design saved. Before it can start: ")),"it says what is missing before Start")
	editor.write_draft(authored)

	# save, reopen and play
	var path: String="user://case.json"
	FileAccess.open(path,FileAccess.WRITE).store_string(saved)
	var error: String=game.start_workplace_case(FileAccess.get_file_as_string(path))
	check(error.is_empty(),"the saved case starts: "+error)
	var model=game.model
	var status: Dictionary=Goals.goal_status(model)
	check(status.get("metric")=="on_time_percent" and status.get("target")==75.0,"the objective keeps its metric and target")
	check(model.s.workplace.hints==["Watch Cutting.","Check the roster."] and model.s.workplace.brief.begins_with("One person"),"brief and hints arrive as written")
	check(model.s.workers[0].incident_absences==[[30,45]],"the absence keeps its person and timing")
	var present: Array=[]
	while model.s.minute<60:
		model.tick()
		if not model.within_worker_calendar(model.s.workers[0]): present.append(int(model.s.minute))
	check(present==range(30,45),"the person is away for exactly the authored 15 minutes: %s" % str(present))
	check(model.s.events.any(func(event): return str(event).contains("unavailable after a scripted incident")),"the floor log records the absence")
	check(model.state_problem().is_empty(),"the played state stays valid")
	check(model.copy_model().s.sandbox_goal.target==75,"the objective survives a copy of the state")

	# ACC-1307 (#20): export, import and play again is exactly the same, assumptions and goal name included.
	check(authored.input_sources.cash=="measured" and authored.input_sources.orders=="assumption" and model.s.workplace.input_sources==authored.input_sources,"ACC-1307 the case page labels the assumptions")
	var named: Dictionary=authored.duplicate(true)
	named.objective.name="Keep the promises"
	editor.write_draft(named)
	opener.pressed.emit()
	await process_frame
	var again=editor.get_children().filter(func(node): return node is CaseEditor and not node.is_queued_for_deletion())[-1]
	again.apply()
	var exported: String=editor.source.text
	check(JSON.parse_string(exported)==JSON.parse_string(JSON.stringify(named)),"ACC-1307 reopening and applying changes nothing, the goal name included")
	FileAccess.open(path,FileAccess.WRITE).store_string(exported)
	var first=Scenario.parse(exported).model
	var second=Scenario.parse(FileAccess.get_file_as_string(path)).model
	for index in 90:
		first.tick()
		second.tick()
	check(first.s==second.s and second.s.sandbox_goal.name=="Keep the promises","ACC-1307 the shared file plays back the same state for 90 minutes")
	game.start_workplace_case(exported)
	game.people_surface.show_cases()
	check(game.report_text.text.contains("ASSUMPTIONS") and game.report_text.text.contains("assumption"),"ACC-1307 the player reads the assumptions with the objective")
	# ACC-1382 (#29): the player writes the disruptions on the same page, then plays and recovers from them.
	editor.write_draft(authored)
	for pick in [["Mara",15],["breaks down",20]]:
		opener.pressed.emit()
		await process_frame
		dialog=editor.get_children().filter(func(node): return node is CaseEditor and not node.is_queued_for_deletion())[0]
		for index in dialog.disruption.item_count:
			if dialog.disruption.get_item_text(index).contains(pick[0]): dialog.disruption.select(index)
		dialog.minute_input.value=pick[1]
		dialog.apply()
		await process_frame
	var written: Array=JSON.parse_string(editor.source.text).get("site_cases",[])
	check(written.size()==2 and written[0].worker=="Mara" and written[1].kind=="breakdown","both disruptions are written: "+str(written))
	opener.pressed.emit()
	await process_frame
	dialog=editor.get_children().filter(func(node): return node is CaseEditor and not node.is_queued_for_deletion())[0]
	dialog.disruption.select(1)
	dialog.minute_input.value=20
	before=editor.source.text
	dialog.apply()
	check(editor.source.text==before and dialog.feedback.text.contains("same person or machine"),"a contradicting second absence is refused: "+dialog.feedback.text)
	dialog.close()
	check(game.start_workplace_case(editor.source.text).is_empty(),"the authored case starts")
	model=game.model
	while model.s.minute<25: model.tick()
	check(model.s.delegation.cases.size()==2 and model.s.delegation.cases.all(func(record): return record.state!="scheduled"),"both disruptions fired and are recorded")

	# bad input is refused by the importer that content packs also use
	for bad in [{"objective":{"preset":"nope"}},{"objective":{"preset":"cash","target":-1}},{"objective":{"preset":"cash","script":"x"}},{"hints":[]},{"hints":[1]},{"hints":["a","b","c","d","e","f"]}]:
		var candidate: Dictionary=authored.duplicate(true)
		candidate.merge(bad,true)
		check(Scenario.parse(JSON.stringify(candidate)).has("error"),"refused: "+str(bad))
	if failures.is_empty(): print("PASS: a case authored on the planner pages keeps its absence, objective and hints through save, reopen and play, and its disruptions fire ACC-1230 ACC-1382.")
	quit(0 if failures.is_empty() else 1)
