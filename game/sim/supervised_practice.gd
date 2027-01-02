extends RefCounted

const PRACTICE_MINUTES=20
## ACC-255, PX-046: sign-off windows allocate learner and assessor time, warn about
## conflicts and record completion or a missed window in the roster record and the shift history.
const SIGN_OFF_MINUTES=10
const MAX_HISTORY=12
const ShiftEvents=preload("res://game/sim/shift_events.gd")
const RoomAbilities=preload("res://game/sim/room_abilities.gd")
const People=preload("res://game/sim/people.gd")
const Units=preload("res://game/sim/units.gd")
const Chances=preload("res://game/sim/chances.gd")
const Lost=preload("res://game/sim/lost_experience.gd")

static func start(model, index: int) -> String:
	if model.shift_ended() or not worker_index(model.s.workers,index):
		return "Select a learner during an open shift."
	var learner: Dictionary=model.s.workers[index]
	if ready(learner): return "This learner is ready for sign-off."
	if not available(model,learner) or learner.has("mentoring_partner"):
		return "Choose an available learner."
	if model.workplace_stages().all(func(kind): return kind in learner.skills): return "This worker already covers all processes."
	# #1623: what would go with somebody under notice is learned from that person, and from nobody else.
	var last_chance: Dictionary={}
	for at in model.s.workers.size():
		if at!=index and not model.s.workers[at].has("departed") and model.s.workers[at].get("wellbeing",{}).has("notice"):
			for kind in Lost.only(model,at): last_chance.get_or_add(int(kind),[]).append(at)
	var leaving: Array=range(model.s.workers.size()).filter(func(at): return last_chance.values().any(func(few): return at in few))
	var mentors: Array=leaving+range(model.s.workers.size()).filter(func(at): return at not in leaving)
	var open: Array=model.training_gaps(learner)
	var gaps: Array=open.filter(func(kind): return last_chance.has(int(kind)))+open.filter(func(kind): return not last_chance.has(int(kind)))
	for turn in mentors.size()*2: # the last chances first, then the rest
		var mentor_index: int=mentors[turn%mentors.size()]
		if turn==mentors.size():
			# Somebody who is here but busy is worth a few minutes; nobody waits for a person who is away.
			var here: Array=model.ShiftPreparation.crew(model)
			for kind in gaps: for at in last_chance.get(int(kind),[]): if at in here: return wait_text(model,at)
		var mentor: Dictionary=model.s.workers[mentor_index]
		if mentor_index==index or mentor.has("mentoring_partner"): continue
		for kind in gaps.filter(func(gap): return last_chance.has(int(gap))==(turn<mentors.size())):
			if mentor_index not in last_chance.get(int(kind),[mentor_index]): continue
			if not model.available_for_assignment(mentor,kind): continue
			learner.practice={"kind":kind,"mentor":mentor_index,"remaining":PRACTICE_MINUTES}
			learner.training=PRACTICE_MINUTES
			learner.train_kind=kind
			learner.task="Training"
			mentor.practice_learner=index
			mentor.training=PRACTICE_MINUTES
			mentor.train_kind=-2
			mentor.task="Mentoring"
			model.log_event("%s began supervised %s practice with %s." % [learner.name,model.TYPES[kind],mentor.name])
			RoomAbilities.note_training(model,learner,PRACTICE_MINUTES)
			Chances.mark(model,learner,"training")
			return "%s and %s are assigned to %dm of %s practice. Sign-off follows." % [
				learner.name,mentor.name,PRACTICE_MINUTES,model.TYPES[kind]]
	for kind in gaps: if last_chance.has(int(kind)): return wait_text(model,last_chance[int(kind)][0])
	return "No available qualified mentor."

static func wait_text(model, at: int) -> String: return "Only %s can show this, and is busy now. Try again in a few minutes." % model.s.workers[at].name

