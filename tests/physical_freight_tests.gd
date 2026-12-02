extends SceneTree

const Scenario=preload("res://game/sim/scenario_io.gd")
const Shipping=preload("res://game/sim/shipping.gd")
const GhostVariants=preload("res://game/sim/ghost_variants.gd")

func _initialize() -> void:
	var source=FileAccess.get_file_as_string("res://Training/two-loads-one-dock.json")
	var draft: Dictionary=JSON.parse_string(source)
	var result=Scenario.parse(source)
	assert(result.has("model"),str(result))
	var model=result.model
	assert(model.s.jobs[2].package.width_cm==96 and model.s.jobs[2].package.height_cm==108)
	var blocked=draft.duplicate(true)
	blocked.orders[2].package.width_cm=111
	assert(Scenario.parse(JSON.stringify(blocked)).has("error"),"Load mass by itself cannot prove door fit.")
	blocked=draft.duplicate(true)
	blocked.orders[2].package.erase("height_cm")
	assert(Scenario.parse(JSON.stringify(blocked)).has("error"),"Physical carrier profiles require all dimensions.")
	draft.shipping.carrier.payload_kg=24
	draft.orders.pop_back()
	result=Scenario.parse(JSON.stringify(draft))
	assert(result.has("model"),str(result))
	model=result.model
	model.s.minute=55
	for job in model.s.jobs:
		job.status="Ready to dispatch"
		job.packed_at=54
		var dock: Vector2i=model.dispatch_cell()
		job.cell=[dock.x,dock.y]
	var length_limited=model.copy_model()
	length_limited.s.shipping.carrier.payload_kg=220
	length_limited.s.shipping.carrier.deck_length_cm=90
	Shipping.advance(length_limited)
	assert(length_limited.s.jobs[0].status=="Ready to dispatch")
	assert(length_limited.s.jobs[0].trace.back().contains("deck length"))
	assert(Shipping.valid_state(length_limited.s,220))
	Shipping.advance(model)
	assert(model.s.jobs[1].status=="In transit")
	assert(model.s.jobs[0].status=="Ready to dispatch")
	assert(Shipping.staging_used(model)==1)
	assert(Shipping.valid_state(model.s,220))
	var invalid=model.s.duplicate(true)
	invalid.jobs[0].status="In transit"
	invalid.jobs[0].dispatched_at=55
	assert(not Shipping.valid_state(invalid,220),"Reject a save that exceeded the departure's payload.")
	model.s.minute=90
	Shipping.advance(model)
	assert(model.s.jobs[0].status=="In transit")
	assert(Shipping.staging_used(model)==0 and Shipping.valid_state(model.s,220))
	draft.shipping.carrier.payload_kg=220
	draft.shipping.carrier.dock_window=6
	draft.shipping.carrier.load_minutes_per_slot=4
	result=Scenario.parse(JSON.stringify(draft))
	assert(result.has("model"),str(result))
	model=result.model
	model.s.minute=49
	for job in model.s.jobs:
		job.status="Ready to dispatch"
		job.packed_at=48
		var dock: Vector2i=model.dispatch_cell()
		job.cell=[dock.x,dock.y]
	Shipping.advance(model)
	assert(model.s.jobs[1].carrier_loading.finish==53)
	assert(Shipping.valid_state(model.s,220))
	assert(Shipping.extra_pickup_quote(model).is_empty(),"An active manifest prevents rescheduling.")
	var resumed=model.copy_model()
	for minute in range(50,56):
		for branch in [model,resumed]:
			branch.s.minute=minute
			Shipping.advance(branch)
			assert(Shipping.valid_state(branch.s,220))
	assert(model.s.jobs[1].dispatched_at==55)
	assert(model.s.jobs[0].status=="Ready to dispatch")
	assert(model.s.jobs[0].trace.back().contains("cutoff"))
	assert(model.s.jobs==resumed.s.jobs)
	print("PASS: contracted dock loading, missed cutoff, and deterministic continuation during active loading.")
	var variant: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Training/two-loads-timed-loading.json"))
	result=Scenario.parse(JSON.stringify(variant))
	assert(result.has("model"),str(result))
	model=result.model
	assert(Shipping.loading_minutes(model.s.shipping.carrier,model.s.jobs[0].package)==3)
	assert(Shipping.loading_minutes(model.s.shipping.carrier,model.s.jobs[2].package)==10)
	variant.shipping.carrier.lift_capacity_kg=170
	assert(Scenario.parse(JSON.stringify(variant)).error.contains("dock lift"))
	assert(Shipping.fits_carrier(model.s.shipping,model.s.jobs[2].package))
	print("PASS: timed workshop carrier, heavy lift setup, and rated mass validation.")
	draft.shipping.carrier.erase("dock_window")
	draft.shipping.carrier.erase("load_minutes_per_slot")
	draft.orders=[draft.orders[0]]
	draft.orders[0].package.count=2
	result=Scenario.parse(JSON.stringify(draft))
	assert(result.has("model"),str(result))
	model=result.model
	model.s.minute=55
	var order: Dictionary=model.s.jobs[0]
	order.status="Ready to dispatch"
	order.packed_at=54
	var dispatch_point: Vector2i=model.dispatch_cell()
	order.cell=[dispatch_point.x,dispatch_point.y]
	assert(Shipping.staging_used(model)==2)
	Shipping.advance(model)
	assert(order.status=="Ready to dispatch" and order.partial_departures==[55])
	assert(Shipping.staging_used(model)==1 and Shipping.valid_state(model.s,220))
	assert(model.s.completed==0 and not order.has("payment_due"))
	var replay=GhostVariants.restore_models(
		JSON.parse_string(JSON.stringify({"plan":model.s,"baseline":model.s})))
	assert(replay.has("plan"),str(replay.get("error","")))
	assert(replay.plan.s.jobs[0].partial_departures==[55])
	model.s.minute=90
	Shipping.advance(model)
	assert(order.status=="In transit" and order.dispatched_at==90)
	assert(Shipping.staging_used(model)==0 and Shipping.valid_state(model.s,220))
	while model.s.minute<=order.delivery_due: model.tick()
	assert(order.status=="Delivered" and model.s.completed==1)
	print("PASS: two identical packages leave on separate departures and complete one customer order.")
	check_cart()
	check_dock_crew()
	check_inbound_crew()
	check_yard_approach()
	check_routed_receiving()
	check_shared_gate()
	check_handling_profiles()
	check_mixed_fleet()
	check_equipment_crew()
	print("PASS: carrier door rejection, packaged dimensions and payload- or deck-constrained shipment across two pickups.")
	quit()

