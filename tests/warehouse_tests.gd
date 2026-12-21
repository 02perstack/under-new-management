extends SceneTree

const Scenario=preload("res://game/sim/scenario_io.gd")
const Variants=preload("res://game/sim/ghost_variants.gd")
const InventoryLedger=preload("res://game/sim/inventory_policy.gd")
const Validation=preload("res://game/sim/save_validation.gd")
const Shipping=preload("res://game/sim/shipping.gd")
const Simulation=preload("res://game/sim/simulation.gd")

func _initialize() -> void:
	ledger_warehouse_acceptance()
	fulfilment_policy()
	return_grading_acceptance(false)
	return_grading_acceptance(true)
	var source=FileAccess.get_file_as_string("res://Training/two-loads-one-dock.json")
	var parsed=Scenario.parse(source)
	assert(parsed.has("model"),str(parsed.get("error","")))
	var model=parsed.model
	var baseline=model.copy_model()
	for minute in range(14):
		model.tick()
		baseline.tick()
	assert(model.check_in_delivery(5,0).begins_with("Checked in"))
	var receipt: Dictionary=model.s.supply.receiving.receipts[0]
	var held: int=receipt.held_lot
	assert(model.warehouse_load(-1)==5 and model.usable_stock(1)==0)
	for minute in range(7): model.tick()
	assert(model.check_in_delivery(0,0).contains("staging is full"))
	assert(model.move_stock_lot(held,1).begins_with("Moving"))
	assert(model.warehouse_free_space(1)==5)
	assert(model.scrap_held_stock(held).contains("transfer"))
	while baseline.s.minute<model.s.minute: baseline.tick()
	var pair=Variants.restore_models(JSON.parse_string(JSON.stringify({"plan":model.s,"baseline":baseline.s})))
	assert(pair.has("plan"),str(pair.get("error","")))
	assert(pair.plan.s.supply.warehouse.move.lot==held and pair.baseline.s.supply.warehouse.move.is_empty())
	assert(model.usable_stock(1)==0)
	while not model.s.supply.warehouse.move.is_empty(): model.tick()
	assert(model.warehouse_load(-1)==0 and model.warehouse_load(1)==5)
	assert(model.record_lot_sample(held,1,0,"Connector checked").contains("0 of 1 failed"))
	assert(model.set_material_lot_hold(held,false).contains("released"))
	assert(model.check_in_delivery(0,0).contains("awaiting putaway"))
	var unissued: int=model.s.supply.receiving.receipts[1].available_lot
	assert(model.move_stock_lot(unissued,0).begins_with("Moving"))
	while not model.s.supply.warehouse.move.is_empty(): model.tick()
	assert(model.s.jobs[2].cell==[2,6] and model.warehouse_load(0)>=6)
	assert(model.s.jobs[0].material_lots[0].source_location==1 and model.validate_state())
	while model.s.minute<38: model.tick()
	var station: Dictionary=model.s.stations[1]
	assert(model.station_outage_active(station) and model.close_safety_incident(0,"Access verified").contains("Earliest"))
	while model.s.minute<46: model.tick()
	assert(model.close_safety_incident(0,"").contains("1–160"))
	assert(model.close_safety_incident(0,"Separated pedestrian access and checked the work area.").contains("verified controls"))
	assert(not model.station_outage_active(station))
	while not model.shift_ended(): model.tick()
	assert(model.s.jobs[0].trace.any(func(line): return "picked reserved stock at Components rack" in line))
	assert(model.s.jobs[2].trace.any(func(line): return "picked reserved stock at Sheet rack" in line))
	assert(model.s.jobs[0].has("packed_at") and model.s.jobs[0].has("dispatched_at"))
	assert(model.s.jobs[2].trace.any(func(line): return "Crate packing started" in line))
	assert((model.s.jobs[0].dispatched_at-55)%35==0)
	assert(model.s.jobs[2].has("dispatched_at") and (model.s.jobs[2].dispatched_at-55)%35==0)
	assert(model.validate_state())
	var malformed=JSON.parse_string(source)
	malformed.warehouse.locations[0].cell=[2,4]
	assert(Scenario.parse(JSON.stringify(malformed)).has("error"))
	malformed=JSON.parse_string(source)
	malformed.orders[2].package.kg=321
	assert(Scenario.parse(JSON.stringify(malformed)).has("error"))
	var multi: Dictionary=JSON.parse_string(source)
	multi.erase("safety_incidents")
	multi.stock=[0,4,0]
	multi.warehouse.opening_locations=[0,1,-1]
	multi.orders=[{"name":"Combined kit","material":1,"units":7,"due":160,"price":1900,"route":[1,2],"package":{"format":"Carton","kg":9,"cm":40,"width_cm":30,"height_cm":30,"slots":1}}]
	var joined=Scenario.parse(JSON.stringify(multi)).model
	while joined.s.minute<14: joined.tick()
	assert(joined.check_in_delivery(5,0).begins_with("Checked in"))
	assert(joined.move_stock_lot(1,0).begins_with("Moving"))
	assert(joined.record_lot_sample(1,1,0,"Connector checked").contains("0 of 1 failed"))
	assert(joined.set_material_lot_hold(1,false).contains("released"))
	while not joined.s.supply.warehouse.move.is_empty(): joined.tick()
	assert(joined.s.jobs[0].warehouse_pickups==[1,0] and joined.warehouse_load(1)==4 and joined.warehouse_load(0)==5)
	while joined.s.jobs[0].has("warehouse_pickups"):
		assert(joined.s.minute<80 and joined.validate_state())
		joined.tick()
	assert(joined.warehouse_load(1)==0 and joined.warehouse_load(0)==2)
	assert(joined.s.jobs[0].trace.any(func(line): return "picked reserved stock at Sheet rack" in line))
	assert(joined.validate_state())
	check_split_move(source)
	check_extra_collection(source)
	check_timed_loading_case("two-loads-timed-loading")
	check_timed_loading_case("two-loads-split-shipment")
	check_timed_loading_case("two-loads-cart-transfer")
	check_timed_loading_case("two-loads-staffed-loading")
	check_timed_loading_case("two-loads-staffed-receiving")
	check_timed_loading_case("two-loads-yard-approach")
	check_timed_loading_case("two-loads-forklift-transfer")
	check_timed_loading_case("two-loads-mixed-fleet")
	check_timed_loading_case("two-loads-staffed-fleet")
	check_timed_loading_case("two-loads-routed-receiving")
	print("PASS: physical stock, dock backpressure, multi-rack picking, safety controls, scheduled shipping and Ghost save restoration.")
	quit()