static func advance(model) -> void:
	for learner in model.s.workers:
		var window=learner.get("sign_off_window",{})
		if window is Dictionary and not window.is_empty() and int(model.s.minute)>=int(window.end):
			record_history(model,learner,window,"missed",false,str(model.s.workers[int(window.assessor)].name))
			learner.erase("sign_off_window")
	for learner in model.s.workers:
		var practice: Dictionary=learner.get("practice",{})
		if int(practice.get("remaining",0))<=0: continue
		var mentor: Dictionary=model.s.workers[practice.mentor]
		if not present(model,learner) or not present(model,mentor): continue
		practice.remaining-=RoomAbilities.training_step(model,int(practice.remaining))
		learner.training=practice.remaining
		mentor.training=practice.remaining
		if practice.remaining==0:
			learner.task="Available"
			learner.train_kind=-1
			mentor.task="Available"
			mentor.train_kind=-1
			model.Wellbeing.remember(model,mentor,"coached",int(practice.kind),int(mentor.practice_learner))
			mentor.erase("practice_learner")
			model.log_event("%s completed supervised %s practice and is ready for sign-off." % [
				learner.name,model.TYPES[practice.kind]])

static func sign_off(model, learner_index: int, mentor_index: int) -> String:
	var workers: Array=model.s.workers
	if model.shift_ended() or not worker_index(workers,learner_index): return "Choose a learner during an open shift."
	var learner: Dictionary=workers[learner_index]
	if not ready(learner): return "Complete supervised practice before sign-off."
	if not available(model,learner): return "The learner must be available for sign-off."
	if mentor_index not in eligible_signers(model,learner_index): return "Choose an available reviewer qualified in this process."
	var mentor: Dictionary=workers[mentor_index]
	var kind: int=learner.practice.kind
	var window: Dictionary=learner.get("sign_off_window",{})
	if not window.is_empty():
		var in_window: bool=int(window.assessor)==mentor_index and int(window.start)<=int(model.s.minute) and int(model.s.minute)<int(window.end)
		record_history(model,learner,window,"completed",in_window,mentor.name)
		learner.erase("sign_off_window")
	learner.skills.append(kind)
	var teacher: Dictionary=workers[int(learner.practice.mentor)] if int(learner.practice.mentor)>=0 else {}
	if not teacher.is_empty() and Lost.on(model) and Lost.mastered(model,teacher,kind): learner.get_or_add(Lost.LEARNED,{})[str(kind)]=str(teacher.name)
	model.Wellbeing.remember(model,learner,"qualified",kind)
	learner.erase("practice")
	model.s.training+=1
	var message="%s signed off %s for %s." % [mentor.name,learner.name,model.TYPES[kind]]
	model.log_event(message)
	return message

static func eligible_signers(model, learner_index: int) -> Array[int]:
	var candidates: Array[int]=[]
	if not worker_index(model.s.workers,learner_index): return candidates
	var learner: Dictionary=model.s.workers[learner_index]
	if not ready(learner): return candidates
	for index in model.s.workers.size():
		if index!=learner_index and model.available_for_assignment(model.s.workers[index],learner.practice.kind):
			candidates.append(index)
	return candidates

static func summary(model, index: int) -> String:
	if not worker_index(model.s.workers,index): return ""
	var worker: Dictionary=model.s.workers[index]
	if worker.has("practice_learner"):
		return "Mentoring %s · %dm left" % [model.s.workers[worker.practice_learner].name,worker.training]
	if not worker.has("practice"): return ""
	var practice: Dictionary=worker.practice
	var process: String=model.TYPES[practice.kind]
	if ready(worker): return "%s · ready for sign-off" % process
	return "%s practice with %s · %dm left" % [process,model.s.workers[practice.mentor].name,practice.remaining]

static func ready(worker: Dictionary) -> bool:
	return worker.has("practice") and worker.practice.remaining==0

static func is_active(worker: Dictionary) -> bool:
	return worker.has("practice_learner") or (worker.has("practice") and worker.practice.remaining>0)

