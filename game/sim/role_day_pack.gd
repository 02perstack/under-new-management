extends RefCounted
## #1551: an assessed role day from a file that a trainer keeps. The public project holds only practice days, because everybody can read
## their answers. The file has the same data as a day in role-days.json and passes the same checks before it can start:
## {"format": FORMAT, "version": 1, "id", "goals_shown"?: bool, "day": {...}}. It is read, never copied: closing the game forgets it.
const Pack=preload("res://game/sim/content_pack.gd")
const Units=preload("res://game/sim/units.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const FORMAT="under-new-management-role-day"
const FileVersion=preload("res://game/sim/file_version.gd")
const MAX_LENGTH=960 # minutes of one day
const MAX_NUMBER=100000
const MAX_MOMENTS=8
const MAX_OPTIONS=6
## The parts of the older scripted case that a day on the screen does not use; a file may leave them out.
const DEFAULTS={"issue":0,"epic":0,"sees":[],"labels":{},"hidden":[],"may":[],"setup":{},"decisions":[],"cast":{}}
const TIMING=["at","in","wait","if","also","after","else","told","by"] # what any decision may carry beside its own values
const FREE=["note","title","owner","reason","look","fix","proof","key"] # words of the story; every other word must be one that a built-in day uses
const PLACES=["worker","station","learner","mentor","holder","backup"] # numbers that point at one of the first four people or machines

static func parse(text: String) -> Dictionary:
	if text.to_utf8_buffer().size()>Pack.MAX_BYTES: return {"error":"The file is larger than 2 MB."}
	var json:=JSON.new()
	if json.parse(text.trim_prefix("\uFEFF"))!=OK or not json.data is Dictionary: return {"error":"The file is damaged or is not a role day."}
	var file: Dictionary=json.data
	var wrong_version: String=FileVersion.refusal(file.get("version") if str(file.get("format"))==FORMAT else null)
	if not wrong_version.is_empty(): return {"error":wrong_version}
	if str(file.get("format"))!=FORMAT or not Units.whole(file.get("version"),1,1) or not Pack.only_keys(file,["format","version","id","goals_shown","day"]): return {"error":"The file is damaged or is not a role day."}
	if not Pack.valid_id(file.get("id")) or not file.get("goals_shown",false) is bool: return {"error":"The day needs an id of small letters, digits and hyphens."}
	if not file.get("day") is Dictionary or not Pack.data_only(file.day): return {"error":"A role day holds data only: no scripts, files or web addresses."}
	var day: Dictionary=DEFAULTS.duplicate(true).merged(file.day,true)
	for pair in [["question","play_question"],["debrief","play_debrief"],["goals","play_goals"],["tradeoffs","play_tradeoffs"]]: if not day.has(pair[0]) and day.has(pair[1]): day[pair[0]]=day[pair[1]]
	day.review={"status":RoleDay.UNCHECKED} # a file cannot claim a check, as no built-in day can
	for left_out in ["vary","examples"]: if day.has("play_"+left_out) or day.get("play") is Dictionary and day.play.has(left_out): return {"error":"An assessed day has no versions and no examples."}
	day.erase("play_goals_open")
	day.erase("play_harm") # the floor itself still counts who paid
	day.erase("play_own") # an assessed day asks for picks only
	var bad: String=shape(day)
	if bad.is_empty(): bad=", ".join(RoleDay.problems(file.id,day).slice(0,1))
	if not bad.is_empty(): return {"error":"The day breaks a rule: %s","detail":bad}
	var id: String="assessed/"+str(file.id)
	RoleDay.assessed[id]={"day":day,"goals_shown":bool(file.get("goals_shown",false))}
	bad=trial(id,day)
	if not bad.is_empty():
		RoleDay.assessed.erase(id)
		return {"error":"The day breaks a rule: %s","detail":bad}
	return {"id":id}

## problems() reads the data as an author of the project wrote it; a file from outside must first have its shape.
static func shape(day: Dictionary) -> String:
	for key in ["title","question","debrief","play_debrief","labels","setup","cast","research","play"]: if not day.get(key) is Dictionary: return key+" is missing"
	for key in ["sees","hidden","may","goals","decisions","tradeoffs","moments","play_goals"]: if not day.get(key) is Array or not day[key].all(func(row): return row is Dictionary or row is String): return key+" is missing"
	for key in ["play_also","play_reasons","play_tradeoffs"]: if not day.get(key,[]) is Array or not day.get(key,[]).all(func(row): return row is Dictionary): return key+" is not a list"
	for part in ["duties","rhythm","authority","safety","sources"]: if not day.research.get(part) is Array or not day.research[part].all(func(row): return row is Dictionary): return "research lacks "+part
	if not day.research.sources.all(func(source): return source.get("id") is String): return "a source has no id"
	for list in ["hidden","goals","decisions","tradeoffs","moments","play_goals"]: if not day[list].all(func(row): return row is Dictionary): return list+" holds something else than entries"
	if not day.hidden.all(func(row): return row.get("id") is String) or not day.decisions.all(func(row): return row.get("do") is String): return "an entry has no id"
	if not day.cast.values().all(func(row): return RoleDay._both(row)): return "a person has no job in both languages"
	var play: Dictionary=day.play
	if not Units.whole(play.get("length"),10,MAX_LENGTH): return "length is 10 to %d minutes" % MAX_LENGTH
	if not play.get("setup") is Dictionary or not play.get("events",[]) is Array or not play.get("measures",[]) is Array or not play.get("measures",[]).all(func(key): return key is String): return "play is incomplete"
	if not Units.whole(play.get("station",-1),-1,3) or not Units.whole(play.get("hazard_at",0),0,MAX_LENGTH) or not play.get("overnight",false) is bool or not play.get("bench_search",false) is bool: return "play is incomplete"
	var window=play.get("view",{})
	if not window is Dictionary or not window.is_empty() and not (window.get("sees") is Array and window.get("labels") is Dictionary and window.get("hidden",[]) is Array and window.get("hidden",[]).all(func(row): return row is Dictionary and row.get("id") is String)): return "the view is incomplete"
	if play.setup.has("scenario") and Pack.Scenario.parse(JSON.stringify(play.setup.scenario)).has("error"): return "its site cannot be loaded"
	if not known_setup(play.setup): return "the setup uses something no built-in day uses"
	if day.moments.is_empty() or day.moments.size()>MAX_MOMENTS: return "a day has 1 to %d decisions" % MAX_MOMENTS
	if day.play_goals.is_empty() or not day.play_goals.all(func(goal): return goal.get("fact") is String and Units.whole(goal.get("at_least"),-MAX_NUMBER,MAX_NUMBER)): return "a goal needs a fact and a number"
	var before: int=-1
	var decisions: Array=play.get("events",[]).duplicate()
	for event in decisions: if not event is Dictionary or not Units.whole(event.get("at"),0,int(play.length)): return "an event has no minute"
	for moment in day.moments:
		if not Units.whole(moment.get("at"),before+1,int(play.length)): return "the decisions are not in order"
		before=int(moment.at)
		if not moment.get("options") is Array or moment.options.size()<2 or moment.options.size()>MAX_OPTIONS or not lines(moment.get("also",[])): return "a decision has 2 to %d options" % MAX_OPTIONS
		for key in ["apart","ask","quiet"]: moment.erase(key)
		for option in moment.options:
			if not option is Dictionary or not option.get("do",[]) is Array or not lines(option.get("also",[])): return "an option is incomplete"
			if option.has("when") and not (option.when is Dictionary and option.when.get("fact") is String and Units.whole(option.when.get("at_least"),-MAX_NUMBER,MAX_NUMBER)): return "an option is incomplete"
			if option.has("moments") or option.has("play_goals"): return "a choice of a file cannot change the decisions or goals that follow"
			option.erase("join") # a joined answer of a file is one more answer in the list
			decisions.append_array(option.get("do",[]))
	if not lines(day.get("play_also",[])): return "play_also is incomplete"
	for reason in day.get("play_reasons",[]): if not Units.whole(reason.get("moment"),0,day.moments.size()-1) or not reason.get("options") is Array or not reason.options.all(func(option): return Units.whole(option,0,MAX_OPTIONS)): return "a check of the reasoning is incomplete"
	for decision in decisions:
		var wrong: String=known_decision(decision)
		if not wrong.is_empty(): return wrong
	day.get_or_add("play_best",range(day.moments.size()).map(func(_moment): return 0)) # as in role-days.json: the first options
	var best=day.play_best
	if not best is Array or best.size()!=day.moments.size() or not range(best.size()).all(func(index): return Units.whole(best[index],0,day.moments[index].options.size()-1)): return "play_best names one option for each decision"
	return ""

static func lines(value) -> bool:
	return value is Array and value.all(func(line): return line is Dictionary and line.get("fact") is String and ["at_least","at_most"].all(func(limit): return Units.whole(line.get(limit,0),-MAX_NUMBER,MAX_NUMBER)))

static var _uses: Dictionary={} # decision -> the values each built-in day gives it
static var _setups: Dictionary={} # part of a setup -> every built-in example

static func _learn() -> void:
	if not _uses.is_empty(): return
	for day in RoleDay.roles().values()+RoleDay.dilemmas().values():
		if not day.has("moments"): continue
		for key in day.play.setup: _setups.get_or_add(key,[]).append(day.play.setup[key])
		var all: Array=day.play.get("events",[]).duplicate()
		for moment in day.moments: for option in moment.options: all.append_array(option.get("do",[]))
		for decision in all: _uses.get_or_add(str(decision["do"]),[]).append(own(decision))

static func own(decision: Dictionary) -> Dictionary:
	var values: Dictionary=decision.duplicate()
	for key in TIMING+["do"]: values.erase(key)
	return values

## A decision is accepted when a built-in day gives the same one the same values, by name and kind.
static func known_decision(decision) -> String:
	if not decision is Dictionary or not decision.get("do") is String: return "a decision has no name"
	_learn()
	var name: String=decision["do"]
	if not _uses.has(name): return "unknown decision "+name.left(40)
	for key in ["at","in","wait"]: if not Units.whole(decision.get(key,0),0,MAX_LENGTH): return name+" has a wrong "+key
	if not lines(decision.get("if",[])) or not lines(decision.get("also",[])) or not decision.get("told",false) is bool: return name+" is incomplete"
	var values: Dictionary=own(decision)
	for key in values:
		if (key in PLACES and not Units.whole(values[key],0,3)) or not small(values[key]) or (values[key] is String and key not in FREE and not _uses[name].any(func(use): return use.get(key)==values[key])): return "%s has a wrong %s" % [name,key.left(40)]
	return "" if _uses[name].any(func(use): return use.size()==values.size() and use.keys().all(func(key): return values.has(key) and like(use[key],values[key]))) else name+" does not have the values a built-in day gives it"

static func known_setup(setup: Dictionary) -> bool:
	_learn()
	if setup.has("case"): return setup.size()==1 and setup["case"] in _setups["case"]
	return (setup.has("scenario") or Units.whole(setup.get("business"),0,3)) and setup.keys().all(func(key): return _setups.has(key) and small(setup[key]) and _setups[key].any(func(example): return like(example,setup[key])))

static func like(example, value) -> bool:
	if example is Dictionary: return value is Dictionary
	if example is Array: return value is Array and value.size()<=24 and (example.is_empty() or value.all(func(part): return like(example[0],part)))
	return typeof(example)==typeof(value) or (example is int or example is float) and (value is int or value is float)

static func small(value) -> bool:
	if value is Dictionary: return value.values().all(small)
	if value is Array: return value.all(small)
	return not (value is int or value is float) or absf(value)<=MAX_NUMBER

## The day is played once from end to end, in both languages, before anybody sees it.
static func trial(id: String, day: Dictionary) -> String:
	var best: Array=day.play_best.map(func(pick): return int(pick))
	for spanish in [false,true]:
		var played: Dictionary=RoleDay.play(id,best,spanish)
		if not played.get("done",false) or not played.get("valid",false): return "it cannot be played to its end"
		if (played.debrief+"".join(played.log)).contains("{"): return "a text names a figure the day does not measure"
		if not played.goals.all(func(goal): return goal.met): return "play_best does not meet every goal"
	return ""
