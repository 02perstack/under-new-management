extends RefCounted
## #1589: the pages of intent in the practice journal (`intents`), as they were filled in (shift_intent.gd). A page that the crew was given
## is never written over; what is typed after that is a page of its own, with "draft" until the crew gets it. A saved game that is opened
## again has the same run and shift, so a game knows its page by the time alone (`at`, kept as "page" in the save).
const Journal=preload("res://game/sim/practice_journal.gd")
const Rules=preload("res://game/sim/own_rules.gd")
const PARTS=["purpose","result","amount","first","told"]

static func rows() -> Array:
	return Journal.read().get("intents",[])

static func draft(list: Array, run: String, shift: int) -> int:
	var me: String=Rules.learner()
	return list.find_custom(func(row): return row.get("draft",false) and row.run==run and int(row.shift)==shift and row.by==me)

static func parts(row: Dictionary) -> Dictionary:
	var page: Dictionary={}
	for part in PARTS: page[part]=row[part]
	return page

## The row of the page that the crew of this game has, {} when it is not in the journal on this computer. A game from the first version of
## the page does not know the time of its row.
static func given(now: Dictionary, run: String, list: Array=rows()) -> Dictionary:
	var found: Array=list.filter(func(row): return not row.get("draft",false) and (row.at==now.page if now.has("page") else row.run==run and int(row.shift)==int(now.shift) and row.told==now.told and row.first==now.first))
	return {} if found.is_empty() else found[-1]

## What the crew of this shift has, or an empty page. `now` is {} when they have none. Where the journal does not know it, the sentences are missing.
static func base(now: Dictionary, run: String, list: Array=rows()) -> Dictionary:
	if now.is_empty(): return {"purpose":"","result":"","amount":"","first":"","told":{}}
	var row: Dictionary=given(now,run,list)
	return parts(row) if not row.is_empty() else {"purpose":"","result":"","amount":"" if int(now.limit)<0 else str(int(now.limit)),"first":now.first,"told":now.told}

## The page as the learner left it.
static func mine(run: String, shift: int, now: Dictionary={}) -> Dictionary:
	var list: Array=rows()
	var index: int=draft(list,run,shift)
	return base(now,run,list) if index<0 else parts(list[index])

static func write(list: Array, run: String, shift: int, page: Dictionary) -> Dictionary:
	var index: int=draft(list,run,shift)
	if index<0:
		index=list.size()
		list.append({"by":Rules.learner(true),"run":run,"shift":shift,"at":"%s.%03d" % [Time.get_datetime_string_from_system(),int(Time.get_unix_time_from_system()*1000)%1000],"draft":true})
	list[index].merge(page,true)
	return list[index]

## Keeps the page. One that is as the crew has it, or empty before they have one, needs no row.
static func put(run: String, shift: int, page: Dictionary, now: Dictionary={}) -> String:
	var data: Dictionary=Journal.read()
	var list: Array=data.get_or_add("intents",[])
	if page==base(now,run,list):
		var index: int=draft(list,run,shift)
		if index<0: return ""
		list.remove_at(index)
	else: write(list,run,shift,page)
	return Journal.store(data)

## The crew got this page: {"problem", "at": the time by which the game knows it}.
static func hand(run: String, shift: int, page: Dictionary, now: Dictionary={}) -> Dictionary:
	var data: Dictionary=Journal.read()
	var list: Array=data.get_or_add("intents",[])
	var row: Dictionary=given(now,run,list) if not now.is_empty() else {}
	if row.is_empty() or parts(row)!=page:
		row=write(list,run,shift,page)
		row.erase("draft")
	var at: String=row.at
	return {"problem":Journal.store(data),"at":at}

static func delete(row: Dictionary) -> String:
	var data: Dictionary=Journal.read()
	data.intents=data.get("intents",[]).filter(func(kept): return not ["at","run","shift","by"].all(func(part): return kept[part]==row[part]))
	return Journal.store(data)