static func available(model, worker: Dictionary) -> bool:
	return not model.routed_worker_reserved(worker) and worker.job<0 and worker.task not in ["Dock duty","Inbound dock duty","Equipment duty"] and worker.training==0 and worker.get("break_until",0)<=model.s.minute and present(model,worker)

static func present(model, worker: Dictionary) -> bool:
	return model.within_worker_calendar(worker) and worker.get("trial_absence_until",0)<=model.s.minute

static func valid(state: Dictionary, skill_count: int) -> bool:
	var workers: Array=state.workers
	if not valid_windows(state,skill_count): return false
	for index in workers.size():
		var worker: Dictionary=workers[index]
		if worker.has("practice") and not valid_learner(workers,index,skill_count): return false
		if worker.has("practice_learner"):
			var learner=worker.practice_learner
			if not worker_index(workers,learner) or learner==index: return false
			var practice=workers[int(learner)].get("practice")
			if not practice is Dictionary or practice.get("mentor")!=index or not Units.whole(practice.get("remaining"),1,PRACTICE_MINUTES):
				return false
	return true

static func valid_learner(workers: Array, index: int, skill_count: int) -> bool:
	var learner: Dictionary=workers[index]
	var practice=learner.practice
	if not practice is Dictionary or not Units.whole(practice.get("kind"),0,skill_count-1) \
		or not Units.whole(practice.get("mentor"),-1,workers.size()-1) or practice.mentor==index \
		or not Units.whole(practice.get("remaining"),0,PRACTICE_MINUTES):
		return false
	if int(practice.mentor)<0: return practice.remaining==0 and practice.kind not in learner.skills # the mentor works at another site now
	var mentor: Dictionary=workers[int(practice.mentor)]
	if practice.kind in learner.skills or practice.kind not in mentor.skills: return false
	if practice.remaining==0: return mentor.get("practice_learner",-1)!=index and not learner.has("mentoring_partner")
	return mentor.get("practice_learner",-1)==index and learner.job<0 and mentor.job<0 \
		and learner.training==practice.remaining and mentor.training==practice.remaining \
		and learner.train_kind==practice.kind and mentor.train_kind==-2 \
		and learner.task=="Training" and mentor.task=="Mentoring" \
		and not learner.has("mentoring_partner") and not mentor.has("mentoring_partner")

static func worker_index(workers: Array, value) -> bool:
	return Units.whole(value,0,workers.size()-1)

# ---------------------------------------------------------------- Sign-off windows

## Allocate a window for the learner and an assessor qualified in the practice process. The window
## is booked even with conflicts so the player can decide; each conflict is returned as a warning.
static func schedule_sign_off(model, learner_index: int, assessor_index: int, start_at: int, minutes: int=SIGN_OFF_MINUTES) -> Dictionary:
	var workers: Array=model.s.workers
	if not worker_index(workers,learner_index) or not workers[learner_index].has("practice"):
		return {"ok":false,"text":"Choose a learner in supervised practice.","warnings":[]}
	var learner: Dictionary=workers[learner_index]
	var kind: int=int(learner.practice.kind)
	if not worker_index(workers,assessor_index) or assessor_index==learner_index or kind not in workers[assessor_index].skills or workers[assessor_index].has("departed"):
		return {"ok":false,"text":"Choose an assessor qualified in %s." % model.TYPES[kind],"warnings":[]}
	if start_at<int(model.s.minute) or minutes<1 or minutes>60:
		return {"ok":false,"text":"Sign-off windows start now or later and last 1 to 60 minutes.","warnings":[]}
	var end: int=start_at+minutes
	learner.erase("sign_off_window")   # a new booking replaces the learner's earlier window
	var warnings: Array=window_conflicts(model,learner_index,assessor_index,start_at,end)
	learner.sign_off_window={"assessor":assessor_index,"kind":kind,"start":start_at,"end":end}
	var text: String="%s's %s sign-off with %s booked for %dm–%dm." % [learner.name,model.TYPES[kind],workers[assessor_index].name,start_at,end]
	if not warnings.is_empty(): text+=" Conflicts: "+"; ".join(warnings)+"."
	model.log_event(text)
	return {"ok":true,"text":text,"warnings":warnings}

