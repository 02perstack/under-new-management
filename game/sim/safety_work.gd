extends RefCounted
## Safety management on top of the existing hazards, incidents and worker reports (#443 #444 #446 #438).
## Everything here reads simulation state; the only stored additions are an incident's `investigation`,
## and a report's `due` and `consulted`. No draws and no counters: a hazard shows only when the layout,
## equipment, materials, work organisation or recorded exposure puts evidence in front of the player.
## Output is for comparing options in this game. It is not an engineering, hygiene or compliance assessment.

const Hazards=preload("res://game/sim/hazards.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const Units=preload("res://game/sim/units.gd")

const CATEGORIES=["layout","equipment","materials","organisation","exposure"]
const FACTORS=["layout","equipment","materials","organisation","exposure","decision"]
const EQUIPMENT_KINDS=["guarding","stored_energy","hot_work"]
const MATERIAL_KINDS=["spill","dust"]
const ORGANISATION_KINDS=["lifting","noise"]
const QUEUE_PRESSURE=3
const BAND_TITLES={"unknown":"Not enough evidence","low":"Low","medium":"Medium","high":"High"}
## Evidence templates. UI code shows each through L.f so it translates; Spanish lives in localization_es.gd.
const T={
	"egress":"Layout: the emergency route is blocked or crossed",
	"access":"Layout: a working envelope or service side is blocked",
	"housekeeping":"Layout: an item is left in an aisle",
	"load":"Layout: a stack is above the scenario height limit",
	"envelope":"Layout: a working envelope overlaps the emergency route",
	"equipment":"Equipment: %s is recorded here; controls in place %d",
	"materials":"Materials: %s is recorded here; controls in place %d",
	"organisation":"Work organisation: %s is recorded here; controls in place %d",
	"queue":"Work organisation: %d orders are waiting for this machine, which pushes the pace",
	"exposure":"Exposure: %d worked minutes at the hazard so far, index %.1f",
	"none":"No evidence recorded at this machine. That is not the same as safe.",
	"partial":"Evidence covers %d of 5 areas. The rest is not yet assessed.",
	"incident":"The %s happened at %s at minute %d",
	"decision_open":"A concern was already raised here at minute %d and was still open",
	"decision_closed":"A concern raised here at minute %d had been restarted before this",
	"absence":"Someone was away from the floor for %d minutes after it",
}

static func area_kinds(model, station: int) -> Array:
	return model.s.get(Hazards.KEY,{}).get("areas",[]).filter(func(area): return int(area.station)==station)

static func item(category: String, key: String, args: Array=[]) -> Dictionary:
	return {"category":category,"key":key,"args":args}

## Evidence at one machine, by category, with the band it supports.
static func assess_station(model, index: int) -> Dictionary:
	var evidence: Array=[]
	for warning in Hazards.preflight(model):
		if index in warning.stations: evidence.append(item("layout",str(warning.check)))
	var areas: Array=area_kinds(model,index)
	var worst_residual: int=0
	var minutes: int=0
	var dose: int=0
	for area in areas:
		var category: String="equipment" if area.kind in EQUIPMENT_KINDS else ("materials" if area.kind in MATERIAL_KINDS else "organisation")
		evidence.append(item(category,category,[Hazards.KINDS[area.kind].title,area.controls.size()]))
		worst_residual=maxi(worst_residual,Hazards.residual(area))
		dose+=int(area.exposure)
		for name in area.exposed: minutes+=int(area.exposed[name])
	var kind: int=int(model.s.stations[index].kind)
	var waiting: int=model.floor_jobs().filter(func(job): return job.status=="Waiting" and int(job.stage)==kind).size()
	if waiting>=QUEUE_PRESSURE: evidence.append(item("organisation","queue",[waiting]))
	if minutes>0: evidence.append(item("exposure","exposure",[minutes,float(dose)/100.0]))
	var seen: Array=[]
	for entry in evidence:
		if entry.category not in seen: seen.append(entry.category)
	var level: int=seen.size()
	if level>0 and not areas.is_empty() and worst_residual<=30: level-=1
	var band: String="unknown" if seen.is_empty() else ("low" if level<=1 else ("medium" if level==2 else "high"))
	var note: Dictionary=item("","none") if seen.is_empty() else (item("","partial",[seen.size()]) if seen.size()<5 else {})
	return {"station":index,"band":band,"categories":seen,"evidence":evidence,"uncertainty":note}

static func assess(model) -> Array:
	var rows: Array=[]
	for index in model.s.stations.size(): rows.append(assess_station(model,index))
	return rows

## Floor marks: the service tile of every machine that evidence rates medium or high.
static func floor_marks(model) -> Dictionary:
	var marks: Dictionary={}
	if not model.s.has(Hazards.KEY): return marks
	for row in assess(model):
		if row.band in ["medium","high"]: marks[model.service_cell(int(row.station))]=row.band
	return marks

# ------------------------------------------------------------------ Risk controls (#444)

## Stronger controls first, then cheaper, then by id. A design control that is not yet fitted at a
## guarding, stored-energy or hot-work area is marked required.
static func rank_controls(model, id: int) -> Array:
	var area: Dictionary=Hazards.find_area(model,id)
	if area.is_empty(): return []
	var rows: Array=[]
	var required: bool=area.kind in EQUIPMENT_KINDS and area.controls.is_empty()
	for control in Hazards.KINDS[area.kind].controls:
		var spec: Dictionary=Hazards.KINDS[area.kind].controls[control]
		rows.append({"control":control,"title":spec.title,"type":spec.type,"reduction":int(spec.reduction),"cost":int(spec.cost),
			"disruption":int(spec.install)+int(spec.minutes),"remaining":(Hazards.residual(area)*(100-int(spec.reduction))/100) if control not in area.controls else Hazards.residual(area),
			"fitted":control in area.controls,"required":required and spec.type=="design"})
	rows.sort_custom(func(a,b): return a.reduction>b.reduction or (a.reduction==b.reduction and (a.cost<b.cost or (a.cost==b.cost and a.control<b.control))))
	return rows

## Skipping a required protection never saves cost, time or exposure: it changes nothing and says why.
static func bypass(model, id: int) -> String:
	var area: Dictionary=Hazards.find_area(model,id)
	if area.is_empty(): return "Choose a recorded hazard area."
	return "Protection is not traded away: no cost, time or output is gained by leaving it out. Fit a control instead."

# ------------------------------------------------------------------ Draft control challenge (#535 #536 #538)
## Read-only choice and prediction layer over the existing hazard comparison. The budget is a
## teaching constraint in the same currency units as Hazards.apply_control. There is no new
## safety simulation, spend, reward or persistent state. A hypothetical baseline is never a
## permission to operate, and an exposure index is never a count or probability of injuries.
const CHALLENGE_MAX_MINUTES=120
const CHALLENGE_PREDICTIONS=["","lower","same","higher"]

static func control_challenge_options(model, id: int, budget: int) -> Array:
	var area: Dictionary=Hazards.find_area(model,id)
	if area.is_empty() or budget<0: return []
	var specs: Dictionary=Hazards.KINDS[area.kind].controls
	var design_fitted: bool=area.controls.any(func(c): return specs[c].type=="design")
	var needs_design: bool=area.kind in EQUIPMENT_KINDS and not design_fitted
	var rows: Array=rank_controls(model,id)
	for row in rows:
		row.required=needs_design and row.type=="design"
		row.protection_blocked=needs_design and row.type!="design"
		row.affordable=int(row.cost)<=budget and float(model.s.cash)>=int(row.cost)
		row.selectable=not row.fitted and not row.protection_blocked and row.affordable
	return rows

## The prediction is optional and only compared with the result, never scored. Unknown conditions,
## already installed controls, insufficient funds and missing required protection cannot launch a
## comparison. Both runs are copies made inside Hazards.compare_control, not actual shifts.
static func run_control_challenge(model, id: int, control: String, budget: int, minutes: int, prediction: String="") -> Dictionary:
	if budget<0 or minutes<1 or minutes>CHALLENGE_MAX_MINUTES or prediction not in CHALLENGE_PREDICTIONS:
		return {"ok":false,"reason":"invalid_input"}
	var selected: Dictionary={}
	for row in control_challenge_options(model,id,budget):
		if row.control==control: selected=row
	if selected.is_empty(): return {"ok":false,"reason":"unknown_control"}
	if selected.fitted: return {"ok":false,"reason":"already_fitted"}
	if selected.protection_blocked: return {"ok":false,"reason":"required_protection"}
	if not selected.affordable: return {"ok":false,"reason":"budget"}
	var compared: Dictionary=Hazards.compare_control(model,id,control,minutes)
	if compared.has("error"): return {"ok":false,"reason":"comparison_unavailable","detail":compared.error}
	if not compared.get("same_orders",false): return {"ok":false,"reason":"comparison_unavailable"}
	var a: Dictionary=compared.without
	var b: Dictionary=compared.with
	var delta: float=float(a.exposure)-float(b.exposure)
	# Zero worked minutes on either run mean that a lower total cannot establish a better
	# control at comparable work. Keep the observed totals but mark the inference unknown.
	var observable: bool=int(a.worked_minutes)>0 and int(b.worked_minutes)>0
	var direction: String="unknown"
	if observable:
		direction="same" if is_zero_approx(delta) else ("lower" if delta>0.0 else "higher")
	var per_work_lower: bool=observable and float(b.per_worked_minute)<float(a.per_worked_minute)
	return {"ok":true,"comparison":compared,"budget":budget,"control_cost":int(selected.cost),
		"budget_remaining":budget-int(selected.cost),"minutes":minutes,"prediction":prediction,
		"observed":direction,"prediction_matches":null if prediction=="" or not observable else prediction==direction,
		"avoided_exposure_index":maxf(0.0,delta),"comparable_work_observed":observable,
		"per_worked_minute_lower":per_work_lower,"recognition_evidence":observable and delta>0.0 and per_work_lower,
		"limits":["simulated_exposure_only","baseline_not_permission","no_injury_prediction","no_automatic_reward"]}

# ------------------------------------------------------------------ Incident investigation (#446)

static func incident(model, index: int) -> Dictionary:
	var list: Array=model.s.get("safety_incidents",[])
	return list[index] if index>=0 and index<list.size() else {}

## Conditions and decisions around the incident, each with the category it supports.
static func incident_trail(model, index: int) -> Array:
	var record: Dictionary=incident(model,index)
	if record.is_empty(): return []
	var trail: Array=[item("","incident",[record.hazard,model.station_name(model.s.stations[int(record.station)]),int(record.minute)])]
	for entry in assess_station(model,int(record.station)).evidence: trail.append(entry)
	for report in Safety.reports(model.s):
		if int(report.station)!=int(record.station) or int(report.minute)>int(record.minute): continue
		var closed: bool=report.has("restart") and int(report.restart.minute)<=int(record.minute)
		trail.append(item("decision","decision_closed" if closed else "decision_open",[int(report.minute)]))
	if record.has("absent"): trail.append(item("","absence",[int(record.absent_minutes)]))
	return trail

## Name the factors the evidence supports, the corrective action, and when it will be checked.
static func investigate_incident(model, index: int, factors: Array, action: String, check_after: int) -> String:
	var record: Dictionary=incident(model,index)
	if record.is_empty() or int(record.minute)>int(model.s.minute): return "Choose an incident that has happened."
	if record.get("investigation",{}).has("checked") and record.investigation.checked.held: return "This investigation is closed."
	if factors.is_empty() or factors.size()>3 or factors.any(func(f): return f not in FACTORS): return "Name 1 to 3 contributing factors."
	var supported: Array=incident_trail(model,index).map(func(entry): return entry.category)
	for factor in factors:
		if factor not in supported: return "The evidence trail shows nothing for '%s'. Gather evidence before naming it." % factor
	if not Safety.note_ok(action): return "Describe the corrective action in 1–160 characters."
	if not Units.whole(check_after,1,480): return "Check the action between 1 and 480 minutes later."
	var attempts: int=int(record.get("investigation",{}).get("attempts",0))
	record.investigation={"factors":factors.duplicate(),"action":action.strip_edges(),"minute":int(model.s.minute),"check_from":int(model.s.minute)+check_after,"attempts":attempts}
	model.log_f("Investigation of the %s at %s: action recorded, check from minute %d.",[record.hazard.to_lower(),model.station_name(model.s.stations[int(record.station)]),int(record.investigation.check_from)])
	return "Action recorded. It stays open until it is checked from minute %d." % int(record.investigation.check_from)

static func check_incident(model, index: int, by: int, held: bool, note: String) -> String:
	var record: Dictionary=incident(model,index)
	if not record.has("investigation") or not record.investigation.has("action"): return "Record a corrective action first."
	var inv: Dictionary=record.investigation
	if inv.has("checked"): return "This action was already checked."
	if int(model.s.minute)<int(inv.check_from): return "Check the action from minute %d." % int(inv.check_from)
	if not Safety.present(model,by): return "The checker must be at work."
	if not Safety.note_ok(note): return "Describe what was checked in 1–160 characters."
	if held:
		inv.checked={"by":by,"minute":int(model.s.minute),"held":true,"note":note.strip_edges()}
		model.log_f("Investigation closed: the action held. %s",[note.strip_edges()])
		return "The action held. Investigation closed and kept on record."
	inv.attempts=int(inv.attempts)+1
	for key in ["action","check_from"]: inv.erase(key)
	model.log_f("The corrective action did not hold. Investigation stays open: %s",[note.strip_edges()])
	return "The action did not hold. Record a new corrective action."

static func open_investigations(model) -> Array:
	var open: Array=[]
	for index in model.s.get("safety_incidents",[]).size():
		var record: Dictionary=model.s.safety_incidents[index]
		if int(record.minute)>int(model.s.minute): continue
		if not record.get("investigation",{}).get("checked",{}).get("held",false): open.append(index)
	return open

# ------------------------------------------------------------------ Worker concerns (#438)

const HAZARD_OF_KIND={"lifting":"Lifting","noise":"Noise","dust":"Dust","spill":"Spill","hot_work":"Hot work","guarding":"Guard fault","stored_energy":"Stored energy"}
const WORDS={"Lifting":"The lifting here is getting to people.","Noise":"It is too loud at this machine.","Dust":"There is dust and fume in the air here.",
	"Spill":"There is liquid on the floor here.","Hot work":"The hot work here worries me.","Guard fault":"I do not trust the guard on this machine.",
	"Stored energy":"I am not sure this machine is safe to service.","Blocked access":"I cannot get to this machine properly."}

## Concerns a worker would raise because conditions exist now, with no open report already at the machine.
static func candidate_concerns(model) -> Array:
	var rows: Array=[]
	for row in assess(model):
		if row.band not in ["medium","high"]: continue
		var index: int=int(row.station)
		if Safety.reports(model.s).any(func(r): return int(r.station)==index and not r.has("verified")): continue
		var hazard: String="Blocked access"
		for area in area_kinds(model,index):
			hazard=HAZARD_OF_KIND[area.kind]
			break
		var worker: int=-1
		for candidate in model.s.workers.size():
			if Safety.present(model,candidate) and not model.s.workers[candidate].has("departed"):
				worker=candidate
				if int(model.s.stations[index].busy)==candidate: break
		if worker<0: continue
		rows.append({"station":index,"worker":worker,"hazard":hazard,"words":WORDS[hazard]})
	return rows

static func raise_candidate(model, station: int) -> String:
	for row in candidate_concerns(model):
		if int(row.station)==station: return Safety.report(model,int(row.worker),station,row.hazard,row.words,"concern",true)
	return "Nothing at this machine calls for a concern yet."

## A date for the fix. The owner is the investigation owner; the date is a shift minute after now.
static func set_due(model, id: int, due: int) -> String:
	var record: Dictionary=Safety.find_report(model,id)
	if record.is_empty() or not record.has("investigation"): return "Assign an investigation owner first."
	if due<=int(model.s.minute) or due>int(model.s.minute)+2880: return "Choose a date later than now and within two days."
	record.due=due
	return "Report %d is due by minute %d." % [id,due]

## The people who do the work are asked before the action is chosen.
static func consult(model, id: int, worker: int, note: String) -> String:
	var record: Dictionary=Safety.find_report(model,id)
	if record.is_empty(): return "Choose a recorded report."
	if not Safety.present(model,worker): return "Ask someone who is at work."
	if not Safety.note_ok(note): return "Write what they said in 1–160 characters."
	var list: Array=record.get("consulted",[])
	if list.size()>=8: return "Enough voices are recorded."
	if list.any(func(entry): return int(entry.worker)==worker): return "This person was already asked."
	list.append({"worker":worker,"minute":int(model.s.minute),"note":note.strip_edges()})
	record.consulted=list
	return "%s was asked." % model.s.workers[worker].name

static func overdue(model, record: Dictionary) -> bool:
	return record.has("due") and not record.has("verified") and int(model.s.minute)>int(record.due)

# ------------------------------------------------------------------ Evidence exercise (#534, #537)
## A read-only case file over actual recorded events. Current floor evidence is deliberately
## separate: a condition seen now does not prove that it existed at the incident.
## Role names identify teaching packets, not access control or a real investigator's authority.
static func detective_case(model, index: int) -> Dictionary:
	var event: Dictionary=incident(model,index)
	if event.is_empty() or int(event.minute)>int(model.s.minute): return {}
	var station: int=int(event.station)
	var cards: Array=[{"id":"incident","source":"incident_record","role":"supervisor","minute":int(event.minute),"hazard":event.hazard}]
	for report in Safety.reports(model.s):
		if int(report.station)!=station or int(report.minute)>int(model.s.minute): continue
		var id: String="report_%d" % int(report.id)
		cards.append({"id":id,"source":"worker_account","role":"worker","minute":int(report.minute),"worker":int(report.by),"note":report.note,"hazard":report.hazard})
		for attempt in range(report.get("history",[]).size()):
			var old: Dictionary=report.history[attempt]
			if old.has("restart"):
				cards.append({"id":id+"_restart_%d" % attempt,"source":"restart_record","role":"safety","minute":int(old.restart.minute)})
			if old.has("failed"):
				cards.append({"id":id+"_failed_%d" % attempt,"source":"verification_record","role":"safety","minute":int(old.failed.minute),"held":false})
		if report.has("restart"):
			cards.append({"id":id+"_restart","source":"restart_record","role":"safety","minute":int(report.restart.minute)})
		if report.has("verified"):
			cards.append({"id":id+"_verified","source":"verification_record","role":"safety","minute":int(report.verified.minute),"held":true})
	if event.has("controlled_at"):
		cards.append({"id":"control","source":"control_record","role":"supervisor","minute":int(event.controlled_at)})
	cards=cards.filter(func(card): return int(card.minute)<=int(model.s.minute))
	# Stable identifiers, not a disclosed answer order. Notes are accounts rather than established facts.
	cards.sort_custom(func(a,b): return str(a.id)<str(b.id))
	var packets: Dictionary={}
	for role in ["worker","supervisor","safety"]:
		packets[role]=cards.filter(func(card): return card.role==role)
	return {"cards":cards,"packets":packets,"current_conditions":assess_station(model,station).evidence,
		"unknowns":["causal_links","account_accuracy","historical_floor_conditions"],"pauses":["share_accounts","agree_sequence","agree_response"]}

## Evaluate chronology only. Same-minute events can appear in either order. Missing evidence,
## duplicated cards or unknown IDs cannot produce a successful chronology. Causation remains open.
static func detective_sequence(case_file: Dictionary, ordered: Array) -> Dictionary:
	var cards: Array=case_file.get("cards",[])
	if cards.is_empty(): return {"valid":false,"ordered":false}
	var by_id: Dictionary={}
	for card in cards: by_id[card.id]=int(card.minute)
	var seen: Dictionary={}
	var inversions: int=0
	var previous: int=-1
	for id in ordered:
		if not by_id.has(id) or seen.has(id): return {"valid":false,"ordered":false}
		seen[id]=true
		var minute: int=by_id[id]
		if minute<previous: inversions+=1
		previous=minute
	return {"valid":seen.size()==cards.size(),"ordered":seen.size()==cards.size() and inversions==0,
		"missing":cards.size()-seen.size(),"inversions":inversions,"unknowns":case_file.get("unknowns",[]).duplicate()}

## Compare independent team proposals without rewarding a faster restart, fewer reports or blame.
## These are teaching prompts, not authorization to resume work.
static func team_response(case_file: Dictionary, ordered: Array, proposed: Array) -> Dictionary:
	var sequence: Dictionary=detective_sequence(case_file,ordered)
	var allowed: Array=["preserve_reports","maintain_protection","consult_workers","check_conditions","verify_correction"]
	var selected: Array=[]
	for choice in proposed:
		if choice not in allowed or choice in selected: return {"valid":false}
		selected.append(choice)
	var missing: Array=allowed.filter(func(choice): return choice not in selected)
	return {"valid":sequence.valid,"chronology":sequence.ordered,"missing_safeguards":missing,
		"ready_for_facilitator":sequence.valid and sequence.ordered and missing.is_empty(),
		"restart_authorised":false,"unknowns":case_file.get("unknowns",[]).duplicate()}


# ------------------------------------------------------------------ Worker-led safety improvements (#539)

## A suggestion is tied to an actual report and a currently recorded hazard.
## A possible control is not a worker's idea until the reporter confirms it.
static func worker_idea_options(model, report_id: int, budget: int) -> Array:
	var report: Dictionary=Safety.find_report(model,report_id)
	if report.is_empty() or report.has("verified") or report.has("restart") or report.has("worker_improvement"): return []
	var rows: Array=[]
	for area in area_kinds(model,int(report.station)):
		if HAZARD_OF_KIND.get(area.kind)!=report.hazard: continue
		for option in control_challenge_options(model,int(area.id),budget):
			if not option.fitted:
				rows.append(option.merged({"area":int(area.id),"worker":int(report.by),"report":report_id}))
	return rows

## Run a bounded preview, then keep the control only when it improves observed exposure
## at comparable work. No hold is removed to make the preview succeed. The worker must
## confirm their own suggestion; management approval and the existing investigation
## are required. The existing report workflow still owns verification and restart.
static func trial_worker_idea(model, report_id: int, worker: int, approver: int, area_id: int, control: String, budget: int, minutes: int) -> Dictionary:
	var report: Dictionary=Safety.find_report(model,report_id)
	if report.is_empty() or int(report.by)!=worker or not Safety.present(model,worker):
		return {"ok":false,"reason":"reporter_confirmation_required"}
	if not Safety.has_authority(model,approver): return {"ok":false,"reason":"approval_required"}
	if not report.has("investigation") or report.has("action") or report.has("restart") or report.has("worker_improvement"):
		return {"ok":false,"reason":"open_investigation_required"}
	var allowed: bool=worker_idea_options(model,report_id,budget).any(func(row): return int(row.area)==area_id and row.control==control and row.selectable)
	if not allowed: return {"ok":false,"reason":"unavailable_idea"}
	var trial: Dictionary=run_control_challenge(model,area_id,control,budget,minutes)
	if not trial.ok: return trial
	if not trial.recognition_evidence: return {"ok":false,"reason":"insufficient_comparative_evidence","trial":trial}
	var area: Dictionary=Hazards.find_area(model,area_id)
	var spec: Dictionary=Hazards.KINDS[area.kind].controls[control]
	Hazards.apply_control(model,area_id,control)
	if control not in area.controls: return {"ok":false,"reason":"installation_unavailable","trial":trial}
	Safety.correct(model,report_id,spec.title)
	var a: Dictionary=trial.comparison.without
	var b: Dictionary=trial.comparison.with
	report.worker_improvement={"worker":worker,"approved_by":approver,"area":area_id,"control":control,
		"minute":int(model.s.minute),"cost":int(spec.cost),"minutes":minutes,
		"before":roundi(float(a.exposure)*100),"after":roundi(float(b.exposure)*100),
		"before_work":int(a.worked_minutes),"after_work":int(b.worked_minutes)}
	return {"ok":true,"trial":trial,"pending_verification":true}

## Credit belongs to the original reporter, not the approver or the verifier.
## Only verified corrections whose installed control still exists appear on the floor.
static func worker_credits(model, station: int) -> Array:
	var rows: Array=[]
	for report in Safety.reports(model.s):
		if int(report.station)!=station or not report.has("worker_improvement") or not report.has("verified"): continue
		var idea: Dictionary=report.worker_improvement
		var area: Dictionary=Hazards.find_area(model,int(idea.area))
		if area.is_empty() or int(area.station)!=station or idea.control not in area.controls: continue
		var spec: Dictionary=Hazards.KINDS[area.kind].controls[idea.control]
		if report.get("action",{}).get("text")!=spec.title: continue
		# A later attempt may use the same title, but it is not the original trial.
		if int(report.action.minute)!=int(idea.minute): continue
		if int(report.verified.minute)<int(idea.minute): continue
		rows.append({"report":int(report.id),"worker":int(idea.worker),"name":model.s.workers[int(idea.worker)].name,"control":spec.title})
	return rows

static func valid_worker_improvement(record: Dictionary, workers: int, minute: int) -> bool:
	if not record.has("worker_improvement"): return true
	var idea=record.worker_improvement
	if not idea is Dictionary or idea.size()!=11 or not record.has("investigation"): return false
	if not Units.whole(idea.get("worker"),0,workers-1) or int(idea.worker)!=int(record.by): return false
	if not Units.whole(idea.get("approved_by"),0,workers-1) or not Units.whole(idea.get("area"),1,2147483647): return false
	if not Units.whole(idea.get("minute"),int(record.minute),minute) or not Units.whole(idea.get("minutes"),1,CHALLENGE_MAX_MINUTES): return false
	var kind: String=""
	for key in HAZARD_OF_KIND:
		if HAZARD_OF_KIND[key]==record.hazard: kind=key
	if kind.is_empty() or not Hazards.KINDS[kind].controls.has(idea.get("control")): return false
	if not Units.whole(idea.get("cost"),int(Hazards.KINDS[kind].controls[idea.control].cost),int(Hazards.KINDS[kind].controls[idea.control].cost)): return false
	for key in ["before","after"]:
		if not Units.whole(idea.get(key),0,2147483647): return false
	for key in ["before_work","after_work"]:
		if not Units.whole(idea.get(key),1,int(idea.minutes)): return false
	return int(idea.before)>int(idea.after) and int(idea.before)*int(idea.after_work)>int(idea.after)*int(idea.before_work)

# ------------------------------------------------------------------ Validation

static func valid_state(state: Dictionary) -> bool:
	var workers: int=state.workers.size()
	var minute: int=int(state.minute)
	for record in state.get("safety_incidents",[]):
		if not record.has("investigation"): continue
		var inv=record.investigation
		if not inv is Dictionary or not inv.get("factors") is Array or inv.factors.is_empty() or inv.factors.size()>3: return false
		if inv.factors.any(func(f): return f not in FACTORS) or not Units.whole(inv.get("attempts"),0,100): return false
		if inv.has("action"):
			if not Safety.note_ok(inv.action) or not Units.whole(inv.get("minute"),0,minute) or not Units.whole(inv.get("check_from"),int(inv.minute)+1,int(inv.minute)+480): return false
		if inv.has("checked"):
			var done=inv.checked
			if not inv.has("action") or not done is Dictionary or done.size()!=4 or not Units.whole(done.get("by"),0,workers-1): return false
			if not Units.whole(done.get("minute"),int(inv.check_from),minute) or done.get("held")!=true or not Safety.note_ok(done.get("note")): return false
	for record in Safety.reports(state):
		if not valid_worker_improvement(record,workers,minute): return false
		if record.has("due") and not Units.whole(record.due,1,2147483647): return false
		var asked=record.get("consulted",[])
		if not asked is Array or asked.size()>8: return false
		for entry in asked:
			if not entry is Dictionary or entry.size()!=3 or not Units.whole(entry.get("worker"),0,workers-1) or not Units.whole(entry.get("minute"),0,minute) or not Safety.note_ok(entry.get("note")): return false
	return true
