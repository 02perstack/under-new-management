extends RefCounted
## Capital allocation, competing investments and commissioning projects.
## ACC-222 (PX-056, MF-038), ACC-223 (PX-060), ACC-226 (HF-28).
##
## options() lists the responses to the current constraint stage: repair (planned service),
## replacement, a second machine, a lease and a second shift. Each says whether it is operating
## expense or capital spending, the cash it needs now and per shift and when those costs hit, the
## capacity it adds, its resilience (machines able to do the work, failure risk), its commissioning
## (downtime, steps) and the promise it protects. compare() puts two options side by side under a
## budget, including the shift at which the cheaper-now option becomes the dearer one.
##
## A commissioning project (state.capital.projects) is a capability project: an owner,
## dependencies, planned downtime, acceptance criteria and readiness checks; launching it needs every
## check ready; the live tick proves it in operation once the stage's machines have run the trial
## minutes; review() after a later shift compares the stage's worked minutes and on-time deliveries
## with the baseline taken when it was planned.

const Quote=preload("res://game/sim/quote_model.gd")
const Units=preload("res://game/sim/units.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")
const CashOutlook=preload("res://game/sim/cash_outlook.gd")
const People=preload("res://game/sim/people.gd")
const Stats=preload("res://game/sim/stats.gd")
const KEY="capital"
const KINDS=["repair","replace","buy","lease","second_shift"]
const LEASE_PERCENT=12
const SHIFT_PREMIUM_PERCENT=125
const INSTALL_MINUTES=20
const TRIAL_MINUTES=30
const HORIZON=4
const STATES=["planned","proving","proven","reviewed","stopped"]
const CHOICES=["continue","reapprove","stop"]
const MAX_DECISIONS=32
## The one authored variation: raised halfway through the trial; the trial waits for an answer.
const VARIATION_CHOICES=["accept","descope","stop"]
const VARIATION_CAUSE="The supplier raised the price of fittings and added a guard to the scope."
const VARIATION_PERCENT=15
const VARIATION_DELAY=20
const DESCOPE_DELAY=5

## The stage with the most committed work for its machines (ties: earliest stage).
static func constraint(model) -> Dictionary:
	var workload: Dictionary=Quote.committed_load(model)
	var best: Dictionary={}
	for kind in model.workplace_stages():
		var machines: int=model.s.stations.filter(func(station): return int(station.kind)==int(kind)).size()
		var minutes: int=int(workload.get(kind,0))
		var per_machine: float=float(minutes)/maxf(1.0,float(machines))
		if best.is_empty() or per_machine>float(best.per_machine):
			best={"kind":int(kind),"stage":model.TYPES[kind],"machines":machines,"committed":minutes,"per_machine":per_machine}
	return best

static func protected_promise(model, kind: int) -> String:
	var chosen: Dictionary={}
	for job in model.s.jobs:
		if OrderStatus.is_finished(job) or kind not in model.remaining_operations(job): continue
		if chosen.is_empty() or int(job.due)<int(chosen.due): chosen=job
	if chosen.is_empty(): return "%s capacity for future orders" % model.TYPES[kind]
	return "Order %02d %s due at minute %d" % [int(chosen.id)+1,chosen.name,int(chosen.due)]

