extends RefCounted
## Consequence of a player's module work, worked out from the module's own numbers (ACC-1862). A module task may carry a
## `consequence`: machines (or failure modes) with a failure rate per 1000 hours, repair hours, lost output per hour, repair
## cost and expected safety cost, a horizon, a budget of planned-service hours, and a reference order. Expected loss of one
## failure = repair hours x lost output + repair cost + safety cost; expected failures = rate x horizon / 1000. A machine
## the budget reaches (in the player's order) has its expected failures cut by the service effect. Whole dollars, no random
## numbers: the same work always gives the same result. A task_choice machine may also carry `effects` and `task_cost`
## (per task, overriding the shared task table; a task's cost is added to the loss when the task is done). kind "service_order" uses the player's ranking; kind "task_choice"
## uses each row's chosen task (a task costs hours and has its own effect). Simplifications: failures are independent, the
## rate is constant, effects are fixed fractions, nothing is carried between machines or into the player's own floor.
static func cost_of_failure(m: Dictionary) -> float:
	return float(m.repair_hours)*float(m.loss_per_hour)+float(m.repair_cost)+float(m.get("safety_cost",0))

static func loss(spec: Dictionary, order: Array, choices: Dictionary={}) -> Dictionary:
	var r: Dictionary=exact_loss(spec,order,choices)
	return {"loss":int(round(r.loss)),"served":r.served,"hours_used":int(round(r.hours))}

## The same before rounding: {loss, served, hours}.
static func exact_loss(spec: Dictionary, order: Array, choices: Dictionary={}) -> Dictionary:
	var total: float=0.0
	var left: float=float(spec.budget_hours)
	var served: Array=[]
	var cut: Dictionary={}
	var cost: float=0.0
	for id in order:
		var m: Dictionary=spec.machines[str(id)]
		var hours: float=float(m.get("service_hours",0))
		var effect: float=float(spec.get("effect",0.0))
		var extra: float=0.0
		var chosen: bool=effect>0.0
		if str(spec.kind)=="task_choice":
			var task: String=str(choices.get(str(id),"none"))
			var t: Dictionary=spec.get("tasks",{}).get(task,{"hours":0,"effect":0.0})
			hours=float(m.get("task_hours",{}).get(task,t.hours)) # a machine may need more or fewer hours for a task
			effect=float(m.get("effects",{}).get(task,t.effect)) # a machine may override a task's effect (a calendar task does nothing for a random failure)
			extra=float(m.get("task_cost",{}).get(task,t.get("cost",0)))
			chosen=effect>0.0 or hours>0.0 or extra>0.0 # a task that does nothing still uses the hours and the money
		if chosen and hours<=left:
			left-=hours
			cost+=extra
			served.append(str(id))
			cut[str(id)]=effect
	for id in spec.machines:
		var m: Dictionary=spec.machines[id]
		var failures: float=float(m.rate)*float(spec.horizon_hours)/1000.0*(1.0-float(cut.get(id,0.0)))
		total+=failures*cost_of_failure(m)
	total+=cost
	return {"loss":total,"served":served,"hours":float(spec.budget_hours)-left}

## {mine, reference, none: whole-dollar losses, served: the player's serviced ids, ok: within tolerance of the reference}.
static func run(spec: Dictionary, order: Array, choices: Dictionary={}) -> Dictionary:
	var mine: Dictionary=loss(spec,order,choices)
	var ref: Dictionary=loss(spec,spec.reference_order,spec.get("reference_choices",{}))
	var none: Dictionary=loss(spec,[],{})
	var tol: float=float(spec.get("tolerance_pct",10.0))
	return {"mine":mine.loss,"reference":ref.loss,"none":none.loss,"served":mine.served,"reference_served":ref.served,"hours_used":mine.hours_used,"ok":float(mine.loss)<=float(ref.loss)*(1.0+tol/100.0)}

## A Create task's stated criteria, each met or not: [{id, ok}]. `cells` is the player's register, `result` is run().
## within_hours: every task chosen fits the hours. mandatory: each listed row has a task and it was done, whatever it
## costs. loss_within: expected loss within `pct` of the cheapest plan that also meets hours and mandatory. filled:
## every row has at least `min_length` characters in `column` (the words are for a person to judge, not the game).
static func criteria(spec: Dictionary, list: Array, cells: Dictionary, rows: Array, result: Dictionary) -> Array:
	var chosen: Array=rows.filter(func(id): return str(cells.get(id+".task","none"))!="none")
	var out: Array=[]
	for c in list:
		var ok: bool=false
		match str(c.kind):
			"within_hours": ok=rows.all(func(id): return cells.has(id+".task")) and chosen.all(func(id): return id in result.served)
			"mandatory": ok=c.rows.all(func(id): return str(id) in result.served)
			"loss_within": ok=float(result.mine)<=float(best_loss(spec,list))*(1.0+float(c.pct)/100.0)
			"filled": ok=rows.all(func(id): return str(cells.get(id+"."+str(c.column),"")).strip_edges().length()>=int(c.get("min_length",1)))
		out.append({"id":str(c.id),"ok":ok})
	return out

## The cheapest plan that fits the hours and does every mandatory row. The loss is a sum over the machines, so for each
## number of hours left only the cheapest way to get there has to be kept.
static func best_loss(spec: Dictionary, list: Array) -> int:
	var must: Array=[]
	for c in list:
		if str(c.kind)=="mandatory": must.append_array(c.rows)
	var cheapest: Dictionary={float(spec.budget_hours):0.0} # hours left: lowest loss so far
	for id in spec.machines:
		var alone: Dictionary=spec.merged({"machines":{id:spec.machines[id]}},true)
		var next: Dictionary={}
		for task in ["none"]+spec.tasks.keys():
			var r: Dictionary=exact_loss(alone,[id],{id:task})
			var done: bool=id in r.served
			if not done and (task!="none" or must.any(func(row): return str(row)==str(id))): continue
			for left in cheapest:
				if r.hours>left: continue
				var after: float=left-r.hours
				next[after]=minf(next.get(after,INF),cheapest[left]+r.loss)
		cheapest=next
	return -1 if cheapest.is_empty() else int(round(cheapest.values().min()))
