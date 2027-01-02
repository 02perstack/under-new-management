extends RefCounted
## #1581: a mistake that came back in three cases, and the rule that the learner writes against it. Two sources: a clue of one kind that
## the learner marked as missed at a decision (decision_log.gd), and a kind of mistake in the lessons (mistake_kinds.gd). Rules are in the
## practice journal, one for each kind and learner (`rules`): {"by"?: learner_id of the record that was open, "kind": "clue/<category>" or "mistake/<id>", "text", "at", "kept": [{"run", "minute",
## "at"?, "kept"}]}. The learner says whether a rule about clues was kept. For a lesson rule the later answers say whether the mistake returned.
const Journal=preload("res://game/sim/practice_journal.gd")
const Log=preload("res://game/sim/decision_log.gd")
const Kinds=preload("res://game/sim/mistake_kinds.gd")
const REPEATS=3

static func rules() -> Array:
	return Journal.read().get("rules",[])

## The learner whose record is open. The journal belongs to the computer, so a rule carries this; `keep` writes a new record down, or
## its id would be another one the next time.
static func learner(keep: bool=false) -> String:
	var record=Journal.LearnerRecord.new()
	record.load_record()
	if keep and not FileAccess.file_exists(record.path): record.save_record()
	return str(record.data.learner_id)

static func mine(rule: Dictionary, me: String=learner()) -> bool:
	return rule.get("by","")==me

static func clue_kinds(clues: Array) -> Array:
	var out: Array=[]
	for clue in clues: if not "clue/"+clue.category in out: out.append("clue/"+clue.category)
	return out

## Each kind that came back in REPEATS different cases or more, the most frequent first: {"kind", "count"}. One decision counts once, one
## alert of a run counts once however long it stays open, and so does one lesson. A kind in `written` is no open pattern.
static func patterns(decisions: Array, events: Array, written: Array) -> Array:
	var cases:={}
	var met:={} # kind and run -> clues that were counted
	for row in decisions:
		for kind in clue_kinds(row.missed):
			var known: Array=met.get_or_add([kind,row.run],[])
			var found: Array=row.missed.filter(func(clue): return "clue/"+clue.category==kind and not known.any(func(old): return Log.same(old,clue)))
			if not found.is_empty(): cases.get_or_add(kind,{})[[row.run,int(row.minute),row.get("at","")]]=true
			known.append_array(found)
	for event in events: for id in event.missed: cases.get_or_add("mistake/"+id,{})[event.get("case",event.key)]=true
	var out: Array=[]
	for kind in cases: if cases[kind].size()>=REPEATS and not written.any(func(rule): return rule.kind==kind): out.append({"kind":kind,"count":cases[kind].size()})
	out.sort_custom(func(a,b): return [-a.count,a.kind]<[-b.count,b.kind])
	return out

static func write(kind: String, text: String) -> String:
	var problem: String=Journal.problem(text)
	if problem!="": return problem
	var data: Dictionary=Journal.read()
	var me: String=learner(true)
	data.rules=data.get("rules",[]).filter(func(rule): return rule.kind!=kind or not mine(rule,me))+[{"by":me,"kind":kind,"text":text.strip_edges(),"at":Time.get_datetime_string_from_system(),"kept":[]}]
	return Journal.store(data)

static func delete(rule: Dictionary) -> String:
	var data: Dictionary=Journal.read()
	data.rules=data.get("rules",[]).filter(func(old): return old!=rule)
	return Journal.store(data)

## The rules of this learner that this decision tests: written before it, about a kind of clue that could be seen there.
static func tested(stop: Dictionary, clues: Array) -> Array:
	var kinds: Array=clue_kinds(clues)
	var me: String=learner()
	return rules().filter(func(rule): return mine(rule,me) and rule.kind in kinds and rule.at<stop.at)

static func answer_at(rule: Dictionary, run: String, stop: Dictionary) -> int:
	return rule.kept.find_custom(func(row): return row.run==run and int(row.minute)==int(stop.minute) and row.get("at",stop.at)==stop.at)

## The learner's own word on one decision; a later answer replaces it.
static func answer(kind: String, run: String, stop: Dictionary, kept: bool) -> String:
	var data: Dictionary=Journal.read()
	var me: String=learner()
	for rule in data.get("rules",[]):
		if rule.kind!=kind or not mine(rule,me): continue
		var at: int=answer_at(rule,run,stop)
		if at>=0: rule.kept.remove_at(at)
		rule.kept.append({"run":run,"minute":int(stop.minute),"at":stop.at,"kept":kept})
	return Journal.store(data)

## {"kept", "times"}: in how many of the later cases the rule held. `events` are the learner's lessons, from MistakeKinds.met. Only the
## first answer to a case tests a rule, whether it is good or bad, and only when it went well or made this mistake. Daily situations
## are left out: a good answer there names no kind, so only the bad ones would count.
static func tally(rule: Dictionary, events: Array) -> Dictionary:
	if rule.kind.begins_with("clue/"): return {"kept":rule.kept.filter(func(row): return row.kept).size(),"times":rule.kept.size()}
	var id: String=rule.kind.trim_prefix("mistake/")
	var out: Dictionary={"kept":0,"times":0}
	var known: Array=[]
	for event in events:
		if event.key.begins_with("daily/") or event.key in known: continue
		known.append(event.key)
		if event.at<=rule.at or not id in event.missed+event.handled: continue
		out.times+=1
		if not id in event.missed: out.kept+=1
	return out