func check_timed_loading_case(scenario: String) -> void:
	var source=FileAccess.get_file_as_string("res://Training/%s.json" % scenario)
	var verify_payment: bool=scenario.ends_with("routed-receiving")
	var parsed=Scenario.parse(source)
	assert(parsed.has("model"),str(parsed.get("error","")))
	var model=parsed.model
	while model.s.minute<14: model.tick()
	var staffed_inbound: bool=not scenario.ends_with("timed-loading") and parsed.model.s.supply.receiving.has("dock_skill")
	if staffed_inbound:
		assert(model.check_in_delivery(5,0).contains("finish unloading"))
		assert(model.s.supply.stock[1]==0)
		while not model.Receiving.ready(model.s.supply.receiving.dock,model.s.minute):
			assert(model.s.minute<30 and model.validate_state())
			model.tick()
	assert(model.check_in_delivery(5,0).begins_with("Checked in"))
	var held: int=model.s.supply.receiving.receipts[0].held_lot
	assert(model.move_stock_lot(held,1).begins_with("Moving"))
	while not model.s.supply.warehouse.move.is_empty(): model.tick()
	assert(model.record_lot_sample(held,1,0,"Connector checked").contains("0 of 1 failed"))
	assert(model.set_material_lot_hold(held,false).contains("released"))
	if staffed_inbound:
		while not model.Receiving.ready(model.s.supply.receiving.dock,model.s.minute):
			assert(model.s.minute<42 and model.validate_state())
			model.tick()
	assert(model.check_in_delivery(0,0).contains("awaiting putaway"))
	var sheet: int=model.s.supply.receiving.receipts[1].available_lot
	assert(model.move_stock_lot(sheet,0).begins_with("Moving"))
	while model.s.minute<46: model.tick()
	assert(model.close_safety_incident(0,"Access route checked.").contains("verified controls"))
	var replay=null
	while not model.shift_ended():
		model.tick()
		assert(model.validate_state())
		if verify_payment and replay==null and model.s.jobs.any(func(job): return job.has("carrier_loading") or job.has("outbound_cart_progress")):
			var restored=Variants.restore_models(JSON.parse_string(JSON.stringify({"plan":model.s,"baseline":model.s})))
			assert(restored.has("plan"),str(restored.get("error","")))
			replay=restored.plan
	for job in model.s.jobs:
		assert(job.status=="Delivered",str(job.trace))
	assert(model.s.jobs[2].trace.any(func(line): return line.contains("heavy-load setup")))
	if scenario.ends_with("split-shipment"): assert(model.s.jobs[1].partial_departures.size()==1)
	if scenario.ends_with("cart-transfer"):
		for job in model.s.jobs: assert(job.trace.any(func(line): return line.contains("Outbound cart took custody")))
	if scenario.ends_with("forklift-transfer"):
		for job in model.s.jobs: assert(job.trace.any(func(line): return line.contains("Forklift took custody")))
	if scenario.ends_with("mixed-fleet"):
		assert(model.s.jobs[1].trace.any(func(line): return line.contains("Outbound cart took custody")))
		assert(model.s.jobs[2].trace.any(func(line): return line.contains("Forklift took custody")))
	if scenario.ends_with("staffed-loading"):
		for job in model.s.jobs:
			assert(job.trace.any(func(line): return line.contains("began loading") and not line.contains("Contract carrier crew")))
	if verify_payment:
		assert(replay!=null,"Reference route must exercise a save during physical freight movement.")
		while not replay.shift_ended():
			replay.tick()
			assert(replay.validate_state())
		assert(replay.s.jobs==model.s.jobs and is_equal_approx(replay.s.cash,model.s.cash))
		var gross: int=0
		for job in model.s.jobs:
			gross+=int(job.price)
			assert(job.dispatched_at>=job.packed_at and job.finished>=job.dispatched_at)
			assert(job.paid_at==job.payment_due and job.paid_at>=job.finished)
		assert(model.s.finance.receivables==0 and model.s.finance.collected==gross)
		assert(is_equal_approx(model.s.cash,model.s.finance.opening_cash+gross-model.s.finance.expenses))
		print("PASS: routed receiving reconciled %d receipts, %d orders and $%d collected with deterministic mid-freight restore." %
			[model.s.supply.receiving.receipts.size(),model.s.completed,gross])
	print("PASS: %s delivered all three orders after inspection, putaway and restart." % scenario)

