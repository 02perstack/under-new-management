extends RefCounted
const Units=preload("res://game/sim/units.gd")
const Policy=preload("res://game/sim/release_policy.gd")
## Scheduling model (ACC-167 and ACC-168).
##
## PX-065: release, dispatch and assignment are three separate rules.
##   release    decides which backlog work is allowed onto the floor,
##   dispatch   decides which order already queued on the floor goes next,
##   assignment decides who takes the dispatched operation.
## Changing one rule changes only its own decision.
##
## MF-014 / PX-064: a finite, capacity-aware forward schedule across machines, people, tooling,
## components, docks and packing names each order's constraint as a shift, resource or material
## dependency; a floor diagnosis tells processing capacity, qualification shortage, starvation and
## blockage apart with the evidence.
##
## state.scheduling_rules = {"release": {"kind", "limit"}, "dispatch": rule, "assignment": rule}

const KEY="scheduling_rules"
const RELEASE_RULES=["all","wip_cap","material_ready"]
const DISPATCH_RULES=["fifo","due","shortest"]
const ASSIGNMENT_RULES=["first_qualified","least_loaded","most_skilled"]
const ON_FLOOR=["queued","running"]
## A station busy at least this share of the window is limited by its processing capacity.
const CAPACITY_SHARE=0.85
const MAX_MINUTE=2147483647

static func default_rules() -> Dictionary:
	return {"release":{"kind":"all","limit":0},"dispatch":"fifo","assignment":"first_qualified"}

static func rules_issue(rules) -> String:
	if not rules is Dictionary or rules.size()!=(4 if rules.has("policy") else 3): return "Scheduling rules name a release, a dispatch and an assignment rule."
	if rules.has("policy") and not Policy.policy_issue(rules.policy).is_empty(): return Policy.policy_issue(rules.policy)
	var release_entry=rules.get("release")
	if not release_entry is Dictionary or release_entry.get("kind") not in RELEASE_RULES or not Units.whole(release_entry.get("limit"),0,1000): return "Release is %s with a WIP limit of 0–1,000." % ", ".join(RELEASE_RULES)
	if release_entry.kind=="wip_cap" and int(release_entry.limit)<1: return "A WIP cap needs a limit of at least 1."
	if rules.get("dispatch") not in DISPATCH_RULES: return "Dispatch is %s." % ", ".join(DISPATCH_RULES)
	if rules.get("assignment") not in ASSIGNMENT_RULES: return "Assignment is %s." % ", ".join(ASSIGNMENT_RULES)
	return ""

# ---------------------------------------------------------------- release, dispatch, assignment (PX-065)
## Order: {id, arrival, due, work, status ("backlog"|"queued"|"running"|"done"), material_ready, qualification}

static func by_arrival(a: Dictionary, b: Dictionary) -> bool:
	return int(a.arrival)<int(b.arrival) or (int(a.arrival)==int(b.arrival) and str(a.id)<str(b.id))

## Backlog orders the release rule lets onto the floor now, in arrival order.
static func release(orders: Array, rule: Dictionary, now: int=-1, rules: Dictionary={}) -> Array:
	var backlog: Array=orders.filter(func(order): return order.status=="backlog")
	backlog.sort_custom(by_arrival)
	match rule.kind:
		"wip_cap":
			var on_floor: int=orders.filter(func(order): return order.status in ON_FLOOR).size()
			backlog=backlog.slice(0,maxi(0,int(rule.limit)-on_floor))
		"material_ready":
			backlog=backlog.filter(func(order): return order.get("material_ready",false))
	var policy: Dictionary=rules.get("policy",Policy.default_policy())
	return Policy.release_ids(backlog,orders,policy,now)

## The queued order the dispatch rule sends next ("" when nothing is queued).
static func dispatch(orders: Array, rule: String) -> String:
	var queued: Array=orders.filter(func(order): return order.status=="queued")
	if queued.is_empty(): return ""
	match rule:
		"due": queued.sort_custom(func(a,b): return int(a.due)<int(b.due) or (int(a.due)==int(b.due) and by_arrival(a,b)))
		"shortest": queued.sort_custom(func(a,b): return int(a.work)<int(b.work) or (int(a.work)==int(b.work) and by_arrival(a,b)))
		_: queued.sort_custom(by_arrival)
	return str(queued[0].id)

