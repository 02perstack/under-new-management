extends SceneTree
const Model=preload("res://game/sim/simulation.gd")
const Equipment=preload("res://game/sim/equipment_profiles.gd")
const Vehicles=preload("res://game/sim/vehicles.gd")
const Save=preload("res://game/sim/save_validation.gd")
var failures: Array[String]=[]
func _initialize() -> void: call_deferred("run")
func check(value: bool, label: String) -> void:
	if not value:
		failures.append(label)
		printerr("FAIL: "+label)
func fixture():
	var model=Model.new()
	for worker in model.s.workers: worker.skills=[]
	model.s.workers[0].licences=["forklift"]
	check(Vehicles.configure(model,{"units":[{"type":"h03","name":"Floor truck","cell":[3,5]}]}).is_empty(),"configure")
	Equipment.add_unit(model,"counterbalance_2t5",true)
	return model
func run() -> void:
	var model=fixture()
	var before=model.s.duplicate(true)
	check(not Equipment.bind_unit(model,"EQ-01",3).is_empty() and model.s==before,"bad binding atomic")
	check(Equipment.bind_unit(model,"EQ-01",0).is_empty(),"matching record connects")
	Equipment.add_unit(model,"counterbalance_2t5",true)
	before=model.s.duplicate(true)
	check(not Equipment.bind_unit(model,"EQ-02",0).is_empty() and model.s==before,"duplicate binding atomic")
	check(Save.check_state(model.s),"bound state valid")
	var corrupt=model.s.duplicate(true)
	corrupt.equipment.units[0].fleet=11
	check(not Save.check_state(corrupt),"dangling fleet rejected")
	corrupt=model.s.duplicate(true)
	corrupt.equipment.units[1].fleet=0
	check(not Save.check_state(corrupt),"duplicate fleet rejected")
	corrupt=model.s.duplicate(true)
	corrupt.equipment.units[0].profile="reach_1t6"
	check(not Save.check_state(corrupt),"wrong type rejected")
	var unit: Dictionary=model.s.equipment.units[0]
	unit.charging_until=5
	check(Vehicles.request_move(model,{"kind":"receiving"},{"kind":"station","index":1},400,120).is_empty(),"queue real move")
	for minute in 4: model.tick()
	check(model.s.fleet.moves[0].status=="Queued" and model.s.fleet.units[0].operator==-1,"charging blocks dispatch and operator")
	for minute in 5: model.tick()
	check(model.s.fleet.moves[0].status!="Queued" and int(unit.minutes)>0,"charging completion resumes actual work")
	unit.service_until=int(model.s.minute)+4
	var cell=model.s.fleet.units[0].cell.duplicate()
	var worked=int(unit.minutes)
	model.tick()
	check(model.s.fleet.units[0].cell==cell and int(unit.minutes)==worked and model.s.fleet.units[0].operator==-1,"service pauses physical motion and use")
	check(not Equipment.bind_unit(model,"EQ-01",-1).is_empty(),"cannot disconnect to evade downtime")
	var restored=Model.new()
	restored.s=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(restored.s),"save load during pause")
	for minute in 20:
		model.tick()
		restored.tick()
	check(Save.normalize(JSON.parse_string(JSON.stringify(model.s)))==Save.normalize(JSON.parse_string(JSON.stringify(restored.s))),"deterministic continuation including billing and fleet")
	check(model.s.fleet.moves[0].status=="Done","pallet delivered after service")
	var billing=fixture()
	billing.s.business={"shift":1}
	var cash: float=billing.s.cash
	Equipment.advance(billing)
	check(is_equal_approx(cash-billing.s.cash,95.0),"first shift lease billed")
	cash=billing.s.cash
	Equipment.advance(billing)
	check(is_equal_approx(cash,billing.s.cash),"idle same shift not billed twice")
	billing.s.business.shift+=1
	Equipment.advance(billing)
	check(is_equal_approx(cash-billing.s.cash,95.0),"later shift lease billed once")
	billing.s.equipment.units[0].erase("billed_shift")
	check(Equipment.valid_state(billing.s),"historical record without billing remains loadable")
	await ui_binding()
	if failures.is_empty(): print("PASS: equipment bindings, dispatch downtime, actual movement, persisted operating costs and UI controls.")
	quit(0 if failures.is_empty() else 1)
func ui_binding() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.model=fixture()
	game.people_surface.show_handling(1)
	await process_frame
	var found: Button=null
	for node in game.report_panel.find_children("*","Button",true,false):
		if node.text=="Connect EQ-01 to Floor truck": found=node
	check(found!=null,"connect control exists")
	if found!=null:
		found.pressed.emit()
		check(int(game.model.s.equipment.units[0].fleet)==0,"connect control updates persisted model")
	game.queue_free()
	await process_frame
