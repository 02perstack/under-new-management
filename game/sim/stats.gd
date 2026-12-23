extends RefCounted
## STAT: shared, pure statistics for method modules. No state, no random numbers, no save data. Every function is
## checked against a hand-checkable textbook-style worked example in tests/stats_tests.gd.
## Invalid input returns NAN (a scalar) or {"error": text} (a record). Check with ok(). Never save a NAN.
## Money formulas are not repeated here: npv, irr, payback and life-cycle cost call investment_appraisal.gd, oee calls maintenance.gd,
## so one definition serves the game and the lessons. (investment_appraisal.gd takes whole-dollar flows; irr reads the
## sign of int(flow), so a flow under $1 counts as zero. Use whole dollars or scale to cents.)
const Appraisal=preload("res://game/sim/investment_appraisal.gd")
const Maintenance=preload("res://game/sim/maintenance.gd")
const StandardWork=preload("res://game/sim/standard_work.gd")

static func ok(value) -> bool:
	return not (value is float and is_nan(value))

# ---- basic descriptive statistics -------------------------------------------------------------------------------

static func mean(values: Array) -> float:
	if values.is_empty(): return NAN
	var sum: float=0.0
	for v in values: sum+=float(v)
	return sum/values.size()

## Sample standard deviation (divides by n-1) unless `population` is true. Needs 2 values for a sample.
static func stdev(values: Array, population: bool=false) -> float:
	var n: int=values.size()
	if n<(1 if population else 2): return NAN
	var m: float=mean(values)
	var sum: float=0.0
	for v in values: sum+=(float(v)-m)*(float(v)-m)
	return sqrt(sum/(n if population else n-1))

## Percentile p (0..100) by linear interpolation between closest ranks, position (n-1)*p/100 (Excel PERCENTILE.INC,
## R type 7). Other definitions give slightly different answers on small samples; module text should say which is used.
static func percentile(values: Array, p: float) -> float:
	if values.is_empty() or p<0.0 or p>100.0: return NAN
	var sorted: Array=values.duplicate()
	sorted.sort()
	var pos: float=(sorted.size()-1)*p/100.0
	var low: int=int(floor(pos))
	var high: int=mini(low+1,sorted.size()-1)
	return float(sorted[low])+(pos-low)*(float(sorted[high])-float(sorted[low]))

# ---- reliability: MTBF, MTTR, availability (MA12, MA3, LE16) -------------------------------------------------------

## runs: [{"hours": operating time of one unit, "failed": true if it stopped, false if still running}].
## A unit still running is censored: its hours count as exposure but not as a failure. MTBF = total operating hours
## divided by failures (the maximum-likelihood estimate when the failure rate is constant; see the NIST/SEMATECH
## e-Handbook of Statistical Methods, reliability chapter; page to be confirmed). Averaging only the failed units' lives
## ignores everything the survivors showed and understates MTBF. With no failures MTBF is not defined: only a lower bound
## (the total hours) exists.
static func reliability(runs: Array) -> Dictionary:
	if runs.is_empty(): return {"error":"Give at least one unit."}
	var hours: float=0.0
	var failures: int=0
	var failed_hours: Array=[]
	for run in runs:
		if not run is Dictionary or not (run.get("hours") is int or run.get("hours") is float) or float(run.hours)<0.0 or not run.get("failed") is bool:
			return {"error":"Each unit needs hours (0 or more) and failed (true or false)."}
		hours+=float(run.hours)
		if run.failed:
			failures+=1
			failed_hours.append(float(run.hours))
	var out: Dictionary={"units":runs.size(),"failures":failures,"censored":runs.size()-failures,"total_hours":hours}
	out["naive_mean_life"]=mean(failed_hours) if failures>0 else NAN # what a plain average of failed lives says
	if failures==0:
		out["mtbf"]=NAN
		out["mtbf_lower_bound"]=hours
		out["failure_rate"]=NAN
	else:
		out["mtbf"]=hours/failures
		out["failure_rate"]=failures/hours if hours>0.0 else NAN
	return out

