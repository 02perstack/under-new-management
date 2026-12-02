extends RefCounted
const CapitalPlan=preload("res://game/sim/capital_plan.gd")

## MF-035 (sweep, roadmap 18A): product introduction and engineering change control.
## A change request approves an item revision change or a machine investment through readiness
## gates: a named owner, engineering and quality approval, qualified operators on every affected
## process (with planned training counted only once it is complete), a transition-stock decision for
## the old revision (use up, rework or scrap, read from item_inventory "ITEM@rev" when stocked), a
## passed first-article check and, for a machine investment, a proven commissioning project
## (capital_plan.gd). Release records the cut-in; review() after a later shift compares the planned
## benefit with what the factory measured. State lives in s.change_control.

const KEY := "change_control"
const KINDS := ["revision","machine"]
const STATES := ["draft","approved","released","reviewed","cancelled"]
const TRANSITION := ["use_up","rework","scrap"]
const BENEFITS := ["on_time","first_pass","rework_minutes","stage_worked"]
const APPROVERS := ["engineering","quality"]
const MAX_REQUESTS := 32
const MAX_TEXT := 120

static func text_ok(value) -> bool:
	return value is String and not value.strip_edges().is_empty() and value.length()<=MAX_TEXT and not value.contains("\n")

static func whole(value, low: int, high: int) -> bool:
	return (value is int or value is float) and value>=low and value<=high and floor(value)==value

static func store(model) -> Dictionary:
	if not model.s.has(KEY): model.s[KEY]={"requests":[],"next":1}
	return model.s[KEY]

static func find(model, id: String) -> Dictionary:
	for request_row in model.s.get(KEY,{}).get("requests",[]):
		if request_row.id==id: return request_row
	return {}

static func measure(model, benefit: Dictionary) -> float:
	match str(benefit.get("metric","")):
		"on_time": return float(model.on_time())
		"first_pass":
			var q: Dictionary=model.quality_metrics()
			return float(q.get("first_passes",0))/float(q.get("first_checks",0)) if int(q.get("first_checks",0))>0 else 1.0
		"rework_minutes": return float(model.quality_metrics().get("rework_minutes",0))
		"stage_worked":
			var total := 0
			for station in model.s.stations:
				if int(station.kind)==int(benefit.get("stage",-1)): total+=int(station.get("worked",0))
			return float(total)
	return 0.0