## `target` names one installed machine; otherwise the most worn one of the stage is meant.
static func options(model, kind: int=-1, target: int=-1) -> Array:
	var limit: Dictionary=constraint(model)
	if kind<0: kind=int(limit.get("kind",0))
	var machines: Array=model.s.stations.filter(func(station): return int(station.kind)==kind)
	var worst: Dictionary={}
	for station in machines:
		if worst.is_empty() or int(station.get("wear",0))>int(worst.get("wear",0)): worst=station
	if target>=0: worst=model.s.stations[target]
	var price: int=model.PRICES[kind]
	var carry: int=roundi(price*model.CARRY_PERCENT/100.0)
	var wear: int=int(worst.get("wear",0))
	var risk: String="broken" if worst.get("broken",false) else ("high" if wear>=model.SERVICE_INTERVAL else "normal")
	var promise: String=protected_promise(model,kind)
	var stage: String=model.TYPES[kind]
	var crew: Array=Quote.crew(model).filter(func(worker): return kind in worker.skills).map(func(worker): return str(worker.name))
	var count: int=machines.size()
	var rows: Array=[]
	var repair_cost: int=model.SPARE_COST+model.SERVICE_COST if worst.get("broken",false) else model.SERVICE_COST
	rows.append({"id":"repair","label":"Service or repair the %s" % stage,"spend":"operating","cash_now":repair_cost,"per_shift":0,
		"capacity_minutes":0,"machines_after":count,"failure_risk":"normal",
		"downtime":model.REPAIR_TIME if worst.get("broken",false) else model.SERVICE_TIME,
		"hits":[{"when":"when the work starts","amount":repair_cost,"type":"operating expense"}]})
	var credit: int=model.resale(worst) if not worst.is_empty() else 0
	rows.append({"id":"replace","label":"Replace the most worn %s" % stage,"spend":"capital","cash_now":price-credit,"per_shift":carry-roundi(model.station_invested(worst)*model.CARRY_PERCENT/100.0) if not worst.is_empty() else carry,
		"capacity_minutes":0,"machines_after":maxi(1,count),"failure_risk":"normal","downtime":INSTALL_MINUTES,
		"hits":[{"when":"on purchase","amount":price,"type":"capital spending"},{"when":"on dismantling the old machine","amount":-credit,"type":"resale credit" if credit>=0 else "operating expense"}]})
	rows.append({"id":"buy","label":"Buy a second %s" % stage if count==1 else "Buy another %s" % stage,"spend":"capital","cash_now":price,"per_shift":carry,
		"capacity_minutes":model.SHIFT_LENGTH,"machines_after":count+1,"failure_risk":risk if count>0 else "normal","downtime":0,
		"hits":[{"when":"on purchase","amount":price,"type":"capital spending"},{"when":"every minute after, as carrying","amount":carry,"type":"operating expense per shift"}]})
	var lease: int=roundi(price*LEASE_PERCENT/100.0)
	rows.append({"id":"lease","label":"Lease one %s machine" % stage,"spend":"operating","cash_now":lease,"per_shift":lease,
		"capacity_minutes":model.SHIFT_LENGTH,"machines_after":count+1,"failure_risk":risk if count>0 else "normal","downtime":0,
		"hits":[{"when":"at the start of every shift","amount":lease,"type":"operating expense"}]})
	var shift_cost: int=roundi(model.wage_per_minute()*model.SHIFT_LENGTH*SHIFT_PREMIUM_PERCENT/100.0)
	rows.append({"id":"second_shift","label":"Run a second shift","spend":"operating","cash_now":0,"per_shift":shift_cost,
		"capacity_minutes":model.SHIFT_LENGTH*maxi(1,count),"machines_after":count,"failure_risk":risk,"downtime":0,
		"hits":[{"when":"as wages through the extra shift","amount":shift_cost,"type":"operating expense"}]})
	for row in rows:
		row.kind=kind
		row.stage=stage
		row.protects=promise
		row.resilience="%d machine%s able to do %s; failure risk %s" % [row.machines_after,"" if row.machines_after==1 else "s",stage,row.failure_risk]
		var steps: Array=[]
		if row.id in ["replace","buy","lease"]: steps=["Place the machine on a reachable tile","Qualified operator for %s (%d now)" % [stage,crew.size()],"Trial %d minutes of production" % TRIAL_MINUTES]
		elif row.id=="repair": steps=["Plan the window when %s is idle" % stage]
		else: steps=["Qualified %s crew for the second shift (%d now)" % [stage,crew.size()]]
		row.commissioning={"downtime":row.downtime,"steps":steps}
		row.cash_over_horizon=int(row.cash_now)+int(row.per_shift)*(HORIZON-1 if row.id in ["lease"] else HORIZON)
	return rows

static func option(rows: Array, id: String) -> Dictionary:
	for row in rows:
		if row.id==id: return row
	return {}

## Two options under one budget: both must be affordable now to be a real choice.
static func compare(model, first: String, second: String, budget: int, at_kind: int=-1) -> Dictionary:
	var rows: Array=options(model,at_kind)
	var a: Dictionary=option(rows,first)
	var b: Dictionary=option(rows,second)
	if a.is_empty() or b.is_empty(): return {"error":"Choose two of %s." % ", ".join(KINDS)}
	var crossover: int=-1
	for shift in range(1,25):
		var cost_a: int=int(a.cash_now)+int(a.per_shift)*(shift-1 if a.id=="lease" else shift)
		var cost_b: int=int(b.cash_now)+int(b.per_shift)*(shift-1 if b.id=="lease" else shift)
		if (int(a.cash_now)<int(b.cash_now))!=(cost_a<cost_b) and crossover<0: crossover=shift
	var lines: Array=[]
	for row in [a,b]:
		lines.append("%s: %s %s now, %s per shift; +%d %s minutes per shift; %s; commissioning %dm downtime; protects %s." % [
			row.label,row.spend,model.dollars(int(row.cash_now)),model.dollars(int(row.per_shift)),int(row.capacity_minutes),row.stage,row.resilience,int(row.downtime),row.protects])
	if crossover>0: lines.append("The option cheaper now becomes the dearer one from shift %d." % crossover)
	return {"budget":budget,"options":[a,b],"viable":[int(a.cash_now)<=budget,int(b.cash_now)<=budget],"crossover_shift":crossover,"lines":lines}