## Mean time to repair: the average of repair durations (any one unit).
static func mttr(repair_times: Array) -> float:
	for t in repair_times:
		if not (t is int or t is float) or float(t)<0.0: return NAN
	return mean(repair_times)

## Inherent availability = MTBF / (MTBF + MTTR). Uses only failure and repair times, no planned stops or waiting.
static func availability(mtbf_value: float, mttr_value: float) -> float:
	if not ok(mtbf_value) or not ok(mttr_value) or mtbf_value<=0.0 or mttr_value<0.0: return NAN
	return mtbf_value/(mtbf_value+mttr_value)

## OEE = availability x performance x quality. Same definition as the game's floor: maintenance.gd.
static func oee(planned: int, downtime: int, run: int, slow: int, rework: int) -> Dictionary:
	return Maintenance.oee(planned,downtime,run,slow,rework)

# ---- forecasting (SU3, SU4) ----------------------------------------------------------------------------------------

## Forecast for period t (0-based) is the mean of the previous n actuals. Entries before n actuals exist are NAN.
## Returns one forecast per actual, plus "next" for the period after the last.
static func moving_average(actuals: Array, n: int) -> Dictionary:
	if n<1 or actuals.size()<n: return {"error":"Use a window of 1 or more and at least that many actuals."}
	var forecasts: Array=[]
	for t in actuals.size(): forecasts.append(mean(actuals.slice(t-n,t)) if t>=n else NAN)
	return {"forecasts":forecasts,"next":mean(actuals.slice(actuals.size()-n))}

## Simple exponential smoothing: F(t+1) = alpha*A(t) + (1-alpha)*F(t). The first forecast is `start` (default: the
## first actual, a common choice that module text must state). alpha is 0..1.
static func exponential_smoothing(actuals: Array, alpha: float, start: float=NAN) -> Dictionary:
	if actuals.is_empty() or alpha<0.0 or alpha>1.0: return {"error":"Use alpha from 0 to 1 and at least one actual."}
	var f: float=float(actuals[0]) if is_nan(start) else start
	var forecasts: Array=[f]
	for t in actuals.size():
		f=alpha*float(actuals[t])+(1.0-alpha)*f
		if t<actuals.size()-1: forecasts.append(f)
	return {"forecasts":forecasts,"next":f}

## Error measures over the periods where both a forecast and a nonzero actual exist. Error = forecast - actual, so a
## positive bias means over-forecasting (convention chosen here; sources differ, module text must state it).
## mape is a fraction (0.1 = 10%); periods with an actual of 0 are skipped and counted in `skipped`.
static func forecast_error(actuals: Array, forecasts: Array) -> Dictionary:
	if actuals.size()!=forecasts.size() or actuals.is_empty(): return {"error":"Give one forecast for each actual."}
	var errors: Array=[]
	var pct: Array=[]
	var skipped: int=0
	for t in actuals.size():
		if not ok(forecasts[t]): skipped+=1; continue
		var e: float=float(forecasts[t])-float(actuals[t])
		errors.append(e)
		if float(actuals[t])==0.0: skipped+=1
		else: pct.append(absf(e)/absf(float(actuals[t])))
	if errors.is_empty() or pct.is_empty(): return {"error":"No period has both a forecast and a nonzero actual."}
	var abs_errors: Array=errors.map(func(e): return absf(e))
	return {"periods":errors.size(),"skipped":skipped,"bias":mean(errors),"mad":mean(abs_errors),"mape":mean(pct),
		"tracking_signal":(mean(errors)*errors.size())/mean(abs_errors) if mean(abs_errors)>0.0 else 0.0}

# ---- inventory rules (SU1) ------------------------------------------------------------------------------------------

## Economic order quantity = sqrt(2 * D * S / H). D demand per year, S cost per order, H holding cost per unit per year.
## Assumes constant demand, no quantity discounts, instant replenishment of a whole order. Where those fail, say so.
static func eoq(annual_demand: float, order_cost: float, holding_cost: float) -> float:
	if annual_demand<0.0 or order_cost<0.0 or holding_cost<=0.0: return NAN
	return sqrt(2.0*annual_demand*order_cost/holding_cost)

