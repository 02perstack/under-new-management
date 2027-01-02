extends RefCounted

const HIRE_COST=480
const Neighbours=preload("res://game/sim/neighbours.gd")
const MAX_WORKERS=6
const BREAK_TIME=12
const NEW_HIRE_WAGE=0.6
const COVERAGE_WINDOW=30
const DEVELOPMENT_TARGET=3
const ONBOARDING_SHIFTS=1
const Receipt=preload("res://game/sim/receiving.gd")
const CrewWellbeing=preload("res://game/sim/crew_wellbeing.gd")
const CrewLook=preload("res://game/sim/crew_profile.gd")
const Chances=preload("res://game/sim/chances.gd")
const Units=preload("res://game/sim/units.gd")
const CANDIDATES=[
	{"name":"Avery","skills":[0,1],"note":"Fabricator who wants to develop as a mentor"},
	{"name":"Dani","skills":[1,2],"note":"Assembler interested in quality and process design"},
	# Legacy quick hire reaches these after departures; a reviewed shortlist may select any available candidate within the same crew cap.
	{"name":"Kit","skills":[0],"note":"Steady cutter who prefers predictable work"},
	{"name":"Noor","skills":[2],"note":"Inspector keen to learn other processes"},
	{"name":"Tomas","skills":[1,2],"note":"Assembler who wants more Assembly work"},
	{"name":"Lena","skills":[0,1],"note":"Experienced maker who wants to mentor"}
]

## What a hire costs here: the base price and what the neighbourhood says about the place (#544).
static func hire_cost(model) -> int: return HIRE_COST+Neighbours.hire_change(model)

static func hire(model, candidate_index: int=-1) -> String:
	if not model.s.has("business") or model.shift_ended():
		return "Recruit during an active business shift."
	var count: int=CrewWellbeing.active_count(model.s.workers)
	if count>=MAX_WORKERS: return "The available candidates have already joined."
	var names: Array=model.s.workers.map(func(worker): return worker.name)
	var available: Array=CANDIDATES.filter(func(person): return person.name not in names)
	if available.is_empty(): return "The available candidates have already joined."
	var price: int=hire_cost(model)
	if model.s.cash<price: return "Recruitment requires $%d in cash." % price
	var cell: Array=free_cell(model)
	if cell.is_empty(): return "There is no accessible floor tile for a new hire."
	var selected: Dictionary=available[0]
	if candidate_index!=-1:
		if candidate_index<0 or candidate_index>=CANDIDATES.size() or CANDIDATES[candidate_index].name in names: return "Choose an available candidate."
		selected=CANDIDATES[candidate_index]
	var candidate: Dictionary=selected.duplicate(true)
	candidate.merge({"cell":cell,"previous":cell.duplicate(),"path":[],"job":-1,"station":-1,
		"task":"Available","remaining":0,"training":0,"train_kind":-1,"worked":0,"wage":NEW_HIRE_WAGE,
		"onboarding":{"until_shift":int(model.s.business.get("shift",1))+ONBOARDING_SHIFTS}})
	model.spend(price)
	model.s.workers.append(candidate)
	CrewLook.ensure_worker(candidate)
	var message="%s joined for $%d and earns $%d/hr." % [candidate.name,price,roundi(60.0*model.worker_wage(candidate))]
	model.log_event(message)
	return message

static func free_cell(model) -> Array:
	var entry: Vector2i=model.receiving_cell()
	var occupied: Array=[]
	for worker in model.s.workers: occupied.append(worker.cell)
	for y in range(model.site_height()-1,-1,-1):
		for x in range(model.site_width()):
			var target=Vector2i(x,y)
			if [x,y] in occupied or target==entry or target==model.dispatch_cell() or model.blocked(target): continue
			if model.path_between(entry,target).is_empty(): continue
			return [x,y]
	return []

## #1289: a qualified worker for one shift only, at a premium wage. Joins the roster with that shift's window and
## leaves when the shift closes (end_temporary). No recruitment fee; the wage is paid for the minutes in the window.
const TEMP_WAGE=0.9
const TEMP_ROLES=["operators","handlers","quality"]
const OVERTIME_PREMIUM_PERCENT=150
## #1726: with `stand_in`, a step, the person comes at once for the rest of this shift and runs that step.
static func hire_temporary(model, role: String, stand_in: int=-1) -> String:
	if not model.s.has("business") or model.shift_ended(): return "Book a temporary worker during an active business shift."
	if role not in TEMP_ROLES: return "A temporary worker covers operators, handlers or quality."
	if CrewWellbeing.active_count(model.s.workers)>=MAX_WORKERS: return "The crew is full."
	var cell: Array=free_cell(model)
	if cell.is_empty(): return "There is no accessible floor tile for a new hire."
	var shift: int=current_shift(model)+int(stand_in<0)
	var person: Dictionary={"name":"Temp %d" % model.s.workers.filter(func(worker): return worker.has("temporary")).size(),
		"skills":[stand_in] if stand_in>=0 else {"operators":[0,1],"handlers":[0],"quality":[2]}[role],"note":"Temporary cover for shift %d" % shift,
		"cell":cell,"previous":cell.duplicate(),"path":[],"job":-1,"station":-1,"task":"Available","remaining":0,"training":0,"train_kind":-1,"worked":0,
		"wage":TEMP_WAGE,"temporary":{"until_shift":shift,"role":role},"availability":[[int(model.s.minute),model.shift_limit()] if stand_in>=0 else next_shift_window(model)]}
	if role=="handlers": person.role="logistics"
	model.s.workers.append(person)
	CrewLook.ensure_worker(person)
	CrewWellbeing.ensure(model)
	model.log_f("%s joined for shift %d at $%d/hr.",[person.name,shift,roundi(TEMP_WAGE*60.0)])
	return "%s joined for shift %d at $%d/hr." % [person.name,shift,roundi(TEMP_WAGE*60.0)]

## Temporary workers leave when their shift has closed: called as each shift opens.
static func end_temporary(model) -> void:
	for index in model.s.workers.size():
		var worker: Dictionary=model.s.workers[index]
		if not worker.has("temporary") or worker.has("departed") or int(worker.temporary.until_shift)>=current_shift(model): continue
		worker.departed={"minute":int(model.s.minute),"shift":current_shift(model),"cause":"temporary cover ended"}
		worker.task="Left the company"
		worker.path=[]
		if int(model.s.business.get("lead",-1))==index: model.s.business.lead=-1
		if int(model.s.business.get("purchasing_backup",-1))==index: model.s.business.purchasing_backup=-1
		model.log_f("%s has left the company (%s). Their assignments are released.",[worker.name,worker.departed.cause])

static func overtime_cost_cents(model, plan: Dictionary) -> int:
	var cents: int=0
	for index in plan.overtime: cents+=roundi(float(plan.overtime[index])*model.worker_wage(model.s.workers[int(index)])*float(OVERTIME_PREMIUM_PERCENT))
	return cents

