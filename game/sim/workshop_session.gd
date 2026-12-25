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
	if not pack is Dictionary or not Pack.only_keys(pack,KEYS) or pack.get("format")!=FORMAT or not Units.whole(pack.get("version"),VERSION,VERSION):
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
