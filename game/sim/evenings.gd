extends RefCounted
## #1627: what a shift did to somebody's evening. As a shift ends, one thing that happened to one person in it who went home is noted, and the report
## shows that person at home (game/data/evening_scenes.json, evening_ui.gd). Nothing in the shop follows from it and nothing is counted.
## Optional state.evenings: [{"shift", "id", "name"}], the newest last.
const Units=preload("res://game/sim/units.gd")
const People=preload("res://game/sim/people.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const Recognition=preload("res://game/sim/recognition.gd")
const KEY="evenings"
## What the decisions of a day did to somebody comes before what the work did.
const ORDER=["hard_talk","thanked","declined","time_off","worn_out","overtime"]
const REPEAT=6 ## shifts before the same scene is told again
const KEPT=6

static func happened(model, who: int, id: String) -> bool:
	var worker: Dictionary=model.s.workers[who]
	var shift: int=People.current_shift(model)
	match id:
		"hard_talk":
			var rec: Dictionary=model.s.get(Talk.KEY,{}).get("trust",{}).get(str(who),{})
			return not rec.get("talks",[]).is_empty() and int(rec.talks.back())>=model.shift_start() and int(rec.effect)>0 # work goes slower after it
		"thanked": return Recognition.said(model,who).any(func(rec): return int(rec.shift)==shift and Recognition.landed(worker,rec))
		"declined","time_off":
			var request: Dictionary=worker.get("wellbeing",{}).get("request",{})
			return int(request.get("shift",0))==shift and request.status==("declined" if id=="declined" else "approved")
		"worn_out": return int(worker.get("wellbeing",{}).get("fatigue",0))>=Wellbeing.EXHAUSTED
		"overtime": return People.overtime_minutes(worker,shift)>0
	return false

static func advance(model) -> void:
	if model.is_campaign() and model.shift_ended() and not model.s.business.has("authored_day"): choose(model)

## One scene at the most, not on two evenings in a row, and not the same one soon again.
static func choose(model) -> void:
	var shift: int=People.current_shift(model)
	var told: Array=model.s.get(KEY,[])
	var awake: Array=model.s.business.get("night",{}).get("crew",[]).map(func(who): return str(model.s.workers[who].name))
	if not told.is_empty() and int(told.back().shift)==shift and told.back().name in awake: told.pop_back() # chosen before the night run
	if told.any(func(row): return int(row.shift)>=shift-1): return
	for id in ORDER:
		if told.any(func(row): return row.id==id and int(row.shift)>shift-REPEAT): continue
		for who in model.s.workers.size():
			if model.s.workers[who].has("departed") or str(model.s.workers[who].name) in awake or not happened(model,who,id): continue
			told.append({"shift":shift,"id":id,"name":str(model.s.workers[who].name)})
			if told.size()>KEPT: told.pop_front()
			model.s[KEY]=told
			return

## The scene of the shift that has just ended, or {}.
static func tonight(model) -> Dictionary:
	var told: Array=model.s.get(KEY,[])
	return told.back() if model.shift_ended() and not told.is_empty() and int(told.back().shift)==People.current_shift(model) else {}

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	return state[KEY] is Array and state[KEY].size()<=KEPT and state.get("business") is Dictionary and state[KEY].all(func(row): return row is Dictionary \
		and Units.whole(row.get("shift"),1,int(state.business.get("shift",1))) and row.get("id") is String and row.id in ORDER and row.get("name") is String and row.name.length()<=100)
