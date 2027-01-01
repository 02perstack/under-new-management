extends RefCounted
## #1581: a mistake that came back in three cases, and the rule that the learner writes against it. Two sources: a clue of one kind that
## the learner marked as missed at a decision (decision_log.gd), and a kind of mistake in the lessons (mistake_kinds.gd). Rules are in the
## practice journal, one for each kind (`rules`): {"kind": "clue/<category>" or "mistake/<id>", "text", "at", "kept": [{"run", "minute",
## "at"?, "kept"}]}. The learner says whether a rule about clues was kept. For a lesson rule the later answers say whether the mistake returned.
const Journal=preload("res://game/sim/practice_journal.gd")
const Kinds=preload("res://game/sim/mistake_kinds.gd")
const REPEATS=3

static func rules() -> Array:
	return Journal.read().get("rules",[])

static func find(kind: String) -> Dictionary:
	for rule in rules(): if rule.kind==kind: return rule
	return {}

static func clue_kinds(clues: Array) -> Array:
	var out: Array=[]
	for clue in clues: if not "clue/"+clue.category in out: out.append("clue/"+clue.category)
	return out

## Each kind that came back in REPEATS cases or more, the most frequent first: {"kind", "count"}. One decision counts once, and the same
## lesson on the same day counts once. A kind that has a rule is no open pattern.
static func patterns(decisions: Array, events: Array, written: Array) -> Array:
	var cases:={}
	for row in decisions: for kind in clue_kinds(row.missed): cases.get_or_add(kind,{})[[row.run,int(row.minute)]]=true
	for event in events: for id in event.missed: cases.get_or_add("mistake/"+id,{})[[event.key,event.at.left(10)]]=true
	var out: Array=[]
	for kind in cases: if cases[kind].size()>=REPEATS and not written.any(func(rule): return rule.kind==kind): out.append({"kind":kind,"count":cases[kind].size()})
	out.sort_custom(func(a,b): return [-a.count,a.kind]<[-b.count,b.kind])
	return out

static func write(kind: String, text: String) -> String:
	var problem: String=Journal.problem(text)
	if problem!="": return problem
	var data: Dictionary=Journal.read()
	data.rules=data.get("rules",[]).filter(func(rule): return rule.kind!=kind)+[{"kind":kind,"text":text.strip_edges(),"at":Time.get_datetime_string_from_system(),"kept":[]}]
	return Journal.store(data)

static func delete(kind: String) -> String:
	var data: Dictionary=Journal.read()
	data.rules=data.get("rules",[]).filter(func(rule): return rule.kind!=kind)
	return Journal.store(data)

## The rules that this decision tests: written before it, about a kind of clue that could be seen there.
static func tested(stop: Dictionary, clues: Array) -> Array:
	var kinds: Array=clue_kinds(clues)
	return rules().filter(func(rule): return rule.kind in kinds and rule.at<stop.at)

static func answer_at(rule: Dictionary, run: String, stop: Dictionary) -> int:
	return rule.kept.find_custom(func(row): return row.run==run and int(row.minute)==int(stop.minute) and row.get("at",stop.at)==stop.at)

## The learner's own word on one decision; a later answer replaces it.
static func answer(kind: String, run: String, stop: Dictionary, kept: bool) -> String:
	var data: Dictionary=Journal.read()
	for rule in data.get("rules",[]):
		if rule.kind!=kind: continue
		var at: int=answer_at(rule,run,stop)
		if at>=0: rule.kept.remove_at(at)
		rule.kept.append({"run":run,"minute":int(stop.minute),"at":stop.at,"kept":kept})
	return Journal.store(data)

## {"kept", "times"}: in how many of the later cases the rule held. `events` are the learner's lessons, from MistakeKinds.met;
## which of them count says MistakeKinds.counted.
static func tally(rule: Dictionary, events: Array) -> Dictionary:
	if rule.kind.begins_with("clue/"): return {"kept":rule.kept.filter(func(row): return row.kept).size(),"times":rule.kept.size()}
	var id: String=rule.kind.trim_prefix("mistake/")
	var later: Array=Kinds.counted(events,id).filter(func(one): return one.at>rule.at)
	return {"kept":later.filter(func(one): return one.right).size(),"times":later.size()}
