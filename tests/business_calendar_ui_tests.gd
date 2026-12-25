extends "res://tests/test_case.gd"

const Roster=preload("res://game/planner/scenario_roster_editor.gd")
const Model=preload("res://game/sim/simulation.gd")
const Save=preload("res://game/sim/save_validation.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	for sandbox in [false,true]:
		game.launch_business(1,sandbox)
		assert(game.model.s.business.get("sandbox",false)==sandbox)
		if sandbox: assert(game.model.s.cash==Model.SANDBOX_CASH and game.model.s.finance.opening_cash==Model.SANDBOX_CASH)
		game.open_people(0)
		game.find_child("LiveWeeklyRoster",true,false).pressed.emit()
		var editor: Roster=game.get_children().filter(func(node): return node is Roster)[0]
		editor.limit_to_roster.button_pressed=true
		add_window(editor,0,"08:00","09:00")
		add_window(editor,1,"08:10","08:14")
		add_window(editor,2,"08:14","08:20")
		add_window(editor,2,"08:12","08:15")
		assert(editor.feedback.text.contains("cannot overlap"))
		assert(editor.worker().weekly_unpaid_breaks==[[494,500]])
		editor.confirmed.emit()
		await process_frame
		game.people_panel.hide()
		var worker: Dictionary=game.model.s.workers[0]
		assert(worker.weekly_availability==[[480,540]])
		assert(worker.weekly_breaks==[[490,494]])
		assert(worker.weekly_unpaid_breaks==[[494,500]])
		var reference=game.model.copy_model()
		var ghost_reference=game.ghost.copy_model()
		game.decision_seen=true # #429 first-moment pause is covered by time_control_tests
		game.play_button.pressed.emit()
		for minute in 16:
			game._process(game.SECONDS_PER_TICK)
			if minute==9:
				assert(game.model.calendar_break_type(worker)=="paid" and game.model.wage_per_minute()==2.0)
				assert(not game.model.within_worker_calendar(worker))
			if minute==13:
				assert(game.model.calendar_break_type(worker)=="unpaid" and game.model.wage_per_minute()==1.5)
				assert(not game.model.within_worker_calendar(worker))
		game.play_button.pressed.emit()
		assert(is_equal_approx(game.model.s.finance.shift.labor,31.0))
		assert(game.model.s.event_history.any(func(event): return event.text=="Mara finished a scheduled paid break."))
		assert(game.model.s.event_history.any(func(event): return event.text=="Mara began a scheduled unpaid break."))
		game.save_game(1,"Roster mid-break")
		game.load_game(1)
		assert(game.model.s.minute==16 and game.model.calendar_break_type(game.model.s.workers[0])=="unpaid")
		game.speed_picker.select(3)
		game.speed_picker.item_selected.emit(3)
		game.play_button.pressed.emit()
		var saved_in_transit=false
		for frame in 100:
			game._process(game.SECONDS_PER_TICK * float(mini(8,220-game.model.s.minute)) / 60.0)
			if not saved_in_transit and game.model.s.jobs.any(func(job): return job.status=="In transit"):
				var transit=game.model.s.jobs.filter(func(job): return job.status=="In transit")[0]
				var checkpoint: Dictionary=canonical(game.model.s)
				game.save_game(1,"Roster and freight in transit")
				game.load_game(1)
				assert(canonical(game.model.s)==checkpoint and game.model.s.jobs[transit.id].status=="In transit")
				saved_in_transit=true
				assert(game.speed==1) # #429: a loaded save never keeps the faster clock
				game.speed_picker.select(3)
				game.speed_picker.item_selected.emit(3)
				game.play_button.pressed.emit()
			if not game.running or game.model.s.minute>=220: break
		assert(saved_in_transit and game.model.s.minute==220)
		while reference.s.minute<game.model.s.minute:
			reference.tick()
			ghost_reference.tick()
		var actual: Dictionary=canonical(game.model.s)
		var expected: Dictionary=canonical(reference.s)
		for key in ["workers","jobs","stations","finance","supply","cash","events","event_history"]:
			assert(actual[key]==expected[key],"%s %s diverged" % [sandbox,key])
		assert(canonical(game.ghost.s)==canonical(ghost_reference.s))
		assert(is_equal_approx(game.model.s.finance.shift.labor,357.0))
		assert(game.model.s.event_history.any(func(event): return event.text=="Mara clocked out."))
		print("PASS: ", "Sandbox" if sandbox else "Campaign", " paid/unpaid roster, payroll, mid-transit save/reload and batch parity. Wages $",game.model.s.finance.shift.labor,". Cash $",game.model.s.cash)
		if sandbox:
			var station: int=game.model.s.stations.find_custom(func(row): return game.model.station_available(row))
			assert(station>=0,str(game.model.s.stations))
			game.focus_station(station)
			game.station_service_button.pressed.emit()
			var schedule: Button=game.session_panels.primary_action
			assert(schedule.text.begins_with("Schedule preventive service"),str(schedule.text)+" / "+str(game.report_links.get_children().map(func(node): return node.text))+" / "+game.report_text.text)
			schedule.pressed.emit()
			var planned: ConfirmationDialog=game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Plan preventive service")[0]
			var start: SpinBox=planned.find_children("*","SpinBox",true,false)[0]
			start.value=230-game.model.s.minute
			planned.confirmed.emit()
			await process_frame
			assert(game.model.s.stations[station].planned_service==230)
			game.save_game(1,"Sandbox maintenance after minute 220")
			game.load_game(1)
			assert(game.model.s.stations[station].planned_service==230)
			game.speed_picker.select(3)
			game.speed_picker.item_selected.emit(3)
			game.play_button.pressed.emit()
			for frame in 5: game._process(game.SECONDS_PER_TICK)
			assert(not game.model.s.stations[station].has("planned_service") and game.model.s.finance.shift.upkeep>=Model.SERVICE_COST)
			print("PASS: Sandbox preventive service scheduled after minute 220, saved, resumed and charged.")
		game.speed_picker.select(0)
		game.speed_picker.item_selected.emit(0)
	var source: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Training/night-shift-fabrication.json"))
	source.workers[2].weekly_unpaid_breaks=[[1450,1460]]
	var imported=Scenario.parse(JSON.stringify(source))
	assert(imported.has("model") and Save.check_state(imported.model.s))
	source.workers[2].weekly_unpaid_breaks=[[1449,1460]]
	assert(Scenario.parse(JSON.stringify(source)).has("error"))
	imported.model.s.workers[2].weekly_unpaid_breaks=[[1449,1460]]
	assert(not Save.check_state(imported.model.s))
	print("PASS: Scenario import and save validation reject overlapping paid and unpaid windows.")
	quit()

func add_window(editor: Roster, kind: int, from: String, to: String) -> void:
	editor.window_type.select(kind)
	editor.window_type.item_selected.emit(kind)
	editor.start_time.text=from
	editor.end_time.text=to
	var button: Button=editor.find_children("*","Button",true,false).filter(func(node): return node.text=="Add")[0]
	button.pressed.emit()

func canonical(data: Dictionary) -> Dictionary:
	return SaveValidation.normalize(JSON.parse_string(JSON.stringify(data)))

