extends RefCounted
## ACC-1540/1541 (HF-30, MF-042): one record for a standard-work change on the shared clock: baseline, owner and
## effort, approval, trial, adoption and a later-shift review. The measures are read from the floor, never typed,
## and the review checks the local gain against safety, quality and service.

const R=preload("res://game/sim/project_record.gd")
const Daily=preload("res://game/sim/daily_management.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")
const STEPS=["baseline","approve","trial","adopt","review"]
const CRITERIA=["Owner and effort declared","Approved by someone else","The method's own choice changed","Decision follows the whole system"]
const DEPARTMENTS=["fabrication","assembly","quality","logistics","maintenance","office"]
## kind -> the floor choices that method changes, and its local measure.
const KINDS={
	"lean_flow":{"levers":["cap","policy"],"local":"work in progress"},
	"changeover":{"levers":["quick_setups"],"local":"minutes per changeover"},
	"dmaic":{"levers":["fixtures","skills"],"local":"first-pass yield"},
	"commissioning":{"levers":["machines"],"local":"work in progress"}}

static func observe(model) -> Dictionary:
	var card: Dictionary=Daily.scorecard(model)
	var quality: Dictionary=model.quality_metrics()
	var before: Array=[0,0]
	var after: Array=[0,0]
	var levers: Dictionary={"cap":int(model.s.cap),"policy":str(model.s.policy),"quick_setups":0,"fixtures":0,"machines":model.s.stations.size(),"skills":0}
	for station in model.s.stations:
		if station.get("quick_setup",false): levers.quick_setups+=1
		if station.get("fixture",false): levers.fixtures+=1
		var observed: Dictionary=station.get("changeover_observation",{})
		before=[before[0]+int(observed.get("minutes",0)),before[1]+int(observed.get("count",0))]
		var followed: Dictionary=station.get("quick_setup_review",{})
		after=[after[0]+int(followed.get("follow_minutes",0)),after[1]+int(followed.get("follow_count",0))]
	for worker in model.s.workers: levers.skills+=worker.skills.size()
	var setups: Array=after if after[1]>0 else before
	return {"shift":int(model.s.business.shift) if model.s.has("business") else 1+int(model.s.minute)/model.SHIFT_LENGTH,
		"delivered":int(model.s.completed),"due":int(card.delivery.due),"missed":int(card.delivery.missed),
		"checks":int(quality.get("first_checks",0)),"passes":int(quality.get("first_passes",0)),
		"safety":int(card.safety.open_incidents), # worker reports are left out: more reporting is not a safety loss
		"wip":model.s.jobs.filter(func(job): return OrderStatus.is_wip(job)).size(),
		"changeover":float(setups[0])/setups[1] if setups[1]>0 else -1.0,"levers":levers}

static func measured(p: Dictionary, step: String) -> Dictionary:
	var value=R.step_data(p,step).get("measured")
	return value if value is Dictionary else {}

## [value, true when higher is better]; value -1 means nothing was observed.
static func local(kind: String, m: Dictionary) -> Array:
	if kind=="changeover": return [R.num(m,"changeover") if m.has("changeover") else -1.0,false]
	if kind=="dmaic": return [R.rate(R.num(m,"passes"),R.num(m,"checks")) if R.num(m,"checks")>0 else -1.0,true]
	return [R.num(m,"wip"),false]