func check_cart() -> void:
	var source=FileAccess.get_file_as_string("res://Training/two-loads-cart-transfer.json")
	var draft: Dictionary=JSON.parse_string(source)
	var malformed=draft.duplicate(true)
	malformed.shipping.outbound_cart.capacity_kg=170
	assert(Scenario.parse(JSON.stringify(malformed)).error.contains("cart capacity"))
	draft.shipping.outbound_cart.track_deadhead=false
	var model=Scenario.parse(JSON.stringify(draft)).model
	model.s.minute=50
	for id in [0,1]:
		var job: Dictionary=model.s.jobs[id]
		job.status="Ready to dispatch"
		job.cell=[7,5]
		if id==1: job.packing_ready_at=50
	var second_job: Dictionary=model.s.jobs[1]
	Shipping.advance(model)
	assert(second_job.outbound_cart_progress==51 and not model.s.jobs[0].has("outbound_cart_progress"))
	model.s.jobs[0].packing_ready_at=51
	model.s.jobs[0].package.format="Crate"
	model.s.minute=51
	Shipping.advance(model)
	assert(second_job.cell==[8,5] and Shipping.valid_state(model.s,220),str(second_job.cell)+" "+str(Shipping.valid_state(model.s,220)))
	var saved=GhostVariants.restore_models(
		JSON.parse_string(JSON.stringify({"plan":model.s,"baseline":model.s})))
	assert(saved.has("plan"),str(saved.get("error","")))
	assert(saved.plan.s.jobs[1].cell==[8,5] and saved.plan.s.jobs[1].outbound_cart_progress==52)
	model.s.shipping.outbound_cart.width_cm=140
	model.s.minute=52
	Shipping.advance(model)
	assert(second_job.cell==[8,5] and second_job.has("outbound_cart_progress"),"Blocked cart keeps its physical position and custody.")
	model.s.shipping.outbound_cart.width_cm=100
	model.s.minute=53
	Shipping.advance(model)
	assert(second_job.cell==[9,5])
	model.s.minute=54
	Shipping.advance(model)
	assert(second_job.cell==[10,5] and second_job.packed_at==54 and not second_job.has("outbound_cart_progress"))
	print("PASS: outbound cart capacity, exclusive custody, tile movement, blocked width, and saved position.")
	draft.shipping.outbound_cart.track_deadhead=true
	var tracked=Scenario.parse(JSON.stringify(draft)).model
	tracked.s.minute=50
	var tracked_job: Dictionary=tracked.s.jobs[1]
	tracked_job.status="Ready to dispatch"
	tracked_job.cell=[7,5]
	tracked_job.packing_ready_at=50
	Shipping.advance(tracked)
	assert(tracked_job.outbound_cart_empty and tracked.s.shipping.cart_cell==[10,5])
	tracked.s.minute=51
	Shipping.advance(tracked)
	assert(tracked_job.cell==[7,5] and tracked.s.shipping.cart_cell==[9,5])
	assert(Shipping.valid_state(tracked.s,220))
	var restored=GhostVariants.restore_models(
		JSON.parse_string(JSON.stringify({"plan":tracked.s,"baseline":tracked.s})))
	assert(restored.has("plan"),str(restored.get("error","")))
	tracked=restored.plan
	tracked_job=tracked.s.jobs[1]
	for minute in range(52,58):
		tracked.s.minute=minute
		Shipping.advance(tracked)
		assert(Shipping.valid_state(tracked.s,220))
	assert(tracked_job.cell==[10,5] and not tracked_job.has("outbound_cart_progress"))
	assert(tracked.s.shipping.cart_cell==[10,5])
	print("PASS: empty cart departs dock, saves independently from cargo, collects parcel and returns with it.")

