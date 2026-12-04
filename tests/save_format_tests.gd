extends "res://tests/test_case.gd"
## ACC-015: save format 4 (eight stages, station.cost, crew wellbeing, explicit mode) and migration of a real
## baseline-era save.

const Model=preload("res://game/sim/simulation.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const FIXTURE="res://fixtures/baseline-2026-11-18-campaign-save.json"

func run() -> void:
	new_states_use_current_format()
	baseline_save_migrates_and_validates()
	newer_and_unmigrated_formats_are_rejected()
	await older_saves_load_through_a_clean_slot()
	if failures.is_empty():
		print("PASS: save format %d, baseline-era campaign save migrates, validates, keeps its progress and keeps simulating; format-2 training, sandbox and workplace saves load through an empty slot in their own mode." % Model.SAVE_FORMAT)
	quit(1 if not failures.is_empty() else 0)

func load_fixture() -> Dictionary:
	var parser=JSON.new()
	check(FileAccess.file_exists(FIXTURE),"baseline fixture exists")
	check(parser.parse(FileAccess.get_file_as_string(FIXTURE))==OK,"baseline fixture parses")
	return Save.normalize(parser.data) if parser.data is Dictionary else {}

func new_states_use_current_format() -> void:
	check(Model.SAVE_FORMAT==4,"save format raised to 4")
	check(Model.new().mode()=="training","a new model starts in training mode")
	var model=Model.new()
	check(int(model.s.save_format)==Model.SAVE_FORMAT and model.validate_state(),"new states are written at the current format")
	model.start_business(1)
	for minute in 30: model.tick()
	var copy: Dictionary=model.s.duplicate(true)
	Model.migrate_state(copy)
	check(copy==model.s,"migrating a current save changes nothing")
	check(model.mode()=="campaign" and model.is_campaign() and model.is_business() and not model.is_sandbox(),"E6: a business run is in campaign mode")
	var sandbox=Model.new()
	sandbox.start_sandbox(0)
	check(sandbox.mode()=="sandbox" and sandbox.is_business() and not sandbox.is_campaign() and sandbox.validate_state(),"E6: Sandbox is its own mode")
	var workplace: Dictionary=Scenario.parse(Scenario.template())
	check(workplace.has("model") and workplace.model.mode()=="workplace" and workplace.model.is_workplace() and workplace.model.validate_state(),"E6: an authored scenario is in workplace mode")
	# A format-3 save had no mode field; migration derives it from its records.
	for source in [model,sandbox,workplace.get("model",model)]:
		var old_save: Dictionary=source.s.duplicate(true)
		old_save.save_format=3
		old_save.erase("mode")
		Model.migrate_state(old_save)
		check(old_save.mode==source.mode() and Save.check_state(old_save),"E6: a format-3 %s save migrates to its mode" % source.mode())

func baseline_save_migrates_and_validates() -> void:
	var data: Dictionary=load_fixture()
	check(int(data.get("version",0))==1 and data.get("build")=="r67-dev","fixture is a baseline-era save envelope")
	var current: Dictionary=data.get("current",{})
	check(not current.has("stage_count") and not current.has("save_format"),"fixture is in the original three-stage format")
	check(not Save.check_state(current),"unmigrated baseline save is not accepted as current")
	var cash: float=float(current.cash)
	var completed: int=int(current.completed)
	var minute: int=int(current.minute)
	var finished: int=current.jobs.filter(func(j): return int(j.stage)==Model.CORE_STAGES).size()
	check(finished>0 and completed>0,"fixture has finished orders")
	Model.migrate_state(current)
	Model.migrate_state(data.get("ghost"))
	check(int(current.save_format)==Model.SAVE_FORMAT and int(current.stage_count)==Model.TYPES.size(),"format fields written")
	check(Save.check_state(current),"migrated baseline save validates")
	check(current.mode=="campaign","E6: the migrated campaign save is in campaign mode")
	var wrong: Dictionary=current.duplicate(true)
	wrong.mode="sandbox"
	check(not Save.check_state(wrong),"a mode that disagrees with the save's records is rejected")
	wrong.erase("mode")
	check(not Save.check_state(wrong),"a current-format save without a mode is rejected")
	check(Save.check_state(data.ghost),"migrated baseline ghost validates")
	check(float(current.cash)==cash and int(current.completed)==completed and int(current.minute)==minute,"cash, completions and clock preserved")
	check(current.jobs.filter(func(j): return int(j.stage)==Model.DONE_STAGE).size()==finished,"finished orders move to the eight-stage done marker")
	check(current.crew_plan.size()==Model.TYPES.size(),"crew plan widened to eight stages")
	var costs_ok: bool=true
	for station in current.stations:
		if int(station.get("cost",-1))!=Model.PRICES[int(station.kind)]: costs_ok=false
	check(costs_ok and not current.stations.is_empty(),"stations receive their stage price as cost")
	var wellbeing_ok: bool=current.has("crew_rapport")
	for worker in current.workers:
		if not worker.has("wellbeing") or int(worker.wellbeing.fatigue)!=0: wellbeing_ok=false
	check(wellbeing_ok,"campaign crew receive fresh wellbeing records")
	var again: Dictionary=current.duplicate(true)
	Model.migrate_state(again)
	check(again==current,"migration is idempotent")
	var layout=Model.new(); layout.s=current.duplicate(true)
	var refunded: bool=false
	var attempted: bool=false
	for step in 100:
		for index in layout.s.stations.size():
			var station: Dictionary=layout.s.stations[index]
			var before: float=float(layout.s.cash)
			var expected: int=0 if station.get("broken",false) else int(int(station.cost)*0.4)
			if layout.dismantle_station(index).begins_with("Dismantled"):
				attempted=true
				refunded=float(layout.s.cash)-before==expected
				break
		if attempted or layout.shift_ended(): break
		layout.tick()
	check(refunded,"dismantling a migrated station refunds 40% of its migrated cost")
	var model=Model.new(); model.s=current
	check(model.validate_state(),"migrated save passes the full model validation")
	var start: int=int(model.s.completed)
	for step in 160: model.tick()
	check(model.validate_state(),"migrated save keeps simulating")
	check(int(model.s.completed)>=start,"progress is never lost")
func newer_and_unmigrated_formats_are_rejected() -> void:
	var model=Model.new()
	var newer: Dictionary=model.s.duplicate(true)
	newer.save_format=Model.SAVE_FORMAT+1
	Model.migrate_state(newer)
	check(int(newer.save_format)==Model.SAVE_FORMAT+1 and not Save.check_state(newer),"a save from a newer format is rejected, not downgraded")
	var missing: Dictionary=model.s.duplicate(true)
	missing.erase("save_format")
	check(not Save.check_state(missing),"a save without a format is not current")
	Model.migrate_state(missing)
	check(Save.check_state(missing),"format-2 save migrates to format 3")

## #91: a format-2 save of each mode, written to an empty slot in the isolated profile, loads as a returning player's would.
func older_saves_load_through_a_clean_slot() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var slot: int=0
	for mode in ["training","sandbox","workplace"]:
		var path: String="res://fixtures/format2-%s-save.json" % mode
		var text: String=FileAccess.get_file_as_string(path)
		var raw=JSON.parse_string(text)
		check(raw is Dictionary and int(raw.current.save_format)==2 and not raw.current.has("mode"),"%s fixture is a format-2 save without a mode" % mode)
		if not raw is Dictionary: continue
		var paths: Array[String]=game.slot_paths(slot)
		check(paths.all(func(file): return not FileAccess.file_exists(file)),"slot %d starts empty for the %s save" % [slot,mode])
		var file=FileAccess.open(paths[0],FileAccess.WRITE)
		file.store_string(text)
		file.close()
		var data: Dictionary=game.read_slot(slot)
		slot+=1
		check(not data.is_empty(),"the format-2 %s save loads through read_slot: %s" % [mode,game.save_problem])
		if data.is_empty(): continue
		check(data.current.mode==mode and int(data.current.save_format)==Model.SAVE_FORMAT,"the %s save migrates to format %d in %s mode" % [mode,Model.SAVE_FORMAT,mode])
		check(not data.recovered and data.backup=="none","the %s save loads from the main file with no backup" % mode)
		check(int(data.current.minute)==int(raw.current.minute) and float(data.current.cash)==float(raw.current.cash),"the %s save keeps its clock and cash" % mode)
		check(data.current.stations.all(func(station): return station.has("cost")),"the %s stations are priced" % mode)
		var model=Model.new()
		model.s=data.current
		check(model.state_problem()=="","the migrated %s save passes the full model check: %s" % [mode,model.state_problem()])
		for minute in 30: model.tick()
		check(model.state_problem()=="","the migrated %s save keeps simulating: %s" % [mode,model.state_problem()])
	game.queue_free()
