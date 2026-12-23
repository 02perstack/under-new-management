extends RefCounted
## #544: the customers a recall reaches after the goods have left. Two recalls use it:
##   "lot"     a material lot on hold in any business or site (supply.lots); a ref is an order id;
##   "recall"  a supplier recall in a site with an inventory ledger; a ref is a shipped lot id.
## Only what each customer was told, and when, is stored: record.notices[ref] = [{minute, told, held, checked, failures}].
## Units, refunds and replacements are read from the orders and lots, so they cannot disagree with them.
## Nothing here changes a customer's standing: refunds and deliveries do that through their own rules.

const Inventory=preload("res://game/sim/inventory_policy.gd")
const Returns=preload("res://game/sim/returns.gd")
## What makes an order the same product; its progress, price, date and packing are its own.
const SAME_PRODUCT=["name","customer","sector","units","spec","bom","route","product","material","operation_minutes","recipe_snapshot","package","workpiece","payment_term"]

static func record(model, kind: String, id: int) -> Dictionary:
	var book: Array=model.s.get("supply",{}).get("lots",[]) if kind=="lot" else model.s.get(Inventory.KEY,{}).get("recalls",[])
	return book[id] if id>=0 and id<book.size() else {}

static func label(model, kind: String, id: int) -> String:
	return str(id+1) if kind=="lot" else str(record(model,kind,id).supplier_lot)

## What is known now: whether the goods are still held, and how many units were checked and failed.
static func facts(model, kind: String, id: int) -> Dictionary:
	var entry: Dictionary=record(model,kind,id)
	if kind=="lot":
		var review: Dictionary=entry.get("sample_review",{})
		return {"held":model.held_lot_ancestor(entry)>=0,"checked":int(review.get("checked",0)),"failures":int(review.get("failures",0))}
	var found: Dictionary={"held":true,"checked":0,"failures":0}
	var ledger: Dictionary=model.s[Inventory.KEY]
	for lot_id in Inventory.affected_lots(ledger,entry.supplier,entry.supplier_lot):
		var lot: Dictionary=ledger.lots[lot_id]
		if not lot.has("graded_by"): continue
		found.checked+=int(lot.quantity)
		if lot.get("reason","") in Inventory.FAULT_GRADES: found.failures+=int(lot.quantity)
	return found

static func stage(known: Dictionary) -> String:
	if not known.held: return "clear"
	if known.checked==0: return "unknown"
	return "fault" if known.failures>0 else "no_fault"

## Whether the order as it was shipped holds the lot; a batch scrapped before shipping does not count.
static func holds_lot(model, job: Dictionary, lot_id: int) -> bool:
	return job.get("material_lots",[]).any(func(entry): return model.lot_descends_from(int(entry.id),lot_id)) \
		or job.get("components",[]).any(func(child): return holds_lot(model,model.s.jobs[int(child)],lot_id))

## One row for each affected order or shipment that left the site: units = returned + replaced + out.
## shortcut: a mixed order counts whole, and one sent in packages counts whole once the first leaves; packages record no units.
static func rows(model, kind: String, id: int) -> Array:
	var found: Array=[]
	if record(model,kind,id).is_empty(): return found
	if kind=="lot":
		for job in model.s.jobs:
			if job.status not in ["In transit","Delivered"] and job.get("partial_departures",[]).is_empty() or not holds_lot(model,job,id): continue
			var units: int=int(job.get("units",2))
			var returned: int=units if job.has("returned_at") else mini(units,desk_returns(model,job))
			var swap: Dictionary=model.s.jobs[int(job.replaced_by)] if job.has("replaced_by") else {}
			var replaced: int=units-returned if swap.get("status","")=="Delivered" else 0
			found.append({"ref":int(job.id),"order":int(job.id),"customer":str(job.get("customer","")),"shipment":"","item":"","units":units,"returned":returned,
				"replaced":replaced,"out":units-returned-replaced,"arrived":job.status=="Delivered","pending":not swap.is_empty() and replaced==0})
		return found
	var ledger: Dictionary=model.s[Inventory.KEY]
	var recall: Dictionary=record(model,kind,id)
	for lot_id in Inventory.affected_lots(ledger,recall.supplier,recall.supplier_lot):
		var lot: Dictionary=ledger.lots[lot_id]
		if lot.state!="shipped": continue
		var order: int=int(lot.get("order",-1))
		for job in model.s.jobs:
			if order<0 and job.get("ledger_item","")==lot.item and job.get("shipments",[]).any(func(entry): return entry.id==lot.shipment): order=int(job.id)
		var returned: int=Inventory.returned_from(ledger,lot_id)
		var replaced: int=Inventory.replaced_for(ledger,lot_id)
		found.append({"ref":lot_id,"order":order,"customer":str(model.s.jobs[order].get("customer","")) if order>=0 and order<model.s.jobs.size() else "","shipment":str(lot.shipment),
			"item":str(lot.item),"units":int(lot.quantity),"returned":returned,"replaced":replaced,"out":int(lot.quantity)-returned-replaced,"arrived":true,"pending":false})
	return found