static func peak_row(kind: String, model, plan: Dictionary, cost_cents: int, declined: int=0) -> Dictionary:
	var overtime: int=0
	var tired: int=0
	for index in plan.overtime:
		overtime+=int(plan.overtime[index])
		if overtime_streak(model.s.workers[int(index)],current_shift(model))+1>=REPEATED_OVERTIME: tired+=1
	var short: int=0
	for row in plan.rows: short+=int(row.gap)
	return {"kind":kind,"plan":plan,"cost_cents":cost_cents,"overtime_minutes":overtime,"short_minutes":short,"declined_minutes":declined,"tired":tired}

## A peak that does not fit the roster, three ways: overtime, a temporary worker for the shift, or declining the work
## that regular hours cannot cover. Each is planned on its own copy of the model; nothing changes here.
## shortcut: overtime and the temporary worker's wage are priced here and charged on choice; the floor does not pay overtime by itself.
static func peak_options(model, demand: Dictionary) -> Dictionary:
	var base: Dictionary=labour_plan(model,demand)
	var role: String=""
	var most: int=0
	var declined: int=0
	var trimmed: Dictionary={}
	for row in base.rows:
		declined+=int(row.overtime)+int(row.gap)
		trimmed[row.role]=int(row.regular)
		if row.role in TEMP_ROLES and int(row.overtime)+int(row.gap)>most:
			most=int(row.overtime)+int(row.gap)
			role=row.role
	if declined==0: return {"error":"The next shift fits the roster without overtime."}
	var options: Array=[peak_row("overtime",model,base,overtime_cost_cents(model,base))]
	var fork=model.copy_model()
	if role.is_empty() or not hire_temporary(fork,role).contains(" joined "): options.append({"kind":"temporary","unavailable":true})
	else:
		var plan: Dictionary=labour_plan(fork,demand)
		options.append(peak_row("temporary",fork,plan,roundi(TEMP_WAGE*100.0*model.SHIFT_LENGTH)+overtime_cost_cents(fork,plan)))
	options.append(peak_row("decline",model,labour_plan(model,trimmed),0,declined))
	return {"role":role,"options":options}

## Runs the next shift on one of the three options, charging the wage cost the comparison showed.
static func choose_peak(model, demand: Dictionary, kind: String) -> String:
	var compared: Dictionary=peak_options(model,demand)
	if compared.has("error"): return str(compared.error)
	var picked: Dictionary={}
	for option in compared.options:
		if option.kind==kind: picked=option
	if picked.is_empty() or picked.get("unavailable",false): return "That option is not available."
	var message: String=""
	var cost: int=int(picked.cost_cents)
	if kind=="temporary":
		message=hire_temporary(model,compared.role)
		if not message.contains(" joined "): return message
		picked=peak_row(kind,model,labour_plan(model,demand),0)
		cost=overtime_cost_cents(model,picked.plan)
	var applied: String=apply_labour_plan(model,picked.plan)
	if not applied.begins_with("Labour plan"): return applied
	if kind=="decline": model.log_f("Declined %d minutes of peak work for shift %d.",[int(picked.declined_minutes),int(picked.plan.shift)])
	if kind=="overtime" or kind=="temporary": model.spend(cost/100.0,"labor")
	return applied

## #543: the same task-related qualification rubric for every available candidate.
## The review contains no names, portraits, demographic attributes, or inferred ability.
## IDs are local catalogue indices; this is a teaching shortlist, not a validated hiring assessment.
static func recruitment_review(model, required: Array, desirable: Array=[]) -> Dictionary:
	if required.is_empty(): return {"error":"Specify at least one required process skill."}
	var distinct: Array=[]
	for skill in required+desirable:
		if not Units.whole(skill,0,model.TYPES.size()-1) or int(skill) in distinct: return {"error":"Choose distinct valid process skills."}
		distinct.append(int(skill))
	var names: Array=model.s.workers.map(func(w): return w.name)
	var rows: Array=[]
	for index in CANDIDATES.size():
		var person: Dictionary=CANDIDATES[index]
		if person.name in names: continue
		var missing: Array=required.filter(func(skill): return int(skill) not in person.skills)
		var optional: Array=desirable.filter(func(skill): return int(skill) in person.skills)
		rows.append({"candidate":index,"required_met":missing.is_empty(),"missing":missing,"desirable_met":optional,"skills":person.skills.duplicate()})
	return {"required":required.duplicate(),"desirable":desirable.duplicate(),"rows":rows}

## Recalculate against the actual current pool; a stale choice or failed criterion never spends money.
static func hire_reviewed(model, required: Array, desirable: Array, candidate_index: int) -> String:
	var review: Dictionary=recruitment_review(model,required,desirable)
	if review.has("error"): return str(review.error)
	for row in review.rows:
		if int(row.candidate)!=candidate_index: continue
		if not row.required_met: return "Candidate does not yet meet the recorded required skills."
		return hire(model,candidate_index)
	return "Choose an available candidate."

## A bounded negotiated work-window proposal, with identical demand and real availability on each copy.
## Neither side's preference, consent nor a private reason is inferred. No live changes are made here.
static func adjustment_options(model, worker: int, requested: Array, alternative: Array, demand: Dictionary) -> Dictionary:
	if not model.s.has("business") or model.shift_ended() or worker<0 or worker>=model.s.workers.size() or model.s.workers[worker].has("departed"):
		return {"error":"Choose an active colleague during an open business shift."}
	var next: Array=next_shift_window(model)
	if demand.is_empty() or not demand.keys().all(func(role): return role in LABOUR_ROLES and Units.whole(demand[role],1,100000)): return {"error":"Choose valid next-shift work demand."}
	var baseline: Dictionary=labour_plan(model,demand)
	var rows: Array=[]
	for window in [requested,alternative]:
		if window.size()!=2 or not Units.whole(window[0],int(next[0]),int(next[1])-1) or not Units.whole(window[1],int(window[0])+1,int(next[1])): return {"error":"Choose a valid next-shift window."}
		var fork=model.copy_model()
		var count: int=fork.s.workers[worker].get("reserved_work",[]).size()
		for existing in fork.s.workers[worker].get("reserved_work",[]):
			if int(existing.start)<int(window[1]) and int(window[0])<int(existing.end): return {"error":"A proposal overlaps an existing reservation."}
		var message: String=reserve_work(fork,worker,int(window[0]),int(window[1]),"Consulted protected time")
		if fork.s.workers[worker].get("reserved_work",[]).size()!=count+1: return {"error":message}
		var plan: Dictionary=labour_plan(fork,demand)
		rows.append({"window":window.duplicate(),"plan":plan,"available":available_minutes(fork,fork.s.workers[worker],next)})
	return {"baseline":baseline,"options":rows,"worker":worker,"requested":requested.duplicate(),"alternative":alternative.duplicate()}

