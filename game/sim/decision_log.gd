extends RefCounted
## #1578: what the learner says about their own decisions, in the private practice journal (`decisions`), oldest first:
## {"run": start of the run, "minute", "at"?: when it was decided, by the computer's clock, "day", "case", "did": as in decision_film.gd, "missed": [clues], "reason"?: text}. Only what the learner wrote or
## marked makes a row. A save that is opened again has the same run and minutes, so a decision taken after it is told apart by `at`.
const Journal=preload("res://game/sim/practice_journal.gd")
const MOST=200 # the oldest go first

static func rows() -> Array:
	return Journal.read().get("decisions",[])

## A row from before `at` was kept belongs to a stop with the same lines that is not younger than the row.
static func at(list: Array, run: String, stop: Dictionary) -> int:
	var did=JSON.parse_string(JSON.stringify(stop.did)) # numbers as the file has them
	return list.find_custom(func(row): return row.run==run and int(row.minute)==int(stop.minute) and (row.at==stop.at if row.has("at") else row.did==did and row.day>=stop.at.left(10)))

static func find(run: String, stop: Dictionary, list: Array=rows()) -> Dictionary:
	var index: int=at(list,run,stop)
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
	var index: int=at(list,run,stop)
	if index<0:
		list.append({"run":run,"minute":int(stop.minute),"day":Journal.today(),"case":place,"missed":[]})
		index=list.size()-1
	list[index].merge({"at":stop.at,"did":stop.did},true)
	edit.call(list[index])
	if list[index].missed.is_empty() and list[index].get("reason","")=="": list.remove_at(index)
	data.decisions=list.slice(-MOST)
	return Journal.store(data)
