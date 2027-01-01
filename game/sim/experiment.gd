extends RefCounted
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")

# Every pair sees the same extra delay on each outstanding purchase order.
const SUPPLIER_DELAYS = [0, 8, 16, 24, 32]
## Bump when a change to the simulation or this file can alter results; stored results with another value are stale.
const ENGINE_VERSION="ghost-engine-3"
const METRIC_KEYS=["on_time","open","cash","travel","quality","receivables"]

## Where each metric comes from: the plan branch is read from the simulated run (measured); the Ghost branch and
## every plan-minus-Ghost difference are counterfactual. "forecast" is reserved for extrapolated figures.
static func origins() -> Dictionary:
	var result: Dictionary={}
	for key in METRIC_KEYS: result[key]={"plan":"measured","baseline":"counterfactual","difference":"counterfactual"}
	return result

## A stored result made by another engine version, or by none, is stale: rerun it before trusting its figures.
static func is_stale(record: Dictionary) -> bool:
	return str(record.get("engine_version",""))!=ENGINE_VERSION

const STRESS_NAMES={"supplier_delay":"Supplier delay","staffing_minutes":"Staffing delay","outage_minutes":"Assembly delay","rush_orders":"Rush orders"}
const STRESS_LIMITS = {"supplier_delay":220,"staffing_minutes":220,"outage_minutes":220,"rush_orders":12}

static func run(current, baseline, title: String, hypothesis: String, minutes: int, staffing: bool=false, demand: bool=false, equipment: bool=false, supplier: bool=true, planned: Dictionary={}) -> Dictionary:
	var cases: Array[Dictionary]=[]
	for index in SUPPLIER_DELAYS.size():
		var delay: int=SUPPLIER_DELAYS[index]
		cases.append({"supplier_delay":delay if supplier else 0,"staffing_minutes":delay if staffing else 0,"rush_orders":index if demand else 0,"outage_minutes":delay if equipment else 0})
	return run_cases(current,baseline,title,hypothesis,minutes,cases,planned)

static func run_configured(current, baseline, title: String, hypothesis: String, minutes: int, limits: Dictionary, planned: Dictionary={}) -> Dictionary:
	return run_cases(current,baseline,title,hypothesis,minutes,configured_cases(limits),planned)

static func configured_cases(limits: Dictionary) -> Array[Dictionary]:
	var control={"case_name":"Control","supplier_delay":0,"staffing_minutes":0,"outage_minutes":0,"rush_orders":0}
	var cases: Array[Dictionary]=[control]
	var combined: Dictionary=control.duplicate()
	combined.case_name="Combined"
	for key in STRESS_LIMITS:
		var severity: int=clampi(int(limits.get(key,0)),0,STRESS_LIMITS[key])
		if severity==0: continue
		var one_factor: Dictionary=control.duplicate()
		one_factor[key]=severity
		one_factor.case_name=STRESS_NAMES[key]
		cases.append(one_factor)
		combined[key]=severity
	if cases.size()>2: cases.append(combined)
	return cases

static func run_cases(current, baseline, title: String, hypothesis: String, minutes: int, cases: Array[Dictionary], planned: Dictionary={}) -> Dictionary:
	var result=begin_run(current,baseline,title,hypothesis,minutes,cases,planned)
	for case in cases:
		var pair=prepare_pair(current,baseline,case)
		for step in range(minutes):
			pair.plan.tick()
			pair.baseline.tick()
		append_trial(result,case,pair)
	return finish_run(result)

## `planned` (#1829): {"teaches": the question that an expected break should answer, "builds_on": an earlier trial}, each left out when
## there is none, so a record without them is an ordinary trial.
static func begin_run(current, baseline, title: String, hypothesis: String, minutes: int, cases: Array[Dictionary], planned: Dictionary={}) -> Dictionary:
	return statement(planned).merged({"title":title,"hypothesis":hypothesis,"start":current.s.minute,"minutes":minutes,
		"engine_version":ENGINE_VERSION,"origins":origins(),
		"staffing_stress":cases.any(func(case): return case.staffing_minutes>0),
		"demand_stress":cases.any(func(case): return case.rush_orders>0),
		"equipment_stress":cases.any(func(case): return case.outage_minutes>0),
		"supplier_stress":cases.any(func(case): return case.supplier_delay>0),
		"changes":compare_inputs(current,baseline),"trials":[],"baseline_start":baseline.s.minute,
		"starting_plan":metrics(current),"starting_baseline":metrics(baseline)})