## Standard normal cumulative probability. Abramowitz and Stegun 7.1.26 for erf, absolute error under 1.5e-7.
static func normal_cdf(z: float) -> float:
	var x: float=absf(z)/sqrt(2.0)
	var t: float=1.0/(1.0+0.3275911*x)
	var erf: float=1.0-(((((1.061405429*t-1.453152027)*t)+1.421413741)*t-0.284496736)*t+0.254829592)*t*exp(-x*x)
	return 0.5*(1.0+(erf if z>=0.0 else -erf))

## z for a cycle service level (0 < level < 1), by bisection on normal_cdf. 0.95 -> 1.645.
static func z_for_service(level: float) -> float:
	if level<=0.0 or level>=1.0: return NAN
	var low: float=-8.0
	var high: float=8.0
	for i in 60:
		var mid: float=(low+high)/2.0
		if normal_cdf(mid)<level: low=mid
		else: high=mid
	return (low+high)/2.0

## Standard deviation of demand over the lead time: sqrt(L*sd_d^2 + d^2*sd_L^2), for daily demand mean d and sd sd_d, lead
## time mean L and sd sd_L (same time unit). Assumes demand per period is independent of lead time and between periods.
static func lead_time_demand_sd(demand_mean: float, demand_sd: float, lead_mean: float, lead_sd: float) -> float:
	if demand_mean<0.0 or demand_sd<0.0 or lead_mean<0.0 or lead_sd<0.0: return NAN
	return sqrt(lead_mean*demand_sd*demand_sd+demand_mean*demand_mean*lead_sd*lead_sd)

## Safety stock = z * sd of lead-time demand. Reorder point = mean lead-time demand + safety stock.
static func reorder_policy(demand_mean: float, demand_sd: float, lead_mean: float, lead_sd: float, service_level: float) -> Dictionary:
	var z: float=z_for_service(service_level)
	var sd: float=lead_time_demand_sd(demand_mean,demand_sd,lead_mean,lead_sd)
	if not ok(z) or not ok(sd): return {"error":"Use a service level between 0 and 1 and zero or more for every other input."}
	var safety: float=z*sd
	return {"z":z,"lead_time_demand_sd":sd,"safety_stock":safety,"lead_time_demand":demand_mean*lead_mean,"reorder_point":demand_mean*lead_mean+safety}

# ---- capital budgeting (FI5): one definition, in investment_appraisal.gd -------------------------------------------

static func npv(flows: Array, rate: float) -> float:
	return Appraisal.npv(flows,rate) if not flows.is_empty() else NAN

## {status: ok|none|ambiguous, rate}. See investment_appraisal.gd.
static func irr(flows: Array) -> Dictionary:
	return Appraisal.irr(flows)

## {year, uniform_years}: year of recovery (-1 never) and the interpolated figure. See investment_appraisal.gd.
static func payback(flows: Array) -> Dictionary:
	return Appraisal.payback(flows)

## Present cost over one service horizon, salvage as a credit. See investment_appraisal.gd.
static func life_cycle_cost(costs: Array, rate: float, salvage: float=0.0) -> float:
	return Appraisal.life_cycle_cost(costs,rate,salvage)

## Cheapest age-replacement interval for a Weibull life (Vatn, NTNU PK6029, equation 4.10): MTTF / G(1+1/alpha) x
## (c_pm / (c_u (alpha - 1)))^(1/alpha). NAN when alpha <= 1: with no ageing no calendar replacement pays.
static func age_interval(mttf: float, alpha: float, c_pm: float, c_u: float) -> float:
	if mttf<=0.0 or alpha<=1.0 or c_pm<=0.0 or c_u<=0.0: return NAN
	var x: float=1.0/alpha # Lanczos (g=5) for G(1+x)
	var sum: float=1.000000000190015
	var coef: Array=[76.18009172947146,-86.50532032941677,24.01409824083091,-1.231739572450155,0.001208650973866179,-0.000005395239384953]
	for i in coef.size(): sum+=float(coef[i])/(x+i+1.0)
	var gamma: float=sqrt(TAU)*pow(x+5.5,x+0.5)*exp(-(x+5.5))*sum
	return mttf/gamma*pow(c_pm/(c_u*(alpha-1.0)),x)

