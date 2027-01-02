extends RefCounted
## #1624: thanks for good work. The supervisor names something the game really recorded and says what it did for somebody, in front of
## the crew or alone. Each person likes one of the two. What was said stays with the person, as workers[i].thanks = {"likes", "known",
## "said": [{"shift", "minute", "deed": {"kind", "ref", "name"}, "why", "place", "heard", "answer"}]}, so it moves with them to another site.
## Nothing here is a score. A thank-you that landed changes one thing, a week later: the person dares to ask for a step they cannot do
## yet, and has watched others do it by then, so the practice is shorter. Minutes and shifts are game assumptions.
const Units=preload("res://game/sim/units.gd")
const Prep=preload("res://game/sim/shift_preparation.gd")
const Practice=preload("res://game/sim/supervised_practice.gd")
const WeekPromises=preload("res://game/sim/week_promises.gd")
const KEY="thanks"
## By roster place, never by name, as the ambitions in crew_wellbeing.gd.
const PREFERENCES=["private","public","public","private","public","private","private","public","private","public"]
const KINDS=["order","help","spoke","idea","vague"]
const WHYS=["helped","better","none"]
const PLACES=["public","private"]
const ANSWERS=["","yes","no"]
const VAGUE={"kind":"vague","ref":0,"name":""} ## "good work", and nothing that was good
const TALK_MINUTES=2
const LATER=WeekPromises.SHIFTS
const WATCHED=5 ## minutes of practice that are not needed any more
const MAX_SAID=20
const MAX_NAME=200

static func said(model, who: int) -> Array: return model.s.workers[who].get(KEY,{}).get("said",[])
static func knows(model, who: int) -> bool: return model.s.workers[who].get(KEY,{}).get("known",false)
static func thanked_today(model, who: int) -> bool: return said(model,who).any(func(rec): return int(rec.shift)==Prep.shift(model))

static func book(model, who: int) -> Dictionary:
	return model.s.workers[who].get_or_add(KEY,{"likes":PREFERENCES[who%PREFERENCES.size()],"known":false,"said":[]})

## What this person did in this shift or the one before, from the records of the shop: nothing is made up to praise somebody.
static func deeds(model, who: int) -> Array:
	var found: Array=[]
	var shift: int=Prep.shift(model)
	var since: int=int(model.s.business.get("last_start",int(model.shift_start())-model.SHIFT_LENGTH))
	var name: String=str(model.s.workers[who].name)
	for job in model.s.jobs:
		if int(job.get("last_operator",-1))==who and int(job.finished)>=maxi(0,since) and int(job.finished)<=int(job.due) and not job.has("returned_at") and not job.has("replaced_by") and is_same(model.SiteMarket.floor_of(model.s,job),model.s):
			found.append({"kind":"order","ref":int(job.id),"name":""})
	for event in model.s.workers[who].get("wellbeing",{}).get("career",[]):
		if event.event=="coached" and int(event.shift)>=shift-1: found.append({"kind":"help","ref":int(event.kind),"name":str(model.s.workers[int(event.peer)].name)})
	for report in model.s.get("safety_reports",{}).get("reports",[]):
		if int(report.by)==who and int(report.minute)>=since and int(report.station)<model.s.stations.size(): found.append({"kind":"spoke","ref":int(report.id),"name":str(model.station_name(model.s.stations[int(report.station)]))})
	for idea in model.s.get("improvements",[]): # the manager asks for ideas, so one counts once it was tried and measured
		if idea.worker==name and idea.status=="measured" and int(model.s[model.Wellbeing.Projects.KEY][int(idea.project)].steps.back().minute)>=since: found.append({"kind":"idea","ref":int(idea.id),"name":str(idea.text)})
	return found.filter(func(deed): return not said(model,who).any(func(rec): return rec.deed.kind==deed.kind and int(rec.deed.ref)==deed.ref and rec.deed.name==deed.name))

## Whether the records show that this deed did something for somebody.
static func supports(model, who: int, deed: Dictionary) -> bool:
	match deed.kind:
		"order": return true # deeds() names only those in time that the customer kept
		"help": return model.s.workers[who].wellbeing.career.any(func(event): return event.event=="coached" and int(event.kind)==deed.ref and model.s.workers[int(event.peer)].name==deed.name and model.s.workers[int(event.peer)].skills.has(deed.ref))
		"spoke":
			var report: Dictionary=model.SafetyIncidents.find_report(model,deed.ref)
			return report.has("investigation") or not report.history.is_empty()
		"idea": return model.Wellbeing.idea_result(model,deed.ref).improved
	return false

static func refusal(model, who: int) -> String:
	if not model.s.has("business"): return "You can thank your crew in a running business."
	if model.shift_ended(): return "Start a shift first."
	return "" if who in Prep.crew(model) else "Choose somebody who is here."