## HF-28: whether a rush order, an equipment upgrade or an extra shift improves service,
## contribution or cash, and over which period. `at_kind` is the stage measured as the constraint, when there is one.
static func decision_effects(model, bid_index: int=0, at_kind: int=-1) -> Array:
	var effects: Array=[]
	var estimate: Dictionary=Quote.preview(model,bid_index)
	if not estimate.has("error"):
		effects.append({"decision":"rush order","service":"%s; %d other order(s) delayed, %d lose on-time delivery" % ["on time" if estimate.on_time else "late",estimate.delayed.size(),estimate.newly_late],
			"contribution":int(estimate.margin),"cash":-int(estimate.cash.spend_before_receipt),
			"period":"next shift: spend before the receipt at minute %d" % int(estimate.cash.receipt_at) if int(estimate.cash.receipt_at)>=0 else "next shift: no projected receipt"})
	var kind: int=at_kind if at_kind>=0 else int(constraint(model).get("kind",0))
	var stage: String=model.TYPES[kind]
	var machines: Array=model.s.stations.filter(func(station): return int(station.kind)==kind)
	# Average contribution and constraint minutes of the open orders that still need the stage.
	var contribution: int=0
	var minutes: int=0
	var counted: int=0
	for job in model.s.jobs:
		if OrderStatus.is_finished(job): continue
		for row in Quote.operation_minutes(model,job):
			if int(row.kind)!=kind: continue
			contribution+=int(job.price)-Quote.bill_cost(model,job)
			minutes+=int(row.minutes)
			counted+=1
	var average: int=contribution/maxi(1,counted)
	var standard: float=float(minutes)/maxi(1,counted) if counted>0 else float(model.DURATIONS[kind])
	if not machines.is_empty():
		var cost: int=model.equipment_upgrade_cost(machines[0])
		var gained: float=model.SHIFT_LENGTH*machines.size()*0.15/maxf(1.0,standard)
		var per_shift: int=roundi(gained*average)
		effects.append({"decision":"upgrade equipment","service":"%s runs 15%% faster: about %.1f more batches a shift" % [stage,gained],
			"contribution":per_shift,"cash":-cost,"period":"pays back in %s" % (("%d shift(s)" % ceili(float(cost)/per_shift)) if per_shift>0 else "no shift at current demand")})
	var shift: Dictionary=option(options(model,kind),"second_shift")
	var batches: int=mini(floori(float(shift.capacity_minutes)/maxf(1.0,standard)),counted)
	effects.append({"decision":"add a shift","service":"+%d %s minutes clear up to %d open order(s)" % [int(shift.capacity_minutes),stage,batches],
		"contribution":batches*average-int(shift.per_shift),"cash":-int(shift.per_shift),"period":"every shift it runs: wages paid that shift, receipts after delivery and terms"})
	return effects

# ---------------------------------------------------------------- commissioning project (PX-060)

static func empty() -> Dictionary:
	return {"projects":[],"next":1}

static func stage_worked(model, kind: int) -> int:
	var total: int=0
	for station in model.s.stations:
		if int(station.kind)==kind: total+=int(station.worked)
	return total

static func find(model, id: String) -> Dictionary:
	for project in model.s.get(KEY,{}).get("projects",[]):
		if project.id==id: return project
	return {}

static func plan_project(model, option_id: String, owner: String, target: int=-1, at_kind: int=-1) -> Dictionary:
	var rows: Array=options(model,int(model.s.stations[target].kind) if target>=0 else at_kind,target)
	var chosen: Dictionary=option(rows,option_id)
	if chosen.is_empty() or option_id not in ["replace","buy","lease"]: return {"error":"A commissioning project installs equipment: replace, buy or lease."}
	if not Quote.crew(model).any(func(worker): return str(worker.name)==owner): return {"error":"%s is not on the crew." % owner}
	if not model.s.has(KEY): model.s[KEY]=empty()
	var capital: Dictionary=model.s[KEY]
	var kind: int=int(chosen.kind)
	var count: int=model.s.stations.filter(func(station): return int(station.kind)==kind).size()
	var project: Dictionary={"id":"CP-%03d" % int(capital.next),"option":option_id,"kind":kind,"capability":"%s capacity" % chosen.stage,"owner":owner,
		"cash_needed":int(chosen.cash_now),"downtime":int(chosen.downtime),"machines_needed":count+(1 if option_id!="replace" else 0),
		"acceptance":{"trial_minutes":TRIAL_MINUTES,"machines":count+(1 if option_id!="replace" else 0)},
		"gain":int(chosen.capacity_minutes),
		"state":"planned","planned_at":int(model.s.minute),"planned_shift":int(model.s.get("business",{}).get("shift",1)),
		"baseline":{"worked":stage_worked(model,kind),"minute":int(model.s.minute),"on_time":model.on_time()}}
	capital.next=int(capital.next)+1
	capital.projects.append(project)
	return project

