extends RefCounted
const Vehicles=preload("res://game/sim/vehicles.gd")
const RoomAbilities=preload("res://game/sim/room_abilities.gd")
const People=preload("res://game/sim/people.gd")
const ServiceAgreement=preload("res://game/sim/service_agreement.gd")
const SalesPipeline=preload("res://game/sim/sales_pipeline.gd")
const MarketPlan=preload("res://game/sim/market_plan.gd")
const Units=preload("res://game/sim/units.gd")
const PayPlan=preload("res://game/sim/pay_plan.gd")
const Culture=preload("res://game/sim/culture.gd")
const Projects=preload("res://game/sim/project_record.gd")
const Teaching=preload("res://game/sim/teaching.gd")
const DifficultConversation=preload("res://game/sim/difficult_conversation.gd")
const TiredSigns=preload("res://game/sim/tired_signs.gd")
const LostExperience=preload("res://game/sim/lost_experience.gd")
## Living crew model: fatigue, ambitions, morale, working rapport, notice and retention.
## Requirements: HC-04, PX-048, PX-049, MF-037 (fatigue/retention), with customer memory for PX-058.
## All values are integers so saves, Ghost copies and replays stay deterministic.

const FATIGUE_MAX=1000          # tenths of a percent
const FATIGUE_WORK=3            # per minute carrying or processing
const FATIGUE_TRAINING=1
const FATIGUE_IDLE_RECOVERY=2
const FATIGUE_BREAK_RECOVERY=15
const FATIGUE_OFF_SHIFT_RECOVERY=10
const OVERNIGHT_RECOVERY=450
const TIRED=600
const EXHAUSTED=800
const MORALE_START=65
const NOTICE_MORALE=[20,30,35]        # by difficulty: Supported, Standard, Hard
const UNSUPPORTED_PENALTY=[2,3,4]     # morale per shift an ambition goes unsupported
const SELF_BREAK=12
const NOTICE_SHIFTS=2
const RECOVERY_BREAK=20
const RAPPORT_MAX=10
const RAPPORT_FAMILIAR=4
## Authored preferences by roster place, never by name: places 0-3 open the business, then hires in order.
const AMBITIONS=["mentor","process:1","priorities","broaden","mentor","process:2","steady","broaden","process:1","mentor"]
## Pre-format-3 saves are migrated by name alone (simulation.gd), so the original crew keep their places.
const LEGACY_PLACES=["Mara","Jules","Ren","Sam","Avery","Dani","Kit","Noor","Tomas","Lena"]

static func enabled(model) -> bool:
	return model.is_business()

static func ensure(model) -> void:
	if not enabled(model): return
	for index in model.s.workers.size():
		var worker: Dictionary=model.s.workers[index]
		if not worker.has("wellbeing"):
			worker.wellbeing=default_record(worker.name,index)
	if not model.s.has("crew_rapport"): model.s.crew_rapport={}

static func default_record(name: String, place: int=-1) -> Dictionary:
	if place<0: place=LEGACY_PLACES.find(name)
	return {"fatigue":0,"morale":MORALE_START,"ambition":AMBITIONS[place%AMBITIONS.size()] if place>=0 else "steady","served":false,"unserved_shifts":0}

static func departed(worker: Dictionary) -> bool:
	return worker.has("departed")

static func active_count(workers: Array) -> int:
	return workers.filter(func(worker): return not departed(worker)).size()

static func ambition_text(model, ambition: String) -> String:
	if ambition=="mentor": return "wants to mentor a colleague"
	if ambition=="broaden": return "wants to learn another process"
	if ambition=="priorities": return "wants a clear crew plan or lead role"
	if ambition.begins_with("process:"):
		var kind: int=int(ambition.split(":")[1])
		if kind>=0 and kind<model.TYPES.size(): return "wants more %s work" % model.TYPES[kind]
	return "is content with steady work"

static func fatigue_label(fatigue: int) -> String:
	if fatigue>=EXHAUSTED: return "Exhausted"
	if fatigue>=TIRED: return "Tired"
	if fatigue>=300: return "Working steadily"
	return "Fresh"

static func fatigue_penalty_percent(fatigue: int) -> int:
	if fatigue>=EXHAUSTED: return 30
	if fatigue>=TIRED: return 15
	return 0

const VEHICLE_DUTY="Vehicle duty"   # vehicles.gd DUTY
const HANDLING_DUTIES=["Dock duty","Inbound dock duty","Equipment duty"]
const FATIGUE_POWERED_DRIVING=1      # seated or stand-on powered units

## Driving is work: walking a manual pallet jack or hand cart tires like carrying; riding a powered
## unit tires like training. Previously a driver counted as idle and recovered while driving.
static func driving_fatigue(model, index: int) -> int:
	for unit in model.s.get("fleet",{}).get("units",[]):
		if int(unit.get("operator",-1))==index:
			var entry: Dictionary=Vehicles.row(str(unit.type))
			return FATIGUE_POWERED_DRIVING if Vehicles.powered(entry) else FATIGUE_WORK
	return FATIGUE_WORK