## What a record says about a planned failure and the trial it builds on; anything that does not have that shape is dropped,
## because a record can come from a file.
static func statement(record: Dictionary) -> Dictionary:
	var said: Dictionary={}
	var teaches=record.get("teaches")
	if teaches is String and not teaches.strip_edges().is_empty(): said.teaches=teaches.strip_edges().left(160)
	var earlier=record.get("builds_on")
	if earlier is Dictionary and earlier.get("title") is String and not earlier.title.is_empty() and (earlier.get("start") is int or earlier.get("start") is float):
		said.builds_on={"title":earlier.title.left(60),"start":int(earlier.start)}
	var test: Dictionary=own_test(record.get("test"))
	if not test.is_empty(): said.test=test
	return said

## #1560: a test that the learner designed, {} when it is incomplete or damaged: {"question", "expects", "measure": one of MEASURES,
## "than": "less" or "more", "limit"}. The difference between the learner's floor and the Ghost beyond that limit changes their mind.
const MEASURES={"on_time":"Orders on time","open":"Open orders","cash":"Closing cash","travel":"Tiles walked"}
const LIMIT_MOST=1000000
static func own_test(test) -> Dictionary:
	if not test is Dictionary or not test.get("measure") is String or not MEASURES.has(test.measure) or not test.get("than") is String or test.than not in ["less","more"]: return {}
	if not (test.get("limit") is int or test.get("limit") is float) or not absf(test.limit)<=LIMIT_MOST: return {}
	for key in ["question","expects"]: if not test.get(key) is String or test[key].strip_edges().is_empty(): return {}
	return {"question":test.question.strip_edges().left(160),"expects":test.expects.strip_edges().left(160),"measure":test.measure,"than":test.than,"limit":int(test.limit)}

## What the log keeps of a finished test of the learner's own. `same` is true when the two floors did not differ in anything.
static func own_outcome(record: Dictionary) -> Dictionary:
	var measure: String=record.test.measure
	var cases: Array=record.trials.filter(func(trial): return not trial.get("unmatched",false)).map(func(trial): return {"stress":stress_of(trial),"difference":roundi(float(trial.plan[measure])-float(trial.baseline[measure]))})
	return {"test":record.test,"minutes":int(record.minutes),"cases":cases,"same":record.changes.is_empty() and cases.all(func(row): return row.difference==0)}

static func named_stress(stress: Dictionary, t: Callable) -> String:
	if stress.is_empty(): return t.call("no stress")
	return " + ".join(stress.keys().map(func(key): return "%s %d%s" % [t.call(STRESS_NAMES[key]),int(stress[key]),"" if key=="rush_orders" else " min"]))

## The answer to a test of the learner's own. Only the learner's own rule and the figures decide; the words are never judged.
static func own_answer(outcome: Dictionary, f: Callable, t: Callable, money: Callable) -> Array[String]:
	var test: Dictionary=outcome.test
	var less: bool=test.than=="less"
	var amount=func(value) -> String: return money.call(int(value)) if test.measure=="cash" else "%+d" % int(value)
	var shown=func(rows: Array) -> String: return "; ".join(rows.map(func(row): return "%s: %s" % [named_stress(row.stress,t),amount.call(row.difference)]))
	var lines: Array[String]=[f.call("Your question: %s",[test.question]),f.call("You expected: %s",[test.expects]),
		f.call("It changes your mind if your floor minus the Ghost is less than %s. Measure: %s." if less else "It changes your mind if your floor minus the Ghost is more than %s. Measure: %s.",[amount.call(test.limit),t.call(MEASURES[test.measure])])]
	if outcome.cases.is_empty():
		lines.append(t.call("The two floors could not be compared, so this test rules nothing out."))
		return lines
	lines.append(f.call("Measured in %d minutes: %s.",[int(outcome.minutes),shown.call(outcome.cases)]))
	var hits: Array=outcome.cases.filter(func(row): return row.difference<test.limit if less else row.difference>test.limit)
	if outcome.same: lines.append(t.call("Your floor and the Ghost are the same, so this test rules nothing out. Change something on your floor first."))
	elif hits.is_empty(): lines.append(f.call("Ruled out for these cases: a difference of less than %s." if less else "Ruled out for these cases: a difference of more than %s.",[amount.call(test.limit)]))
	elif hits.size()==outcome.cases.size(): lines.append(f.call("Ruled out by your own rule: “%s” A result that changes your mind is a useful one.",[test.expects]))
	else: lines.append(f.call("Ruled out: that it is the same in every case. These change your mind: %s.",[shown.call(hits)]))
	return lines

## Why a trial that is expected to break may not start, "" when it may. It runs on copies, so orders and money are safe; a danger
## or a worn-out crew on the real floor comes first.
static func planned_refusal(model, teaches: String) -> String:
	if teaches.strip_edges().is_empty(): return "Write what the break should teach."
	if Safety.reports(model.s).any(func(report): return not report.has("restart")): return "A safety report is still open. Close it before you plan a break."
	if model.s.workers.any(func(worker): return int(worker.get("wellbeing",{}).get("fatigue",0))>=700): return "Somebody in the crew is worn out. Let them rest before you plan a break."
	return ""

