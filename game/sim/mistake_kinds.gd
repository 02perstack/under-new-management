extends RefCounted
## #1572: which kind of mistake stands behind a wrong choice, and the next three cases that test the same kind in another form.
## The kinds are the ideas of shared_ideas.json: those of the hazard lessons, and `kinds` with the case files (`cases`, as
## case:question:option; "other" when none of the nine fits). An answer to a daily situation (#1567) names its own kind. Role days and dilemmas call no single choice wrong,
## and a method lesson keeps wrong ideas of its own. Pure functions over LearnerRecord.data and the journal's daily answers.
const SharedIdeas=preload("res://game/sim/shared_ideas.gd")
const Cases=preload("res://game/sim/method_cases.gd")
const Habit=preload("res://game/sim/daily_habit.gd")
const Results=preload("res://game/sim/hazard_results.gd")
const SUGGESTED=3

static func file() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(SharedIdeas.FILE))

## Every kind: id -> {"title", "explain"}, each in both languages.
static func kinds() -> Dictionary:
	var out:={}
	var data: Dictionary=file()
	for kind in data.ideas+data.kinds: out[kind.id]={"title":kind.title,"explain":kind.explain}
	return out

## Key of a lesson -> the kinds its wrong choices have.
static func tested() -> Dictionary:
	var out:={}
	var data: Dictionary=file()
	for idea in data.ideas: for answer in idea.answers: out["hazard/"+answer.get_slice(":",0)]=[idea.id]
	for choice in data.cases:
		var found: Array=out.get_or_add("case/"+choice.get_slice(":",0),[])
		if data.cases[choice]!="other" and not data.cases[choice] in found: found.append(data.cases[choice])
	return out

## The kinds behind the answers a learner gave in a case file, once each, for the learner record.
static func of_answers(id: String, given: Array) -> Array:
	var cases: Dictionary=file().cases
	var out: Array=[]
	for index in given.size():
		var kind: String=cases.get("%s:%d:%d" % [id,index,given[index]],"")
		if kind!="" and not kind in out: out.append(kind)
	return out

## What the learner met, in the order of the record: {"key", "at", "missed": [kinds], "handled": [kinds], "right", "sorted"}. Only a case that went well handles a
## kind: a case file that was passed, a hazard answer that counts. `right` says whether it went
## well as a whole. `sorted` is false for a failed case file of which nobody kept the kinds of mistake.
static func met(record: Dictionary, daily: Dictionary={}) -> Array:
	var out: Array=[]
	var tests: Dictionary=tested()
	var known: Dictionary=kinds()
	var turn: String="" # the latest time so far: a clock that is put back changes no order
	for a in record.get("attempts",[]):
		var key: String=str(a.scenario)
		if not tests.has(key) or not (a.has("hazard") or a.has("lesson")): continue
		var missed: Array=[]
		var well: bool
		if a.has("hazard"):
			missed=[] if a.hazard.defensible else tests[key]
			well=Results.counts(a.hazard)
		else:
			well=str(a.lesson.result).begins_with("passed")
			missed=a.lesson.get("mistakes",[])
		var named: Array=missed.filter(func(kind): return known.has(kind)) # the record may come from another version of the game
		var at: String=str(a.get("finished",""))
		turn=maxs(turn,at)
		out.append({"turn":[turn,out.size()],"key":key,"at":at,"sorted":a.has("hazard") or well or a.lesson.has("mistakes"),"missed":named,"handled":tests[key].filter(func(kind): return well and not kind in missed),"right":missed.is_empty() and (a.has("hazard") or well)})
	for habit in Habit.habits():
		for one in habit.situations:
			var latest: Dictionary=daily.get(one.id,{})
			if latest.is_empty(): continue
			var first: Dictionary=latest.get("first",latest)
			turn=""
			for answer in [first] if first.day==latest.day else [first,latest]:
				turn=maxs(turn,Habit.at(answer))
				var option: Dictionary=one.options[int(answer.pick)]
				if option.has("mistake"): out.append({"turn":[turn,out.size()],"sorted":true,"case":one.id,"key":"daily/"+habit.id,"at":Habit.at(answer),"missed":[option.mistake],"handled":[],"right":false})
	out.sort_custom(func(x,y): return x.turn<y.turn)
	return out

static func maxs(a: String, b: String) -> String:
	return b if b>a else a

## What the cases say about one kind, oldest first: {"key", "at", "right"}. A mistake counts each time. After one, a good answer counts
## only in a case where the mistake was not made, and once: the same case again tests memory.
static func counted(events: Array, kind: String) -> Array:
	var out: Array=[]
	var used: Array=[]
	for event in events:
		var right: bool=not kind in event.missed
		if right and (not kind in event.handled or event.key in used): continue
		if not right or not used.is_empty(): used.append(event.key)
		out.append({"key":event.key,"at":event.at,"right":right})
	return out

## The kinds that are still open, the most frequent first: {"kind", "open", "key", "day", "used"}, with the last place the mistake was
## made and the cases that can take nothing off any more.
static func weak(events: Array) -> Array:
	var out: Array=[]
	for kind in kinds():
		var row: Dictionary={"kind":kind,"open":0,"used":[]}
		for one in counted(events,kind):
			if not one.right: row.merge({"open":row.open+1,"key":one.key,"day":one.at.left(10)},true)
			else: row.open=maxi(0,row.open-1)
			if row.has("key"): row.used.append(one.key)
		if row.open>0: out.append(row)
	out.sort_custom(func(x,y): return [-x.open,y.day,x.kind]<[-y.open,x.day,y.kind])
	return out

## The cases among `keys` that can still take a mistake of this row (weak) off the list.
static func fits(row: Dictionary, keys: Array) -> Array:
	var tests: Dictionary=tested()
	return keys.filter(func(key): return row.kind in tests.get(key,[]) and not key in row.used)

## The next cases, at most SUGGESTED, in turn for each open kind: {"key", "kind", "from", "day"}. `available` holds the keys a player can
## answer now. One the learner has met comes after every new one.
static func suggestions(events: Array, available: Array) -> Array:
	var seen: Array=events.map(func(event): return event.key)
	var queues: Array=[]
	for row in weak(events):
		var found: Array=fits(row,available)
		queues.append([row,found.filter(func(key): return not key in seen)+found.filter(func(key): return key in seen)])
	var out: Array=[]
	while out.size()<SUGGESTED and queues.any(func(queue): return not queue[1].is_empty()):
		for queue in queues:
			while not queue[1].is_empty():
				var key: String=queue[1].pop_front()
				if out.any(func(row): return row.key==key): continue
				if out.size()<SUGGESTED: out.append({"key":key,"kind":queue[0].kind,"from":queue[0].key,"day":queue[0].day})
				break
	return out