func check_dock_crew() -> void:
	var source=FileAccess.get_file_as_string("res://Training/two-loads-staffed-loading.json")
	var model=Scenario.parse(source).model
	var order: Dictionary=model.s.jobs[1]
	var dispatch_point: Vector2i=model.dispatch_cell()
	order.status="Ready to dispatch"
	order.cell=[dispatch_point.x,dispatch_point.y]
	order.packed_at=33
	model.s.minute=36
	Shipping.advance(model)
	var handler: Dictionary=model.s.workers[model.s.shipping.dock_handler]
	assert(handler.task=="Dock duty" and not model.available_for_assignment(handler,2))
	assert(not order.has("carrier_loading"),"The worker must physically reach dispatch first.")
	for minute in range(37,55):
		model.s.minute=minute
		Shipping.advance(model)
		assert(Shipping.valid_state(model.s,220))
		if order.has("carrier_loading"):
			assert(model.cell_vec(handler.cell)==dispatch_point)
			handler.incident_absences=[[minute+1,56]]
			break
	var interruption: int=model.s.minute+1
	assert(order.has("carrier_loading"))
	model.s.minute=interruption
	Shipping.advance(model)
	assert(handler.task=="Available","Absent worker is released.")
	assert(not order.has("carrier_loading") and order.status=="Ready to dispatch")
	print("PASS: qualified dock handler walks to dispatch, reserves labor and releases interrupted load.")