## Called once per simulated minute before workers act.
static func advance(model) -> void:
	if not enabled(model): return
	ensure(model)
	var s: Dictionary=model.s
	for index in s.workers.size():
		var worker: Dictionary=s.workers[index]
		if departed(worker): continue
		var state: Dictionary=worker.wellbeing
		var delta: int=0
		if worker.get("break_until",0)>s.minute or model.calendar_break_active(worker):
			delta=-RoomAbilities.break_recovery(model,worker,FATIGUE_BREAK_RECOVERY)
		elif not model.within_worker_calendar(worker):
			delta=-FATIGUE_OFF_SHIFT_RECOVERY
		elif worker.job>=0 and worker.task in ["To pickup","Carrying","Processing","Resuming"]:
			delta=FATIGUE_WORK
		elif worker.task in HANDLING_DUTIES:
			delta=FATIGUE_WORK
		elif worker.task==VEHICLE_DUTY:
			delta=driving_fatigue(model,index)
		elif worker.training>0:
			delta=FATIGUE_TRAINING
		else:
			delta=-FATIGUE_IDLE_RECOVERY
		if worker.get("heavy",false) and worker.task=="Carrying": delta*=2
		var before: int=state.fatigue
		state.fatigue=clampi(before+delta,0,FATIGUE_MAX)
		TiredSigns.follow(model,worker)
		if state.fatigue>=EXHAUSTED and worker.job<0 and worker.training==0 and worker.task=="Available" \
				and worker.get("break_until",0)<=s.minute and model.within_worker_calendar(worker) and not model.shift_ended():
			worker.break_until=s.minute+SELF_BREAK
			model.log_f("%s took a %dm recovery break after a long stretch of work.",[worker.name,SELF_BREAK])
		if before<TIRED and state.fatigue>=TIRED:
			model.log_f("%s is tired. New batches will take 15%% longer until they rest.",[worker.name])
		elif before<EXHAUSTED and state.fatigue>=EXHAUSTED:
			model.log_f("%s is exhausted. New batches will take 30%% longer.",[worker.name])
		var ambition: String=state.ambition
		if ambition=="mentor" and worker.task=="Mentoring": state.served=true
		elif ambition=="broaden" and worker.task=="Training": state.served=true
		elif ambition.begins_with("process:") and worker.task=="Processing" and worker.station>=0 \
				and int(s.stations[worker.station].kind)==int(ambition.split(":")[1]): state.served=true
		if state.has("leaving") and not on_duty(worker) and not model.routed_worker_reserved(worker) and worker.job<0 and worker.training==0 and not model.Practice.is_active(worker):
			depart(model,index)

## Extra processing minutes caused by fatigue, minus a familiar-handover saving. Traced on the order.
static func processing_adjustment(model, index: int, job: Dictionary) -> int:
	if not enabled(model): return 0
	ensure(model)
	var worker: Dictionary=model.s.workers[index]
	var minutes: int=0
	var base: int=int(worker.remaining)
	var penalty: int=fatigue_penalty_percent(int(worker.wellbeing.fatigue))
	if penalty>0:
		var added: int=maxi(1,ceili(base*penalty/100.0))
		minutes+=added
		model.trace_order(job,"%s is %s (fatigue %d%%): +%dm processing." % [worker.name,fatigue_label(worker.wellbeing.fatigue).to_lower(),worker.wellbeing.fatigue/10,added])
	minutes+=TiredSigns.mistake(model,index,job)
	var missing: int=LostExperience.extra_minutes(model,index,base)
	if missing>0:
		minutes+=missing
		model.trace_order(job,"Somebody who knew this work well has left: +%dm processing." % missing)
	minutes+=Teaching.extra_minutes(model,index,base)+DifficultConversation.extra_minutes(model,index,base)   # #107/#106 delayed effects
	var previous: int=int(job.get("last_operator",-1))
	if previous>=0 and previous!=index and previous<model.s.workers.size() and rapport(model,previous,index)>=RAPPORT_FAMILIAR and base>1:
		minutes-=1
		model.trace_order(job,"Familiar handover from %s (rapport %d): -1m processing." % [model.s.workers[previous].name,rapport(model,previous,index)])
	return minutes

static func pair_key(a: int, b: int) -> String:
	return "%d:%d" % [mini(a,b),maxi(a,b)]

static func rapport(model, a: int, b: int) -> int:
	return int(model.s.get("crew_rapport",{}).get(pair_key(a,b),0))

## One permanent milestone per process and role. Only recent workplace
## decisions rotate. References use roster slots, which survive departures.
const RECENT_LIMIT=8
const DECISIONS=["kept","broken","ignored","approved","declined","partner"]
static func remember(model, worker: Dictionary, event: String, kind: int=-1, peer: int=-1) -> void:
	if not enabled(model): return
	if not worker.has("wellbeing"): ensure(model)
	var state: Dictionary=worker.wellbeing
	var history: Array=state.get("career",[])
	var first: int=-1
	var recent:=0
	for i in history.size():
		var prior: Dictionary=history[i]
		if prior.event in DECISIONS:
			recent+=1
			if first<0: first=i
		elif event==prior.event and kind==int(prior.kind): return
	if event in DECISIONS and recent>=RECENT_LIMIT: history.remove_at(first)
	history.append({"shift":int(model.s.business.get("shift",1)),"event":event,"kind":kind,"peer":peer})
	state.career=history


static func last_decision(state: Dictionary) -> String:
	var history: Array=state.get("career",[])
	for i in range(history.size()-1,-1,-1):
		var event: String=history[i].event
		if event in DECISIONS and event!="partner": return event
	return ""


