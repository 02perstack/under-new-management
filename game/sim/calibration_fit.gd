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