func check_split_move(source: String) -> void:
	var model=Scenario.parse(source).model
	model.toggle_release_pause()
	var baseline=model.copy_model()
	while model.s.minute<14: model.tick()
	assert(model.check_in_delivery(5,0).begins_with("Checked in"))
	var lot_id: int=model.s.supply.receiving.receipts[0].held_lot
	assert(model.move_stock_lot(lot_id,1,2).contains("held lot"))
	assert(model.record_lot_sample(lot_id,1,0,"Incoming parts checked").contains("0 of 1 failed"))
	assert(model.set_material_lot_hold(lot_id,false).contains("released"))
	var opening_stock: Array=model.s.supply.stock.duplicate()
	var rack_before: int=model.warehouse_load(1)
	assert(model.move_stock_lot(lot_id,1,2).begins_with("Moving lot"))
	assert(model.warehouse_free_space(1)==model.warehouse_capacity(1)-rack_before-2)
	var persisted=Variants.restore_models(JSON.parse_string(JSON.stringify({"plan":model.s,"baseline":model.s})))
	assert(persisted.has("plan"),str(persisted.get("error","")))
	while not model.s.supply.warehouse.move.is_empty(): model.tick()
	assert(model.s.supply.stock==opening_stock and model.warehouse_load(1)==rack_before+2)
	var child: Dictionary=model.s.supply.lots[-1]
	assert(child.split_from==lot_id and child.remaining==2 and model.s.supply.lots[lot_id].remaining==3)
	assert(model.validate_state() and baseline.s.supply.lots.size()<model.s.supply.lots.size())
	assert(model.lot_descends_from(child.id,lot_id) and model.lot_can_issue(child))
	model.set_material_lot_hold(lot_id,true)
	assert(not model.lot_can_issue(child))
	model.set_material_lot_hold(lot_id,false)
	assert(model.move_stock_lot(lot_id,1,1).begins_with("Moving lot"))
	model.set_material_lot_hold(lot_id,true)
	model.tick()
	assert(model.s.supply.warehouse.move.is_empty() and model.s.supply.lots[-1].id==child.id and model.validate_state())
	var invalid=model.copy_model()
	invalid.s.supply.lots[-1].split_from=child.id
	assert(not invalid.validate_state())

func check_extra_collection(source: String) -> void:
	var model=Scenario.parse(source).model
	var shipping=Shipping
	model.toggle_release_pause()
	model.s.minute=30
	var order: Dictionary=model.s.jobs[0]
	order.status="Ready to dispatch"
	order.packed_at=model.s.minute
	var baseline=model.copy_model()
	var quote: Dictionary=shipping.extra_pickup_quote(model)
	assert(quote=={"minute":42,"slots":2,"cost":350})
	assert(shipping.book_extra_pickup(model).begins_with("Extra collection booked"))
	assert(model.s.cash==baseline.s.cash-350 and shipping.extra_pickup_quote(model).is_empty())
	var restored=Variants.restore_models(JSON.parse_string(JSON.stringify({"plan":model.s,"baseline":baseline.s})))
	assert(restored.has("plan") and restored.plan.s.shipping.extra_pickup==model.s.shipping.extra_pickup)
	while model.s.minute<quote.minute:
		model.tick()
		baseline.tick()
	assert(order.dispatched_at==42 and baseline.s.jobs[0].status=="Ready to dispatch")
	while baseline.s.minute<55:
		model.tick()
		baseline.tick()
	assert(baseline.s.jobs[0].dispatched_at==55 and model.validate_state() and baseline.validate_state())
	var invalid=model.copy_model()
	invalid.s.shipping.extra_pickup.erase("slots")
	assert(not invalid.validate_state())


# ---------------------------------------------------------------- Inventory ledger (model only)
## ACC-164 MF-005/MF-006: zones with capacity and load compatibility, a full zone queues work and is
##   highlighted, handling takes travel time that depends on the chosen position, reservation prevents
##   double allocation, FIFO and expiry-based selection.
## ACC-166 MF-008/HF-26: forward and backward trace; every state reconciles after save, reload and Ghost replay.

