extends RefCounted
## #435 (ACC-2133..2135): authored objective variants for replaying the same scenario toward a different aim.
## A variant is a set of gates fixed in the scenario before play (orders on time at least N, closing cash at least
## a declared reserve); it is never a single score. Trade-offs are reported separately from whether the gates are met,
## so two strategies that both meet one objective can still differ in slack, cash and walking.
## Draft design (Stage 55/57), not reviewed; reserves are declared variant assumptions, not player-adjustable.

const Units=preload("res://game/sim/units.gd")
const Timeline=preload("res://game/sim/scenario_timeline.gd")
const MAX_VARIANTS=3
const GATES=["on_time_min","cash_min","training_min","first_fail_max","first_pass_min","delayed_on_time_min","wear_max","safety_delay_max"]
## The scenario timeline's own supply_delay event, declared by a variant and added to the replayed shift only.
const DELAY="supply_delay"

## "" when the scenario's objective_variants list is valid: 1–3 variants with a unique id, a name and at least one gate.
static func problem(value) -> String:
	if not value is Array or value.is_empty() or value.size()>MAX_VARIANTS: return "Objective variants are a list of 1–%d variants." % MAX_VARIANTS
	var ids: Array=[]
	for variant in value:
		if not variant is Dictionary or not variant.keys().all(func(key): return key in ["id","name",DELAY]+GATES): return "Each objective variant has an id, a name and its gates."
		for field in ["id","name"]:
			if not variant.get(field) is String or variant[field].strip_edges().is_empty() or variant[field].length()>40: return "Objective variant ids and names are 1–40 characters."
		if variant.id in ids: return "Objective variant ids must be unique."
		ids.append(variant.id)
		if not GATES.any(func(gate): return variant.has(gate)): return "Objective variant %s needs at least one gate." % variant.id
		if variant.has("on_time_min") and not Units.whole(variant.on_time_min,0,10000): return "On-time gates are 0–10,000 orders."
		if variant.has("cash_min") and not Units.whole(variant.cash_min,0,1000000): return "Cash gates are $0–$1,000,000."
		if variant.has("training_min") and not Units.whole(variant.training_min,0,100): return "Training gates are 0–100 qualifications."
		if variant.has("first_pass_min") and not Units.whole(variant.first_pass_min,1,10000): return "First-check pass gates are 1–10,000 checks."
		if variant.has("first_fail_max"):
			if not Units.whole(variant.first_fail_max,0,10000): return "First-check failure gates are 0–10,000 checks."
			# A failure limit alone is met by checking nothing.
			if not variant.has("first_pass_min"): return "A first-check failure gate also needs a first-check pass gate."
		if variant.has("wear_max"):
			if not Units.whole(variant.wear_max,0,10000): return "Machine wear gates are 0–10,000 minutes."
			# Machines that run nothing do not wear.
			if int(variant.get("on_time_min",0))<1: return "A machine wear gate also needs at least one order on time."
		if variant.has("safety_delay_max") and not Units.whole(variant.safety_delay_max,0,10080): return "Safety sign-off gates are 0–10,080 minutes."
		if variant.has("delayed_on_time_min") and (not Units.whole(variant.delayed_on_time_min,1,10000) or not variant.has(DELAY)): return "A gate on delayed orders is 1–10,000 orders and needs a supply delay."
		if variant.has(DELAY):
			var delay=variant[DELAY]
			if not delay is Dictionary or delay.size()!=3 or not Units.whole(delay.get("minute"),1,10079) or not Units.whole(delay.get("material"),0,2) or not Units.whole(delay.get("delay_minutes"),1,220): return "A variant's supply delay needs a minute, a material and 1–220 minutes of delay."
	return ""

static func variants(model) -> Array:
	return model.s.get("workplace",{}).get("objective_variants",[])

static func variant(model, id: String) -> Dictionary:
	for item in variants(model):
		if item.id==id: return item
	return {}

## "" when this opening can answer the question. A sign-off gate needs a scripted safety event, and only scenarios carry a
## timeline for a declared delay.
static func delay_problem(state: Dictionary, item: Dictionary) -> String:
	if item.has("safety_delay_max") and state.get("safety_incidents",[]).is_empty(): return "This shift has no safety event for that question."
	if not item.has(DELAY): return ""
	if state.get("mode")!="workplace" or not state.has("supply") or state.get("timeline",[]).size()>=Timeline.MAX_EVENTS \
		or int(item[DELAY].minute)>=int(state.get("workplace",{}).get("run_minutes",220)): return "This shift cannot take the supplier delay of that question."
	return ""

static func apply_delay(model, item: Dictionary) -> String:
	var problem_text: String=delay_problem(model.s,item)
	if not problem_text.is_empty() or not item.has(DELAY): return problem_text
	var events: Array=model.s.get("timeline",[])
	events.append({"kind":Timeline.SUPPLY_DELAY,"minute":int(item[DELAY].minute),"material":int(item[DELAY].material),"delay_minutes":int(item[DELAY].delay_minutes)})
	events.sort_custom(func(a,b): return a.minute<b.minute)
	model.s.timeline=events
	return ""

## A saved question that declares a delay must have it in the shift's timeline.
static func delay_present(state: Dictionary, item: Dictionary) -> bool:
	if not item.has(DELAY): return true
	var timeline=state.get("timeline",[])
	return timeline is Array and timeline.any(func(event): return event is Dictionary and event.get("kind")==Timeline.SUPPLY_DELAY \
		and ["minute","material","delay_minutes"].all(func(key): return Units.whole(event.get(key),int(item[DELAY][key]),int(item[DELAY][key]))))