# ---------------------------------------------------------------- portfolio (#1293)

## The equipment proposals on the three most loaded stages, keyed "option:stage".
static func proposals(model) -> Array:
	var load_by: Dictionary=Quote.committed_load(model)
	var kinds: Array=model.workplace_stages()
	kinds.sort_custom(func(a,b): return int(load_by.get(int(a),0))>int(load_by.get(int(b),0)) or (int(load_by.get(int(a),0))==int(load_by.get(int(b),0)) and int(a)<int(b)))
	var rows: Array=[]
	for kind in kinds.slice(0,3):
		for row in options(model,int(kind)):
			if row.id not in ["replace","buy","lease"]: continue
			row.key="%s:%d" % [row.id,int(kind)]
			row.committed=int(load_by.get(int(kind),0))
			rows.append(row)
	return rows

## A chosen set, in install order, against one budget: cash left after commitments is the lower of this shift's
## cash low point and its close after the bridge. One installer works the list in order; two proposals on one
## stage need its machines and operators for both trials at once. `useful` is added minutes that open orders can use.
static func portfolio(model, keys: Array) -> Dictionary:
	var by_key: Dictionary={}
	for row in proposals(model): by_key[row.key]=row
	var outlook: Dictionary=CashOutlook.project(model)
	var available: int=maxi(0,floori(minf(float(outlook.get("low",0.0)),float(outlook.get("after_bridge",0.0)))))
	var rows: Array=[]
	var conflicts: Array=[]
	var added: Dictionary={}
	var taken: Dictionary={}
	var clock: int=int(model.s.minute)
	var cost: int=0
	var per_shift: int=0
	for key in keys:
		if not by_key.has(key): continue
		var row: Dictionary=by_key[key]
		row.start=clock
		clock+=INSTALL_MINUTES
		row.finish=clock
		cost+=int(row.cash_now)
		per_shift+=int(row.per_shift)
		added[row.kind]=mini(int(row.committed),int(added.get(row.kind,0))+int(row.capacity_minutes))
		if taken.has(row.kind): conflicts.append(["%s and %s need the %s machines and operators at once.",[taken[row.kind],row.label,row.stage]])
		else: taken[row.kind]=row.label
		rows.append(row)
	if not rows.is_empty() and clock>model.shift_limit(): conflicts.append(["The installer cannot finish %d installations this shift: the last ends at minute %d, after close at minute %d.",[rows.size(),clock,model.shift_limit()]])
	var useful: int=0
	for kind in added: useful+=int(added[kind])
	return {"rows":rows,"cost":cost,"per_shift":per_shift,"available":available,"affordable":cost<=available,"useful":useful,"conflicts":conflicts}

## The approved set becomes commissioning projects in the chosen order; nothing is planned if any part fails.
static func approve_portfolio(model, keys: Array, owner: String) -> String:
	var check: Dictionary=portfolio(model,keys)
	if check.rows.is_empty(): return "Select at least one proposal."
	if not check.affordable: return "The set costs $%d and $%d is available after commitments." % [check.cost,check.available]
	if not check.conflicts.is_empty(): return "Remove the resource conflict before approving."
	if not Quote.crew(model).any(func(worker): return str(worker.name)==owner): return "%s is not on the crew." % owner
	var ids: Array=[]
	for row in check.rows:
		var project: Dictionary=plan_project(model,row.id,owner,-1,int(row.kind))
		ids.append(project.id)
	return "Portfolio approved: %s planned, owner %s." % [", ".join(ids),owner]