static func prepare_pair(current, baseline, case: Dictionary) -> Dictionary:
	var planned=current.copy_model()
	var reference_entry=baseline.copy_model()
	var targets: Array[Dictionary]=[]
	if case.outage_minutes>0:
		targets.append(matched_outage(planned,reference_entry,case.outage_minutes))
	if case.supplier_delay>0:
		apply_delay(planned,case.supplier_delay)
		apply_delay(reference_entry,case.supplier_delay)
	if case.staffing_minutes>0:
		targets.append(matched_absence(planned,reference_entry,case.staffing_minutes))
	if case.rush_orders>0:
		var commitments: Array=baseline.s.jobs.filter(func(job): return not job.has("component_for"))
		if not commitments.is_empty():
			add_rush_orders(planned,commitments.back(),case.rush_orders)
			add_rush_orders(reference_entry,commitments.back(),case.rush_orders)
	return {"plan":planned,"baseline":reference_entry,"targets":targets}

static func append_trial(result: Dictionary, case: Dictionary, pair: Dictionary) -> void:
	var outcome=case.duplicate()
	outcome.merge({"plan":metrics(pair.plan),"baseline":metrics(pair.baseline),"order_changes":compare_orders(pair.plan,pair.baseline),"targets":pair.targets})
	# Minutes each branch actually ran: a shift close stops the clock before the requested horizon.
	outcome.plan_minutes=int(pair.plan.s.minute)-int(result.start)
	outcome.baseline_minutes=int(pair.baseline.s.minute)-int(result.baseline_start)
	outcome.unmatched=outcome.plan_minutes!=outcome.baseline_minutes or int(result.start)!=int(result.baseline_start)
	result.trials.append(outcome)

## Only matched trials are ranged or ranked. `minutes` becomes the horizon actually run; `requested_minutes` keeps the ask.
static func finish_run(result: Dictionary) -> Dictionary:
	var comparable: Array=result.trials.filter(func(trial): return not trial.get("unmatched",false))
	result.comparable_trials=comparable.size()
	result.requested_minutes=result.minutes
	if not comparable.is_empty(): result.minutes=comparable.map(func(trial): return trial.plan_minutes).max()
	result.sensitivity=summarize(comparable)
	result.preference_changes=preference_changes(comparable)
	result.merge(limits_found(comparable),true)
	return result

## #1831: `breaks` lists the stresses under which the plan delivered fewer orders on time than it does without stress, `held` those it stood.
## Empty when the first case is not free of stress, because then there is nothing to compare with.
static func limits_found(trials: Array) -> Dictionary:
	var found: Dictionary={"breaks":[],"held":[]}
	if trials.is_empty() or not stress_of(trials[0]).is_empty(): return found
	var control: Dictionary=trials[0].plan
	for trial in trials.slice(1):
		if stress_of(trial).is_empty(): continue
		var row: Dictionary={"stress":stress_of(trial),"fewer":int(control.on_time)-int(trial.plan.on_time),"cash":roundi(float(trial.plan.cash)-float(control.cash))}
		found["breaks" if row.fewer>0 else "held"].append(row)
	return found

static func stress_of(trial: Dictionary) -> Dictionary:
	var stress: Dictionary={}
	for key in STRESS_LIMITS: if int(trial.get(key,0))>0: stress[key]=int(trial[key])
	return stress

## #1834: a planned failure is judged by its question and its cost, an unplanned one by its cause; never by one another's measure.
## `f` fills a sentence, `t` translates a word and `money` writes an amount, so the screen and the exported report tell the same.
static func verdict(record: Dictionary, f: Callable, t: Callable, money: Callable) -> Array[String]:
	var lines: Array[String]=[]
	if record.has("test"): lines.append_array(own_answer(own_outcome(record),f,t,money))
	if record.has("builds_on"): lines.append(f.call("Builds on the trial “%s” from minute %d.",[record.builds_on.title,int(record.builds_on.start)]))
	var named=func(row): return named_stress(row.stress,t)
	var broken: Array=record.get("breaks",[])
	if not record.has("teaches"):
		for row in broken: lines.append(f.call("Unplanned break. Cause: %s. Orders on time: %d fewer than without it.",[named.call(row),int(row.fewer)]))
		return lines
	lines.append(f.call("Question of this planned failure: %s",[record.teaches]))
	if broken.is_empty():
		var held: Array=record.get("held",[])
		lines.append(f.call("The plan did not break, so the question is still open. It stood: %s.",["; ".join(held.map(named))]) if not held.is_empty() else t.call("No stress was tried, so the question is still open."))
		return lines
	lines.append(t.call("Good work: the question is answered, and this is the limit."))
	for row in broken: lines.append(f.call("The plan breaks at: %s. Orders on time: %d fewer than without it.",[named.call(row),int(row.fewer)]))
	lines.append(t.call("Cost of finding out: no order and no money, because the trial ran on a copy of the floor."))
	var dearest: int=int(broken.map(func(row): return int(row.cash)).min())
	if dearest<0: lines.append(f.call("The same break on the real floor would have changed closing cash by %s.",[money.call(dearest)]))
	lines.append(f.call("Ruled out from now on: a promise that needs this plan to stand %s or more.",["; ".join(broken.map(named))]))
	return lines