static func valid_career(history, state: Dictionary, worker: Dictionary) -> bool:
	if not history is Array or history.size()>RECENT_LIMIT+2*PROCESS_COUNT+1: return false
	var seen: Dictionary={}
	var previous:=1
	var recent:=0
	for item in history:
		if not item is Dictionary or item.size()!=4 or not item.get("event") is String: return false
		if not state.get("business") is Dictionary or not Units.whole(state.business.get("shift"),1,MAX_COUNTER): return false
		if not Units.whole(item.get("shift"),previous,int(state.business.shift)): return false
		previous=int(item.shift)
		var skill: bool=item.event in ["qualified","coached"]
		if not Units.whole(item.get("kind"),0 if skill else -1,PROCESS_COUNT-1 if skill else -1): return false
		var paired: bool=item.event in ["partner","coached"]
		if not Units.whole(item.get("peer"),0 if paired else -1,state.workers.size()-1 if paired else -1): return false
		if paired and is_same(state.workers[int(item.peer)],worker): return false
		if item.event in DECISIONS:
			recent+=1
			if recent>RECENT_LIMIT: return false
		else:
			if not skill and item.event!="lead": return false
			var key: String=item.event+str(int(item.kind))
			if seen.has(key): return false
			seen[key]=true
	return true


## Called when a worker completes an operation. Consecutive operators build working rapport.
static func record_operation(model, index: int, job: Dictionary) -> void:
	if not enabled(model): return
	ensure(model)
	var previous: int=int(job.get("last_operator",-1))
	if previous>=0 and previous!=index and previous<model.s.workers.size():
		var key: String=pair_key(previous,index)
		var value: int=mini(RAPPORT_MAX,int(model.s.crew_rapport.get(key,0))+1)
		model.s.crew_rapport[key]=value
		if value==RAPPORT_FAMILIAR:
			remember(model,model.s.workers[previous],"partner",-1,index)
			remember(model,model.s.workers[index],"partner",-1,previous)
			model.log_f("%s and %s now hand work over smoothly.",[model.s.workers[previous].name,model.s.workers[index].name])
	job.last_operator=index

static func ambition_served_at_close(model, index: int) -> bool:
	var worker: Dictionary=model.s.workers[index]
	var state: Dictionary=worker.wellbeing
	# "mentor" and "broaden" are served only by the work itself, recorded in `served` as it happens (#27).
	if state.served: return true
	match state.ambition:
		"steady": return true
		"priorities":
			return model.s.get("crew_plan",model.empty_crew_plan()).any(func(value): return int(value)==index) or int(model.s.business.get("lead",-1))==index
	return false

static func strongest_rapport(model, index: int) -> int:
	var best: int=0
	for other in model.s.workers.size():
		if other!=index and not departed(model.s.workers[other]): best=maxi(best,rapport(model,index,other))
	return best

## Shift close review: morale changes, notices, kept/broken retention commitments.
static func close_shift(model) -> void:
	People.Chances.close_shift(model)
	if not enabled(model): return
	LostExperience.close_shift(model)
	model.SiteMarket.each_crew(model,close_crew)

static func close_crew(model) -> void:
	ensure(model)
	var s: Dictionary=model.s
	var shift: int=int(s.business.get("shift",1))
	var difficulty: int=clampi(int(s.business.get("difficulty",1)),0,2)
	for index in s.workers.size():
		var worker: Dictionary=s.workers[index]
		if departed(worker): continue
		var state: Dictionary=worker.wellbeing
		var reasons: Array[String]=[]
		var change: int=0
		var start: int=int(state.morale)
		var served: bool=ambition_served_at_close(model,index)
		var ill: bool=state.get("request",{}).get("status","")=="sick" and int(state.request.shift)==shift
		if state.ambition!="steady" and (served or not ill):
			if served:
				change+=6
				state.unserved_shifts=0
				reasons.append("ambition supported")
			else:
				state.unserved_shifts=int(state.get("unserved_shifts",0))+1
				change-=UNSUPPORTED_PENALTY[difficulty]+(1 if int(state.unserved_shifts)>=4 else 0)
				reasons.append("%s, not supported" % ambition_text(model,state.ambition))
		if state.fatigue>=700:
			change-=6
			reasons.append("finished exhausted")
		elif state.fatigue>=500:
			change-=2
			reasons.append("long shift")
		else:
			change+=1
		change+=close_requests(model,worker,reasons)
		if int(s.business.get("lead",-1))==index: remember(model,worker,"lead")
		var request: Dictionary=state.get("request",{})
		if int(request.get("shift",-1))==shift and request.status in ["ignored","approved","declined"]:
			remember(model,worker,request.status)
		if ill: Culture.record(model,worker.name,"sick")
		if strongest_rapport(model,index)>=RAPPORT_FAMILIAR:
			change+=2
			reasons.append("works well with the team")
		for part in PayPlan.review(model,index):
			change+=part[0]
			reasons.append(part[1])
		state.morale=clampi(int(state.morale)+change,0,100)
		state.served=false
		if state.has("notice"):
			var notice: Dictionary=state.notice
			if notice.has("commitment") and int(notice.committed_shift)==shift:
				var kept: bool=served if notice.commitment=="ambition" else state.fatigue<500
				notice.commitment_kept=kept
				remember(model,worker,"kept" if kept else "broken")
				Culture.record(model,worker.name,"kept" if kept else "broken")
				reasons.append("retention commitment kept" if kept else "retention commitment broken")
				if kept:
					var earned: int=10 if notice.get("deferred",false) else 0
					state.morale=clampi(state.morale+8+earned,0,100)
					state.erase("notice")
					model.log_f("%s withdrew their notice. The commitment was kept.",[worker.name])
				else:
					state.morale=clampi(state.morale-10,0,100)
					model.log_f("%s: the retention commitment was not kept. They will leave at shift %d.",[worker.name,notice.leave_shift])
		elif state.morale<=NOTICE_MORALE[difficulty]:
			var cause: String=reasons[0] if not reasons.is_empty() else "low morale"
			for reason in reasons:
				if reason not in ["ambition supported","works well with the team","was off ill","paid more than usual","the bonus was earned"]:
					cause=reason
					break
			state.notice={"given_shift":shift,"leave_shift":shift+NOTICE_SHIFTS,"cause":cause}
			Culture.record(model,worker.name,"notice",cause)
			model.log_f("%s handed in notice (%s). Talk to them before shift %d.",[worker.name,cause,shift+NOTICE_SHIFTS])
		# The review records what morale actually did, including the commitment and the 0-100 limit (#125).
		state.last_review={"shift":shift,"change":int(state.morale)-start,"reasons":reasons}
		if model.SiteMarket.out_of_view(s) and int(state.get("notice",{}).get("given_shift",-1))==shift:
			model.log_f("%s works at %s. Switch to that site under Sites to talk to them.",[worker.name,str(model.SiteMarket.record(s,model.SiteMarket.current(s)).name)])