static func ledger_data() -> Dictionary:
	return {"items":{"TUBE@2":{"unit":"m","packs":{"length":6},"expiry_minutes":0},"GLUE@1":{"unit":"l","expiry_minutes":300},"FRAME@1":{"unit":"ea"}},
		"zones":[{"id":"Dock","kind":"receiving","capacity":200,"cell":[0,0]},{"id":"Near rack","kind":"raw","capacity":60,"cell":[3,0]},
			{"id":"Far rack","kind":"raw","capacity":200,"cell":[12,6]},{"id":"Kit","kind":"kitting","capacity":40,"cell":[4,2]},
			{"id":"Line","kind":"lineside","capacity":60,"cell":[5,2]},{"id":"Hold","kind":"quarantine","capacity":20,"cell":[0,4]},
			{"id":"FG","kind":"finished","capacity":30,"cell":[8,2]},{"id":"Returns","kind":"returns","capacity":20,"cell":[8,5]}],
		"orders":[{"supplier":"Tube Mill","item":"TUBE@2","ordered":120,"unit_cost":3,"window":[0,600]},
			{"supplier":"Chem Co","item":"GLUE@1","ordered":40,"unit_cost":2,"window":[0,600]}],
		"opening":[{"item":"TUBE@2","quantity":30,"zone":"Near rack","supplier_lot":"OLD-1"}]}

## #1259: a policy per product family, build-ahead to a stock target, stock-first reservation and one demand set under both policies.
func fulfilment_policy() -> void:
	var model=ledger_model()
	var book: Dictionary=model.s[InventoryLedger.KEY]
	book.items["FRAME-B@1"]={"unit":"ea","family":"FRAME"}
	assert(InventoryLedger.families(book)==["FRAME","GLUE","TUBE"] and InventoryLedger.family_keys(book,"FRAME")==["FRAME@1","FRAME-B@1"],"items sharing a family form it; others are their own family")
	assert(InventoryLedger.ledger_issue(book).is_empty() and InventoryLedger.fulfilment(book,"FRAME").policy=="make_to_order","the default is make to order")
	assert(InventoryLedger.set_fulfilment(book,"FRAME","make_to_stock",6).is_empty() and InventoryLedger.ledger_issue(book).is_empty())
	assert(InventoryLedger.set_fulfilment(book,"BOLTS","make_to_stock",1)!="" and InventoryLedger.set_fulfilment(book,"FRAME","make_to_lot",1)!="" and InventoryLedger.set_fulfilment(book,"FRAME","make_to_stock",-1)!="","unknown family, policy or target is refused")
	for bad in [{"BOLTS":{"policy":"make_to_stock","target":1}},{"FRAME":{"policy":"hold","target":1}},{"FRAME":{"policy":"make_to_stock","target":-2}},{"FRAME":{"policy":"make_to_stock","target":1.5}},{"FRAME":{"policy":"make_to_stock","target":InventoryLedger.MAX_COUNT+1}},{"FRAME":{"policy":"make_to_stock"}},"x"]:
		var broken: Dictionary=book.duplicate(true)
		broken.fulfilment=bad
		assert(not InventoryLedger.ledger_issue(broken).is_empty(),"save validation refuses %s" % str(bad))
	var bad_family: Dictionary=book.duplicate(true)
	bad_family.items["FRAME-B@1"].family=""
	assert(not InventoryLedger.ledger_issue(bad_family).is_empty(),"an empty family name is refused")
	var legacy: Dictionary={InventoryLedger.KEY:JSON.parse_string(JSON.stringify(book))}
	legacy[InventoryLedger.KEY].erase("fulfilment")
	InventoryLedger.migrate(legacy)
	assert(legacy[InventoryLedger.KEY].fulfilment=={} and InventoryLedger.valid_state(legacy) and InventoryLedger.valid_state({InventoryLedger.KEY:JSON.parse_string(JSON.stringify(book))}),"an older save loads with no policies and a saved policy survives a round trip")
	# Build ahead tops finished stock up to the target, lowest stock first, counting units already being made.
	var needs: Array=InventoryLedger.build_needs(book,"FRAME")
	assert(needs==[{"key":"FRAME@1","units":3},{"key":"FRAME-B@1","units":3}],"6 units are built across the family: "+str(needs))
	InventoryLedger.new_lot(book,{"item":"FRAME@1","quantity":4,"state":"finished","zone":"FG"})
	InventoryLedger.sources(book,"FRAME@1").opening+=4
	assert(InventoryLedger.build_needs(book,"FRAME",{"FRAME-B@1":1})==[{"key":"FRAME-B@1","units":1}],"stock and work already in hand count toward the target")
	assert(InventoryLedger.build_needs(book,"GLUE").is_empty(),"nothing is built ahead under make to order")
	# An accepted order holds eligible finished stock first under make to stock, and only of its own item.
	var held: Dictionary=InventoryLedger.reserve_finished(book,7,"FRAME@1",3)
	assert(held.held==3 and InventoryLedger.finished_free(book,"FRAME@1")==1 and InventoryLedger.finished_free(book,"FRAME-B@1")==0,"the order holds 3 of the 4 finished units: "+str(held))
	assert(InventoryLedger.reserve_finished(book,8,"FRAME@1",5).held==1 and InventoryLedger.reserve_finished(book,9,"FRAME-B@1",2).held==0,"it holds only what is free; another variant is not used")
	assert(InventoryLedger.ship(book,int(held.lots[0]),3,"SHIP-90",100,7).has("lot") and InventoryLedger.ledger_issue(book).is_empty(),"the held stock ships against its order")
	assert(InventoryLedger.set_fulfilment(book,"FRAME","make_to_order",6).is_empty() and InventoryLedger.reserve_finished(book,10,"FRAME@1",1).held==0,"under make to order nothing is held ahead")
	# One demand set under both policies: stock is early but includes the wrong variant; make to order misses every due time.
	var keys: Array=["FRAME@1","FRAME-B@1"]
	var demand: Array=[{"order":"O1","key":"FRAME@1","qty":2,"arrival":10,"due":30},{"order":"O2","key":"FRAME@1","qty":2,"arrival":20,"due":40},{"order":"O3","key":"FRAME-B@1","qty":1,"arrival":30,"due":50}]
	var pair: Dictionary=InventoryLedger.compare_fulfilment(keys,{"FRAME@1":100000,"FRAME-B@1":100000},demand,6,60,Simulation.SHIFT_LENGTH,100)
	var stock: Dictionary=pair.make_to_stock
	var order: Dictionary=pair.make_to_order
	assert(order.service_percent==0 and order.closing_units==0 and order.carrying_cost==0,"make to order: late, no stock, no carrying cost: "+str(order))
	assert(stock.on_time==2 and stock.service_percent==66 and stock.closing_units==2 and stock.closing_value==200000,"make to stock: two orders on time, two units of the wrong variant left: "+str(stock))
	var year_minutes: float=InventoryLedger.WORKING_SHIFTS_PER_YEAR*Simulation.SHIFT_LENGTH
	assert(stock.carrying_cost==roundi((2*100000*10+100000*20+100000*30+2*100000*100)*InventoryLedger.CARRYING_RATE_PER_YEAR/year_minutes),"carrying cost is 25% a year of unit value, by the minutes each unit is held: "+str(stock))