static func ask(model, who: int) -> String:
	var no: String=refusal(model,who)
	if no=="": book(model,who).known=true
	return no

## Who hears it: everybody here, or only this person. All of them stop for it.
static func listeners(model, who: int, place: String) -> Array:
	return Prep.crew(model) if place=="public" else [who]

## "" when it was said, else why not.
static func say(model, who: int, deed: Dictionary, why: String, place: String) -> String:
	var no: String=refusal(model,who)
	if no!="": return no
	if why not in WHYS or place not in PLACES or not (deed==VAGUE or deed in deeds(model,who)): return "Choose something that this person really did."
	if why=="helped" and not supports(model,who,deed): return "The records do not show yet what this did for somebody."
	if thanked_today(model,who): return "You have thanked this person in this shift. Once is enough."
	var people: Array=listeners(model,who,place)
	if place=="public" and people.size()<2: return "Nobody else is here to hear it."
	var mine: Dictionary=book(model,who)
	var rec: Dictionary={"shift":Prep.shift(model),"minute":int(model.s.minute),"deed":deed.duplicate(),"why":why,"place":place,"heard":people.size()-1,"answer":""}
	mine.said.append(rec)
	if seen(model.s.workers[who],rec).get_slice("_",1) in ["right","wrong"]: mine.known=true # the face says it
	if mine.said.size()>MAX_SAID: mine.said.pop_front()
	Prep.leave_floor(model,people,TALK_MINUTES)
	model.log_event(("You thanked %s in front of the crew." if place=="public" else "You thanked %s in private.") % model.s.workers[who].name)
	return ""

## What could be seen afterwards, as the key of a text in recognition_ui.gd.
static func seen(worker: Dictionary, rec: Dictionary) -> String:
	if rec.deed.kind=="vague": return "vague"
	if rec.why=="better": return "better_"+rec.place
	if rec.why=="none": return "no_reason"
	return rec.place+("_right" if rec.place==worker[KEY].likes else "_wrong")

static func landed(worker: Dictionary, rec: Dictionary) -> bool: return seen(worker,rec).ends_with("_right")

## People who ask for something they would not have asked for without an earlier thank-you: [{"who", "said": the record}].
static func offers(model) -> Array:
	var found: Array=[]
	if not model.s.has("business") or model.shift_ended(): return found
	for who in Prep.crew(model):
		var worker: Dictionary=model.s.workers[who]
		if worker.has("practice") or worker.has("practice_learner") or model.training_gaps(worker).is_empty(): continue
		for rec in said(model,who):
			if rec.answer=="" and landed(worker,rec) and Prep.shift(model)>=int(rec.shift)+LATER:
				found.append({"who":who,"said":rec})
				break
	return found

## Your answer to the wish. A yes starts the supervised practice that every learner gets; "" when it was done, else why not.
static func answer(model, who: int, yes: bool) -> String:
	var open: Array=offers(model).filter(func(offer): return offer.who==who)
	if open.is_empty(): return "Nobody is waiting for an answer."
	var worker: Dictionary=model.s.workers[who]
	if yes:
		var started: String=Practice.start(model,who)
		if not worker.has("practice"): return started
		var practice: Dictionary=worker.practice
		practice.remaining=int(practice.remaining)-WATCHED
		worker.training=practice.remaining
		model.s.workers[int(practice.mentor)].training=practice.remaining
	for rec in said(model,who): if rec.answer=="": rec.answer="yes" if yes else "no" # one wish for every thank-you up to now
	return ""

static func valid_state(state: Dictionary) -> bool:
	for worker in state.workers:
		if not worker.has(KEY): continue
		var mine=worker[KEY]
		if not mine is Dictionary or mine.get("likes") not in PLACES or not mine.get("known") is bool or not mine.get("said") is Array or mine.said.size()>MAX_SAID: return false
		if not state.get("business") is Dictionary or not mine.said.all(func(rec): return valid_record(rec,state)): return false
	return true

static func valid_record(rec, state: Dictionary) -> bool:
	return rec is Dictionary and Units.whole(rec.get("shift"),1,int(state.business.get("shift",1))) and Units.whole(rec.get("minute"),0,int(state.minute)) \
		and rec.get("why") is String and rec.why in WHYS and rec.get("place") is String and rec.place in PLACES and rec.get("answer") is String and rec.answer in ANSWERS \
		and Units.whole(rec.get("heard"),0,1000) and rec.get("deed") is Dictionary and rec.deed.get("kind") is String and rec.deed.kind in KINDS \
		and Units.whole(rec.deed.get("ref"),0,1000000) and rec.deed.get("name") is String and rec.deed.name.length()<=MAX_NAME