## New shift: overnight recovery and departures that are now due, at every site.
static func open_shift(model, rested: bool=true) -> void:
	start_scheduled_ideas(model)
	model.SiteMarket.each_crew(model,open_crew.bind(rested))

static func open_crew(model, rested: bool) -> void:
	RoomAbilities.open_shift(model)
	People.end_temporary(model)
	if not enabled(model): return
	ensure(model)
	var shift: int=int(model.s.business.get("shift",1))
	var unseen: bool=model.SiteMarket.out_of_view(model.s)
	var awake: Array=[] if unseen else model.s.business.get("night",{}).get("crew",[]).map(func(i): return int(i)) # the night run is of the site in view
	for index in model.s.workers.size():
		var worker: Dictionary=model.s.workers[index]
		if departed(worker): continue
		var state: Dictionary=worker.wellbeing
		# #28: no free recovery on a running clock; whoever worked the unattended night earned only their real rest.
		if rested and index not in awake:
			state.fatigue=maxi(0,int(state.fatigue)-OVERNIGHT_RECOVERY)
		if state.has("notice") and shift>=int(state.notice.leave_shift):
			state.leaving=true
			if not on_duty(worker) and not model.routed_worker_reserved(worker) and worker.job<0 and worker.training==0 and not model.Practice.is_active(worker):
				depart(model,index)
			else:
				model.log_f("%s will leave after finishing their current assignment.",[worker.name])
	People.open_shift_overtime(model)
	if not unseen: raise_requests(model) # nobody could answer there, and no answer would count against the player

## A worker holding a dock, equipment or vehicle duty still has the load; they leave once it is handed over.
static func on_duty(worker: Dictionary) -> bool:
	return worker.task==VEHICLE_DUTY or worker.task in HANDLING_DUTIES

static func depart(model, index: int) -> void:
	var s: Dictionary=model.s
	var worker: Dictionary=s.workers[index]
	worker.wellbeing.erase("leaving")
	worker.departed={"minute":s.minute,"shift":int(s.business.get("shift",1)),"cause":str(worker.wellbeing.get("notice",{}).get("cause","left the company"))}
	LostExperience.leave(model,index)
	for field in ["practice","sign_off_window"]: worker.erase(field) # a step they only had to be signed off for
	worker.task="Left the company"
	Culture.record(model,worker.name,"left",worker.departed.cause)
	worker.path=[]
	release_posts(s,index)
	model.log_f("%s has left the company (%s). Their assignments are released.",[worker.name,worker.departed.cause])

## Nobody who has left keeps a lead, a place in the crew plan or a part in the emergency drills.
static func release_posts(s: Dictionary, index: int) -> void:
	for role in ["lead","purchasing_backup"]: if int(s.business.get(role,-1))==index: s.business[role]=-1
	if s.has("crew_plan"):
		for kind in s.crew_plan.size():
			if int(s.crew_plan[kind])==index: s.crew_plan[kind]=-1
	if s.has("safety_drills"):
		for list in ["wardens","first_aiders"]: s.safety_drills[list]=s.safety_drills[list].filter(func(at): return int(at)!=index)

## The people under notice, and whether the owner has agreed something with them yet.
static func leavers(model) -> Array:
	return model.s.workers.filter(func(worker): return not departed(worker) and worker.get("wellbeing",{}).has("notice"))

static func exhausted(model) -> Array:
	return model.s.workers.filter(func(worker): return not departed(worker) and int(worker.get("wellbeing",{}).get("fatigue",0))>=EXHAUSTED)

## Owner conversation with a worker under notice. commitment: "rest" or "ambition".
static func retention_talk(model, index: int, commitment: String) -> String:
	if not enabled(model) or index<0 or index>=model.s.workers.size(): return "Choose a worker."
	ensure(model)
	if model.shift_ended(): return "Hold the conversation during an open shift."
	var worker: Dictionary=model.s.workers[index]
	var state: Dictionary=worker.wellbeing
	if departed(worker) or not state.has("notice"): return "%s has not handed in notice." % worker.name
	var notice: Dictionary=state.notice
	if notice.has("commitment"): return "You already agreed a commitment with %s." % worker.name
	if commitment not in ["rest","ambition"]: return "Choose a commitment."
	var shift: int=int(model.s.business.get("shift",1))
	notice.commitment=commitment
	notice.committed_shift=shift
	# An unanswered request delays reassurance until the action is delivered.
	if last_decision(state)=="ignored": notice.deferred=true
	else: state.morale=clampi(int(state.morale)+10,0,100)
	var template: String
	var args: Array
	if commitment=="rest":
		if worker.job<0 and worker.training==0 and model.within_worker_calendar(worker):
			worker.break_until=model.s.minute+RECOVERY_BREAK
		template="Agreed a lighter load with %s: finish this shift below 50%% fatigue to keep them."
		args=[worker.name]
	else:
		template="Committed to %s's ambition (%s) before this shift closes."
		args=[worker.name,ambition_text(model,state.ambition)]
	model.log_f(template,args)
	return template % args

