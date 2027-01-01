extends RefCounted
## #1572: which kind of mistake stands behind a wrong choice, and the next three cases that test the same kind in another form.
## The kinds are the ideas of shared_ideas.json: those of the hazard lessons, and `kinds` with the case files (`cases`, as
## case:question:option). An answer to a daily situation (#1567) names its own kind. Role days and dilemmas call no single choice wrong,
## and a method lesson keeps wrong ideas of its own. Pure functions over LearnerRecord.data and the journal's daily answers.
const SharedIdeas=preload("res://game/sim/shared_ideas.gd")
const Cases=preload("res://game/sim/method_cases.gd")
const Habit=preload("res://game/sim/daily_habit.gd")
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
		if not data.cases[choice] in found: found.append(data.cases[choice])
	return out

## The kinds behind the answers a learner gave in a case file, once each, for the learner record.
static func of_answers(id: String, given: Array) -> Array:
	var cases: Dictionary=file().cases
	var out: Array=[]
	for index in given.size():
		var kind: String=cases.get("%s:%d:%d" % [id,index,given[index]],"")
		if kind!="" and not kind in out: out.append(kind)
	return out

## What the learner met, oldest first: {"key", "day", "missed": [kinds], "handled": [kinds]}.
static func met(record: Dictionary, daily: Dictionary={}) -> Array:
	var out: Array=[]
	var tests: Dictionary=tested()
	for a in record.get("attempts",[]):
		var key: String=str(a.scenario)
		if not tests.has(key): continue
		var missed: Array=[]
		if a.has("hazard"): missed=[] if a.hazard.defensible else tests[key]
		elif a.get("lesson",{}).has("mistakes"): missed=a.lesson.mistakes
		elif not str(a.lesson.result).begins_with("passed"): continue # kept before the kinds existed; a passed case has no wrong answer
		out.append({"key":key,"at":str(a.get("finished","")),"missed":missed,"handled":tests[key].filter(func(kind): return not kind in missed)})
	for habit in Habit.habits():
		for one in habit.situations:
			if not daily.has(one.id): continue
			var option: Dictionary=one.options[int(daily[one.id].pick)]
			if option.has("mistake"): out.append({"key":"daily/"+habit.id,"at":str(daily[one.id].day),"missed":[option.mistake],"handled":[]})
	out.sort_custom(func(x,y): return x.at<y.at)
	return out

## The kinds that are still open, the most frequent first: {"kind", "open", "key", "day"}, with the last place the mistake was made.
## Each later case of the same kind that went well takes one mistake away.
static func weak(events: Array) -> Array:
	var found:={}
	for event in events:
		for kind in event.missed: found[kind]={"kind":kind,"open":found.get(kind,{}).get("open",0)+1,"key":event.key,"day":event.at.left(10)}
		for kind in event.handled: if found.has(kind): found[kind].open=maxi(0,found[kind].open-1)
	var out: Array=found.values().filter(func(row): return row.open>0)
	out.sort_custom(func(x,y): return [-x.open,y.day,x.kind]<[-y.open,x.day,y.kind])
	return out

## The next cases, at most SUGGESTED, in turn for each open kind: {"key", "kind", "from", "day"}. `available` holds the keys a player may
## open. A case where this mistake was made never comes back as its own test, and one the learner has met comes after every new one.
static func suggestions(events: Array, available: Array) -> Array:
	var tests: Dictionary=tested()
	var seen: Array=events.map(func(event): return event.key)
	var queues: Array=[]
	for row in weak(events):
		var failed: Array=events.filter(func(event): return row.kind in event.missed).map(func(event): return event.key)
		var fits: Array=available.filter(func(key): return row.kind in tests.get(key,[]) and not key in failed)
		queues.append([row,fits.filter(func(key): return not key in seen)+fits.filter(func(key): return key in seen)])
	var out: Array=[]
	while out.size()<SUGGESTED and queues.any(func(queue): return not queue[1].is_empty()):
		for queue in queues:
			while not queue[1].is_empty():
				var key: String=queue[1].pop_front()
				if out.any(func(row): return row.key==key): continue
				if out.size()<SUGGESTED: out.append({"key":key,"kind":queue[0].kind,"from":queue[0].key,"day":queue[0].day})
				break
	return out
