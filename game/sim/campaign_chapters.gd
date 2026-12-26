extends RefCounted
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const CapitalPlan=preload("res://game/sim/capital_plan.gd")
const Units=preload("res://game/sim/units.gd")
const InheritedOpening=preload("res://game/sim/inherited_opening.gd")
const Checks=preload("res://game/sim/programme_checks.gd")
const Catalog=preload("res://game/sim/product_catalog.gd")

const SECTORS=["fabrication","electrical","industrial"]
const FINALE="finale"
const MASTERY_RULES=["cash_reserve","first_pass","cash_collection"]
const CASH_RESERVES=[6500,8500,10500]
const STAGES=[
	[
		["The first production cell","Commission the empty workshop and keep the first enclosure promise.","Foundry enclosure","Repeat enclosure","Put the three processes within a short walk. Decide whether a second machine earns back the cash it ties up."],
		["A second workstream","Introduce electrical work while the original business keeps moving.","Switchboard starter kit","Spare control panel","Buy enough electrical kits to keep Assembly moving, while leaving cash for wages and service."],
		["From cell to line","Keep a larger industrial order moving through the cell you built.","Industrial drive frame","Frame service kit","Decide whether to buy a machine, improve the handoff, or protect cash by changing how much work you release."],
	],
	[
		["Protect the working line","Keep the familiar line delivering while you improve its handoffs.","Regular enclosure contract","Repeat enclosure","Compare the current route with a shorter handoff. Check which existing work the move would interrupt."],
		["One shop, two workloads","Make room for electrical orders alongside the existing queue.","Control cabinet","Replacement control kit","Inspect the mixed queue. Choose whether to release a smaller batch of work or create more Assembly capacity."],
		["Capacity under promise","Deliver industrial equipment without losing the secondary commitment.","Conveyor drive unit","Conveyor service kit","Protect the secondary batch's fit and delivery while the main industrial order competes for the same people."],
	],
	[
		["Recover the order book","Protect a firm promise while inherited work and bills are already in motion.","Priority enclosure","Service replacement","Check what is already in progress and when each customer pays. Decide which promise brings in cash soon enough."],
		["Rebuild customer confidence","Prove the recovered shop can deliver electrical work consistently.","Recovery control panel","Backup control kit","Choose when to commit to kits and whether a faster supplier gives you time to ship and collect this shift."],
		["The recovered shop","Use your retained team and equipment to meet an industrial commitment.","Industrial rebuild kit","Rebuild service pack","Compare the cash tied up in expansion with the value of finishing and collecting from your existing customers."],
	],
]
## ACC-227, PX-052: each chapter hands the player a new management responsibility.
const RESPONSIBILITIES={
	"fabrication":["plan","Plan capacity: compare two investments and commit one as a commissioning project."],
	"electrical":["delegate","Delegate routine responses: set a delegation limit and hold a daily meeting that hands work to owners."],
	"industrial":["monitor","Monitor the floor: review the daily actions you assigned and close the ones whose condition has cleared."],
	"finale":["approve","Approve the recovery: decide the GM exceptions the daily meeting raises during the Assembly outage."],
}
## #441 Stage 70 (draft English, not reviewed): one line per chapter that carries the story into the briefing.
const BRIDGES={
	"fabrication":"The workshop has an order book. Your first job is to give it a credible plan.",
	"electrical":"There is now more than one sort of work here. A decision you make for one bench can become someone else's queue.",
	"industrial":"The business is no longer small enough for you to remember every promise. The people running it need a reliable way to know what is next.",
	"finale":"The district needs the replacement drive. The regular customers haven't stopped needing theirs.",
}
## G-085: the dilemma (Training/cases/dilemmas.json) each chapter offers in the evening. It plays on a floor of its own.
const DILEMMAS={"fabrication":"time-that-was-promised","electrical":"a-fair-process","industrial":"a-suppliers-gift","finale":"a-fault-already-delivered"}
## Delivered but the chapter's role was not exercised: say so plainly, without a competence claim.
const UNEVIDENCED="Delivered as promised. This chapter's responsibility was not evidenced this shift."
## #441: the programme, one workstation to the whole business. [step, title, what shows readiness]. A step is shown
## by a decision made in a shift that also delivered its promise. It opens nothing and locks nothing.
const PROGRAMME=[
	["order","One order to its customer","Deliver a chapter's first order on time."],
	["plan","Plan a workstation","Commit a commissioning project, then keep the chapter promise."],
	["delegate","Lead a team","Delegate routine work within a limit, have it carried out, then keep the chapter promise."],
	["monitor","Follow up across the floor","Follow a daily action up until its trouble is gone, then keep the chapter promise."],
	["approve","Run the business through a disruption","Record a GM decision in the district recovery, then keep its promise."],
]
const MAX_MILESTONES=64
const MAX_MILESTONE_NAMES=64
const MAX_NAME_LENGTH=80
const FINAL_STAGE=[
	"District recovery contract",
	"The district needs a replacement drive while Assembly is disrupted. Keep the emergency promise and protect your regular customers.",
	"Emergency district drive",
	"District spare drive",
	"Review Assembly coverage before running. Decide whether to hold upstream release, route work through another bench, or wait for recovery.",
]