## Representative and colleague responses are explicit inputs from an authored exercise, not generated
## approval. A counteroffer or refusal leaves the roster untouched. This is not legal consultation advice.
static func accept_adjustment(model, worker: int, representative: int, requested: Array, alternative: Array, demand: Dictionary, choice: int, colleague_agrees: bool, representative_agrees: bool) -> Dictionary:
	if representative<0 or representative>=model.s.workers.size() or representative==worker or model.s.workers[representative].has("departed"):
		return {"ok":false,"reason":"distinct_representative_required"}
	if not colleague_agrees or not representative_agrees: return {"ok":false,"reason":"consultation_open"}
	if choice not in [0,1]: return {"ok":false,"reason":"choose_consulted_option"}
	var review: Dictionary=adjustment_options(model,worker,requested,alternative,demand)
	if review.has("error"): return {"ok":false,"reason":review.error}
	var selected: Dictionary=review.options[choice]
	if not selected.plan.within_coverage: return {"ok":false,"reason":"coverage_gap","review":review}
	var window: Array=selected.window
	var count: int=model.s.workers[worker].get("reserved_work",[]).size()
	var result: String=reserve_work(model,worker,int(window[0]),int(window[1]),"Consulted protected time")
	if model.s.workers[worker].get("reserved_work",[]).size()!=count+1: return {"ok":false,"reason":result}
	model.log_f("Consulted protected time for %s with representative %s.",[model.s.workers[worker].name,model.s.workers[representative].name])
	return {"ok":true,"window":window,"review":review}

static func start_break(model, index: int) -> String:
	if not model.s.has("business") or model.shift_ended(): return "Schedule breaks during an active business shift."
	if index<0 or index>=model.s.workers.size(): return "Choose a worker."
	var worker: Dictionary=model.s.workers[index]
	if worker.job>=0 or worker.task in ["Dock duty","Inbound dock duty","Equipment duty"] or worker.training>0 or worker.get("break_until",0)>model.s.minute or not model.within_worker_calendar(worker):
		return "Choose an available worker."
	worker.break_until=model.s.minute+BREAK_TIME
	var message="%s is taking a %dm paid break." % [worker.name,BREAK_TIME]
	model.log_event(message)
	return message

static func status(model, worker: Dictionary) -> String:
	if worker.has("departed"): return "Left the company"
	if model.window_active(worker.get("personal_leave",[])): return "Away · approved time off"
	if model.worker_incident_active(worker): return "Away after an incident"
	if int(worker.get("shift_change_until",0))>model.s.minute: return "Changing for shift · %dm left" % (int(worker.shift_change_until)-model.s.minute)
	if not model.roster_window_active(worker): return "Off shift"
	if model.calendar_break_active(worker): return "Scheduled %s break" % model.calendar_break_type(worker)
	var remaining: int=worker.get("break_until",0)-model.s.minute
	return "Break · %dm left" % remaining if remaining>0 else worker.task

static func qualified_coverage(model, kind: int, horizon: int=COVERAGE_WINDOW) -> Dictionary:
	var first: int=model.s.minute
	var last: int=first+horizon
	if model.mode() in ["campaign","workplace"] and not model.s.get("casual_factory",false):
		last=mini(last,model.shift_limit())
	var crew: Array=model.s.workers.filter(func(worker): return kind in worker.skills)
	var gap: int=-1
	for minute in range(first,last+1):
		if not crew.any(func(worker): return expected_for_shift(model,worker,first,minute)):
			gap=minute
			break
	return {"qualified":crew.size(),"gap":gap,"last":last}

static func expected_for_shift(model, worker: Dictionary, start: int, minute: int) -> bool:
	if start+int(worker.training)>minute or worker.get("break_until",0)>minute or worker.get("trial_absence_until",0)>minute:
		return false
	return model.within_worker_calendar(worker,minute)

static func hourly_wages(model) -> float:
	return 60.0*model.wage_per_minute()

static func start_development_goal(model,index: int,kind: int) -> String:
	if index<0 or index>=model.s.workers.size() or kind<0 or kind>=model.TYPES.size():
		return "Choose a worker and a qualified process."
	if model.shift_ended(): return "Set development goals during an active shift."
	var worker: Dictionary=model.s.workers[index]
	if worker.has("departed"): return "%s has left the company." % worker.name
	if kind not in worker.skills: return "Use supervised practice to qualify this worker first."
	var goals: Array=worker.get_or_add("development_goals",[])
	if not goals.is_empty() and not goals.back().has("reviewed_at"):
		return "Review the existing goal before starting another."
	if goals.size()>=12: return "This worker's development record is full."
	goals.append({"kind":kind,"started_at":model.s.minute,"evidence":[]})
	var message: String="%s set a goal to finish %d %s operations." % [worker.name,DEVELOPMENT_TARGET,model.TYPES[kind]]
	model.log_event(message)
	return message

static func record_development_operation(model,worker: Dictionary,job: Dictionary,kind: int) -> void:
	var goals: Array=worker.get("development_goals",[])
	if goals.is_empty(): return
	var goal: Dictionary=goals.back()
	if goal.kind!=kind or goal.evidence.size()>=DEVELOPMENT_TARGET: return
	goal.evidence.append({"order":job.id,"minute":model.s.minute})
	if goal.evidence.size()==DEVELOPMENT_TARGET:
		model.log_event("%s completed the %s development goal. Follow-up is ready." % [worker.name,model.TYPES[kind]])

static func review_development_goal(model,index: int,note: String) -> String:
	if index<0 or index>=model.s.workers.size(): return "Choose a worker."
	var worker: Dictionary=model.s.workers[index]
	var goals: Array=worker.get("development_goals",[])
	if goals.is_empty() or goals.back().has("reviewed_at"): return "No development goal awaits review."
	var goal: Dictionary=goals.back()
	if goal.evidence.size()<DEVELOPMENT_TARGET: return "Finish the goal before reviewing it."
	var text: String=note.strip_edges()
	if text.is_empty() or text.length()>160: return "Record a follow-up from 1 to 160 characters."
	goal.reviewed_at=model.s.minute
	goal.note=text
	var message: String="%s's development follow-up was recorded." % worker.name
	model.log_event(message)
	return message

static func development_summary(model,worker: Dictionary) -> String:
	var goals: Array=worker.get("development_goals",[])
	if goals.is_empty(): return "No development goal set."
	var goal: Dictionary=goals.back()
	var summary: String="Development · %s · %d/%d operations" % [model.TYPES[goal.kind],goal.evidence.size(),DEVELOPMENT_TARGET]
	if goal.has("reviewed_at"):
		return "%s\nFollow-up at %dm · %s" % [summary,goal.reviewed_at,goal.note]
	return summary+" · Follow-up ready" if goal.evidence.size()==DEVELOPMENT_TARGET else summary