## Who takes an operation needing `qualification`. People: {id, skills {qualification: level 1–3}, load}.
static func assign(qualification: String, people: Array, rule: String) -> Dictionary:
	var qualified: Array=people.filter(func(person): return person.skills.has(qualification))
	if qualified.is_empty(): return {"person":"","reason":"No one is qualified for %s." % qualification}
	match rule:
		"least_loaded": qualified.sort_custom(func(a,b): return int(a.load)<int(b.load))
		"most_skilled": qualified.sort_custom(func(a,b): return int(a.skills[qualification])>int(b.skills[qualification]))
	return {"person":qualified[0].id,"reason":""}

## The three decisions together, each from its own rule and its own inputs.
static func decide(orders: Array, people: Array, rules: Dictionary, now: int=-1) -> Dictionary:
	var next: String=dispatch(orders,rules.dispatch)
	var assignee: Dictionary={"person":"","reason":""}
	for order in orders:
		if str(order.id)==next: assignee=assign(order.qualification,people,rules.assignment)
	return {"released":release(orders,rules.release,now,rules),"next":next,"assignee":assignee.person}

# ---------------------------------------------------------------- capacity-aware schedule (MF-014)
## jobs:      [{id, due, release, ops [{id, minutes, uses [resource ids], qualification, material {item, ready_at}}]}]
## resources: {id: {kind: machine|tool|dock|packing, name}}
## people:    [{id, qualifications, available [[start, end], ...]}]; "available" is optional and holds the person's own
##            working windows (their shift less leave). Without it they work every shift.
## shifts:    [[start, end], ...] working windows in time order; an operation does not span a window.
## "unplaced" lists jobs no qualified person is available long enough to finish.

static func shift_fit(shifts: Array, start: int, minutes: int) -> int:
	for window in shifts:
		var begin: int=maxi(start,int(window[0]))
		if begin+minutes<=int(window[1]): return begin
	return -1

static func ordered_windows(windows) -> bool:
	if not windows is Array: return false
	var previous: int=-MAX_MINUTE
	for window in windows:
		if not window is Array or window.size()!=2 or int(window[0])<previous or int(window[1])<int(window[0]): return false
		previous=int(window[1])
	return true

## Why the inputs cannot be scheduled ("" when they can). A job may visit the same process twice, so operation ids repeat.
static func input_issue(jobs: Array, people: Array, shifts: Array) -> String:
	if not ordered_windows(shifts): return "Shift windows must be in time order and must not overlap."
	var seen: Dictionary={}
	for person in people:
		if seen.has(person.id): return "Two people share the id %s." % person.id
		seen[person.id]=true
		if not ordered_windows(person.get("available",[])): return "%s: available windows must be in time order and must not overlap." % person.id
	seen.clear()
	for job in jobs:
		if seen.has(job.id): return "Two orders share the id %s." % job.id
		seen[job.id]=true
		for op in job.ops:
			if int(op.minutes)<1: return "%s/%s needs a duration of at least 1 minute." % [job.id,op.id]
	return ""

## The first minute from `start` when the person can do the whole operation inside one shift window (-1 never).
static func person_fit(shifts: Array, person: Dictionary, start: int, minutes: int) -> int:
	if not person.has("available"): return shift_fit(shifts,start,minutes)
	for window in shifts:
		var at: int=shift_fit(person.available,maxi(start,int(window[0])),minutes)
		if at>=0 and at+minutes<=int(window[1]): return at
	return -1

