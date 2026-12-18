extends RefCounted
## #435 (ACC-2133..2135): authored objective variants for replaying the same scenario toward a different aim.
## A variant is a set of gates fixed in the scenario before play (orders on time at least N, closing cash at least
## a declared reserve); it is never a single score. Trade-offs are reported separately from whether the gates are met,
## so two strategies that both meet one objective can still differ in slack, cash and walking.
## Draft design (Stage 55/57), not reviewed; reserves are declared variant assumptions, not player-adjustable.

const Units=preload("res://game/sim/units.gd")
const MAX_VARIANTS=3
const GATES=["on_time_min","cash_min","training_min"]

## "" when the scenario's objective_variants list is valid: 1–3 variants with a unique id, a name and at least one gate.
static func problem(value) -> String:
	if not value is Array or value.is_empty() or value.size()>MAX_VARIANTS: return "Objective variants are a list of 1–%d variants." % MAX_VARIANTS
	var ids: Array=[]
	for variant in value:
		if not variant is Dictionary or not variant.keys().all(func(key): return key in ["id","name"]+GATES): return "Each objective variant has an id, a name and its gates."
		for field in ["id","name"]:
			if not variant.get(field) is String or variant[field].strip_edges().is_empty() or variant[field].length()>40: return "Objective variant ids and names are 1–40 characters."
		if variant.id in ids: return "Objective variant ids must be unique."
		ids.append(variant.id)
		if not GATES.any(func(gate): return variant.has(gate)): return "Objective variant %s needs at least one gate." % variant.id
		if variant.has("on_time_min") and not Units.whole(variant.on_time_min,0,10000): return "On-time gates are 0–10,000 orders."
		if variant.has("cash_min") and not Units.whole(variant.cash_min,0,1000000): return "Cash gates are $0–$1,000,000."
		if variant.has("training_min") and not Units.whole(variant.training_min,0,100): return "Training gates are 0–100 qualifications."
	return ""

static func variants(model) -> Array:
	return model.s.get("workplace",{}).get("objective_variants",[])

static func variant(model, id: String) -> Dictionary:
	for item in variants(model):
		if item.id==id: return item
	return {}

## Each gate on its own: {"gate","value","target","met"}.
static func gates(model, item: Dictionary) -> Array:
	var rows: Array=[]
	if item.has("on_time_min"): rows.append({"gate":"on_time_min","value":model.on_time(),"target":int(item.on_time_min),"met":model.on_time()>=int(item.on_time_min)})
	if item.has("cash_min"): rows.append({"gate":"cash_min","value":int(model.s.cash),"target":int(item.cash_min),"met":int(model.s.cash)>=int(item.cash_min)})
	if item.has("training_min"): rows.append({"gate":"training_min","value":int(model.s.training),"target":int(item.training_min),"met":int(model.s.training)>=int(item.training_min)})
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