## spec: kind (revision|machine), title, owner, processes [stage ints], operators_needed,
## item, from_revision, to_revision (revision kind), capital_project (machine kind),
## transition (use_up|rework|scrap), old_stock (when the item is not stocked in item_inventory),
## benefit {metric, target (change expected by review), stage}, training [{worker, stage}].
static func request(model, spec: Dictionary) -> Dictionary:
	var data: Dictionary=store(model)
	if data.requests.size()>=MAX_REQUESTS: return {"error":"The change register is full."}
	if spec.get("kind") not in KINDS: return {"error":"A change is a revision or a machine investment."}
	if not text_ok(spec.get("title")): return {"error":"Name the change in 1–120 characters."}
	var owner=spec.get("owner")
	if not text_ok(owner) or not model.s.workers.any(func(w): return w.name==owner and not w.has("departed")): return {"error":"Name a current team member as change owner."}
	var processes=spec.get("processes",[])
	if not processes is Array or processes.is_empty() or processes.size()>model.TYPES.size() or not processes.all(func(p): return whole(p,0,model.TYPES.size()-1)): return {"error":"List the affected processes."}
	if not whole(spec.get("operators_needed",1),1,50): return {"error":"Operators needed must be 1–50."}
	var record: Dictionary={"id":"EC-%03d" % int(data.next),"kind":spec.kind,"title":spec.title.strip_edges(),"owner":owner,
		"processes":processes.map(func(p): return int(p)),"operators_needed":int(spec.get("operators_needed",1)),
		"state":"draft","created":int(model.s.minute),"created_shift":int(model.s.get("business",{}).get("shift",1)),
		"approvals":[],"training":[],"first_article":"pending"}
	if spec.kind=="revision":
		if not text_ok(spec.get("item")) or not whole(spec.get("from_revision"),1,100000) or not whole(spec.get("to_revision"),1,100000) or int(spec.to_revision)<=int(spec.from_revision):
			return {"error":"A revision change names the item and a later revision."}
		if spec.get("transition") not in TRANSITION: return {"error":"Decide the old stock: %s." % ", ".join(TRANSITION)}
		record.item=spec.item.strip_edges()
		record.from_revision=int(spec.from_revision)
		record.to_revision=int(spec.to_revision)
		record.transition=spec.transition
		if not stocked(model,record) and not whole(spec.get("old_stock",0),0,10000000): return {"error":"Old stock must be a whole number."}
		record.old_stock=int(spec.get("old_stock",0))
	else:
		if not spec.get("capital_project") is String or CapitalPlan.find(model,spec.capital_project).is_empty():
			return {"error":"A machine investment links its commissioning project."}
		record.capital_project=spec.capital_project
	var benefit=spec.get("benefit",{})
	if not benefit is Dictionary or benefit.get("metric") not in BENEFITS or not (benefit.get("target") is int or benefit.get("target") is float):
		return {"error":"State the planned benefit: metric %s and a target change." % "/".join(BENEFITS)}
	record.benefit={"metric":benefit.metric,"target":float(benefit.target),"stage":int(benefit.get("stage",processes[0]))}
	record.baseline={"minute":int(model.s.minute),"value":measure(model,record.benefit)}
	for entry in spec.get("training",[]):
		var added: String=plan_training(model,record,entry)
		if not added.is_empty(): return {"error":added}
	data.next=int(data.next)+1
	data.requests.append(record)
	model.log_event("Change request %s opened: %s (owner %s)." % [record.id,record.title,owner])
	return {"request":record}

static func stocked(model, record: Dictionary) -> bool:
	return model.s.get("item_inventory",{}).has("%s@%d" % [record.get("item",""),int(record.get("from_revision",0))])

## Old-revision units still on hand: from item_inventory when stocked, else the declared count.
static func old_stock(model, record: Dictionary) -> int:
	if record.kind!="revision": return 0
	var key: String="%s@%d" % [record.item,int(record.from_revision)]
	if model.s.get("item_inventory",{}).has(key): return int(model.s.item_inventory[key].get("stock",0))
	return int(record.get("old_stock",0))

static func plan_training(model, record: Dictionary, entry) -> String:
	if not entry is Dictionary or not text_ok(entry.get("worker")) or not whole(entry.get("stage"),0,model.TYPES.size()-1): return "Training names a worker and a process."
	if int(entry.stage) not in record.processes: return "Training must be for an affected process."
	if not model.s.workers.any(func(w): return w.name==entry.worker): return "%s is not on the crew." % entry.worker
	record.training.append({"worker":entry.worker,"stage":int(entry.stage)})
	return ""

static func qualified(model, stage: int) -> int:
	return model.s.workers.filter(func(w): return not w.has("departed") and stage in w.skills).size()

