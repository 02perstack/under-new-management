extends RefCounted

## MF-039 (sweep, roadmap 18A, kept unless the owner defers it): a scoped recall drill.
## Starting a drill on a material lot names the decision owner and reason, places the lot on hold
## (simulation.set_material_lot_hold, so linked batches stop at their next stopping point), and
## records the scope from lot genealogy (orders_for_material_lot, split lots): affected stock lots
## with units remaining, affected orders by where they are (not started, in production, staged,
## shipped or delivered, with the customer to notify) and the unaffected open orders that are
## clear to continue. Shipped orders get a notify or retrieve decision. close() applies the
## disposition (scrap remaining stock and remake held batches, or release after a passed sample)
## and reconciles the counts. State: s.recall_drills.

const KEY := "recall_drills"
const DISPOSITIONS := ["scrap_and_remake","release"]
const SHIPPED_ACTIONS := ["notify","retrieve"]
const MAX_DRILLS := 16
const MAX_TEXT := 120

static func text_ok(value) -> bool:
	return value is String and not value.strip_edges().is_empty() and value.length()<=MAX_TEXT and not value.contains("\n")

static func whole(value, low: int, high: int) -> bool:
	return (value is int or value is float) and value>=low and value<=high and floor(value)==value

static func find(model, id: int) -> Dictionary:
	for drill in model.s.get(KEY,[]):
		if int(drill.id)==id: return drill
	return {}

static func bucket(job: Dictionary) -> String:
	match str(job.status):
		"Backlog","Scheduled": return "not_started"
		"Ready to dispatch": return "staged"
		"In transit": return "shipped"
		"Delivered": return "delivered"
		"Consumed": return "consumed"
	return "in_production"

static func scope(model, lot_id: int) -> Dictionary:
	var lots: Array=model.s.supply.lots
	var stock: Array=[]
	for lot in lots:
		if model.lot_descends_from(int(lot.id),lot_id) and int(lot.remaining)>0: stock.append({"lot":int(lot.id),"units":int(lot.remaining)})
	var affected: Array=[]
	var linked: Array=model.orders_for_material_lot(lot_id)
	for id in linked:
		var job: Dictionary=model.s.jobs[id]
		affected.append({"job":int(id),"where":bucket(job),"customer":str(job.get("customer",job.get("name","")))})
	var clear: Array=[]
	for job in model.s.jobs:
		if int(job.id) in linked or job.has("component_for") or job.status in ["Delivered","Consumed"]: continue
		clear.append(int(job.id))
	return {"stock":stock,"affected":affected,"clear":clear}

static func start(model, lot_id: int, owner: String, reason: String) -> Dictionary:
	if not model.s.has("supply") or not model.s.supply.has("lots"): return {"error":"Recall drills trace recorded material lots."}
	var lots: Array=model.s.supply.lots
	if lot_id<0 or lot_id>=lots.size(): return {"error":"Select a recorded lot."}
	if not text_ok(owner) or not model.s.workers.any(func(w): return w.name==owner and not w.has("departed")): return {"error":"Name a current team member as decision owner."}
	if not text_ok(reason): return {"error":"Give the reason for the drill in 1–120 characters."}
	var drills: Array=model.s.get(KEY,[])
	if drills.size()>=MAX_DRILLS: return {"error":"The recall register is full."}
	if drills.any(func(d): return d.state=="active" and int(d.lot)==lot_id): return {"error":"A drill is already open for this lot."}
	if not lots[lot_id].get("held",false): model.set_material_lot_hold(lot_id,true)
	var drill: Dictionary={"id":0 if drills.is_empty() else int(drills.back().id)+1,"lot":lot_id,"owner":owner.strip_edges(),"reason":reason.strip_edges(),
		"started":int(model.s.minute),"state":"active","scope":scope(model,lot_id),"shipped_actions":{}}
	drills.append(drill)
	model.s[KEY]=drills
	var counts: Dictionary=counts_by_where(drill.scope.affected)
	model.log_event("Recall drill %d on lot %d (owner %s): %d lot(s) held, %d affected order(s), %d clear to continue." % [
		int(drill.id)+1,lot_id+1,drill.owner,drill.scope.stock.size(),drill.scope.affected.size(),drill.scope.clear.size()])
	for row in drill.scope.affected:
		model.trace_order(model.s.jobs[int(row.job)],"Recall drill %d: %s." % [int(drill.id)+1,row.where.replace("_"," ")])
	return {"drill":drill,"counts":counts}

static func counts_by_where(rows: Array) -> Dictionary:
	var out: Dictionary={}
	for row in rows: out[row.where]=int(out.get(row.where,0))+1
	return out

static func decide_shipped(model, id: int, job: int, action: String) -> String:
	var drill: Dictionary=find(model,id)
	if drill.is_empty() or drill.state!="active": return "Select an open recall drill."
	if action not in SHIPPED_ACTIONS: return "Notify the customer or retrieve the goods."
	if not drill.scope.affected.any(func(r): return int(r.job)==job and r.where in ["shipped","delivered"]): return "Choose a shipped or delivered order in this drill's scope."
	drill.shipped_actions[str(job)]=action
	model.trace_order(model.s.jobs[job],"Recall drill %d: customer %s." % [int(id)+1,"notified" if action=="notify" else "asked to return the goods"])
	return ""