static func readiness(model, project: Dictionary) -> Array:
	var kind: int=int(project.kind)
	var working: int=model.s.stations.filter(func(station): return int(station.kind)==kind and not station.get("broken",false)).size()
	var qualified: Array=Quote.crew(model).filter(func(worker): return kind in worker.skills)
	return [
		{"check":"owner","ready":Quote.crew(model).any(func(worker): return str(worker.name)==project.owner),"evidence":"Owner: %s" % project.owner},
		{"check":"funds","ready":project.state!="planned" or float(model.s.cash)>=float(project.cash_needed),"evidence":"Cash $%d of $%d needed" % [int(model.s.cash),int(project.cash_needed)]},
		{"check":"equipment","ready":working>=int(project.machines_needed),"evidence":"%s machines working: %d of %d" % [model.TYPES[kind],working,int(project.machines_needed)]},
		{"check":"operator","ready":not qualified.is_empty(),"evidence":"%s operators qualified: %d" % [model.TYPES[kind],qualified.size()]},
		{"check":"installation","ready":project.state!="planned" or (project.has("install") and not install_open(project)),"evidence":"Installer minutes done: %d of %d" % [int(project.get("install",{}).get("done",0)),INSTALL_MINUTES]},
		{"check":"downtime","ready":int(project.downtime)<=maxi(0,model.shift_limit()-int(model.s.minute)),"evidence":"Downtime %dm fits the %dm left in the shift" % [int(project.downtime),maxi(0,model.shift_limit()-int(model.s.minute))]},
	]

# ---------------------------------------------------------------- installation activity (#1276)

static func install_open(project: Dictionary) -> bool:
	return project.state=="planned" and project.has("install") and int(project.install.done)<INSTALL_MINUTES

## Books a qualified worker for a project's installation from `start`. It waits for `after`, another
## project's installation; by default the one this worker is already booked on.
static func book_installer(model, id: String, worker: int, start: int, after: String="") -> String:
	var project: Dictionary=find(model,id)
	if project.is_empty() or project.state!="planned": return "Only a planned project takes an installer."
	if worker<0 or worker>=model.s.workers.size() or model.s.workers[worker].has("departed") or int(project.kind) not in model.s.workers[worker].skills: return "Choose a qualified worker."
	if project.has("install") and (int(project.install.worker)<0 or not model.s.workers[int(project.install.worker)].has("departed")): return "%s already has an installer." % id
	if after.is_empty():
		for other in model.s[KEY].projects:
			if other.id!=id and install_open(other) and int(other.install.worker)==worker: after=other.id
	elif after==id or not find(model,after).has("install"): return "Choose another project with a booked installation."
	# A rebooked activity must not end up waiting on itself.
	var link: String=after
	while not link.is_empty():
		if link==id: return "Choose another project with a booked installation."
		link=str(find(model,link).get("install",{}).get("after",""))
	var message: String=People.reserve_work(model,worker,start,start+INSTALL_MINUTES,"Installing %s" % id)
	if not message.contains(" reserved "): return message
	project.install={"worker":worker,"start":start,"done":0,"after":after}
	return message

## Why an open installation is not progressing this minute; "" when it is.
static func wait_reason(model, project: Dictionary) -> String:
	if not install_open(project): return ""
	var before: Dictionary=find(model,str(project.install.after))
	if not before.is_empty() and install_open(before): return "Waits for the installation of %s." % before.id
	if int(model.s.minute)<int(project.install.start): return "Booked from minute %d." % int(project.install.start)
	var worker: Dictionary=model.s.workers[int(project.install.worker)]
	if not model.within_worker_calendar(worker) or worker.training>0: return "%s is not on the floor." % worker.name
	if worker.job>=0: return "%s is finishing a production batch." % worker.name
	return ""

## Lesson PJ1 on the player's own projects: what is still to do on every open one, in minutes from now, as tasks of
## Stats.critical_path: "wait" for the booked minute, "install", "trial". {} when nothing is open. A step that is not booked
## or launched yet stands at its earliest; a trial can take longer, because only minutes the machines work count.
static func schedule(model) -> Dictionary:
	var tasks: Dictionary={}
	for project in model.s.get(KEY,{}).get("projects",[]):
		if project.state not in ["planned","proving"]: continue
		var before: Array=[]
		var worked: int=0
		if project.state=="proving": worked=stage_worked(model,int(project.kind))-int(project.launch_worked)
		elif not project.has("install") or install_open(project):
			var job: Dictionary=project.get("install",{})
			var wait: int=int(job.get("start",0))-int(model.s.minute)
			if wait>0:
				tasks[project.id+" wait"]={"project":project.id,"step":"wait","time":wait,"after":[]}
				before.append(project.id+" wait")
			var earlier: Dictionary=find(model,str(job.get("after","")))
			if not earlier.is_empty() and install_open(earlier): before.append(earlier.id+" install")
			tasks[project.id+" install"]={"project":project.id,"step":"install","time":INSTALL_MINUTES-int(job.get("done",0)),"after":before}
			before=[project.id+" install"]
		tasks[project.id+" trial"]={"project":project.id,"step":"trial","time":maxi(0,int(project.acceptance.trial_minutes)-worked),"after":before}
	return {} if tasks.is_empty() else {"tasks":tasks,"net":Stats.critical_path(tasks)}

