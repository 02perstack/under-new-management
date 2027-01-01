extends RefCounted
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const Units=preload("res://game/sim/units.gd")
const Routes=preload("res://game/sim/route_model.gd")

const FIRST_SHIFT_AWAY="first_shift_away"
const FIRST_SHIFT="first_shift"
const RUSH="rush_order"
const TRANSFER="revised_eta_transfer"
const NOTE_LIMIT=240
const NOTES=["prediction","decision","recovery","debrief"]

static func activate_first_shift_away(state: Dictionary, shift_length: int) -> bool:
	if state.get("mode")!="workplace" or not state.has("business") or not state.has("supply"): return false
	if state.supply.stock[1]>0 or state.jobs.size()<2: return false
	var orders: Array[int]=[]
	for order in state.jobs:
		if order.get("sector",-1)==1: orders.append(order.id)
	if orders.is_empty(): return false
	for index in state.stations.size():
		var station: Dictionary=state.stations[index]
		if station.kind!=Catalogue.ASSEMBLY or station.get("outages",[]).is_empty(): continue
		var outage: Array=station.outages[0]
		if outage[0]<=0 or outage[1]>=shift_length: continue
		state.workshop_guide={
			"kind":FIRST_SHIFT_AWAY,"orders":orders,"outage":outage.duplicate(),"notes":{}
		}
		return true
	return false

## G-024: the first shift's one open question. Taken, the order joins the list and is returned; refused, {}.
static func answer_extra_order(model, terms: Dictionary, take: bool) -> Dictionary:
	if not take:
		model.s.workshop_guide.extra_refused=true
		return {}
	var order: Dictionary=model.new_order(model.s.jobs.size(),0)
	order.merge(terms,true)
	model.s.jobs.append(order)
	model.log_event("Extra order taken from a customer.")
	return order

## #1714: a lamp in a box that nobody asked for. It costs money and no time; the answer stays with the shift.
static func answer_lamp(model, cost: int, take: bool) -> void:
	model.s.workshop_guide.lamp=take
	if not take: return
	model.spend(cost)
	model.log_event("You put a hand lamp in the box of order 01. Nobody had asked for it.")

static func valid(state: Dictionary, shift_length: int) -> bool:
	if not state.has("workshop_guide"): return true
	var guide=state.workshop_guide
	if not guide is Dictionary or guide.get("kind") not in [FIRST_SHIFT,FIRST_SHIFT_AWAY,RUSH,TRANSFER]: return false
	if guide.has("prediction_locked") and not guide.prediction_locked is bool: return false
	if guide.has("extra_refused") and not guide.extra_refused is bool: return false
	if guide.has("lamp") and not guide.lamp is bool: return false
	if guide.has("reflection_on") and not guide.reflection_on is bool: return false
	var notes=guide.get("notes")
	if not notes is Dictionary: return false
	for key in notes:
		if key not in NOTES or not notes[key] is String or notes[key].length()>NOTE_LIMIT: return false
	if guide.kind==FIRST_SHIFT: return not state.has("business") and not state.get("friday",false)
	if guide.has("rubric"):
		if not guide.rubric is Array or guide.rubric.size()!=4: return false
		for score in guide.rubric:
			if not Units.whole(score,0,2): return false
	if guide.kind==RUSH:
		return state.get("workplace",{}).get("name")=="The Rush Order" and state.get("jobs",[]).size()>4
	if guide.kind==TRANSFER:
		if state.get("workplace",{}).get("name")!="The revised ETA": return false
		if guide.has("judgement"):
			var judged=guide.judgement
			if not judged is Dictionary or not Units.whole(judged.get("verdict"),0,3) or not judged.get("note") is String or judged.note.length()>NOTE_LIMIT: return false
		var prior=guide.get("prior_rubric")
		return prior is Array and prior.size()==4 and prior.all(func(score): return Units.whole(score,0,2))
	if state.get("mode")!="workplace" or not state.has("business") or not state.has("supply"): return false
	var outage=guide.get("outage")
	if not outage is Array or outage.size()!=2 or not Units.whole(outage[0],1,shift_length-2) or not Units.whole(outage[1],int(outage[0])+1,shift_length-1):
		return false
	var orders=guide.get("orders")
	if not orders is Array or orders.is_empty() or orders.size()>state.jobs.size(): return false
	var used: Dictionary={}
	for order in orders:
		if not Units.whole(order,0,state.jobs.size()-1) or state.jobs[int(order)].get("sector",-1)!=1: return false
		if used.has(int(order)): return false
		used[int(order)]=true
	return true

## Authored case options (PX-071): the JSON lists player actions by method name; this turns one
## option into the step dictionary economy_balance.gd's authored policy runs.
const CASE_FILE="res://Training/cases/core-cases.json"

static func load_cases() -> Dictionary:
	var parsed=JSON.parse_string(FileAccess.get_file_as_string(CASE_FILE))
	return parsed.get("cases",{}) if parsed is Dictionary else {}

static func option_steps(option: Dictionary) -> Dictionary:
	var opening: Array=[]
	for spec in option.get("opening",[]):
		var method: String=spec[1]
		@warning_ignore("incompatible_ternary")
		var args: Array=spec[2].map(func(a): return Vector2i(int(a[0]),int(a[1])) if a is Array else int(a))
		opening.append([spec[0],func(m): return m.callv(method,args),spec[3]])
	var steps: Dictionary={"opening":opening}
	if option.has("supplier"): steps.supplier=int(option.supplier)
	if option.has("train_gaps"): steps.train_gaps=bool(option.train_gaps)
	return steps

