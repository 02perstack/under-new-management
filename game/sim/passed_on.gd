extends RefCounted
## #1580: a shift that one learner leaves to another. The file is a portable save whose state carries the note, so the second learner starts from
## the real floor. The writer picks what each line is about from everything on the floor and is never told what is wrong: `facts` are taken
## down in secret. A fact without a line is found on the first round, FOUND_AFTER minutes into the second learner's time, and is news then.
## Whether a line says something true and useful is for people to judge; the record only knows what it was about.
## state.passed_on = {"from", "minute", "lines": [{"about", "text"}], "facts": [{"kind", "ref", "text", "about": [subjects], "job": [], "found", "over"}], "opened"}

const Units=preload("res://game/sim/units.gd")
const Daily=preload("res://game/sim/daily_management.gd")
const Handover=preload("res://game/sim/handover.gd")
const KEY="passed_on"
const FOUND_AFTER=10
const MAX_LINES=8
const MAX_TEXT=200
const MAX_NAME=40
const FLOOR="floor:0" ## the shop as a whole
const KINDS=["breakdown","safety","custody","action","late_risk","material","service_due","quality_hold","cash"]

static func data(state: Dictionary) -> Dictionary:
	return state.get(KEY,{})

## Everything a line can be about: [[subject, name]]. No entry says that something is wrong with it.
static func subjects(model) -> Array:
	var rows: Array=[[FLOOR,"The shop as a whole"]]
	for index in model.s.stations.size(): rows.append(["station:%d" % index,model.station_name(model.s.stations[index])])
	for job in model.s.jobs: if job.status!="Delivered" and not job.has("component_for"): rows.append(["job:%d" % int(job.id),"#%02d %s" % [int(job.id)+1,job.name]])
	if model.s.has("supply"): for kind in model.MATERIALS.size(): rows.append(["material:%d" % kind,model.MATERIALS[kind]])
	return rows

## What the next person needs to know now: the facts of the shift handover and the exceptions of the daily meeting.
static func needed(model) -> Array:
	var rows: Array=[]
	var add=func(kind: String, ref: String, text: String, about: Array) -> void:
		var job: Array=[]
		if ref.begins_with("job:"): job=[str(model.s.jobs[number(ref)].name),int(model.s.jobs[number(ref)].due)]
		rows.append({"kind":kind,"ref":ref,"text":text.left(300),"about":about,"job":job,"found":-1,"over":-1})
	for item in Daily.meeting(model).items:
		var about: Array=[item.ref] if not str(item.ref).begins_with("floor") else [FLOOR]
		if item.kind=="material": about.append("material:%d" % model.material_kind(model.s.jobs[number(item.ref)]))
		add.call(item.kind,item.ref,item.condition,about)
	for fact in Handover.facts(model):
		if fact.kind=="custody": add.call("custody",fact.key,fact.text,["material:%s" % str(fact.key).get_slice("|",1)])
		elif fact.kind=="action":
			var action: Dictionary=model.s.business.daily_actions.filter(func(row): return row.id==fact.action)[0]
			if not rows.any(func(row): return row.ref==action.ref): add.call("action",fact.action,fact.text,[action.ref] if not str(action.ref).begins_with("floor") else [FLOOR])
	return rows

static func number(ref: String) -> int:
	return ref.get_slice(":",1).to_int()

## Writes the note into the state that goes to the next learner. "" or why not.
static func write(model, from: String, lines: Array) -> String:
	if from.strip_edges().is_empty(): return "Write your name, so that the next person knows who left the note."
	var known: Array=subjects(model).map(func(row): return row[0])
	var kept: Array=[]
	for row in lines:
		var text: String=str(row.text).strip_edges().left(MAX_TEXT)
		if not text.is_empty() and row.about in known: kept.append({"about":row.about,"text":text})
	model.s[KEY]={"from":from.strip_edges().left(MAX_NAME),"minute":int(model.s.minute),"lines":kept.slice(0,MAX_LINES),"facts":needed(model),"opened":-1}
	return ""

static func written(note: Dictionary, fact: Dictionary) -> Array:
	return note.lines.filter(func(row): return row.about in fact.about)

## The second learner takes the shift: what the note names is known now.
static func open(model) -> void:
	var note: Dictionary=data(model.s)
	note.opened=int(model.s.minute)
	for fact in note.facts: if not written(note,fact).is_empty(): fact.found=note.opened

static func holds(model, fact: Dictionary) -> bool:
	if not fact.job.is_empty():
		var at: int=number(fact.ref)
		if at>=model.s.jobs.size() or [str(model.s.jobs[at].name),int(model.s.jobs[at].due)]!=fact.job: return false # a new shift has new orders
	match fact.kind:
		"custody": return str(fact.ref).get_slice("|",2).to_int()>int(model.s.minute)
		"action": return model.s.get("business",{}).get("daily_actions",[]).any(func(row): return row.id==fact.ref and row.state!="closed")
	return Daily.condition_holds(model,fact)

static func advance(model) -> void:
	var note: Dictionary=model.s[KEY]
	if int(note.opened)<0: return
	for fact in note.facts:
		if int(fact.found)<0 and int(model.s.minute)>=int(note.opened)+FOUND_AFTER:
			fact.found=int(model.s.minute)
			if int(fact.over)<0: model.log_event("Not in the handover note: %s" % fact.text)
		if int(fact.over)<0 and int(model.s.minute)%5==0 and not holds(model,fact): fact.over=int(model.s.minute)

## What was needed beside what was written: {"facts": [fact with "lines"], "extra": lines that no trouble asked for}.
static func compare(state: Dictionary) -> Dictionary:
	var note: Dictionary=data(state)
	return {"facts":note.facts.map(func(fact): return fact.merged({"lines":written(note,fact).map(func(row): return row.text)})),
		"extra":note.lines.filter(func(row): return not note.facts.any(func(fact): return row.about in fact.about)).map(func(row): return row.text)}

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var note=state[KEY]
	var minute: int=int(state.minute)
	if not note is Dictionary or note.size()!=5 or not short(note.get("from"),MAX_NAME) or not Units.whole(note.get("minute"),0,minute) or not Units.whole(note.get("opened"),-1,minute): return false
	if not note.get("lines") is Array or note.lines.size()>MAX_LINES or not note.get("facts") is Array or note.facts.size()>400: return false
	if not note.lines.all(func(row): return row is Dictionary and short(row.get("about"),60) and short(row.get("text"),MAX_TEXT)): return false
	return note.facts.all(func(fact): return fact is Dictionary and fact.get("kind") in KINDS and short(fact.get("ref"),60) and short(fact.get("text"),300) and Units.whole(fact.get("found"),-1,minute) and Units.whole(fact.get("over"),-1,minute) \
		and fact.get("about") is Array and fact.about.size()<=2 and fact.about.all(func(about): return short(about,60)) and fact.get("job") is Array and (fact.job.is_empty() or fact.job.size()==2 and short(fact.job[0],400) and Units.whole(fact.job[1],-2147483647,2147483647)))

static func short(text, limit: int) -> bool:
	return text is String and text.length()<=limit
