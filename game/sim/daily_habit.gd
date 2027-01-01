extends RefCounted
## #1567: one habit, one short situation a day, for as long as the learner likes. The habits and their situations are in
## game/data/daily_habits.json. The choice and the answers stay in the private practice journal (`habit`): nothing counts days in
## a row, and a missed day costs nothing.
const Journal=preload("res://game/sim/practice_journal.gd")
const FILE="res://game/data/daily_habits.json"

static func habits() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string(FILE)).habits

static func habit(id: String) -> Dictionary:
	for entry in habits(): if entry.id==id: return entry
	return {}

static func kept() -> Dictionary:
	return Journal.read().get("habit",{})

## The habit the learner practises, {} before one was chosen.
static func chosen() -> Dictionary:
	return habit(str(kept().get("id","")))

static func choose(id: String) -> String:
	var data: Dictionary=Journal.read()
	data.habit={"id":id,"seen":data.get("habit",{}).get("seen",{})}
	return Journal.store(data)

## The one of today: answered already, else the first that is new, else the one that was met longest ago.
static func situation(entry: Dictionary, seen: Dictionary, today: String=Journal.today()) -> Dictionary:
	var of=func(wanted: Callable) -> Array: return entry.situations.filter(func(one): return wanted.call(str(seen.get(one.id,{}).get("day",""))))
	for found in [of.call(func(day): return day==today),of.call(func(day): return day=="")]: if not found.is_empty(): return found[0]
	return entry.situations.reduce(func(a,b): return b if seen[b.id].day<seen[a.id].day else a)

## When an answer was given. One from before the time was kept counts as the end of its day.
static func at(answer: Dictionary) -> String:
	return str(answer.get("at",answer.day+"T23:59:59"))

## The first answer of a day counts. A later visit on the same day shows it again.
static func answer(id: String, pick: int, today: String=Journal.today()) -> String:
	var data: Dictionary=Journal.read()
	var seen: Dictionary=data.habit.seen
	if seen.get(id,{}).get("day","")==today: return ""
	var before: Dictionary=seen.get(id,{})
	seen[id]={"day":today,"pick":pick,"at":today+"T"+Time.get_time_string_from_system()}
	if not before.is_empty(): seen[id].first=before.get("first",before) # the curve counts only the first answer (#1583)
	return Journal.store(data)