## --- Learning cases (PX-072, PX-074 to PX-079) -----------------------------------------------
const LEARNING_FILE="res://Training/cases/learning-cases.json"

static func load_learning() -> Dictionary:
	var parsed=JSON.parse_string(FileAccess.get_file_as_string(LEARNING_FILE))
	return parsed if parsed is Dictionary else {}

## The recorded prediction beside the measured result, with a prompt to explain the difference.
static func prediction_review(notes: Dictionary, measured: String, prompt: String) -> String:
	if not notes.has("prediction"):
		return "No prediction was recorded before the first intervention. Measured: %s" % measured
	return "Prediction · %s\nMeasured · %s\n%s" % [notes.prediction,measured,prompt]

## A prediction can only be recorded or changed before the first intervention.
static func prediction_open(minute: int, interventions: int) -> bool:
	return minute==0 and interventions==0

## Splits every order into `parts` smaller lots (setup is kept on each lot, price is shared).
static func split_orders(scenario: Dictionary, parts: int) -> Dictionary:
	var copy: Dictionary=scenario.duplicate(true)
	if parts<=1: return copy
	copy.orders=[]
	for order in scenario.orders:
		var units: int=int(order.units)
		var left: int=units
		for index in parts:
			var lot: int=left/(parts-index)
			if lot<1: continue
			left-=lot
			var piece: Dictionary=order.duplicate(true)
			piece.units=lot
			piece.price=int(order.price)*lot/units
			piece.name="%s lot %d" % [order.name,index+1]
			copy.orders.append(piece)
	return copy

static func requirement_results(requirements: Array, measured: Dictionary) -> Array:
	return requirements.map(func(r): return {"name":r.name,"value":measured.get(r.metric,0),"pass":measured.get(r.metric,0)>=r.at_least})

## Evidence each participant role receives from a finished or running model.
static func role_evidence(model, average_wip: float, lowest_cash: int) -> Dictionary:
	var quality: Dictionary=model.s.get("quality",{"first_checks":0,"first_passes":0,"rework_minutes":0})
	var customer: Array=model.s.jobs.filter(func(j): return not j.has("component_for"))
	var late: Array=customer.filter(func(j): return j.status=="Delivered" and int(j.finished)>int(j.due))
	var trained: Dictionary={}
	for worker in model.s.workers:
		for kind in worker.skills: trained[int(kind)]=true
	return {
		"operations":{"on_time":model.on_time(),"average_wip":snappedf(average_wip,0.01)},
		"quality":{"first_passes":int(quality.first_passes),"first_checks":int(quality.first_checks),"rework_minutes":int(quality.rework_minutes)},
		"logistics":{"delivered":int(model.s.completed),"late_orders":late.size()},
		"people":{"trained_stages":trained.size(),"workers":model.s.workers.size()},
		"finance":{"closing_cash":int(model.s.cash),"lowest_cash":lowest_cash}
	}

## Compare persisted opening state, rather than the Friday-only cash intervention counter.
## Workshop notes and facilitator scores are observations, not operating interventions.
static func prediction_matches_opening(state: Dictionary, opening: Dictionary) -> bool:
	if not prediction_open(int(state.get("minute",-1)),0) or opening.is_empty(): return false
	# Runs every frame while the guide shows, so compare in place instead of deep-copying both states.
	for key in state:
		if key!="workshop_guide" and (not opening.has(key) or state[key]!=opening[key]): return false
	for key in opening:
		if key!="workshop_guide" and not state.has(key): return false
	return true

## Issue #32 SMED case (WIM-SMED-REF-001): scores the learner's choice from the route model's measured
## sequence against the stopped-setup baseline. No valid choice is "unassessed", never a zero.
## The reflection question appears only when the trainer turns questions on (#70).
static func smed_assessment(spec: Dictionary, choice: int, questions: bool=false) -> Dictionary:
	if choice<0 or choice>=spec.options.size(): return {"status":"unassessed"}
	var base: Dictionary=Routes.sequence(spec.machine,spec.batches)
	var run: Dictionary=Routes.sequence(spec.machine,spec.batches,0,"",bool(spec.options[choice].preparer))
	var urgent: Dictionary=run.rows.filter(func(r): return r.name=="urgent")[0]
	var evidence: Dictionary={"urgent_finish":int(urgent.finish),"urgent_due":int(spec.batches.filter(func(b): return b.name=="urgent")[0].due),
		"urgent_late":urgent.late,"machine_minutes":int(run.occupied_minutes),"baseline_machine_minutes":int(base.occupied_minutes),
		"person_minutes":int(run.person_minutes),"baseline_person_minutes":int(base.person_minutes),
		"baseline_urgent_finish":int(base.finish.urgent),"setup_minutes":int(run.setup_minutes),
		"external_person_minutes":int(run.external_person_minutes),"rows":run.rows.duplicate(true)}
	var met: bool=not urgent.late and evidence.machine_minutes<evidence.baseline_machine_minutes
	var result: Dictionary={"status":"met" if met else "not met","option":spec.options[choice].label,"evidence":evidence}
	if questions: result.question=spec.question
	return result
