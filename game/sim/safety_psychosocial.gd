extends RefCounted
## #450: psychosocial risk through work design. Five work factors (demands, control, support, role clarity,
## change) are rated 0 to 4 for the team as a whole, never for one person. Demands are read from the crew
## model: average fatigue of the people at work (CrewWellbeing) and the orders waiting per person. The other
## four start at a middle rating until a design control is in place. Effects are projected shift by shift as
## a team work-pressure index that builds when the factors are high and eases when they are low.
## This describes how work is organised. It is not a diagnosis, a health assessment or a measure of any person.
## Draft, not reviewed: the ratings and rates are teaching values.

const Safety=preload("res://game/sim/safety_incidents.gd")

const KEY="safety_psychosocial"
const FACTORS=["demands","control","support","clarity","change"]
const START=2
const CONTROLS={
	"workload_cap":{"title":"Cap the work released to each person","factor":"demands","by":2},
	"crew_sequence":{"title":"Let the crew set the job sequence","factor":"control","by":2},
	"check_ins":{"title":"Short supervisor check-ins each shift","factor":"support","by":2},
	"role_cards":{"title":"Written role cards for every post","factor":"clarity","by":2},
	"consult_change":{"title":"Consult the crew before a change","factor":"change","by":2},
}
const NOTE="Team work-design factors only. This is not a diagnosis and does not rate any person."
## The index rises by the factor total above this level each shift and falls by the amount below it.
const BALANCE=6
const MAX_INDEX=100

static func controls(model) -> Array:
	return model.s.get(KEY,{}).get("controls",[])

## Demands from the live crew: fatigue band (0-2) plus waiting-orders band (0-2).
static func demands(model) -> int:
	var present: Array=[]
	for index in model.s.workers.size():
		if Safety.present(model,index) and not model.s.workers[index].has("departed"): present.append(index)
	if present.is_empty(): return 0
	var fatigue: int=present.reduce(func(sum, i): return sum+int(model.s.workers[i].get("wellbeing",{}).get("fatigue",0)),0)/present.size()
	var waiting: int=model.floor_jobs().filter(func(job): return job.status=="Waiting").size()
	var per_person: int=waiting*10/present.size()
	return (2 if fatigue>=600 else (1 if fatigue>=300 else 0))+(2 if per_person>=30 else (1 if per_person>=15 else 0))

static func factors(model, extra: Array=[]) -> Dictionary:
	var out: Dictionary={"demands":demands(model)}
	for factor in FACTORS.slice(1): out[factor]=START
	for control in controls(model)+extra.filter(func(c): return c not in controls(model)):
		var spec: Dictionary=CONTROLS[control]
		out[spec.factor]=maxi(0,int(out[spec.factor])-int(spec.by))
	return out

static func total(row: Dictionary) -> int:
	return FACTORS.reduce(func(sum, f): return sum+int(row[f]),0)

## The team index over the coming shifts, now and with the proposed controls, from a starting index.
static func projection(model, shifts: int, proposed: Array=[], start: int=0) -> Array:
	if shifts<1 or shifts>30 or proposed.any(func(c): return c not in CONTROLS): return []
	var now: int=start
	var next: int=start
	var rows: Array=[]
	var a: int=total(factors(model))
	var b: int=total(factors(model,proposed))
	for shift in shifts:
		now=clampi(now+(a-BALANCE)*5,0,MAX_INDEX)
		next=clampi(next+(b-BALANCE)*5,0,MAX_INDEX)
		rows.append({"shift":shift+1,"current":now,"proposed":next})
	return rows

static func put_in_place(model, control: String) -> String:
	if control not in CONTROLS: return "Choose a work design control."
	if not model.s.has(KEY): model.s[KEY]={"controls":[]}
	if control in model.s[KEY].controls: return "That control is already in place."
	model.s[KEY].controls.append(control)
	return "%s is in place." % CONTROLS[control].title

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var d=state[KEY]
	if not d is Dictionary or d.size()!=1 or not d.get("controls") is Array: return false
	return d.controls.size()<=CONTROLS.size() and d.controls.all(func(c): return c in CONTROLS and d.controls.count(c)==1)
