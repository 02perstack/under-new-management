extends RefCounted
## Private practice journal (#542): the learner's own notes beside a lesson or case, and the day each module scenario was
## last practised. It has a file of its own on this device and never enters the saved state, the learner record or the log,
## because portable saves, problem reports, course reports, cohort exports and SCORM are made from those. The end-of-shift
## reflection (reflection.gd) lives in the save, so a private note cannot live there.
## Data: {"version": 1, "notes": [{"about": "module/<id>", "text", "written": day, "changed"?: day}], "practised": {"<module>/<scenario>": day},
##   "tries"?: {"<module>/<scenario>": [the first try of the latest day, and of the practice day before it: {"day", "metrics"}]},
##   "habit"?: {"id", "seen": {"<situation>": {"day", "pick", "at"?, "first"?: {"day", "pick", "at"?}}}} (daily_habit.gd),
##   "bench"?: {"done", "pick", "units", "tries"} (same_bench.gd),
##   "decisions"?: [a decision of a shift with the reason and the missed clues] (decision_log.gd),
##   "rules"?: [the rules the learner wrote against a mistake that came back] (own_rules.gd),
##   "methods"?: [a one-page method with the tries of those who followed it] (own_method.gd),
##   "intents"?: [the page of intent that a learner wrote before a shift]} (intent_log.gd),
##   "actions"?: [an action agreed with the own manager: {"about", "what", "who", "due", "written", "asked"?: day}] (follow_up_ui.gd),
##   "checks"?: [one measure of an improvement: {"about", "what", "better": "less"|"more", "readings": [{"day","value"}] before, after, later, "why"?, "asked_on"?: day}] (follow_up_ui.gd)}
const LearnerRecord=preload("res://game/sim/learner_record.gd")
const Units=preload("res://game/sim/units.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const Film=preload("res://game/sim/decision_film.gd")
const PATH="user://practice_journal.json"
const VERSION=1
const LIMIT=280
const MOST_MEASURE=1.0e9
const FADE_DAYS=60

## The file name an unreadable journal was kept under, "" when none was. `in_part`: only some entries of it were unreadable.
static var kept_aside: String=""
static var in_part: bool=false

static func today() -> String:
	return Time.get_date_string_from_system()

static func valid(data) -> bool:
	if not data is Dictionary or not Units.whole(data.get("version"),VERSION,VERSION) or not data.get("notes") is Array or not data.get("practised") is Dictionary: return false
	var day:=RegEx.create_from_string("^\\d{4}-(0[1-9]|1[0-2])-(0[1-9]|[12]\\d|3[01])$")
	var is_day=func(value) -> bool: return value is String and day.search(value)!=null
	for note in data.notes:
		if not note is Dictionary or not note.get("about") is String or not note.get("text") is String or note.text.length()>LIMIT: return false
		if not is_day.call(note.get("written")) or (note.has("changed") and not is_day.call(note.changed)): return false
	var tries=data.get("tries",{})
	if not tries is Dictionary: return false
	for kept in tries.values():
		if not kept is Array or kept.size() not in [1,2] or not kept.all(func(row): return row is Dictionary and is_day.call(row.get("day")) and Rubric.valid_metrics(row.get("metrics"))): return false
	var habit=data.get("habit",{"id":"","seen":{}})
	if not habit is Dictionary or not habit.get("id") is String or not habit.get("seen") is Dictionary: return false
	if not habit.seen.values().all(func(met): return met is Dictionary and [met,met.get("first",met)].all(func(one): return one is Dictionary and is_day.call(one.get("day")) and Units.whole(one.get("pick"),0,2) \
		and one.get("at","") is String and (not one.has("at") or one.at.length()==19 and one.at.begins_with(one.day+"T")))): return false
	var bench=data.get("bench",{"done":[],"pick":-1,"units":0,"tries":0})
	if not bench is Dictionary or not bench.get("done") is Array or bench.done.size()>10 or not Units.whole(bench.get("pick"),-1,2) or not Units.whole(bench.get("tries"),0,1000000): return false
	if not Units.whole(bench.get("units"),0,250) or int(bench.units) not in [0,10,50,250]: return false
	if not bench.done.all(func(row): return row is Dictionary and Units.whole(row.get("units"),10,250) and ["before","after","doubt"].all(func(key): return row.get(key) is float)): return false
	var decisions=data.get("decisions",[])
	if not decisions is Array or not decisions.all(func(row): return row is Dictionary and is_day.call(row.get("day")) and ["run","case"].all(func(key): return row.get(key) is String) and Units.whole(row.get("minute"),0,Film.MOST_MINUTES) \
		and Film.valid_did(row.get("did")) and row.get("at","") is String and row.get("missed") is Array and row.missed.all(Film.valid_clue) and row.get("reason","") is String and row.get("reason","").length()<=LIMIT): return false
	var rules=data.get("rules",[])
	if not rules is Array or not rules.all(func(rule): return rule is Dictionary and ["kind","text","at"].all(func(key): return rule.get(key) is String) and rule.get("by","") is String and rule.text.length()<=LIMIT and rule.get("kept") is Array \
		and rule.kept.all(func(row): return row is Dictionary and row.get("run") is String and row.get("at","") is String and Units.whole(row.get("minute"),0,Film.MOST_MINUTES) and row.get("kept") is bool)): return false
	var methods=data.get("methods",[])
	if not methods is Array or not methods.all(valid_method): return false
	var intents=data.get("intents",[])
	if not intents is Array or not intents.all(valid_intent): return false
	var actions=data.get("actions",[])
	if not actions is Array or not actions.all(valid_action): return false
	var checks=data.get("checks",[])
	if not checks is Array or not checks.all(valid_check): return false
	return data.practised.values().all(is_day)

static func valid_check(row) -> bool:
	return row is Dictionary and ["about","what"].all(func(key): return row.get(key) is String and row[key].length()<=LIMIT) and row.get("better") in ["less","more"] \
		and row.get("why","") is String and row.get("why","").length()<=LIMIT and row.get("readings") is Array and row.readings.size() in [1,2,3] \
		and row.readings.all(func(one): return one is Dictionary and real_day(one.get("day")) and one.get("value") is float and one.value>=0 and one.value<=MOST_MEASURE)

## A day of the calendar, written year-month-day: 2027-02-30 is none.
static func real_day(value) -> bool:
	if not value is String or RegEx.create_from_string("^[0-9]{4}-[0-9]{2}-[0-9]{2}$").search(value)==null: return false
	var part: PackedStringArray=value.split("-")
	var year: int=part[0].to_int()
	var month: int=part[1].to_int()
	if month<1 or month>12: return false
	var leap: bool=year%4==0 and (year%100!=0 or year%400==0)
	return part[2].to_int()>=1 and part[2].to_int()<=[31,29 if leap else 28,31,30,31,30,31,31,30,31,30,31][month-1]

static func valid_action(row) -> bool:
	return row is Dictionary and row.get("about") is String and ["what","who"].all(func(key): return row.get(key) is String and row[key].length()<=LIMIT) \
		and ["due","written"].all(func(key): return real_day(row.get(key))) and (not row.has("asked") or real_day(row.asked))

static func valid_intent(row) -> bool:
	return row is Dictionary and ["by","run","at","purpose","result","amount","first"].all(func(key): return row.get(key) is String) and row.get("draft",false) is bool and Units.whole(row.get("shift"),1,2147483647) \
		and row.get("told") is Dictionary and row.told.values().all(func(how): return how is String)

static func valid_page(row) -> bool:
	return row is Dictionary and ["at","task","need","result"].all(func(key): return row.get(key) is String) and row.get("steps") is Array and row.steps.all(func(step): return step is String)

static func valid_method(row) -> bool:
	return valid_page(row) and row.get("id") is String and row.get("by") is String and row.get("tries") is Array and row.tries.all(valid_try)

static func valid_try(one) -> bool:
	return valid_page(one) and Units.whole(one.get("step"),0,one.steps.size()) and one.get("end","left") in ["reached","missed","left"] and one.get("notes") is Array \
		and one.notes.all(func(note): return note is Dictionary and Units.whole(note.get("step"),0,one.steps.size()) and note.get("why") is String and note.get("stopped") is bool)

static func fresh() -> Dictionary:
	return {"version":VERSION,"notes":[],"practised":{}}

## The journal without the entries that cannot be read: one bad entry must not cost a person all their notes.
static func repaired(data: Dictionary) -> Dictionary:
	var out: Dictionary=data.merged(fresh(),true)
	for key in ["tries","habit","bench","decisions","rules","methods","intents","actions","checks"]: out.erase(key)
	var fits=func(key: String, value) -> bool: return valid(fresh().merged({key:value},true))
	for key in ["notes","decisions","rules","methods","intents","actions","checks"]:
		if not data.get(key) is Array: continue
		out[key]=[]
		for entry in data[key]:
			if key=="decisions" and entry is Dictionary and entry.get("did") is Array: entry.did=Film.fit(entry.did) # the reason is worth more than the last lines
			if key=="methods" and entry is Dictionary and entry.get("tries") is Array: entry.tries=entry.tries.filter(valid_try)
			if fits.call(key,[entry]): out[key].append(entry)
	for key in ["practised","tries"]:
		if not data.get(key) is Dictionary: continue
		out[key]={}
		for id in data[key]: if fits.call(key,{id:data[key][id]}): out[key][id]=data[key][id]
	var habit=data.get("habit")
	if habit is Dictionary and habit.get("id") is String and habit.get("seen") is Dictionary:
		out.habit={"id":habit.id,"seen":{}}
		for id in habit.seen: if fits.call("habit",{"id":"","seen":{id:habit.seen[id]}}): out.habit.seen[id]=habit.seen[id]
	if data.has("bench") and fits.call("bench",data.bench): out.bench=data.bench
	return out

## A journal that cannot be read is renamed, never overwritten, and an empty one starts. When only some entries are bad, the file is
## copied aside and the others stay.
static func read() -> Dictionary:
	if FileAccess.file_exists(PATH):
		var parsed=LearnerRecord.quiet_parse(FileAccess.get_file_as_string(PATH))
		if valid(parsed): return parsed
		var aside: String="%s.corrupt-%d" % [PATH,int(Time.get_unix_time_from_system())]
		in_part=parsed is Dictionary and Units.whole(parsed.get("version"),VERSION,VERSION)
		if in_part:
			if DirAccess.copy_absolute(PATH,aside)==OK:
				kept_aside=aside.get_file()
				store(repaired(parsed))
			return repaired(parsed)
		if DirAccess.rename_absolute(PATH,aside)==OK: kept_aside=aside.get_file()
	return fresh()

## What could not be read back is not written.
static func store(data: Dictionary) -> String:
	if not valid(data): return "The journal could not be saved on this device."
	var file=LearnerRecord.new(PATH) # for its safe write only: nothing of the learner record goes in
	file.data=data
	return "" if file.save_record() else "The journal could not be saved on this device."

## The notes on one lesson or case, or all of them when `about` is "", newest first.
static func notes(about: String="") -> Array:
	var found: Array=read().notes.filter(func(note): return about=="" or note.about==about)
	found.reverse()
	return found

static func problem(text: String) -> String:
	if text.strip_edges().is_empty(): return "Write something first."
	return "Keep the note to 280 characters or fewer." if text.length()>LIMIT else ""

## add, change and delete return "" when saved, otherwise the reason. The text is kept exactly as typed.
static func add(about: String, text: String) -> String:
	if problem(text)!="": return problem(text)
	var data: Dictionary=read()
	data.notes.append({"about":about,"text":text,"written":today()})
	return store(data)

static func change(note: Dictionary, text: String) -> String:
	if problem(text)!="": return problem(text)
	var data: Dictionary=read()
	var at: int=data.notes.find(note)
	if at<0: return "That note is no longer in the journal."
	data.notes[at].text=text
	data.notes[at].changed=today()
	return store(data)

static func delete(note: Dictionary) -> String:
	var data: Dictionary=read()
	data.notes.erase(note)
	return store(data)

## A retry on the same day changes nothing: the first try after a gap is the one that shows whether the skill held.
static func practise(module_id: String, scenario_id: String, metrics: Dictionary={}) -> String:
	var data: Dictionary=read()
	var key: String=module_id+"/"+scenario_id
	if data.practised.get(key)==today(): return ""
	data.practised[key]=today()
	var tries: Dictionary=data.get_or_add("tries",{})
	tries[key]=([{"day":today(),"metrics":metrics}]+tries.get(key,[])).slice(0,2)
	return store(data)

## One module's first tries as two books for rubric_engine.gd, {} when no scenario was tried on two days. `now` is the latest
## day of each scenario and `then` the practice day before it; a scenario tried on one day is the same in both.
static func then_and_now(module_id: String) -> Dictionary:
	var out: Dictionary={"then":Rubric.new_book(),"now":Rubric.new_book(),"days":{}}
	var tries: Dictionary=read().get("tries",{})
	for key in tries:
		if key.get_slice("/",0)!=module_id: continue
		var scenario: String=key.get_slice("/",1)
		Rubric.record(out.now,scenario,tries[key][0].metrics)
		Rubric.record(out.then,scenario,tries[key].back().metrics)
		if tries[key].size()==2: out.days[scenario]=tries[key][1].day
	return {} if out.days.is_empty() else out

## "" when saved, otherwise the reason. The date is today or later.
static func agree(about: String, what: String, who: String, due: String) -> String:
	if what.strip_edges().is_empty() or who.strip_edges().is_empty(): return "Write the action and who will ask about it."
	if what.length()>LIMIT or who.length()>LIMIT: return "Keep the note to 280 characters or fewer."
	if not real_day(due): return "Write the date as year-month-day, for example 2027-03-01."
	if days_between(today(),due)<0: return "Choose today or a later date."
	var data: Dictionary=read()
	data.get_or_add("actions",[]).append({"about":about,"what":what,"who":who,"due":due,"written":today()})
	return store(data)

## Actions whose day has come and that nobody has talked about yet. A clock set back only makes them wait again.
static func due_actions(day: String=today()) -> Array:
	return read().get("actions",[]).filter(func(row): return not row.has("asked") and days_between(row.due,day)>=0)

static func day_after(day: String, days: int) -> String:
	return Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_datetime_string(day))+days*86400)

