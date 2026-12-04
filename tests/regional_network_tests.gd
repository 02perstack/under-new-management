extends SceneTree

const Network=preload("res://game/sim/regional_network.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Validation=preload("res://game/sim/save_validation.gd")
const SOURCE="res://Training/live-regional-network.json"
var failures: int=0

func _initialize() -> void:
	if preload("res://tests/test_case.gd").isolated_profile(self): call_deferred("run")

func run() -> void:
	var source=FileAccess.get_file_as_string(SOURCE)
	var parsed=Scenario.parse(source)
	if not check(parsed.has("model"),str(parsed)):
		quit(1)
		return
	var balanced=run_plan(parsed.model.copy_model(),6,true)
	var priority=run_plan(parsed.model.copy_model(),8,false)
	check(balanced==[4,3] and priority==[2,3],"Transfer competes with depot commitments without losing recipient orders")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	check(game.start_workplace_case(source).is_empty(),"Load case into actual game")
	game.show_receiving()
	await process_frame
	var action: Button
	for control in game.report_panel.find_children("*","Button",true,false):
		if control.text=="Dispatch from North District Depot": action=control
	if check(action!=null,"Receiving exposes transfer action"):
		action.pressed.emit()
		await process_frame
		var dialogs=game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Regional transfer")
		if check(dialogs.size()==1,"Transfer confirmation opens"):
			var dialog=dialogs[0]
			var quantity: SpinBox=dialog.find_children("*","SpinBox",true,false)[0]
			quantity.value=6
			dialog.confirmed.emit()
			await process_frame
			check(Network.available(game.model.s.regional_network)==4,"UI deducts depot stock")
			check(game.report_text.text.contains("North District Depot") and game.report_text.text.contains("4 Electrical kits"),"Receiving shows updated depot position")
			game.save_game(0,"Network probe")
			game.load_game(0)
			check(game.model.s.supply.incoming.size()==1 and Network.available(game.model.s.regional_network)==4,"Save and continue preserve an in-transit load")
	print("Regional network: balanced depot/recipient %s, priority depot/recipient %s, %d failures." % [balanced,priority,failures])
	if failures==0: print("PASS: regional network — transfers compete with depot commitments without losing recipient orders, the Receiving transfer action and confirmation deduct depot stock, and save and continue preserve an in-transit load.")
	quit(1 if failures else 0)

func run_plan(model, units: int, replenish: bool) -> Array:
	var network: Dictionary=model.s.regional_network
	var baseline=model.copy_model()
	check(Network.dispatch(model,units).begins_with("Dispatched"),"Transfer booked")
	check(Network.available(network)==10-units,"Transferred units removed from depot")
	check(Network.dispatch(model,11).contains("exceeds"),"Excess transfer rejected")
	check(Network.available(baseline.s.regional_network)==10 and baseline.s.supply.incoming.is_empty(),"Transfer does not change baseline")
	var repaired=model.copy_model()
	repaired.s.supply.incoming.clear()
	check(not repaired.validate_state() and not Validation.check_state(repaired.s),"A transfer with missing custody is invalid")
	if replenish: model.buy_material(1,0)
	for minute in model.SHIFT_LENGTH:
		model.tick()
		var dock: Dictionary=model.s.supply.receiving.dock
		if not dock.is_empty() and dock.unloaded_at<=model.s.minute:
			var inspect: bool=dock.get("requires_inspection",false)
			check(model.check_in_delivery(dock.units if inspect else 0,0).begins_with("Checked in"),"Dock check-in")
			if inspect:
				var lot: int=model.s.supply.receiving.receipts.back().held_lot
				check(model.set_material_lot_hold(lot,false).begins_with("Record"),"Inspection required")
				model.record_lot_sample(lot,2,0,"Verified package identity and condition")
				check(model.set_material_lot_hold(lot,false).contains("released"),"Inspection passed")
		check(model.validate_state(),"Regional state invariant")
	check(model.s.jobs.all(func(job): return job.get("paid_at",-1)>=0),"Customer payments collected")
	return [network.local_filled,model.s.completed]

func check(condition: bool, message: String) -> bool:
	if not condition:
		failures+=1
		printerr(message)
	return condition