static func window_conflicts(model, learner_index: int, assessor_index: int, start_at: int, end: int) -> Array:
	var workers: Array=model.s.workers
	var learner: Dictionary=workers[learner_index]
	var warnings: Array=[]
	var practice: Dictionary=learner.practice
	if int(practice.remaining)>0 and int(model.s.minute)+int(practice.remaining)>start_at:
		warnings.append("practice ends at minute %d, after the window opens" % (int(model.s.minute)+int(practice.remaining)))
	for pair in [[learner_index,"learner"],[assessor_index,"assessor"]]:
		var worker: Dictionary=workers[int(pair[0])]
		for minute in range(start_at,end):
			var why: String=People.absence_reason(model,worker,minute)
			if why=="training" and int(pair[0])==learner_index: continue
			if why=="reserved: sign-off window" and int(pair[0])==learner_index: continue
			if not why.is_empty():
				warnings.append("%s (%s) %s at minute %d" % [worker.name,pair[1],why,minute])
				break
	for index in workers.size():
		var other=workers[index].get("sign_off_window",{})
		if index==learner_index or not other is Dictionary or other.is_empty(): continue
		if int(other.assessor)==assessor_index and int(other.start)<end and start_at<int(other.end):
			warnings.append("%s already assesses %s at %dm–%dm" % [workers[assessor_index].name,workers[index].name,int(other.start),int(other.end)])
	return warnings

static func record_history(model, learner: Dictionary, window: Dictionary, result: String, in_window: bool, assessor: String) -> void:
	var history: Array=learner.get("sign_off_history",[])
	history.append({"kind":int(window.kind),"assessor":assessor,"start":int(window.start),"end":int(window.end),"result":result,"minute":int(model.s.minute),"in_window":in_window})
	if history.size()>MAX_HISTORY: history=history.slice(history.size()-MAX_HISTORY)
	learner.sign_off_history=history
	var text: String
	if result=="missed": text="%s missed the %s sign-off window %dm–%dm with %s. Book another window." % [learner.name,model.TYPES[int(window.kind)],int(window.start),int(window.end),assessor]
	else: text="%s completed %s sign-off with %s %s." % [learner.name,model.TYPES[int(window.kind)],assessor,"in the booked window" if in_window else "outside the booked window"]
	model.log_event(text)
	ShiftEvents.append(model.s,text)

static func valid_windows(state: Dictionary, skill_count: int) -> bool:
	var workers: Array=state.workers
	for index in workers.size():
		var worker: Dictionary=workers[index]
		if worker.has("sign_off_window"):
			var window=worker.sign_off_window
			if not window is Dictionary or not worker_index(workers,window.get("assessor")) or int(window.assessor)==index: return false
			if not Units.whole(window.get("kind"),0,skill_count-1) or not Units.whole(window.get("start"),0,2147483647) or not Units.whole(window.get("end"),int(window.get("start",0))+1,int(window.get("start",0))+60): return false
			var practice=worker.get("practice")
			if not practice is Dictionary or int(practice.get("kind",-1))!=int(window.kind): return false
		if worker.has("sign_off_history"):
			var history=worker.sign_off_history
			if not history is Array or history.size()>MAX_HISTORY: return false
			for entry in history:
				if not entry is Dictionary or not Units.whole(entry.get("kind"),0,skill_count-1) or not entry.get("assessor") is String: return false
				if not Units.whole(entry.get("start"),0,2147483647) or not Units.whole(entry.get("end"),int(entry.get("start",0))+1,2147483647) or not Units.whole(entry.get("minute"),0,int(state.minute)): return false
				if entry.get("result") not in ["completed","missed"] or not entry.get("in_window") is bool: return false
	return true