func check_inbound_crew() -> void:
	var source=FileAccess.get_file_as_string("res://Training/two-loads-staffed-receiving.json")
	var model=Scenario.parse(source).model
	while model.s.minute<8: model.tick()
	var receiving: Dictionary=model.s.supply.receiving
	var first: int=receiving.handler
	var handler: Dictionary=model.s.workers[first]
	assert(handler.task=="Inbound dock duty" and not model.available_for_assignment(handler,0))
	assert(model.s.supply.stock[1]==0 and receiving.dock.unload_left==receiving.unload_minutes)
	var deadline: int=model.s.minute+20
	while receiving.dock.unload_left==receiving.unload_minutes and model.s.minute<deadline: model.tick()
	assert(model.cell_vec(handler.cell)==model.receiving_cell() and receiving.dock.unload_left<receiving.unload_minutes)
	var variants=GhostVariants
	var restored=variants.restore_models(JSON.parse_string(JSON.stringify({"plan":model.s,"baseline":model.s})))
	assert(restored.has("plan"),str(restored.get("error","")))
	model=restored.plan
	receiving=model.s.supply.receiving
	handler=model.s.workers[first]
	var left: int=receiving.dock.unload_left
	handler.incident_absences=[[model.s.minute+1,model.s.minute+8]]
	model.tick()
	assert(handler.task!="Inbound dock duty" and receiving.dock.unload_left==left)
	while not model.Receiving.ready(receiving.dock,model.s.minute):
		assert(model.s.minute<60 and model.validate_state())
		model.tick()
	assert(model.s.supply.stock[1]==0)
	assert(model.check_in_delivery(5,0).begins_with("Checked in"))
	assert(model.s.supply.stock[1]==5 and model.usable_stock(1)==0)
	print("PASS: inbound handler walks, saves work, pauses on absence, and check-in creates held stock.")

func check_yard_approach() -> void:
	var source=FileAccess.get_file_as_string("res://Training/two-loads-yard-approach.json")
	var result=Scenario.parse(source)
	assert(result.has("model"),str(result.get("error","")))
	var model=result.model
	var config: Dictionary=model.s.shipping
	model.s.minute=29
	Shipping.advance(model)
	assert(not config.has("yard_truck"))
	model.s.minute=30
	Shipping.advance(model)
	assert(config.yard_truck.cell!=config.yard_gate and config.yard_truck.phase=="Approaching")
	assert(Shipping.valid_heading(config.yard_truck.heading))
	var saved=GhostVariants.restore_models(
		JSON.parse_string(JSON.stringify({"plan":model.s,"baseline":model.s})))
	assert(saved.has("plan"),str(saved.get("error","")))
	model=saved.plan
	config=model.s.shipping
	assert(Shipping.valid_heading(config.yard_truck.heading))
	for minute in range(31,56):
		model.s.minute=minute
		Shipping.advance(model)
		assert(Shipping.valid_state(model.s,220))
	assert(config.yard_truck.phase=="Departing")
	for minute in range(56,62):
		model.s.minute=minute
		Shipping.advance(model)
	assert(not config.has("yard_truck"))
	print("PASS: yard carrier approaches, preserves position in snapshots, and returns to the gate.")

func check_routed_receiving() -> void:
	var source=FileAccess.get_file_as_string("res://Training/two-loads-routed-receiving.json")
	var model=Scenario.parse(source).model
	while model.s.minute<8: model.tick()
	var receiving: Dictionary=model.s.supply.receiving
	assert(receiving.yard_truck.phase=="Approaching" and receiving.dock.is_empty())
	assert(model.s.supply.incoming.size()==2 and model.s.supply.stock[1]==0)
	var saved=GhostVariants.restore_models(
		JSON.parse_string(JSON.stringify({"plan":model.s,"baseline":model.s})))
	assert(saved.has("plan"),str(saved.get("error","")))
	model=saved.plan
	receiving=model.s.supply.receiving
	while not model.Receiving.ready(receiving.dock,model.s.minute):
		assert(model.s.minute<40 and model.validate_state())
		model.tick()
	assert(receiving.yard_truck.phase=="At dock")
	assert(model.check_in_delivery(5,0).begins_with("Checked in"))
	assert(receiving.yard_truck.phase=="Departing" and model.validate_state())
	while receiving.has("yard_truck") and receiving.yard_truck.phase=="Departing":
		assert(model.s.minute<45)
		model.tick()
	assert(receiving.dock.is_empty())
	print("PASS: inbound carrier travels from gate, survives save, unloads after docking, and leaves before the next truck.")

