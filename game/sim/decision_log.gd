extends RefCounted
## #1578: what the learner says about their own decisions, in the private practice journal (`decisions`), oldest first:
## {"run": start of the run, "minute", "day", "case", "did": as in decision_film.gd, "missed": [clues], "reason"?: text}. Only what the learner wrote or
## marked makes a row.
const Journal=preload("res://game/sim/practice_journal.gd")
const MOST=200 # the oldest go first

static func rows() -> Array:
	return Journal.read().get("decisions",[])

static func at(list: Array, run: String, minute: int) -> int:
	return list.find_custom(func(row): return row.run==run and int(row.minute)==minute)

static func find(run: String, minute: int) -> Dictionary:
	var list: Array=rows()
	var index: int=at(list,run,minute)
	return {} if index<0 else list[index]

static func same(a: Dictionary, b: Dictionary) -> bool:
	return a.category==b.category and a.entity==b.entity and int(a.index)==int(b.index) and a.issue==b.issue

static func has_clue(row: Dictionary, clue: Dictionary) -> bool:
	return row.get("missed",[]).any(func(old): return same(old,clue))

## Marks a clue as missed or takes the mark away. "" when saved, otherwise the reason.
static func mark(run: String, place: String, stop: Dictionary, clue: Dictionary, on: bool) -> String:
	return change(run,place,stop,func(row):
		row.missed=row.missed.filter(func(old): return not same(old,clue))
		if on: row.missed.append(clue))

## The reason in the learner's own words; an empty one is taken out.
static func explain(run: String, place: String, stop: Dictionary, reason: String) -> String:
	if reason.length()>Journal.LIMIT: return Journal.problem(reason)
	return change(run,place,stop,func(row): row.reason=reason.strip_edges())

static func change(run: String, place: String, stop: Dictionary, edit: Callable) -> String:
	var data: Dictionary=Journal.read()
	var list: Array=data.get_or_add("decisions",[])
	var index: int=at(list,run,int(stop.minute))
	if index<0:
		list.append({"run":run,"minute":int(stop.minute),"day":Journal.today(),"case":place,"missed":[]})
		index=list.size()-1
	list[index].did=stop.did
	edit.call(list[index])
	if list[index].missed.is_empty() and list[index].get("reason","")=="": list.remove_at(index)
	data.decisions=list.slice(-MOST)
	return Journal.store(data)