static func desk_returns(model, job: Dictionary) -> int:
	var total: int=0
	for case in model.s.get("outbound",{}).get("returns",[]):
		if case.order==job.get("outbound_order",""): total+=int(case.qty)
	return total

static func totals(found: Array) -> Dictionary:
	var sum: Dictionary={"units":0,"returned":0,"replaced":0,"out":0}
	for row in found:
		for key in sum: sum[key]+=int(row[key])
	return sum

static func row_for(model, kind: String, id: int, ref: int) -> Dictionary:
	for row in rows(model,kind,id):
		if row.ref==ref: return row
	return {}

static func notices(model, kind: String, id: int, ref: int) -> Array:
	return record(model,kind,id).get("notices",{}).get(str(ref),[])

## The last thing this customer was told, or {}.
static func last_told(model, kind: String, id: int, ref: int) -> Dictionary:
	var told: Array=notices(model,kind,id,ref).filter(func(entry): return entry.told)
	return {} if told.is_empty() else told.back()

static func same_facts(entry: Dictionary, known: Dictionary) -> bool:
	return known.keys().all(func(key): return entry[key]==known[key])

## Why this customer cannot be told (or, with `tell` false, why waiting cannot be recorded); "" when it can.
static func notice_issue(model, kind: String, id: int, ref: int, tell: bool) -> String:
	if row_for(model,kind,id,ref).is_empty(): return "No shipped units of this lot went to that customer."
	if record(model,kind,id).get("trigger","")=="drill": return "This is a drill. No customer is told."
	var known: Dictionary=facts(model,kind,id)
	var told: Dictionary=last_told(model,kind,id,ref)
	var said: Array=notices(model,kind,id,ref)
	if told.is_empty() and not known.held: return "The lot is released, so there is nothing to tell this customer."
	if said.size()>=Inventory.MAX_NOTICES: return "The message log for this customer is full."
	if tell: return "This customer already knows everything recorded so far." if not told.is_empty() and same_facts(told,known) else ""
	if not told.is_empty(): return "This customer has already been told."
	return "You are already waiting for more facts." if not said.is_empty() and same_facts(said.back(),known) else ""

## Tells one customer what is known now, or records the choice to wait. Returns why not, or "".
static func decide(model, kind: String, id: int, ref: int, tell: bool) -> String:
	var issue: String=notice_issue(model,kind,id,ref,tell)
	if not issue.is_empty(): return issue
	var known: Dictionary=facts(model,kind,id)
	var row: Dictionary=row_for(model,kind,id,ref)
	record(model,kind,id).get_or_add("notices",{}).get_or_add(str(ref),[]).append({"minute":int(model.s.minute),"told":tell}.merged(known))
	var name: String=label(model,kind,id)
	var text: String="Waiting for more facts before telling the customer about lot %s." % name
	if tell:
		match stage(known):
			"unknown": text="Customer told that lot %s is on hold and the cause is not known: set the goods aside." % name
			"fault": text="Customer told that lot %s failed %d of %d checks: stop using the goods." % [name,known.failures,known.checked]
			"no_fault": text="Customer told that %d checked units of lot %s had no fault and it is still on hold: keep the goods aside." % [known.checked,name]
			_: text="Customer told that lot %s is released: the goods can be used." % name
	note(model,row,text)
	return ""