func check_shared_gate() -> void:
	var case: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Training/two-loads-routed-receiving.json"))
	case.shipping.yard_gate=case.receiving.yard_gate.duplicate()
	var parsed=Scenario.parse(JSON.stringify(case))
	assert(parsed.has("model"),str(parsed))
	var model=parsed.model
	var inbound: Dictionary=model.s.supply.receiving
	var outbound: Dictionary=model.s.shipping
	var gate: Array=inbound.yard_gate

	model.s.minute=40
	inbound.yard_truck={"cell":gate.duplicate(),"phase":"Approaching"}
	Shipping.advance_yard_truck(model)
	assert(not outbound.has("yard_truck"),"Outbound carrier waits outside an occupied entry.")
	assert(not model.Receiving.approach_ready(model,inbound,model.s.supply.incoming))
	assert(inbound.yard_truck.cell!=gate)
	Shipping.advance_yard_truck(model)
	assert(outbound.has("yard_truck") and outbound.yard_truck.cell!=inbound.yard_truck.cell)

	parsed=Scenario.parse(JSON.stringify(case))
	model=parsed.model
	inbound=model.s.supply.receiving
	outbound=model.s.shipping
	model.s.minute=40
	outbound.yard_truck={"cell":gate.duplicate(),"phase":"Approaching","departure":55}
	assert(not model.Receiving.approach_ready(model,inbound,model.s.supply.incoming))
	assert(not inbound.has("yard_truck") and model.s.supply.incoming.size()==2)
	Shipping.advance_yard_truck(model)
	assert(outbound.yard_truck.cell!=gate)
	assert(not model.Receiving.approach_ready(model,inbound,model.s.supply.incoming))
	assert(inbound.has("yard_truck") and outbound.yard_truck.cell!=inbound.yard_truck.cell)
	assert(model.validate_state())
	print("PASS: inbound and outbound trucks wait outside a shared yard entry and enter without overlapping.")

func check_handling_profiles() -> void:
	var source=FileAccess.get_file_as_string("res://Training/two-loads-forklift-transfer.json")
	var draft: Dictionary=JSON.parse_string(source)
	var model=Scenario.parse(source).model
	assert(model.s.shipping.outbound_cart.kind=="Forklift")
	draft.shipping.outbound_cart.kind="Pallet jack"
	assert(Scenario.parse(JSON.stringify(draft)).error.contains("requires a pallet"))
	var crate: Dictionary=model.s.jobs[2].package
	assert(Shipping.fits_cart(draft.shipping,crate))
	var order: Dictionary=model.s.jobs[1]
	order.status="Ready to dispatch"
	order.packing_ready_at=50
	order.cell=[7,5]
	model.s.minute=50
	model.s.shipping.outbound_cart.turn_clearance_cm=155
	Shipping.advance(model)
	assert(not order.has("outbound_cart_progress"))
	model.s.shipping.outbound_cart.turn_clearance_cm=145
	Shipping.advance(model)
	assert(order.outbound_cart_empty)
	model.s.minute=51
	Shipping.advance(model)
	assert(model.s.shipping.has("cart_heading"))
	var restored=GhostVariants.restore_models(
		JSON.parse_string(JSON.stringify({"plan":model.s,"baseline":model.s})))
	assert(restored.has("plan"),str(restored.get("error","")))
	assert(restored.plan.s.shipping.cart_heading==model.s.shipping.cart_heading)
	var origin:=Vector2i(7,6)
	var destination:=Vector2i(8,7)
	var restrictions={Vector2i(7,7):true}
	assert(model.path_between(origin,destination,Vector2i(-1,-1),restrictions)==[[8,6],[8,7]])
	var detour: Array=Shipping.corner_route(model,origin,destination,Vector2i.RIGHT,restrictions)
	assert(detour.size()>2,"Inside corner must cause a detour.")
	print("PASS: pallet jack package requirements and forklift clearance affect dispatch movement.")

