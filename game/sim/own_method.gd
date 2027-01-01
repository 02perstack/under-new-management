extends RefCounted
## #1586: a one-page method that one person writes and another follows, step by step. Kept in the practice journal (`methods`), one row for each:
## {"id", "by": learner_id of the record that was open, "at", "task", "need", "steps": [texts], "result", "tries": [a try]}. A try keeps the page as it
## was followed: {"at", "task", "need", "steps", "result", "step": the step that is next, "notes": [{"step", "why", "stopped"}], "end"?: reached, missed or left}.
## `step` is steps.size() at the question whether the result is there. Nothing has a longest length: what was typed is never cut or refused.
const Journal=preload("res://game/sim/practice_journal.gd")
const Rules=preload("res://game/sim/own_rules.gd")
const PAGE=["task","need","steps","result"]
const MOST_STEPS=12 # one page

static func list() -> Array:
	return Journal.read().get("methods",[])

static func found(id: String, rows: Array=list()) -> Dictionary:
	var at: int=rows.find_custom(func(row): return row.id==id)
	return {} if at<0 else rows[at]

## One step for each line that has words.
static func steps_of(text: String) -> Array:
	return Array(text.split("\n")).map(func(line): return line.strip_edges()).filter(func(line): return line!="")

## Writes what changed of the page. An `id` of "" makes a new method; the answer is {"id", "problem"}. Only its own writer changes a page.
static func put(id: String, page: Dictionary) -> Dictionary:
	var data: Dictionary=Journal.read()
	var rows: Array=data.get_or_add("methods",[])
	var row: Dictionary=found(id,rows)
	if row.is_empty():
		if id!="" or PAGE.all(func(part): return page.get(part,"").is_empty()): return {"id":id,"problem":""} # deleted meanwhile, or nothing written yet
		id=str(rows.reduce(func(most,old): return maxi(most,int(old.id)),0)+1)
		row={"id":id,"by":Rules.learner(true),"at":Time.get_datetime_string_from_system(),"task":"","need":"","steps":[],"result":"","tries":[]}
		rows.append(row)
	elif not Rules.mine(row): return {"id":id,"problem":"Only the learner who wrote this method can change it."}
	row.merge(page,true)
	return {"id":id,"problem":Journal.store(data)}

static func delete(id: String) -> String:
	var data: Dictionary=Journal.read()
	data.methods=data.get("methods",[]).filter(func(row): return row.id!=id)
	return Journal.store(data)

## Why nobody can follow this page yet, "" when somebody can.
static func missing(row: Dictionary) -> String:
	if row.task=="": return "Before somebody can follow it, the page needs the task."
	if row.steps.size()<2: return "Before somebody can follow it, the page needs two steps or more."
	if row.steps.size()>MOST_STEPS: return "One page holds 12 steps. Join or cut some before somebody follows it."
	return "Before somebody can follow it, the page needs the result: how does one see that it worked?" if row.result=="" else ""

## The try that somebody left open, {} when none is.
static func open_try(row: Dictionary) -> Dictionary:
	return {} if row.tries.is_empty() or row.tries[-1].has("end") else row.tries[-1]

static func begin(id: String) -> String:
	return change(id,func(row):
		if not open_try(row).is_empty(): row.tries[-1].end="left"
		row.tries.append({"at":Time.get_datetime_string_from_system(),"task":row.task,"need":row.need,"steps":row.steps.duplicate(),"result":row.result,"step":0,"notes":[]}))

static func change(id: String, edit: Callable) -> String:
	var data: Dictionary=Journal.read()
	var row: Dictionary=found(id,data.get("methods",[]))
	if row.is_empty(): return "That method is no longer in the journal."
	edit.call(row)
	return Journal.store(data)

static func note_at(one: Dictionary, step: int) -> Dictionary:
	var at: int=one.notes.find_custom(func(note): return int(note.step)==step)
	return {} if at<0 else one.notes[at]

## The follower's words at a step, and whether they had to stop there. A stop is never taken back: it is where the page failed. `which` is the
## number of the try, because a page may be left after the next one began.
static func note(id: String, which: int, step: int, why: String, stopped: bool=false) -> String:
	return change(id,func(row):
		if which>=row.tries.size(): return
		var one: Dictionary=row.tries[which]
		var old: Dictionary=note_at(one,step)
		one.notes.erase(old)
		stopped=stopped or old.get("stopped",false)
		if stopped or why.strip_edges()!="": one.notes.append({"step":step,"why":why.strip_edges(),"stopped":stopped})
		one.notes.sort_custom(func(a,b): return int(a.step)<int(b.step)))

static func go_on(id: String, step: int) -> String:
	return change(id,func(row): if not open_try(row).is_empty(): row.tries[-1].step=clampi(step,0,row.tries[-1].steps.size()))

static func finish(id: String, end: String) -> String:
	return change(id,func(row): if not open_try(row).is_empty(): row.tries[-1].end=end)

static func same_page(row: Dictionary, one: Dictionary) -> bool:
	return PAGE.all(func(part): return row[part]==one[part])
