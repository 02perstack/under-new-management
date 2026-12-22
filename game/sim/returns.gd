extends RefCounted
const Units=preload("res://game/sim/units.gd")
## Delivery exceptions and returns (MF-021). A case is opened against a
## customer order and the shipped load that carried it (damage, refusal, wrong address, wrong order or
## a customer return). It is received back (with its return freight and who pays it), inspected,
## dispositioned by an authorised person (restock, rework or scrap) and resolved by a credit or a
## replacement order. Cases live in `state.outbound.returns`; credits reduce the order's invoice.

const KINDS=["damage","refusal","wrong_address","wrong_order","return"]
const STATES=["open","received","inspected","dispositioned","resolved"]
const RESULTS=["good","damaged","wrong_item"]
const ACTIONS=["restock","rework","scrap"]
const PAYERS=["us","customer","carrier"]
const RESOLUTIONS=["credit","replacement","repair"]
const MAX_CASES=256
## #1273 after-sales obligation recorded at delivery: repair is offered for faults called in within this window,
## and a case answered within RESPONSE_MINUTES of the call keeps the promise.
const SUPPORT_MINUTES=2400
const RESPONSE_MINUTES=480
const REPAIR_MINUTES=12
const REPLACE_MINUTES=30
const MATERIAL_SHARE=0.35
## Minutes a no-charge repair or replacement is promised in.
const REPLACEMENT_LEAD=480

static func find(records: Array, id: String) -> Dictionary:
	for record in records:
		if record is Dictionary and record.get("id")==id: return record
	return {}

static func returned_qty(plan: Dictionary, order_id: String, shipment_id: String) -> int:
	var total: int=0
	for case in plan.returns:
		if case.order==order_id and case.shipment==shipment_id: total+=int(case.qty)
	return total

static func note(case: Dictionary, minute: int, text: String) -> void:
	case.history.append({"minute":minute,"event":text})

## Record the obligation on every paid order a proof of delivery accepted units for.
static func record_support(plan: Dictionary, accepted: Dictionary, minute: int) -> void:
	for order_id in accepted:
		var order: Dictionary=find(plan.orders,order_id)
		if not order.is_empty() and int(accepted[order_id])>0 and int(order.price)>0: order.support={"until":minute+SUPPORT_MINUTES}

static func covered(plan: Dictionary, case: Dictionary) -> bool:
	return int(case.opened_at)<=int(find(plan.orders,case.order).get("support",{}).get("until",-1))

## Repair, replace or credit for one case, each with the labour minutes, the cost to us and why it is refused.
static func options(plan: Dictionary, case_id: String, wage: float) -> Array:
	var case: Dictionary=find(plan.returns,case_id)
	if case.is_empty(): return []
	var value: int=int(case.qty)*int(find(plan.orders,case.order).price)
	var repair_reason: String=""
	if not covered(plan,case): repair_reason="No support obligation covers this case."
	elif case.disposition.get("action","")!="rework": repair_reason="Only goods dispositioned for rework can be repaired."
	var repair: int=REPAIR_MINUTES*int(case.qty)
	var replace: int=REPLACE_MINUTES*int(case.qty)
	return [{"kind":"repair","minutes":repair,"cost":roundi(repair*wage),"reason":repair_reason},
		{"kind":"replacement","minutes":replace,"cost":roundi(replace*wage+value*MATERIAL_SHARE),"reason":""},
		{"kind":"credit","minutes":0,"cost":value,"reason":""}]

## How this customer's resolved, covered cases were answered.
static func support_record(plan: Dictionary, customer: String) -> Dictionary:
	var record: Dictionary={"met":0,"late":0}
	for case in plan.returns:
		if case.customer!=customer or case.state!="resolved" or not covered(plan,case): continue
		record["met" if int(case.resolution.minute)-int(case.opened_at)<=RESPONSE_MINUTES else "late"]+=1
	return record

## The floor's whole-order refund and the desk's cases must not both pay for the same goods.
## shortcut: blocks by whole order, not by quantity; split it if orders are ever refunded in part on the floor.
static func floor_return_issue(plan: Dictionary, order_id: String) -> String:
	if plan.get("returns",[]).any(func(case): return case.order==order_id):
		return "Order %s has a return case on the outbound desk; settle it there." % order_id
	return ""

static func mark_floor_return(plan: Dictionary, order_id: String) -> void:
	var order: Dictionary=find(plan.get("orders",[]),order_id)
	if not order.is_empty(): order.refunded_on_floor=true

