extends RefCounted
## #1665: one situation a week, the same for everybody, because its number is the ISO year and week. It is a day of the crew race
## (crew_race.gd) with a number that nobody can type there. One attempt counts. It is kept on this device only, with the place where
## it was left, so a closed game goes on with it. The solutions of a week open when the week is over.

const Challenge=preload("res://game/sim/seeded_challenge.gd")
const Race=preload("res://game/sim/crew_race.gd")
const Cohort=preload("res://game/sim/cohort_view.gd")
const LearnerRecord=preload("res://game/sim/learner_record.gd")
const DIR="user://weekly_challenges"
## Ten digits: the fields for a seed and for a race take nine, so this week cannot be tried there first.
const BASE=1000000000
## What the game tries on the morning of a past week: nothing, or one change.
const PLANS=[["nothing",0],["limit",2],["value",0],["train",0],["train",3],["machine",0],["machine",1],["machine",2]]
const LISTED=6

static func day_number(year: int, month: int, day: int) -> int:
	return int(Time.get_unix_time_from_datetime_dict({"year":year,"month":month,"day":day}))/86400

## The ISO week of a date as year*100+week, so a later week is a larger number. The Thursday decides to which year a week belongs.
static func of_day(date: Dictionary, weeks_back: int=0) -> int:
	var day: int=day_number(int(date.year),int(date.month),int(date.day))-7*weeks_back
	var thursday: int=day-posmod(day+3,7)+3 # day 0, 1 January 1970, was a Thursday
	var year: int=int(Time.get_date_dict_from_unix_time(thursday*86400).year)
	return year*100+(thursday-day_number(year,1,1))/7+1

static func title(week: int) -> String: return "%d-W%02d" % [week/100,week%100]

## The week that this shift belongs to, or 0.
static func of_state(state: Dictionary) -> int:
	var number=Race.mark(state).get("seed")
	return int(number)-BASE if Challenge.valid_seed(number) and number>BASE else 0

## The opening of a week: {"model","scenario"} or {"error"}.
static func opening(week: int) -> Dictionary:
	var found: Dictionary=Race.opening(BASE+week,title(week))
	if found.has("error"): return found
	found.scenario.name="Weekly challenge %s" % title(week)
	found.model.s.workplace.name=found.scenario.name
	return found

# ---------------------------------------------------------------- the one attempt

static func path_of(week: int) -> String: return DIR.path_join("%d.json" % week)

## {"place": a portable save of the open attempt, "export": the finished day, "seen": the solutions were opened first}
static func read(week: int) -> Dictionary:
	for path in [path_of(week),path_of(week)+".previous"]:
		if not FileAccess.file_exists(path): continue
		var value=LearnerRecord.quiet_parse(FileAccess.get_file_as_string(path))
		if value is Dictionary: return value
	return {}

## "new", "open" (begun, not finished), "done", or "closed" (the solutions were seen without a finished day).
static func status(week: int) -> String:
	var kept: Dictionary=read(week)
	if kept.is_empty(): return "new"
	if not str(kept.get("export","")).is_empty(): return "done"
	return "closed" if kept.get("seen",false)==true else "open"

## "" or why not.
static func write(week: int, changes: Dictionary) -> String:
	DirAccess.make_dir_recursive_absolute(DIR)
	return "" if Challenge.persist(read(week).merged(changes,true),path_of(week)).is_empty() else "The attempt of this week could not be written. Free some disk space, then try again."

## Keeps the first finished day of an open attempt and returns its row or {"error"}.
static func keep(text: String) -> Dictionary:
	var row: Dictionary=Race.entry(text)
	if row.has("error"): return row
	var week: int=int(row.seed)-BASE
	if week<=0 or status(week)!="open": return {"error":"This run is practice. It is not scored."}
	var problem: String=write(week,{"export":text,"place":""})
	return row if problem.is_empty() else {"error":problem}

## The player's own day of a week with its "export", or {}.
static func own(week: int) -> Dictionary:
	var text: String=str(read(week).get("export",""))
	var row: Dictionary=Race.entry(text)
	return {} if row.has("error") else row.merged({"export":text})

# ---------------------------------------------------------------- after the week

static func over(week: int, today: Dictionary) -> bool: return week<of_day(today)

## The weeks that are over, the newest first: last week, and every week that was begun on this device.
static func past(today: Dictionary) -> Array:
	var weeks: Dictionary={of_day(today,1):true}
	if DirAccess.dir_exists_absolute(DIR):
		for file in DirAccess.get_files_at(DIR):
			var week: int=int(file.get_basename())
			if file.ends_with(".json") and week>0 and over(week,today): weeks[week]=true
	var out: Array=weeks.keys()
	out.sort()
	out.reverse()
	return out.slice(0,LISTED)

## One change on the morning of a day. "" or the answer of the factory.
static func change(model, plan: Array) -> String:
	match plan[0]:
		"limit": return model.set_wip_cap(plan[1])
		"value": return model.set_dispatch_policy("High value")
		"train": return model.train(plan[1])
		"machine": # a second machine two tiles behind the first of its kind
			var first: Array=model.s.stations.filter(func(station): return int(station.kind)==plan[1])
			return model.place(plan[1],model.cell_vec(first[0].cell)+Vector2i(0,2))
	return ""

static func figures(model) -> Dictionary:
	return {"on_time":model.on_time(),"delivered":int(model.s.completed),"late":Race.minutes_late(model.s),"cash":int(model.s.cash),"travel":int(model.s.travel)}

## The best of PLANS in this week, played through the same simulation, as a row of Race.entry.
static func solve(week: int) -> Dictionary:
	var unchanged=null
	var best=null
	for plan in PLANS:
		var found: Dictionary=opening(week)
		if found.has("error"): return found
		var model=found.model
		change(model,plan)
		for minute in 300: model.tick()
		if unchanged==null: unchanged=model
		if best==null or Race.decide(figures(best),figures(model)).get("winner",0)==1: best=model
	return Race.entry(Cohort.team_export(best,unchanged))