static func preference_changes(trials: Array) -> Array[String]:
	if trials.size()<2: return []
	var first: int=preferred_branch(trials[0])
	var changes: Array[String]=[]
	for index in range(1,trials.size()):
		var trial: Dictionary=trials[index]
		var preference: int=preferred_branch(trial)
		if preference==first: continue
		changes.append("%s: %s (control: %s)." % [
			trial.get("case_name","Trial %d" % (index+1)),preference_name(preference),preference_name(first)])
	return changes

static func preferred_branch(trial: Dictionary) -> int:
	var service: int=int(trial.plan.on_time)-int(trial.baseline.on_time)
	if service!=0: return signi(service)
	var cash: float=float(trial.plan.cash)-float(trial.baseline.cash)
	return 0 if is_zero_approx(cash) else int(signf(cash))

static func preference_name(preference: int) -> String:
	if preference>0: return "plan preferred"
	if preference<0: return "Ghost preferred"
	return "tie"

static func apply_outage(model, minutes: int, index: int=-1) -> void:
	if index<0: index=first_assembly(model)
	if index>=0: model.s.stations[index].trial_outage_until=model.s.minute+minutes+1

static func first_assembly(model) -> int:
	for index in model.s.stations.size():
		if model.s.stations[index].kind==Catalogue.ASSEMBLY: return index
	return -1

## The branch's copy of one Assembly machine: same tile, else the same slot (a move keeps it). -1 when neither holds one.
static func matching_assembly(model, cell: Vector2i, slot: int) -> int:
	for index in model.s.stations.size():
		var station: Dictionary=model.s.stations[index]
		if station.kind==Catalogue.ASSEMBLY and model.cell_vec(station.cell)==cell: return index
	return slot if slot<model.s.stations.size() and model.s.stations[slot].kind==Catalogue.ASSEMBLY else -1

## One target is chosen on the Ghost (on the plan only if the Ghost has none) and found by identity on each branch.
## A branch without it gets no stress and an empty label; nothing else is substituted.
static func matched_outage(planned, reference, minutes: int) -> Dictionary:
	var source=reference if first_assembly(reference)>=0 else planned
	var slot: int=first_assembly(source)
	var record: Dictionary={"stress":"outage","start":int(planned.s.minute),"minutes":minutes,"plan":"","baseline":""}
	if slot<0: return record
	var cell: Vector2i=source.cell_vec(source.s.stations[slot].cell)
	for entry in [["plan",planned],["baseline",reference]]:
		var index: int=matching_assembly(entry[1],cell,slot)
		if index<0: continue
		apply_outage(entry[1],minutes,index)
		var tile: Vector2i=entry[1].cell_vec(entry[1].s.stations[index].cell)
		record[entry[0]]="Assembly (%d, %d)" % [tile.x,tile.y]
	return record

static func present_workers(model) -> Array:
	return model.s.workers.filter(func(worker): return not worker.has("departed"))

## Workers are matched by name, so a reordered or longer roster still loses the same person.
static func matched_absence(planned, reference, minutes: int) -> Dictionary:
	var roster: Array=present_workers(reference)
	if roster.is_empty(): roster=present_workers(planned)
	var record: Dictionary={"stress":"absence","start":int(planned.s.minute),"minutes":minutes,"plan":"","baseline":""}
	if roster.is_empty(): return record
	var name: String=roster[0].name
	for entry in [["plan",planned],["baseline",reference]]:
		for worker in present_workers(entry[1]):
			if worker.name!=name: continue
			worker.trial_absence_until=entry[1].s.minute+minutes
			record[entry[0]]=name
	return record

static func compare_orders(plan, baseline) -> Array[Dictionary]:
	var changes: Array[Dictionary]=[]
	var baseline_by_id: Dictionary={}
	for order in baseline.s.jobs:
		baseline_by_id[order.get("trial_order_key",order.id)]=order
	for order in plan.s.jobs:
		var key=order.get("trial_order_key",order.id)
		var prior: Dictionary=baseline_by_id.get(key,{})
		baseline_by_id.erase(key)
		if not prior.is_empty() and order_indicators(order)==order_indicators(prior): continue
		changes.append({"id":order.id,"name":order.name,"plan":order_outcome(plan,order),"baseline":order_outcome(baseline,prior)})
	for order in baseline_by_id.values():
		changes.append({"id":order.id,"name":order.name,"plan":order_outcome(plan,{}),"baseline":order_outcome(baseline,order)})
	return changes