## Readiness gates, each with ready and evidence text. Release needs every gate ready.
static func gates(model, record: Dictionary) -> Array:
	var rows: Array=[]
	rows.append({"gate":"owner","ready":model.s.workers.any(func(w): return w.name==record.owner and not w.has("departed")),"evidence":"Owner: %s" % record.owner})
	for role in APPROVERS:
		var by: Array=record.approvals.filter(func(a): return a.role==role)
		rows.append({"gate":role+"_approval","ready":not by.is_empty(),"evidence":"%s approval: %s" % [role.capitalize(),by[0].by if not by.is_empty() else "missing"]})
	for stage in record.processes:
		var count: int=qualified(model,stage)
		rows.append({"gate":"qualified_%d" % stage,"ready":count>=int(record.operators_needed),"evidence":"%s operators qualified: %d of %d" % [model.TYPES[stage],count,int(record.operators_needed)]})
	var pending: Array=record.training.filter(func(t): return not model.s.workers.any(func(w): return w.name==t.worker and int(t.stage) in w.skills))
	rows.append({"gate":"training","ready":pending.is_empty(),"evidence":"Training complete" if pending.is_empty() else "Training pending: %s" % ", ".join(pending.map(func(t): return "%s on %s" % [t.worker,model.TYPES[int(t.stage)]]))})
	if record.kind=="revision":
		var units: int=old_stock(model,record)
		var resolved: bool=units==0 or record.transition=="use_up" or record.get("transition_done",false)
		rows.append({"gate":"transition_stock","ready":resolved,"evidence":"Rev %d stock %d · %s%s" % [int(record.from_revision),units,record.transition.replace("_"," ")," (done)" if record.get("transition_done",false) else ""]})
	else:
		var project: Dictionary=CapitalPlan.find(model,record.capital_project)
		rows.append({"gate":"commissioning","ready":project.get("state","") in ["proven","reviewed"],"evidence":"%s %s" % [record.capital_project,project.get("state","missing")]})
	rows.append({"gate":"first_article","ready":record.first_article=="passed","evidence":"First article: %s" % record.first_article})
	return rows

static func approve(model, id: String, role: String, by: String) -> String:
	var record: Dictionary=find(model,id)
	if record.is_empty(): return "Select a change request."
	if record.state not in ["draft","approved"]: return "This change is already %s." % record.state
	if role not in APPROVERS: return "Approver role is engineering or quality."
	if not text_ok(by): return "Name the approver."
	if record.approvals.any(func(a): return a.role==role): return "%s has already approved." % role.capitalize()
	record.approvals.append({"role":role,"by":by.strip_edges(),"minute":int(model.s.minute)})
	if record.approvals.size()==APPROVERS.size(): record.state="approved"
	model.log_event("%s %s approval by %s." % [record.id,role,by.strip_edges()])
	return ""

## Record the transition-stock action (rework or scrap) once it has been carried out.
static func complete_transition(model, id: String) -> String:
	var record: Dictionary=find(model,id)
	if record.is_empty() or record.kind!="revision": return "Select a revision change."
	if record.transition=="use_up": return "Old stock is used up in production; nothing to record."
	record.transition_done=true
	record.transition_minute=int(model.s.minute)
	model.log_event("%s: old revision stock %s." % [record.id,"reworked" if record.transition=="rework" else "scrapped"])
	return ""

static func first_article(model, id: String, passed: bool, note: String) -> String:
	var record: Dictionary=find(model,id)
	if record.is_empty(): return "Select a change request."
	if record.state!="approved": return "Approve the change before the first-article check."
	if not text_ok(note): return "Describe the first-article result."
	record.first_article="passed" if passed else "failed"
	record.first_article_note=note.strip_edges()
	record.first_article_minute=int(model.s.minute)
	model.log_event("%s first article %s: %s" % [record.id,record.first_article,record.first_article_note])
	return ""

static func release(model, id: String) -> String:
	var record: Dictionary=find(model,id)
	if record.is_empty(): return "Select a change request."
	if record.state!="approved": return "Approve the change before release."
	for gate in gates(model,record):
		if not gate.ready: return "%s not ready: %s." % [record.id,gate.evidence]
	record.state="released"
	record.released={"minute":int(model.s.minute),"shift":int(model.s.get("business",{}).get("shift",1)),"value":measure(model,record.benefit),"old_stock":old_stock(model,record)}
	model.log_event("%s released: %s. Benefit review after a later shift." % [record.id,record.title])
	return "%s released." % record.id

static func cancel(model, id: String, reason: String) -> String:
	var record: Dictionary=find(model,id)
	if record.is_empty() or record.state in ["reviewed","cancelled"]: return "Select an open change request."
	if not text_ok(reason): return "Give a reason."
	record.state="cancelled"
	record.cancel_reason=reason.strip_edges()
	return ""

