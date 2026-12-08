extends RefCounted
## ACC-303 (#232): DMAIC = gauge validity, stratification and a control plan. Measure records the gauge check and
## the baseline by stratum; Improve's claim is judged on the rate RE-WEIGHTED TO THE BASELINE MIX, so a mix shift
## is not an improvement (20/200 -> 8/200 with a changed mix is still 0.10 at equal mix, inside 3-sigma limits).
## Control needs a later window, an owner and a reaction limit, and a sustained result against the target.

const R=preload("res://game/sim/project_record.gd")
const STEPS=["define","measure","analyse","improve","control"]
const CRITERIA=["Operational definition and target","Gauge and stratified baseline","Improvement claim at equal mix","Control plan and decision"]
const GAUGE_MIN=0.9

static func check(p: Dictionary, name: String, data: Dictionary, minute: int) -> String:
	match name:
		"define":
			var target: float=R.num(data,"target_rate")
			if R.txt(data,"definition").is_empty() or R.txt(data,"unit").is_empty() or target<=0.0 or target>=1.0: return "Define the defect, the unit counted and a target rate between 0 and 1."
		"measure":
			if not R.strata_ok(data.get("base")) or int(R.num(data,"gauge_trials"))<=0 or R.num(data,"gauge_agree")<0.0 or R.num(data,"gauge_agree")>R.num(data,"gauge_trials"): return "Record the gauge check and the baseline by stratum."
			if not data.get("gauge_ok") is bool: return "Decide whether the measurement system is good enough."
		"analyse":
			if R.txt(data,"cause").is_empty() or R.txt(data,"stratum").is_empty(): return "Name the suspected cause and the stratum it concentrates in."
		"improve":
			var base: Array=R.step_data(p,"measure").get("base",[])
			if not R.strata_ok(data.get("after")) or not R.same_strata(base,data.after): return "Measure the same strata as the baseline: a different denominator is not comparable."
			if R.num(data,"cost")<0.0 or not data.has("cost") or data.get("claim") not in ["improved","no_change"]: return "Record the cost and whether the improvement is demonstrated."
		"control":
			var n: int=int(R.num(data,"n"))
			if n<=0 or R.num(data,"d")<0.0 or R.num(data,"d")>n or R.txt(data,"owner").is_empty() or R.num(data,"reaction_limit")<=0.0: return "Record a later window, an owner and a reaction limit."
			if minute<=R.step_minute(p,"improve") or data.get("decision") not in ["adopt","revise"]: return "Control is measured after the improvement; adopt or revise."
	return ""

static func gauge_good(measure: Dictionary) -> bool:
	return R.num(measure,"gauge_agree")/maxf(1.0,R.num(measure,"gauge_trials"))>=GAUGE_MIN

## True only when the rate at the baseline mix falls below the baseline's lower 3-sigma limit.
static func improved(p: Dictionary) -> bool:
	var base: Array=R.step_data(p,"measure").get("base",[])
	var after=R.step_data(p,"improve").get("after",[])
	if not R.strata_ok(base) or not R.strata_ok(after) or not R.same_strata(base,after): return false
	var t: Array=R.totals(base)
	return R.adjusted_rate(base,after)<R.lower_limit(t[0],t[1],R.totals(after)[1])

static func sustained(p: Dictionary) -> bool:
	var c: Dictionary=R.step_data(p,"control")
	return improved(p) and R.rate(R.num(c,"d"),R.num(c,"n"))<=R.num(R.step_data(p,"define"),"target_rate")

static func score(p: Dictionary) -> Array:
	var define: Dictionary=R.step_data(p,"define")
	var measure: Dictionary=R.step_data(p,"measure")
	var base=measure.get("base",[])
	var crude: float=0.0
	if R.strata_ok(base): crude=R.rate(R.totals(base)[0],R.totals(base)[1])
	var defined := 2 if R.num(define,"target_rate")<crude else 1
	# Measurement: a correct gauge decision, and the stratum with the highest baseline rate named.
	var worst := ""
	var worst_rate := -1.0
	if R.strata_ok(base):
		for row in base:
			if R.rate(row[1],row[2])>worst_rate:
				worst_rate=R.rate(row[1],row[2])
				worst=row[0]
	var measured := 0
	if measure.get("gauge_ok")==gauge_good(measure): measured+=1
	if R.txt(R.step_data(p,"analyse"),"stratum")==worst: measured+=1
	var claim := 2 if (R.step_data(p,"improve").get("claim")=="improved")==improved(p) else 0
	var control: Dictionary=R.step_data(p,"control")
	var control_plan := 0
	# A comparable later window: at least half the baseline's units.
	if R.strata_ok(base) and int(R.num(control,"n"))*2>=R.totals(base)[1]: control_plan+=1
	if (control.get("decision")=="adopt")==sustained(p): control_plan+=1
	return [defined,measured,claim,control_plan]

## 2 = improved at equal mix and sustained; 1 = improved but not sustained; 0 = no demonstrated gain.
static func outcome(p: Dictionary) -> int:
	return 2 if sustained(p) else (1 if improved(p) else 0)
