extends RefCounted
## ACC-302 (#32): PDCA = a scoped trial whose prediction is locked BEFORE the change. The plan step records the
## baseline, the scope (units in the trial) and a predicted defect rate; it cannot be written after Do, because
## steps go in order. Check is judged against that locked prediction and against baseline noise (a 3-sigma
## limit for the trial's own size); Act must follow from that judgement.

const R=preload("res://game/sim/project_record.gd")
const STEPS=["plan","do","check","act"]
const CRITERIA=["Prediction locked and detectable","Trial scoped as planned","Result read against prediction and noise","Act follows the evidence"]

static func check(p: Dictionary, name: String, data: Dictionary, minute: int) -> String:
	match name:
		"plan":
			var base_d: int=int(R.num(data,"base_d"))
			var base_n: int=int(R.num(data,"base_n"))
			if R.txt(data,"change").is_empty() or base_n<=0 or base_d<0 or base_d>base_n or int(R.num(data,"scope_n"))<=0: return "Plan the change, the baseline counts and the trial size."
			if not (data.get("predicted_rate") is float or data.get("predicted_rate") is int): return "Lock a predicted defect rate before the trial."
			if R.num(data,"predicted_rate")<0.0 or R.num(data,"predicted_rate")>=R.rate(base_d,base_n): return "The prediction must be below the baseline rate to be testable."
		"do":
			if R.num(data,"cost")<0.0 or not data.has("cost"): return "Record what the change cost."
		"check":
			var n: int=int(R.num(data,"n"))
			if n<=0 or R.num(data,"d")<0.0 or R.num(data,"d")>n: return "Record defects and units measured in the trial."
			if minute<=R.step_minute(p,"do"): return "Let time pass after the change before measuring."
			if data.get("claim") not in ["met","not_met"]: return "Say whether the locked prediction was met."
		"act":
			if data.get("decision") not in ["adopt","revise","abandon"]: return "Adopt, revise or abandon."
	return ""

## Truth from the numbers: the prediction is met only if the trial rate reaches the prediction AND lies below the
## baseline's lower limit for a sample of the trial's size (otherwise it is inside ordinary variation).
static func met(p: Dictionary) -> bool:
	var plan: Dictionary=R.step_data(p,"plan")
	var chk: Dictionary=R.step_data(p,"check")
	var observed: float=R.rate(R.num(chk,"d"),R.num(chk,"n"))
	var low: float=R.lower_limit(R.num(plan,"base_d"),R.num(plan,"base_n"),R.num(chk,"n"))
	return observed<=R.num(plan,"predicted_rate") and observed<low

static func score(p: Dictionary) -> Array:
	var plan: Dictionary=R.step_data(p,"plan")
	var chk: Dictionary=R.step_data(p,"check")
	var base_rate: float=R.rate(R.num(plan,"base_d"),R.num(plan,"base_n"))
	var predicted: float=R.num(plan,"predicted_rate")
	var detectable: float=R.lower_limit(R.num(plan,"base_d"),R.num(plan,"base_n"),R.num(plan,"scope_n"))
	var prediction := 2 if predicted<detectable else (1 if predicted<base_rate else 0)
	var scope: float=R.num(chk,"n")/maxf(1.0,R.num(plan,"scope_n"))
	var scoped := 2 if scope==1.0 else (1 if scope>=0.5 and scope<=2.0 else 0)
	var truth: bool=met(p)
	var reading := 2 if (chk.get("claim")=="met")==truth else 0
	var decision: String=str(R.step_data(p,"act").get("decision"))
	var act := 2 if (decision=="adopt")==truth else (1 if truth else 0)
	return [prediction,scoped,reading,act]

static func outcome(p: Dictionary) -> int:
	var plan: Dictionary=R.step_data(p,"plan")
	var chk: Dictionary=R.step_data(p,"check")
	if met(p): return 2
	return 1 if R.rate(R.num(chk,"d"),R.num(chk,"n"))<R.rate(R.num(plan,"base_d"),R.num(plan,"base_n")) else 0
