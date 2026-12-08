extends RefCounted
## Rubric scoring of a run (#142). The PROCESS score rates how the learner reasoned, from evidence an assessor
## recorded; the OUTCOME score rates what the simulation produced. They are never blended, so a lucky result after a
## poor decision cannot score high and a sound decision hit by bad luck cannot score low. A criterion nobody has
## assessed is unassessed (null), never zero; a partly assessed run shows pending, not a total.
## Neither number is a certificate or a verified human competency (see learner_record.gd).
const VERSION=1
const CRITERIA=["problem_identification","evidence_collection","interpretation","risk_awareness","decision_justification","execution","measurement","follow_up","reflection"]
const MAX_LEVEL=2
# Design assumptions, not research findings: weights are adjustable within [MIN_WEIGHT, MAX_WEIGHT] so no criterion
# can be removed or dominate. Reasoning-before-action criteria weigh slightly more than the closing ones.
const MIN_WEIGHT=1.0
const MAX_WEIGHT=3.0
const WEIGHTS={"problem_identification":2.0,"evidence_collection":2.0,"interpretation":2.0,"risk_awareness":1.5,"decision_justification":2.0,"execution":1.0,"measurement":1.5,"follow_up":1.0,"reflection":1.0}

## run: {"process": {criterion: {"level": 0..2, "evidence": text}}, "outcome": {"on_time": n, "orders": n}}.
## Returns {process: {lines, total (0..100 or null), assessed, pending}, outcome: {score (0..100 or null)}, error}.
static func score(run: Dictionary, weights: Dictionary=WEIGHTS) -> Dictionary:
	for c in CRITERIA:
		var w=weights.get(c,null)
		if not (w is float or w is int) or w<MIN_WEIGHT or w>MAX_WEIGHT: return {"error":"weight for %s must be within %s..%s" % [c,MIN_WEIGHT,MAX_WEIGHT]}
	var given: Dictionary=run.get("process",{})
	var lines: Array=[]
	var sum:=0.0
	var total_weight:=0.0
	var assessed:=0
	for c in CRITERIA:
		var entry=given.get(c,null)
		if entry==null:
			lines.append({"criterion":c,"level":null,"evidence":""})
			continue
		var level=entry.get("level",null)
		if not level is int or level<0 or level>MAX_LEVEL: return {"error":"%s level must be an integer 0..%d" % [c,MAX_LEVEL]}
		lines.append({"criterion":c,"level":level,"evidence":str(entry.get("evidence",""))})
		assessed+=1
		sum+=weights[c]*level/MAX_LEVEL
		total_weight+=weights[c]
	var pending: bool=assessed<CRITERIA.size()
	var out: Dictionary=run.get("outcome",{})
	var orders: int=int(out.get("orders",0))
	var outcome=null
	if orders>0: outcome=clampf(100.0*float(out.get("on_time",0))/orders,0.0,100.0)
	return {"error":"","process":{"lines":lines,"total":null if pending else 100.0*sum/total_weight,"assessed":assessed,"pending":pending},"outcome":{"score":outcome}}
