extends RefCounted
## Delivery exceptions and returns (MF-021). Model only; surfaced in 15B. A case is opened against a
## customer order and the shipped load that carried it (damage, refusal, wrong address, wrong order or
## a customer return). It is received back (with its return freight and who pays it), inspected,
## dispositioned by an authorised person (restock, rework or scrap) and resolved by a credit or a
## replacement order. Cases live in `state.outbound.returns`; credits reduce the order's invoice.

const KINDS=["damage","refusal","wrong_address","wrong_order","return"]
const STATES=["open","received","inspected","dispositioned","resolved"]
const RESULTS=["good","damaged","wrong_item"]
const ACTIONS=["restock","rework","scrap"]
const PAYERS=["us","customer","carrier"]
const RESOLUTIONS=["credit","replacement"]
const MAX_CASES=256

static func whole(value, low: int, high: int) -> bool:
	return (value is int or (value is float and is_finite(value) and value==floorf(value))) and value>=low and value<=high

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

## Open a case tied to the customer and the shipped load. {"case"} or {"error"}.
static func open_case(plan: Dictionary, pk: Dictionary, kind: String, shipment_id: String, order_id: String, qty: int, minute: int) -> Dictionary:
	if kind not in KINDS: return {"error":"Return kind must be %s." % ", ".join(KINDS)}
	var shipment: Dictionary=find(plan.shipments,shipment_id)
	if shipment.is_empty() or shipment.state not in ["departed","delivered","refused"]: return {"error":"Shipment %s has not left the site." % shipment_id}
	if kind=="refusal" and shipment.state!="refused": return {"error":"Shipment %s was not refused." % shipment.id}
	var order: Dictionary=find(plan.orders,order_id)
	if order.is_empty(): return {"error":"Unknown order %s." % order_id}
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

## Credit the order at its unit price, or raise a no-charge replacement order due `lead` minutes later.
static func resolve(plan: Dictionary, case_id: String, kind: String, minute: int, lead: int=480) -> String:
	var case: Dictionary=step(plan,case_id,"dispositioned")
	if case.has("error"): return case.error
	if kind not in RESOLUTIONS: return "Resolve a return with %s." % ", ".join(RESOLUTIONS)
	var order: Dictionary=find(plan.orders,case.order)
	if kind=="credit":
		case.resolution={"kind":"credit","amount":int(case.qty)*int(order.price),"order":"","minute":minute}
	else:
		if plan.orders.size()>=256: return "The order list is full."
		var replacement: Dictionary={"id":"%s-%s" % [order.id,case.id],"customer":order.customer,"item":order.item,"qty":int(case.qty),
			"ready":0,"due":minute+lead,"price":0,"replaces":case.id}
		plan.orders.append(replacement)
		case.resolution={"kind":"replacement","amount":0,"order":replacement.id,"minute":minute}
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
	if not whole(case.get("qty"),1,100000) or not whole(case.get("opened_at"),0,2147483647) or not whole(case.get("return_freight"),0,10000000):
		return "Return %s needs a quantity, an opening minute and its freight." % case.id
	for field in ["inspection","disposition","resolution"]:
		if not case.get(field) is Dictionary: return "Return %s %s must be an object." % [case.id,field]
	var stage: int=STATES.find(case.state)
	if (stage>=1)!=(case.get("freight_payer") in PAYERS): return "Return %s freight payer does not match its state." % case.id
	if (stage>=2)!=(case.inspection.get("result") in RESULTS): return "Return %s inspection does not match its state." % case.id
	if (stage>=3)!=(case.disposition.get("action") in ACTIONS): return "Return %s disposition does not match its state." % case.id
	if stage>=3 and case.disposition.get("by") not in plan.authorisers: return "Return %s was dispositioned by someone not authorised." % case.id
	if (stage>=4)!=(case.resolution.get("kind") in RESOLUTIONS): return "Return %s resolution does not match its state." % case.id
	if stage>=4 and not whole(case.resolution.get("amount"),0,1000000000): return "Return %s resolution needs an amount." % case.id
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