## While an installation is due, its installer takes no production work (simulation.gd available_for_assignment).
static func installing(model, worker: Dictionary) -> bool:
	for project in model.s.get(KEY,{}).get("projects",[]):
		if not install_open(project) or not is_same(model.s.workers[int(project.install.worker)],worker): continue
		var before: Dictionary=find(model,str(project.install.after))
		if (before.is_empty() or not install_open(before)) and int(model.s.minute)>=int(project.install.start): return true
	return false

static func launch(model, id: String) -> String:
	var project: Dictionary=find(model,id)
	if project.is_empty() or project.state!="planned": return "Plan the project before launching it."
	for check in readiness(model,project):
		if not check.ready: return "%s is not ready: %s." % [project.id,check.evidence]
	project.state="proving"
	project.launched_at=int(model.s.minute)
	project.launch_worked=stage_worked(model,int(project.kind))
	# The baseline the manager approved: never rewritten. `forecast` is what is authorised now.
	project.approved={"cost":int(project.cash_needed),"finish":int(model.s.minute)+int(project.downtime)+int(project.acceptance.trial_minutes),"gain":int(project.get("gain",0))}
	project.forecast=project.approved.duplicate()
	var installed_station: Dictionary=asset(model,project)
	project.spent=0 if installed_station.is_empty() else model.station_invested(installed_station)
	project.asset_worked=int(installed_station.get("worked",0))
	return "%s launched: %s proves itself after %d minutes of production." % [project.id,project.capability,TRIAL_MINUTES]

## The machine this project installed; {} when none is on the floor.
static func asset(model, project: Dictionary) -> Dictionary:
	for station in model.s.stations:
		if station.get("project","")==project.id: return station
	return {}

## Called by simulation.gd place(): the new machine belongs to the oldest planned project still waiting for one.
static func installed(model, station: Dictionary) -> void:
	for project in model.s.get(KEY,{}).get("projects",[]):
		if project.state=="planned" and int(project.kind)==int(station.kind) and asset(model,project).is_empty():
			station.project=project.id
			return

## Capacity the stage has actually added since launch, in minutes a shift.
static func actual_gain(model, project: Dictionary) -> int:
	var before: float=float(int(project.launch_worked)-int(project.baseline.worked))/maxi(1,int(project.launched_at)-int(project.baseline.minute))
	var after: float=float(stage_worked(model,int(project.kind))-int(project.launch_worked))/maxi(1,int(model.s.minute)-int(project.launched_at))
	return roundi((after-before)*model.SHIFT_LENGTH)

## A running project is continued, re-approved on a new forecast or stopped. Spent cost stays on the record.
static func decide(model, id: String, choice: String) -> String:
	var project: Dictionary=find(model,id)
	if project.is_empty() or project.state!="proving" or not project.has("approved") or choice not in CHOICES: return "Only a running project can be continued, re-approved or stopped."
	var decisions: Array=project.get("decisions",[])
	if decisions.size()>=MAX_DECISIONS: return "%s already has %d recorded decisions." % [id,MAX_DECISIONS]
	decisions.append({"minute":int(model.s.minute),"choice":choice})
	project.decisions=decisions
	if choice=="stop":
		project.state="stopped"
		return "%s stopped: $%d already spent stays on the record." % [id,int(project.spent)]
	if choice=="continue": return "%s continues." % id
	var left: int=maxi(0,int(project.acceptance.trial_minutes)-(stage_worked(model,int(project.kind))-int(project.launch_worked)))
	project.forecast.cost=maxi(int(project.forecast.cost),int(project.spent))
	project.forecast.finish=maxi(int(project.forecast.finish),int(model.s.minute)+left)
	return "%s re-approved: $%d, finish minute %d." % [id,int(project.forecast.cost),int(project.forecast.finish)]

## The new cost, finish and gain each answer to an open variation would authorise.
static func variation_options(model, project: Dictionary) -> Array:
	var extra: int=int(project.variation.extra)
	var now: Dictionary=project.forecast
	return [
		{"choice":"accept","extra":extra,"cost":int(now.cost)+extra,"finish":int(now.finish)+VARIATION_DELAY,"delay":VARIATION_DELAY,"gain":int(now.gain)},
		{"choice":"descope","extra":extra/3,"cost":int(now.cost)+extra/3,"finish":int(now.finish)+DESCOPE_DELAY,"delay":DESCOPE_DELAY,"gain":int(now.gain)*3/4},
		{"choice":"stop","extra":0,"cost":int(project.spent),"finish":int(model.s.minute),"delay":0,"gain":0},
	]