static func order_indicators(order: Dictionary) -> Array:
	return [order.status,order.stage,order.finished,order.due,order.wait,order.get("reworked",false),order.get("paid_at",-1)]

static func order_outcome(model, order: Dictionary) -> Dictionary:
	if order.is_empty():
		return {"status":"Absent","stage":-1,"finished":-1,"due":-1,"wait":0,"reworked":false,"paid_at":-1,"reason":"This order was not in this timeline.","trace":[]}
	return {"status":order.status,"stage":order.stage,"finished":order.finished,"due":order.due,"wait":order.wait,
		"reworked":order.get("reworked",false),"paid_at":order.get("paid_at",-1),
		"reason":model.reason(order),"trace":order.get("trace",[]).slice(-4)}

static func add_rush_orders(model, design: Dictionary, count: int) -> void:
	for slot in range(count):
		var job: Dictionary=model.new_order(model.s.jobs.size(),slot)
		for key in ["sector","units","spec","price","material","payment_term"]:
			if design.has(key): job[key]=design[key]
		for key in ["product","bom","route","operation_minutes","package","workpiece"]:
			if design.has(key): job[key]=design[key].duplicate(true)
		if job.has("route"):
			job.route_index=0
			job.stage=job.route[0]
		job.name="Rush: "+str(design.name)
		job.trial_order_key="rush-%d" % slot
		job.due=model.s.minute+60+5*slot
		model.s.jobs.append(job)

static func compare_inputs(current, baseline) -> Array[String]:
	var changes: Array[String]=[]
	if current.s.get("site",{})!=baseline.s.get("site",{}):
		changes.append("Site boundary or receiving and dispatch points differ")
	if current.s.get("timeline",[])!=baseline.s.get("timeline",[]): changes.append("Scheduled supply and demand events differ")
	if current.s.get("safety_incidents",[])!=baseline.s.get("safety_incidents",[]): changes.append("Safety incidents or verified controls differ")
	if current.s.get("shipping",{})!=baseline.s.get("shipping",{}): changes.append("Packing or carrier plan differs")
	var plan_inventory: Dictionary=current.s.get("supply",{})
	var baseline_inventory: Dictionary=baseline.s.get("supply",{})
	if plan_inventory.get("warehouse",{})!=baseline_inventory.get("warehouse",{}):
		changes.append("Warehouse rack layout or active transfer differs")
	if plan_inventory.has("warehouse") and baseline_inventory.has("warehouse"):
		var locations=func(lots: Array): return lots.map(func(lot): return [lot.id,lot.location,lot.remaining,lot.get("held",false)])
		if locations.call(plan_inventory.lots)!=locations.call(baseline_inventory.lots):
			changes.append("Warehouse stock locations, quantities or holds differ")
	if current.s.get("links",[])!=baseline.s.get("links",[]):
		changes.append("Automated transfer links differ")
	for key in ["cap","policy"]:
		if current.s[key]!=baseline.s[key]:
			changes.append("%s: %s → %s" % ["WIP cap" if key=="cap" else "Dispatch policy",baseline.s[key],current.s[key]])
	for kind in current.TYPES.size():
		var plan_worker: int=current.preferred_worker(kind)
		var ghost_worker: int=baseline.preferred_worker(kind)
		if plan_worker==ghost_worker: continue
		var before: String=baseline.s.workers[ghost_worker].name if ghost_worker>=0 else "Any qualified worker"
		var after: String=current.s.workers[plan_worker].name if plan_worker>=0 else "Any qualified worker"
		changes.append("%s coverage: %s → %s" % [current.TYPES[kind],before,after])
	if current.s.get("release_rule","Standard")!=baseline.s.get("release_rule","Standard"):
		changes.append("Order release rule differs")
	if current.release_paused()!=baseline.release_paused():
		changes.append("Order-release availability differs")
	var plan_business: Dictionary=current.s.get("business",{})
	var base_business: Dictionary=baseline.s.get("business",{})
	if (plan_business.get("purchase_limit",0)!=base_business.get("purchase_limit",0)
		or plan_business.get("lead",-1)!=base_business.get("lead",-1)
		or plan_business.get("purchasing_backup",-1)!=base_business.get("purchasing_backup",-1)):
		changes.append("Purchasing authority or dispatch lead differs")
	if current.s.get("quality_hold",false)!=baseline.s.get("quality_hold",false) \
		or current.s.get("quality_standard",false)!=baseline.s.get("quality_standard",false) \
		or current.s.get("quality_review_due",0)!=baseline.s.get("quality_review_due",0):
		changes.append("Quality containment or setup standard differs")
	for index in current.s.stations.size():
		var station: Dictionary=current.s.stations[index]
		var description="%s at (%d, %d)" % [current.TYPES[station.kind],station.cell[0],station.cell[1]]
		if index>=baseline.s.stations.size():
			changes.append("Added "+description)
		else:
			var prior: Dictionary=baseline.s.stations[index]
			if station.cell!=prior.cell or station.get("rotation",0)!=prior.get("rotation",0):
				changes.append("Changed placement: "+description)
			if station.get("footprint",[1,1])!=prior.get("footprint",[1,1]) or station.get("process_minutes",0)!=prior.get("process_minutes",0) or station.get("outages",[])!=prior.get("outages",[]):
				changes.append("Footprint, timing or outage settings differ: "+description)
			if station.get("stop_work",false)!=prior.get("stop_work",false): changes.append("Stop-work hold differs: "+description)
			if station.get("tool_pool",0)!=prior.get("tool_pool",0): changes.append("Shared tooling changed: "+description)
			if station.get("output_buffer",0)!=prior.get("output_buffer",0):
				changes.append("Output buffer changed: "+description)
			if station.get("quick_setup",false)!=prior.get("quick_setup",false):
				changes.append("Quick-change tooling differs: "+description)
			if station.get("fixture",false)!=prior.get("fixture",false):
				changes.append("Fit fixture changed: "+description)
			if station.get("service_left",0)!=prior.get("service_left",0) or station.get("planned_service",-1)!=prior.get("planned_service",-1):
				changes.append("Maintenance schedule differs: "+description)
	for index in current.s.workers.size():
		var worker: Dictionary=current.s.workers[index]
		if index>=baseline.s.workers.size():
			changes.append("Hired "+str(worker.name))
			continue
		var prior: Dictionary=baseline.s.workers[index]
		if worker.skills!=prior.skills or worker.train_kind!=prior.train_kind or worker.training!=prior.training:
			changes.append("%s: training or qualifications changed" % worker.name)
	var plan_supply: Dictionary=current.s.get("supply",{})
	var base_supply: Dictionary=baseline.s.get("supply",{})
	if plan_supply.get("stock")!=base_supply.get("stock") or plan_supply.get("incoming")!=base_supply.get("incoming"):
		changes.append("Stock or outstanding deliveries differ")
	var plan_holds=plan_supply.get("lots",[]).filter(func(lot): return lot.get("held",false))
	var base_holds=base_supply.get("lots",[]).filter(func(lot): return lot.get("held",false))
	if plan_holds.map(func(lot): return lot.id)!=base_holds.map(func(lot): return lot.id):
		changes.append("Material lot holds differ")
	if current.s.cash!=baseline.s.cash:
		changes.append("Starting cash difference: $%+d" % (current.s.cash-baseline.s.cash))
	return changes

