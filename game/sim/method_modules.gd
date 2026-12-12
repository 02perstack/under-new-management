extends RefCounted
## Module player state (ACC-1860): the optional save section `method_modules` keeps the attempts a learner made on each
## method module, as rubric_engine.gd books: {module id: {"attempts": [{n, scenario, metrics, minute}]}}. The section stays
## small (save budget): only the metrics the module's rubric and misconceptions read are kept, at most MAX_ATTEMPTS per
## module (oldest retries go first; the latest attempt of each scenario is always kept) and MAX_MODULES modules.
## Nothing here is random, and a module that is not in Training/modules/ makes a save invalid, so ids are never invented.
const Module=preload("res://game/sim/method_module.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const Consequence=preload("res://game/sim/module_consequence.gd")
const KEY="method_modules"
const MAX_ATTEMPTS=12
const MAX_MODULES=60

## The metric names (without the scenario prefix) a module's scoring can read.
static func kept_metrics(module: Dictionary) -> Array:
	var names: Array=[]
	var conditions: Array=[]
	for o in module.get("rubric",{}).get("outcomes",[]):
		for l in o.levels:
			if l.has("when"): conditions.append(l.when)
	for t in module.get("rubric",{}).get("follow_up",{}).get("outcomes",[]): conditions.append(t.when)
	for m in module.get("misconceptions",[]): conditions.append(m.detect)
	for c in conditions:
		for n in Rubric.metric_names(c): names.append(n.split(":",true,1)[-1])
	return names

static func book(model, id: String) -> Dictionary:
	var saved=model.s.get(KEY,{}).get(id,null)
	return saved.duplicate(true) if saved is Dictionary else Rubric.new_book()

## Marks the response, records the evidence in the saved book and returns the check result (or {"error": text}).
static func attempt(model, module: Dictionary, scenario_id: String, response: Dictionary, lang: String="en") -> Dictionary:
	if Module.scenario(module,scenario_id).is_empty(): return {"error":"Choose one of the module's scenarios."}
	var all: Dictionary=model.s.get(KEY,{})
	if not all.has(str(module.id)) and all.size()>=MAX_MODULES: return {"error":"Too many modules are open."}
	var result: Dictionary=Module.check_task(module,scenario_id,response,lang)
	var spec: Dictionary=Module.scenario(module,scenario_id).get("task",{}).get("consequence",{})
	if not spec.is_empty() and response.has("state"): # the work meets the numbers: expected loss from the player's order and tasks
		var cells: Dictionary=response.state.get("cells",{})
		var choices: Dictionary={}
		for k in cells:
			if str(k).ends_with(".task"): choices[str(k).split(".")[0]]=cells[k]
		result["consequence"]=Consequence.run(spec,response.state.get("order",[]),choices)
		result.metrics["service_loss_ok"]=result.consequence.ok
		result.metrics["service_loss"]=result.consequence.mine
	var keep: Array=kept_metrics(module)
	var metrics: Dictionary={}
	for k in result.metrics:
		if k in keep: metrics[k]=result.metrics[k]
	var saved: Dictionary=book(model,str(module.id))
	var refused: String=Rubric.record(saved,scenario_id,metrics,int(model.s.get("minute",0)))
	if refused!="": return {"error":refused}
	while saved.attempts.size()>MAX_ATTEMPTS:
		var latest: Dictionary=Rubric.latest(saved)
		var drop: int=-1
		for i in saved.attempts.size():
			if latest[str(saved.attempts[i].scenario)]!=saved.attempts[i]:
				drop=i
				break
		saved.attempts.remove_at(maxi(drop,0)) # every attempt is the latest of its scenario: drop the oldest
	for i in saved.attempts.size(): saved.attempts[i].n=i+1
	all[str(module.id)]=saved
	model.s[KEY]=all
	return result

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var all=state[KEY]
	if not all is Dictionary or all.size()>MAX_MODULES: return false
	for id in all:
		var entry=all[id]
		if not entry is Dictionary or entry.size()!=1 or not entry.get("attempts") is Array or entry.attempts.size()>MAX_ATTEMPTS: return false
		if not Module.list().has(str(id)): return false
		var loaded: Dictionary=Module.load_file(Module.DIR+str(id)+".json")
		if loaded.has("error"): return false
		for a in entry.attempts:
			if not a is Dictionary or a.size()!=4 or not a.get("n") is int or not a.get("minute") is int or a.minute<0: return false
			if not a.get("scenario") is String or Module.scenario(loaded.module,a.scenario).is_empty() or not Rubric.valid_metrics(a.get("metrics")): return false
	return true