static func answer_variation(model, id: String, choice: String, approver: String, reason: String) -> String:
	var project: Dictionary=find(model,id)
	if project.is_empty() or project.state!="proving" or project.get("variation",{}).get("state","")!="open" or choice not in VARIATION_CHOICES: return "There is no open variation to answer."
	if not Quote.crew(model).any(func(worker): return str(worker.name)==approver): return "%s is not on the crew." % approver
	var why: String=reason.strip_edges()
	if why.is_empty() or why.length()>120: return "Give a reason of up to 120 characters."
	var option: Dictionary=variation_options(model,project)[VARIATION_CHOICES.find(choice)]
	if float(model.s.cash)<float(option.extra): return "Cash does not cover the $%d this adds." % int(option.extra)
	if int(option.extra)>0: model.spend_to(int(option.extra),"equipment")
	project.spent=int(project.spent)+int(option.extra)
	project.variation.merge({"state":choice,"approver":approver,"reason":why,"cost":int(option.cost),"finish":int(option.finish)},true)
	if choice=="stop":
		project.state="stopped"
		return "%s stopped: $%d already spent stays on the record." % [id,int(project.spent)]
	project.forecast={"cost":int(option.cost),"finish":int(option.finish),"gain":int(option.gain)}
	project.acceptance.trial_minutes=int(project.acceptance.trial_minutes)+int(option.delay)
	return "%s variation answered: $%d, finish minute %d." % [id,int(option.cost),int(option.finish)]

## Live tick (simulation.gd): a launched project is proven once the stage has run its trial minutes
## with the accepted number of machines.
static func advance(model) -> void:
	var busy: Array=[] # one installation a minute per person
	for project in model.s.get(KEY,{}).get("projects",[]):
		if install_open(project) and int(project.install.worker) not in busy and wait_reason(model,project).is_empty():
			busy.append(int(project.install.worker))
			project.install.done=int(project.install.done)+1
			if not install_open(project): model.log_event("%s installed by %s." % [project.id,model.s.workers[int(project.install.worker)].name])
		if project.state!="proving": continue
		var kind: int=int(project.kind)
		var working: int=model.s.stations.filter(func(station): return int(station.kind)==kind and not station.get("broken",false)).size()
		if project.has("approved") and not project.has("variation") and (stage_worked(model,kind)-int(project.launch_worked))*2>=int(project.acceptance.trial_minutes):
			project.variation={"minute":int(model.s.minute),"state":"open","extra":maxi(3,int(project.cash_needed)*VARIATION_PERCENT/100),"approver":"","reason":""}
			model.log_event("%s variation: %s" % [project.id,VARIATION_CAUSE])
		if project.get("variation",{}).get("state","")=="open": continue
		if stage_worked(model,kind)-int(project.launch_worked)>=int(project.acceptance.trial_minutes) and working>=int(project.acceptance.machines):
			project.state="proven"
			project.proven_at=int(model.s.minute)
			project.proven_shift=int(model.s.get("business",{}).get("shift",1))
			model.log_event("%s proven in operation: %s ran %d trial minutes." % [project.id,project.capability,int(project.acceptance.trial_minutes)])

## G-064, G-068: the projects that stand still until the player acts, as [index, what they wait for].
static func waiting(model) -> Array:
	var rows: Array=[]
	var projects: Array=model.s.get(KEY,{}).get("projects",[])
	for index in projects.size():
		var project: Dictionary=projects[index]
		if project.state=="planned" and project.has("install") and readiness(model,project).all(func(check): return check.ready): rows.append([index,"Ready to launch"])
		elif project.state=="proving" and project.get("variation",{}).get("state","")=="open": rows.append([index,"The trial waits for your answer"])
	return rows

## What the project's own machine contributed. Old machines' work and another project's machine prove nothing.
static func benefit(model, project: Dictionary, before: float, after: float) -> Dictionary:
	var station: Dictionary=asset(model,project)
	if station.is_empty():
		for other in model.s[KEY].projects:
			if other.id!=project.id and int(other.kind)==int(project.kind) and not asset(model,other).is_empty():
				return {"proven":false,"own":0,"reason":"%s already claims the new machine." % other.id}
		return {"proven":false,"own":0,"reason":"No machine installed by this project is on the floor."}
	var own: int=int(station.worked)-int(project.get("asset_worked",0))
	var needed: int=int(project.acceptance.trial_minutes)
	if own<needed: return {"proven":false,"own":own,"reason":"The installed machine worked %d of the %d minutes needed; other machines did the work." % [own,needed]}
	if project.option!="replace" and after<=before: return {"proven":false,"own":own,"reason":"The stage did no more work than before launch."}
	return {"proven":true,"own":own,"reason":"The installed machine worked %d minutes since launch." % own}