## What the declared delay did: purchases it moved, and how the orders needing that material ended.
static func delay_result(model, item: Dictionary) -> Dictionary:
	var delay: Dictionary=item[DELAY]
	var result: Dictionary=material_orders(model,int(delay.material))
	result.moved=0
	for purchase in model.s.supply.get("purchases",[]):
		if int(purchase.kind)==int(delay.material) and int(purchase.ordered)<int(delay.minute) and (int(purchase.arrived)<0 or int(purchase.arrived)>=int(delay.minute)): result.moved+=1
	return result

## How the customer orders that need one material ended, and the minute the last of them was delivered.
static func material_orders(model, material: int) -> Dictionary:
	var result: Dictionary={"on_time":0,"late":0,"open":0,"last":-1}
	for job in model.s.jobs:
		if job.has("component_for") or int(job.get("sector",-1))!=material: continue
		if int(job.get("finished",-1))<0: result.open+=1
		else:
			result["on_time" if int(job.finished)<=int(job.due) else "late"]+=1
			result.last=maxi(result.last,int(job.finished))
	return result

## The first material the opening's orders need more of than is in stock, or -1. Without one, no delivery matters.
static func short_material(opening: Dictionary, preferred: int=-1) -> int:
	if not opening.has("supply"): return -1
	var stock: Array=opening.supply.stock
	var kinds: Array=range(stock.size())
	if preferred in kinds: kinds.push_front(preferred)
	for kind in kinds:
		var need: int=0
		for job in opening.jobs:
			if int(job.get("sector",-1))==kind: need+=int(job.get("units",0))
		if need>int(stock[kind]): return kind
	return -1

## The most worn machine at the end, in minutes of work since its last service. A broken machine counts as fully worn.
static func most_wear(model) -> int:
	var worst: int=0
	for station in model.s.stations: worst=maxi(worst,model.FAILURE_WEAR if station.get("broken",false) else int(station.get("wear",0)))
	return worst

## The scripted safety events whose controls could be signed off before now: the longest wait after the checks were
## ready, and how many are still not signed off. The checking time itself is never counted, so a gate cannot reward skipping it.
static func safety_sign_off(model) -> Dictionary:
	var result: Dictionary={"events":0,"open":0,"delay":0}
	for incident in model.s.get("safety_incidents",[]):
		var ready: int=int(incident.minute)+int(incident.control_minutes)
		if ready>=int(model.s.minute): continue
		result.events+=1
		if not incident.has("controlled_at"): result.open+=1
		result.delay=maxi(result.delay,int(incident.get("controlled_at",model.s.minute))-ready)
	return result

## Each gate on its own: {"gate","value","target","met"}.
static func gates(model, item: Dictionary) -> Array:
	var rows: Array=[]
	if item.has("on_time_min"): rows.append({"gate":"on_time_min","value":model.on_time(),"target":int(item.on_time_min),"met":model.on_time()>=int(item.on_time_min)})
	if item.has("cash_min"): rows.append({"gate":"cash_min","value":int(model.s.cash),"target":int(item.cash_min),"met":int(model.s.cash)>=int(item.cash_min)})
	if item.has("training_min"): rows.append({"gate":"training_min","value":int(model.s.training),"target":int(item.training_min),"met":int(model.s.training)>=int(item.training_min)})
	var passes: int=int(model.quality_metrics().first_passes)
	var fails: int=int(model.quality_metrics().first_checks)-passes
	if item.has("first_fail_max"): rows.append({"gate":"first_fail_max","value":fails,"target":int(item.first_fail_max),"met":fails<=int(item.first_fail_max)})
	if item.has("first_pass_min"): rows.append({"gate":"first_pass_min","value":passes,"target":int(item.first_pass_min),"met":passes>=int(item.first_pass_min)})
	if item.has("wear_max"): rows.append({"gate":"wear_max","value":most_wear(model),"target":int(item.wear_max),"met":most_wear(model)<=int(item.wear_max)})
	if item.has("safety_delay_max"):
		var signed: Dictionary=safety_sign_off(model)
		rows.append({"gate":"safety_delay_max","value":signed.delay,"target":int(item.safety_delay_max),"open":signed.open,"met":signed.events>0 and signed.open==0 and signed.delay<=int(item.safety_delay_max)})
	if item.has("delayed_on_time_min"):
		var kept: int=material_orders(model,int(item[DELAY].material)).on_time
		rows.append({"gate":"delayed_on_time_min","value":kept,"target":int(item.delayed_on_time_min),"met":kept>=int(item.delayed_on_time_min)})
	return rows

static func met(model, item: Dictionary) -> bool:
	var rows: Array=gates(model,item)
	return not rows.is_empty() and rows.all(func(row): return row.met)

## What the run traded, kept apart from the gates: on time, late, still open, cash, walking and each order's slack
## (due minus finish; negative is late, absent while unfinished).
static func trade_offs(model) -> Dictionary:
	var orders: Array=model.s.jobs.filter(func(job): return not job.has("component_for"))
	var slack: Dictionary={}
	for job in orders:
		if job.has("finished"): slack[job.name]=int(job.due)-int(job.finished)
	return {"on_time":model.on_time(),"late":int(model.s.late),"open":orders.size()-int(model.s.completed),"cash":int(model.s.cash),
		"travel":int(model.s.travel),"slack":slack}