## Open a case tied to the customer and the shipped load. {"case"} or {"error"}.
static func open_case(plan: Dictionary, pk: Dictionary, kind: String, shipment_id: String, order_id: String, qty: int, minute: int) -> Dictionary:
	if kind not in KINDS: return {"error":"Return kind must be %s." % ", ".join(KINDS)}
	var shipment: Dictionary=find(plan.shipments,shipment_id)
	if shipment.is_empty() or shipment.state not in ["departed","delivered","refused"]: return {"error":"Shipment %s has not left the site." % shipment_id}
	if kind=="refusal" and shipment.state!="refused": return {"error":"Shipment %s was not refused." % shipment.id}
	var order: Dictionary=find(plan.orders,order_id)
	if order.is_empty(): return {"error":"Unknown order %s." % order_id}
	if order.get("refunded_on_floor",false): return {"error":"Order %s was already refunded on the floor." % order.id}
	var load_id: String=""
	var shipped: int=0
	for id in shipment.loads:
		var carried: Dictionary=find(pk.loads,id)
		for line in carried.contents:
			if line.order==order_id:
				shipped+=int(line.qty)
				if load_id.is_empty(): load_id=carried.id
	if shipped==0: return {"error":"Shipment %s did not carry order %s." % [shipment.id,order_id]}
	var left: int=shipped-returned_qty(plan,order_id,shipment.id)
	if qty<1 or qty>left: return {"error":"Order %s has %d units on shipment %s that can be returned." % [order_id,left,shipment.id]}
	if plan.returns.size()>=MAX_CASES: return {"error":"The return list is full."}
	var case: Dictionary={"id":"RMA-%04d" % int(plan.next_return),"kind":kind,"customer":order.customer,"order":order.id,"shipment":shipment.id,
		"load":load_id,"qty":qty,"opened_at":minute,"state":"open","return_freight":0,"freight_payer":"","inspection":{},"disposition":{},"resolution":{},"history":[]}
	note(case,minute,"opened: %s" % kind)
	plan.next_return=int(plan.next_return)+1
	plan.returns.append(case)
	var unit_load: Dictionary=find(pk.loads,load_id)
	if not unit_load.is_empty() and unit_load.state!="returned":
		unit_load.state="returned"
		unit_load.history.append({"minute":minute,"event":"returned","note":case.id})
	plan.events.append({"minute":minute,"ref":load_id,"event":"returned"})
	return {"case":case}

static func step(plan: Dictionary, case_id: String, expected: String) -> Dictionary:
	var case: Dictionary=find(plan.returns,case_id)
	if case.is_empty(): return {"error":"Unknown return %s." % case_id}
	if case.state!=expected: return {"error":"Return %s is %s, not %s." % [case.id,case.state,expected]}
	return case

## The goods arrive back; record the return freight and who bears it.
static func receive(plan: Dictionary, case_id: String, minute: int, freight: int, payer: String) -> String:
	var case: Dictionary=step(plan,case_id,"open")
	if case.has("error"): return case.error
	if payer not in PAYERS or freight<0: return "Return freight needs a cost and a payer (%s)." % ", ".join(PAYERS)
	case.return_freight=freight
	case.freight_payer=payer
	case.state="received"
	note(case,minute,"received")
	return ""

static func inspect(plan: Dictionary, case_id: String, result: String, inspector: String, minute: int) -> String:
	var case: Dictionary=step(plan,case_id,"received")
	if case.has("error"): return case.error
	if result not in RESULTS: return "Inspection result must be %s." % ", ".join(RESULTS)
	if not inspector is String or inspector.strip_edges().is_empty(): return "Inspection needs an inspector."
	case.inspection={"result":result,"by":inspector,"minute":minute}
	case.state="inspected"
	note(case,minute,"inspected: %s" % result)
	return ""

## Only a listed authoriser may disposition; damaged or wrong goods cannot be restocked.
static func disposition(plan: Dictionary, case_id: String, action: String, authorised_by: String, minute: int) -> String:
	var case: Dictionary=step(plan,case_id,"inspected")
	if case.has("error"): return case.error
	if action not in ACTIONS: return "Disposition must be %s." % ", ".join(ACTIONS)
	if authorised_by not in plan.authorisers: return "%s is not authorised to disposition returns." % authorised_by
	if action=="restock" and case.inspection.result!="good": return "Inspection found the goods %s; they cannot be restocked." % case.inspection.result.replace("_"," ")
	case.disposition={"action":action,"by":authorised_by,"minute":minute}
	case.state="dispositioned"
	note(case,minute,"dispositioned: %s" % action)
	return ""

