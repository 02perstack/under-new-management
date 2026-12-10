extends "res://tests/test_case.gd"
## ACC-1270 (#124): reporting lines and authority set how long a floor decision takes; loops are refused.
const Model=preload("res://game/sim/simulation.gd")
const Org=preload("res://game/sim/organisation.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	paths()
	floor_times()
	await desk()
	if failures.is_empty(): print("PASS: %d organisation checks: reporting lines, spans, loops, floor decision times, chart page." % checks)
	else: print("FAIL: %d of %d checks: %s" % [failures.size(),checks,"; ".join(failures)])
	quit(1 if not failures.is_empty() else 0)

func paths() -> void:
	var model=Model.new()
	model.start_sandbox(0)
	check(Org.decision_minutes(model,"floor")==0 and not model.s.has(Org.KEY),"without a chart decisions are instant")
	check(Org.set_manager(model,"dock","quality")=="Reporting line changed.","the dock moves under quality")
	check(Org.decision_minutes(model,"floor")==10,"two five-minute levels take ten minutes: %d" % Org.decision_minutes(model,"floor"))
	check(Org.set_alone(model,"floor",true)=="Authority changed." and Org.decision_minutes(model,"floor")==5,"deciding alone saves five minutes")
	Org.set_alone(model,"floor",false)
	Org.set_manager(model,"dock","gm")
	check(Org.decision_minutes(model,"floor")==12,"three direct reports slow the general manager")
	var before: String=JSON.stringify(model.s)
	Org.set_manager(model,"floor","dock")
	check(Org.set_manager(model,"dock","floor").contains("loop") and Org.set_manager(model,"gm","dock")!="Reporting line changed.","loops and a boss for the top are refused")
	var loaded=Model.new()
	loaded.s=JSON.parse_string(JSON.stringify(model.s))
	check(Org.valid_state(loaded.s) and model.state_problem()=="","the chart survives a save")
	var file: Dictionary=SaveValidation.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(SaveValidation.problem(file)=="","the save loads: "+SaveValidation.problem(file))
	model.s.organisation.manager.floor="dock"
	model.s.organisation.manager.dock="floor"
	check(not Org.valid_state(model.s),"a saved loop is rejected")

## The same scripted breakdown under two charts: the response minute moves with the structure.
func answered(change: Callable) -> int:
	var model=Model.new()
	model.s.workers[0].skills=[0,1,2]
	model.s.workers[1].skills=[0,1,2]
	Delegation.appoint(model,"floor",0,1,500)
	change.call(model)
	Delegation.script_case(model,{"kind":"breakdown","owner":"floor","minute":int(model.s.minute)+1,"station":0,"respond_within":60})
	for step in 60:
		model.tick()
		var record: Dictionary=model.s.delegation.cases[0]
		if record.has("responded_at"): return int(record.responded_at)-int(record.fired_at)
	return -1

func floor_times() -> void:
	var flat: int=answered(func(_model): pass)
	var layered: int=answered(func(model): Org.set_manager(model,"dock","quality"))
	var alone: int=answered(func(model): Org.set_alone(model,"floor",true))
	check(flat==0 and layered==10 and alone==5,"floor response times follow the chart: %d, %d, %d" % [flat,layered,alone])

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
	game.model.start_sandbox(0)
	game.people_surface.show_delegation()
	await settle()
	await press(game,"Organisation chart")
	await press(game,"Dock lead reports to")
	check(game.model.s.has(Org.KEY) and game.report_text.text.contains("decides in"),"the chart page edits a reporting line: "+game.report_text.text)
	game.queue_free()
	await settle()