## The next reading of a measure, the first one when `row` is {}. `value` is null when the typed text was no number.
## The third reading is at least FADE_DAYS after the second. A day cannot lie ahead or before the reading it follows.
static func measure(row: Dictionary, about: String, what: String, better: String, value, day: String) -> String:
	if row.is_empty() and what.strip_edges().is_empty(): return "Write what you measure."
	if what.length()>LIMIT: return "Keep the note to 280 characters or fewer."
	if not value is float or value<0 or value>MOST_MEASURE: return "Write the figure as a number, 0 or more."
	if not real_day(day): return "Write the date as year-month-day, for example 2027-03-01."
	if days_between(day,today())<0: return "A figure cannot be from a day that has not come."
	var data: Dictionary=read()
	var checks: Array=data.get_or_add("checks",[])
	if row.is_empty(): checks.append({"about":about,"what":what,"better":better,"readings":[{"day":day,"value":value}]})
	else:
		var at: int=checks.find(row)
		if at<0 or checks[at].readings.size()>=3: return "That note is no longer in the journal."
		var readings: Array=checks[at].readings
		if days_between(readings.back().day,day)<0: return "This figure cannot be older than the one before it."
		if readings.size()==2 and days_between(readings[1].day,day)<FADE_DAYS: return "The third figure is for sixty days after the second or later."
		readings.append({"day":day,"value":value})
	return store(data)

## Measures whose sixty days are over and that have no third figure yet.
static func due_checks(day: String=today()) -> Array:
	return read().get("checks",[]).filter(func(row): return row.readings.size()==2 and days_between(row.readings[1].day,day)>=FADE_DAYS)

## Whole days from one day to another; below 0 when the device clock was set back.
static func days_between(from: String, to: String) -> int:
	return roundi((Time.get_unix_time_from_datetime_string(to)-Time.get_unix_time_from_datetime_string(from))/86400.0)
