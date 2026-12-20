extends RefCounted
## #1270: one customer's record, computed from the order book. Standing stays in crew_wellbeing.customer_standing;
## this adds what it does not count: money, returns and orders that are overdue but not yet delivered.
const OrderStatus=preload("res://game/sim/order_status.gd")

static func summary(model, customer: String) -> Dictionary:
	var out: Dictionary={"revenue":0,"direct_cost_cents":0,"returns":0,"delivered_on_time":0,"delivered":0,"due_on_time":0,"due":0,"overdue":0}
	var now: int=int(model.s.minute)
	for job in model.s.jobs:
		if job.get("customer","")!=customer: continue
		var done: bool=job.status=="Delivered"
		var on_time: bool=done and int(job.finished)<=int(job.due)
		if job.has("returned_at"): out.returns+=1
		elif job.has("shipments"):
			for shipment in job.shipments: out.revenue+=int(shipment.amount)
		elif done: out.revenue+=int(job.price)
		out.direct_cost_cents+=int(job.get("cogs_cents",0))
		if done:
			out.delivered+=1
			if on_time: out.delivered_on_time+=1
		# The due cohort is every order whose due time has passed, delivered or not.
		if now>int(job.due):
			out.due+=1
			if on_time: out.due_on_time+=1
			if not done: out.overdue+=1
	return out

static func lines(model, customer: String) -> String:
	var account: Dictionary=summary(model,customer)
	return "Account: revenue %s · direct cost %s · %d returned\nDue so far: %d of %d on time · %d open and overdue" % [
		model.dollars(account.revenue),model.dollars(roundi(account.direct_cost_cents/100.0)),account.returns,
		account.due_on_time,account.due,account.overdue]