static func summary(model, worker: Dictionary) -> String:
	if not enabled(model) or not worker.has("wellbeing"): return ""
	if departed(worker): return "Left at shift %d · %s" % [worker.departed.shift,worker.departed.cause]
	var state: Dictionary=worker.wellbeing
	var lines: Array[String]=["Fatigue %d%% · %s%s" % [state.fatigue/10,fatigue_label(state.fatigue),
		" · batches +%d%%" % fatigue_penalty_percent(state.fatigue) if fatigue_penalty_percent(state.fatigue)>0 else ""],
		"Morale %d/100 · %s" % [state.morale,ambition_text(model,state.ambition)]]
	if state.has("last_review"):
		var review: Dictionary=state.last_review
		lines.append("Last shift review %+d: %s" % [review.change,", ".join(review.reasons) if not review.reasons.is_empty() else "no change drivers"])
	var partners: Array[String]=[]
	var index: int=model.s.workers.find(worker)
	for other in model.s.workers.size():
		if other!=index and rapport(model,index,other)>0:
			partners.append("%s %d" % [model.s.workers[other].name,rapport(model,index,other)])
	if not partners.is_empty(): lines.append("Working rapport: "+", ".join(partners))
	var open_request: Dictionary=state.get("request",{})
	if not open_request.is_empty() and int(open_request.shift)==int(model.s.business.get("shift",1)):
		if open_request.status=="sick": lines.append("Off ill %dm–%dm · nothing is held against them" % [int(open_request.start),int(open_request.end)])
		else: lines.append("Request: %dm–%dm away for %s · %s" % [int(open_request.start),int(open_request.end),open_request.text,open_request.status])
	if state.has("notice"):
		var notice: Dictionary=state.notice
		lines.append("NOTICE · leaves at shift %d · %s%s" % [notice.leave_shift,notice.cause,
			" · commitment: "+("lighter load" if notice.commitment=="rest" else "support ambition") if notice.has("commitment") else ""])
	return "\n".join(lines)

static func badge(model, worker: Dictionary) -> String:
	if not enabled(model) or not worker.has("wellbeing"): return ""
	if departed(worker): return " · Left"
	var parts: Array[String]=[]
	var fatigue: int=worker.wellbeing.fatigue
	if fatigue>=TIRED: parts.append("%s %d%%" % [fatigue_label(fatigue),fatigue/10])
	if worker.wellbeing.has("notice"): parts.append("Notice")
	return "" if parts.is_empty() else " · "+" · ".join(parts)

## Floor-walk observations linked to current operating choices (PX-049).
static func observations(model) -> Array[String]:
	var notes: Array[String]=[]
	if not enabled(model): return notes
	ensure(model)
	for worker in model.s.workers:
		if departed(worker): continue
		var state: Dictionary=worker.wellbeing
		notes.append_array(TiredSigns.notes(worker)+DifficultConversation.notes(model,model.s.workers.find(worker)))
		var request: Dictionary=state.get("request",{})
		if not request.is_empty() and request.status=="pending":
			notes.append("%s: could I have %dm–%dm away for %s?" % [worker.name,int(request.start),int(request.end),request.text])
		if state.has("notice"):
			notes.append("%s: I've handed in my notice — %s. Can we talk before shift %d?" % [worker.name,state.notice.cause,state.notice.leave_shift])
		elif state.fatigue>=TIRED:
			notes.append("%s: I've been on my feet all shift (fatigue %d%%). My batches are running %d%% slower — a break would help." % [worker.name,state.fatigue/10,fatigue_penalty_percent(state.fatigue)])
		elif state.morale<50 and state.ambition!="steady" and not state.served:
			notes.append("%s: I %s, and nothing has moved on that yet this shift (morale %d/100)." % [worker.name,ambition_text(model,state.ambition).replace("wants","want"),state.morale])
	notes.append_array(LostExperience.notes(model))
	return notes

static var PROCESS_COUNT: int=preload("res://game/sim/workplace_catalogue.gd").STAGES.size()
const MAX_COUNTER=1000000

static func valid_ambition(value) -> bool:
	if not value is String: return false
	if value in ["mentor","broaden","priorities","steady"]: return true
	if not value.begins_with("process:"): return false
	var kind: String=value.trim_prefix("process:")
	return kind.is_valid_int() and int(kind)>=0 and int(kind)<PROCESS_COUNT

static func valid_customer_delivery(state: Dictionary) -> bool:
	if not state.has("business"): return true
	var records=state.business.get("customer_delivery",{})
	if not records is Dictionary: return false
	for customer in records:
		var record=records[customer]
		if not customer is String or customer.is_empty() or customer.length()>80 or not record is Dictionary: return false
		if not Units.whole(record.get("delivered"),0,MAX_COUNTER) or not Units.whole(record.get("on_time"),0,int(record.get("delivered",0))): return false
		if not Units.whole(record.get("revised",0),0,MAX_COUNTER): return false
		for field in record:
			if field not in ["delivered","on_time","revised"]: return false
	return true