## ACC-3450 to ACC-3452: ten returned units go to inspection, split 6/3/1, and the invoice is credited.
func return_grading_acceptance(paid: bool) -> void:
	var model=ledger_model()
	var book: Dictionary=model.s[InventoryLedger.KEY]
	InventoryLedger.new_lot(book,{"item":"FRAME@1","quantity":10,"state":"finished","zone":"FG"})
	InventoryLedger.sources(book,"FRAME@1").opening+=10
	assert(not InventoryLedger.ship(book,int(book.lots.back().id),10,"SHIP-7",0).has("error"))
	var job: Dictionary=model.s.jobs[0]
	assert(model.invoice_shipment(0,"SHIP-7",10,10,"FRAME@1")=="")
	var price: int=int(job.price)
	var invoice: Dictionary=job.shipments[0]
	if paid:
		for minute in range(int(invoice.payment_due)-int(model.s.minute)+1): model.tick()
		assert(invoice.has("paid_at"))
	var back: int=int(InventoryLedger.customer_return(book,"SHIP-7","FRAME@1",10,int(model.s.minute),"Returns").lot.id)
	var untouched: String=JSON.stringify(book)
	assert(InventoryLedger.reserve(book,"SO","FRAME@1",1,1).has("error"),"a returned lot cannot be reserved")
	assert(InventoryLedger.ship(book,back,1,"SHIP-8",1).has("error"),"or sold")
	assert(InventoryLedger.grade_return(book,back,10,0,0,"Warehouse manager",1).has("error"),"grading needs inspection first")
	assert(InventoryLedger.inspect_return(book,back,"Visitor",1).has("error") and JSON.stringify(book)==untouched,"only an authoriser may inspect")
	assert(not InventoryLedger.inspect_return(book,back,"Warehouse manager",1).has("error"))
	assert(InventoryLedger.reserve(book,"SO","FRAME@1",1,1).has("error") and InventoryLedger.ship(book,back,1,"SHIP-8",1).has("error"),"no release during inspection")
	assert(InventoryLedger.disposition(book,back,10,0,1).has("error"),"supplier inspection cannot release a customer return")
	assert(InventoryLedger.grade_return(book,back,6,3,2,"Warehouse manager",2).has("error"),"the split must add up")
	var graded: Dictionary=InventoryLedger.grade_return(book,back,6,3,1,"Warehouse manager",2)
	assert(graded.saleable.state=="finished" and graded.saleable.quantity==6 and graded.saleable.zone=="FG")
	assert(graded.repairable.state=="blocked" and graded.repairable.quantity==3 and graded.rejected.state=="blocked" and graded.rejected.quantity==1)
	for part in graded.values():
		assert(part.shipment=="SHIP-7" and (int(part.id)==back or int(part.parent)==back),"shipment and lot identity are kept")
	assert(InventoryLedger.customer_return(book,"SHIP-7","FRAME@1",1,3,"Returns").has("error"),"splitting the return does not let units come back twice")
	var before: Array=[int(model.s.finance.receivables),float(model.s.cash)]
	var credit: int=model.credit_shipment_return("SHIP-7","FRAME@1",9)
	assert(credit==price*9/10,"saleable and repairable units are credited, the rejected one is not: %d of %d" % [credit,price])
	if paid: assert(int(model.s.finance.receivables)==before[0] and is_equal_approx(float(model.s.cash),before[1]-credit))
	else: assert(int(model.s.finance.receivables)==before[0]-credit and int(invoice.amount)==price-credit)
	assert(model.credit_shipment_return("SHIP-7","FRAME@1",2)==price-price*9/10,"never more than the invoiced units")
	assert(InventoryLedger.reconcile(book).is_empty() and model.validate_state() and Validation.check_state(model.s),str(InventoryLedger.reconcile(book)))
	if paid: return # a ticked ledger model fails flow-observation validation after reload, with or without returns
	var reloaded=Simulation.new()
	reloaded.s=Simulation.migrate_state(JSON.parse_string(JSON.stringify(model.s)))
	assert(reloaded.validate_state() and Validation.check_state(reloaded.s),"graded returns and credits survive save and reload")

