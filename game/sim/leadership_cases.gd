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

# ---------------------------------------------------------------- #111 short cases

const Model=preload("res://game/sim/simulation.gd")
const Teaching=preload("res://game/sim/teaching.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const LEARNING="res://Training/cases/learning-cases.json"

static func short_cases() -> Dictionary:
	var parsed=JSON.parse_string(FileAccess.get_file_as_string(LEARNING))
	return parsed.get("short_leadership",{}) if parsed is Dictionary else {}

## Plays one short case on a fresh model: decisions fire at their minute, the model ticks through the run,
## and the debrief reports process and outcome apart. Returns {} for an unknown case.
static func run_short(id: String) -> Dictionary:
	var entry: Dictionary=short_cases().get("cases",{}).get(id,{})
	if entry.is_empty(): return {}
	var model=Model.new()
	model.s.release_paused=true
	model.s.workers[0].skills=entry.learner_skills.duplicate()
	var minutes: Dictionary=entry.minutes
	var applied: Array[String]=[]
	var refused: Array[String]=[]
	for minute in range(int(minutes.run)+1):
		for decision in entry.decisions:
			if int(decision.at)!=minute: continue
			var result: Dictionary={}
			match str(decision["do"]):
				"begin_teaching": result={"ok":Teaching.begin(model,int(decision.learner)).contains("practice"),"text":"Teaching begun."}
				"step": result=Teaching.step(model,int(decision.learner),str(decision.step))
				"talk": result=Talk.hold(model,int(decision.worker),str(decision.topic),str(decision.approach))
				"follow_through": result=Talk.follow_through(model,int(decision.worker),bool(decision.kept))
				_: result={"ok":false,"text":"Unknown decision."}
			(applied if result.get("ok",false) else refused).append(str(result.get("text","")))
		if minute<int(minutes.run): model.tick()
	var debrief: Dictionary=Teaching.assessment(model,0) if entry.issue==107 else Talk.assessment(model,0)
	return {"id":id,"total_minutes":int(minutes.brief)+int(minutes.decision)+int(minutes.run)+int(minutes.debrief),"ticked":int(model.s.minute),
		"applied":applied,"refused":refused,"complete":refused.is_empty() and applied.size()==entry.decisions.size(),"debrief":debrief,"valid":model.validate_state()}
