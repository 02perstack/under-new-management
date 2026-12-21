extends RefCounted
## #122 (ACC-314, post-v1): net present value, internal rate of return and payback for a capital option, with the
## discount rate as a named assumption the player chooses. Flows are whole dollars at year ends (t=0 is now): no tax,
## salvage, inflation or accounting-standard treatment. The outlay at t=0 is read from capital_plan.gd options();
## projected receipts are the player's forecast. Decisions are stored in `state.appraisals`, an optional section.
const Capital=preload("res://game/sim/capital_plan.gd")
const Units=preload("res://game/sim/units.gd")
const BoardPack=preload("res://game/sim/board_pack.gd")
const KEY="appraisals"
const MAX_DECISIONS=32
const MAX_REVIEWS=12
const MAX_PERIODS=10
const MAX_RATE_BP=10000
const MAX_FLOW=100000000
const SEARCH_LOW=-0.99
const SEARCH_HIGH=10.0

static func finite(flows: Array) -> bool:
	return flows.all(func(flow): return is_finite(float(flow)))

## NAN for a rate of -100% or below, or a rate or flow that is not a finite number.
static func npv(flows: Array, rate: float) -> float:
	if not is_finite(rate) or rate<=-1.0 or not finite(flows): return NAN
	var total: float=0.0
	for t in flows.size(): total+=float(flows[t])/pow(1.0+rate,t)
	return total

## {status: ok|none|ambiguous, rate}. Needs exactly one sign change; more is ambiguous (several roots may exist),
## none is no root. Bounded bisection on [-99%, 1000%].
static func irr(flows: Array) -> Dictionary:
	if not finite(flows): return {"status":"none","rate":0.0}
	var changes: int=0
	var last: int=0
	for flow in flows:
		var sign: int=signi(int(flow))
		if sign==0: continue
		if last!=0 and sign!=last: changes+=1
		last=sign
	if changes>1: return {"status":"ambiguous","rate":0.0}
	var low: float=SEARCH_LOW
	var high: float=SEARCH_HIGH
	if changes==0 or npv(flows,low)*npv(flows,high)>0.0: return {"status":"none","rate":0.0}
	for i in 200:
		var mid: float=(low+high)/2.0
		if npv(flows,low)*npv(flows,mid)<=0.0: high=mid
		else: low=mid
	return {"status":"ok","rate":(low+high)/2.0}

## Year of recovery (-1 when never) and the interpolated figure that assumes even flow inside the year.
static func payback(flows: Array) -> Dictionary:
	if not finite(flows): return {"year":-1,"uniform_years":-1.0}
	var sum: int=0
	for t in flows.size():
		var before: int=sum
		sum+=int(flows[t])
		if t>0 and before<0 and sum>=0: return {"year":t,"uniform_years":float(t-1)+float(-before)/float(flows[t])}
	return {"year":-1,"uniform_years":-1.0}

## Present cost of owning one option: the same npv over costs given as positive amounts (year 0 first, then year ends),
## less any salvage money received at the end of the last year. Lower is better. Compare options (repair or replace, make
## or buy) only over the same years of the same service: repeat a short-lived option's costs until the lengths match.
static func life_cycle_cost(costs: Array, rate: float, salvage: float=0.0) -> float:
	if costs.is_empty() or not is_finite(salvage): return NAN
	var flows: Array=costs.duplicate()
	flows[-1]=float(flows[-1])-salvage
	return npv(flows,rate)

static func flows_for(model, option_id: String, receipts: Array) -> Array:
	var row: Dictionary=Capital.option(Capital.options(model),option_id)
	if row.is_empty(): return []
	var flows: Array=[-int(row.cash_now)]
	flows.append_array(receipts)
	return flows

static func valid_flows(flows) -> bool:
	if not flows is Array or flows.size()<2 or flows.size()>MAX_PERIODS+1: return false
	return flows.all(func(flow): return Units.whole(flow,-MAX_FLOW,MAX_FLOW)) and int(flows[0])<0

## Every measure for one set of assumptions, plus NPV at the rate +/- `step_bp` (the sensitivity).
static func appraise(flows: Array, rate_bp: int, step_bp: int=200) -> Dictionary:
	if not valid_flows(flows): return {"error":"Give a year-0 outlay and 1 to %d whole-dollar yearly receipts." % MAX_PERIODS}
	if not Units.whole(rate_bp,0,MAX_RATE_BP) or not Units.whole(step_bp,1,MAX_RATE_BP): return {"error":"The discount rate runs from 0% to 100%."}
	var rate: float=rate_bp/10000.0
	var step: float=step_bp/10000.0
	return {"flows":flows.duplicate(),"rate_bp":rate_bp,"npv":npv(flows,rate),"irr":irr(flows),"payback":payback(flows),
		"sensitivity":{"step_bp":step_bp,"npv_low":npv(flows,maxf(0.0,rate-step)),"npv_high":npv(flows,rate+step)}}