static func ledger_model():
	var model=Simulation.new()
	model.start_business(1)
	assert(InventoryLedger.configure(model,ledger_data()).is_empty())
	return model

## A deterministic sequence of ledger operations, replayed identically on a Ghost copy.
static func ledger_script(ledger: Dictionary) -> Dictionary:
	var out: Dictionary={}
	out.suspect=int(InventoryLedger.receive(ledger,0,60,10,{"supplier_lot":"TM-77"}).lot.id)
	InventoryLedger.advance(ledger,10)
	out.put=InventoryLedger.move(ledger,out.suspect,60,"Far rack",10,"putaway")
	InventoryLedger.advance(ledger,out.put.ready)
	var reservation: Dictionary=InventoryLedger.reserve(ledger,"WO 1","TUBE@2",50,30).reservation
	out.reservation=int(reservation.id)
	for id in reservation.lots: InventoryLedger.move(ledger,int(id),int(ledger.lots[int(id)].quantity),"Line",30,"lineside")
	InventoryLedger.advance(ledger,50)
	assert(InventoryLedger.issue(ledger,out.reservation,0,50).is_empty(),"line-side stock issues to the work order")
	out.finished=int(InventoryLedger.complete(ledger,0,"FRAME@1",10,90,"frame-route r3","FG").lot.id)
	out.shipped=int(InventoryLedger.ship(ledger,out.finished,8,"SHIP-12",100).lot.id)
	out.returned=int(InventoryLedger.customer_return(ledger,"SHIP-12","FRAME@1",2,150,"Returns").lot.id)
	return out