static func start(model, first_order: int) -> void:
	model.s.business.chapters={"version":1,"steps":Catalog.WIRED_CHAPTER,"current":{},"best":{},"finale_ready":false,"finished":false}
	open_shift(model,first_order)

static func enabled(model) -> bool:
	var business: Dictionary=model.s.get("business",{})
	return business.has("chapters") and not model.is_sandbox() and not model.is_workplace()

static func open_shift(model, first_order: int) -> void:
	if not enabled(model): return
	var business: Dictionary=model.s.business
	var progress: Dictionary=business.chapters
	var start_minute: int=model.shift_start()
	for machine in model.s.stations:
		if machine.has("outages"):
			machine.outages=machine.outages.filter(func(interval): return interval[1]>start_minute)
	var kind: String=SECTORS[business.sector]
	if progress.finale_ready and not progress.finished: kind=FINALE
	var replay: bool=false
	if progress.get("replay_next","") in progress.best and progress.get("replay_next","") in SECTORS:
		kind=progress.replay_next
		replay=true
	progress.erase("replay_next")
	var current={"kind":kind,"shift":business.shift,"first_order":first_order,"outage_minutes":0,
		"mastery_rule":MASTERY_RULES[business.origin]}
	if replay: current.replay=true
	progress.current=current
	var definition=chapter(business,kind)
	var primary: Dictionary=model.s.jobs[first_order]
	var mastery: Dictionary=model.s.jobs[first_order+1]
	primary.name=definition[2]
	primary.due=model.shift_start()+(190 if kind==FINALE else 150+business.sector*15)
	mastery.name=definition[3]
	mastery.due=model.shift_start()+(205 if kind==FINALE else 180+business.sector*10)
	if kind==FINALE:
		if int(business.get("difficulty",1))>0: # Supported forgives a costly start, so there the drive is enough
			current.regular=first_order+2 # G-071: a regular customer counts too, not only the emergency drive
			model.s.jobs[current.regular].due=model.shift_start()+200 # between the two drives, so it can be kept inside the shift
		apply_finale_disruption(model,current)
	model.trace_order(primary,"Chapter commitment: %s." % definition[0])
	model.trace_order(mastery,"Optional mastery commitment: %s." % definition[0])

static func apply_finale_disruption(model, current: Dictionary) -> void:
	var assembly=-1
	for index in model.s.stations.size():
		var machine: Dictionary=model.s.stations[index]
		if machine.kind!=Catalogue.ASSEMBLY or machine.get("broken",false): continue
		if assembly<0 or machine.worked>model.s.stations[assembly].worked:
			assembly=index
	if assembly<0: return
	var best: Dictionary=model.s.business.chapters.best
	var qualified: bool=best.get("electrical",0)==2
	var duration: int=30 if qualified else 40
	var station: Dictionary=model.s.stations[assembly]
	var windows: Array=station.get("outages",[])
	var start_at: int=model.shift_start()+25
	windows.append([start_at,start_at+duration])
	windows.sort_custom(func(a,b): return a[0]<b[0])
	station.outages=windows
	current.outage_minutes=duration
	# What was actually scheduled, kept apart from conditions that can change later.
	current.outage_target=model.station_name(station)
	current.outage_from=start_at
	model.log_event("District recovery: %s scheduled offline for %dm at minute %d. %s" % [
		model.station_name(station),duration,start_at,"Earlier electrical mastery reduced downtime." if qualified else "Prepare alternate Assembly coverage."])

static func chapter(business: Dictionary, kind: String) -> Array:
	return FINAL_STAGE if kind==FINALE else STAGES[business.origin][SECTORS.find(kind)]

