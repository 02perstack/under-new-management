extends RefCounted
## #138 (ACC-791): activity-based allocation kept apart from variable contribution. For one simulated week the
## learner declares two activity pools (setups, inspections) in whole dollars; the drivers are counted from the
## week's delivered orders (changeovers the order triggered, one final inspection each). A pool is spread over the
## drivers actually counted, exactly to the cent (largest remainder), so allocated cost equals the pool; a pool with
## no drivers is shown as unallocated rather than given an invented rate. Contribution (revenue less the order's
## own material and direct labour) is reported first; profit after allocation is a second, separate line, and the
## pools are assumed not to contain cost already counted as variable. Optional section `state.activity_pools`.
## The same orders are grouped by product or by customer (ACC-951).
const Ledger=preload("res://game/sim/ledger.gd")
const Units=preload("res://game/sim/units.gd")
const KEY="activity_pools"
const MAX_WEEKS=200
const DRIVERS=["setups","inspections"]

static func window(week: int) -> Array:
	return [week*Ledger.WEEK_MINUTES,(week+1)*Ledger.WEEK_MINUTES-1]

static func entry(model, week: int) -> Dictionary:
	for e in model.s.get(KEY,{}).get("weeks",[]):
		if int(e.week)==week: return e
	return {}

## One declaration per week, in whole dollars, in the current or a later week.
static func declare(model, week: int, setups: int, inspections: int) -> String:
	if not model.s.has("business"): return "Activity pools belong to a business."
	if not Units.whole(week,0,MAX_WEEKS-1) or not Units.whole(setups,0,100000000) or not Units.whole(inspections,0,100000000): return "Activity pools: a week and whole dollars for setups and inspections."
	if week<int(model.s.minute)/Ledger.WEEK_MINUTES: return "Week %d is over: its pools can no longer be declared." % (week+1)
	if not entry(model,week).is_empty(): return "Week %d already has its activity pools." % (week+1)
	if not model.s.has(KEY): model.s[KEY]={"weeks":[]}
	model.s[KEY].weeks.append({"week":week,"setups":setups,"inspections":inspections,"minute":int(model.s.minute)})
	return "Week %d pools: setups $%d, inspections $%d." % [week+1,setups,inspections]

## Splits `cents` over integer driver counts exactly: every share is whole cents and they add up to `cents`.
## Returns {} for no drivers, so the caller shows the pool as unallocated.
static func spread(cents: int, drivers: Dictionary) -> Dictionary:
	var total: int=0
	for name in drivers: total+=int(drivers[name])
	if total<=0: return {}
	var shares: Dictionary={}
	var left: int=cents
	var order: Array=drivers.keys()
	for name in order:
		shares[name]=cents*int(drivers[name])/total
		left-=int(shares[name])
	# Largest remainder first; equal remainders go to the earlier product.
	order.sort_custom(func(a, b):
		var ra: int=cents*int(drivers[a])%total
		var rb: int=cents*int(drivers[b])%total
		return ra>rb if ra!=rb else drivers.keys().find(a)<drivers.keys().find(b))
	for i in left: shares[order[i%order.size()]]+=1
	return shares

## Pure comparison of contribution and allocated profit from per-product facts:
## products (or customers) {name:{revenue_cents,variable_cents,setups,inspections}}, pools {setups,inspections} in cents.
static func compare(products: Dictionary, pools: Dictionary) -> Dictionary:
	var shares: Dictionary={}
	var unallocated: Dictionary={}
	for driver in DRIVERS:
		var counts: Dictionary={}
		for name in products: counts[name]=int(products[name].get(driver,0))
		var split: Dictionary=spread(int(pools.get(driver,0)),counts)
		if split.is_empty() and int(pools.get(driver,0))>0: unallocated[driver]=int(pools[driver])
		shares[driver]=split
	var rows: Array=[]
	var allocated_total: int=0
	var profit_total: int=0
	for name in products:
		var p: Dictionary=products[name]
		var contribution: int=int(p.revenue_cents)-int(p.variable_cents)
		var allocated: int=int(shares.setups.get(name,0))+int(shares.inspections.get(name,0))
		rows.append({"name":name,"setups":int(p.get("setups",0)),"inspections":int(p.get("inspections",0)),"revenue_cents":int(p.revenue_cents),"variable_cents":int(p.variable_cents),"contribution_cents":contribution,
			"setup_cents":int(shares.setups.get(name,0)),"inspection_cents":int(shares.inspections.get(name,0)),"allocated_cents":allocated,"profit_cents":contribution-allocated})
		allocated_total+=allocated
		profit_total+=contribution-allocated
	return {"rows":rows,"allocated_cents":allocated_total,"profit_cents":profit_total,"unallocated":unallocated}

## The week's report from delivered orders, or why there is none.
## `by` is the order field margins group on: "name" (product) or "customer" (orders without one group under "").
static func report(model, week: int, by: String="name") -> Dictionary:
	var e: Dictionary=entry(model,week)
	if e.is_empty(): return {"status":"no_pools","week":week}
	var span: Array=window(week)
	var products: Dictionary={}
	for job in model.s.jobs:
		if job.status!="Delivered" or int(job.finished)<span[0] or int(job.finished)>span[1]: continue
		var p: Dictionary=products.get_or_add(str(job.get(by,"")),{"revenue_cents":0,"variable_cents":0,"setups":0,"inspections":0,"orders":0})
		p.revenue_cents+=int(job.price)*100
		p.variable_cents+=int(job.get("cogs_cents",job.get("cost_cents",0)))
		p.setups+=int(job.get("setups",0))
		p.inspections+=1 if int(job.get("inspected_at",-1))>=0 else 0
		p.orders+=1
	var result: Dictionary=compare(products,{"setups":int(e.setups)*100,"inspections":int(e.inspections)*100})
	result.status="ok" if not products.is_empty() else "no_orders"
	result.week=week
	result.pools=e
	return result

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.has(KEY): return true
	var book=state[KEY]
	if not book is Dictionary or book.size()!=1 or not book.get("weeks") is Array or book.weeks.size()>MAX_WEEKS: return false
	var seen: Array=[]
	for e in book.weeks:
		if not e is Dictionary or e.size()!=4 or not Units.whole(e.get("week"),0,MAX_WEEKS-1) or e.week in seen: return false
		seen.append(e.week)
		if not Units.whole(e.get("setups"),0,100000000) or not Units.whole(e.get("inspections"),0,100000000) or not Units.whole(e.get("minute"),0,2147483647): return false
	return true
