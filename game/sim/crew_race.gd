extends RefCounted
## #1658: two crews play the same bad day. One number gives the factory of the seeded challenge and three faults, which arrive at
## the same minute for everybody whatever the crew does. A finished day is kept here as a team result file, and the same file
## carries it to the other crew's computer.

const Challenge=preload("res://game/sim/seeded_challenge.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Live=preload("res://game/sim/live_exercise.gd")
const Cohort=preload("res://game/sim/cohort_view.gd")
const LearnerRecord=preload("res://game/sim/learner_record.gd")
const RULES="crew-race-v1"
const DIR="user://crew_races"
const CREWS=2
const SAME_ORDER=["name","units","due","price","route"]
const SAME_FAULT=["fault","target","at","size"]
## What decides a race, in this order; the same order as the rankings of the seeded challenge. -1: less is better.
const MEASURES=[["on_time","Orders on time",1],["delivered","Orders delivered",1],["late","Minutes late",-1],["cash","Cash",1],["travel","Tiles walked",-1]]

static func mark(state: Dictionary) -> Dictionary:
	var found=state.get("workplace",{}).get("crew_race",{})
	return found if found is Dictionary else {}

## The faults of a number: {"fault","target","at","size"}. Only kinds that strike at their minute whatever is on the floor.
static func faults(number: int) -> Array:
	var state: Array=[number+104729]
	var first: int=Challenge.draw(state,4)
	return [["away",first,20+Challenge.draw(state,40),45+Challenge.draw(state,45)],
		["power",-1,90+Challenge.draw(state,50),15+Challenge.draw(state,15)],
		["away",(first+1+Challenge.draw(state,3))%4,170+Challenge.draw(state,50),30+Challenge.draw(state,30)]]

## The opening of this number: {"model","scenario"} or {"error"}.
static func opening(number, crew: String) -> Dictionary:
	var scenario: Dictionary=Challenge.generate(number)
	if scenario.has("error"): return scenario
	scenario.name="Crew race %d" % int(number)
	var parsed: Dictionary=Scenario.parse(JSON.stringify(scenario))
	if parsed.has("error"): return parsed
	for row in faults(int(number)):
		var problem: String=Live.plan(parsed.model,row[0],row[1],row[2],row[3])
		if not problem.is_empty(): return {"error":problem}
	parsed.model.s.workplace.crew_race={"seed":int(number),"rules":RULES,"crew":crew}
	parsed.model.set_factory_finish(1+int(number)%2) # as in the seeded challenge, so that it does not look like the Casual floor
	parsed.scenario=scenario
	return parsed

## A crew races a number once, so nobody knows the faults before they come.
static func start(number, crew: String) -> Dictionary:
	crew=crew.strip_edges()
	if crew.is_empty(): return {"error":"Type a name for your crew."}
	if Challenge.valid_seed(number):
		var kept: Array=results(int(number))
		if kept.any(func(row): return row.team==crew): return {"error":"This crew has raced that number already. Take another name or another number."}
		if kept.size()>=CREWS: return {"error":"Both days of this race are in already. Take another number, or delete its results."}
	return opening(number,crew)

## One finished day, read from a team result file: the row of CohortView.team_result with "team", "seed", "late", "travel" and
## "faults". A day that began or went differently from its number is refused.
static func entry(text: String) -> Dictionary:
	var row: Dictionary=Cohort.team_result(text)
	if row.has("error"): return row
	var state: Dictionary=Save.normalize(JSON.parse_string(text)).current
	var race: Dictionary=mark(state)
	if not Challenge.valid_seed(race.get("seed")) or not race.get("crew") is String or race.crew.strip_edges().is_empty() or race.crew.length()>LearnerRecord.NAME_MAX+4:
		return {"error":"This file is not the result of a crew race."}
	if race.get("rules")!=RULES: return {"error":"This race was played with another version of the rules."}
	var start: Dictionary=opening(race.seed,race.crew).model.s
	if int(state.minute)!=int(start.minute)+300: return {"error":"This crew has not finished its day."}
	var played: Array=state.get(Live.KEY,{}).get("faults",[])
	if not same(state.jobs,start.jobs,SAME_ORDER) or not same(played,start[Live.KEY].faults,SAME_FAULT): return {"error":"This day had other orders or other faults than its number gives."}
	return row.merged({"team":race.crew,"seed":int(race.seed),"late":minutes_late(state),"travel":int(state.travel),"faults":played},true)

## The lateness of all orders together. An order that never left counts until the end of the day.
static func minutes_late(state: Dictionary) -> int:
	return state.jobs.reduce(func(sum,job): return sum+maxi(0,(int(state.minute) if int(job.finished)<0 else int(job.finished))-int(job.due)),0)

static func same(rows: Array, others: Array, fields: Array) -> bool:
	return rows.size()==others.size() and range(rows.size()).all(func(index): return fields.all(func(field): return rows[index].get(field)==others[index].get(field)))

## The kept days of a number by the name of the crew; `mine` were played on this computer, `export` is the file to send.
static func results(number: int) -> Array:
	var rows: Array=[]
	if not DirAccess.dir_exists_absolute(DIR): return rows
	for file in DirAccess.get_files_at(DIR):
		if not file.begins_with("%d-" % number): continue
		var stored=LearnerRecord.quiet_parse(FileAccess.get_file_as_string(DIR.path_join(file)))
		if not stored is Dictionary or not stored.get("team") is String or not stored.get("export") is String: continue
		var row: Dictionary=entry(stored.export)
		if row.has("error") or row.seed!=number: continue
		rows.append(row.merged({"team":stored.team,"export":stored.export,"mine":stored.get("mine",false)==true,"file":file},true))
	rows.sort_custom(func(a,b): return a.team.naturalnocasecmp_to(b.team)<0)
	return rows.slice(0,CREWS)

## Keeps a finished day and returns its row or {"error"}. The first finished day of a crew on this computer counts, so opening
## the report again changes nothing. `mine` is false for the other crew's file; a crew with the same name gets a 2 behind it.
static func keep(text: String, mine: bool, number: int=-1) -> Dictionary:
	var row: Dictionary=entry(text)
	if row.has("error"): return row
	if number>=0 and row.seed!=number: return {"error":"This file is from another race: number %d.","detail":row.seed}
	var kept: Array=results(row.seed)
	for other in kept: if other.attempt_id==row.attempt_id or mine and other.mine and other.team==row.team: return other
	if kept.size()>=CREWS: return {"error":"Both days of this race are in already. Take another number, or delete its results."}
	if kept.any(func(other): return other.team==row.team): row.team+=" (2)"
	DirAccess.make_dir_recursive_absolute(DIR)
	var path: String=DIR.path_join("%d-%s.json" % [row.seed,row.team.sha256_text()])
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null or not file.store_string(JSON.stringify({"team":row.team,"mine":mine,"export":text})): return {"error":"The result of the race could not be written."}
	return row

static func forget(number: int) -> void:
	for row in results(number): DirAccess.remove_absolute(DIR.path_join(row.file))

## The first measure in which two days differ: {"winner": 0 or 1, "measure": its row in MEASURES}, or {} when every figure is the same.
static func decide(a: Dictionary, b: Dictionary, measures: Array=MEASURES) -> Dictionary:
	for measure in measures:
		if a[measure[0]]!=b[measure[0]]: return {"winner":int((a[measure[0]]<b[measure[0]])==(measure[2]>0)),"measure":measure}
	return {}