# ---- control charts (QU1) --------------------------------------------------------------------------------------------

## Individuals chart: mean +/- 3 x average moving range / 1.128 (d2 for n=2), values in time order.
static func imr_limits(values: Array) -> Dictionary:
	if values.size()<2: return {"error":"Give at least two readings in time order."}
	var ranges: Array=[]
	for i in range(1,values.size()): ranges.append(absf(float(values[i])-float(values[i-1])))
	var m: float=mean(values)
	var mr: float=mean(ranges)
	return {"mean":m,"mrbar":mr,"ucl":m+3.0*mr/1.128,"lcl":m-3.0*mr/1.128}

## Mean and range charts for equal subgroups. The caller gives the table constants A2, D3, D4 for the subgroup size.
static func xbar_r_limits(groups: Array, a2: float, d3: float, d4: float) -> Dictionary:
	if groups.is_empty() or groups.any(func(g): return not g is Array or g.size()<2 or g.size()!=groups[0].size()): return {"error":"Give equal subgroups of two or more."}
	var means: Array=groups.map(func(g): return mean(g))
	var ranges: Array=groups.map(func(g): return float(g.max())-float(g.min()))
	var x: float=mean(means)
	var r: float=mean(ranges)
	return {"grand_mean":x,"rbar":r,"ucl_x":x+a2*r,"lcl_x":x-a2*r,"ucl_r":d4*r,"lcl_r":d3*r}

# ---- run charts and run rules (DA2, DA3) ---------------------------------------------------------------------------------

## Readings in time order against a centre line: how many `runs` (stretches on one side), the `longest` of them and how many
## readings are `useful`. A reading on the line is skipped: it neither ends a run nor adds to one (Perla, Provost and Murray 2011).
static func runs(values: Array, center: float) -> Dictionary:
	var out: Dictionary={"runs":0,"longest":0,"useful":0}
	var side: float=0.0
	var length: int=0
	for v in values:
		var now: float=signf(float(v)-center)
		if now==0.0: continue
		length=length+1 if now==side else 1
		if now!=side: out.runs+=1
		side=now
		out.useful+=1
		out.longest=maxi(out.longest,length)
	return out

## [points needed, out of the last, further than this many sigma from the centre, all on one side]: the four Western Electric rules
## as the NIST/SEMATECH e-Handbook gives them, section 6.3.2.
const RUN_RULES=[[1,1,3.0],[2,3,2.0],[4,5,1.0],[8,8,0.0]]

## The number (from 1) of the point where rule 1 to 4 first gives its signal, 0 when it never does.
static func run_rule(values: Array, center: float, sigma: float, rule: int) -> int:
	var need: Array=RUN_RULES[rule-1]
	for i in values.size():
		for side in [1.0,-1.0]:
			var last: Array=values.slice(maxi(0,i+1-int(need[1])),i+1)
			if last.filter(func(v): return side*(float(v)-center)>need[2]*sigma).size()>=int(need[0]): return i+1
	return 0

# ---- process capability (QU2) ----------------------------------------------------------------------------------------

## Cp, Cpu, Cpl and Cpk from a mean, a standard deviation and two specification limits. With the within-subgroup sd
## these are Cp/Cpk; with the overall sd the same formulas give Pp/Ppk.
static func capability(mean_value: float, sd: float, lsl: float, usl: float) -> Dictionary:
	if sd<=0.0 or usl<=lsl: return {"error":"Use a standard deviation above zero and an upper limit above the lower one."}
	var cpu: float=(usl-mean_value)/(3.0*sd)
	var cpl: float=(mean_value-lsl)/(3.0*sd)
	return {"cp":(usl-lsl)/(6.0*sd),"cpu":cpu,"cpl":cpl,"cpk":minf(cpu,cpl)}

# ---- gauge study (QU3) -----------------------------------------------------------------------------------------------

## Pooled standard deviation of groups of equal size: variances weighted by degrees of freedom.
static func pooled_sd(sds: Array) -> float:
	if sds.is_empty() or sds.any(func(s): return float(s)<0.0): return NAN
	return sqrt(mean(sds.map(func(s): return float(s)*float(s))))

