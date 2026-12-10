extends RefCounted
## Calibration error report (#149). Pairs measured observations with simulated results of equal-length windows and
## reports fit and holdout separately, with error = simulation minus observation. Zero bias does not establish accuracy,
## and any tolerance is a client decision, so none is applied here. Not a calibrated-simulator claim.
const REFERENCE="res://Training/calibration-reference.json"
const SPLITS=["fit","holdout"]
const MAX_OBS=500

static func load_reference() -> Dictionary:
	var parsed=JSON.parse_string(FileAccess.get_file_as_string(REFERENCE))
	return parsed if parsed is Dictionary else {}

## data: {metric, unit?, observations:[{id, split, observed, simulated}]}. Returns {error} or {fit,holdout} each
## {n, mae, bias, rmse, missing}, or null for an empty split. A row lacking observed or simulated is counted as missing and
## never zero-filled; windows of different length are refused; a window_id (default: the id) used in both splits sets
## independent=false. An optional data.tolerance {holdout_mae_max} adds holdout_within_tolerance (client-agreed only).
static func report(data: Dictionary) -> Dictionary:
	var obs=data.get("observations")
	if not obs is Array or obs.is_empty(): return {"error":"observations are missing"}
	if obs.size()>MAX_OBS: return {"error":"too many observations"}
	var errs:={"fit":[],"holdout":[]}
	var missing:={"fit":0,"holdout":0}
	var windows:={"fit":{},"holdout":{}}
	var ids:={}
	for o in obs:
		if not o is Dictionary or not str(o.get("id","")).length()>0: return {"error":"each observation needs an id"}
		if ids.has(o.id): return {"error":"duplicate observation id "+str(o.id)}
		ids[o.id]=true
		if not o.get("split") in SPLITS: return {"error":"%s: split must be fit or holdout" % o.id}
		if o.has("window_minutes") and data.has("window_minutes") and o.window_minutes!=data.window_minutes:
			return {"error":"%s: window length differs from the other observations" % o.id}
		windows[o.split][str(o.get("window_id",o.id))]=true
		if not ((o.get("observed") is int or o.get("observed") is float) and (o.get("simulated") is int or o.get("simulated") is float)):
			missing[o.split]+=1
			continue
		errs[o.split].append(float(o.simulated)-float(o.observed))
	var out:={"metric":str(data.get("metric","")),"convention":"simulation minus observation","independent":true}
	for w in windows.fit: if windows.holdout.has(w): out.independent=false
	for s in SPLITS:
		out[s]=_stats(errs[s])
		if out[s]!=null: out[s]["missing"]=missing[s]
	var tol=data.get("tolerance")
	if tol is Dictionary and out.holdout!=null and (tol.get("holdout_mae_max") is float or tol.get("holdout_mae_max") is int): out["holdout_within_tolerance"]=out.holdout.mae<=tol.holdout_mae_max
	return out

static func _stats(e: Array):
	if e.is_empty(): return null
	var abs_sum:=0.0
	var sum:=0.0
	var sq:=0.0
	for x in e:
		abs_sum+=absf(x)
		sum+=x
		sq+=x*x
	return {"n":e.size(),"mae":abs_sum/e.size(),"bias":sum/e.size(),"rmse":sqrt(sq/e.size())}

## ---- #149: the calibration run. The case itself supplies the simulated value, so nobody types it.
const METRICS={"orders":"Orders delivered","units":"Units delivered","on_time":"Orders delivered on time"}
const FILE="user://calibration.json"
const MAX_ROWS_TEXT=16384

## One deterministic run of the case from its opening state to the end of its operating window.
static func run_case(source: String) -> Dictionary:
	var parsed: Dictionary=load("res://game/sim/scenario_io.gd").parse(source)
	if parsed.has("error"): return parsed
	var model=parsed.model
	var window: int=model.shift_limit()
	while int(model.s.minute)<window and not model.shift_ended(): model.tick()
	var done: Array=model.s.jobs.filter(func(job): return int(job.finished)>=0 and not job.has("component_for"))
	return {"window_minutes":window,"case":str(model.s.workplace.name),"case_sha256":source_hash(source),
		"input_sources":model.s.workplace.get("input_sources",{}),
		"simulated":{"orders":done.size(),"units":done.reduce(func(sum,job): return sum+int(job.units),0),"on_time":model.on_time()}}

## Whitespace and key order do not change the case.
static func source_hash(source: String) -> String:
	var parsed=JSON.parse_string(source)
	return JSON.stringify(parsed,"",true).sha256_text() if parsed!=null else ""

## One row per line: "fit or holdout, window name, window minutes, measured value". A blank value is missing.
## Returns the data report() reads, with the case, its version and run conditions kept alongside.
static func calibrate(source: String, rows: String, metric: String, tolerance: float=-1.0) -> Dictionary:
	if not METRICS.has(metric): return {"error":"Choose a measured quantity."}
	if rows.length()>MAX_ROWS_TEXT: return {"error":"The measured data is too long."}
	var observations: Array=[]
	var run: Dictionary=run_case(source)
	if run.has("error"): return run
	var number:=0
	for line in rows.split("\n"):
		number+=1
		if line.strip_edges().is_empty(): continue
		var cells: Array=Array(line.split(",")).map(func(cell): return cell.strip_edges())
		if cells.size()!=4 or not cells[0] in SPLITS or cells[1].is_empty() or not str(cells[2]).is_valid_int() \
			or not (str(cells[3]).is_empty() or (str(cells[3]).is_valid_float() and is_finite(float(cells[3])) and float(cells[3])>=0)):
			return {"error":"Line %d: write fit or holdout, a window name, its minutes and the measured value." % number}
		if int(cells[2])!=run.window_minutes:
			return {"error":"Line %d: the measured window is %s minutes but the case runs %d. Set the case operating horizon to match." % [number,cells[2],run.window_minutes]}
		var row:={"id":"%s %s" % [cells[0],cells[1]],"split":cells[0],"window_id":cells[1],"window_minutes":int(cells[2]),"simulated":run.simulated[metric]}
		if not str(cells[3]).is_empty(): row.observed=float(cells[3])
		observations.append(row)
	var data:={"metric":metric,"window_minutes":run.window_minutes,"case":run.case,"case_sha256":run.case_sha256,
		"input_sources":run.input_sources,"observations":observations}
	if tolerance>=0: data.tolerance={"holdout_mae_max":tolerance}
	var result: Dictionary=report(data)
	if result.has("error"): return result
	return {"data":data,"report":result,"simulated":run.simulated[metric]}