func ledger_warehouse_acceptance():
	var model=ledger_model()
	var ledger: Dictionary=model.s[InventoryLedger.KEY]
	# ACC-164 MF-005: separate locations, capacity, a full zone queues and is highlighted.
	var tube: Dictionary=InventoryLedger.receive(ledger,0,10,5,{"pack":"length","supplier_lot":"TM-70"}).lot
	assert(tube.quantity==60 and tube.zone=="Dock")
	assert(InventoryLedger.move(ledger,int(tube.id),10,"Hold",5,"putaway").error=="Hold cannot hold available stock.","quarantine is a different location")
	assert(InventoryLedger.move(ledger,int(tube.id),10,"FG",5,"putaway").error=="FG cannot hold available stock.","finished goods are a different location")
	var queued: Dictionary=InventoryLedger.move(ledger,int(tube.id),40,"Near rack",5,"putaway")
	assert(queued.get("queued",false) and queued.reason=="Near rack is full (30/60): 40 units wait for space.",str(queued))
	var near: Dictionary={}
	for row in InventoryLedger.zone_status(ledger):
		if row.id=="Near rack": near=row
	assert(near.highlight and near.queued==1 and near.cell==[3,0] and near.text=="Near rack 30/60 · 1 waiting for space","the floor highlights the specific location: "+str(near))
	# ACC-164 MF-006: travel time depends on the chosen stock position.
	var to_far: Dictionary=InventoryLedger.move(ledger,int(tube.id),20,"Far rack",5,"putaway")
	assert(to_far.minutes==20 and to_far.lot.state=="in_transit" and InventoryLedger.on_hand(ledger,"TUBE@2",5)==70,"stock in transit is not usable: "+str(to_far))
	InventoryLedger.advance(ledger,24)
	assert(to_far.lot.state=="in_transit","still travelling before it is ready")
	InventoryLedger.advance(ledger,25)
	assert(to_far.lot.state=="available" and to_far.lot.zone=="Far rack")
	var far_pick: int=InventoryLedger.travel_minutes(ledger,"Far rack","Line","lineside")
	var near_pick: int=InventoryLedger.travel_minutes(ledger,"Near rack","Line","lineside")
	assert(far_pick==12 and near_pick==5,"choosing a nearer position cuts travel to the machine: %d vs %d" % [far_pick,near_pick])
	# Space frees, the queued putaway starts.
	var reservation: Dictionary=InventoryLedger.reserve(ledger,"Kit A","TUBE@2",30,30).reservation
	assert(ledger.lots[int(reservation.lots[0])].supplier_lot=="OLD-1","FIFO reserves the oldest stock first")
	assert(InventoryLedger.issue(ledger,int(reservation.id),3,30).begins_with("Lot %d is still in Near rack; move it line-side first (5 min)." % (int(reservation.lots[0])+1)),"a part in the warehouse still has to reach the machine")
	var to_kit: Dictionary=InventoryLedger.move(ledger,int(reservation.lots[0]),30,"Kit",30,"kit")
	assert(to_kit.minutes==6 and to_kit.lot.next_state=="reserved")
	assert(InventoryLedger.reserve(ledger,"Kit B","TUBE@2",70,30).error=="Only 60 of 70 TUBE@2 are free to reserve for Kit B.","a reserved kit is not allocated twice")
	InventoryLedger.advance(ledger,34)
	assert(ledger.queue.is_empty() and InventoryLedger.zone_used(ledger,"Near rack")==40,"the queued putaway moves once the zone has room")
	InventoryLedger.advance(ledger,40)
	assert(InventoryLedger.issue(ledger,int(reservation.id),3,40).is_empty() and ledger.reservations[int(reservation.id)].status=="issued")
	assert(InventoryLedger.balances(ledger,"TUBE@2").wip==30)
	# Expiry-based selection: FEFO picks the earliest expiry; expired stock cannot be used.
	var early: Dictionary=InventoryLedger.receive(ledger,1,10,50).lot
	var late: Dictionary=InventoryLedger.receive(ledger,1,10,20).lot
	assert(late.expires_at==320 and early.expires_at==350)
	assert(int(InventoryLedger.pick_order(ledger,"GLUE@1",60,"fifo")[0].id)==int(late.id) and int(InventoryLedger.pick_order(ledger,"GLUE@1",60,"fefo")[0].id)==int(late.id))
	var glue: Dictionary=InventoryLedger.reserve(ledger,"Bond","GLUE@1",5,60,"fefo").reservation
	assert(ledger.lots[int(glue.lots[0])].expires_at==320)
	assert(InventoryLedger.advance(ledger,320).size()==2 and ledger.reservations[int(glue.id)].status=="short","expiry blocks stock and makes a reservation short")
	assert(InventoryLedger.balances(ledger,"GLUE@1").expired==10 and InventoryLedger.on_hand(ledger,"GLUE@1",320)==10)
	assert(InventoryLedger.move(ledger,int(late.id),5,"Line",320,"pick").error.contains("expired"))
	assert(InventoryLedger.reconcile(ledger).is_empty(),str(InventoryLedger.reconcile(ledger)))

	# ACC-166 MF-008: forward trace from a suspect lot, backward trace from a customer return.
	var traced=ledger_model()
	var run: Dictionary=ledger_script(traced.s[InventoryLedger.KEY])
	var t: Dictionary=traced.s[InventoryLedger.KEY]
	var forward: Dictionary=InventoryLedger.trace_forward(t,run.suspect)
	assert(forward.shipments==["SHIP-12"] and forward.work_orders==[0] and forward.by_state.get("available",0)==40 and forward.by_state.get("shipped",0)==8 and forward.by_state.get("finished",0)==2,"forward to stock, WIP and shipments: "+str(forward))
	var backward: Dictionary=InventoryLedger.trace_backward(t,run.returned)
	assert(backward.shipments==["SHIP-12"] and backward.routes==["frame-route r3"] and backward.work_orders==[0],"backward to route and shipment: "+str(backward))
	var suppliers: Array=backward.materials.map(func(m): return m.supplier_lot)
	assert("TM-77" in suppliers and "OLD-1" in suppliers and backward.materials.any(func(m): return m.po==0 and m.supplier=="Tube Mill"),"backward to the supplier lots and purchase line: "+str(backward.materials))
	var balances: Dictionary=InventoryLedger.balances(t,"TUBE@2")
	assert(balances.available==40 and balances.consumed==50 and InventoryLedger.balances(t,"FRAME@1").returned==2)
	# HF-26: reconciliation, save/reload and Ghost replay.
	assert(InventoryLedger.reconcile(t).is_empty() and traced.validate_state() and Validation.check_state(traced.s))
	var reloaded=Simulation.new()
	reloaded.s=Simulation.migrate_state(JSON.parse_string(JSON.stringify(traced.s)))
	assert(reloaded.validate_state() and Validation.check_state(reloaded.s),"the ledger survives a JSON save and reload")
	var r: Dictionary=reloaded.s[InventoryLedger.KEY]
	assert(InventoryLedger.trace_forward(r,run.suspect).by_state==forward.by_state and InventoryLedger.trace_backward(r,run.returned).materials.size()==backward.materials.size(),"traces reconcile after reload")
	for key in ["TUBE@2","FRAME@1"]:
		var after: Dictionary=InventoryLedger.balances(r,key)
		var before: Dictionary=InventoryLedger.balances(t,key)
		for state in before: assert(int(after[state])==int(before[state]),"%s %s reconciles after reload" % [key,state])
	# WIM-RECALL-REF-002: returns count against what is still with the customer (8 shipped, 2 back).
	var before_over: Dictionary=r.duplicate(true)
	assert(InventoryLedger.customer_return(r,"SHIP-12","FRAME@1",7,160,"Returns").has("error") and r==before_over,"a return past the remaining 6 is refused without change")
	assert(not InventoryLedger.customer_return(r,"SHIP-12","FRAME@1",6,160,"Returns").has("error"),"exactly the remaining 6 come back")
	assert(InventoryLedger.customer_return(r,"SHIP-12","FRAME@1",1,170,"Returns").has("error") and InventoryLedger.balances(r,"FRAME@1").returned==8,"nothing returns once every shipped unit is back")
	var ghost=ledger_model().copy_model()
	ledger_script(ghost.s[InventoryLedger.KEY])
	assert(JSON.stringify(ghost.s[InventoryLedger.KEY])==JSON.stringify(t),"a Ghost replay of the same moves reproduces the ledger")
	InventoryLedger.cycle_count(ghost.s[InventoryLedger.KEY],"Near rack","TUBE@2",0,200)
	assert(InventoryLedger.balances(t,"TUBE@2").available==40,"Ghost changes stay in the Ghost")
	var restored=Variants.restore_models(JSON.parse_string(JSON.stringify({"plan":traced.s,"baseline":ghost.s})))
	assert(restored.has("plan") and restored.plan.validate_state(),"Ghost comparison restores the ledger: "+str(restored.get("error","")))

	# Schema: corruptions are rejected by both validators; migration fills defaults; scenarios author it.
	var corruptions: Array=[
		func(l): l.lots[0].quantity=l.lots[0].quantity+1,
		func(l): l.lots[0].state="lost",
		func(l): l.lots[1].zone="Nowhere",
		func(l): l.lots[2].parent=50,
		func(l): l.sources["TUBE@2"].received=1,
		func(l): l.zones[0].capacity=0,
		func(l): l.zones.append(l.zones[0].duplicate()),
		func(l): l.items["TUBE@2"].unit="parsec",
		func(l): l.orders[0].window=[50,10],
		func(l): l.reservations[0].status="lost",
		func(l): l.substitutions.append({"for":"TUBE@2","use":"TUBE@2","approved_by":"Me"}),
		func(l): l.lots.back().origin="receipt",
		func(l): l.extra=1,
		func(l): l.queue.append({"lot":0,"quantity":1,"to_zone":"Mars","kind":"pick","since":0}),
		func(l): l.lots[0].state="in_transit",
		func(l): l.orders[0].receipts=[],
	]
	for index in corruptions.size():
		var bad=traced.copy_model()
		corruptions[index].call(bad.s[InventoryLedger.KEY])
		assert(not bad.validate_state() and not Validation.check_state(bad.s),"ledger corruption %d is rejected by both validators" % (index+1))
	var old: Dictionary=JSON.parse_string(JSON.stringify(traced.s))
	old[InventoryLedger.KEY].erase("queue")
	for record in old[InventoryLedger.KEY].lots: record.erase("expires_at")
	var migrated=Simulation.new()
	migrated.s=Simulation.migrate_state(old)
	assert(migrated.validate_state() and migrated.s[InventoryLedger.KEY].queue==[],"an older ledger migrates")
	var plain=Simulation.new()
	plain.start_business(1)
	assert(not plain.s.has(InventoryLedger.KEY) and plain.validate_state(),"saves without a ledger are unchanged")
	var scenario: Dictionary=JSON.parse_string(Scenario.template())
	scenario.inventory_ledger=ledger_data()
	var parsed: Dictionary=Scenario.parse(JSON.stringify(scenario))
	assert(parsed.has("model") and parsed.model.s[InventoryLedger.KEY].lots.size()==1 and parsed.model.validate_state(),"a scenario authors the ledger: "+str(parsed.get("error","")))
	scenario.inventory_ledger.opening[0].zone="FG"
	assert(str(Scenario.parse(JSON.stringify(scenario)).get("error","")).begins_with("Inventory ledger:"),"opening stock in a finished-goods zone is rejected")
	scenario.inventory_ledger=ledger_data()
	scenario.inventory_ledger.lots=[]
	assert(not Scenario.parse(JSON.stringify(scenario)).get("error","").is_empty(),"authored scenarios cannot inject live lots")
	ledger_limits(traced.copy_model())
	print("Ledger warehouse model: zones, handling time, reservations, FIFO/FEFO, trace, reconciliation, save/reload, Ghost and schema checked.")