## Crossed parts x operators study with repeats, from the ANOVA sums of squares. Negative variance components are
## set to zero. repeat_share is repeatability's share of the gauge variance.
static func gauge_rr(ss_operator: float, ss_interaction: float, ss_repeat: float, parts: int, operators: int, repeats: int) -> Dictionary:
	if parts<2 or operators<2 or repeats<2 or minf(ss_operator,minf(ss_interaction,ss_repeat))<0.0: return {"error":"Use two or more parts, operators and repeats."}
	var ms_o: float=ss_operator/(operators-1)
	var ms_i: float=ss_interaction/((operators-1)*(parts-1))
	var ms_e: float=ss_repeat/(operators*parts*(repeats-1))
	var var_i: float=maxf(0.0,(ms_i-ms_e)/repeats)
	var var_o: float=maxf(0.0,(ms_o-ms_i)/(repeats*parts))
	var rr2: float=ms_e+var_o+var_i
	return {"repeatability":sqrt(ms_e),"reproducibility":sqrt(var_o+var_i),"rr":sqrt(rr2),"repeat_share":100.0*ms_e/rr2 if rr2>0.0 else NAN}

# ---- planning in periods ---------------------------------------------------------------------------------------------

## Stock left at the end of each period; below zero is what is missing by then.
static func project(opening: float, receipts: Array, demand: Array) -> Array:
	var left: Array=[]
	for i in demand.size(): left.append((left[-1] if i>0 else opening)+(float(receipts[i]) if i<receipts.size() else 0.0)-float(demand[i]))
	return left

## One item of a material requirements plan (Beasley, OR-Notes; lots and safety stock as in Gardner): gross need less stock and receipts already on order, topped
## up to `safety`, rounded up to whole lots and ordered `lead` periods earlier. Arrays run from period 1. `past_due` is what
## should have been ordered before period 1.
static func mrp(gross: Array, scheduled: Array, on_hand: float, lead: int, lot: float=1.0, safety: float=0.0) -> Dictionary:
	var out: Dictionary={"projected":[],"net":[],"receipts":[],"releases":[],"past_due":0.0}
	out.releases.resize(gross.size())
	out.releases.fill(0.0)
	var left: float=on_hand
	for i in gross.size():
		left+=(float(scheduled[i]) if i<scheduled.size() else 0.0)-float(gross[i])
		var net: float=maxf(0.0,safety-left)
		var planned: float=ceilf(net/lot-0.000001)*lot
		left+=planned
		out.net.append(net)
		out.receipts.append(planned)
		out.projected.append(left)
		if i>=lead: out.releases[i-lead]+=planned
		else: out.past_due+=planned
	return out

## Critical path of `tasks` {id: {time, after: [ids that must finish first]}} (Hendrickson, Project Management for Construction,
## 10.3; Beasley, OR-Notes). Every task starts at 0 or when the last one before it is done; nothing limits people or tools.
## {finish, critical: [ids without spare time, by start], tasks: {id: {early, end, late, float}}} or {"error"}: `early` and
## `late` are the starts that keep the finish, `float` the total float between them.
static func critical_path(tasks: Dictionary) -> Dictionary:
	var out: Dictionary={"finish":0.0,"critical":[],"tasks":{}}
	var order: Array=[]
	while order.size()<tasks.size():
		var ready: Array=tasks.keys().filter(func(id): return not id in order and tasks[id].get("after",[]).all(func(before): return before in order))
		if ready.is_empty(): return {"error":"A task waits for itself or for a task that is not in the plan."}
		for id in ready:
			var early: float=tasks[id].get("after",[]).reduce(func(most,before): return maxf(most,out.tasks[before].end),0.0)
			out.tasks[id]={"early":early,"end":early+float(tasks[id].time)}
			out.finish=maxf(out.finish,out.tasks[id].end)
		order.append_array(ready)
	for id in order: out.tasks[id].late=out.finish-float(tasks[id].time)
	order.reverse()
	for id in order:
		for before in tasks[id].get("after",[]): out.tasks[before].late=minf(out.tasks[before].late,out.tasks[id].late-float(tasks[before].time))
	for id in order: out.tasks[id].float=out.tasks[id].late-out.tasks[id].early
	out.critical=tasks.keys().filter(func(id): return out.tasks[id].float<0.000001)
	out.critical.sort_custom(func(a,b): return out.tasks[a].early<out.tasks[b].early)
	return out