static func schedule(jobs: Array, resources: Dictionary, people: Array, shifts: Array) -> Dictionary:
	var issue: String=input_issue(jobs,people,shifts)
	if not issue.is_empty(): return {"error":issue}
	var unplaced: Array=[]
	var free: Dictionary={}
	for id in resources: free[id]=0
	var person_free: Dictionary={}
	for person in people: person_free[person.id]=0
	var busy: Dictionary={}
	var rows: Array=[]
	for job in jobs:
		var clock: int=int(job.get("release",0))
		var ops: Array=[]
		var constraint: Dictionary={}
		var placed: bool=true
		for op in job.ops:
			var base: int=clock
			var waits: Array=[]
			var material=op.get("material",{})
			if not material.is_empty() and int(material.ready_at)>base:
				waits.append({"kind":"material","name":str(material.item),"minutes":int(material.ready_at)-base})
			for id in op.get("uses",[]):
				if not resources.has(id): return {"error":"%s/%s uses unknown resource %s." % [job.id,op.id,id]}
				if int(free[id])>base: waits.append({"kind":"resource","name":"%s %s" % [resources[id].kind,resources[id].get("name",id)],"minutes":int(free[id])-base,"resource":id})
			var ready: int=base
			for wait in waits: ready=maxi(ready,base+int(wait.minutes))
			var minutes: int=int(op.minutes)
			var person: String=""
			var start: int=-1
			var qualification: String=op.get("qualification","")
			if qualification.is_empty(): start=shift_fit(shifts,ready,minutes)
			else:
				var qualified: bool=false
				var dated: bool=false
				for candidate in people:
					if qualification not in candidate.qualifications: continue
					qualified=true
					dated=dated or candidate.has("available")
					var at: int=person_fit(shifts,candidate,maxi(ready,int(person_free[candidate.id])),minutes)
					if at>=0 and (person.is_empty() or at<start or (at==start and int(person_free[candidate.id])<int(person_free[person]))):
						person=candidate.id
						start=at
				if not qualified: return {"error":"No one is qualified for %s on %s." % [qualification,job.id]}
				if person.is_empty() and dated and shift_fit(shifts,ready,minutes)>=0:
					unplaced.append(job.id)
					placed=false
					break
			if start<0: return {"error":"%s/%s does not fit in any shift window." % [job.id,op.id]}
			var opens: int=ready
			if not person.is_empty():
				var free_at: int=maxi(ready,int(person_free[person]))
				opens=shift_fit(shifts,free_at,minutes)
				# Waiting for the person: still busy, or away when the shift is open.
				var held: int=maxi(0,int(person_free[person])-base)+start-opens
				if held>0: waits.append({"kind":"resource","name":"people %s" % qualification,"minutes":held,"resource":"people:"+qualification})
				ready=free_at
			else: opens=start
			if opens>ready: waits.append({"kind":"shift","name":"next shift at minute %d" % opens,"minutes":opens-ready})
			var finish: int=start+int(op.minutes)
			for id in op.get("uses",[]):
				free[id]=finish
				busy[id]=int(busy.get(id,0))+int(op.minutes)
			if not person.is_empty(): person_free[person]=finish
			for wait in waits:
				if constraint.is_empty() or int(wait.minutes)>int(constraint.minutes): constraint=wait.merged({"op":op.id})
			ops.append({"id":op.id,"start":start,"finish":finish,"person":person,"waits":waits})
			clock=finish
		if not placed: continue
		var late: int=maxi(0,clock-int(job.due))
		var text: String="%s finishes at minute %d on time." % [job.id,clock]
		if late>0 and not constraint.is_empty():
			text="%s finishes at minute %d, %d min late; %s constraint: %s, %d min." % [job.id,clock,late,constraint.kind,constraint.name,int(constraint.minutes)]
		elif late>0: text="%s finishes at minute %d, %d min late; its own work is longer than the time allowed." % [job.id,clock,late]
		rows.append({"id":job.id,"finish":clock,"late":late,"ops":ops,"constraint":constraint,"text":text})
	return {"jobs":rows,"busy":busy,"unplaced":unplaced}

static func find_job(plan: Dictionary, id: String) -> Dictionary:
	for row in plan.get("jobs",[]):
		if row.id==id: return row
	return {}

# ---------------------------------------------------------------- floor constraint (PX-064)
## stations: [{id, cell [x, y], busy, starved, blocked, unstaffed}] minutes in a window.