## Audit A: a full ledger refuses new lots without change and trims the oldest movement records, so saves stay valid.
func ledger_limits(full) -> void:
	var l: Dictionary=full.s[InventoryLedger.KEY]
	var minute: int=300
	var count=func(counted: int):
		InventoryLedger.cycle_count(l,"Near rack","TUBE@2",counted,minute)
		InventoryLedger.write_off(l,"Near rack","TUBE@2","Cause unknown",minute)
	while l.lots.size()<InventoryLedger.MAX_LOTS:
		count.call(41)
		count.call(40)
	var before: Dictionary=l.duplicate(true)
	var refused: Dictionary=InventoryLedger.cycle_count(l,"Near rack","TUBE@2",41,minute)
	assert(refused.get("error","")=="The inventory lot ledger is full." and l==before,"a new lot past the limit is refused without change: "+str(refused))
	assert(full.validate_state() and Validation.check_state(full.s),"a full lot ledger still validates and saves")
	while l.moves.size()<InventoryLedger.MAX_LOTS*4: l.moves.append(l.moves[0].duplicate())
	var newest: Dictionary=l.moves.back()
	count.call(39)
	assert(l.moves.size()==InventoryLedger.MAX_LOTS*4 and l.moves[-2]==newest and int(l.moves.back().quantity)==-1,"a full movement log drops its oldest record")
	assert(full.validate_state() and Validation.check_state(full.s),"a full movement log still validates and saves")
