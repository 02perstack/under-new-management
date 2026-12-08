extends RefCounted
## Monthly capacity plan (#120, ACC-321): required hours from the open order book (the same
## BOM/route times the quote and daily plan use) against hours available from the roster, paid and
## calendar breaks, leave and planned maintenance; utilisation per process and a queue-growth warning.
##
## Waiting time uses Kingman's G/G/1 approximation (Wikipedia "Kingman's formula", read 2026-12-08;
## Kingman 1961 is cited there but NOT opened: UNVERIFIED primary source):
##   Wq ~ rho/(1-rho) * (ca^2+cs^2)/2 * tau.   With ca=cs=1 it equals the M/M/1 result.
## It is an approximation for one server near saturation, not a schedule: workers are shared
## between processes, so available hours are an upper bound. Read only; changes no state.

const Quote=preload("res://game/sim/quote_model.gd")
const MONTH_DAYS=28
## Assumption: from this utilisation queues grow quickly and the plan warns.
const NEAR_SATURATION=0.85
## Assumptions: arrival and service variability (coefficients of variation) when nothing is measured.
const CV_ARRIVAL=1.0
const CV_SERVICE=1.0
const SAMPLE_STEP=10

static func kingman_wait(rho: float, tau: float, ca: float=CV_ARRIVAL, cs: float=CV_SERVICE) -> float:
	if rho<=0.0 or rho>=1.0: return INF if rho>=1.0 else 0.0
	return rho/(1.0-rho)*(ca*ca+cs*cs)/2.0*tau

## required: {kind: minutes}; available: {kind: minutes}; ops: {kind: operation count} (for tau).
static func plan(required: Dictionary, available: Dictionary, ops: Dictionary={}, ca: float=CV_ARRIVAL, cs: float=CV_SERVICE) -> Dictionary:
	var rows: Array=[]
	var warnings: Array=[]
	var kinds: Array=required.keys()
	for kind in available.keys():
		if kind not in kinds: kinds.append(kind)
	kinds.sort()
	for kind in kinds:
		var need: int=int(required.get(kind,0))
		var have: int=int(available.get(kind,0))
		var rho: float=float(need)/have if have>0 else (INF if need>0 else 0.0)
		var tau: float=float(need)/int(ops[kind]) if ops.get(kind,0)>0 else 0.0
		var state: String="over" if rho>1.0 else ("near" if rho>=NEAR_SATURATION else "ok")
		var row: Dictionary={"kind":int(kind),"required":need,"available":have,"utilisation":rho,"shortfall":maxi(0,need-have),"state":state,
			"wait":kingman_wait(rho,tau,ca,cs) if tau>0.0 else -1.0}
		rows.append(row)
		if state=="over": warnings.append({"kind":int(kind),"text":"required %dm exceeds available %dm: a backlog of at least %dm builds over the month" % [need,have,row.shortfall]})
		elif state=="near": warnings.append({"kind":int(kind),"text":"utilisation %d%% is near saturation: queues grow quickly (approximation)" % roundi(rho*100)})
	return {"rows":rows,"warnings":warnings,"approximation":"Kingman G/G/1, ca=%s cs=%s; workers shared across processes, so hours are an upper bound" % [ca,cs]}

static func worker_minutes(model, worker: Dictionary, start: int, days: int) -> int:
	var total: int=0
	for minute in range(start,start+days*model.MINUTES_PER_DAY,SAMPLE_STEP):
		if model.within_worker_calendar(worker,minute): total+=SAMPLE_STEP
	return total

static func from_model(model, days: int=MONTH_DAYS) -> Dictionary:
	var start: int=int(model.s.minute)
	var booked: Dictionary=Quote.committed_load(model)
	var ops: Dictionary={}
	for job in model.s.jobs:
		for row in Quote.operation_minutes(model,job): ops[row.kind]=int(ops.get(row.kind,0))+1
	var service: Dictionary={}
	for order in model.s.get("maintenance",{}).get("orders",[]):
		if order.state=="planned": service[int(model.s.stations[int(order.station)].kind)]=int(service.get(int(model.s.stations[int(order.station)].kind),0))+model.SERVICE_TIME
	var available: Dictionary={}
	for kind in model.workplace_stages():
		var staff: int=0
		for worker in model.s.workers:
			if int(kind) in worker.skills and not worker.has("departed"): staff+=worker_minutes(model,worker,start,days)
		var machines: int=model.s.stations.filter(func(station): return int(station.kind)==int(kind) and not station.get("broken",false)).size()
		available[int(kind)]=maxi(0,mini(staff,machines*days*model.MINUTES_PER_DAY)-int(service.get(int(kind),0)))
	return plan(booked,available,ops)