static func valid_development(worker: Dictionary,state: Dictionary) -> bool:
	var goals=worker.get("development_goals",[])
	if not goals is Array or goals.size()>12: return false
	var previous: int=0
	for index in goals.size():
		var goal=goals[index]
		if not goal is Dictionary or not Units.whole(goal.get("kind"),0,2): return false
		if not worker.skills.any(func(kind): return int(kind)==int(goal.kind)): return false
		if not Units.whole(goal.get("started_at"),previous,int(state.minute)): return false
		if not goal.get("evidence") is Array or goal.evidence.size()>DEVELOPMENT_TARGET: return false
		previous=int(goal.started_at)
		for record in goal.evidence:
			if not record is Dictionary or not Units.whole(record.get("order"),0,state.jobs.size()-1): return false
			if not Units.whole(record.get("minute"),previous,int(state.minute)): return false
			previous=int(record.minute)
		if goal.has("reviewed_at"):
			if goal.evidence.size()!=DEVELOPMENT_TARGET or not Units.whole(goal.reviewed_at,previous,int(state.minute)): return false
			if not goal.get("note") is String or goal.note.strip_edges().is_empty() or goal.note.length()>160: return false
			previous=int(goal.reviewed_at)
		elif index!=goals.size()-1 or goal.has("note"): return false
	return true

static func observations(model) -> Array[String]:
	var notes: Array[String]=[]
	var queues: Dictionary={}
	var shortages: int=0
	for order in model.s.jobs:
		if order.status=="Waiting":
			var kind: int=order.stage
			queues[kind]=int(queues.get(kind,0))+1
		if order.status=="Backlog" and not model.material_ready(order): shortages+=1
	for kind in queues:
		notes.append("Ren: %d batches are queued for %s. Check machine and skill availability before releasing more work." % [queues[kind],model.TYPES[kind]])
	if shortages>0:
		notes.append("Mara: %d orders are waiting for materials. Check stock and delivery dates." % shortages)
	if model.quality_metrics().first_checks>model.quality_metrics().first_passes:
		notes.append("Sam: first-pass checks have failed. Look at the affected order's setup history before choosing a countermeasure.")
	notes.append_array(CrewWellbeing.observations(model))
	if notes.is_empty(): notes.append("Jules: no material shortages, queues or failed checks to flag right now.")
	return notes

static func evidence_orders(model, worker: Dictionary) -> Array:
	return model.s.jobs.filter(func(job):
		if job.status=="Delivered": return false
		if job.get("reworked",false) and 2 in worker.skills: return true
		if job.status=="Waiting" and job.stage in worker.skills: return true
		return job.status=="Backlog" and 0 in worker.skills and not model.material_ready(job)
	)

# ---------------------------------------------------------------- (ACC-252 PX-042, ACC-253 MF-037, ACC-254 PX-049)
## MF-037 labour planning across operators, handlers, quality, maintenance and supervisors with
## onboarding, restricted duties, fatigue and repeated overtime; PX-042 next-shift qualified coverage
## gaps with eligible replacements; PX-049 floor walks tied to the operation at a station.

const LABOUR_ROLES=["operators","handlers","quality","maintenance","supervisors"]
const OVERTIME_LIMIT=120
const REPEATED_OVERTIME=2
const OVERTIME_FATIGUE=150
const OVERTIME_MORALE=4
const ONBOARDING_PERCENT=50
const TIRED_PERCENT=80
const MAX_OVERTIME_LOG=8
const MAX_RESERVED=16
const MAX_WALKS=20
const MAX_GAPS=8

static func current_shift(model) -> int:
	return int(model.s.get("business",{}).get("shift",1))

static func overtime_minutes(worker: Dictionary, shift: int) -> int:
	var total: int=0
	for entry in worker.get("overtime_log",[]):
		if int(entry.shift)==shift: total+=int(entry.minutes)
	return total

## Consecutive shifts with overtime, ending at the given shift.
static func overtime_streak(worker: Dictionary, shift: int) -> int:
	var streak: int=0
	while shift-streak>=1 and overtime_minutes(worker,shift-streak)>0: streak+=1
	return streak

static func restriction_active(model, worker: Dictionary) -> bool:
	var rule=worker.get("restricted_duties",{})
	return rule is Dictionary and not rule.is_empty() and int(rule.until_shift)>=current_shift(model)

static func restricted(model, worker: Dictionary, role: String) -> bool:
	return restriction_active(model,worker) and role in worker.restricted_duties.roles

static func onboarding(model, worker: Dictionary) -> bool:
	return worker.has("onboarding") and int(worker.onboarding.until_shift)>=current_shift(model)

static func approve_overtime(model, index: int, minutes: int, for_shift: int=-1) -> String:
	if index<0 or index>=model.s.workers.size(): return "Choose a worker."
	var worker: Dictionary=model.s.workers[index]
	var shift: int=current_shift(model) if for_shift<1 else for_shift
	if worker.has("departed"): return "%s has left the company." % worker.name
	if onboarding(model,worker): return "%s is onboarding and cannot work overtime." % worker.name
	if minutes<1 or overtime_minutes(worker,shift)+minutes>OVERTIME_LIMIT:
		return "Overtime is limited to %dm per person per shift." % OVERTIME_LIMIT
	var entries: Array=worker.get("overtime_log",[])
	entries.append({"shift":shift,"minutes":minutes})
	if entries.size()>MAX_OVERTIME_LOG: entries=entries.slice(entries.size()-MAX_OVERTIME_LOG)
	worker.overtime_log=entries
	Chances.mark(model,worker,"overtime")
	var message: String="%s: %dm overtime approved for shift %d." % [worker.name,minutes,shift]
	model.log_event(message)
	return message

static func set_restricted(model, index: int, roles: Array, shifts: int, reason: String) -> String:
	if index<0 or index>=model.s.workers.size(): return "Choose a worker."
	if roles.is_empty() or not roles.all(func(role): return role in LABOUR_ROLES): return "Restricted duties name operators, handlers, quality, maintenance or supervisors."
	if shifts<1 or shifts>10 or reason.strip_edges().is_empty() or reason.length()>60: return "Restrict duties for 1 to 10 shifts with a reason of up to 60 characters."
	var worker: Dictionary=model.s.workers[index]
	worker.restricted_duties={"roles":roles.duplicate(),"until_shift":current_shift(model)+shifts-1,"reason":reason.strip_edges()}
	var message: String="%s is on restricted duties (%s) until shift %d: %s." % [worker.name,", ".join(roles),int(worker.restricted_duties.until_shift),worker.restricted_duties.reason]
	model.log_event(message)
	return message

