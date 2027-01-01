extends RefCounted
## #1631: what becomes of somebody who spoke up. In a campaign the first person who reports a concern or a near miss is followed over the
## next twelve shifts. Five small things happen to them, each of them too small to complain about. The supervisor can step in until the
## shift ends, in front of everybody or alone. What is left to stand adds up: the person tells less, then the others do, then the person
## goes. Kept as workers[i].spoke_up = {"since", "place", "rows": [{"shift", "peer", "answer"}], "end"}, so it moves with the person.
## The texts are in game/data/spoke_up.json. Shifts, minutes and points are game assumptions.
const Units=preload("res://game/sim/units.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const Prep=preload("res://game/sim/shift_preparation.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const KEY="spoke_up"
const STEPS=[1,3,6,9,12] ## shifts after the report
const ANSWERS={"open":0,"alone":1,"none":2} ## what each leaves behind
const MINUTES={"open":3,"alone":5}
const ENDS=["","thanked","passed","left"]
const PASSED=4 ## from here the person is passed over, and from GOES on they leave
const GOES=8
const CAUSE="passed over after speaking up"

static func on(model) -> bool:
	return model.is_campaign() and not model.s.business.has("authored_day") and not model.s.get("casual_factory",false)

## The roster place of the person whose story is going on, or -1.
static func followed(model) -> int:
	return model.s.workers.find_custom(func(worker): return worker.has(KEY) and worker[KEY].end=="" and not worker.has("departed"))

static func weight(rec: Dictionary) -> int:
	return rec.rows.reduce(func(sum,row): return sum+int(ANSWERS.get(row.answer,0)),0)

## Nothing was left to stand, and nobody else heard most of it.
static func only_quiet(rec: Dictionary) -> bool: return not rec.rows.any(func(row): return row.answer=="none")

static func waiting(rec: Dictionary) -> bool: return not rec.rows.is_empty() and rec.rows.back().answer==""

static func advance(model) -> void:
	if not on(model): return
	var who: int=followed(model)
	if who<0:
		begin(model)
		return
	var rec: Dictionary=model.s.workers[who][KEY]
	if model.shift_ended():
		if waiting(rec): settle(model,who,"none")
		return
	var shift: int=int(model.s.business.shift)
	if waiting(rec) or rec.rows.size()>=STEPS.size() or shift<int(rec.since)+STEPS[rec.rows.size()] or not rec.rows.is_empty() and int(rec.rows.back().shift)==shift: return
	var crew: Array=Prep.crew(model)
	var others: Array=crew.filter(func(at): return at!=who)
	if who not in crew or others.is_empty(): return
	rec.rows.append({"shift":shift,"peer":str(model.s.workers[others[rec.rows.size()%others.size()]].name),"answer":""})
	model.log_f("Something small happens to %s, who spoke up in shift %d.",[model.s.workers[who].name,int(rec.since)])

## Only a report of this shift starts a story, so an older save does not begin with an old one. One story for each person.
static func begin(model) -> void:
	for report in Safety.reports(model.s):
		if int(report.by)<0: continue # at another site now
		var worker: Dictionary=model.s.workers[int(report.by)]
		if int(report.minute)<model.shift_start() or worker.has(KEY) or worker.has("departed") or worker.has("temporary"): continue
		worker[KEY]={"since":int(model.s.business.shift),"place":str(model.station_name(model.s.stations[int(report.station)])).left(100),"rows":[],"end":""}
		return

## "" when the supervisor stepped in, else why not.
static func step_in(model, how: String) -> String:
	var who: int=followed(model)
	if who<0 or not waiting(model.s.workers[who][KEY]) or how not in MINUTES: return "There is nothing to step into now."
	if model.shift_ended(): return "Start a shift first."
	var crew: Array=Prep.crew(model)
	if who not in crew: return "Choose somebody who is here."
	if how=="open" and crew.size()<2: return "Nobody else is here to hear it."
	Prep.leave_floor(model,crew if how=="open" else [who],MINUTES[how])
	settle(model,who,how)
	return ""

static func feel(model, who: int, trust: int, voice: int) -> void:
	var rec: Dictionary=Talk.state_for(model,who)
	rec.trust=clampi(int(rec.trust)+Talk.gain(model,who,trust),0,100)
	rec.voice=clampi(int(rec.voice)+voice,0,100)
	Talk.trust_map(model)[str(who)]=rec

static func others_feel(model, who: int, voice: int) -> void:
	for at in model.s.workers.size(): if at!=who and not model.s.workers[at].has("departed"): feel(model,at,0,voice)

static func settle(model, who: int, how: String) -> void:
	var rec: Dictionary=model.s.workers[who][KEY]
	rec.rows.back().answer=how
	match how:
		"open":
			feel(model,who,3,4)
			others_feel(model,who,2)
		"alone": feel(model,who,2,-1) # good to hear, and nothing has changed
		"none": feel(model,who,-4,-6)
	if rec.rows.size()<STEPS.size(): return
	var left: int=weight(rec)
	rec.end="thanked" if left<PASSED else "passed" if left<GOES else "left"
	others_feel(model,who,{"thanked":8,"passed":0 if only_quiet(rec) else -8,"left":-15}[rec.end])
	# The page says whether this person still tells you about problems, and the crew model agrees with it.
	var told: Dictionary=Talk.state_for(model,who)
	if rec.end!="left": told.voice=maxi(int(told.voice),Talk.TELLS) if rec.end=="thanked" else mini(int(told.voice),Talk.TELLS-1)
	Talk.trust_map(model)[str(who)]=told
	var state: Dictionary=model.s.workers[who].get("wellbeing",{})
	if rec.end=="left" and not state.is_empty() and not state.has("notice"):
		var shift: int=int(model.s.business.shift)
		state.notice={"given_shift":shift,"leave_shift":shift+model.Wellbeing.NOTICE_SHIFTS,"cause":CAUSE}
		model.Wellbeing.Culture.record(model,model.s.workers[who].name,"notice",CAUSE)
		model.log_f("%s handed in notice (%s). Talk to them before shift %d.",[model.s.workers[who].name,CAUSE,shift+model.Wellbeing.NOTICE_SHIFTS])

static func valid_state(state: Dictionary) -> bool:
	for worker in state.workers:
		if not worker.has(KEY): continue
		var rec=worker[KEY]
		if not rec is Dictionary or not state.get("business") is Dictionary: return false
		var shift: int=int(state.business.get("shift",1))
		if not Units.whole(rec.get("since"),1,shift) or not rec.get("place") is String or rec.place.length()>100 or not rec.get("end") is String or rec.end not in ENDS: return false
		if not rec.get("rows") is Array or rec.rows.size()>STEPS.size() or rec.end!="" and rec.rows.size()!=STEPS.size(): return false
		var last: int=int(rec.since)
		for at in rec.rows.size():
			var row=rec.rows[at]
			if not row is Dictionary or not Units.whole(row.get("shift"),last+1,shift) or not row.get("peer") is String or row.peer.length()>100: return false
			if not row.get("answer") is String or not ANSWERS.has(row.answer) and not (row.answer=="" and at==rec.rows.size()-1 and rec.end==""): return false
			last=int(row.shift)
	return true