static func classify(station: Dictionary, window: int) -> Dictionary:
	var busy: int=int(station.busy)
	if busy>=CAPACITY_SHARE*window:
		return {"cause":"capacity","minutes":busy,"text":"%s: limited processing capacity, busy %d of %d min." % [station.id,busy,window]}
	var causes: Array=[["starved",int(station.starved),"%s: starved, waiting for input %d of %d min."],["blocked",int(station.blocked),"%s: blocked, output full %d of %d min."],
		["qualification",int(station.unstaffed),"%s: qualification shortage, no qualified operator %d of %d min."]]
	causes.sort_custom(func(a,b): return a[1]>b[1])
	if causes[0][1]==0: return {"cause":"idle","minutes":window-busy,"text":"%s: idle %d of %d min." % [station.id,window-busy,window]}
	return {"cause":causes[0][0],"minutes":causes[0][1],"text":causes[0][2] % [station.id,causes[0][1],window]}

## A machine limits the floor only where work waits for it: `queued` minutes in at least this share of the window (T-009).
const QUEUE_SHARE=0.1

## The constraint is the station whose demand (processing plus time it could not be staffed)
## fills most of the window, among those with work waiting; its cause is capacity or a qualification shortage.
## With no queue anywhere the time goes into carrying. Starved and
## blocked stations are reported as symptoms with their own evidence.
static func diagnose(stations: Array, window: int) -> Dictionary:
	if stations.is_empty() or window<1: return {"error":"Diagnose at least one station over a positive window."}
	var rows: Array=[]
	var constraint: Dictionary={}
	var demand: int=-1
	for station in stations:
		var row: Dictionary=classify(station,window)
		row.id=station.id
		row.cell=station.get("cell",[]).duplicate()
		rows.append(row)
		if int(station.get("queued",window))<QUEUE_SHARE*window: continue
		var workload: int=int(station.busy)+int(station.unstaffed)
		if workload>demand:
			demand=workload
			constraint=station
	if constraint.is_empty():
		return {"constraint":{"id":"","cell":[],"cause":"travel","evidence":"","text":"No machine is the constraint: work does not wait for one. Look at the time people spend walking and carrying."},"stations":rows}
	var cause: String="capacity" if int(constraint.busy)>=int(constraint.unstaffed) else "qualification"
	var evidence: String="busy %d of %d min" % [int(constraint.busy),window] if cause=="capacity" else "no qualified operator %d of %d min" % [int(constraint.unstaffed),window]
	var text: String="%s is the constraint: %s, %s." % [constraint.id,"limited processing capacity" if cause=="capacity" else "qualification shortage",evidence]
	return {"constraint":{"id":constraint.id,"cell":constraint.get("cell",[]).duplicate(),"cause":cause,"evidence":evidence,"text":text},"stations":rows}

# ---------------------------------------------------------------- schema

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.has(KEY): return true
	return rules_issue(state[KEY]).is_empty()

static func configure(model, data) -> String:
	var rules: Dictionary=default_rules()
	if not data is Dictionary: return "Scheduling rules must be an object."
	for key in data:
		if key not in rules and key!="policy": return "Scheduling rules contain release, dispatch and assignment."
		rules[key]=data[key].duplicate(true) if data[key] is Dictionary else data[key]
	var issue: String=rules_issue(rules)
	if not issue.is_empty(): return "Scheduling: "+issue
	model.s[KEY]=rules
	return ""

## ACC-229: save migration. Rules written before a field existed gain its default; a
## release saved as a bare rule name becomes {kind, limit}. Idempotent; saves without rules are unchanged.
static func migrate(state) -> void:
	if not state is Dictionary or not state.get(KEY) is Dictionary: return
	var rules: Dictionary=state[KEY]
	var defaults: Dictionary=default_rules()
	if rules.get("release") is String: rules.release={"kind":rules.release,"limit":0}
	for key in defaults:
		if not rules.has(key): rules[key]=defaults[key].duplicate(true) if defaults[key] is Dictionary else defaults[key]
	if rules.release is Dictionary and not rules.release.has("limit"): rules.release.limit=0
	# A saved release with an unknown shape stays as it is for the validator to reject.
