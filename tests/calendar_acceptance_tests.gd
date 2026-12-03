extends "res://tests/test_case.gd"

const Model=preload("res://game/sim/simulation.gd")
const Save=preload("res://game/sim/save_validation.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const START=6715 # Friday 23:55; simulation epoch is Monday 08:00.
const END=6745

func canonical(state: Dictionary) -> Dictionary:
	return SaveValidation.normalize(JSON.parse_string(JSON.stringify(state)))

func fixture(sandbox: bool):
	var model=Model.new()
	model.start_business(1)
	model.s.business.sandbox=sandbox
	model.s.mode="sandbox" if sandbox else "campaign"
	model.s.cap=1
	for minute in 20:
		model.tick()
		if model.s.workers[0].task=="Processing": break
	assert(model.s.workers[0].task=="Processing")
	# Synthetic later-shift fixture retains an actual in-progress assignment.
	model.s.minute=START
	model.s.business.shift_start=START
	var edits: Array=[]
	for worker in model.s.workers:
		edits.append({"name":worker.name,"weekly_availability":[[7195,7230]]})
	edits[0].weekly_breaks=[[7199,7202]]
	edits[0].weekly_unpaid_breaks=[[7203,7207]]
	edits[1].weekly_availability=[[7195,7208]]
	assert(model.apply_weekly_roster(edits).is_empty())
	assert(model.wage_per_minute()==2.0)
	assert(model.schedule_station_service(2,6728).contains("planned"))
	return model

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	for sandbox in [false,true]:
		var model=fixture(sandbox)
		var reference=model.copy_model()
		var before_labor: float=model.s.finance.shift.labor
		var expected_payroll: float=0.0
		for minute in range(START,END): expected_payroll+=model.wage_per_minute(minute)
		assert(is_equal_approx(expected_payroll,49.5),str(expected_payroll))
		game.model=model
		game.ghost=model.copy_model()
		game.running=false
		game.shell.hide()
		game.speed_picker.select(3)
		game.speed_picker.item_selected.emit(3)
		game.play_button.pressed.emit()
		var saved=false
		while game.model.s.minute<END:
			# One simulated minute per invocation, using the actual 60x game scheduler.
			game._process(game.SECONDS_PER_TICK/60.0)
			var minute: int=game.model.s.minute
			assert(minute<=END)
			if minute==6720:
				assert(game.model.calendar_snapshot().weekday=="Saturday")
				assert(game.model.calendar_snapshot().hour==0)
				assert(game.model.calendar_break_type(game.model.s.workers[0])=="paid")
				assert(game.model.wage_per_minute()==2.0)
			if minute==6724 and not saved:
				assert(game.model.calendar_break_type(game.model.s.workers[0])=="unpaid")
				assert(game.model.wage_per_minute()==1.5)
				var checkpoint: Dictionary=canonical(game.model.s)
				assert(game.model.s.workers[0].job>=0 and game.model.s.workers[0].remaining>0,"Save must capture retained interrupted work")
				assert(game.model.s.stations[2].planned_service==6728)
				game.save_game(703,"Late-week break and work custody")
				game.load_game(703)
				assert(canonical(game.model.s)==checkpoint)
				assert(Save.check_state(game.model.s) and game.model.validate_state())
				game.play_button.pressed.emit()
				saved=true
		assert(saved)
		while reference.s.minute<END: reference.tick()
		assert(canonical(game.model.s)==canonical(reference.s),"Late-week scheduler and saved state diverged")
		assert(is_equal_approx(game.model.s.finance.shift.labor-before_labor,49.5))
		assert(game.model.s.finance.shift.upkeep>=Model.SERVICE_COST)
		assert(not game.model.s.stations[2].has("planned_service"))
		assert(not game.model.within_worker_calendar(game.model.s.workers[1]))
		assert(game.model.s.event_history.any(func(event): return event.text=="Mara began a scheduled paid break."))
		assert(game.model.s.event_history.any(func(event): return event.text=="Mara began a scheduled unpaid break."))
		assert(game.model.s.event_history.any(func(event): return event.text=="Jules clocked out."))
		assert(game.model.validate_state())
		print("PASS: ","Sandbox" if sandbox else "Campaign"," synthetic Friday 23:55–Saturday 00:25; paid/unpaid breaks, clock-out, payroll $49.50, active-work and scheduled-maintenance save/reload, maintenance charge and 60x parity.")
		game.running=false
	game.queue_free()
	await process_frame
	quit()