## Apply the disposition and reconcile. Release needs the lot's follow-up sample to pass first.
static func close(model, id: int, disposition: String, note: String) -> Dictionary:
	var drill: Dictionary=find(model,id)
	if drill.is_empty() or drill.state!="active": return {"error":"Select an open recall drill."}
	if disposition not in DISPOSITIONS: return {"error":"Close with scrap_and_remake or release."}
	if not text_ok(note): return {"error":"Record the decision in 1–120 characters."}
	var pending: Array=drill.scope.affected.filter(func(r): return r.where in ["shipped","delivered"] and not drill.shipped_actions.has(str(r.job)))
	if not pending.is_empty(): return {"error":"Decide notify or retrieve for %d shipped order(s) first." % pending.size()}
	var result: Dictionary={"scrapped_units":0,"remade":[],"released":false,"left_on_hold":[]}
	if disposition=="release":
		var message: String=model.set_material_lot_hold(int(drill.lot),false)
		if model.s.supply.lots[int(drill.lot)].get("held",false): return {"error":message}
		result.released=true
	else:
		for row in drill.scope.stock:
			var lot: Dictionary=model.s.supply.lots[int(row.lot)]
			if lot.get("held",false) and int(lot.remaining)>0:
				var before: int=int(lot.remaining)
				var message: String=model.scrap_held_stock(int(row.lot))
				if int(lot.remaining)==0: result.scrapped_units+=before
				else: result.left_on_hold.append(message)
		for row in drill.scope.affected:
			if row.where in ["in_production","staged"]:
				var message: String=model.remake_held_batch(int(row.job))
				if message.begins_with("Held batch scrapped"): result.remade.append(int(row.job))
				else: result.left_on_hold.append("#%02d: %s" % [int(row.job)+1,message])
	drill.state="closed"
	drill.closed={"minute":int(model.s.minute),"disposition":disposition,"note":note.strip_edges(),"scrapped_units":int(result.scrapped_units),
		"remade":result.remade.duplicate(),"released":result.released}
	result.text="Recall drill %d closed by %s: %s. %d unit(s) scrapped, %d batch(es) remade, %d order(s) were clear to continue%s." % [
		int(id)+1,drill.owner,disposition.replace("_"," "),int(result.scrapped_units),result.remade.size(),drill.scope.clear.size(),
		"" if result.left_on_hold.is_empty() else "; %d item(s) still on hold" % result.left_on_hold.size()]
	model.log_event(result.text)
	return result

static func lines(_model, drill: Dictionary) -> PackedStringArray:
	var out: PackedStringArray=["Recall drill %d · lot %d · owner %s · %s" % [int(drill.id)+1,int(drill.lot)+1,drill.owner,drill.state]]
	for row in drill.scope.stock: out.append("Stock · lot %d · %d units held" % [int(row.lot)+1,int(row.units)])
	for row in drill.scope.affected:
		var action: String=drill.shipped_actions.get(str(row.job),"")
		out.append("Order #%02d · %s%s" % [int(row.job)+1,row.where.replace("_"," "),(" · "+action) if action!="" else ""])
	out.append("%d unaffected order(s) clear to continue" % drill.scope.clear.size())
	return out

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var drills=state[KEY]
	if not drills is Array or drills.size()>MAX_DRILLS: return false
	var minute: int=int(state.get("minute",0))
	var lots: int=state.get("supply",{}).get("lots",[]).size()
	var jobs: int=state.get("jobs",[]).size()
	var last: int=-1
	for drill in drills:
		if not drill is Dictionary or not whole(drill.get("id"),last+1,100000): return false
		last=int(drill.id)
		if not whole(drill.get("lot"),0,lots-1) or not text_ok(drill.get("owner")) or not text_ok(drill.get("reason")): return false
		if not whole(drill.get("started"),0,minute) or drill.get("state") not in ["active","closed"]: return false
		var sc=drill.get("scope")
		if not sc is Dictionary or not sc.get("stock") is Array or not sc.get("affected") is Array or not sc.get("clear") is Array: return false
		for row in sc.stock:
			if not row is Dictionary or not whole(row.get("lot"),0,lots-1) or not whole(row.get("units"),0,10000000): return false
		for row in sc.affected:
			if not row is Dictionary or not whole(row.get("job"),0,jobs-1) or not row.get("where") is String: return false
		for job in sc.clear:
			if not whole(job,0,jobs-1): return false
		var actions=drill.get("shipped_actions")
		if not actions is Dictionary: return false
		for key in actions:
			if actions[key] not in SHIPPED_ACTIONS: return false
		if drill.state=="closed":
			var closed=drill.get("closed")
			if not closed is Dictionary or closed.get("disposition") not in DISPOSITIONS or not whole(closed.get("minute"),int(drill.started),minute): return false
	return true
