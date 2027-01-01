extends RefCounted
## #1589: the pages of intent in the practice journal (`intents`), as they were filled in (shift_intent.gd). None is ever taken out.
const Journal=preload("res://game/sim/practice_journal.gd")
const Rules=preload("res://game/sim/own_rules.gd")
const PARTS=["purpose","result","amount","first","told"]

static func rows() -> Array:
	return Journal.read().get("intents",[])

static func at(list: Array, run: String, shift: int, me: String) -> int:
	return list.find_custom(func(row): return row.run==run and int(row.shift)==shift and row.by==me)

## The page of this learner for this shift, empty when none was begun.
static func mine(run: String, shift: int) -> Dictionary:
	var list: Array=rows()
	var index: int=at(list,run,shift,Rules.learner())
	return {"purpose":"","result":"","amount":"","first":"","told":{}} if index<0 else list[index]

## Keeps the page. An empty one is not begun, but one that exists may be emptied.
static func put(run: String, shift: int, page: Dictionary) -> String:
	var data: Dictionary=Journal.read()
	var list: Array=data.get_or_add("intents",[])
	var index: int=at(list,run,shift,Rules.learner())
	if index<0:
		if PARTS.all(func(part): return page[part].is_empty()): return ""
		list.append({"by":Rules.learner(true),"run":run,"shift":shift,"at":Time.get_datetime_string_from_system()})
	list[index].merge(page,true)
	return Journal.store(data)