static func brief(model) -> Dictionary:
	if not enabled(model): return {}
	var business: Dictionary=model.s.business
	var current: Dictionary=business.chapters.current
	var definition=chapter(business,current.kind)
	var primary: Dictionary=model.s.jobs[current.first_order]
	var mastery: Dictionary=model.s.jobs[current.first_order+1]
	var briefing: String=definition[1]+" "+definition[4]
	if current.kind==FINALE and current.outage_minutes>0:
		briefing+=" Assembly outage: shift minute 25 for %dm." % current.outage_minutes
		if current.outage_minutes==30: briefing+=" Earlier electrical mastery shortened the scheduled outage from 40 to 30 minutes."
	if current.kind==FINALE:
		for condition in finale_conditions(model).slice(1): briefing+=" "+condition.effect
	var condition=mastery_condition(model,mastery)
	var mastery_goal="Also deliver %s by shift minute %d." % [mastery.name,mastery.due-model.shift_start()]
	if not condition.goal.is_empty(): mastery_goal+=" "+condition.goal
	return {
		"id":current.kind,"title":definition[0],"description":briefing,"bridge":BRIDGES[current.kind],
		"primary_id":primary.id,"mastery_id":mastery.id,
		"commitment":("Deliver %s by %s, with %d orders on time." % [
			primary.name,model.clock_at(primary.due),model.delivery_target()]) if not current.has("regular") else "The district needs %s by %s and your regular customer needs %s by %s, with %d orders on time." % [
			primary.name,model.clock_at(primary.due),model.s.jobs[current.regular].name,model.clock_at(model.s.jobs[current.regular].due),model.delivery_target()],
		"mastery":mastery_goal,
		# #1004: the parts of the English lines above, so a screen can compose them in the player's language.
		"intro":definition[1],"plan":definition[4],"extra":briefing.trim_prefix(definition[1]+" "+definition[4]).strip_edges(),
		"mastery_name":mastery.name,"mastery_minute":mastery.due-model.shift_start(),"mastery_condition":condition.goal,
		"cash_target":CASH_RESERVES[business.sector] if business.chapters.current.get("mastery_rule","")=="cash_reserve" else -1,
		"best":business.chapters.best.get(current.kind,0),
		"responsibility":RESPONSIBILITIES[current.kind][1],"replay":current.get("replay",false),
	}

static func result(model) -> Dictionary:
	if not enabled(model): return {}
	var current: Dictionary=model.s.business.chapters.current
	var primary: Dictionary=model.s.jobs[current.first_order]
	var secondary: Dictionary=model.s.jobs[current.first_order+1]
	var fulfilled: bool=on_time(primary) and (not current.has("regular") or on_time(model.s.jobs[current.regular])) and model.on_time()>=model.delivery_target() and model.s.cash>=model.s.business.get("bridge_due",0)
	var condition=mastery_condition(model,secondary)
	var mastered: bool=fulfilled and on_time(secondary) and condition.met
	var duty: Dictionary=responsibility(model)
	return {
		"responsibility":duty.verb,"responsibility_met":duty.met,"responsibility_evidence":duty.evidence,
		"id":current.kind,"complete":fulfilled,"mastered":mastered,"primary_id":primary.id,
		"mastery_id":secondary.id,"primary_on_time":on_time(primary),"mastery_on_time":on_time(secondary),
		"mastery_evidence":condition.evidence,
		"recorded":model.s.business.chapters.best.get(current.kind,0),
	}

## What closing this shift does to customer trust, by the rule next_business_shift applies: {"state","from","to","reasons"}.
## `state` is "open" while the shift can still go either way, then "kept" or "missed"; each reason is [template, arguments].
static func trust_outlook(model) -> Dictionary:
	var business: Dictionary=model.s.business
	var from: int=int(business.get("trust",0))
	var ended: bool=model.shift_ended()
	var target: int=model.delivery_target()
	var reasons: Array=[]
	var kept: bool=model.on_time()>=target
	if enabled(model):
		var current: Dictionary=business.chapters.current
		for id in [current.first_order]+([current.regular] if current.has("regular") else []):
			var promised: Dictionary=model.s.jobs[id]
			kept=kept and on_time(promised)
			if promised.status=="Delivered" and not on_time(promised): reasons.append(["%s was late",[promised.name]])
			elif promised.status!="Delivered" and (ended or model.s.minute>promised.due): reasons.append(["%s was not delivered on time",[promised.name]])
	if ended and model.on_time()<target: reasons.append(["%d of the %d orders you need were on time",[model.on_time(),target]])
	if ended and enabled(model) and model.s.cash<business.get("bridge_due",0): reasons.append(["the cash does not cover the bridge loan",[]])
	var state: String="missed" if not reasons.is_empty() else ("kept" if kept else "open")
	return {"state":state,"from":from,"to":clampi(from+(1 if state=="kept" else -1),0,6),"reasons":reasons}

