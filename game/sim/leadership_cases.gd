extends RefCounted
## PX-050: leadership cases. Each route (coach, delegate, intervene) runs on a fresh copy of the same
## scenario under the same authored policy, so the debrief compares measured results, not claims.

const Balance=preload("res://game/sim/economy_balance.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const FILE="res://Training/cases/leadership-cases.json"
const MAX_TICKS=1500

static func cases() -> Dictionary:
	var parsed=JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return parsed.get("cases",{}) if parsed is Dictionary else {}

## Runs one route on a fresh copy of the scenario and returns its measured result ({} if it cannot load).
static func run_route(file: String, route: Dictionary) -> Dictionary:
	var parsed=Scenario.parse(FileAccess.get_file_as_string("res://Training/"+file))
	if parsed.has("error"): return {}
	var model=parsed.model
	var opening: Array[String]=[]
	for action in route.actions:
		match str(action["do"]):
			"train": opening.append(model.train(int(action.worker)))
			"appoint": opening.append(Delegation.appoint(model,str(action.role),int(action.holder),int(action.backup),int(action.limit)))
			_: opening.append("")
	var event_log: Array=[]
	var lowest: int=int(model.s.cash)
	var off_floor: int=0
	var ticks: int=0
	while not model.shift_ended() and ticks<MAX_TICKS:
		lowest=mini(lowest,int(model.s.cash))
		if route.get("delegate_purchasing",false):
			var need: Array=Balance.material_shortfall(model)
			for kind in need.size():
				for lot in range(ceili(float(need[kind])/model.SUPPLY_LOT)):
					Delegation.act(model,"dock","purchase",kind)
		else:
			Balance.buy_shortfall(model,int(route.supplier),event_log)
		Balance.attend(model,event_log)
		off_floor+=model.s.workers.filter(func(w): return int(w.training)>0).size()
		model.tick()
		ticks+=1
	var customer: Array=model.s.jobs.filter(func(j): return not j.has("component_for"))
	var rush: Dictionary=customer[0]
	var refused: int=model.s.get("delegation",{}).get("audit",[]).filter(func(a): return a.result=="refused").size()
	return {"id":route.id,"opening":opening,"valid":model.validate_state(),"orders":customer.size(),
		"delivered":customer.filter(func(j): return j.status=="Delivered").size(),"on_time":model.on_time(),
		"end_cash":int(model.s.cash),"min_cash":lowest,"rush_finish":int(rush.finished),"rush_due":int(rush.due),
		"crew_minutes_off":off_floor,"refused":refused}

## Every route of one case, measured.
static func run_case(file: String) -> Array:
	var results: Array=[]
	for route in cases().get(file,{}).get("routes",[]):
		var result: Dictionary=run_route(file,route)
		if not result.is_empty(): results.append(result)
	return results
