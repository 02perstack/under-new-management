extends RefCounted

## HC-04 (sweep): work preferences, workplace trust and relationships for named employees, beside
## the ambitions, morale, rapport and life-event requests in crew_wellbeing.gd.
##
## Preferences are what a person likes about how they work (distinct from an ambition, which is
## what they want to become): finishing on time, extra hours, working beside familiar colleagues,
## learning on the job, or a steady station. Workplace trust (0-100) moves with how the owner
## treats them: kept preferences and answered requests build it, declined or ignored requests and
## repeated unmet preferences erode it. Relationships name each person's closest colleague from
## rapport. Records, trust and morale effects run only when s.business.crew_life is true (enable()),
## so existing balance and state are unchanged until the owner turns it on; summary() shows the
## default preference and starting trust without writing state.

const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const People=preload("res://game/sim/people.gd")
const PREFERENCES := {
	"on_time_finish":"likes to finish on time",
	"extra_hours":"welcomes extra paid hours",
	"familiar_team":"prefers working beside familiar colleagues",
	"learning":"likes learning on the job",
	"steady_station":"prefers one steady station",
}
const DEFAULT_PREFERENCES := {
	"Mara":"learning","Avery":"familiar_team","Jules":"on_time_finish","Dani":"steady_station",
	"Sam":"learning","Ren":"on_time_finish","Kit":"extra_hours","Noor":"familiar_team","Tomas":"steady_station","Lena":"learning",
}
const TRUST_START := 60
const TRUST_KEPT := 2
const TRUST_UNMET := -1
const TRUST_UNMET_STREAK := 3
const TRUST_REQUEST := {"approved":6,"declined":-8,"ignored":-5}
const MAX_LOG := 6

static func enabled(model) -> bool:
	return Wellbeing.enabled(model)

static func effects_on(model) -> bool:
	return enabled(model) and model.s.business.get("crew_life",false)==true

static func enable(model, on: bool=true) -> String:
	if not enabled(model): return "Crew life applies to a business crew."
	model.s.business.crew_life=on
	ensure(model)
	return "Crew preferences and trust %s." % ("affect morale" if on else "are shown only")

static func ensure(model) -> void:
	if not enabled(model): return
	for worker in model.s.workers:
		if not worker.has("life"):
			worker.life={"preference":DEFAULT_PREFERENCES.get(worker.name,preference_for(worker.name)),"trust":TRUST_START,"unmet":0,"log":[]}

static func preference_for(name: String) -> String:
	var keys: Array=PREFERENCES.keys()
	return keys[absi(hash(name))%keys.size()]

## Whether the preference was kept this shift, with a short reason.
static func preference_kept(model, index: int) -> Dictionary:
	var worker: Dictionary=model.s.workers[index]
	var shift: int=int(model.s.business.get("shift",1))
	var overtime: int=People.overtime_minutes(worker,shift)
	match str(worker.life.preference):
		"on_time_finish": return {"kept":overtime==0,"why":"finished on time" if overtime==0 else "worked %dm overtime" % overtime}
		"extra_hours": return {"kept":overtime>0,"why":"had extra hours" if overtime>0 else "no extra hours offered"}
		"familiar_team":
			var close: bool=Wellbeing.strongest_rapport(model,index)>=Wellbeing.RAPPORT_FAMILIAR
			return {"kept":close,"why":"worked beside a familiar colleague" if close else "no familiar colleague on the line"}
		"learning":
			var learning: bool=worker.has("practice") or worker.has("development_goal") or worker.has("practice_learner") or int(worker.get("training",0))>0 or worker.get("wellbeing",{}).get("served",false)
			return {"kept":learning,"why":"learned something this shift" if learning else "no learning this shift"}
		"steady_station":
			var moves: int=int(worker.get("life",{}).get("station_changes",0))
			return {"kept":moves<=1,"why":"kept a steady station" if moves<=1 else "moved between %d stations" % moves}
	return {"kept":true,"why":""}