static func mastery_condition(model, secondary: Dictionary) -> Dictionary:
	var business: Dictionary=model.s.business
	match business.chapters.current.get("mastery_rule",""):
		"cash_reserve":
			var target: int=CASH_RESERVES[business.sector]
			return {
				"goal":"Close with at least $%d cash." % target,
				"met":model.s.cash>=target,
				"evidence":"Closing cash $%d · reserve target $%d." % [model.s.cash,target],
			}
		"first_pass":
			var reworked: bool=secondary.get("reworked",false)
			return {
				"goal":"Keep that batch clear of fit rework.",
				"met":not reworked,
				"evidence":"%s %s." % [secondary.name,"required fit rework" if reworked else "has no fit rework recorded"],
			}
		"cash_collection":
			var bridge: int=business.get("bridge_due",0)
			var collected: bool=secondary.has("paid_at")
			return {
				"goal":"Collect its invoice before close and finish with no bridge balance.",
				"met":collected and bridge==0,
				"evidence":"%s invoice %s · bridge balance $%d." % [
					secondary.name,"collected" if collected else "uncollected",bridge],
			}
	return {"goal":"","met":true,"evidence":""}

static func on_time(job: Dictionary) -> bool:
	return job.status=="Delivered" and job.finished>=0 and job.finished<=job.due

static func record_close(model) -> void:
	if not enabled(model) or not model.shift_ended(): return
	record_unlocks(model)
	var outcome=result(model)
	record_readiness(model,outcome)
	if not outcome.complete: return
	var progress: Dictionary=model.s.business.chapters
	progress.best[outcome.id]=maxi(progress.best.get(outcome.id,0),2 if outcome.mastered else 1)
	record_milestone(model,outcome)
	match outcome.id:
		"industrial": progress.finale_ready=true
		FINALE:
			progress.finished=true
			if not progress.has("finale_record"):
				var order: Dictionary=model.s.jobs[outcome.primary_id]
				progress.finale_record={"shift":model.s.business.shift,"delivered_at":order.finished,
					"due":order.due,"on_time":model.on_time(),"cash":int(model.s.cash),"mastered":outcome.mastered,
					"conditions":finale_conditions(model).map(func(condition): return condition.effect)}
				if progress.current.has("outage_target"):
					progress.finale_record.outage={"target":progress.current.outage_target,"from":progress.current.outage_from,"minutes":progress.current.outage_minutes}

static func finale_summary(model) -> String:
	if not enabled(model): return ""
	var progress: Dictionary=model.s.business.chapters
	if not progress.finished: return ""
	var record: Dictionary=progress.get("finale_record",{})
	if record.is_empty(): return "District contract fulfilled. Continue running the business."
	var summary: String="District contract %s on shift %d. Emergency drive delivered at minute %d, due at minute %d. Closed with %d on-time deliveries and $%d cash. The shop remains open." % [
		"mastered" if record.mastered else "fulfilled",record.shift,record.delivered_at,record.due,record.on_time,record.cash]
	for line in record.get("conditions",[]): summary+=" "+str(line)
	var outage: Dictionary=record.get("outage",{})
	if not outage.is_empty(): summary+=" Outage scheduled: %s from minute %d for %dm." % [str(outage.get("target","")),int(outage.get("from",0)),int(outage.get("minutes",0))]
	for entry in progress.get("unlocks",[]):
		if int(entry.shift)<=int(record.shift): summary+=" %s needed from shift %d: %s" % [entry.label,int(entry.shift),entry.why]
	return summary

static func goal_met(model) -> bool:
	return enabled(model) and model.shift_ended() and model.s.business.chapters.current.kind==FINALE and result(model).complete

## G-067: the player has opened the first order of the sector that opened last.
static func order_was_read(model) -> void:
	model.s.business.expansion_record.read=true

## G-085: each chapter's dilemma is offered until the player has listened to it.
static func dilemma_was_heard(model, kind: String) -> void:
	var heard: Array=model.s.business.chapters.get_or_add("heard",[])
	if kind not in heard: heard.append(kind)