static func note(model, row: Dictionary, text: String) -> void:
	if row.order>=0: model.trace_order(model.s.jobs[row.order],text)
	if row.shipment.is_empty(): model.log_event("Order %02d: %s" % [row.order+1,text])
	else: model.log_event("Shipment %s: %s" % [row.shipment,text])

## Why the goods cannot be taken back or replaced yet; "" when they can.
static func remedy_issue(model, kind: String, id: int, ref: int) -> String:
	var row: Dictionary=row_for(model,kind,id,ref)
	if row.is_empty(): return "No shipped units of this lot went to that customer."
	if last_told(model,kind,id,ref).is_empty(): return "Tell the customer first."
	if not facts(model,kind,id).held: return "The lot is released: the goods can be used."
	if not row.arrived: return "The goods have not arrived yet."
	if row.pending: return "A replacement is already on its way."
	return "Nothing from this lot is still with that customer." if row.out<1 else ""

## Sends replacements at no charge. A business makes a new order for the same product; a site with an inventory ledger
## ships unaffected finished stock, as much as there is. Returns {"error"} or {"order"} or {"lot"}.
static func replace(model, kind: String, id: int, ref: int) -> Dictionary:
	var issue: String=remedy_issue(model,kind,id,ref)
	if not issue.is_empty(): return {"error":issue}
	var row: Dictionary=row_for(model,kind,id,ref)
	if kind=="recall":
		var sent: Dictionary=Inventory.replace_shipped(model.s[Inventory.KEY],ref,int(model.s.minute))
		if not sent.has("error"): note(model,row,"%d replacement units sent at no charge." % int(sent.lot.quantity))
		return sent
	if not model.is_business(): return {"error":"This site runs one shift, so it cannot make a replacement order."}
	var job: Dictionary=model.s.jobs[ref]
	if job.has("components"): return {"error":"An assembly built from separate parts cannot be reordered here. Refund it instead."}
	if row.returned>0: return {"error":"Part of this order came back through the outbound desk; settle it there."}
	var fresh: Dictionary=model.new_order(model.s.jobs.size(),0)
	for key in SAME_PRODUCT:
		if job.has(key): fresh[key]=job[key].duplicate(true) if job[key] is Array or job[key] is Dictionary else job[key]
	fresh.merge({"price":0,"due":int(model.s.minute)+Returns.REPLACEMENT_LEAD,"replaces":ref},true)
	if fresh.has("route"):
		fresh.route_index=0
		fresh.stage=fresh.route[0]
	model.s.jobs.append(fresh)
	job.replaced_by=int(fresh.id)
	note(model,row,"Replacement order %02d raised at no charge." % (int(fresh.id)+1))
	model.trace_order(fresh,"Replaces order %02d at no charge." % (ref+1))
	return {"order":fresh}

## What this recall's refunds and replacements have cost so far, in cents.
static func costs(model, kind: String, id: int) -> Dictionary:
	var sum: Dictionary={"refunds":0,"replacements":0}
	for row in rows(model,kind,id):
		if kind=="lot":
			var job: Dictionary=model.s.jobs[row.ref]
			if job.has("returned_at"): sum.refunds+=int(job.price)*100
			if job.has("replaced_by"): sum.replacements+=int(model.s.jobs[int(job.replaced_by)].get("cost_cents",0))
			continue
		sum.replacements+=row.replaced*int(model.s[Inventory.KEY].items[row.item].get("unit_value",0))*100
		if row.order<0: continue
		for shipment in model.s.jobs[row.order].get("shipments",[]):
			if shipment.id==row.shipment: sum.refunds+=int(shipment.get("value",shipment.amount))*int(shipment.get("credited_units",0))/int(shipment.units)*100
	return sum
