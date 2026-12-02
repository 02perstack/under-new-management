extends SceneTree

const Scenario=preload("res://game/sim/scenario_io.gd")
const CASES=["fabrication-shop","electrical-reference","heavy-equipment-reference"]
var failed: int=0

func _initialize() -> void:
	for slug in CASES: verify_factory(slug)
	verify_factory("fabrication-shop",true)
	quit(1 if failed else 0)

func verify_factory(slug: String, received_stock: bool=false) -> void:
	var source=FileAccess.get_file_as_string("res://Training/"+slug+".json")
	if received_stock:
		var draft: Dictionary=JSON.parse_string(source)
		draft.stock=[0,0,0]
		draft.receiving={"dock_capacity":16,"unload_minutes":6,"shipments":[
			{"kind":0,"units":12,"arrival":8,"supplier":"Reference Metals","requires_inspection":true}]}
		draft.warehouse={"intake_capacity":16,"transfer_minutes":3,"locations":[
			{"name":"Stock rack","cell":[2,6],"capacity":16}],"opening_locations":[-1,-1,-1]}
		source=JSON.stringify(draft)
	var parsed=Scenario.parse(source)
	if parsed.has("error"):
		check(false,slug+": "+parsed.error)
		return
	var model=parsed.model
	var putaway=false
	var uses_receiving: bool=model.s.supply.has("receiving")
	while not model.shift_ended():
		model.tick()
		if not uses_receiving: continue
		var dock: Dictionary=model.s.supply.receiving.dock
		if not model.Receiving.ready(dock,model.s.minute): continue
		var inspection: bool=dock.requires_inspection
		check(model.check_in_delivery(dock.units if inspection else 0,0).begins_with("Checked in"),"Check in delivery")
		var receipt: Dictionary=model.s.supply.receiving.receipts.back()
		var lot: int=receipt.held_lot if inspection else receipt.available_lot
		if inspection:
			check(model.set_material_lot_hold(lot,false).begins_with("Record"),"Inspection gate")
			model.record_lot_sample(lot,2,0,"Incoming parts match the order and sample record")
			check(model.set_material_lot_hold(lot,false).contains("released"),"Release signed off")
		putaway=model.move_stock_lot(lot,0).begins_with("Moving")
	check((not uses_receiving or putaway) and model.validate_state(),"Stock entered a valid closing state")
	check(model.s.completed==3 and model.open_orders()==0,"All customer orders delivered")
	var delivered: Array=[]
	var receipts_traced: int=0
	for job in model.s.jobs:
		if job.has("component_for"): continue
		delivered.append([job.name,job.finished,job.get("paid_at",-1)])
		check(job.get("paid_at",-1)>=0 and job.paid_at>=job.finished,"%s paid after delivery" % job.name)
		check(job.get("packed_at",-1)>0 and job.get("dispatched_at",-1)>=job.packed_at and job.finished>=job.dispatched_at,
			"%s kept chronological outbound custody" % job.name)
		if uses_receiving:
			var receipt: Dictionary=model.s.supply.receiving.receipts[0]
			var received: Array=[receipt.held_lot,receipt.available_lot]
			var issued: Array=job.get("material_lots",[]).duplicate()
			for child in job.get("components",[]): issued.append_array(model.s.jobs[child].get("material_lots",[]))
			if issued.any(func(allocation): return allocation.id in received): receipts_traced+=1
	if uses_receiving:
		check(receipts_traced>0,"%s traced received stock to a delivered parent order" % slug)
		if received_stock: check(receipts_traced==3,"Every fabrication order used received stock")
	check(model.s.finance.collected==model.s.jobs.filter(func(job): return not job.has("component_for")).reduce(func(total,job): return total+job.price,0),"Payment reconciliation matches customer prices")
	check(model.s.finance.receivables==0 and is_equal_approx(model.s.cash,
		model.s.finance.opening_cash+model.s.finance.collected-model.s.finance.expenses),"Cash and receivables reconcile")
	if slug=="heavy-equipment-reference":
		var draft=JSON.parse_string(source)
		draft.orders[0].package.width_cm=161
		check(Scenario.parse(JSON.stringify(draft)).has("error"),"Carrier rejects a wide load even if payload is valid")
	print(slug," (received stock variant)" if received_stock else "",": ",delivered," cash collected ",model.s.finance.collected)

func check(condition: bool,message: String) -> void:
	if condition: return
	failed+=1
	printerr(message)