## Credit the order at its unit price, or raise a no-charge repair or replacement order due `lead` minutes later.
static func resolve(plan: Dictionary, case_id: String, kind: String, minute: int, lead: int=REPLACEMENT_LEAD) -> String:
	var case: Dictionary=step(plan,case_id,"dispositioned")
	if case.has("error"): return case.error
	if kind not in RESOLUTIONS: return "Resolve a return with %s." % ", ".join(RESOLUTIONS)
	var order: Dictionary=find(plan.orders,case.order)
	if kind=="repair":
		var reason: String=options(plan,case_id,0.0)[0].reason
		if not reason.is_empty(): return reason
	if kind=="credit":
		case.resolution={"kind":"credit","amount":int(case.qty)*int(order.price),"order":"","minute":minute}
	else:
		if plan.orders.size()>=256: return "The order list is full."
		var replacement: Dictionary={"id":"%s-%s" % [order.id,case.id],"customer":order.customer,"item":order.item,"qty":int(case.qty),
			"ready":0,"due":minute+lead,"price":0,"replaces":case.id}
		plan.orders.append(replacement)
		case.resolution={"kind":kind,"amount":0,"order":replacement.id,"minute":minute}
	case.state="resolved"
	note(case,minute,"resolved: %s" % kind)
	return ""

## Replacement, credit and freight (outbound, return and replacement) for one case, tied back to the customer, order, shipment and load.
static func reconcile(plan: Dictionary, pk: Dictionary, case_id: String) -> Dictionary:
	var case: Dictionary=find(plan.returns,case_id)
	if case.is_empty(): return {}
	var shipment: Dictionary=find(plan.shipments,case.shipment)
	var outbound: int=int(shipment.get("freight_cost",0))
	var replacement_freight: int=0
	var replacement_order: String=case.resolution.get("order","")
	if not replacement_order.is_empty():
		for other in plan.shipments:
			var carries: bool=false
			for id in other.loads:
				for line in find(pk.loads,id).get("contents",[]):
					if line.order==replacement_order: carries=true
			if carries: replacement_freight+=int(other.freight_cost)
	var ours: int=int(case.return_freight) if case.freight_payer=="us" else 0
	return {"case":case.id,"customer":case.customer,"order":case.order,"shipment":case.shipment,"load":case.load,"qty":int(case.qty),
		"disposition":case.disposition.get("action",""),"credit":int(case.resolution.get("amount",0)) if case.resolution.get("kind","")=="credit" else 0,
		"replacement_order":replacement_order,"outbound_freight":outbound,"return_freight":int(case.return_freight),"freight_payer":case.freight_payer,
		"freight_cost_to_us":ours+replacement_freight,"state":case.state}

static func case_issue(case, plan: Dictionary, seen: Array) -> String:
	if not case is Dictionary or not case.get("id") is String or not case.id.begins_with("RMA-") or case.id in seen: return "Each return needs a unique id."
	seen.append(case.id)
	if case.get("kind") not in KINDS or case.get("state") not in STATES: return "Return %s has an unknown kind or state." % case.id
	var shipment: Dictionary=find(plan.shipments,str(case.get("shipment")))
	var order: Dictionary=find(plan.orders,str(case.get("order")))
	if shipment.is_empty() or order.is_empty() or order.customer!=case.get("customer") or not case.get("load") is String: return "Return %s must name its customer, order, shipment and load." % case.id
	if not case.load in shipment.loads: return "Return %s load is not on its shipment." % case.id
	if not Units.whole(case.get("qty"),1,100000) or not Units.whole(case.get("opened_at"),0,2147483647) or not Units.whole(case.get("return_freight"),0,10000000):
		return "Return %s needs a quantity, an opening minute and its freight." % case.id
	for field in ["inspection","disposition","resolution"]:
		if not case.get(field) is Dictionary: return "Return %s %s must be an object." % [case.id,field]
	var stage: int=STATES.find(case.state)
	if (stage>=1)!=(case.get("freight_payer") in PAYERS): return "Return %s freight payer does not match its state." % case.id
	if (stage>=2)!=(case.inspection.get("result") in RESULTS): return "Return %s inspection does not match its state." % case.id
	if (stage>=3)!=(case.disposition.get("action") in ACTIONS): return "Return %s disposition does not match its state." % case.id
	if stage>=3 and case.disposition.get("by") not in plan.authorisers: return "Return %s was dispositioned by someone not authorised." % case.id
	if (stage>=4)!=(case.resolution.get("kind") in RESOLUTIONS): return "Return %s resolution does not match its state." % case.id
	if stage>=4 and not Units.whole(case.resolution.get("amount"),0,1000000000): return "Return %s resolution needs an amount." % case.id
	if not case.get("history") is Array: return "Return %s needs a history." % case.id
	return ""

static func cases_issue(plan: Dictionary) -> String:
	if plan.returns.size()>MAX_CASES: return "Provide at most %d returns." % MAX_CASES
	var seen: Array=[]
	for case in plan.returns:
		var issue: String=case_issue(case,plan,seen)
		if not issue.is_empty(): return issue
		if int(case.id.substr(4))>=int(plan.next_return): return "Return %s is newer than next_return." % case.id
	return ""