static func reserve_work(model, index: int, start: int, end: int, reason: String) -> String:
	if index<0 or index>=model.s.workers.size(): return "Choose a worker."
	if start<int(model.s.minute) or end<=start or reason.strip_edges().is_empty() or reason.length()>60: return "Reserve a future window with a reason of up to 60 characters."
	var worker: Dictionary=model.s.workers[index]
	var reserved: Array=worker.get("reserved_work",[])
	if reserved.size()>=MAX_RESERVED: return "%s already has %d reserved windows." % [worker.name,MAX_RESERVED]
	reserved.append({"start":start,"end":end,"reason":reason.strip_edges()})
	worker.reserved_work=reserved
	return "%s reserved %dm–%dm for %s." % [worker.name,start,end,reason.strip_edges()]

static func reserved_at(worker: Dictionary, minute: int) -> String:
	for entry in worker.get("reserved_work",[]):
		if int(entry.start)<=minute and minute<int(entry.end): return str(entry.reason)
	var window=worker.get("sign_off_window",{})
	if window is Dictionary and not window.is_empty() and int(window.start)<=minute and minute<int(window.end): return "sign-off window"
	return ""

## An assessor's time inside a learner's booked sign-off window is reserved too.
static func assessing_at(model, worker: Dictionary, minute: int) -> bool:
	var index: int=model.s.workers.find(worker)
	for other in model.s.workers:
		var window=other.get("sign_off_window",{})
		if window is Dictionary and not window.is_empty() and int(window.assessor)==index and int(window.start)<=minute and minute<int(window.end): return true
	return false

## Why a worker cannot work at a minute ("" when they can).
static func absence_reason(model, worker: Dictionary, minute: int) -> String:
	if worker.has("departed"): return "left the company"
	if model.window_active(worker.get("personal_leave",[]),minute): return "approved time off"
	if model.window_active(worker.get("incident_absences",[]),minute): return "planned absence"
	if not model.roster_window_active(worker,minute): return "off roster"
	if model.calendar_break_active(worker,minute): return "scheduled break"
	if int(model.s.minute)+int(worker.training)>minute: return "training"
	var reserved: String=reserved_at(worker,minute)
	if reserved.is_empty() and assessing_at(model,worker,minute): reserved="sign-off window"
	if not reserved.is_empty(): return "reserved: "+reserved
	if not model.within_worker_calendar(worker,minute): return "unavailable"
	return ""

static func next_shift_window(model) -> Array:
	var start: int=model.shift_limit() if model.s.has("business") else int(model.s.minute)
	return [start,start+model.SHIFT_LENGTH]

static func covers(model, index: int, role: String) -> bool:
	var worker: Dictionary=model.s.workers[index]
	if worker.has("departed") or restricted(model,worker,role): return false
	if onboarding(model,worker) and role in ["handlers","supervisors","maintenance"]: return false
	match role:
		"operators": return worker.skills.any(func(kind): return int(kind)!=2)
		"handlers": return worker.get("role","")=="logistics" or "forklift" in worker.get("licences",[])
		"quality": return 2 in worker.skills or worker.get("role","")=="quality"
		"maintenance": return worker.get("role","")=="maintenance"
		"supervisors":
			if int(model.s.get("business",{}).get("lead",-1))==index: return true
			var roles: Dictionary=model.s.get("delegation",{}).get("roles",{})
			return ["floor","gm"].any(func(key): return roles.has(key) and int(roles[key].holder)==index)
	return false

static func available_minutes(model, worker: Dictionary, window: Array) -> int:
	var minutes: int=0
	for minute in range(int(window[0]),int(window[1])):
		if absence_reason(model,worker,minute).is_empty(): minutes+=1
	return minutes

## A labour plan for the next shift. demand: {role: minutes}. Maximum coverage (max-flow) from
## regular hours (onboarding counts at 50%, tired people at 80%), then from overtime within the limit.
static func labour_plan(model, demand: Dictionary) -> Dictionary:
	var window: Array=next_shift_window(model)
	var next_shift: int=current_shift(model)+1
	var capacity: Dictionary={}
	var overtime_room: Dictionary={}
	for index in model.s.workers.size():
		var worker: Dictionary=model.s.workers[index]
		if worker.has("departed"): continue
		var minutes: int=available_minutes(model,worker,window)
		var new_starter: bool=worker.has("onboarding") and int(worker.onboarding.until_shift)>=next_shift
		if new_starter: minutes=minutes*ONBOARDING_PERCENT/100
		if int(worker.get("wellbeing",{}).get("fatigue",0))>=CrewWellbeing.TIRED: minutes=minutes*TIRED_PERCENT/100
		capacity[index]=minutes
		overtime_room[index]=0 if new_starter else maxi(0,OVERTIME_LIMIT-overtime_minutes(worker,next_shift))
	var roles: Array=LABOUR_ROLES.filter(func(role): return int(demand.get(role,0))>0)
	var qualified: Dictionary={}
	for role in roles:
		qualified[role]=capacity.keys().filter(func(index): return covers(model,index,role))
	roles.sort_custom(func(a,b): return qualified[a].size()<qualified[b].size())
	# Max-flow over worker minutes: regular hours first, then the same flow widened by overtime room,
	# so regular cover stays maximal and overtime only fills what no rearrangement of hours can.
	var flow: Dictionary={}
	var left: Dictionary={}
	for role in roles:
		flow[role]={}
		left[role]=int(demand[role])
	var room: Dictionary=capacity.duplicate()
	augment_labour(roles,qualified,flow,left,room)
	for index in room: room[index]=int(room[index])+int(overtime_room[index])
	augment_labour(roles,qualified,flow,left,room)
	var regular_left: Dictionary=capacity.duplicate()
	var rows: Array=[]
	var assignments: Array=[]
	var planned_overtime: Dictionary={}
	for role in roles:
		var row: Dictionary={"role":role,"needed":int(demand[role]),"regular":0,"overtime":0,"gap":int(left[role]),"qualified":qualified[role].map(func(index): return str(model.s.workers[index].name))}
		var extra: Array=[]
		for index in qualified[role]:
			var used: int=int(flow[role].get(index,0))
			var take: int=mini(used,int(regular_left[index]))
			regular_left[index]=int(regular_left[index])-take
			if take>0:
				row.regular+=take
				assignments.append({"worker":index,"name":model.s.workers[index].name,"role":role,"minutes":take,"overtime":false})
			if used>take: extra.append([index,used-take])
		for pair in extra:
			row.overtime+=pair[1]
			planned_overtime[pair[0]]=int(planned_overtime.get(pair[0],0))+pair[1]
			assignments.append({"worker":pair[0],"name":model.s.workers[pair[0]].name,"role":role,"minutes":pair[1],"overtime":true})
		rows.append(row)
	var consequences: Array=[]
	for index in planned_overtime:
		var worker: Dictionary=model.s.workers[index]
		var streak: int=overtime_streak(worker,current_shift(model))+1
		if streak>=REPEATED_OVERTIME:
			consequences.append("%s: overtime for %d shifts running. The shift after starts %d%% more tired and morale falls %d." % [worker.name,streak,OVERTIME_FATIGUE/10,OVERTIME_MORALE])
	for row in rows:
		if row.qualified.size()<=1:
			consequences.append("Training gap: %s covers %s alone. An absence next shift leaves it uncovered." % [row.qualified[0] if not row.qualified.is_empty() else "nobody",row.role])
		if row.gap>0: consequences.append("%s are %dm short next shift." % [row.role.capitalize(),row.gap])
	for index in capacity:
		var worker: Dictionary=model.s.workers[index]
		if worker.has("onboarding") and int(worker.onboarding.until_shift)>=next_shift:
			consequences.append("%s is onboarding: counted at %d%% and kept off handling, maintenance and supervision." % [worker.name,ONBOARDING_PERCENT])
		if restriction_active(model,worker): consequences.append("%s is on restricted duties: no %s." % [worker.name,", ".join(worker.restricted_duties.roles)])
	return {"window":window,"shift":next_shift,"rows":rows,"assignments":assignments,"overtime":planned_overtime,
		"within_coverage":rows.all(func(row): return row.gap==0),"consequences":consequences}