## After a later shift: worked minutes per elapsed minute on the stage before and after launch, and the
## part the installed machine did itself.
static func review(model, id: String) -> Dictionary:
	var project: Dictionary=find(model,id)
	if project.is_empty() or project.state not in ["proven","reviewed"]: return {"error":"Prove the capability in operation before reviewing it."}
	if int(model.s.get("business",{}).get("shift",1))<=int(project.proven_shift) and project.state=="proven": return {"error":"Review the benefit after a later shift."}
	var kind: int=int(project.kind)
	var before_minutes: int=maxi(1,int(project.launched_at)-int(project.baseline.minute))
	var before: float=float(int(project.launch_worked)-int(project.baseline.worked))/before_minutes
	var after: float=float(stage_worked(model,kind)-int(project.launch_worked))/maxi(1,int(model.s.minute)-int(project.launched_at))
	project.state="reviewed"
	var verdict: Dictionary=benefit(model,project,before,after)
	project.review={"before":snappedf(before,0.01),"after":snappedf(after,0.01),"shift":int(model.s.get("business",{}).get("shift",1))}
	project.review.merge(verdict)
	return {"id":project.id,"capability":project.capability,"before":before,"after":after,"benefit":after-before,"proven":verdict.proven,"reason":verdict.reason,
		"text":"%s: %s worked %.2f minutes per minute before launch and %.2f after.\nBenefit %s: %s" % [project.id,model.TYPES[kind],before,after,"proven" if verdict.proven else "not proven",verdict.reason]}

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.has(KEY): return true
	var capital=state[KEY]
	if not capital is Dictionary or not capital.get("projects") is Array or not Units.whole(capital.get("next"),1,100000): return false
	var ids: Array=[]
	for project in capital.projects:
		if not project is Dictionary or not project.get("id") is String or project.id in ids or project.get("state") not in STATES: return false
		ids.append(project.id)
		if project.get("option") not in ["replace","buy","lease"] or not Units.whole(project.get("kind"),0,64) or not project.get("owner") is String: return false
		if not project.get("acceptance") is Dictionary or not Units.whole(project.acceptance.get("trial_minutes"),1,100000) or not project.get("baseline") is Dictionary: return false
		if project.state!="planned" and (not Units.whole(project.get("launched_at"),0,2147483647) or not Units.whole(project.get("launch_worked"),0,2147483647)): return false
		if project.state in ["proven","reviewed"] and not Units.whole(project.get("proven_at"),int(project.launched_at),2147483647): return false
		if project.state=="stopped" and not project.has("approved"): return false
		# Projects launched before baselines were frozen carry none of the three.
		if project.has("approved") and not (valid_figures(project.approved) and valid_figures(project.get("forecast")) and Units.whole(project.get("spent"),0,2147483647)): return false
		var checked=project.get("review",{})
		if not checked is Dictionary or (checked.has("proven") and not (checked.proven is bool and checked.get("reason") is String)): return false
		if project.has("asset_worked") and not Units.whole(project.asset_worked,0,2147483647): return false
		if project.has("install"):
			var job=project.install
			if not job is Dictionary or not Units.whole(job.get("worker"),0 if install_open(project) else -1,state.workers.size()-1) or not Units.whole(job.get("start"),0,2147483647) or not Units.whole(job.get("done"),0,INSTALL_MINUTES) or not job.get("after") is String: return false
		if project.has("variation"):
			var row=project.variation
			if not project.has("approved") or not row is Dictionary or row.get("state") not in VARIATION_CHOICES+["open"] or not Units.whole(row.get("extra"),0,2147483647) or not Units.whole(row.get("minute"),0,2147483647) or not row.get("approver") is String or not row.get("reason") is String: return false
			if row.state!="open" and not (Units.whole(row.get("cost"),0,2147483647) and Units.whole(row.get("finish"),0,2147483647)): return false
		var decisions=project.get("decisions",[])
		if not decisions is Array or decisions.size()>MAX_DECISIONS or not decisions.all(func(row): return row is Dictionary and row.get("choice") in CHOICES and Units.whole(row.get("minute"),0,2147483647)): return false
	return true

static func valid_figures(row) -> bool:
	return row is Dictionary and Units.whole(row.get("cost"),0,2147483647) and Units.whole(row.get("finish"),0,2147483647) and Units.whole(row.get("gain"),0,2147483647)