static func valid(state: Dictionary) -> bool:
	var count: int=state.workers.size()
	if not valid_customer_delivery(state) or not ServiceAgreement.valid(state) or not SalesPipeline.valid(state) or not MarketPlan.valid(state): return false
	for worker in state.workers:
		if worker.has("wellbeing"):
			var record=worker.wellbeing
			if not record is Dictionary: return false
			if not Units.whole(record.get("fatigue"),0,FATIGUE_MAX) or not Units.whole(record.get("morale"),0,100): return false
			if not valid_ambition(record.get("ambition")) or not record.get("served") is bool or not Units.whole(record.get("unserved_shifts",0),0,1000000): return false
			if not TiredSigns.valid(record,int(state.minute)): return false
			if record.has("leaving") and not record.leaving is bool: return false
			if record.has("career") and not valid_career(record.career,state,worker): return false
			if record.has("last_review"):
				var review=record.last_review
				if not review is Dictionary or not Units.whole(review.get("shift"),1,MAX_COUNTER) or not Units.whole(review.get("change"),-100,100) or not review.get("reasons") is Array: return false
				for reason in review.reasons:
					if not reason is String: return false
			if record.has("request"):
				var request=record.request
				if request is Dictionary and request.has("answered_at") and not Units.whole(request.answered_at,0,int(state.minute)): return false
				if not request is Dictionary or not request.get("text") is String or request.get("status") not in ["pending","approved","declined","ignored","sick"]: return false
				if not Units.whole(request.get("shift"),1,1000000) or not Units.whole(request.get("start"),0,2147483647) or not Units.whole(request.get("end"),int(request.get("start",0))+1,2147483647): return false
			if record.has("notice"):
				var notice=record.notice
				if not notice is Dictionary or not Units.whole(notice.get("given_shift"),1,1000000) or not Units.whole(notice.get("leave_shift"),1,1000000) or not notice.get("cause") is String: return false
				if notice.has("deferred") and (not notice.deferred is bool or not notice.has("commitment")): return false
				if notice.has("commitment") and (notice.commitment not in ["rest","ambition"] or not Units.whole(notice.get("committed_shift"),1,1000000)): return false
		if worker.has("personal_leave"):
			var leave=worker.personal_leave
			if not leave is Array: return false
			for interval in leave:
				if not interval is Array or interval.size()!=2 or not Units.whole(interval[0],0,2147483647) or not Units.whole(interval[1],int(interval[0])+1,2147483647): return false
		if not LostExperience.valid_learned(worker): return false
		if worker.has("departed"):
			var gone=worker.departed
			if not gone is Dictionary or not Units.whole(gone.get("minute"),0,int(state.minute)) or not Units.whole(gone.get("shift"),1,MAX_COUNTER) or not gone.get("cause") is String: return false
			if not LostExperience.valid(gone,state): return false
			if int(worker.get("job",-1))>=0: return false
	var rapport_records=state.get("crew_rapport",{})
	if not rapport_records is Dictionary: return false
	for key in rapport_records:
		if not key is String: return false
		var pair: PackedStringArray=key.split(":")
		if pair.size()!=2 or not pair[0].is_valid_int() or not pair[1].is_valid_int(): return false
		if int(pair[0])<0 or int(pair[0])>=int(pair[1]) or int(pair[1])>=count: return false
		if not Units.whole(rapport_records[key],0,RAPPORT_MAX): return false
	# An order's last operator is one of the crew at the site that made it, which may not be the site in view.
	var sites=load("res://game/sim/site_market.gd")
	for job in state.jobs:
		if not job is Dictionary: return false
		if job.has("last_operator") and not Units.whole(job.last_operator,0,sites.floor_of(state,job).get("workers",[]).size()-1): return false
	return true

const PRICE_FLOOR_PERCENT=-15
## Price change for each point of goodwill won or lost over late payments (late_payers.gd).
const GOODWILL_PERCENT=2
## Customer memory (PX-058): kept, renegotiated and missed promises change later quotes.
static func customer_standing(model, customer: String) -> Dictionary:
	var record: Dictionary=model.s.get("business",{}).get("customer_delivery",{}).get(customer,{})
	var delivered: int=int(record.get("delivered",0))
	var on_time: int=int(record.get("on_time",0))
	var late: int=delivered-on_time
	var revised: int=int(record.get("revised",0))
	var price_percent: int=0
	var due_change: int=0
	var label: String="New customer"
	if delivered>0 or revised>0:
		# Renegotiation costs 2% per revision (at most two); the combined cut never exceeds 15%.
		price_percent=maxi(PRICE_FLOOR_PERCENT,mini(2,on_time)*2-mini(3,late)*5-mini(2,revised)*2+GOODWILL_PERCENT*int(model.s.business.get("goodwill",{}).get(customer,0)))
		due_change=-10*mini(2,late)
		if late>=2 and late>on_time: label="At risk · will only book relaxed terms"
		elif late>0: label="Wary after %d late deliver%s" % [late,"y" if late==1 else "ies"]
		elif on_time>=2: label="Preferred supplier"
		else: label="Building trust"
	return {"delivered":delivered,"on_time":on_time,"late":late,"revised":revised,
		"price_percent":price_percent,"due_change":due_change,"label":label,"relaxed_only":late>=2 and late>on_time}

## Personal requests and life events (HC-04): a worker asks for time away; the owner's answer changes
## coverage, wages and morale, and the reaction is reviewed at shift close. Illness is not a request: the
## worker is away on pay and nothing is held against them. Events go to a roster place among the people
## still employed, so any roster gets them and a name changes nothing.
const LIFE_EVENTS=[
	{"place":1,"shift":2,"text":"my daughter's school play","minutes":40,"when":"end"},
	{"place":0,"shift":3,"text":"a medical appointment","minutes":45,"when":"start"},
	{"place":3,"shift":4,"text":"collecting keys for a new flat","minutes":30,"when":"end"},
	{"place":2,"shift":5,"text":"my father's hospital discharge","minutes":50,"when":"start"},
	{"place":3,"shift":6,"text":"being unwell","minutes":60,"when":"start","illness":true}
]
const REQUEST_APPROVED_MORALE=6
const REQUEST_DECLINED_MORALE=-6
const REQUEST_IGNORED_MORALE=-3