## Called from crew_wellbeing close_shift before morale is settled; returns the morale change and
## appends reasons. Does nothing unless effects are on.
static func close_shift(model, index: int, reasons: Array[String]) -> int:
	if not effects_on(model): return 0
	ensure(model)
	var worker: Dictionary=model.s.workers[index]
	var life: Dictionary=worker.life
	var shift: int=int(model.s.business.get("shift",1))
	var change := 0
	var result: Dictionary=preference_kept(model,index)
	if result.kept:
		life.unmet=0
		adjust_trust(life,TRUST_KEPT)
		change+=1
	else:
		life.unmet=int(life.unmet)+1
		if int(life.unmet)>=TRUST_UNMET_STREAK: adjust_trust(life,TRUST_UNMET)
		change-=1
	var request: Dictionary=worker.get("wellbeing",{}).get("request",{})
	if not request.is_empty() and int(request.get("shift",-1))==shift:
		var status: String=str(request.get("status","pending"))
		if status=="pending": status="ignored"
		adjust_trust(life,int(TRUST_REQUEST.get(status,0)))
	change+=int((int(life.trust)-50)/25)
	life.station_changes=0
	var entry: Dictionary={"shift":shift,"preference":result.why,"trust":int(life.trust)}
	var event_log: Array=life.log
	event_log.append(entry)
	while event_log.size()>MAX_LOG: event_log.pop_front()
	if not result.why.is_empty(): reasons.append("%s (%s)" % [result.why,"preference kept" if result.kept else "preference not kept"])
	if int(life.trust)>=75: reasons.append("trusts the owner")
	elif int(life.trust)<=35: reasons.append("has lost trust in the owner")
	return change

static func adjust_trust(life: Dictionary, delta: int) -> void:
	life.trust=clampi(int(life.trust)+delta,0,100)

## Called from the tick when a worker starts processing at a station, to judge a steady-station
## preference without a per-minute history.
static func note_station(worker: Dictionary, station: int) -> void:
	if not worker.has("life"): return
	if int(worker.life.get("last_station",-1))!=station:
		worker.life.station_changes=int(worker.life.get("station_changes",0))+1
		worker.life.last_station=station

## Closest colleague by rapport, or empty.
static func closest(model, index: int) -> String:
	var best: int=-1
	var best_value: int=0
	for other in model.s.workers.size():
		if other==index or model.s.workers[other].has("departed"): continue
		var value: int=Wellbeing.rapport(model,index,other)
		if value>best_value:
			best_value=value
			best=other
	return model.s.workers[best].name if best>=0 else ""

static func summary(model, index: int) -> String:
	if not enabled(model): return ""
	var worker: Dictionary=model.s.workers[index]
	var life: Dictionary=worker.get("life",{"preference":DEFAULT_PREFERENCES.get(worker.name,preference_for(worker.name)),"trust":TRUST_START})
	var parts: PackedStringArray=[PREFERENCES.get(life.preference,life.preference),"trust %d" % int(life.trust)]
	var friend: String=closest(model,index)
	if not friend.is_empty(): parts.append("closest to %s" % friend)
	return "%s: %s" % [worker.name," · ".join(parts)]

static func valid(state: Dictionary) -> bool:
	if state.get("business",{}).has("crew_life") and not state.business.crew_life is bool: return false
	for worker in state.get("workers",[]):
		if not worker is Dictionary or not worker.has("life"): continue
		var life=worker.life
		if not life is Dictionary or life.get("preference") not in PREFERENCES: return false
		if not whole(life.get("trust"),0,100) or not whole(life.get("unmet"),0,100000): return false
		if life.has("station_changes") and not whole(life.station_changes,0,100000): return false
		if life.has("last_station") and not whole(life.last_station,-1,1000): return false
		var event_log=life.get("log")
		if not event_log is Array or event_log.size()>MAX_LOG: return false
		for entry in event_log:
			if not entry is Dictionary or not whole(entry.get("shift"),0,100000) or not whole(entry.get("trust"),0,100) or not entry.get("preference") is String: return false
	return true

static func whole(value, low: int, high: int) -> bool:
	return (value is int or value is float) and value>=low and value<=high and floor(value)==value