static func valid_state(state: Dictionary) -> bool:
	var business=state.get("business",{})
	if not business is Dictionary: return false
	if not business.has("chapters"): return true
	if state.get("mode") in ["workplace","sandbox"]: return false
	if not Units.whole(business.get("origin"),0,STAGES.size()-1): return false
	var progress=business.chapters
	if not progress is Dictionary or not Units.whole(progress.get("version"),1,1) or not progress.get("best") is Dictionary: return false
	if progress.has("steps") and not Units.whole(progress.steps,Catalog.WIRED_CHAPTER,Catalog.WIRED_CHAPTER): return false
	if not progress.get("finale_ready") is bool or not progress.get("finished") is bool: return false
	if progress.has("finale_record"):
		var record=progress.finale_record
		if not progress.finished or not record is Dictionary or not record.get("mastered") is bool: return false
		if not Units.whole(record.get("shift"),1,int(business.shift)) or not Units.whole(record.get("due"),0,int(state.minute)): return false
		if not Units.whole(record.get("delivered_at"),0,int(record.due)) or not Units.whole(record.get("on_time"),1,2147483647): return false
		if not Units.whole(record.get("cash"),0,2147483647): return false
	var current=progress.get("current")
	if not current is Dictionary or current.get("shift")!=business.shift: return false
	if not Units.whole(business.get("sector"),0,SECTORS.size()-1): return false
	var sector: int=int(business.sector)
	if current.has("replay"):
		if current.get("replay")!=true or current.get("kind") not in SECTORS or not progress.best.has(current.kind): return false
	elif current.get("kind") not in [SECTORS[sector],FINALE]: return false
	if progress.has("replay_next") and (progress.replay_next not in SECTORS or not progress.best.has(progress.replay_next)): return false
	if progress.has("readiness") and not valid_readiness(progress.readiness,int(business.shift)): return false
	if progress.has("checks") and not Checks.valid(progress.checks,int(business.shift)): return false
	if progress.has("milestones") and not valid_milestones(progress.milestones,int(business.shift)): return false
	if progress.has("unlocks") and not valid_unlocks(progress.unlocks,int(business.shift)): return false
	if progress.has("finale_record") and not progress.finale_record.get("outage",{}) is Dictionary: return false
	if not Units.whole(current.get("first_order"),0,state.jobs.size()-2): return false
	if current.has("regular") and (current.kind!=FINALE or not Units.whole(current.regular,0,state.jobs.size()-1)): return false
	if progress.has("heard") and not (progress.heard is Array and progress.heard.size()<=DILEMMAS.size() and progress.heard.all(func(kind): return DILEMMAS.has(kind))): return false
	if current.has("mastery_rule") and current.mastery_rule!=MASTERY_RULES[int(business.origin)]: return false
	if current.kind==FINALE:
		if sector!=2 or not progress.finale_ready or current.get("outage_minutes") not in [0,30,40]: return false
	elif current.get("outage_minutes")!=0: return false
	for kind in progress.best:
		if (kind not in SECTORS and kind!=FINALE) or not Units.whole(progress.best[kind],1,2): return false
	return progress.finale_ready==progress.best.has("industrial") and progress.finished==progress.best.has(FINALE) \
		and (not progress.finished or progress.finale_ready)

# ---------------------------------------------------------------- Chapter responsibilities (ACC-227)

## PX-052: the responsibility this chapter adds and the evidence that the player exercised it.
static func responsibility(model) -> Dictionary:
	var entry: Array=RESPONSIBILITIES[model.s.business.chapters.current.kind]
	var found: Dictionary=decision(model,entry[0])
	return {"verb":entry[0],"text":entry[1],"met":found.met,"evidence":found.evidence}

## Whether the decision behind one responsibility is on record, and the line that says so.
static func decision(model, verb: String) -> Dictionary:
	var business: Dictionary=model.s.business
	var actions: Array=business.get("daily_actions",[]).filter(func(action): return int(action.shift)==int(business.shift))
	var met: bool=false
	var evidence: String=""
	match verb:
		"plan":
			var projects: Array=model.s.get("capital",{}).get("projects",[])
			met=not projects.is_empty()
			evidence="%s planned: %s (%s)." % [projects.back().id,projects.back().capability,projects.back().option] if met else "No investment committed as a commissioning project."
		"delegate":
			var delegated: Array=actions.filter(func(action): return action.delegated and action.has("done_at")) # T-011: done, not only handed out
			met=business.has("delegation_limit") and not delegated.is_empty()
			evidence="%d delegated action(s) carried out within a $%d limit." % [delegated.size(),int(business.get("delegation_limit",0))] if met else "No delegated work has been carried out within a set limit."
		"monitor":
			var reviewed: Array=business.get("daily_actions",[]).filter(func(action): return action.state=="closed")
			met=not reviewed.is_empty()
			evidence="%d daily action(s) followed up until the trouble was gone." % reviewed.size() if met else "No daily action has been followed up until the trouble was gone."
		"approve":
			var decided: Array=actions.filter(func(action): return action.requires_gm)
			met=not decided.is_empty()
			evidence="%d GM decision(s) recorded this shift." % decided.size() if met else "No GM decision recorded this shift."
	return {"met":met,"evidence":evidence}

