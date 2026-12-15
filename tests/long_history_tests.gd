extends "res://tests/test_case.gd"
## ACC-2105..2109 (#1034): a long game keeps its whole business history, and per-minute and per-frame work
## reads only the orders that can still change. Measured on a legacy campaign: about 26 KB of save per
## completed shift, almost all ledger lines and order records, which are business evidence and are not trimmed.

const Model=preload("res://game/sim/simulation.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const Warehouse=preload("res://game/sim/warehouse.gd")
const Save=preload("res://game/sim/save_validation.gd")
const SHIFTS=12

func play_shift(model) -> void:
	var available: int=model.s.supply.stock[0]
	for delivery in model.s.supply.incoming: if delivery.kind==0: available+=delivery.units
	for lot in range(ceili(float(16-available)/Model.SUPPLY_LOT)): model.buy_material(0)
	while not model.shift_ended():
		for index in model.s.stations.size():
			var station: Dictionary=model.s.stations[index]
			if station.get("broken",false) and station.get("service_left",0)==0:
				if model.s.supply.get("spares",0)==0 and model.s.supply.get("spare_due",0)==0: model.buy_spare()
				model.service_station(index)
			elif model.station_available(station) and station.get("wear",0)>=85: model.service_station(index)
		model.tick()

## The whole-history answers the live-order versions must match.
func full_open(model) -> int:
	return model.s.jobs.filter(func(job): return not job.has("component_for") and job.status!="Delivered").size()

func full_load(model, location: int) -> int:
	var units: int=0
	for lot in model.s.supply.lots: if lot.location==location: units+=lot.remaining
	for job in model.s.jobs: units+=Warehouse.reserved_at(job,location)
	return units

func same_answers(model) -> bool:
	if model.open_orders()!=full_open(model): return false
	for location in range(model.s.supply.get("warehouse",{}).get("locations",[]).size()):
		if model.warehouse_load(location)!=full_load(model,location): return false
	return true

func run() -> void:
	var model=Model.new()
	model.start_business(1,0,false)
	model.place(0,Vector2i(1,4),0)
	model.place(1,Vector2i(3,4),1)
	model.place(2,Vector2i(5,4),2)
	model.place(0,Vector2i(2,3))
	model.place(1,Vector2i(4,3))
	model.s.cap=4
	var bytes: Array[int]=[]
	var answers_match:=true
	for shift in range(1,SHIFTS+1):
		play_shift(model)
		answers_match=answers_match and same_answers(model)
		bytes.append(JSON.stringify(model.s).length())
		print("shift %d: %d orders, %d live, %d ledger lines, %d save bytes" % [shift,model.s.jobs.size(),model.live_jobs().size(),model.s.ledger.entries.size(),bytes.back()])
		if shift<SHIFTS: check(model.next_business_shift().begins_with("New shift"),"shift %d closes" % shift)
	var orders: int=model.s.jobs.size()
	check(orders>=8*SHIFTS-8,"ACC-2105: the order history grows with the game (%d orders) and nothing is trimmed" % orders)
	check(model.live_jobs().size()<=16,"ACC-2105: per-minute work reads only the live orders (%d of %d)" % [model.live_jobs().size(),orders])
	check(answers_match,"ACC-2106: open orders and warehouse load read from live orders match the whole-history count at every shift")
	var growth: float=float(bytes.back()-bytes[0])/(SHIFTS-1)
	print("save growth %.0f bytes per completed shift over shifts 1..%d (this run only, not a capacity guarantee)" % [growth,SHIFTS])
	check(growth<60000.0,"ACC-2107: save growth stays near the measured 26 KB per shift (%.0f)" % growth)
	var copy: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	var restored=Model.new()
	restored.s=copy
	check(Save.check_state(copy) and restored.validate_state() and Ledger.reconciles(copy),"ACC-2108: the long save validates and its ledger reconciles after a round trip")
	var ids_kept:=true
	for index in copy.jobs.size(): ids_kept=ids_kept and int(copy.jobs[index].id)==index
	check(copy.jobs.size()==orders and ids_kept,"ACC-2108: every order keeps its id after the round trip")
	check(same_answers(restored) and restored.live_jobs().size()==model.live_jobs().size(),"ACC-2108: the restored game rebuilds the same live orders")
	check(restored.next_business_shift().begins_with("New shift"),"ACC-2109: the restored long game starts another shift")
	play_shift(restored)
	check(restored.validate_state() and Ledger.reconciles(restored.s) and same_answers(restored),"ACC-2109: the restored long game plays a further shift with a reconciling ledger")
	if failures.is_empty(): print("PASS: long history %d checks: ACC-2105 ACC-2106 ACC-2107 ACC-2108 ACC-2109" % checks)
	quit(0 if failures.is_empty() else 1)