## Edmonds-Karp augmenting paths from roles (left: unmet minutes) to workers (room: free minutes).
## flow[role][worker] is updated in place; BFS order follows roles and worker ids, so ties are stable.
static func augment_labour(roles: Array, qualified: Dictionary, flow: Dictionary, left: Dictionary, room: Dictionary) -> void:
	while true:
		var parent: Dictionary={}
		var queue: Array=[]
		for role in roles:
			if int(left[role])>0:
				parent[role]=null
				queue.append(role)
		var end: int=-1
		var at: int=0
		while at<queue.size() and end<0:
			var node=queue[at]
			at+=1
			if node is String:
				for index in qualified[node]:
					if parent.has(index): continue
					parent[index]=node
					if int(room[index])>0:
						end=index
						break
					queue.append(index)
			else:
				for role in roles:
					if not parent.has(role) and int(flow[role].get(node,0))>0:
						parent[role]=node
						queue.append(role)
		if end<0: return
		var amount: int=int(room[end])
		var worker: int=end
		while true:
			var role: String=parent[worker]
			if parent[role]==null:
				amount=mini(amount,int(left[role]))
				break
			worker=parent[role]
			amount=mini(amount,int(flow[role][worker]))
		room[end]=int(room[end])-amount
		worker=end
		while true:
			var role: String=parent[worker]
			flow[role][worker]=int(flow[role].get(worker,0))+amount
			if parent[role]==null:
				left[role]=int(left[role])-amount
				break
			worker=parent[role]
			flow[role][worker]=int(flow[role][worker])-amount

## Commit a plan's overtime to the next shift.
static func apply_labour_plan(model, plan: Dictionary) -> String:
	if not plan.get("within_coverage",false): return "The plan leaves a coverage gap. Change the demand or the crew first."
	var lines: Array=[]
	# Check every booking against current state first so a stale plan books nothing.
	var trial=model.copy_model()
	for index in plan.overtime:
		var result: String=approve_overtime(trial,int(index),int(plan.overtime[index]),int(plan.shift))
		if not result.contains(" approved"): return "The plan is out of date: %s Make a new plan." % result
	for index in plan.overtime:
		lines.append(approve_overtime(model,int(index),int(plan.overtime[index]),int(plan.shift)))
	if lines.is_empty(): return "Labour plan for shift %d applied with no overtime." % int(plan.shift)
	return "Labour plan for shift %d applied: %s" % [int(plan.shift)," ".join(lines)]

## #1302: one unsaved labour plan draft {demand, minute, stamp}, kept in the save. The stamp is each person's available minutes
## next shift when it was made; a different stamp now means the facts underneath changed and the draft is stale.
const DRAFT_KEY="labour_draft"

static func availability_stamp(model) -> String:
	var window: Array=next_shift_window(model)
	return "|".join(model.s.workers.filter(func(worker): return not worker.has("departed")).map(func(worker): return "%s:%d" % [worker.name,available_minutes(model,worker,window)]))

static func keep_draft(model, demand: int) -> void:
	model.s[DRAFT_KEY]={"demand":demand,"minute":int(model.s.minute),"stamp":availability_stamp(model)}

## {} when there is no draft, else the draft with `stale`.
static func draft(model) -> Dictionary:
	var held: Dictionary=model.s.get(DRAFT_KEY,{})
	if held.is_empty(): return {}
	var shown: Dictionary=held.duplicate()
	shown.stale=held.stamp!=availability_stamp(model)
	return shown

static func discard_draft(model) -> void:
	model.s.erase(DRAFT_KEY)

## Applies the plan only while the draft's facts still hold; a stale draft books nothing and stays to be reviewed.
static func apply_draft(model, plan: Dictionary) -> String:
	var held: Dictionary=draft(model)
	if not held.is_empty() and held.stale: return "The draft is stale: availability changed since it was made. Review the plan and keep it again."
	var said: String=apply_labour_plan(model,plan)
	if said.begins_with("Labour plan for shift"): discard_draft(model)
	return said

static func valid_draft(state: Dictionary) -> bool:
	if not state.has(DRAFT_KEY): return true
	var held=state[DRAFT_KEY]
	return held is Dictionary and held.size()==3 and Units.whole(held.get("demand"),0,1) and Units.whole(held.get("minute"),0,int(state.minute)) and held.get("stamp") is String and held.stamp.length()<=2000

## Called from crew_wellbeing.gd:open_shift: overtime for REPEATED_OVERTIME shifts running ends in
## a tired start and lower morale on the new shift.
static func open_shift_overtime(model) -> void:
	var previous: int=current_shift(model)-1
	if previous<1: return
	for worker in model.s.workers:
		if worker.has("departed") or not worker.has("wellbeing"): continue
		var streak: int=overtime_streak(worker,previous)
		if streak<REPEATED_OVERTIME: continue
		var record: Dictionary=worker.wellbeing
		record.fatigue=mini(CrewWellbeing.FATIGUE_MAX,int(record.fatigue)+OVERTIME_FATIGUE)
		record.morale=maxi(0,int(record.morale)-OVERTIME_MORALE)
		model.log_event("%s starts shift %d tired after %d shifts of overtime (fatigue %d%%, morale %d)." % [worker.name,current_shift(model),streak,int(record.fatigue)/10,int(record.morale)])

