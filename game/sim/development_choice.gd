extends RefCounted

## PX-045 (sweep): before choosing, compare a paid course, supervised practice and deferral for
## one worker. Each option reports qualification timing, wage and course cost, lost production
## minutes (learner plus any mentor or assessor) and the shift coverage of the process before and
## after. The figures use the same constants the actions use (Model.train, SupervisedPractice).

const COURSE_MINUTES := 30
const COURSE_FEE := 300
const Practice = preload("res://game/sim/supervised_practice.gd")

static func compare(model, index: int) -> Dictionary:
	var workers: Array=model.s.workers
	if index<0 or index>=workers.size(): return {"error":"Select a worker."}
	var worker: Dictionary=workers[index]
	if worker.has("departed"): return {"error":"%s has left the company." % worker.name}
	var open: Array=model.workplace_stages().filter(func(stage): return stage not in worker.skills)
	if open.is_empty(): return {"error":"Already qualified for every process in this workplace."}
	var kind: int=open[0]
	var default_wage: float=0.0 if model.s.get("workplace",{}).get("custom_roster",false) else 0.5
	var learner_wage: float=float(worker.get("wage",default_wage))
	var mentor: int=practice_mentor(model,index,kind)
	var mentor_wage: float=float(workers[mentor].get("wage",default_wage)) if mentor>=0 else 0.0
	var coverage_now: int=coverage(model,kind,-1)
	var remaining: int=maxi(0,model.shift_start()+model.SHIFT_LENGTH-int(model.s.minute))
	var options: Array=[]
	var course_lost: int=COURSE_MINUTES
	options.append({"option":"course","label":"Paid course","process":model.TYPES[kind],
		"qualified_in":COURSE_MINUTES,"course_cost":COURSE_FEE,"wage_cost":roundi(learner_wage*COURSE_MINUTES),
		"lost_minutes":course_lost,"coverage_before":coverage_now,"coverage_after":coverage_now+1,
		"fits_shift":COURSE_MINUTES<=remaining,"affordable":model.s.cash>=COURSE_FEE,
		"blocked":course_blocker(model,worker)})
	var practice_minutes: int=Practice.PRACTICE_MINUTES
	var sign_off: int=Practice.SIGN_OFF_MINUTES
	options.append({"option":"practice","label":"Supervised practice","process":model.TYPES[kind],
		"qualified_in":practice_minutes+sign_off,"course_cost":0,
		"wage_cost":roundi(learner_wage*(practice_minutes+sign_off)+mentor_wage*practice_minutes+mentor_wage*sign_off),
		"lost_minutes":practice_minutes*2+sign_off*2,"mentor":workers[mentor].name if mentor>=0 else "",
		"coverage_before":coverage_now,"coverage_during":maxi(0,coverage_now-(1 if mentor>=0 else 0)),"coverage_after":coverage_now+1,
		"fits_shift":practice_minutes+sign_off<=remaining,"affordable":true,
		"blocked":"" if mentor>=0 else "No available qualified mentor."})
	options.append({"option":"defer","label":"Defer","process":model.TYPES[kind],
		"qualified_in":-1,"course_cost":0,"wage_cost":0,"lost_minutes":0,
		"coverage_before":coverage_now,"coverage_after":coverage_now,"fits_shift":true,"affordable":true,
		"blocked":"","risk":"single point of cover" if coverage_now<=1 else ""})
	return {"worker":worker.name,"process":model.TYPES[kind],"kind":kind,"options":options,"remaining_shift":remaining}

## Lines for a report or card, one per option, readable without colour.
static func lines(result: Dictionary) -> PackedStringArray:
	var out: PackedStringArray=[]
	if result.has("error"):
		out.append(result.error)
		return out
	for option in result.options:
		var timing: String="not qualified" if option.qualified_in<0 else "qualified in %dm" % option.qualified_in
		var text="%s · %s · $%d course · $%d wages · %dm lost · %s cover %d→%d" % [option.label,timing,option.course_cost,option.wage_cost,option.lost_minutes,option.process,option.coverage_before,option.coverage_after]
		if not option.blocked.is_empty(): text+=" · blocked: "+option.blocked
		elif not option.fits_shift: text+=" · runs past this shift"
		if option.get("risk","")!="": text+=" · "+option.risk
		out.append(text)
	return out

static func practice_mentor(model, index: int, kind: int) -> int:
	for mentor_index in model.s.workers.size():
		var mentor: Dictionary=model.s.workers[mentor_index]
		if mentor_index==index or mentor.has("mentoring_partner") or mentor.has("departed"): continue
		if model.available_for_assignment(mentor,kind): return mentor_index
	return -1

static func coverage(model, kind: int, excluding: int) -> int:
	var count := 0
	for i in model.s.workers.size():
		var w: Dictionary=model.s.workers[i]
		if i==excluding or w.has("departed"): continue
		if kind in w.skills and model.within_worker_calendar(w): count+=1
	return count

static func course_blocker(model, worker: Dictionary) -> String:
	if model.shift_ended(): return "Restart the shift to start training."
	if Practice.ready(worker): return "Sign off supervised practice before starting a course."
	if worker.job!=-1 or worker.training>0 or worker.get("break_until",0)>model.s.minute: return "Training requires an available worker."
	return ""