# ---------------------------------------------------------------- Programme path (#441)

## One row per step: whether this shift holds the decision and the delivery, and the shift that first showed it.
static func programme(model) -> Array:
	if not enabled(model): return []
	var progress: Dictionary=model.s.business.chapters
	var outcome: Dictionary=result(model)
	var shown: Dictionary=progress.get("readiness",{})
	var rows: Array=[]
	var current_found: bool=false
	for step in PROGRAMME:
		var id: String=step[0]
		var found: Dictionary={"met":outcome.primary_on_time,"evidence":""} if id=="order" else decision(model,id)
		if id=="approve" and progress.current.kind!=FINALE: found={"met":false,"evidence":"The district recovery has not opened yet."}
		var at: int=int(shown.get(id,0))
		# The finale is not replayable, so a stage it did not show can no longer be shown.
		var closed: bool=id=="approve" and at==0 and progress.finished
		var skipped: int=int(Checks.entry(progress,id).shift) if at==0 and Checks.passed(progress,id) else 0
		if closed: found={"met":false,"evidence":"The district recovery has closed without a GM decision on record, so this stage cannot be shown in this business."}
		rows.append({"id":id,"title":step[1],"goal":step[2],"shown":at,"skipped":skipped,"current":at==0 and skipped==0 and not current_found and not closed,"closed":closed,
			"decided":found.met,"evidence":found.evidence,"kept":outcome.primary_on_time if id=="order" else outcome.complete})
		if at==0 and skipped==0: current_found=true
	return rows

## The closing challenge opens once every stage is shown or covered by its check.
static func final_open(model) -> bool:
	var rows: Array=programme(model)
	return not rows.is_empty() and rows.all(func(row): return row.shown>0 or row.skipped>0)

static func answer_check(model, id: String, option: int) -> String:
	if not enabled(model) or (id not in Checks.STAGES and id!=Checks.FINAL): return "The programme path belongs to a campaign."
	if id==Checks.FINAL and not final_open(model): return "Show every stage, or answer its check, before the final challenge."
	return Checks.answer(model.s.business.chapters,id,option,int(model.s.business.shift))

static func retry_check(model, id: String) -> String:
	return Checks.retry(model.s.business.chapters,id)

static func record_readiness(model, outcome: Dictionary) -> void:
	var progress: Dictionary=model.s.business.chapters
	var shown: Dictionary=progress.get("readiness",{})
	for row in programme(model):
		if row.shown==0 and row.decided and row.kept:
			shown[row.id]=int(model.s.business.shift)
	if not shown.is_empty(): progress.readiness=shown

static func valid_readiness(shown, shift: int) -> bool:
	if not shown is Dictionary: return false
	return shown.keys().all(func(id): return PROGRAMME.any(func(step): return step[0]==id) and Units.whole(shown[id],1,shift))

## PX-053: completed chapters are kept as milestones with the crew and customers of that shift.
static func record_milestone(model, outcome: Dictionary) -> void:
	var business: Dictionary=model.s.business
	var progress: Dictionary=business.chapters
	var milestones: Array=progress.get("milestones",[])
	if milestones.any(func(entry): return int(entry.shift)==int(business.shift)): return
	var customers: Array=[]
	for job in model.s.jobs:
		if job.has("customer") and job.status=="Delivered" and int(job.finished)>model.shift_start() and str(job.customer) not in customers: customers.append(str(job.customer))
	milestones.append({"kind":outcome.id,"shift":int(business.shift),"mastered":bool(outcome.mastered),"replay":progress.current.get("replay",false),
		"crew":model.s.workers.filter(func(worker): return not worker.has("departed")).map(func(worker): return str(worker.name)),
		"customers":customers,"on_time":model.on_time(),"cash":int(model.s.cash),"responsibility":str(outcome.get("responsibility",""))})
	if milestones.size()>MAX_MILESTONES: milestones=milestones.slice(milestones.size()-MAX_MILESTONES)
	progress.milestones=milestones