## PX-042: qualified coverage gaps across the next shift, with the time of each gap, its causes and
## the people who could close it (reserved, in a sign-off window, training or off roster).
static func next_shift_coverage(model) -> Array:
	var window: Array=next_shift_window(model)
	var gaps: Array=[]
	for kind in model.workplace_stages():
		var crew: Array=[]
		for index in model.s.workers.size():
			if kind in model.s.workers[index].skills and not model.s.workers[index].has("departed"): crew.append(index)
		var open: Dictionary={}
		var count: int=0
		for minute in range(int(window[0]),int(window[1])+1):
			var covered: bool=minute<int(window[1]) and crew.any(func(index): return absence_reason(model,model.s.workers[index],minute).is_empty())
			if not covered and open.is_empty() and minute<int(window[1]):
				open=gap_record(model,int(kind),crew,minute)
			elif (covered or minute==int(window[1])) and not open.is_empty():
				open.end=minute
				gaps.append(open)
				count+=1
				open={}
				if count>=MAX_GAPS: break
	return gaps

static func gap_record(model, kind: int, crew: Array, minute: int) -> Dictionary:
	var causes: Array=[]
	var eligible: Array=[]
	for index in crew:
		var worker: Dictionary=model.s.workers[index]
		var why: String=absence_reason(model,worker,minute)
		causes.append("%s: %s" % [worker.name,why])
		if why.begins_with("reserved"): eligible.append({"name":worker.name,"action":"release "+why.trim_prefix("reserved: ")})
		elif why in ["training","scheduled break"]: eligible.append({"name":worker.name,"action":"move the "+why})
		elif why=="off roster" and not onboarding(model,worker): eligible.append({"name":worker.name,"action":"call in on overtime"})
	for index in model.s.workers.size():
		var worker: Dictionary=model.s.workers[index]
		var practice=worker.get("practice",{})
		if practice is Dictionary and int(practice.get("kind",-1))==kind and absence_reason(model,worker,minute).is_empty():
			eligible.append({"name":worker.name,"action":"sign off %s first" % model.TYPES[kind]})
	return {"kind":kind,"stage":model.TYPES[kind],"start":minute,"end":minute,"causes":causes,"eligible":eligible}

static func coverage_lines(model) -> Array:
	var lines: Array=[]
	for gap in next_shift_coverage(model):
		var names: Array=gap.eligible.map(func(entry): return "%s (%s)" % [entry.name,entry.action])
		lines.append("%s uncovered %dm–%dm (%s). Eligible: %s." % [gap.stage,int(gap.start),int(gap.end),
			"; ".join(gap.causes) if not gap.causes.is_empty() else "nobody qualified",", ".join(names) if not names.is_empty() else "none"])
	return lines

## PX-049: a floor walk at a station returns what is happening there now: an observation, the
## operator's explanation of the current batch and any crew concern, each tied to the order or
## machine and the operating choice it informs. Talking to the operator once a shift lifts morale by 1.
static func floor_walk(model, station_index: int) -> Dictionary:
	if station_index<0 or station_index>=model.s.stations.size(): return {"findings":[],"text":"Choose a machine to walk to.","spoke_with":false}
	var station: Dictionary=model.s.stations[station_index]
	var name: String=model.station_name(station)
	var findings: Array=[]
	var operator: int=int(station.busy)
	if operator>=0 and int(model.s.workers[operator].job)>=0:
		var worker: Dictionary=model.s.workers[operator]
		var job: Dictionary=model.s.jobs[int(worker.job)]
		findings.append({"kind":"explanation","order":int(job.id),"choice":"keep or re-sequence this batch",
			"text":"%s at %s: order %02d %s · %s · %dm left." % [worker.name,name,int(job.id)+1,job.name,str(worker.task).to_lower(),int(worker.remaining)]})
		if int(job.due)<int(model.s.minute)+int(worker.remaining):
			findings.append({"kind":"observation","order":int(job.id),"choice":"expedite or warn the customer",
				"text":"Order %02d is due at minute %d and will finish late at this station." % [int(job.id)+1,int(job.due)]})
		var fatigue: int=int(worker.get("wellbeing",{}).get("fatigue",0))
		if fatigue>=CrewWellbeing.TIRED:
			findings.append({"kind":"concern","order":int(job.id),"choice":"schedule a break after this batch",
				"text":"%s: I'm tired (fatigue %d%%) and this batch is running slower. A break after it would help." % [worker.name,fatigue/10]})
	if station.get("broken",false):
		findings.append({"kind":"observation","order":-1,"choice":"repair or re-route the work","text":"%s is down and needs a repair before it can run." % name})
	elif int(station.get("wear",0))>=model.SERVICE_INTERVAL:
		findings.append({"kind":"observation","order":-1,"choice":"schedule service","text":"%s wear is %d; failures start at %d. Plan a service." % [name,int(station.get("wear",0)),model.FAILURE_WEAR]})
	if operator<0:
		var waiting: Array=model.s.jobs.filter(func(job): return job.status=="Waiting" and int(job.stage)==int(station.kind))
		if not waiting.is_empty():
			findings.append({"kind":"explanation","order":int(waiting[0].id),"choice":"assign cover or release work",
				"text":"%d batch(es) wait at %s. Order %02d: %s" % [waiting.size(),name,int(waiting[0].id)+1,model.reason(waiting[0])]})
	if findings.is_empty():
		findings.append({"kind":"observation","order":-1,"choice":"none","text":"%s is running normally right now." % name})
	var walks: Array=model.s.get("floor_walks",[])
	var shift: int=current_shift(model)
	if walks.size()>=MAX_WALKS:
		var removable: int=-1
		for index in walks.size():
			if walks[index].get("follow_up",{}).get("status","closed")=="closed":
				removable=index
				break
		if removable<0:
			return {"findings":findings,"text":"Review an open follow-up before recording another visit.","spoke_with":false,"record_index":-1}
		walks.remove_at(removable)
	var spoke: bool=operator>=0 and not walks.any(func(walk): return int(walk.worker)==operator and int(walk.shift)==shift)
	if spoke and model.s.workers[operator].has("wellbeing"):
		var record: Dictionary=model.s.workers[operator].wellbeing
		record.morale=mini(100,int(record.morale)+1)
	walks.append({"minute":int(model.s.minute),"shift":shift,"station":station_index,"worker":operator,"order":int(findings[0].order),
		"kind":findings[0].kind,"text":findings[0].text,"findings":findings.duplicate(true)})
	if walks.size()>MAX_WALKS: walks=walks.slice(walks.size()-MAX_WALKS)
	model.s.floor_walks=walks
	return {"findings":findings,"text":"\n".join(findings.map(func(entry): return entry.text)),"spoke_with":spoke,"record_index":walks.size()-1}