## After a later shift (or at least one shift length after release): planned versus measured benefit.
static func review(model, id: String) -> Dictionary:
	var record: Dictionary=find(model,id)
	if record.is_empty() or record.state!="released": return {"error":"Release the change before reviewing its benefit."}
	var later_shift: bool=int(model.s.get("business",{}).get("shift",1))>int(record.released.shift) or int(model.s.minute)>=int(record.released.minute)+model.SHIFT_LENGTH
	if not later_shift: return {"error":"Review the benefit after a later shift."}
	var now: float=measure(model,record.benefit)
	var change: float=now-float(record.released.value)
	var lower_better: bool=record.benefit.metric=="rework_minutes"
	var target: float=float(record.benefit.target)
	var met: bool=change<=target if lower_better else change>=target
	record.state="reviewed"
	record.review={"minute":int(model.s.minute),"measured_change":snappedf(change,0.01),"target":target,"met":met}
	var text="%s: %s changed by %s against a planned %s — %s." % [record.id,record.benefit.metric.replace("_"," "),str(snappedf(change,0.01)),str(target),"benefit materialised" if met else "benefit not yet materialised"]
	model.log_event(text)
	return {"id":record.id,"met":met,"measured_change":change,"target":target,"text":text}

static func lines(model, record: Dictionary) -> PackedStringArray:
	var out: PackedStringArray=["%s · %s · %s · owner %s" % [record.id,record.title,record.state,record.owner]]
	for gate in gates(model,record): out.append(("✓ " if gate.ready else "✗ ")+gate.evidence)
	if record.has("review"): out.append("Review: change %s vs planned %s · %s" % [str(record.review.measured_change),str(record.review.target),"met" if record.review.met else "not met"])
	return out

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.has(KEY): return true
	var data=state[KEY]
	if not data is Dictionary or not data.get("requests") is Array or data.requests.size()>MAX_REQUESTS or not whole(data.get("next"),1,100000): return false
	var minute: int=int(state.get("minute",0))
	var ids: Dictionary={}
	for record in data.requests:
		if not record is Dictionary or not record.get("id") is String or ids.has(record.id): return false
		ids[record.id]=true
		if record.get("kind") not in KINDS or record.get("state") not in STATES or not text_ok(record.get("title")) or not text_ok(record.get("owner")): return false
		if not record.get("processes") is Array or record.processes.is_empty() or not record.processes.all(func(p): return whole(p,0,63)): return false
		if not whole(record.get("operators_needed"),1,50) or not whole(record.get("created"),0,minute): return false
		if record.get("first_article") not in ["pending","passed","failed"]: return false
		var approvals=record.get("approvals")
		if not approvals is Array or approvals.size()>APPROVERS.size(): return false
		for approval in approvals:
			if not approval is Dictionary or approval.get("role") not in APPROVERS or not text_ok(approval.get("by")) or not whole(approval.get("minute"),0,minute): return false
		if record.state in ["approved","released","reviewed"] and approvals.size()!=APPROVERS.size(): return false
		var training=record.get("training")
		if not training is Array or training.size()>50: return false
		for entry in training:
			if not entry is Dictionary or not text_ok(entry.get("worker")) or not whole(entry.get("stage"),0,63): return false
		var benefit=record.get("benefit")
		if not benefit is Dictionary or benefit.get("metric") not in BENEFITS or not (benefit.get("target") is float or benefit.get("target") is int): return false
		if not record.get("baseline") is Dictionary: return false
		if record.kind=="revision":
			if not text_ok(record.get("item")) or not whole(record.get("from_revision"),1,100000) or not whole(record.get("to_revision"),int(record.from_revision)+1,100000): return false
			if record.get("transition") not in TRANSITION or not whole(record.get("old_stock",0),0,10000000): return false
		elif not record.get("capital_project") is String: return false
		if record.state in ["released","reviewed"] and (not record.get("released") is Dictionary or not whole(record.released.get("minute"),0,minute)): return false
		if record.state=="reviewed" and not record.get("review") is Dictionary: return false
	return true
