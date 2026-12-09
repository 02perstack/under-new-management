extends RefCounted
## #137 (ACC-790): standard cost for an order, frozen before production, reconciled to what the order actually cost.
## Standard = bill of materials at the standard price per unit plus the operation minutes at the crew's average wage.
## Actuals are the order's own records: units issued from lots, material cents issued to work in progress, direct
## labour minutes and wages paid to it. Variances are whole cents, positive adverse:
##   price = actual material cost - actual units x standard price      usage = (actual - standard units) x standard price
##   rate = actual labour cost - actual minutes x standard rate        efficiency = (actual - standard minutes) x standard rate
## The four add up to actual cost - standard cost exactly, so nothing is posted twice: the ledger already holds actuals.
## Optional section `state.standard_costs`.
const Units=preload("res://game/sim/units.gd")
const QuoteModel=preload("res://game/sim/quote_model.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")
const KEY="standard_costs"
const MAX_ORDERS=500
const KINDS=3
const FIELDS=["order","units","prices","minutes","rate","frozen_at"]

static func entry(model, order: int) -> Dictionary:
	for e in model.s.get(KEY,{}).get("orders",[]):
		if int(e.order)==order: return e
	return {}

## Freezes one order's standard before it starts; a frozen standard is never rewritten.
static func freeze(model, order: int) -> String:
	if not model.s.has("business") or order<0 or order>=model.s.jobs.size(): return "Choose an order."
	var job: Dictionary=model.s.jobs[order]
	if not entry(model,order).is_empty(): return "Order %d already has a frozen standard." % (order+1)
	if int(job.get("started",-1))>=0 or OrderStatus.is_finished(job): return "Order %d has started: a standard must be frozen before production." % (order+1)
	if model.s.get(KEY,{}).get("orders",[]).size()>=MAX_ORDERS: return "Too many standards."
	var units: Array=model.order_bill(job).duplicate()
	var prices: Array=[]
	for kind in KINDS: prices.append(int(model.MATERIAL_PRICES[kind])*100)
	var minutes: int=0
	for row in QuoteModel.operation_minutes(model,job): minutes+=int(row.minutes)
	if not model.s.has(KEY): model.s[KEY]={"orders":[]}
	model.s[KEY].orders.append({"order":order,"units":units.slice(0,KINDS),"prices":prices,"minutes":minutes,
		"rate":roundi(QuoteModel.average_wage(model)*100.0),"frozen_at":int(model.s.minute)})
	return "Order %d standard frozen: %d minutes of labour at %d cents a minute." % [order+1,minutes,roundi(QuoteModel.average_wage(model)*100.0)]

## Units drawn per material kind: the lots issued to the order, or the bill when material is bought as it is issued.
static func actual_units(model, job: Dictionary) -> Array:
	var units: Array=[0,0,0]
	if not job.get("material_lots",[]).is_empty():
		for a in job.material_lots: units[int(model.s.supply.lots[a.id].kind)]+=int(a.units)
	else:
		var bill: Array=model.order_bill(job)
		for kind in KINDS: units[kind]=int(bill[kind])
	return units

## The four variances from a standard and the actuals; pure arithmetic so the issue fixtures check it directly.
static func compute(std: Dictionary, actual: Dictionary) -> Dictionary:
	var standard_material: int=0
	var allowed_at_actual: int=0
	var usage: int=0
	for kind in std.units.size():
		standard_material+=int(std.units[kind])*int(std.prices[kind])
		allowed_at_actual+=int(actual.units[kind])*int(std.prices[kind])
		usage+=(int(actual.units[kind])-int(std.units[kind]))*int(std.prices[kind])
	var price: int=int(actual.material_cents)-allowed_at_actual
	var standard_labour: int=int(std.minutes)*int(std.rate)
	var rate: int=int(actual.labour_cents)-int(actual.minutes)*int(std.rate)
	var efficiency: int=(int(actual.minutes)-int(std.minutes))*int(std.rate)
	var rows: Array=[{"name":"material price","cents":price},{"name":"material usage","cents":usage},
		{"name":"labour rate","cents":rate},{"name":"labour efficiency","cents":efficiency}]
	var total: int=price+usage+rate+efficiency
	return {"standard_cents":standard_material+standard_labour,"actual_cents":int(actual.material_cents)+int(actual.labour_cents),
		"rows":rows,"variance_cents":total,"reconciles":total==int(actual.material_cents)+int(actual.labour_cents)-standard_material-standard_labour}

static func kind(cents: int) -> String:
	return "adverse" if cents>0 else ("favourable" if cents<0 else "on standard")

## Variances for a delivered order with a frozen standard, or why there are none.
static func variances(model, order: int) -> Dictionary:
	var std: Dictionary=entry(model,order)
	if std.is_empty(): return {"status":"no_standard"}
	var job: Dictionary=model.s.jobs[order]
	if job.status!="Delivered": return {"status":"in_progress"}
	var result: Dictionary=compute(std,{"units":actual_units(model,job),"material_cents":int(job.get("material_cents",0)),
		"minutes":int(job.get("direct_minutes",0)),"labour_cents":int(job.get("labour_paid_micro",0))/1000000})
	result.status="ok"
	# Opening stock carries no recorded cost, so a price variance on it would only be an artefact.
	result.material_unpriced=int(job.get("material_cents",0))==0 and actual_units(model,job).any(func(u): return int(u)>0)
	for row in result.rows: row.kind=kind(int(row.cents))
	return result

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.has(KEY): return true
	var book=state[KEY]
	if not book is Dictionary or book.size()!=1 or not book.get("orders") is Array or book.orders.size()>MAX_ORDERS: return false
	var seen: Array=[]
	for e in book.orders:
		if not e is Dictionary or e.size()!=FIELDS.size() or not Units.whole(e.get("order"),0,state.get("jobs",[]).size()-1) or e.order in seen: return false
		seen.append(e.order)
		if not e.get("units") is Array or e.units.size()!=KINDS or not e.get("prices") is Array or e.prices.size()!=KINDS: return false
		for kind in KINDS:
			if not Units.whole(e.units[kind],0,1000000) or not Units.whole(e.prices[kind],0,100000000): return false
		if not Units.whole(e.get("minutes"),0,10000000) or not Units.whole(e.get("rate"),0,1000000) or not Units.whole(e.get("frozen_at"),0,2147483647): return false
	return true
