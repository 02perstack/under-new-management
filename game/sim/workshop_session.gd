extends RefCounted
## Session pack (#65): one case, its learning objectives and a wall-clock limit. The case is the existing
## scenario format, so two machines given the same pack open the same factory. Data only; imported packs are untrusted.

const Units=preload("res://game/sim/units.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Pack=preload("res://game/sim/content_pack.gd")
const Module=preload("res://game/sim/method_module.gd")
const Text=preload("res://game/sim/module_text.gd")
const FORMAT="work-in-motion-session"
const VERSION=1
const FileVersion=preload("res://game/sim/file_version.gd")
const MAX_BYTES=131072
const MAX_MINUTES=240
const KEYS=["format","version","id","name","objectives","minutes","pause_allowed","scenario","module"]
## The five steps of every session (T-095): name, share of the time in percent, and what the group does.
const STEPS=[
	["Predict",15,"Read the brief. Everybody writes down what they expect to happen, and why."],
	["Run",35,"Do it: run the shift, or answer the lesson. Stop when something surprises you."],
	["Compare",15,"Put the result beside the predictions. What was different, and what caused it?"],
	["Replan",20,"Change one decision, say what you expect now, and try again."],
	["Discuss",15,"What would you do the same at your own work? Who decides, and what is the first step?"]]
## #1759, beside each step: is it the core of the session, what must be left of it, what to cut (share of the step) and what to add (minutes).
const ADAPT=[
	{"core":true,"keep":"Everybody has a prediction in writing.","cut":[0.3,"Write only, and do not read the predictions aloud."],"add":[3,"Let each group first tell one story from its own work."]},
	{"core":false,"keep":"One run that surprises somebody.","cut":[0.5,"Stop at the first surprise."],"add":[5,"Predict once more before the next decision, and go on."]},
	{"core":true,"keep":"The result stands beside the predictions.","add":[3,"Begin in silence: everybody reads the result and notes one surprise."]},
	{"core":false,"keep":"Every group names the one change it would make.","cut":[0.75,"Say the change aloud and do not try it."],"add":[5,"Test a second change, one at a time."]},
	{"core":true,"keep":"One first step that can be finished tomorrow.","add":[3,"Everybody writes one line before anybody speaks."]}]
## Differences below half a minute are not worth a change of plan.
const CLOSE=30000

## Cuts or additions in whole minutes for the steps still to come. `need` is what each step still takes, in milliseconds.
static func offers(need: Array, step: int, shorten: bool) -> Array:
	var out: Array=[]
	for index in range(step,STEPS.size()):
		var row: Dictionary=ADAPT[index]
		if shorten and not row.has("cut"): continue
		var minutes: int=-roundi(need[index]/60000.0*row.cut[0]) if shorten else int(row.add[0])
		if minutes!=0: out.append({"step":index,"minutes":minutes,"text":row["cut" if shorten else "add"][1]})
	return out

## The offers to tick first for a gap (time left minus time needed): cuts outside the core until it fits, or additions that fit in.
static func suggest(found: Array, gap: int) -> Array:
	if absi(gap)<=CLOSE: return []
	var order: Array=range(found.size())
	order.sort_custom(func(a,b): return [int(ADAPT[found[a].step].core),-absi(found[a].minutes),a]<[int(ADAPT[found[b].step].core),-absi(found[b].minutes),b] if gap<0 else a>b)
	var out: Array=[]
	var late: bool=gap<0
	for index in order:
		var after: int=gap-int(found[index].minutes)*60000
		if gap<-CLOSE if late else after>=-CLOSE:
			out.append(index)
			gap=after
	return out

## What each step takes after the chosen changes. When even that is too long, every step gives up the same share, so the last one still happens.
static func adapted(need: Array, step: int, chosen: Array, left: int) -> Array:
	var out: Array=need.duplicate()
	for offer in chosen: out[offer.step]=maxi(0,out[offer.step]+offer.minutes*60000)
	var total: int=out.slice(step).reduce(func(sum,part): return sum+part,0)
	if total>left: for index in range(step,out.size()): out[index]=int(float(out[index])*left/total)
	return out

## Prepared sessions: id, name, case file, wall-clock minutes and what the room should learn.
const PREPARED=[
	["rush-order","The Rush Order","rush-order",20,["Plan qualified coverage before the outage.","Protect the premium order without losing the others.","Explain what the Ghost comparison shows."]],
	["late-kit","The late kit","late-kit",15,["Decide whether buying ahead protects delivery.","State what the decision costs in cash."]]
]

static func prepared(index: int) -> Dictionary:
	var row: Array=PREPARED[index]
	return {"format":FORMAT,"version":VERSION,"id":row[0],"name":row[1],"objectives":row[4].duplicate(),"minutes":row[3],"pause_allowed":true,
		"scenario":JSON.parse_string(FileAccess.get_file_as_string("res://Training/%s.json" % row[2]))}

## A session of any case (T-093). `objectives` are cut to what a pack may hold.
static func of_case(id: String, name: String, scenario: Dictionary, objectives: Array, minutes: int) -> Dictionary:
	return made(id,name,objectives,minutes).merged({"scenario":scenario})

## A session of one method lesson, with the lesson's own outcomes and planned minutes.
static func of_module(module: Dictionary, name: String, lang: String) -> Dictionary:
	return made(str(module.id),name,module.outcomes.map(func(outcome): return Text.pick(outcome.text,lang)),int(module.instructor.session_minutes)).merged({"module":str(module.id)})

static func made(id: String, name: String, objectives: Array, minutes: int) -> Dictionary:
	return {"format":FORMAT,"version":VERSION,"id":id.get_file().to_lower().left(48),"name":name.left(80),"objectives":objectives.slice(0,8).map(func(line): return str(line).left(200)),
		"minutes":minutes,"pause_allowed":true}

static func parse(text: String) -> Dictionary:
	if text.to_utf8_buffer().size()>MAX_BYTES: return {"error":"Session pack exceeds the 128 KiB limit."}
	var json=JSON.new()
	if json.parse(text.trim_prefix("﻿"))!=OK: return {"error":"Session pack is not valid JSON."}
	var pack=json.data
	var wrong_version: String=FileVersion.refusal(pack.get("version") if pack is Dictionary and str(pack.get("format"))==FORMAT else null)
	if not wrong_version.is_empty(): return {"error":wrong_version}
	if not pack is Dictionary or not Pack.only_keys(pack,KEYS) or str(pack.get("format"))!=FORMAT or not Units.whole(pack.get("version"),VERSION,VERSION):
		return {"error":"Expected a version 1 session pack."}
	if not Pack.valid_id(pack.get("id")) or not Pack.valid_name(pack.get("name")): return {"error":"A session needs a lowercase identifier and a readable name."}
	var objectives=pack.get("objectives")
	if not objectives is Array or objectives.is_empty() or objectives.size()>8 \
		or not objectives.all(func(line): return line is String and not line.strip_edges().is_empty() and line.length()<=200):
		return {"error":"A session needs 1–8 learning objectives of up to 200 characters."}
	var minutes=pack.get("minutes")
	if not minutes is float or minutes!=floorf(minutes) or minutes<1 or minutes>MAX_MINUTES: return {"error":"The time limit is 1–240 minutes."}
	if not pack.get("pause_allowed") is bool: return {"error":"Say whether the timer may be paused."}
	if pack.has("module")==pack.has("scenario"): return {"error":"A session has one case or one lesson."}
	if pack.has("module"):
		return {"pack":pack,"code":code(pack)} if pack.module is String and pack.module in Module.list() else {"error":"This version of the game does not have that lesson."}
	if not pack.get("scenario") is Dictionary or not Pack.data_only(pack.scenario): return {"error":"The session case must be data only."}
	var checked: Dictionary=Scenario.parse(JSON.stringify(pack.scenario))
	if checked.has("error"): return {"error":"Session case: "+checked.error}
	return {"pack":pack,"code":code(pack)}

## Short code a trainer reads aloud: the same pack gives the same code on every machine, whatever its layout.
static func code(pack: Dictionary) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(pack)),"",true).sha256_text().left(8).to_upper()

## What a team hands in when time runs out, including the unfinished shift. For a lesson: the tries in its book.
static func result(pack: Dictionary, model) -> Dictionary:
	if pack.has("module"): return {"session":pack.id,"code":code(pack),"lesson":pack.module,"attempts":model.s.get("method_modules",{}).get(pack.module,{}).get("attempts",[]).duplicate(true)}
	return {"session":pack.id,"code":code(pack),"case":str(model.s.get("workplace",{}).get("name","")),"minute":int(model.s.minute),
		"delivered":int(model.s.completed),"on_time":int(model.on_time()),"open_orders":int(model.open_orders()),"cash":int(model.s.cash),
		"state":model.s.duplicate(true)}