# ---- by name, so module data can name its reference answer -----------------------------------------------------------

## Functions a module's data may call by name. Each takes one array of arguments.
const NAMED=["mtbf","mean","stdev","percentile","mttr","availability","eoq","npv","life_cycle_cost","z_for_service","normal_cdf","ahp_weight","failure_cost","imr","age_interval","xbar_r","capability","pooled_sd","gauge_rr","takt","percent","safety_distance","sling_leg","mrp","critical_path","runs","run_rule"]

## {"value": float} or {"error": text}. Only scalar functions are reachable by name; use the typed functions for records.
## Analytic Hierarchy Process weights from a pairwise comparison matrix (geometric mean of each row, normalised), with
## lambda max and Saaty's consistency index and ratio (random index table to 9 criteria).
static func ahp(matrix: Array) -> Dictionary:
	var n: int=matrix.size()
	var ri: Array=[0.0,0.0,0.0,0.58,0.9,1.12,1.24,1.32,1.41,1.45]
	if n<2 or n>=ri.size(): return {"error":"Compare 2 to 9 criteria."}
	var means: Array=[]
	for row in matrix:
		if not row is Array or row.size()!=n: return {"error":"The matrix must be square."}
		var product: float=1.0
		for v in row:
			if not (v is float or v is int) or v<=0: return {"error":"Every comparison must be above zero."}
			product*=float(v)
		means.append(pow(product,1.0/n))
	var total: float=means.reduce(func(a,b): return a+b)
	var weights: Array=means.map(func(x): return x/total)
	var lambda_max: float=0.0
	for j in n:
		var column: float=0.0
		for i in n: column+=float(matrix[i][j])
		lambda_max+=column*weights[j]
	var ci: float=(lambda_max-n)/(n-1)
	return {"weights":weights,"lambda_max":lambda_max,"ci":ci,"cr":ci/ri[n] if ri[n]>0 else 0.0}

## Tension in one of two sling legs (or wires) holding a load, angles in degrees from horizontal; in the load's own unit.
static func sling_leg(load_value: float, angle: float, other: float) -> float:
	if load_value<0.0 or angle<=0.0 or other<=0.0 or angle>90.0 or other>90.0 or angle+other>=180.0: return NAN
	return load_value*cos(deg_to_rad(other))/sin(deg_to_rad(angle+other))

## A part as a percentage of a whole.
static func percent(part: float, whole: float) -> float:
	return 100.0*part/whole if whole>0.0 else NAN

## Minimum distance to a sensing safeguard: approach speed x stopping time (29 CFR 1910.217: Ds = 63 in/s x Ts).
static func safety_distance(speed: float, stop_time: float) -> float:
	return speed*stop_time if speed>0.0 and stop_time>0.0 else NAN

