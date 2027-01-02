extends RefCounted
## #448: emergency drills. The player prepares (wardens, first aiders, a tested alarm, a posted emergency
## contact, a stocked spill kit, marked isolation points), runs a defined scenario against the live floor
## and crew, and gets a debrief of the gaps with a fix for each. The emergency route reuses the hazard
## model: it must be marked and free of egress and envelope warnings. A drill is a rehearsal: it moves no
## work, money or morale. The debrief names conditions and actions only, never harm to a person.
## Draft, not reviewed: drill content is a game exercise, not an emergency plan for a real site.

const Hazards=preload("res://game/sim/hazards.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const Units=preload("res://game/sim/units.gd")

const KEY="safety_drills"
const MAX_RUNS=64
const MAX_PEOPLE=8
const SCENARIOS={
	"fire":{"title":"Fire alarm: evacuate to the assembly point","needs":["alarm","warden","route"],"seconds":120},
	"chemical":{"title":"Chemical release at a bench: clear and isolate the area","needs":["warden","route","spill_kit"],"seconds":150},
	"first_aid":{"title":"A person needs first aid at a machine","needs":["first_aider","contact","isolation"],"seconds":90},
	"power":{"title":"Power lost on shift: make machines safe and count heads","needs":["isolation","warden"],"seconds":100},
}
## The added seconds a gap costs in the drill, and the debrief line and fix for it.
const GAP_SECONDS=60
const GAPS={
	"alarm":{"found":"The alarm was not tested before the drill, so the start was unclear.","fix":"Test the alarm and record the test."},
	"warden":{"found":"No warden was on shift to lead the response and count heads.","fix":"Name a warden for every shift."},
	"route":{"found":"The emergency route was not marked or was blocked.","fix":"Mark the route and keep it clear."},
	"spill_kit":{"found":"No stocked spill kit was ready near the release.","fix":"Stock a spill kit and check it each shift."},
	"first_aider":{"found":"No first aider was on shift.","fix":"Train a first aider for every shift."},
	"contact":{"found":"The emergency contact was not posted where people could find it.","fix":"Post the emergency contact at each phone and exit."},
	"isolation":{"found":"Isolation points were not marked, so making machines safe took longer.","fix":"Mark every isolation point."},
}
const FLAGS=["alarm_tested","contact_posted","spill_kit","isolation_marked"]

static func data(model) -> Dictionary:
	if not model.s.has(KEY): model.s[KEY]={"wardens":[],"first_aiders":[],"alarm_tested":false,"contact_posted":false,"spill_kit":false,"isolation_marked":false,"runs":[]}
	return model.s[KEY]

static func assign(model, role: String, worker: int) -> String:
	if role not in ["wardens","first_aiders"]: return "Choose warden or first aider."
	if worker<0 or worker>=model.s.workers.size() or model.s.workers[worker].has("departed"): return "Choose a worker on the crew."
	var list: Array=data(model)[role]
	if worker in list: return "Already named."
	if list.size()>=MAX_PEOPLE: return "Enough people are named."
	list.append(worker)
	return "%s named." % model.s.workers[worker].name

static func prepare(model, flag: String, done: bool) -> String:
	if flag not in FLAGS: return "Choose a preparation step."
	data(model)[flag]=done
	return "Preparation recorded."

static func route_clear(model) -> bool:
	var book: Dictionary=model.s.get(Hazards.KEY,{})
	if book.get("egress",[]).is_empty(): return false
	return not Hazards.preflight(model).any(func(w): return w.check in ["egress","envelope"])

static func anyone_present(model, list: Array) -> bool:
	return list.any(func(worker): return Safety.present(model,int(worker)))

## Whether each need is met now, read from the live floor and crew.
static func readiness(model, scenario: String) -> Dictionary:
	var d: Dictionary=data(model)
	var met: Dictionary={}
	for need in SCENARIOS[scenario].needs:
		match need:
			"alarm": met[need]=bool(d.alarm_tested)
			"warden": met[need]=anyone_present(model,d.wardens)
			"route": met[need]=route_clear(model)
			"spill_kit": met[need]=bool(d.spill_kit)
			"first_aider": met[need]=anyone_present(model,d.first_aiders)
			"contact": met[need]=bool(d.contact_posted)
			"isolation": met[need]=bool(d.isolation_marked)
	return met

## Run the drill now. Records the gaps and the response time; changes nothing else.
static func run(model, scenario: String) -> String:
	if scenario not in SCENARIOS: return "Choose a drill scenario."
	var d: Dictionary=data(model)
	if d.runs.size()>=MAX_RUNS: return "The drill record is full."
	var met: Dictionary=readiness(model,scenario)
	var gaps: Array=met.keys().filter(func(need): return not met[need])
	var seconds: int=int(SCENARIOS[scenario].seconds)+GAP_SECONDS*gaps.size()
	d.runs.append({"scenario":scenario,"minute":int(model.s.minute),"gaps":gaps,"seconds":seconds})
	if gaps.size()==1: return "Drill run: 1 gap, response took %d seconds." % seconds
	return "Drill run: %d gaps, response took %d seconds." % [gaps.size(),seconds]

## What the last run of the scenario found, the fix for each gap, and what changed since the run before.
static func debrief(model, scenario: String) -> Dictionary:
	var runs: Array=data(model).runs.filter(func(r): return r.scenario==scenario)
	if runs.is_empty(): return {}
	var last: Dictionary=runs[-1]
	var lines: Array=last.gaps.map(func(gap): return {"gap":gap,"found":GAPS[gap].found,"fix":GAPS[gap].fix})
	var closed: Array=[]
	if runs.size()>1: closed=runs[-2].gaps.filter(func(gap): return gap not in last.gaps)
	return {"scenario":scenario,"title":SCENARIOS[scenario].title,"seconds":int(last.seconds),"gaps":lines,"closed":closed,
		"summary":"No gaps found. Keep running drills." if last.gaps.is_empty() else "Each gap has a fix to make before the next drill."}

## Saves from before somebody who leaves gave up their place, at the site in view and at every other one.
static func migrate(state: Dictionary) -> void:
	if not valid_state(state): return # the save is refused anyway
	var parked=state.get("sites",{}).get("parked",{}) if state.get("sites",{}) is Dictionary else {}
	for floor in [state]+(parked.values().map(func(site): return site.get("floor",{}) if site is Dictionary else {}) if parked is Dictionary else []):
		if not floor is Dictionary or not floor.has(KEY) or not floor.get("workers") is Array or not valid_state(floor.merged({"minute":state.minute})): continue
		for role in ["wardens","first_aiders"]:
			floor[KEY][role]=floor[KEY][role].filter(func(at): return not (floor.workers[int(at)] is Dictionary and floor.workers[int(at)].has("departed")))

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var d=state[KEY]
	if not d is Dictionary: return false
	for flag in FLAGS:
		if not d.get(flag) is bool: return false
	for role in ["wardens","first_aiders"]:
		var list=d.get(role)
		if not list is Array or list.size()>MAX_PEOPLE or list.any(func(w): return not Units.whole(w,0,state.workers.size()-1)): return false
	if not d.get("runs") is Array or d.runs.size()>MAX_RUNS: return false
	for r in d.runs:
		if not r is Dictionary or r.get("scenario") not in SCENARIOS or not Units.whole(r.get("minute"),0,int(state.minute)): return false
		if not r.get("gaps") is Array or r.gaps.any(func(g): return g not in SCENARIOS[r.scenario].needs): return false
		if not Units.whole(r.get("seconds"),0,3600): return false
	return true
