extends RefCounted
## #1294: a short recovery plan over the cash outlook's dated payments and receipts, using existing commands only. Wages
## and safety spending are never an action. The lowest cash actually reached is tracked until the planned shift ends.
const CashOutlook=preload("res://game/sim/cash_outlook.gd")
const Units=preload("res://game/sim/units.gd")
const KEY="turnaround"
const EARLY_TERMS=1

## Dated receipts (positive) and payments (negative) still to come; wages and carrying run minute by minute to close.
static func obligations(model) -> Array:
	var forecast: Dictionary=CashOutlook.forecast(model)
	if forecast.is_empty(): return []
	var rows: Array=[]
	for receipt in forecast.scheduled_receipts: rows.append({"minute":int(receipt.minute),"kind":"receipt","amount":float(receipt.amount)})
	for payment in forecast.payments: rows.append({"minute":int(payment.get("minute",forecast.end)),"kind":payment.kind,"amount":-float(payment.amount)})
	rows.sort_custom(func(a,b): return a.minute<b.minute or (a.minute==b.minute and a.kind<b.kind))
	return rows

## The actions open now, as ids: each maps to a command the game already has.
static func actions(model) -> Array:
	var out: Array=[]
	if not model.s.has("finance") or model.shift_ended(): return out
	for index in model.s.stations.size():
		var station: Dictionary=model.s.stations[index]
		if station.has("planned_service") and model.active_safety_hold(station).is_empty(): out.append("defer_service:%d" % index)
	var business: Dictionary=model.s.business
	if int(business.get("purchase_limit",0))>0 and int(business.get("lead",-1))>=0: out.append("stop_purchasing")
	if not model.customer_terms_label().is_empty() and int(business.get("customer_terms",0))!=EARLY_TERMS: out.append("early_terms")
	if CashOutlook.bridge_offered(model): out.append("bridge")
	if model.campaign_cash_blocker()=="recovery": out.append("lender_plan")
	return out

static func low_cents(model) -> int:
	return roundi(float(CashOutlook.forecast(model).low)*100.0)

static func choose(model, id: String) -> String:
	if id=="cut_wages": return "Wages cannot be cut to close a shortfall."
	if id=="cut_safety" or (id.begins_with("defer_service:") and id not in actions(model)): return "Safety spending and safety holds cannot be cut to close a shortfall."
	if id not in actions(model): return "That action is not open now."
	var before: int=low_cents(model)
	var said: String=""
	match id.get_slice(":",0):
		"defer_service": said=model.cancel_station_service(int(id.get_slice(":",1)))
		"stop_purchasing":
			for step in model.LEAD_PURCHASE_LIMITS.size():
				if int(model.s.business.get("purchase_limit",0))>0: said=model.change_purchase_limit()
		"early_terms":
			for step in model.CUSTOMER_TERMS.size():
				if int(model.s.business.get("customer_terms",0))!=EARLY_TERMS: said=model.rotate_customer_terms()
		"bridge": said=model.request_bridge_funding()
		"lender_plan": said=model.agree_recovery_plan()
	var forecast: Dictionary=CashOutlook.forecast(model)
	var plan: Dictionary=model.s.get(KEY,{})
	if plan.is_empty() or int(model.s.minute)>int(plan.until):
		plan={"start":int(model.s.minute),"until":int(forecast.end),"before_low":before,"actual_low":roundi(float(model.s.cash)*100.0),"actions":[]}
		model.s[KEY]=plan
	plan.planned_low=low_cents(model)
	plan.actions.append(id)
	return said

static func advance(model) -> void:
	var plan: Dictionary=model.s[KEY]
	if int(model.s.minute)<=int(plan.until): plan.actual_low=mini(int(plan.actual_low),roundi(float(model.s.cash)*100.0))

## {"done","held"} plus the plan; empty without one. A dollar of rounding is allowed.
static func review(model) -> Dictionary:
	var plan: Dictionary=model.s.get(KEY,{})
	if plan.is_empty(): return {}
	return plan.merged({"done":int(model.s.minute)>=int(plan.until) or model.shift_ended(),"held":int(plan.actual_low)>=int(plan.planned_low)-100})

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.has(KEY): return true
	var plan=state[KEY]
	if not plan is Dictionary or not plan.get("actions") is Array or plan.actions.size()>64 or not plan.actions.all(func(a): return a is String): return false
	for field in ["start","until"]:
		if not Units.whole(plan.get(field),0,2147483647): return false
	return ["before_low","planned_low","actual_low"].all(func(field): return Units.whole(plan.get(field),-9000000000000,9000000000000))