static func map_milestones(model) -> Array:
	if not enabled(model): return []
	var lines: Array=[]
	for entry in model.s.business.chapters.get("milestones",[]):
		lines.append("Shift %d · %s %s%s · %d on time · $%d · crew %s%s" % [int(entry.shift),chapter(model.s.business,entry.kind)[0],
			"mastered" if entry.mastered else "complete"," (replay)" if entry.replay else "",int(entry.on_time),int(entry.cash),", ".join(entry.crew),
			(" · customers "+", ".join(entry.customers)) if not entry.customers.is_empty() else ""])
	return lines

## #1304: the company story as dated rows read from records already kept (milestones, capital projects, crew commitments).
## {shift, kind, name, tag: achieved|setback|open, state, link: campaign|capital|daily, on_time, cash}. Nothing is stored or invented.
static func history(model) -> Array:
	var rows: Array=[]
	for entry in model.s.get("business",{}).get("chapters",{}).get("milestones",[]):
		rows.append({"shift":int(entry.shift),"kind":"milestone","name":chapter(model.s.business,entry.kind)[0],"tag":"achieved","state":"mastered" if entry.mastered else "complete","link":"campaign","on_time":int(entry.on_time),"cash":int(entry.cash)})
	for project in model.s.get("capital",{}).get("projects",[]):
		var state: String=str(project.state)
		rows.append({"shift":int(project.get("planned_shift",1)),"kind":"project","name":"%s %s" % [project.id,project.owner],"tag":"setback" if state=="stopped" else ("achieved" if state in ["proven","reviewed"] else "open"),"state":state,"link":"capital","on_time":0,"cash":int(project.get("spent",0))})
	for event in model.s.get("culture",{}).get("events",[]):
		if event.kind in ["kept","broken"]:
			rows.append({"shift":int(event.shift),"kind":"commitment","name":str(event.who),"tag":"achieved" if event.kind=="kept" else "setback","state":str(event.kind),"link":"daily","on_time":0,"cash":0})
	for entry in model.s.get("inherited",{}).get("history",[]):
		var inherited_tags: Dictionary={"opening":"open","inspected":"achieved","blind":"setback","informed":"achieved"}
		rows.append({"shift":int(entry.shift),"kind":"inherited","name":InheritedOpening.TEXT[entry.event],"tag":inherited_tags[entry.event],"state":str(entry.event),"link":"inherited","on_time":0,"cash":0})
	for index in rows.size(): rows[index].order=index
	rows.sort_custom(func(a,b): return int(a.shift)<int(b.shift) or (int(a.shift)==int(b.shift) and int(a.order)<int(b.order)))
	return rows

## Completed chapters open for replay next shift; earned progress (best results, finale) is kept.
static func replayable(model) -> Array:
	if not enabled(model): return []
	return SECTORS.filter(func(kind): return model.s.business.chapters.best.has(kind))

static func request_replay(model, kind: String) -> String:
	if kind not in replayable(model): return "Complete a chapter before replaying it."
	model.s.business.chapters.replay_next=kind
	return "%s opens for replay next shift. Earned results are kept." % chapter(model.s.business,kind)[0]

static func valid_milestones(milestones, shift: int) -> bool:
	if not milestones is Array or milestones.size()>MAX_MILESTONES: return false
	for entry in milestones:
		if not entry is Dictionary or (entry.get("kind") not in SECTORS and entry.get("kind")!=FINALE) or not Units.whole(entry.get("shift"),1,shift): return false
		if not entry.get("mastered") is bool or not entry.get("replay") is bool or not entry.get("crew") is Array or not entry.get("customers") is Array: return false
		if not Units.whole(entry.get("on_time"),0,2147483647) or not (entry.get("cash") is int or entry.get("cash") is float): return false
		if not valid_names(entry.crew) or not valid_names(entry.customers): return false
	return true

## ACC-259: crew and customer entries are names; map_milestones joins them as text, so a crafted
## save with a number, null, nested list or blank entry is rejected instead of breaking the map.
static func valid_names(names: Array) -> bool:
	if names.size()>MAX_MILESTONE_NAMES: return false
	for name in names:
		if not name is String or name.strip_edges().is_empty() or name.length()>MAX_NAME_LENGTH: return false
	return true

