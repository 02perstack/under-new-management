extends SceneTree

const Model=preload("res://game/sim/simulation.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const ScenarioIo=preload("res://game/sim/scenario_io.gd")

func _initialize() -> void:
	var model=Model.new()
	model.start_business(1)
	assert(not model.s.supply.has("lots") and model.validate_state())
	model.s.supply.stock[0]=1
	model.s.supply.received[0]=1
	model.buy_material(0)
	model.s.minute=model.s.supply.incoming[0].arrival
	model.receive_material()
	var order: Dictionary=model.s.jobs[0]
	order.bom=[3,0,0]
	model.issue_material(order)
	assert(order.material_lots==[{"id":0,"units":1},{"id":1,"units":2}])
	assert(model.orders_for_material_lot(0)==[0])
	assert(model.s.supply.lots[0].remaining==0)
	assert(model.s.supply.lots[1].remaining==Model.SUPPLY_LOT-2)
	assert(model.material_trace_summary(order).contains("Opening inventory"))
	assert(model.material_trace_summary(order).contains(Model.SUPPLIERS[0].name))
	assert(model.validate_state())
	var variant=model.copy_model()
	variant.s.jobs[0].material_lots[1].units=8
	assert(not variant.validate_state() and model.validate_state())
	var next_order: Dictionary=model.s.jobs[1]
	next_order.bom=[1,0,0]
	assert(model.material_ready(next_order))
	model.set_material_lot_hold(1,true)
	assert(not model.material_ready(next_order))
	assert(model.held_material_lots(order)==[1] and model.validate_state())
	assert(model.record_lot_sample(1,2,3,"Invalid").begins_with("Enter"))
	assert(model.record_lot_sample(1,2,1,"One sample outside tolerance").contains("1 of 2 failed"))
	assert(model.set_material_lot_hold(1,false).contains("sample failed"))
	assert(model.s.supply.lots[1].held and model.validate_state())
	assert(model.record_lot_sample(1,2,0,"Retested after gauge correction").contains("follow-up"))
	order.status="Ready to dispatch"
	order.stage=3
	model.advance_logistics()
	assert(order.status=="Ready to dispatch")
	model.set_material_lot_hold(1,false)
	model.advance_logistics()
	assert(order.status=="In transit" and model.material_ready(next_order))
	var before_cash: float=model.s.cash
	model.set_material_lot_hold(1,true)
	var remaining: int=model.s.supply.lots[1].remaining
	assert(model.scrap_held_stock(1).begins_with("Scrapped"))
	assert(model.s.supply.lots[1].scrapped==remaining and model.s.supply.stock[0]==0)
	assert(model.s.cash==before_cash and model.held_material_lots(order)==[1])
	var restored=model.copy_model()
	restored.s=SaveValidation.normalize(JSON.parse_string(JSON.stringify(model.s)))
	assert(restored.validate_state() and restored.s.supply.lots[1].scrapped==remaining)
	assert(model.scrap_held_stock(1).begins_with("Only"))
	var remake=Model.new()
	remake.start_business(1)
	var batch: Dictionary=remake.s.jobs[0]
	remake.issue_material(batch)
	batch.status="Waiting"
	var original_lot: int=batch.material_lots[0].id
	remake.set_material_lot_hold(original_lot,true)
	var due: int=batch.due
	var cash: float=remake.s.cash
	assert(remake.remake_held_batch(batch.id).begins_with("Held batch scrapped"))
	assert(batch.status=="Backlog" and batch.due==due and remake.s.cash==cash)
	assert(remake.orders_for_material_lot(original_lot)==[0] and remake.validate_state())
	assert(not remake.material_ready(batch))
	remake.buy_material(0)
	remake.s.minute=remake.s.supply.incoming[0].arrival
	remake.receive_material()
	assert(remake.material_ready(batch))
	remake.issue_material(batch)
	assert(batch.material_lots[0].id!=original_lot and remake.validate_state())
	var roundtrip=remake.copy_model()
	roundtrip.s=SaveValidation.normalize(JSON.parse_string(JSON.stringify(remake.s)))
	assert(roundtrip.validate_state() and roundtrip.s.jobs[0].discarded_batches==batch.discarded_batches)
	var fixture=FileAccess.get_file_as_string("res://Training/held-shipment.json")
	var sampled=ScenarioIo.parse(fixture)
	assert(sampled.has("model"),str(sampled.get("error","")))
	var quality=sampled.model
	var reference=quality.copy_model()
	quality.set_material_lot_hold(0,true)
	assert(quality.simulate_lot_sample(0,1).contains("1 of 1 failed"))
	assert(quality.set_material_lot_hold(0,false).contains("out-of-tolerance"))
	assert(quality.s.supply.lots[0].sample_cursor==1 and not reference.s.supply.lots[0].has("sample_cursor"))
	assert(quality.validate_state())
	var follow=Model.new()
	follow.start_business(1)
	follow.ensure_material_lots()
	follow.set_material_lot_hold(0,true)
	follow.record_lot_sample(0,1,1,"Failed receiving check")
	assert(follow.record_lot_corrective_action(0,"Check supplier gauge").begins_with("Corrective action opened"))
	assert(follow.record_lot_corrective_action(0,"Too early",true,true).contains("later shift"))
	for minute in range(Model.SHIFT_LENGTH): follow.tick()
	assert(follow.next_business_shift().begins_with("New shift"))
	assert(follow.record_lot_corrective_action(0,"Gauge still drifting",true).contains("further work"))
	follow.tick()
	assert(follow.record_lot_corrective_action(0,"Gauge passed repeated checks",true,true).contains("verified"))
	assert(follow.validate_state() and follow.s.supply.lots[0].held)
	assert(follow.copy_model().validate_state())
	var return_case=Model.new()
	return_case.start_business(1)
	return_case.buy_material(1,1)
	return_case.s.minute=return_case.s.supply.incoming[0].arrival
	return_case.receive_material()
	assert(return_case.set_material_lot_hold(1,true).contains("placed on hold"))
	assert(return_case.supplier_return_quote(1)==1050)
	var before_return: float=return_case.s.cash
	assert(return_case.return_held_stock(1).contains("Supplier credit: $1,050"))
	assert(return_case.s.cash==before_return+1050 and return_case.s.supply.stock[1]==0 and return_case.s.supply.lots[1].returned==8)
	assert(return_case.supplier_return_quote(1)<0 and return_case.validate_state())
	var preserved=return_case.copy_model()
	preserved.s=SaveValidation.normalize(JSON.parse_string(JSON.stringify(return_case.s)))
	assert(preserved.validate_state())
	print("PASS: FIFO split allocations, supplier and opening provenance, ledger conservation and Ghost isolation.")
	quit()