func check_mixed_fleet() -> void:
	var source=FileAccess.get_file_as_string("res://Training/two-loads-mixed-fleet.json")
	var model=Scenario.parse(source).model
	model.s.minute=50
	for id in [1,2]:
		var order: Dictionary=model.s.jobs[id]
		order.status="Ready to dispatch"
		order.packing_ready_at=50
		order.cell=[7,id+5]
	Shipping.advance(model)
	assert(model.s.jobs[1].outbound_unit==0 and model.s.jobs[2].outbound_unit==1)
	assert(Shipping.valid_state(model.s,220))
	var duplicate=model.copy_model()
	duplicate.s.jobs[1].outbound_unit=1
	assert(not Shipping.valid_state(duplicate.s,220))
	var restored=GhostVariants.restore_models(
		JSON.parse_string(JSON.stringify({"plan":model.s,"baseline":model.s})))
	assert(restored.has("plan"),str(restored.get("error","")))
	model=restored.plan
	for minute in range(51,58):
		model.s.minute=minute
		Shipping.advance(model)
		var positions: Array=model.s.shipping.fleet_positions
		var occupied: Vector2i=model.cell_vec(positions[0].cart_cell)
		assert(occupied==model.dispatch_cell() or positions[0].cart_cell!=positions[1].cart_cell)
	assert(model.s.shipping.fleet_positions[0].cart_cell!=model.s.shipping.fleet_positions[1].cart_cell)
	print("PASS: mixed fleet concurrently reserves light and heavy orders, restores and moves independently.")
	check_fleet_traffic()

func check_fleet_traffic() -> void:
	var source=FileAccess.get_file_as_string("res://Training/two-loads-mixed-fleet.json")
	var model=Scenario.parse(source).model
	model.s.minute=50
	var state: Dictionary=model.s.shipping
	state.fleet_positions[0].cart_cell=[8,5]
	state.fleet_positions[1].cart_cell=[10,5]
	var job: Dictionary=model.s.jobs[2]
	job.status="Ready to dispatch"
	job.packing_ready_at=50
	job.cell=[8,5]
	Shipping.advance(model)
	assert(not job.has("outbound_unit"),"Loader must wait if another unit occupies the pickup tile.")
	state.fleet_positions[0].cart_cell=[10,5]
	Shipping.advance(model)
	assert(job.outbound_unit==1 and job.outbound_cart_empty)
	print("PASS: occupied pickup tile blocks fleet custody until the other unit clears it.")

func check_equipment_crew() -> void:
	var source=FileAccess.get_file_as_string("res://Training/two-loads-staffed-fleet.json")
	var model=Scenario.parse(source).model
	model.s.minute=50
	var order: Dictionary=model.s.jobs[2]
	order.status="Ready to dispatch"
	order.packing_ready_at=50
	order.cell=[8,5]
	Shipping.advance(model)
	assert(order.outbound_unit==1)
	var position: Dictionary=model.s.shipping.fleet_positions[1]
	var departure: Array=position.cart_cell.duplicate()
	model.s.minute=51
	Shipping.advance(model)
	var worker: Dictionary=model.s.workers[position.operator]
	assert(worker.task=="Equipment duty" and not model.available_for_assignment(worker,1))
	assert(position.cart_cell==departure)
	assert(Shipping.valid_state(model.s,220),str({"operator_valid":Shipping.valid_operators(model.s),"position":position,"worker":worker,"order":order}))
	var copy=GhostVariants.restore_models(
		JSON.parse_string(JSON.stringify({"plan":model.s,"baseline":model.s})))
	assert(copy.has("plan"),str(copy.get("error","")))
	worker.incident_absences=[[52,65]]
	model.s.minute=52
	Shipping.advance(model)
	assert(worker.task!="Equipment duty" and position.cart_cell==departure)
	for minute in range(53,85):
		model.s.minute=minute
		Shipping.advance(model)
		assert(Shipping.valid_state(model.s,220))
		if order.has("packed_at"): break
	assert(order.has("packed_at") and not position.has("operator"))
	print("PASS: qualified operator walks, holds exclusive labor, pauses on absence, restores and releases after staging.")