static func summarize(trials: Array) -> Dictionary:
	var ranges: Dictionary={}
	for key in ["on_time","open","cash","travel"]:
		var values: Array=[]
		for trial in trials:
			values.append(trial.plan[key]-trial.baseline[key])
		ranges[key]={"min":0,"max":0} if values.is_empty() else {"min":values.min(),"max":values.max()}
	return ranges

static func apply_delay(model, delay: int) -> void:
	for delivery in model.s.get("supply",{}).get("incoming",[]):
		delivery.arrival+=delay

static func metrics(model) -> Dictionary:
	var result={"on_time":model.on_time(),"open":model.open_orders(),"cash":model.s.cash,
		"travel":model.s.travel,"quality":model.quality_metrics().duplicate(),"finance":model.s.has("finance")}
	if result.finance: result.receivables=model.s.finance.receivables
	return result

# ---------------------------------------------------------------- Ghost evidence

## Named inputs compared between the plan and Ghost (PX-062). Each group reads one part of the state;
## a group whose values match is held fixed for the run. The third field is the scenario's input_sources key.
const INPUT_GROUPS=[
	["Site boundary and dock points","site","site"],["Scheduled supply and demand events","timeline","timeline"],
	["Orders (demand)","orders","orders"],["Crew and qualifications","workers","workers"],["Station layout","stations","stations"],
	["Process times","process_minutes","process_minutes"],["WIP cap","cap","wip_cap"],["Dispatch policy","policy",""],
	["Order release rule","release_rule",""],["Stock and outstanding deliveries","stock","stock"],["Transfer links","links","links"],
	["Packing and carrier plan","freight",""],["Safety incidents","safety_incidents",""],["Starting cash","cash","cash"]]
## The scenario's source label and how the evidence names it (AUD-07, HF-31).
const PROVENANCE={"measured":"observed","estimate":"estimated","assumption":"assumed"}
## One-factor sweeps a player can run around a threshold (PX-068, AUD-10, HF-31).
const SWEEP_FACTORS={"supplier_delay":"Supplier delay (min)","staffing_minutes":"Staffing absence (min)","outage_minutes":"Assembly outage (min)",
	"rush_orders":"Extra rush orders (demand)","time_study_percent":"Process time (% of the time study)"}