static func valid_labour(worker: Dictionary, _state: Dictionary) -> bool:
	if worker.has("overtime_log"):
		var entries=worker.overtime_log
		if not entries is Array or entries.size()>MAX_OVERTIME_LOG: return false
		for entry in entries:
			if not entry is Dictionary or not Units.whole(entry.get("shift"),1,2147483647) or not Units.whole(entry.get("minutes"),1,OVERTIME_LIMIT): return false
	if worker.has("onboarding") and (not worker.onboarding is Dictionary or not Units.whole(worker.onboarding.get("until_shift"),1,2147483647)): return false
	if worker.has("restricted_duties"):
		var rule=worker.restricted_duties
		if not rule is Dictionary or not rule.get("roles") is Array or rule.roles.is_empty() or rule.roles.size()>LABOUR_ROLES.size(): return false
		if not rule.roles.all(func(role): return role is String and role in LABOUR_ROLES) or not Units.whole(rule.get("until_shift"),1,2147483647): return false
		if not rule.get("reason") is String or rule.reason.strip_edges().is_empty() or rule.reason.length()>60: return false
	if worker.has("reserved_work"):
		var reserved=worker.reserved_work
		if not reserved is Array or reserved.size()>MAX_RESERVED: return false
		for entry in reserved:
			if not entry is Dictionary or not Units.whole(entry.get("start"),0,2147483647) or not Units.whole(entry.get("end"),int(entry.get("start",0))+1,2147483647): return false
			if not entry.get("reason") is String or entry.reason.strip_edges().is_empty() or entry.reason.length()>60: return false
	return true

static func valid_walks(state: Dictionary) -> bool:
	if not state.has("floor_walks"): return true
	var walks=state.floor_walks
	if not walks is Array or walks.size()>MAX_WALKS: return false
	for walk in walks:
		if not walk is Dictionary or not Units.whole(walk.get("minute"),0,int(state.minute)) or not Units.whole(walk.get("shift"),1,2147483647): return false
		if not Units.whole(walk.get("station"),0,state.stations.size()-1) or not Units.whole(walk.get("worker"),-1,state.workers.size()-1): return false
		if not Units.whole(walk.get("order"),-1,state.jobs.size()-1) or walk.get("kind") not in ["observation","explanation","concern"]: return false
		if not walk.get("text") is String or walk.text.length()>400: return false
		if walk.has("findings"):
			if not walk.findings is Array or walk.findings.size()>8: return false
			for finding in walk.findings:
				if not finding is Dictionary or finding.get("kind") not in ["observation","explanation","concern"]: return false
				if not Units.whole(finding.get("order"),-1,state.jobs.size()-1): return false
				for key in ["text","choice"]:
					if not finding.get(key) is String or finding[key].length()>400: return false
		if walk.has("follow_up") and not valid_walk_follow_up(walk.follow_up,state): return false
	return true

## True while a visit to this machine has a follow-up nobody has closed.
static func open_follow_up_at(state: Dictionary, station: int) -> bool:
	return state.get("floor_walks",[]).any(func(walk): return int(walk.station)==station and walk.get("follow_up",{}).get("status","closed")!="closed")

## The last crew member leaves this floor's list: visits keep what was seen but no longer name them.
## A follow-up they closed goes with them; an open one stays, and open_site refuses until it is closed.
static func drop_walk_worker(state: Dictionary, index: int) -> void:
	for walk in state.get("floor_walks",[]):
		if int(walk.worker)==index: walk.worker=-1
		if walk.has("follow_up") and int(walk.follow_up.owner)==index and walk.follow_up.status=="closed": walk.erase("follow_up")

## An accountable response stays beside the original observation; review is not acceptance proof.
static func assign_walk_follow_up(model, index: int, owner: int, action: String, delay: int) -> String:
	var walks: Array=model.s.get("floor_walks",[])
	if index<0 or index>=walks.size(): return "Choose a recorded floor observation."
	if owner<0 or owner>=model.s.workers.size() or model.s.workers[owner].has("departed"): return "Choose a current crew member to own the follow-up."
	action=action.strip_edges()
	if action.is_empty() or action.length()>160: return "Describe the action in 1-160 characters."
	if delay<1 or delay>220: return "Choose a review delay from 1 to 220 simulated minutes."
	if walks[index].has("follow_up"): return "This observation already has a follow-up."
	walks[index].follow_up={"owner":owner,"action":action,"due_shift":current_shift(model),"due_minute":int(model.s.minute)+delay,"status":"open","reviews":[]}
	return "Follow-up recorded. The original observation is retained."

static func review_walk_follow_up(model, index: int, evidence: String, complete: bool) -> String:
	var walks: Array=model.s.get("floor_walks",[])
	if index<0 or index>=walks.size() or not walks[index].has("follow_up"): return "Choose an observation with a follow-up."
	var follow: Dictionary=walks[index].follow_up
	if follow.status=="closed": return "This follow-up is already closed."
	if current_shift(model)<int(follow.due_shift) or (current_shift(model)==int(follow.due_shift) and int(model.s.minute)<int(follow.due_minute)):
		return "Advance to the review time before recording evidence."
	evidence=evidence.strip_edges()
	if evidence.is_empty() or evidence.length()>160: return "Describe the observed result in 1-160 characters."
	if follow.reviews.size()>=8: return "The review history is full. Keep this follow-up open for an external review."
	follow.reviews.append({"shift":current_shift(model),"minute":int(model.s.minute),"evidence":evidence,"complete":complete})
	follow.status="closed" if complete else "needs_work"
	return "Follow-up reviewed. The original observation is retained."

static func valid_walk_follow_up(follow, state: Dictionary) -> bool:
	if not follow is Dictionary or not Units.whole(follow.get("owner"),0,state.workers.size()-1): return false
	if not follow.get("action") is String or follow.action.strip_edges().is_empty() or follow.action.length()>160: return false
	if not Units.whole(follow.get("due_shift"),1,2147483647) or not Units.whole(follow.get("due_minute"),1,2147483647): return false
	if follow.get("status") not in ["open","needs_work","closed"] or not follow.get("reviews") is Array or follow.reviews.size()>8: return false
	if follow.reviews.is_empty(): return follow.status=="open"
	var previous_shift: int=0
	var previous_minute: int=0
	var closed: bool=false
	for review in follow.reviews:
		if closed: return false
		if not review is Dictionary or not Units.whole(review.get("shift"),int(follow.due_shift),int(state.get("business",{}).get("shift",1))): return false
		if not Units.whole(review.get("minute"),0,int(state.minute)) or not review.get("complete") is bool: return false
		if int(review.shift)==int(follow.due_shift) and int(review.minute)<int(follow.due_minute): return false
		if int(review.shift)<previous_shift or (int(review.shift)==previous_shift and int(review.minute)<previous_minute): return false
		if not review.get("evidence") is String or review.evidence.strip_edges().is_empty() or review.evidence.length()>160: return false
		previous_shift=int(review.shift)
		previous_minute=int(review.minute)
		closed=review.complete
	return follow.status==("closed" if follow.reviews[-1].complete else "needs_work")
