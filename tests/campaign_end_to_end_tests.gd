extends "res://tests/test_case.gd"

const Model=preload("res://game/sim/simulation.gd")
const People=preload("res://game/sim/people.gd")
const Balance=preload("res://game/sim/economy_balance.gd")
const Origins=["Empty site","Functioning shop","Turnaround"]

func run() -> void:
	preload("res://game/sim/simulation.gd").check_every_minute=true # HC-43: every simulated minute keeps every state rule
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var saved_files: Dictionary={}
	remember_slot(game,3,saved_files)
	var failed=false
	for origin in origins():
		if not run_campaign(game,origin,1,false):
			failed=true
		for difficulty in Model.DIFFICULTIES.size():
			remember_slot(game,campaign_test_slot(origin,difficulty),saved_files)
			if not run_campaign(game,origin,difficulty,true): failed=true
	for path in saved_files:
		var original=saved_files[path]
		if original==null:
			if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		else:
			var file=FileAccess.open(path,FileAccess.WRITE)
			if file==null:
				printerr("Could not restore test profile file ",path)
				failed=true
			else:
				file.store_buffer(original)
				file.close()
	game.queue_free()
	await process_frame
	if not failed: print("PASS: campaign end to end (%s) — the legacy campaign reaches its goal and 3 authored campaigns (one per difficulty) reach the finale, save and restore it, show the report and continue to a valid next shift." % ", ".join(origins().map(func(o): return Origins[o])))
	quit(1 if failed else 0)

## The origins this suite plays. One origin per suite keeps each well inside the harness time limit (#1177):
## campaign_end_to_end_functioning_tests.gd and campaign_end_to_end_turnaround_tests.gd play the other two.
func origins() -> Array:
	return [0]

func run_campaign(game, origin: int, difficulty: int, authored: bool) -> bool:
	var model=Model.new()
	model.start_business(origin,difficulty,authored)
	var mode="%s · %s · %s" % [Origins[origin],Model.DIFFICULTIES[difficulty],"Chapters" if authored else "Legacy"]
	if origin==0:
		model.place(0,Vector2i(1,4))
		model.place(1,Vector2i(3,4))
		model.place(2,Vector2i(5,4))
	elif origin==1:
		model.place(0,Vector2i(1,4),0)
		model.place(1,Vector2i(3,4),1)
		model.place(2,Vector2i(5,4),2)
	else:
		model.place(1,Vector2i(4,4))
	model.place(0,Vector2i(2,3))
	if origin<2: model.place(1,Vector2i(4,3))
	model.s.cap=4
	for step in range(16):
		var business: Dictionary=model.s.business
		var sector: int=business.sector
		if sector<2 and business.project==0 and business.trust>=2 and model.s.cash>=6500:
			model.fund_expansion()
		if business.project>0 and model.s.supply.stock[sector+1]<16:
			order_to_target(model,sector+1,16)
		order_to_target(model,sector,16)
		Balance.prepare_wiring(model)
		if authored and difficulty==2 and origin<2 and sector==1 and model.s.workers.size()==4:
			People.hire(model)
			People.hire(model)
			model.place(2,Vector2i(6,4))
			model.s.cap=6
		if origin==2 and step>=1:
			for index in range(3):
				var station: Dictionary=model.s.stations[index]
				var target: Vector2i=[Vector2i(1,4),Vector2i(3,4),Vector2i(5,4)][index]
				if model.cell_vec(station.cell)!=target and model.station_available(station):
					model.place(station.kind,target,index)
			if step==1:
				model.place(2,Vector2i(6,4))
				model.place(1,Vector2i(4,3))
				People.hire(model)
				People.hire(model)
			if step==5:
				model.place(0,Vector2i(2,5))
				model.place(0,Vector2i(3,5))
				model.place(0,Vector2i(4,5))
				model.s.cap=6
		while not model.shift_ended():
			for index in model.s.stations.size():
				var station: Dictionary=model.s.stations[index]
				if station.get("broken",false) and station.get("service_left",0)==0:
					if model.s.supply.get("spares",0)==0 and model.s.supply.get("spare_due",0)==0:
						model.buy_spare()
					model.service_station(index)
				elif model.station_available(station) and station.get("wear",0)>=85:
					model.service_station(index)
			model.tick()
			if not model.validate_state():
				printerr(mode,": invariant failed at minute ",model.s.minute)
				return false
		print(mode," shift ",business.shift," sector ",sector," on-time ",model.on_time()," open ",model.open_orders()," cash ",model.s.cash)
		if model.business_goal_met():
			if not authored:
				print(mode,": PASS legacy campaign reached its business goal at shift ",business.shift," with valid state every minute")
			if authored:
				assert(Model.Chapters.brief(model).id=="finale")
				Model.Chapters.record_close(model)
				assert(business.chapters.finished and business.chapters.best.has("finale"))
				return verify_finale_and_continuation(game,model,mode,campaign_test_slot(origin,difficulty))
			return true
		# The answers of the balance suites' careful player, to the problem announced for tomorrow.
		Model.ShiftProblems.choose(model,Balance.CAREFUL_ANSWERS.get(Model.ShiftProblems.tomorrow(model).get("kind",""),""))
		if not model.next_business_shift().begins_with("New shift"):
			break
	printerr(mode,": campaign did not reach its goal.")
	return false

func campaign_test_slot(origin: int, difficulty: int) -> int:
	return 10000+origin*10+difficulty

func remember_slot(game, slot: int, saved_files: Dictionary) -> void:
	for path in game.slot_paths(slot):
		@warning_ignore("incompatible_ternary")
		saved_files[path]=FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else null

func verify_finale_and_continuation(game, model, mode: String, slot: int) -> bool:
	game.model=model
	game.ghost=model.copy_model()
	game.opening_shift={}
	game.save_game(slot,mode)
	game.load_game(slot)
	var restored=game.model
	var record: Dictionary=model.s.business.chapters.finale_record
	if restored==model or restored.s.business.chapters.get("finale_record",{})!=record:
		printerr(mode,": finale record did not survive save and load.")
		return false
	game.show_report()
	var report_visible: bool=game.report_text.text.contains("DISTRICT CONTRACT FULFILLED")
	var continue_button: Button
	for child in game.report_links.get_children():
		if child is Button and child.text=="Continue to next shift":
			continue_button=child
			break
	if not report_visible or continue_button==null:
		printerr(mode,": finale report or continuation control unavailable.")
		return false
	continue_button.pressed.emit()
	var asked: Node=game.get_node_or_null("StartWithoutStock") # this player closes the shift with an empty shelf, so the game asks first
	if asked!=null:
		asked.get_cancel_button().pressed.emit()
		asked.free()
	var business: Dictionary=game.model.s.business
	var current: Dictionary=business.chapters.current
	if business.shift!=record.shift+1 or current.kind!=Model.Chapters.SECTORS.back() or business.chapters.finale_record!=record:
		printerr(mode,": continuation did not open a regular industrial shift with the finale retained.")
		return false
	if not game.model.validate_state() or game.ghost.s!=game.model.s:
		printerr(mode,": continued shift or its Ghost is invalid.")
		return false
	print(mode,": finale saved, restored, reported and continued at shift ",business.shift)
	return true

func order_to_target(model, kind: int, target: int) -> void:
	var available: int=model.s.supply.stock[kind]
	for delivery in model.s.supply.incoming:
		if delivery.kind==kind: available+=delivery.units
	for lot in range(ceili(float(target-available)/Model.SUPPLY_LOT)):
		model.buy_material(kind)
