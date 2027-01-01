extends RefCounted
## Stoppage-to-action investigation path (ACC-120 to ACC-124; PX-004, PX-012, PX-013, PX-014, AUD-04).
## Every alert, queue row, machine, order, batch and person opens one inspector card with the same
## sections in the same order: identity, status, cause, evidence, affected promise, who can act and
## the available responses, then related entities and Centre camera. The card is built here as
## localised data; main.gd renders it into the report panel so Back (inspector_history.gd) restores
## the previous entity, selection, camera, scroll and focus. Status is a glyph and a word, never
## colour alone.

const L=preload("res://game/ui/localization.gd")
const Insights=preload("res://game/ui/report_insights.gd")
const OperationsUI=preload("res://game/ui/operations_ui.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")
const Daily=preload("res://game/sim/daily_management.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const PublicCrisis=preload("res://game/sim/public_crisis.gd")
const Circuit=preload("res://game/sim/industry_campaign.gd")
const Capital=preload("res://game/sim/capital_plan.gd")
const ACTION_NAMES={"service":"service the machine","stop_work":"resume or stop work"}

## Alert categories, most urgent first. Each row reads "! <Category> · <entity> · <issue>".
const CATEGORIES=["Safety","Equipment","Staffing","Stock","Quality","Delivery"]

## All open alerts for the factory, ordered by category then entity.
static func alerts(game) -> Array[Dictionary]:
	var model=game.model
	var found: Array[Dictionary]=PublicCrisis.alerts(model)
	for index in model.s.stations.size():
		var issue: String=game.machine_issue(index)
		if issue.is_empty(): continue
		var category: String="Equipment"
		if issue=="Safety stop": category="Safety"
		elif Circuit.clearing(model,model.s.stations[index]):
			category="Quality"
			issue="Line clearance"
		elif issue=="Assignment interrupted": category="Staffing"
		found.append({"category":category,"entity":"machine","index":index,"issue":issue,"name":model.station_name(model.s.stations[index])})
	for index in model.s.workers.size():
		var worker: Dictionary=model.s.workers[index]
		if worker.has("departed"): continue
		var notice: Dictionary=worker.get("wellbeing",{}).get("notice",{})
		if not notice.is_empty() and not notice.has("commitment"): found.append({"category":"Staffing","entity":"person","index":index,"issue":"Handed in notice","name":str(worker.name)})
		if not model.worker_incident_active(worker): continue
		found.append({"category":"Staffing","entity":"person","index":index,"issue":"Unavailable","name":str(worker.name)})
	for row in Capital.waiting(model): found.append({"category":"Equipment","entity":"project","index":row[0],"issue":row[1],"name":str(model.s.capital.projects[row[0]].id)})
	if not model.CrewStandards.book(model).get("slip",{}).is_empty(): found.append({"category":"Staffing","entity":"standard","index":0,"issue":"One of the crew's own standards has slipped","name":"A colleague has seen it"}) # #1636
	for kind in model.ShiftIntent.requests(model): found.append({"category":"Stock","entity":"request","index":kind,"issue":"The crew asks before it orders","name":model.MATERIALS[kind]})
	var forecast: Dictionary={}
	for job in model.s.jobs:
		var issue: String=alert_issue(game,job,forecast)
		var category: String={"Materials":"Stock","Material held":"Quality","Rework":"Quality","Overdue":"Delivery","At risk":"Delivery"}.get(issue,"")
		if category.is_empty(): continue
		found.append({"category":category,"entity":entity_for_job(job),"index":int(job.id),"issue":issue,"name":str(job.name)})
	found.sort_custom(func(a,b):
		var rank_a: int=CATEGORIES.find(a.category)
		var rank_b: int=CATEGORIES.find(b.category)
		return rank_a<rank_b if rank_a!=rank_b else a.index<b.index
	)
	return found

## What an empty alert list says; while a claim is being checked it must not deny a shortage that it leaves out.
static func no_alerts(model) -> String:
	return "Orders short of material are left out until you settle the claim." if model.ClaimWalk.active(model) else "No stoppages or risks right now."

## #1213: the order's issue, or "At risk" for a customer promise due within the warning window that the forecast misses.
static func alert_issue(game, job: Dictionary, forecast: Dictionary) -> String:
	var issue: String=game.order_issue(job)
	if issue.is_empty() and not job.has("component_for") and at_risk(game.model,job,forecast): return "At risk"
	return issue

## The forecast counts machine minutes only; this is what an order loses to walking at each step.
## shortcut: about the mean per step over one untouched campaign shift, measure again for a much larger floor.
const WALK_MINUTES=8

## G-029: soon due is not at risk. It is when something stops the order, or when the forecast ends after the promise.
## `forecast` is order id -> finish; a caller with many orders passes one dictionary, filled on the first need.
static func at_risk(model, job: Dictionary, forecast: Dictionary) -> bool:
	if job.status in ["Delivered","Scheduled","Component ready","Consumed","In transit"] or job.due<model.s.minute or job.due-model.s.minute>30: return false
	var steps: Array=model.remaining_operations(job)
	if not blocked_reason(model,job).is_empty() or steps.any(func(step): return Insights.blockage(model,int(step))!=""): return true
	if forecast.is_empty(): for row in Daily.estimate(model): forecast[int(row.id)]=int(row.finish)
	var done: int=0 # the forecast counts a step in hand from its start; take off the walk and the work already behind it
	for worker in model.s.workers:
		if int(worker.job)!=int(job.id): continue
		done=WALK_MINUTES-worker.path.size()
		if worker.task=="Processing": done+=model.station_processing_time(model.s.stations[int(worker.station)],job)-int(worker.remaining)
	return int(forecast.get(int(job.id),0))+WALK_MINUTES*steps.size()-done>int(job.due)

static func alert_label(alert: Dictionary) -> String:
	return "! %s · %s · %s" % [L.t(alert.category),alert_name(alert),L.t(alert.issue)]

## The inbox keeps an alert, so its name is put into the player's language only when it is shown.
static func alert_name(alert: Dictionary) -> String:
	return "#%02d %s" % [int(alert.index)+1,L.job(str(alert.name))] if alert.get("entity","") in ["order","batch"] else L.dynamic(str(alert.name))

static func entity_for_job(job: Dictionary) -> String:
	return "batch" if OrderStatus.is_on_floor(job) else "order"

## One inspector card. Sections keep the same order for every entity type (PX-013).
## responses: [{label, action: Callable, navigate: bool}] — the available actions, or none with
## `owner` explaining who can act. related: [{label, entity, index}] — navigation between entities.
static func card(game, entity: String, index: int) -> Dictionary:
	match entity:
		"machine": return machine_card(game,index)
		"person": return person_card(game,index)
		_: return job_card(game,index)

static func blank(heading: String, name: String) -> Dictionary:
	return {"heading":heading,"name":name,"status":"","stalled":false,"cause":"","evidence":[],"affected":-1,
		"promise":"","owner":"","responses":[],"related":[],"centre":Vector2i.ZERO}

static func machine_card(game, index: int) -> Dictionary:
	var model=game.model
	var station: Dictionary=model.s.stations[index]
	var result: Dictionary=blank(L.t("MACHINE"),L.dynamic(model.station_name(station)))
	var issue: String=game.machine_issue(index)
	if issue in ["Offline","Assignment interrupted"] and Circuit.clearing(model,station): issue="Line clearance"
	var activity: String=model.station_activity(index)
	result.stalled=not issue.is_empty()
	result.status=L.t(issue if result.stalled else activity)
	result.centre=model.cell_vec(station.cell)
	var affected: int=int(station.get("blocked_job",-1))
	if affected<0 and station.busy>=0: affected=int(model.s.workers[station.busy].job)
	var waiting: Array=model.floor_jobs().filter(func(job): return job.status=="Waiting" and job.stage==station.kind)
	waiting.sort_custom(func(a,b): return a.due<b.due if a.due!=b.due else a.id<b.id)
	if affected<0 and not waiting.is_empty(): affected=int(waiting[0].id)
	if affected<0: affected=next_order_for(model,int(station.kind))
	result.affected=affected
	match issue:
		"Safety stop":
			result.cause=L.dynamic(str(model.active_safety_hold(station).get("hazard","")))
			result.owner=L.t("You (owner) review the stop; work resumes after the control is verified.")
			result.responses.append({"label":L.t("Review safety stop"),"action":func(): game.show_safety_incidents(index),"navigate":true})
		"Repair needed","Offline":
			result.cause=L.t("Broken down. A spare part and a repair are needed before work resumes.") if issue=="Repair needed" else L.dynamic(model.outage_text(station))
			if issue=="Offline" and not station.has("holds"): result.owner=L.t("There is nothing to approve. Until it is back, give people work at the other machines, and check which promises it delays.")
			elif model.s.has("supply"):
				result.owner=L.t("Maintenance repairs it; you approve the spare part and the repair.")
				result.responses.append({"label":L.t("Open maintenance and repair"),"action":func(): OperationsUI.maintenance_report(game,index),"navigate":true})
			else:
				result.owner=L.t("A maintenance technician restores this machine. No repair action is available in this mode.")
		"Line clearance":
			result.cause=L.t(Circuit.CLEARANCE)
			result.owner=L.t("Nobody needs to act. The line starts again when the clearance ends.")
		"Output blocked":
			result.cause=L.dynamic(model.reason(model.s.jobs[affected])) if affected>=0 else L.t(issue)
			result.owner=L.t("You (owner) clear downstream space or add output buffer.")
			result.responses.append({"label":L.t("Output buffer and tools"),"action":func():
				game.selected_station=index
				game.open_station_buffer(),"navigate":false})
		"Stopped by lead":
			result.cause=L.t("A lead stopped work at this machine.")
			result.owner=L.t("You (owner) or the lead can resume work.")
			result.responses.append({"label":L.t("Resume work at this machine"),"action":func():
				game.selected_station=index
				game.toggle_selected_stop_work()
				game.investigate("machine",index),"navigate":false})
		"Assignment interrupted":
			result.cause=L.dynamic(model.reason(model.s.jobs[affected])) if affected>=0 else L.t(issue)
			offer_cover(game,result,index,func(): game.investigate("machine",index))
			if station.busy>=0: result.related.append({"label":L.f("Inspect %s",str(model.s.workers[station.busy].name)),"entity":"person","index":station.busy})
		_:
			result.cause=L.f("No stoppage. %s.",L.t(activity))
			result.owner=L.t("No action needed.")
	# Only what bears on the stop: how long the machine has worked or worn says nothing about a fault with another cause.
	if not result.stalled: result.evidence.append(L.f("%d processing minutes",int(station.worked)))
	result.evidence.append(L.f("%d waiting in queue",waiting.size()))
	if model.s.has("supply") and (not result.stalled or issue=="Repair needed"): result.evidence.append(L.f("Wear %dm · slows at %dm",[int(station.get("wear",0)),int(model.SERVICE_INTERVAL)]))
	var step: Dictionary=Delegation.next_step(model,index,issue)
	if not step.is_empty():
		if step.who.is_empty(): result.evidence.append(L.f("Next step · no %s is acting. Escalate to the owner.",L.t(step.title)))
		else:
			result.evidence.append(L.f("Next step owner · %s %s",[L.t(step.title),step.who]))
			if not step.action.is_empty():
				var what: String=L.t(ACTION_NAMES[step.action])
				result.evidence.append(L.f("%s may %s: $%d of $%d left",[step.who,what,int(step.cost),int(step.left)]) if step.allowed else L.f("%s may not %s: $%d needed, $%d left. Escalate to the owner.",[step.who,what,int(step.cost),int(step.left)]))
	add_promise(game,result)
	if affected>=0:
		var job: Dictionary=model.s.jobs[affected]
		result.related.append({"label":L.f("Inspect affected %s #%02d",[L.t("batch" if entity_for_job(job)=="batch" else "order"),affected+1]),"entity":entity_for_job(job),"index":affected})
	result.related.append({"label":L.f("Open work queue · %d waiting",waiting.size()),"entity":"queue","index":int(station.kind)})
	return result

static func job_card(game, id: int) -> Dictionary:
	var model=game.model
	var job: Dictionary=model.s.jobs[id]
	var entity: String=entity_for_job(job)
	var result: Dictionary=blank(L.t("BATCH" if entity=="batch" else "ORDER"),"#%02d %s" % [id+1,L.dynamic(str(job.name))])
	var issue: String=alert_issue(game,job,{})
	result.stalled=not issue.is_empty()
	result.status=L.t(issue if result.stalled else str(job.status))
	result.cause=L.dynamic(model.reason(job))
	result.affected=id
	var location: Vector2i=model.cell_vec(job.cell)
	var carrier: int=-1
	for w in model.s.workers.size():
		if model.s.workers[w].job==id:
			carrier=w
			if model.s.workers[w].task=="Carrying": location=model.cell_vec(model.s.workers[w].cell)
			break
	result.centre=location
	if entity=="batch": result.evidence.append(L.f("Location · tile %d, %d · %s",[location.x,location.y,L.t(str(job.status))]))
	result.evidence.append(L.f("%s waiting before assignment",L.duration(int(job.get("wait",0)))))
	var history: Array=job.get("trace",[])
	if not history.is_empty(): result.evidence.append(L.dynamic(str(history.back())))
	var business: Dictionary=model.s.get("business",{})
	match issue:
		"Materials":
			var lead: int=int(business.get("lead",-1))
			result.owner=L.f("%s can buy within the purchase limit; you approve anything above it.",str(model.s.workers[lead].name)) if lead>=0 else L.t("You (owner) buy materials.")
			if model.s.has("supply"):
				result.responses.append({"label":L.t("Open materials and purchasing"),"action":game.open_inventory,"navigate":true})
				if model.s.supply.has("receiving"): result.responses.append({"label":L.t("Check receiving dock"),"action":game.show_receiving,"navigate":true})
		"Material held","Rework":
			result.owner=L.t("The lead may hold quality after two fit failures; you release or scrap.") if business.get("lead_authority",false) else L.t("You (owner) release, review or scrap held work.")
			for lot_id in model.held_material_lots(job):
				var lot: int=lot_id
				result.responses.append({"label":L.f("Review lot %d",lot+1),"action":func(): game.inspect_material_lot(lot,id,-1),"navigate":true})
			if OrderStatus.is_resting(job) and not model.held_material_lots(job).is_empty():
				result.responses.append({"label":L.t("Scrap batch and remake…"),"action":func(): game.confirm_batch_remake(id,-1),"navigate":false})
		"Overdue","At risk":
			result.owner=L.t("You (owner) set dispatch priority and the customer promise.")
			if model.s.policy!="Due date":
				result.responses.append({"label":L.t("Dispatch earliest due date first"),"action":func():
					model.set_dispatch_policy("Due date")
					game.set_status(L.t("Dispatch now serves the earliest due date first."))
					game.investigate(entity,id),"navigate":false})
			if model.s.has("shipping") and OrderStatus.is_outbound(job):
				result.responses.append({"label":L.t("Inspect packing and shipping"),"action":func(): game.show_shipping(id),"navigate":true})
		"Output blocked":
			result.owner=L.t("You (owner) clear downstream space or add output buffer.")
		_:
			result.owner=L.t("No action needed.") if issue.is_empty() else L.t("You (owner)")
	add_promise(game,result)
	if job.has("component_for"): result.related.append({"label":L.f("Inspect customer order #%02d",int(job.component_for)+1),"entity":"order","index":int(job.component_for)})
	for index in model.s.stations.size():
		var station: Dictionary=model.s.stations[index]
		var busy_here: bool=station.busy>=0 and int(model.s.workers[station.busy].job)==id
		if int(station.get("blocked_job",-1))==id or busy_here:
			result.related.append({"label":L.f("Inspect machine · %s",L.dynamic(model.station_name(station))),"entity":"machine","index":index})
			break
	if carrier>=0: result.related.append({"label":L.f("Inspect %s",str(model.s.workers[carrier].name)),"entity":"person","index":carrier})
	result.related.append({"label":L.t("Full production history"),"entity":"traveler","index":id})
	return result

static func person_card(game, index: int) -> Dictionary:
	var model=game.model
	var worker: Dictionary=model.s.workers[index]
	var result: Dictionary=blank(L.t("PERSON"),str(worker.name))
	var incident: bool=model.worker_incident_active(worker)
	var on_calendar: bool=model.within_worker_calendar(worker)
	result.stalled=incident or not on_calendar
	result.status=L.t("Unavailable" if incident else ("Off shift" if not on_calendar else str(worker.task)))
	result.centre=model.cell_vec(worker.cell)
	result.affected=int(worker.job)
	if worker.job>=0: result.cause=L.dynamic(model.reason(model.s.jobs[worker.job]))
	elif incident: result.cause=L.t("Temporarily unavailable after an incident.")
	else: result.cause=L.f("No stoppage. %s.",L.t(str(worker.task)))
	var leaving: String=preload("res://game/ui/farewell.gd").notice_line(model,worker)
	if not leaving.is_empty():
		result.status=L.t("Handed in notice")
		result.cause=leaving
		var only: String=preload("res://game/ui/farewell.gd").only_line(model,worker)
		if not only.is_empty(): result.evidence.append(only)
	result.evidence.append(L.f("Task · %s",L.t(str(worker.task))))
	var skills: Array=[]
	for kind in worker.get("skills",[]): skills.append(L.t(model.TYPES[kind]))
	if not skills.is_empty(): result.evidence.append(L.f("Skills · %s",", ".join(skills)))
	result.owner=L.t("No action needed.") if leaving.is_empty() else L.f("You can talk to %s.",str(worker.name))
	if result.stalled:
		if int(worker.get("station",-1))>=0: offer_cover(game,result,int(worker.station),func(): game.investigate("person",index))
		else: result.owner=L.t("No work is waiting for this person.")
	result.responses.append({"label":L.f("Talk to %s",str(worker.name)),"action":func(): game.talk_to_worker(index),"navigate":true})
	result.responses.append({"label":L.t("Open crew file"),"action":func(): game.open_people(index),"navigate":true})
	add_promise(game,result)
	if worker.job>=0:
		var job: Dictionary=model.s.jobs[worker.job]
		result.related.append({"label":L.f("Inspect affected %s #%02d",[L.t("batch" if entity_for_job(job)=="batch" else "order"),int(worker.job)+1]),"entity":entity_for_job(job),"index":int(worker.job)})
	var machine: int=int(worker.get("station",-1))
	if machine<0:
		for candidate in model.s.stations.size():
			if model.s.stations[candidate].kind in worker.get("skills",[]):
				machine=candidate
				break
	if machine>=0:
		result.related.append({"label":L.f("Inspect machine · %s",L.dynamic(model.station_name(model.s.stations[machine]))),"entity":"machine","index":machine})
	return result

## Cover is offered only when somebody can take it (G-052); otherwise the card says why nobody can.
static func offer_cover(game, result: Dictionary, station: int, again: Callable) -> void:
	var cover: Dictionary=game.model.cover_for(station)
	if cover.has("refusal"):
		result.owner=L.dynamic(cover.refusal)
		return
	result.owner=L.f("You can hand the work over. %s is qualified and free.",str(game.model.s.workers[cover.worker].name))
	result.responses.append({"label":L.t("Assign qualified cover"),"action":func():
		game.set_status(game.model.handover_incident(station))
		again.call(),"navigate":false})

## The earliest-due open customer order that still needs this kind of machine (-1 when none), so a
## stopped machine with an empty queue still names the promise it puts at risk.
static func next_order_for(model, kind: int) -> int:
	var best: int=-1
	for job in model.s.jobs:
		if job.has("component_for") or job.status in ["Delivered","Scheduled","Consumed","In transit","Ready to dispatch"]: continue
		if kind not in model.remaining_operations(job): continue
		if best<0 or job.due<model.s.jobs[best].due: best=int(job.id)
	return best

## The customer promise the affected work serves: the customer order (parent of a component),
## its due time and its risk at the current minute.
static func add_promise(game, result: Dictionary) -> void:
	var model=game.model
	var id: int=int(result.affected)
	if id<0 or id>=model.s.jobs.size():
		result.promise=L.t("No customer order affected.")
		return
	var job: Dictionary=model.s.jobs[id]
	if job.has("component_for"): job=model.s.jobs[job.component_for]
	result.promise=L.f("#%02d %s · %s · %s",[int(job.id)+1,L.dynamic(str(job.name)),due_text(model,job),risk(model,job)])

## Time to or past the due minute; a bare "due 155m" read as time remaining (#1221).
static func due_text(model, job: Dictionary) -> String:
	if job.status=="Delivered": return L.f("was due at minute %d",int(job.due))
	var left: int=int(job.due)-int(model.s.minute)
	return L.f("due in %s",L.duration(left)) if left>=0 else L.f("overdue by %s",L.duration(-left))

## Risk of a customer promise as text: Late, At risk (due within 30 minutes and forecast to miss it),
## On track, or Delivered.
static func risk(model, job: Dictionary) -> String:
	if job.status=="Delivered": return L.t("Delivered")
	if job.due<model.s.minute: return L.t("Late")
	if at_risk(model,job,{}): return L.t("At risk")
	var waiting: String=blocked_reason(model,job)
	if not waiting.is_empty(): return L.t(waiting)
	return L.t("On track")

## Why this order cannot move now ("" when it can), so a promise with no materials never reads On track.
static func blocked_reason(model, job: Dictionary) -> String:
	if job.status=="Blocked output": return "Output blocked"
	if job.status in ["Delivered","Scheduled","Consumed","In transit","Component ready"]: return ""
	var missing: Array[String]=Insights.missing_stations(model,[job])
	if not missing.is_empty(): return L.f("No machine for %s",[missing[0]])
	if not model.held_material_lots(job).is_empty(): return "Material held"
	if model.ClaimWalk.hides(model,job): return model.ClaimWalk.HIDDEN
	if job.status=="Backlog" and not model.material_ready(job): return "Waiting for materials"
	return ""

## The pinned customer promise for Live (PX-011): the workshop's rush order, otherwise the open
## customer order due soonest. -1 when there is none.
static func pinned_promise(game) -> int:
	var model=game.model
	if game.is_rush_workshop(): return 0
	if model.has_method("authored_commitment") and model.authored_commitment()>=0: return model.authored_commitment()
	var best: int=-1
	for job in model.s.jobs:
		if job.has("component_for") or job.status in ["Delivered","Scheduled","Consumed"]: continue
		if best<0 or job.due<model.s.jobs[best].due: best=int(job.id)
	return best

static func promise_label(game, id: int) -> String:
	var job: Dictionary=game.model.s.jobs[id]
	return L.f("Promise · #%02d %s · %s",[id+1,due_text(game.model,job),risk(game.model,job)])

## Card text in section order. Every section has a heading word, so status never relies on colour.
static func card_text(result: Dictionary) -> String:
	var lines: PackedStringArray=[]
	lines.append("%s · %s" % [result.heading,result.name])
	lines.append(("! " if result.stalled else "")+L.f("Status · %s",result.status))
	lines.append(L.f("Cause · %s",result.cause))
	for item in result.evidence: lines.append(L.f("Evidence · %s",item))
	lines.append(L.f("Affected promise · %s",result.promise))
	lines.append(L.f("Who can act · %s",result.owner))
	if result.responses.is_empty(): lines.append(L.t("No response is available to you here."))
	return "\n".join(lines)