static func call_named(name: String, args: Array) -> Dictionary:
	if not name in NAMED: return {"error":"Unknown statistic: %s" % name}
	var value=null
	match name:
		"mtbf": value=reliability(args[0]).get("mtbf",NAN) if args.size()==1 and args[0] is Array else NAN
		"mean": value=mean(args[0]) if args.size()==1 and args[0] is Array else NAN
		"stdev": value=stdev(args[0]) if args.size()==1 and args[0] is Array else NAN
		"percentile": value=percentile(args[0],float(args[1])) if args.size()==2 and args[0] is Array else NAN
		"mttr": value=mttr(args[0]) if args.size()==1 and args[0] is Array else NAN
		"availability": value=availability(float(args[0]),float(args[1])) if args.size()==2 else NAN
		"eoq": value=eoq(float(args[0]),float(args[1]),float(args[2])) if args.size()==3 else NAN
		"npv": value=npv(args[0],float(args[1])) if args.size()==2 and args[0] is Array else NAN
		"life_cycle_cost": value=life_cycle_cost(args[0],float(args[1]),float(args[2]) if args.size()==3 else 0.0) if args.size() in [2,3] and args[0] is Array else NAN
		"z_for_service": value=z_for_service(float(args[0])) if args.size()==1 else NAN
		"normal_cdf": value=normal_cdf(float(args[0])) if args.size()==1 else NAN
		"ahp_weight": # [matrix, criterion index from 0]
			var h: Dictionary=ahp(args[0]) if args.size()==2 and args[0] is Array else {}
			value=h.weights[int(args[1])] if h.has("weights") and int(args[1])>=0 and int(args[1])<h.weights.size() else NAN
		"failure_cost": value=float(args[0])+float(args[1])*float(args[2]) if args.size()==3 else NAN # repair + hours x lost output per hour
		"age_interval": value=age_interval(float(args[0]),float(args[1]),float(args[2]),float(args[3])) if args.size()==4 else NAN # [MTTF, Weibull alpha, planned cost, failure cost]
		"imr": value=imr_limits(args[0]).get(str(args[1]),NAN) if args.size()==2 and args[0] is Array else NAN # [readings, key]
		"xbar_r": value=xbar_r_limits(args[0],float(args[1]),float(args[2]),float(args[3])).get(str(args[4]),NAN) if args.size()==5 and args[0] is Array else NAN # [groups, A2, D3, D4, key]
		"capability": value=capability(float(args[0]),float(args[1]),float(args[2]),float(args[3])).get(str(args[4]),NAN) if args.size()==5 else NAN # [mean, sd, LSL, USL, key]
		"pooled_sd": value=pooled_sd(args[0]) if args.size()==1 and args[0] is Array else NAN
		"gauge_rr": value=gauge_rr(float(args[0]),float(args[1]),float(args[2]),int(args[3]),int(args[4]),int(args[5])).get(str(args[6]),NAN) if args.size()==7 else NAN # [SS operator, SS interaction, SS repeat, parts, operators, repeats, key]
		"percent": value=percent(float(args[0]),float(args[1])) if args.size()==2 else NAN
		"safety_distance": value=safety_distance(float(args[0]),float(args[1])) if args.size()==2 else NAN
		"sling_leg": value=sling_leg(float(args[0]),float(args[1]),float(args[2])) if args.size()==3 else NAN # [load, this leg's angle, other leg's angle], degrees from horizontal
		"takt": value=StandardWork.takt(float(args[0]),float(args[1])).get("takt",NAN) if args.size()==2 else NAN # [available time, units], in the time's unit
		"runs": value=float(runs(args[0],float(args[1])).get(str(args[2]),NAN)) if args.size()==3 and args[0] is Array else NAN # [readings in time order, centre, key]
		"run_rule": value=float(run_rule(args[0],float(args[1]),float(args[2]),int(args[3]))) if args.size()==4 and args[0] is Array and int(args[3]) in [1,2,3,4] and float(args[2])>0.0 else NAN # [readings, centre, sigma, rule 1 to 4]
		"mrp": # [gross, scheduled, on hand, lead, lot, safety, key, period from 1]
			var plan=mrp(args[0],args[1],float(args[2]),int(args[3]),float(args[4]),float(args[5])).get(str(args[6]),NAN) if args.size()==8 and args[0] is Array and args[1] is Array else NAN
			value=plan if not plan is Array else plan[int(args[7])-1] if int(args[7])>=1 and int(args[7])<=plan.size() else NAN
		"critical_path": # [tasks, "finish"] or [tasks, "early", "end", "late" or "float", task]
			var net: Dictionary=critical_path(args[0]) if args.size() in [2,3] and args[0] is Dictionary else {}
			value=net.get("tasks",{}).get(str(args[2]),{}).get(str(args[1]),NAN) if args.size()==3 else (net.get("finish",NAN) if args.size()==2 and str(args[1])=="finish" else NAN)
	if not ok(value): return {"error":"Those inputs do not fit %s." % name}
	return {"value":float(value)}