static func group_value(model, key: String):
	match key:
		"orders": return model.s.jobs.map(func(job): return [job.name,job.due,job.price,job.get("units",0),job.get("route",[])])
		"workers": return model.s.workers.map(func(worker): return [worker.name,worker.skills])
		"stations": return model.s.stations.map(func(station): return [station.kind,station.cell,station.get("rotation",0)])
		"process_minutes": return [model.s.get("workplace",{}).get("process_minutes",[]),model.s.stations.map(func(station): return station.get("process_minutes",0))]
		"stock": return [model.s.get("supply",{}).get("stock"),model.s.get("supply",{}).get("incoming")]
		"freight": return [model.s.get("shipping",{}),model.s.get("packaging",{}),model.s.get("outbound",{})]
		"release_rule": return model.s.get("release_rule","Standard")
	return model.s.get(key,null)

## Which inputs differ, which are held fixed, the shared horizon and where every input came from, for the
## plan against Ghost before a run (PX-062, HF-31). experiment.gd:input_ledger
static func input_ledger(current, baseline, minutes: int) -> Dictionary:
	var sources: Dictionary=current.s.get("workplace",{}).get("input_sources",{})
	var authored: bool=current.is_workplace()
	var differing: Array=[]
	var held: Array=[]
	var provenance: Array=[]
	for group in INPUT_GROUPS:
		var same: bool=group_value(current,group[1])==group_value(baseline,group[1])
		if same: held.append(group[0])
		else: differing.append(group[0])
		var source: String="assumed (game default)" if authored else "built-in scenario"
		if not str(group[2]).is_empty() and sources.has(group[2]): source=PROVENANCE[sources[group[2]]]
		provenance.append({"input":group[0],"source":source,"held_fixed":same})
	var start: int=int(current.s.minute)
	return {"differing":differing,"details":compare_inputs(current,baseline),"held_fixed":held,"provenance":provenance,
		"horizon":{"start":start,"minutes":minutes,"end":start+minutes,"kind":"fixed horizon"},"calibration":calibration(current)}

## Whether the site is a calibrated model or only looks familiar (HF-31): the demand, crew and process-time
## inputs must all be observed (measured) for "calibrated". experiment.gd:calibration
static func calibration(model) -> String:
	var sources: Dictionary=model.s.get("workplace",{}).get("input_sources",{})
	var measured: int=0
	for name in ["orders","workers","process_minutes"]:
		if sources.get(name,"")=="measured": measured+=1
	if measured==3: return "calibrated model: demand, crew and process times are observed"
	if measured>0: return "partly calibrated: %d of 3 key inputs observed" % measured
	return "familiar-looking site: no key input is observed, so results are illustrative"

## Scales every machine's process time on one branch to `percent` of its time study (HF-31).
static func apply_time_study(model, percent: int) -> void:
	if percent==100: return
	for station in model.s.stations:
		var rates: Array=model.s.get("workplace",{}).get("process_minutes",[])
		var base: int=int(station.get("process_minutes",rates[station.kind] if station.kind<rates.size() else model.DURATIONS[station.kind]))
		station.process_minutes=clampi(roundi(base*percent/100.0),1,220)

static func sweep_pair(current, baseline, factor: String, value: int) -> Dictionary:
	var case: Dictionary={"supplier_delay":0,"staffing_minutes":0,"outage_minutes":0,"rush_orders":0}
	if case.has(factor): case[factor]=value
	var pair: Dictionary=prepare_pair(current,baseline,case)
	if factor=="time_study_percent":
		apply_time_study(pair.plan,value)
		apply_time_study(pair.baseline,value)
	return pair

## Vary one input over `values` with everything else held fixed and run plan and Ghost to the same horizon.
## Lists each tested value's outcomes and preferred branch, and where the preference reverses: the reversal
## lies between two tested values, so that interval is the uncertainty. These are tested sensitivities, not
## probabilities. `cancelled` is checked before each value; a cancel keeps the finished values and changes
## neither live model (PX-068, AUD-10). experiment.gd:threshold_sweep
static func threshold_sweep(current, baseline, factor: String, values: Array, minutes: int, cancelled: Callable=Callable()) -> Dictionary:
	var result: Dictionary=begin_sweep(current,baseline,factor,values,minutes)
	if result.has("error"): return result
	for value in result.values:
		if cancelled.is_valid() and cancelled.call():
			result.cancelled=true
			break
		var pair: Dictionary=sweep_pair(current,baseline,factor,int(value))
		for step in minutes:
			pair.plan.tick()
			pair.baseline.tick()
		append_sweep_trial(result,int(value),pair)
	return finish_sweep(result)

