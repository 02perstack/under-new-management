extends RefCounted
## #1279 (ACC-3540): a control plan per gate, in state.quality_gates.plans. The level decides which orders are
## checked and so the inspection minutes. Orders at a planned gate may carry a defect; a checked one is caught
## there, an unchecked one is found at final inspection as rework. Checking never changes how often defects are
## made: only recorded prevention at the gate does. All rates and minutes are game assumptions.

const Draws=preload("res://game/sim/draws.gd")
const KEY="quality_gates"
const LEVELS=["every","sample","first"]
const LEVEL_NAMES={"every":"Every order","sample":"Sample","first":"First piece only"}
const CHECK_MINUTES=5
const DEFECT_PCT=25
const PREVENTED_PCT=5
const COUNTERS=["shift","caught","escaped","contained_orders"]

static func plan(model, gate_id: String) -> Dictionary:
	return model.s.get(KEY,{}).get("plans",{}).get(gate_id,{})

static func set_level(model, gate_id: String, level: String, by: int) -> String:
	var Gates=load("res://game/sim/quality_gates.gd")
	if Gates.gate(model,gate_id).is_empty(): return "Choose a quality gate."
	if level not in LEVELS: return "Choose every order, sample or first piece only."
	if not Gates.has_authority(model,by): return "A control plan change needs quality authority."
	var plans: Dictionary=model.s[KEY].get_or_add("plans",{})
	if not plans.has(gate_id): plans[gate_id]={"level":level,"shift":-1,"caught":0,"escaped":0,"contained_orders":0}
	elif plans[gate_id].level==level: return "That control plan is already in use."
	plans[gate_id].level=level
	var text: String="Control plan at %s: %s." % [gate_id,str(LEVEL_NAMES[level]).to_lower()]
	model.log_event(text)
	return text

static func defect_pct(model, gate_id: String) -> int:
	var prevented: bool=model.s.get(KEY,{}).get("ncrs",[]).any(func(ncr): return ncr.gate==gate_id and ncr.has("prevention"))
	return PREVENTED_PCT if prevented else DEFECT_PCT

## Called by quality_gates.on_arrival for a planned gate: decides the order's defect, then whether it is checked.
static func arrival(model, job: Dictionary, entry: Dictionary, count: int) -> bool:
	var book: Dictionary=plan(model,entry.id)
	if not job.get("reworked",false) and Draws.chance(defect_pct(model,entry.id)/100.0,0,"gate_defect","%s:%d" % [entry.id,int(job.id)],0):
		job.gate_defect=entry.id
	match book.level:
		"every": return true
		"sample": return count%int(entry.every)==0
	if int(book.shift)==int(model.shift_start()): return false
	book.shift=int(model.shift_start())
	return true

## A defect nobody checked for surfaces at final inspection, by which time the lot has spread further.
static func found(model, job: Dictionary) -> String:
	var gate_id: String=job.gate_defect
	job.erase("gate_defect")
	var book: Dictionary=plan(model,gate_id)
	if book.is_empty(): return ""
	book.escaped=int(book.escaped)+1
	if not job.get("material_lots",[]).is_empty():
		book.contained_orders=int(book.contained_orders)+load("res://game/sim/quality_gates.gd").genealogy(model,job).orders.size()
	return "Defect passed gate %s unchecked" % gate_id

## Expected inspection minutes, per level, for the orders that have not yet reached the gate.
static func preview(model, entry: Dictionary) -> Dictionary:
	var coming: int=model.floor_jobs().filter(func(job): return job.status!="Delivered" and int(job.stage)<int(entry.stage)).size()
	return {"orders":coming,"every":coming*CHECK_MINUTES,"sample":ceili(float(coming)/int(entry.every))*CHECK_MINUTES,"first":mini(coming,1)*CHECK_MINUTES}

static func valid(book: Dictionary, gates: Array) -> bool:
	var plans=book.get("plans",{})
	if not plans is Dictionary: return false
	for id in plans:
		var entry=plans[id]
		if id not in gates or not entry is Dictionary or entry.size()!=COUNTERS.size()+1 or entry.get("level") not in LEVELS: return false
		for key in COUNTERS:
			if not (entry.get(key) is int or entry.get(key) is float) or entry[key]<-1: return false
	var inspection=book.get("inspection",{})
	if not inspection is Dictionary: return false
	for id in inspection:
		var row=inspection[id]
		if id not in gates or not row is Dictionary or row.size()!=3: return false
		for key in ["checks","minutes","cents"]:
			if not (row.get(key) is int or row.get(key) is float) or row[key]<0: return false
	return true
