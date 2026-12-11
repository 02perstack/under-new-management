extends RefCounted
## ACC-1543 (MF-041): what each revision's route needs to deliver the same number of good pieces: starts, scrap,
## machine time, electricity, material and machine cost, with every assumption and gap listed.

const Items=preload("res://game/sim/item_master.gd")
const Routes=preload("res://game/sim/route_model.gd")
const Rollup=preload("res://game/sim/environment_rollup.gd")
const GOOD=50

## suppliers: the inventory ledger's items, keyed "id@revision"; may be empty.
static func footprint(definition: Dictionary, suppliers: Dictionary, item_id: String, revision: int, good: int=GOOD) -> Dictionary:
	var item: Dictionary=Items.find(definition.get("items",[]),item_id)
	var record: Dictionary=Items.revision(item,revision) if not item.is_empty() else {}
	var route: Dictionary=Routes.find_route(definition,str(record.get("route","")))
	if route.is_empty(): return {"error":"This revision has no route."}
	var yield_percent: int=int(record.get("yield_percent",100))
	var started: int=ceili(good*100.0/yield_percent)
	var out: Dictionary={"revision":revision,"yield_percent":yield_percent,"good":good,"started":started,"scrap":started-good,
		"scrap_kg":(started-good)*int(record.get("mass_kg",0)),"machine_minutes":0,"energy_kwh":0.0,"machine_cost":0.0,"material_cost":0.0,
		"water_l":0.0,"parts_stored":0,"outsourced_minutes":0,"assumed":[],"exceptions":[]}
	for op in route.ops:
		var water=op.get("water_l",0)
		if water is int or water is float: out.water_l+=maxf(0.0,float(water))*started
		if op.has("outside"):
			out.outsourced_minutes+=int(op.outside.lead_minutes)
			out.exceptions.append("%s is outsourced: its energy and waste are not counted." % op.name)
			continue
		var machines: Array=definition.get("machines",[]).filter(func(m): return op.capability in m.get("capabilities",[]))
		var timing: Dictionary=Routes.occupancy(op,machines[0],started) if not machines.is_empty() else {"error":""}
		if timing.has("error"):
			out.exceptions.append("%s has no machine with a complete time." % op.name)
			continue
		out.machine_minutes+=int(timing.machine_minutes)
		out.machine_cost+=int(timing.machine_minutes)/60.0*int(machines[0].get("hourly_cost",0))
		if timing.source!="measured": out.assumed.append(op.name)
	out.energy_kwh=out.machine_minutes/60.0*Rollup.MACHINE_KW
	for line in record.get("bom",[]):
		var part: Dictionary=Items.find(definition.items,line.item)
		var offers: Array=suppliers.get("%s@%d" % [line.item,int(part.get("default_revision",1))],{}).get("suppliers",[])
		out.parts_stored+=started*int(line.qty)
		if offers.is_empty(): out.exceptions.append("%s has no supplier price: its material cost is not counted." % part.get("name",line.item))
		else: out.material_cost+=started*int(line.qty)*int(offers[0].unit_cost)
	return out
