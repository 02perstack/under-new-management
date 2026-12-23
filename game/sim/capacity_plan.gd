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

const Units=preload("res://game/sim/units.gd")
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

## PR15: one order's way through `stations` equal stations in a row, each asked for the share `rho` of its time.
static func line_load(rho: float, stations: int, minutes: float, ca: float=CV_ARRIVAL, cs: float=CV_SERVICE) -> Dictionary:
	var wait: float=stations*kingman_wait(rho,minutes,ca,cs)
	return {"wait":wait,"through":wait+stations*minutes,"wip":(wait+stations*minutes)*rho/minutes}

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
	var carried: int=backlog(model)
	var orders: int=model.s.jobs.filter(func(job): return not OrderStatus.is_finished(job)).size()
	if carried>0 and orders>0:
		# RCCP: last month's unmet orders load this month's hours like the average open order.
		for kind in booked.keys(): booked[kind]=int(booked[kind])+int(ceil(float(booked[kind])*carried/orders))
	return plan(booked,available,ops)

# ---------------------------------------------------------------- demand forecast, plan versus actual (#120)
## Unit = one order. The committed plan is frozen when the month opens; actuals are recorded when
## it closes, so the forecast error and the backlog carried forward cannot be rewritten afterwards.
const KEY="demand_plan"
const MAX_MONTHS=24
const ALPHA=0.4  ## Assumption: exponential smoothing weight on the latest actual month.
const MAD_TO_SIGMA=1.25  ## Normal approximation: sigma ~ 1.25 x mean absolute deviation.
const TRACKING_LIMIT=4.0  ## Common planning rule of thumb: |cumulative error / MAD| above 4 flags bias.

const OrderStatus=preload("res://game/sim/order_status.gd")

static func months(model) -> Array:
	return model.s.get(KEY,{}).get("months",[])

static func backlog(model) -> int:
	var done: Array=months(model).filter(func(row): return row.has("actual"))
	return int(done.back().backlog_out) if not done.is_empty() else 0

static func forecast(actuals: Array, seed_units: int=0) -> int:
	if actuals.is_empty(): return seed_units
	var level: float=float(actuals[0])
	for value in actuals.slice(1): level=ALPHA*float(value)+(1.0-ALPHA)*level
	return roundi(level)

## Error = actual - forecast, per closed month. Zero mean error alone does not make a good forecast: MAE is shown beside it.
static func errors(rows: Array) -> Dictionary:
	var list: Array=rows.filter(func(row): return row.has("actual")).map(func(row): return int(row.actual)-int(row.forecast))
	var total: int=0
	var absolute: int=0
	for value in list:
		total+=value
		absolute+=absi(value)
	var mae: float=float(absolute)/list.size() if not list.is_empty() else 0.0
	var track: float=float(total)/mae if mae>0.0 else 0.0
	return {"errors":list,"bias":float(total)/list.size() if not list.is_empty() else 0.0,"mae":mae,"tracking":track,"biased":absf(track)>TRACKING_LIMIT}

## One month: supply = opening stock + good units made; old commitments clear first, never counted as new demand.
static func settle(opening: int, capacity: int, actual: int, backlog_in: int) -> Dictionary:
	var supply: int=opening+capacity
	var fulfilled: int=mini(supply,actual+backlog_in)
	return {"fulfilled":fulfilled,"backlog_out":actual+backlog_in-fulfilled,"stock_out":supply-fulfilled}

static func capacity_units(model) -> int:
	var live: Dictionary=from_model(model)
	var orders: int=model.s.jobs.filter(func(job): return not OrderStatus.is_finished(job)).size()
	var best: int=-1
	for row in live.rows:
		if row.required<=0 or orders==0: continue
		var units: int=int(float(row.available)*orders/row.required)
		best=units if best<0 else mini(best,units)
	return maxi(best,0)

## Freeze next month's plan: forecast, safety cover from the measured error, and the shortage that implies.
static func commit(model, seed_units: int=0) -> String:
	var rows: Array=months(model)
	if not rows.is_empty() and not rows.back().has("actual"): return "Close the open month before committing the next one."
	if rows.size()>=MAX_MONTHS: return "The plan record is full."
	var actuals: Array=rows.map(func(row): return int(row.actual))
	var measured: Dictionary=errors(rows)
	var opening: int=int(rows.back().stock_out) if not rows.is_empty() else 0
	var expected: int=forecast(actuals,seed_units)
	var safety: int=ceili(MAD_TO_SIGMA*measured.mae)
	var capacity: int=capacity_units(model)
	var need: int=expected+safety+backlog(model)
	var row: Dictionary={"forecast":expected,"safety":safety,"capacity":capacity,"opening":opening,"backlog_in":backlog(model),
		"shortage":maxi(0,need-opening-capacity),"minute":int(model.s.minute)}
	rows.append(row)
	model.s[KEY]={"months":rows}
	var text: String="Month %d committed: forecast %d + safety %d + backlog %d against %d in stock and %d capacity: short %d." % [rows.size(),expected,safety,row.backlog_in,opening,capacity,row.shortage]
	model.log_event(text)
	return text

static func close(model, actual: int) -> String:
	var rows: Array=months(model)
	if rows.is_empty() or rows.back().has("actual"): return "Commit a month first."
	if actual<0 or actual>100000: return "Actual demand is a whole number of orders."
	var row: Dictionary=rows.back()
	row.merge({"actual":actual}.merged(settle(int(row.opening),int(row.capacity),actual,int(row.backlog_in))))
	var text: String="Month %d closed: forecast %d, actual %d (error %+d), %d unmet carried forward." % [rows.size(),int(row.forecast),actual,actual-int(row.forecast),int(row.backlog_out)]
	model.log_event(text)
	return text

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var rows=state[KEY].get("months") if state[KEY] is Dictionary else null
	if not rows is Array or rows.size()>MAX_MONTHS: return false
	for index in rows.size():
		var row=rows[index]
		if not row is Dictionary: return false
		for key in ["forecast","safety","capacity","opening","backlog_in","shortage"]:
			if not Units.whole(row.get(key),0,100000): return false
		if index<rows.size()-1 and not row.has("actual"): return false
	return true