static func raise_requests(model) -> void:
	var s: Dictionary=model.s
	var shift: int=int(s.business.get("shift",1))
	var crew: Array=s.workers.filter(func(worker): return not departed(worker))
	if crew.is_empty(): return
	for event in LIFE_EVENTS:
		if int(event.shift)!=shift: continue
		var worker: Dictionary=crew[int(event.place)%crew.size()]
		var start: int=model.shift_start() if event.when=="start" else model.shift_limit()-int(event.minutes)
		worker.wellbeing.request={"shift":shift,"text":event.text,"start":start,"end":start+int(event.minutes),"status":"pending"}
		if event.get("illness",false):
			worker.wellbeing.request.status="sick"
			worker.get_or_add("incident_absences",[]).append([start,start+int(event.minutes)])
			model.log_f("%s is unwell and away for the first %dm. Plan cover; nothing is held against them.",[worker.name,int(event.minutes)])
		else:
			model.log_f("%s asked for %dm away %s for %s.",[worker.name,int(event.minutes),"at the start of the shift" if event.when=="start" else "before close",event.text])

static func respond_request(model, index: int, approve: bool) -> String:
	if not enabled(model) or index<0 or index>=model.s.workers.size(): return "Choose a worker."
	ensure(model)
	var worker: Dictionary=model.s.workers[index]
	var request: Dictionary=worker.wellbeing.get("request",{})
	if request.is_empty() or request.status!="pending": return "%s has no open request." % worker.name
	if model.shift_ended(): return "Answer the request during an open shift."
	if approve and int(request.end)<=model.s.minute: return "That time has already passed."
	request.status="approved" if approve else "declined"
	request.answered_at=model.s.minute
	Culture.record(model,worker.name,request.status,request.text)
	var change: int=REQUEST_APPROVED_MORALE if approve else REQUEST_DECLINED_MORALE
	worker.wellbeing.morale=clampi(int(worker.wellbeing.morale)+change,0,100)
	if approve:
		var leave: Array=worker.get_or_add("personal_leave",[])
		leave.append([maxi(int(request.start),model.s.minute),int(request.end)])
	var template: String="Approved %s's unpaid time away (%dm–%dm). Plan cover for the gap." if approve else "Declined %s's request. They will stay for the full shift."
	var args: Array=[worker.name,int(request.start),int(request.end)] if approve else [worker.name]
	model.log_f(template,args)
	return template % args

## #1290: a worker's improvement idea, raised from a recorded delay or blockage that names them. The manager funds it
## now, schedules it for the next shift or declines with a reason, through the same culture record and morale as a
## time-off request. A funded idea protects the worker's time and runs as a StandardChange trial; the measured result is
## credited to that worker, whether or not it improved anything. s.improvements: [{id, worker, event, text, status,
## raised, project, start_shift, reason}] with status proposed, trial, scheduled, declined or measured.
const IDEA_MINUTES=60
const MAX_IDEAS=8
const DELAY_WORDS=["blocked","waiting","waited","delayed","held up","stuck","queued","jam"]
const IDEA_DEPARTMENT="fabrication"

## Recent recorded events that name a worker and a delay or blockage and have no idea yet.
static func idea_sources(model) -> Array:
	var found: Array=[]
	var taken: Array=model.s.get("improvements",[]).map(func(idea): return int(idea.event.id))
	for event in model.s.get("event_history",[]):
		var text: String=str(event.text)
		if int(event.get("id",0)) in taken or not DELAY_WORDS.any(func(word): return text.containsn(word)): continue
		for worker in model.s.workers:
			if not departed(worker) and text.contains(str(worker.name)):
				found.append({"event":int(event.id),"minute":int(event.minute),"text":text,"worker":str(worker.name)})
				break
	return found.slice(maxi(0,found.size()-3))

static func raise_idea(model, event_id: int, text: String) -> String:
	if not enabled(model): return "Improvement ideas are raised in a business campaign."
	var ideas: Array=model.s.get("improvements",[])
	if ideas.size()>=MAX_IDEAS: return "Answer or measure an idea before another is raised."
	var source: Dictionary={}
	for entry in idea_sources(model):
		if int(entry.event)==event_id: source=entry
	if source.is_empty(): return "Choose a recorded delay or blockage that names a worker."
	if text.strip_edges().is_empty() or text.length()>80: return "Describe the idea in 1 to 80 characters."
	ideas.append({"id":ideas.size(),"worker":source.worker,"event":{"id":event_id,"minute":int(source.minute),"text":str(source.text)},"text":text.strip_edges(),
		"status":"proposed","raised":int(model.s.business.get("shift",1)),"project":-1})
	model.s.improvements=ideas
	model.log_f("%s proposes: %s.",[source.worker,text.strip_edges()])
	return "%s proposes: %s." % [source.worker,text.strip_edges()]

static func worker_index(model, name: String) -> int:
	for index in model.s.workers.size():
		if str(model.s.workers[index].name)==name and not departed(model.s.workers[index]): return index
	return -1