## {"gain", "problems": departments made worse, "verdict"}
static func verdict(p: Dictionary) -> Dictionary:
	var base: Dictionary=measured(p,"baseline")
	var after: Dictionary=measured(p,"review")
	var kind: String=R.txt(R.step_data(p,"baseline"),"kind")
	var was: Array=local(kind,base)
	var now: Array=local(kind,after)
	var gain: bool=was[0]>=0 and now[0]>=0 and (now[0]>was[0] if was[1] else now[0]<was[0])
	var problems: Array=[]
	if R.num(after,"safety")>R.num(base,"safety"): problems.append("safety")
	if R.num(after,"checks")>0 and R.num(base,"checks")>0 and R.rate(R.num(after,"passes"),R.num(after,"checks"))<R.rate(R.num(base,"passes"),R.num(base,"checks")): problems.append("quality")
	if R.rate(R.num(after,"missed"),R.num(after,"due"))>R.rate(R.num(base,"missed"),R.num(base,"due")): problems.append("service")
	return {"gain":gain,"problems":problems,"verdict":"no local gain" if not gain else ("local gain, system loss" if not problems.is_empty() else "gain held")}

static func check(p: Dictionary, name: String, data: Dictionary, minute: int) -> String:
	var seen: Dictionary=data.get("measured",{})
	match name:
		"baseline":
			if not KINDS.has(data.get("kind")) or data.get("department") not in DEPARTMENTS: return "Choose the kind of change and the department."
			if R.txt(data,"standard").is_empty() or R.txt(data,"change_owner").is_empty() or R.num(data,"effort")<=0: return "Name the new standard, its owner and the effort in crew minutes."
			if R.num(seen,"delivered")+R.num(seen,"checks")<=0: return "Run the floor until something is delivered or inspected, so there is a baseline to compare."
		"approve":
			if R.txt(data,"approver").is_empty(): return "Name who approves the trial."
		"trial":
			if R.txt(data,"note").is_empty(): return "Say what the trial changes on the floor."
		"adopt":
			if R.txt(data,"note").is_empty(): return "Say how the new standard is kept up."
			if minute<=R.step_minute(p,"trial"): return "Let the trial run before adopting it."
		"review":
			if int(R.num(seen,"shift"))<=int(R.num(measured(p,"adopt"),"shift")): return "Review in a later shift than the adoption."
			if R.num(seen,"delivered")<=0: return "Review after this shift has delivered something."
			if data.get("decision") not in ["keep","revise","revert"]: return "Keep, revise or revert."
	return ""

static func changed(p: Dictionary) -> bool:
	var was=measured(p,"baseline").get("levers",{})
	var now=measured(p,"adopt").get("levers",{})
	if not was is Dictionary or not now is Dictionary: return false
	return KINDS.get(R.txt(R.step_data(p,"baseline"),"kind"),{}).get("levers",[]).any(func(key): return str(was.get(key))!=str(now.get(key)))

static func score(p: Dictionary) -> Array:
	var base: Dictionary=R.step_data(p,"baseline")
	var held: bool=verdict(p).verdict=="gain held"
	return [2 if R.num(base,"effort")>0 else 0,
		2 if R.txt(R.step_data(p,"approve"),"approver")!=R.txt(base,"change_owner") else 1,
		2 if changed(p) else 0,
		2 if (R.step_data(p,"review").get("decision")=="keep")==held else 0]

static func outcome(p: Dictionary) -> int:
	var result: Dictionary=verdict(p)
	return 2 if result.verdict=="gain held" else (1 if result.gain else 0)

static func measured_text(kind: String, m: Dictionary) -> String:
	var value: float=local(kind,m)[0]
	var shown: String="not observed" if value<0 else ("%d%%" % roundi(value*100) if kind=="dmaic" else "%.1f" % value)
	return "shift %d · %s %s · promises missed %d of %d · first pass %d of %d · open safety incidents %d" % [int(R.num(m,"shift")),
		KINDS.get(kind,{}).get("local","local measure"),shown,int(R.num(m,"missed")),int(R.num(m,"due")),int(R.num(m,"passes")),int(R.num(m,"checks")),int(R.num(m,"safety"))]

static func review_text(p: Dictionary) -> String:
	var result: Dictionary=verdict(p)
	var text: String="Later review: %s" % result.verdict
	if not result.problems.is_empty(): text+=" (worse: %s)" % ", ".join(result.problems)
	if not changed(p): text+=". The method's own choice did not change"
	return text+"."
