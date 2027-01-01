extends RefCounted
## #107: teach a job in four steps (prepare, present, try out, follow up) on top of supervised practice.
## Each step adds skill points toward a capability bounded by the learner's experience and the
## workload of both people. Qualification is still the one existing sign-off; skipped steps instead
## leave the learner slower on their own for their next batches (a delayed cost). Original mechanics
## and wording; fictional balance numbers, not a model of real training outcomes.

const Practice=preload("res://game/sim/supervised_practice.gd")
const Units=preload("res://game/sim/units.gd")
const KEY="leadership"
const STEPS=["prepare","present","tryout","follow_up"]
const GAIN={"prepare":15,"present":25,"tryout":35,"follow_up":25}
const START={"prepare":0,"present":2,"tryout":6,"follow_up":16}   # elapsed practice minutes a step may begin at
const LABEL={"prepare":"Prepare the learner and the work area","present":"Present: show and explain the job","tryout":"Try-out: learner does it, mentor corrects","follow_up":"Follow-up: check them again on their own"}
const MAX_SLOWDOWN=30       # percent extra processing when nothing was taught
const RAMP_BATCHES=10       # batches the gap in teaching keeps costing time

static func section(model) -> Dictionary:
	if not model.s.has(KEY): model.s[KEY]={}
	return model.s[KEY]

static func records(model) -> Dictionary:
	var data: Dictionary=section(model)
	if not data.has("teach"): data.teach={}
	return data.teach

static func record_for(model, learner: int, kind: int) -> Dictionary:
	return records(model).get("%d:%d" % [learner,kind],{})

static func active_record(model, learner: int) -> Dictionary:
	var worker: Dictionary=model.s.workers[learner]
	if not worker.has("practice"): return {}
	return record_for(model,learner,int(worker.practice.kind))

## Start supervised practice (the existing reservation) and open the step record.
static func begin(model, learner: int) -> String:
	var text: String=Practice.start(model,learner)
	var worker: Dictionary=model.s.workers[learner]
	if not worker.has("practice") or not record_for(model,learner,int(worker.practice.kind)).is_empty(): return text
	records(model)["%d:%d" % [learner,int(worker.practice.kind)]]={"learner":learner,"mentor":int(worker.practice.mentor),"kind":int(worker.practice.kind),
		"steps":{},"gain":0,"ramp":0,"started":int(model.s.minute)}
	return text

## Skill ceiling from experience (processes already known), minus workload (fatigue of both people).
static func capability_cap(model, learner: int) -> int:
	var worker: Dictionary=model.s.workers[learner]
	var mentor: Dictionary=model.s.workers[int(worker.practice.mentor)] if worker.has("practice") and int(worker.practice.mentor)>=0 else {}
	var load_points: int=int(worker.get("wellbeing",{}).get("fatigue",0))/20+int(mentor.get("wellbeing",{}).get("fatigue",0))/40
	return clampi(40+20*worker.skills.size()-load_points,10,100)

static func step(model, learner: int, name: String) -> Dictionary:
	if learner<0 or learner>=model.s.workers.size() or name not in STEPS: return {"ok":false,"text":"Choose a learner and one of the four teaching steps."}
	var worker: Dictionary=model.s.workers[learner]
	var rec: Dictionary=active_record(model,learner)
	if rec.is_empty(): return {"ok":false,"text":"Begin supervised teaching first."}
	if rec.steps.has(name): return {"ok":false,"text":"That step is already done; repeating it adds nothing."}
	var elapsed: int=Practice.PRACTICE_MINUTES-int(worker.practice.remaining)
	if elapsed<int(START[name]): return {"ok":false,"text":"%s starts after %d practice minutes (%d so far)." % [LABEL[name],START[name],elapsed]}
	var cap: int=capability_cap(model,learner)
	var before: int=int(rec.gain)
	rec.gain=mini(cap,before+int(GAIN[name]))
	rec.steps[name]=elapsed
	var text: String="%s: %s (+%d of %d possible, capability %d/%d)." % [worker.name,LABEL[name],rec.gain-before,GAIN[name],rec.gain,cap]
	model.log_event(text)
	return {"ok":true,"text":text}

static func missing(rec: Dictionary) -> Array:
	return STEPS.filter(func(name): return not rec.steps.has(name))

## Percent of extra processing time this learner still costs per batch on a taught process (0 when finished).
static func slowdown_percent(rec: Dictionary) -> int:
	return ceili((100-int(rec.gain))*MAX_SLOWDOWN/100.0)

## Called from crew_wellbeing.processing_adjustment: extra minutes while the learner works alone on a taught process.
static func extra_minutes(model, index: int, base: int) -> int:
	var worker: Dictionary=model.s.workers[index]
	if worker.station<0: return 0
	var rec: Dictionary=record_for(model,index,int(model.s.stations[worker.station].kind))
	if rec.is_empty() or int(rec.kind) not in worker.skills or rec.get("done",false): return 0
	if int(rec.ramp)==0: rec.ramp=RAMP_BATCHES   # first independent batch starts the count
	rec.ramp=int(rec.ramp)-1
	if int(rec.ramp)==0: rec.done=true
	var percent: int=slowdown_percent(rec)
	if percent<=0: return 0
	var added: int=maxi(1,ceili(base*percent/100.0))
	model.log_event("%s works alone after teaching that skipped %s: +%dm." % [worker.name,", ".join(missing(rec)).replace("_"," ") if not missing(rec).is_empty() else "part of the job",added])
	return added

## Process, outcome, achievement and verified competency are reported apart on purpose.
static func assessment(model, learner: int) -> Dictionary:
	var rec: Dictionary=active_record(model,learner)
	if rec.is_empty():
		for key in records(model):
			if int(records(model)[key].learner)==learner: rec=records(model)[key]
	if rec.is_empty(): return {}
	return {"process":"%d of 4 steps done%s" % [rec.steps.size(),"" if missing(rec).is_empty() else " (missing "+", ".join(missing(rec)).replace("_"," ")+")"],
		"outcome":"capability %d/100, %d%% slower alone for %d batches" % [rec.gain,slowdown_percent(rec),RAMP_BATCHES],
		"achievement":"Game achievement is recorded separately from this assessment.",
		"competency":"Not verified: in-game teaching is practice, not certification of a real person's competence."}

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.has(KEY): return true
	var data=state[KEY]
	if not data is Dictionary: return false
	var teach=data.get("teach",{})
	if not teach is Dictionary or teach.size()>64: return false
	var workers: int=state.get("workers",[]).size()
	for key in teach:
		var rec=teach[key]
		if not rec is Dictionary or not Units.whole(rec.get("learner"),0,workers-1) or not Units.whole(rec.get("mentor"),0,workers-1): return false
		if not Units.whole(rec.get("kind"),0,16) or key!="%d:%d" % [int(rec.learner),int(rec.kind)]: return false
		if not Units.whole(rec.get("gain"),0,100) or not Units.whole(rec.get("ramp"),0,RAMP_BATCHES) or not rec.get("steps") is Dictionary: return false
		for name in rec.steps:
			if name not in STEPS or not Units.whole(rec.steps[name],0,Practice.PRACTICE_MINUTES): return false
	return true
