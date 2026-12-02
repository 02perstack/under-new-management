extends SceneTree

const Scenario=preload("res://game/sim/scenario_io.gd")
var failures: int=0

func _initialize() -> void:
	var source=FileAccess.get_file_as_string("res://Training/regional-supply-relay.json")
	var parsed=Scenario.parse(source)
	if parsed.has("error"):
		printerr(parsed.error)
		quit(1)
		return
	var confirmed=run_plan(parsed.model.copy_model(),true)
	var buffered=run_plan(parsed.model.copy_model(),false)
	check(confirmed[0]>buffered[0] and confirmed[1]>buffered[1],"Strategies should produce an observable service or cost trade-off.")
	quit(1 if failures else 0)

func run_plan(model, wait_for_shortfall: bool) -> Array:
	if not wait_for_shortfall:
		model.buy_material(1,1)
	var received_transfer=false
	for minute in range(model.SHIFT_LENGTH):
		model.tick()
		var dock: Dictionary=model.s.supply.receiving.dock
		if not dock.is_empty() and model.s.minute>=dock.unloaded_at:
			var depot: bool=dock.supplier=="North District Depot"
			var message: String=model.check_in_delivery(dock.units if depot else 0,0)
			check(message.begins_with("Checked in"),message)
			if depot:
				received_transfer=true
				var receipt: Dictionary=model.s.supply.receiving.receipts.back()
				check(receipt.expected_units==8 and receipt.units==5 and receipt.held_lot>=0,"Transfer discrepancies stay in receiving history.")
				var lot: int=receipt.held_lot
				check(model.set_material_lot_hold(lot,false).begins_with("Record"),"Transferred stock stays quarantined before sign-off.")
				model.record_lot_sample(lot,2,0,"Transfer manifest and connector sample checked")
				check(model.set_material_lot_hold(lot,false).contains("released"),"Documented inspection releases transferred stock.")
				if wait_for_shortfall:
					model.buy_material(1,0)
		check(model.validate_state(),"Invalid network state at minute %d" % model.s.minute)
	check(received_transfer and model.s.completed==3,"Transfer recorded and all customer orders delivered")
	var delivered: Array=model.s.jobs.map(func(job): return job.finished)
	print("Regional Supply Relay, wait_for_shortfall=",wait_for_shortfall,": ",delivered," cash ",int(model.s.cash)," late ",model.s.late)
	return [model.s.late,model.s.cash]

func check(condition: bool, message: String) -> void:
	if condition: return
	failures+=1
	printerr(message)
