extends SceneTree
## Build 17C: ACC-290 (PX-050) leadership cases with three credible routes under identical conditions.

const Balance=preload("res://game/sim/economy_balance.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Guide=preload("res://game/ui/workshop_guide.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const FILE="res://Training/cases/leadership-cases.json"
const ROUTES=["coach","delegate","intervene"]
const MAX_TICKS=1500
var failures: Array[String]=[]
var checks: int=0

func check(condition: bool, message: String) -> void:
	checks+=1
	if not condition:
		failures.append(message)
		printerr("CHECK FAILED: "+message)

func _initialize() -> void:
	leadership_routes_are_credible()
	if failures.is_empty(): print("PASS: leadership cases %d checks: ACC-290 coach, delegate and intervene each deliver a measured benefit and cost under identical conditions." % checks)
	quit(0 if failures.is_empty() else 1)

## Runs one route on a fresh copy of the scenario and returns its measured result.
func run_route(file: String, route: Dictionary) -> Dictionary:
	var parsed=Scenario.parse(FileAccess.get_file_as_string("res://Training/"+file))
	if parsed.has("error"):
		check(false,file+" parses: "+str(parsed.error))
		return {}
	var model=parsed.model
	var opening: Array[String]=[]
	for action in route.actions:
		match str(action["do"]):
			"train": opening.append(model.train(int(action.worker)))
			"appoint": opening.append(Delegation.appoint(model,str(action.role),int(action.holder),int(action.backup),int(action.limit)))
			_: check(false,"%s uses a known action, not %s" % [route.id,action["do"]])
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

func leadership_routes_are_credible() -> void:
	var parsed=JSON.parse_string(FileAccess.get_file_as_string(FILE))
	check(parsed is Dictionary and parsed.get("cases") is Dictionary,"the leadership case file loads")
	if not parsed is Dictionary: return
	for file in parsed.cases:
		var entry: Dictionary=parsed.cases[file]
		for key in ["title","start","question"]: check(str(entry.get(key,"")).length()>10,"%s states its %s" % [file,key])
		check(entry.routes.map(func(r): return r.id)==ROUTES,"%s offers coach, delegate and intervene" % file)
		var results: Array=[]
		for route in entry.routes:
			for key in ["label","leader_action","benefit","cost","risk","debrief"]:
				check(str(route.get(key,"")).length()>20,"%s/%s documents its %s" % [file,route.id,key])
			var result: Dictionary=run_route(file,route)
			if result.is_empty(): continue
			print("LEAD %s | on time %d/%d delivered %d | cash %d low %d | rush %d/%d | crew off %dm | refused %d" % [route.id,result.on_time,result.orders,result.delivered,result.end_cash,result.min_cash,result.rush_finish,result.rush_due,result.crew_minutes_off,result.refused])
			for line in result.opening: check(not line.is_empty() and not line.contains("requires") and not line.begins_with("Choose"),"%s opening step took effect: %s" % [route.id,line])
			check(result.valid,"%s leaves a valid state" % route.id)
			check(result.delivered>=result.orders-2 and result.on_time>=2,"%s stays plausible: %d delivered, %d on time" % [route.id,result.delivered,result.on_time])
			results.append(result)
		check(results.size()==3,"all three routes ran")
		if results.size()!=3: continue
		var by: Dictionary={}
		for result in results: by[result.id]=result
		var seen: Dictionary={}
		for result in results: seen[JSON.stringify([result.on_time,result.end_cash,result.min_cash,result.rush_finish])]=true
		check(seen.size()==3,"%s: the three routes differ in service, cash or rush timing" % file)
		# Each route's documented benefit is a measured advantage over another route.
		check(by.coach.on_time>by.delegate.on_time and by.coach.on_time>by.intervene.on_time,"coach: more promises kept than delegate or intervene")
		check(by.delegate.min_cash>by.coach.min_cash and by.delegate.min_cash>by.intervene.min_cash,"delegate: the highest cash floor")
		check(by.intervene.rush_finish>0 and (by.delegate.rush_finish<0 or by.intervene.rush_finish<by.delegate.rush_finish),"intervene: the rush order finishes before the delegated route's")
		# Each route's documented cost is a measured disadvantage against another route.
		check(by.coach.crew_minutes_off>0 and by.delegate.crew_minutes_off==0 and by.intervene.crew_minutes_off==0,"coach: its cost is crew minutes off the floor")
		check(by.coach.min_cash<by.delegate.min_cash,"coach: cash dips lower than delegation")
		check(by.delegate.delivered<by.coach.delivered or by.delegate.on_time<by.coach.on_time,"delegate: the limit costs service")
		check(by.delegate.refused>0,"delegate: the limit refused purchases, and the audit shows it")
		check(by.intervene.end_cash<by.delegate.end_cash,"intervene: the express premium costs closing cash against delegation")
		check(by.intervene.rush_finish>by.coach.rush_finish,"intervene: faster kits do not beat cross-trained cover on the rush order")
		# No route is best on every measure.
		for id in ROUTES:
			var best_everywhere: bool=true
			for other in ROUTES:
				if other==id: continue
				var o: Dictionary=by[other]
				var r: Dictionary=by[id]
				if not (r.on_time>=o.on_time and r.end_cash>=o.end_cash and r.min_cash>=o.min_cash and r.crew_minutes_off<=o.crew_minutes_off): best_everywhere=false
			check(not best_everywhere,"%s does not win every measure" % id)
		# The debrief lines carry the benefit and the cost of every route.
		var lines: Array=Guide.leadership_debrief_lines(entry,results)
		check(lines.size()>=ROUTES.size()*2,"the debrief lists the benefit and cost of each route (%d lines)" % lines.size())
		for route in entry.routes:
			check(lines.any(func(l): return str(l).contains(route.benefit)) and lines.any(func(l): return str(l).contains(route.cost)),"%s benefit and cost appear in the debrief" % route.id)
		check(lines.any(func(l): return str(l).contains(str(by.coach.end_cash))),"the debrief shows measured closing cash")