static func begin_sweep(current, baseline, factor: String, values: Array, minutes: int) -> Dictionary:
	var result: Dictionary={"factor":factor,"label":SWEEP_FACTORS.get(factor,factor),"values":values.duplicate(),"minutes":minutes,"start":int(current.s.minute),
		"trials":[],"reversals":[],"cancelled":false,"kind":"tested sensitivity, not a probability","on_time_range":[0,0],
		"engine_version":ENGINE_VERSION,"origins":origins(),
		"plan_state":current.s.duplicate(true),"baseline_state":baseline.s.duplicate(true)}
	if not SWEEP_FACTORS.has(factor) or values.is_empty():
		result.error="Choose a factor and at least one tested value."
		return result
	var limit: int=STRESS_LIMITS.get(factor,-1)
	for value in values:
		# JSON-reloaded sweeps carry whole numbers as floats (rerun_sweep).
		if not (value is int or (value is float and value==floorf(value))) or (limit>=0 and (value<0 or value>limit)):
			result.error="Tested values must be whole numbers within the factor's limits."
			return result
	# Unique ascending so reversals fall between neighbouring values; requested_values discloses the input.
	var ordered: Array=[]
	for value in values:
		if not ordered.has(int(value)): ordered.append(int(value))
	ordered.sort()
	result.requested_values=result.values
	result.values=ordered
	return result

static func append_sweep_trial(result: Dictionary, value: int, pair: Dictionary) -> void:
	var trial: Dictionary={"value":value,"plan":metrics(pair.plan),"baseline":metrics(pair.baseline)}
	# Minutes each branch actually ran: a shift close stops the clock before the requested horizon.
	trial.plan_minutes=int(pair.plan.s.minute)-int(result.start)
	trial.baseline_minutes=int(pair.baseline.s.minute)-int(result.baseline_state.minute)
	trial.unmatched=trial.plan_minutes!=trial.baseline_minutes
	trial.preferred=0 if trial.unmatched else preferred_branch(trial)
	trial.on_time_difference=int(trial.plan.on_time)-int(trial.baseline.on_time)
	trial.cash_difference=int(trial.plan.cash)-int(trial.baseline.cash)
	result.trials.append(trial)

static func finish_sweep(result: Dictionary) -> Dictionary:
	for index in range(1,result.trials.size()):
		var before: Dictionary=result.trials[index-1]
		var after: Dictionary=result.trials[index]
		if before.preferred!=after.preferred and not before.get("unmatched",false) and not after.get("unmatched",false):
			result.reversals.append({"between":[before.value,after.value],"from":preference_name(before.preferred),"to":preference_name(after.preferred),
				"uncertainty":"the reversal lies between %d and %d; values inside that interval were not tested" % [before.value,after.value]})
	var diffs: Array=result.trials.map(func(trial): return trial.on_time_difference)
	if not diffs.is_empty(): result.on_time_range=[diffs.min(),diffs.max()]
	return result

## Reruns an exported sweep from its saved plan and Ghost states; the same inputs give the same trials.
static func rerun_sweep(record: Dictionary) -> Dictionary:
	var Variants=load("res://game/sim/ghost_variants.gd")
	var restored: Dictionary=Variants.restore_models({"plan":record.plan_state.duplicate(true),"baseline":record.baseline_state.duplicate(true)})
	if restored.has("error"): return restored
	var rerun: Dictionary=threshold_sweep(restored.plan,restored.baseline,str(record.factor),record.values,int(record.minutes))
	rerun.was_stale=is_stale(record)
	return rerun

## Which planning conclusions survive changes in demand, time studies and staffing (HF-31): the preferred
## branch at each tested value of each factor against the unchanged control. experiment.gd:robustness
static func robustness(current, baseline, minutes: int, grid: Dictionary=ROBUSTNESS_GRID) -> Dictionary:
	var control: Dictionary=threshold_sweep(current,baseline,"supplier_delay",[0],minutes)
	var sweeps: Array=[]
	for factor in grid: sweeps.append(threshold_sweep(current,baseline,factor,grid[factor],minutes))
	return robustness_result(control,sweeps)

const ROBUSTNESS_GRID={"rush_orders":[0,2],"time_study_percent":[80,120],"staffing_minutes":[0,60]}

static func robustness_result(control: Dictionary, sweeps: Array) -> Dictionary:
	var preferred: int=control.trials[0].preferred
	var rows: Array=[]
	for sweep in sweeps:
		var holds: bool=sweep.trials.all(func(trial): return trial.preferred==preferred)
		rows.append({"factor":sweep.factor,"label":SWEEP_FACTORS[sweep.factor],"values":sweep.values,"survives":holds,
			"preferences":sweep.trials.map(func(trial): return preference_name(trial.preferred))})
	return {"control":preference_name(preferred),"rows":rows}








