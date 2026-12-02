extends RefCounted

## MF-041 (sweep, roadmap 18A, kept unless the owner defers it): resource and environmental
## trade-offs between routes. Each route_model.gd operation may carry optional resource fields:
##   yield_percent (good pieces out of pieces started, default 100),
##   energy_kwh (per piece), water_l (per piece), scrap_kg (mass of one scrapped piece),
##   hourly_cost (machine and labour per hour) and outsourced_cost (per piece, for outside work).
## footprint() works back from the good quantity to the pieces each operation must start, then
## totals minutes (route_model.occupancy on a nominal machine), scrap pieces and kg, energy, water
## and cost, including material and waste disposal. Every default it had to use is listed as an
## assumption, and each operation without measured data is an exception to surface. compare() puts
## two routes side by side. Read-only.

const Route=preload("res://game/sim/route_model.gd")
const DEFAULT_HOURLY := 60.0
const DISPOSAL_PER_KG := 0.4
const ENERGY_PER_KWH := 0.18
const WATER_PER_L := 0.004

static func number(op: Dictionary, key: String, fallback: float, assumptions: Array, label: String) -> float:
	var value=op.get(key)
	if value is int or value is float: return float(value)
	assumptions.append("%s: %s assumed %s" % [label,key.replace("_"," "),str(fallback)])
	return fallback

## route: a route_model route; good: pieces wanted; material_cost: per piece started at the first op.
static func footprint(route: Dictionary, good: int, material_cost: float=0.0) -> Dictionary:
	var issue: String=Route.route_issue(route)
	if not issue.is_empty(): return {"error":issue}
	if good<1: return {"error":"Plan at least one good piece."}
	var ids: Array=Route.order(route)
	var ops: Dictionary=Route.op_index(route)
	var assumptions: Array=[]
	var exceptions: Array=[]
	# Work backwards: each operation must start enough pieces for the next to receive what it needs.
	var needed: Dictionary={}
	var demand: float=float(good)
	for i in range(ids.size()-1,-1,-1):
		var op: Dictionary=ops[ids[i]]
		var label: String="%s/%s" % [route.id,op.id]
		var yield_percent: float=clampf(number(op,"yield_percent",100.0,assumptions,label),1.0,100.0)
		var started: int=ceili(demand*100.0/yield_percent)
		needed[op.id]={"started":started,"good":ceili(demand),"yield":yield_percent}
		demand=float(started)
	var rows: Array=[]
	var totals: Dictionary={"minutes":0,"scrap_pieces":0,"scrap_kg":0.0,"energy_kwh":0.0,"water_l":0.0,"cost":0.0}
	for id in ids:
		var op: Dictionary=ops[id]
		var label: String="%s/%s" % [route.id,op.id]
		var started: int=int(needed[id].started)
		var scrap: int=started-int(needed[id].good)
		var minutes: int=0
		if not op.has("outside"):
			var occupied: Dictionary=Route.occupancy(op,{"id":"nominal","name":"nominal machine"},started)
			if occupied.has("error"): exceptions.append(occupied.error)
			else:
				minutes=int(occupied.machine_minutes)
				if str(occupied.source)!="measured": exceptions.append("%s time is %s, not measured" % [label,str(occupied.source)])
		var energy: float=number(op,"energy_kwh",0.0,assumptions,label)*started
		var water: float=number(op,"water_l",0.0,assumptions,label)*started
		var scrap_kg: float=number(op,"scrap_kg",0.0,assumptions,label)*scrap
		var cost: float=minutes*number(op,"hourly_cost",DEFAULT_HOURLY,assumptions,label)/60.0
		if op.has("outside"): cost+=number(op,"outsourced_cost",0.0,assumptions,label)*started
		cost+=energy*ENERGY_PER_KWH+water*WATER_PER_L+scrap_kg*DISPOSAL_PER_KG
		if not op.has("yield_percent"): exceptions.append("%s has no recorded yield" % label)
		rows.append({"op":id,"started":started,"good":int(needed[id].good),"scrap":scrap,"minutes":minutes,
			"energy_kwh":snappedf(energy,0.01),"water_l":snappedf(water,0.1),"scrap_kg":snappedf(scrap_kg,0.01),"cost":snappedf(cost,0.01)})
		totals.minutes+=minutes
		totals.scrap_pieces+=scrap
		totals.scrap_kg+=scrap_kg
		totals.energy_kwh+=energy
		totals.water_l+=water
		totals.cost+=cost
	var first_started: int=int(needed[ids[0]].started) if not ids.is_empty() else good
	totals.cost+=material_cost*first_started
	totals.material_pieces=first_started
	for key in ["scrap_kg","energy_kwh","water_l","cost"]: totals[key]=snappedf(float(totals[key]),0.01)
	return {"route":route.id,"revision":int(route.revision),"good":good,"rows":rows,"totals":totals,
		"assumptions":assumptions,"exceptions":exceptions,
		"basis":"Disposal $%.2f/kg, energy $%.2f/kWh, water $%.3f/L; minutes on a nominal machine from route times." % [DISPOSAL_PER_KG,ENERGY_PER_KWH,WATER_PER_L]}

static func compare(first: Dictionary, second: Dictionary, good: int, material_cost: float=0.0) -> Dictionary:
	var a: Dictionary=footprint(first,good,material_cost)
	if a.has("error"): return a
	var b: Dictionary=footprint(second,good,material_cost)
	if b.has("error"): return b
	var delta: Dictionary={}
	for key in ["minutes","scrap_pieces","scrap_kg","energy_kwh","water_l","cost","material_pieces"]:
		delta[key]=snappedf(float(b.totals[key])-float(a.totals[key]),0.01)
	var lower_scrap: String=a.route if a.totals.scrap_pieces<=b.totals.scrap_pieces else b.route
	var text="%s scraps %d fewer pieces (%.1f kg less waste); time %+dm, energy %+.1f kWh, cost %+.2f." % [
		lower_scrap,absi(int(delta.scrap_pieces)),absf(float(delta.scrap_kg)),int(delta.minutes) if lower_scrap==b.route else -int(delta.minutes),
		float(delta.energy_kwh) if lower_scrap==b.route else -float(delta.energy_kwh),float(delta.cost) if lower_scrap==b.route else -float(delta.cost)]
	return {"first":a,"second":b,"delta":delta,"lower_scrap":lower_scrap,"text":text}