## answer: "fund" (time now), "schedule" (next shift) or "decline" (a reason of up to 60 characters).
static func respond_idea(model, id: int, answer: String, reason: String="") -> String:
	ensure(model)
	var ideas: Array=model.s.get("improvements",[])
	if id<0 or id>=ideas.size() or ideas[id].status!="proposed": return "That idea is not waiting for an answer."
	var idea: Dictionary=ideas[id]
	var index: int=worker_index(model,idea.worker)
	if index<0: return "%s has left the company." % idea.worker
	if model.shift_ended(): return "Answer the idea during an open shift."
	if answer=="decline":
		if reason.strip_edges().is_empty() or reason.length()>60: return "Give a reason of up to 60 characters."
		idea.status="declined"
		idea.reason=reason.strip_edges()
		Culture.record(model,idea.worker,"declined",idea.text)
		model.s.workers[index].wellbeing.morale=clampi(int(model.s.workers[index].wellbeing.morale)+REQUEST_DECLINED_MORALE,0,100)
		model.log_f("Declined %s's idea: %s.",[idea.worker,idea.reason])
		return "Declined %s's idea: %s." % [idea.worker,idea.reason]
	if answer not in ["fund","schedule"]: return "Fund it, schedule it or decline it."
	var start: int=int(model.s.minute) if answer=="fund" else int(People.next_shift_window(model)[0])
	var worker: Dictionary=model.s.workers[index]
	var held: int=worker.get("reserved_work",[]).size()
	var reserved: String=People.reserve_work(model,index,start,start+IDEA_MINUTES,"Improvement idea trial")
	if worker.get("reserved_work",[]).size()!=held+1: return reserved
	if answer=="fund":
		var started: String=start_trial(model,idea)
		if not started.is_empty():
			worker.reserved_work.pop_back()
			return started
	else:
		idea.status="scheduled"
		idea.start_shift=int(model.s.business.get("shift",1))+1
	Culture.record(model,idea.worker,"approved",idea.text)
	worker.wellbeing.morale=clampi(int(worker.wellbeing.morale)+REQUEST_APPROVED_MORALE,0,100)
	var template: String="Funded %s's idea now: %dm protected." if answer=="fund" else "Scheduled %s's idea for shift %d: %dm protected."
	var args: Array=[idea.worker,IDEA_MINUTES] if answer=="fund" else [idea.worker,int(idea.start_shift),IDEA_MINUTES]
	model.log_f(template,args)
	return template % args

## Opens the StandardChange record in the worker's name and runs it to the trial; nothing stays open on a refusal.
static func start_trial(model, idea: Dictionary) -> String:
	var projects: Array=model.s.get(Projects.KEY,[])
	var id: int=projects.size()
	var opened: String=Projects.open(model,"standard","%s: %s" % [idea.worker,idea.text],str(idea.worker),{"idea":int(idea.id)})
	if not opened.is_empty(): return opened
	var steps: Array=[["baseline",{"kind":"lean_flow","department":IDEA_DEPARTMENT,"standard":idea.text,"change_owner":idea.worker,"effort":IDEA_MINUTES}],
		["approve",{"approver":"Manager"}],["trial",{"note":idea.text}]]
	for entry in steps:
		var refused: String=Projects.step(model,id,entry[0],entry[1])
		if not refused.is_empty():
			model.s[Projects.KEY].pop_back()
			return refused
	idea.status="trial"
	idea.project=id
	return ""

## Scheduled ideas begin as their shift opens; one that cannot start yet waits for the next shift.
static func start_scheduled_ideas(model) -> void:
	for idea in model.s.get("improvements",[]):
		if idea.status=="scheduled" and int(idea.start_shift)<=int(model.s.business.get("shift",1)) and start_trial(model,idea).is_empty():
			model.log_f("%s's idea trial has begun.",[idea.worker])

## Adopts the trial, then reviews it in a later shift; the review is the measured result.
static func measure_idea(model, id: int) -> String:
	var ideas: Array=model.s.get("improvements",[])
	if id<0 or id>=ideas.size() or ideas[id].status!="trial": return "That idea has no trial running."
	var idea: Dictionary=ideas[id]
	var project: Dictionary=model.s[Projects.KEY][int(idea.project)]
	var next: String=Projects.method("standard").STEPS[project.steps.size()]
	var refused: String=Projects.step(model,int(idea.project),next,{"note":"Kept up by %s" % idea.worker} if next=="adopt" else {"decision":"keep"})
	if not refused.is_empty(): return refused
	if not project.closed: return "Trial adopted. Review it in a later shift."
	idea.status="measured"
	model.log_f("%s's idea measured: %s.",[idea.worker,Projects.method("standard").verdict(project).verdict])
	return "Measured: %s. Credit to %s." % [Projects.method("standard").verdict(project).verdict,idea.worker]

## The credited result of a measured idea: {worker, verdict, improved}.
static func idea_result(model, id: int) -> Dictionary:
	var ideas: Array=model.s.get("improvements",[])
	if id<0 or id>=ideas.size() or ideas[id].status!="measured": return {}
	var verdict: Dictionary=Projects.method("standard").verdict(model.s[Projects.KEY][int(ideas[id].project)])
	return {"worker":ideas[id].worker,"verdict":verdict.verdict,"improved":verdict.gain}

static func close_requests(model, worker: Dictionary, reasons: Array[String]) -> int:
	var request: Dictionary=worker.wellbeing.get("request",{})
	if request.is_empty() or int(request.shift)!=int(model.s.business.get("shift",1)): return 0
	match request.status:
		"sick":
			reasons.append("was off ill")
			return 0
		"approved":
			reasons.append("time off for %s was approved" % request.text)
			return 2
		"declined":
			reasons.append("time off for %s was declined" % request.text)
			return -2
		_:
			request.status="ignored"
			Culture.record(model,worker.name,"ignored",request.text)
			reasons.append("request about %s went unanswered" % request.text)
			return REQUEST_IGNORED_MORALE