## Records the decision with the assumptions chosen; a forecast is frozen once recorded.
static func decide(model, option_id: String, receipts: Array, rate_bp: int, approve: bool) -> String:
	var flows: Array=flows_for(model,option_id,receipts)
	if flows.is_empty(): return "Choose repair, replace, buy, lease or second_shift."
	var result: Dictionary=appraise(flows,rate_bp)
	if result.has("error"): return result.error
	if not model.s.has(KEY): model.s[KEY]={"decisions":[]}
	var book: Dictionary=model.s[KEY]
	if book.decisions.size()>=MAX_DECISIONS: return "Use at most %d recorded decisions." % MAX_DECISIONS
	book.decisions.append({"option":option_id,"minute":int(model.s.minute),"approved":approve,"flows":flows,"rate_bp":rate_bp,"npv_cents":roundi(result.npv*100.0)})
	return "%s %s: NPV %.2f at %.2f%% (assumed discount rate)." % [option_id,"approved" if approve else "declined",result.npv,rate_bp/100.0]

## Realised return from the one ledger, per project. Boundary: a project owns the posted cash of its own epoch, from its
## approval to the next approval (or now), so no cash is counted for two projects; cash after a later approval is
## shown as `later_shared_cents` and never attributed (it holds both projects' effects). Incremental return pairs the
## epoch with a baseline: the ledger's cash per minute over the equal-length window just before approval, scaled to the
## epoch (absent when approval was at minute 0 or the epoch is longer than the history before it: no baseline invented).
## incremental = epoch cash - baseline. It is a before/after pairing on one run, not a controlled copy run: demand,
## seasonality and other changes inside the epoch are not removed. Only posted entries count.
## Limit: unposted accruals (under one shift old) are excluded; paired copy runs are not planned yet (#31 is closed).
static func realised(model, index: int) -> Dictionary:
	var decisions: Array=model.s.get(KEY,{}).get("decisions",[])
	if index<0 or index>=decisions.size() or not decisions[index].approved: return {"status":"none"}
	var d: Dictionary=decisions[index]
	var now: int=int(model.s.minute)
	if now<=int(d.minute): return {"status":"absent"}
	var end: int=now
	for later in decisions.slice(index+1):
		if later.approved:
			end=mini(end,int(later.minute))
			break
	var length: int=end-int(d.minute)
	if length<=0: return {"status":"joint"} # approved at the same minute as another project: no boundary to split the cash
	var out: Dictionary={"status":"ok","from":int(d.minute),"to":end,"cash_cents":int(BoardPack.totals(model,int(d.minute),end-1 if end<now else end).cash),"shared":end<now,
		"later_shared_cents":int(BoardPack.totals(model,end,now).cash) if end<now else 0,"baseline":"absent",
		"forecast_receipts":d.flows.slice(1).reduce(func(a,b): return a+b,0)}
	if int(d.minute)>=length:
		out.baseline="ok"
		out.baseline_cents=int(BoardPack.totals(model,int(d.minute)-length,int(d.minute)-1).cash)
		out.incremental_cents=int(out.cash_cents)-int(out.baseline_cents)
	return out

## Keeps a dated review snapshot; earlier reviews are never overwritten.
static func review(model, index: int) -> String:
	var r: Dictionary=realised(model,index)
	if r.status!="ok": return "No realised return yet: approve an option and let time pass."
	var d: Dictionary=model.s[KEY].decisions[index]
	if not d.has("reviews"): d.reviews=[]
	if d.reviews.size()>=MAX_REVIEWS: return "Use at most %d reviews per decision." % MAX_REVIEWS
	var snap: Dictionary={"minute":int(r.to),"cash_cents":int(r.cash_cents),"shared":r.shared}
	if r.baseline=="ok":
		snap.baseline_cents=int(r.baseline_cents)
		snap.incremental_cents=int(r.incremental_cents)
	d.reviews.append(snap)
	return "%s reviewed at minute %d: ledger cash %+d cents in its own epoch%s." % [d.option,int(r.to),int(r.cash_cents),(", %+d cents against the pre-approval baseline" % int(r.incremental_cents)) if r.baseline=="ok" else ", no baseline"]

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.has(KEY): return true
	var book=state[KEY]
	if not book is Dictionary or not book.get("decisions") is Array or book.decisions.size()>MAX_DECISIONS: return false
	for d in book.decisions:
		if not d is Dictionary or not d.get("approved") is bool or not Units.whole(d.get("rate_bp"),0,MAX_RATE_BP) or not valid_flows(d.get("flows")): return false
		if d.get("option") not in Capital.KINDS or not Units.whole(d.get("minute"),0,2147483647) or not Units.whole(d.get("npv_cents"),-4000000000000,4000000000000): return false
		var reviews=d.get("reviews",[])
		if not reviews is Array or reviews.size()>MAX_REVIEWS: return false
		for r in reviews:
			if not r is Dictionary or not Units.whole(r.get("minute"),0,2147483647) or not Units.whole(r.get("cash_cents"),-4000000000000,4000000000000) or not r.get("shared") is bool: return false
			if r.has("baseline_cents") and (not Units.whole(r.baseline_cents,-4000000000000,4000000000000) or not Units.whole(r.get("incremental_cents"),-8000000000000,8000000000000)): return false
	return true