## PX-054: earlier quality (mastery), staffing, project and customer choices shape the finale
## briefing and are kept in its record. The first row repeats the existing outage condition.
static func finale_conditions(model) -> Array:
	var business: Dictionary=model.s.business
	var rows: Array=[]
	var mastered: bool=business.chapters.best.get("electrical",0)==2
	var current: Dictionary=business.chapters.current
	# Once the finale has opened, report what was scheduled, not what today's mastery would schedule.
	var scheduled: int=int(current.outage_minutes) if current.kind==FINALE else (30 if mastered else 40)
	rows.append({"choice":"quality","effect":"No working Assembly machine at the opening, so no outage was scheduled." if scheduled==0 else ("Earlier electrical mastery shortens the outage to 30m." if scheduled==30 else "Without electrical mastery the outage runs 40m.")})
	var cover: Array=model.s.workers.filter(func(worker): return not worker.has("departed") and 1 in worker.skills)
	rows.append({"choice":"staffing","effect":"%d people are qualified to cover Assembly." % cover.size() if cover.size()>=2 else "Only %d person is qualified for Assembly: route work or wait." % cover.size()})
	var assembly: int=model.s.stations.filter(func(station): return int(station.kind)==1).size()
	var proven: Array=model.s.get("capital",{}).get("projects",[]).filter(func(project): return project.state in ["proven","reviewed"])
	if not proven.is_empty(): rows.append({"choice":"project","effect":"%s is proven in operation; %d Assembly machine(s) share the work." % [proven.back().id,assembly]})
	elif model.s.get("capital",{}).get("projects",[]).any(func(project): return project.state=="proving"): # G-068: launched is not proven yet, and says so
		rows.append({"choice":"project","effect":"%s is still in its trial and does not count yet; %d Assembly machine(s)." % [model.s.capital.projects.filter(func(project): return project.state=="proving").back().id,assembly]})
	else: rows.append({"choice":"project","effect":"No commissioned capacity project; %d Assembly machine(s)." % assembly})
	var late: int=0
	for record in business.get("customer_delivery",{}).values(): late+=int(record.delivered)-int(record.on_time)
	rows.append({"choice":"customer","effect":"Customers recall %d late booked deliveries." % late if late>0 else "Booked customers have no late deliveries on record."})
	return rows

## PX-055: capabilities that become useful when a visible constraint appears, with the reason.
static func unlocks(model) -> Array:
	var rows: Array=[]
	var reworked: Array=model.s.jobs.filter(func(job): return job.get("reworked",false))
	rows.append({"id":"fixture","label":"Assembly fixture","available":not reworked.is_empty(),"constraint":"fit rework",
		"why":"%d order(s) needed fit rework." % reworked.size() if not reworked.is_empty() else "No fit rework yet."})
	var limit: Dictionary=CapitalPlan.constraint(model)
	var busy: bool=float(limit.get("per_machine",0.0))>float(model.SHIFT_LENGTH)
	rows.append({"id":"second_machine","label":"Second %s machine" % limit.get("stage",""),"available":busy,"constraint":"capacity",
		"why":"%s carries %dm of committed work on %d machine(s), more than a shift." % [limit.get("stage",""),int(limit.get("committed",0)),int(limit.get("machines",0))] if busy else "No stage carries more than a shift of work."})
	# Unreleased orders are the ones that wait for material; released work has already drawn it.
	var starved: Array=model.s.jobs.filter(func(job): return job.status=="Backlog" and model.s.has("supply") and not model.material_shortage(job).is_empty())
	rows.append({"id":"purchasing_authority","label":"Purchasing authority","available":not starved.is_empty(),"constraint":"material",
		"why":"Order %02d waits for material." % (int(starved[0].id)+1) if not starved.is_empty() else "No order waits for material."})
	return rows

const UNLOCK_IDS=["fixture","second_machine","purchasing_authority"]

## The first shift close at which each constraint appeared, with the reason seen then (#35).
static func record_unlocks(model) -> void:
	var progress: Dictionary=model.s.business.chapters
	var history: Array=progress.get("unlocks",[])
	for row in unlocks(model):
		if row.available and not history.any(func(entry): return entry.id==row.id):
			history.append({"id":row.id,"label":row.label,"why":row.why,"shift":int(model.s.business.shift)})
			model.log_event("Now useful: %s. %s" % [row.label,row.why])
	if not history.is_empty(): progress.unlocks=history

static func unlock_history(model) -> Array:
	return model.s.business.chapters.get("unlocks",[]) if enabled(model) else []

static func valid_unlocks(history, shift: int) -> bool:
	if not history is Array or history.size()>UNLOCK_IDS.size(): return false
	var seen: Array=[]
	for entry in history:
		if not entry is Dictionary or entry.get("id") not in UNLOCK_IDS or entry.id in seen or not Units.whole(entry.get("shift"),1,shift): return false
		for key in ["label","why"]:
			if not entry.get(key) is String or entry[key].is_empty() or entry[key].length()>200: return false
		seen.append(entry.id)
	return true
