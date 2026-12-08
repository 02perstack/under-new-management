extends RefCounted
## ACC-304 (#233): A3 = link integrity from current condition through cause and countermeasure to follow-up.
## Every cause cites evidence ids that exist on the current-condition page; the countermeasure names the
## hypothesis it answers; the follow-up measures the same metric after the due minute. The original hypothesis
## is kept when a failed trial leads to a revised one. A page with no measured follow-up never closes.
## The case (project.case.distractors) lists evidence that is plausible but unrelated, such as an outage elsewhere.

const R=preload("res://game/sim/project_record.gd")
const STEPS=["current","target","cause","countermeasure","followup"]
const CRITERIA=["Measurable current condition and target","Cause linked to real evidence","Countermeasure traced to the cause","Measured follow-up and revise decision"]

static func evidence_ids(p: Dictionary) -> Array:
	var ids: Array=[]
	for row in R.step_data(p,"current").get("evidence",[]):
		if row is Array and row.size()>=1: ids.append(str(row[0]))
	return ids

static func check(p: Dictionary, name: String, data: Dictionary, minute: int) -> String:
	match name:
		"current":
			var rows=data.get("evidence")
			if R.txt(data,"metric").is_empty() or not data.has("value") or not rows is Array or rows.is_empty(): return "State the metric, its current value and the evidence seen."
			var seen: Dictionary={}
			for row in rows:
				if not row is Array or row.size()<2 or not row[0] is String or not row[1] is String or seen.has(row[0]): return "Each evidence item is [id, what was seen] with a unique id."
				seen[row[0]]=true
		"target":
			if R.txt(data,"metric")!=R.txt(R.step_data(p,"current"),"metric") or not data.has("value") or R.num(data,"value")==R.num(R.step_data(p,"current"),"value"): return "Set a target on the same metric, different from today's value."
		"cause":
			var supports=data.get("supports")
			if R.txt(data,"hypothesis").is_empty() or not supports is Array or supports.is_empty(): return "Give a hypothesis and the evidence ids that support it."
			for id in supports:
				if str(id) not in evidence_ids(p): return "Evidence %s is not on the current-condition page." % str(id)
		"countermeasure":
			if data.get("addresses")!="h0" or R.txt(data,"action").is_empty() or R.txt(data,"command").is_empty() or R.txt(data,"owner").is_empty(): return "Name the action, the game command that makes it, its owner and the hypothesis (h0) it answers."
			if R.num(data,"due")<=minute: return "Set a due minute after now."
		"followup":
			var current: Dictionary=R.step_data(p,"current")
			if R.txt(data,"metric")!=R.txt(current,"metric") or not data.has("value"): return "Follow up on the same metric with a measured value."
			if minute<int(R.num(R.step_data(p,"countermeasure"),"due")): return "Follow up at or after the due minute."
			if data.get("decision") not in ["standardise","revise"]: return "Standardise or revise."
	return ""

static func met(p: Dictionary) -> bool:
	var cur: float=R.num(R.step_data(p,"current"),"value")
	var tgt: float=R.num(R.step_data(p,"target"),"value")
	var val: float=R.num(R.step_data(p,"followup"),"value")
	return val<=tgt if tgt<cur else val>=tgt

static func score(p: Dictionary) -> Array:
	var cur: Dictionary=R.step_data(p,"current")
	var tgt: Dictionary=R.step_data(p,"target")
	var cause: Dictionary=R.step_data(p,"cause")
	var counter: Dictionary=R.step_data(p,"countermeasure")
	var follow: Dictionary=R.step_data(p,"followup")
	var page := 2 if R.txt(tgt,"metric")==R.txt(cur,"metric") and R.num(tgt,"value")!=R.num(cur,"value") else 0
	var distractors: Array=p.get("case",{}).get("distractors",[])
	var real := 0
	var supports=cause.get("supports",[])
	for id in supports if supports is Array else []:
		if str(id) not in distractors and str(id) in evidence_ids(p): real+=1
	var linked := 2 if real==supports.size() and real>0 else (1 if real>0 else 0)
	var traced := 0
	if counter.get("addresses")=="h0": traced+=1
	if not R.txt(counter,"command").is_empty() and not R.txt(counter,"owner").is_empty() and R.num(counter,"due")>R.step_minute(p,"countermeasure"): traced+=1
	var decision: String=str(follow.get("decision"))
	var revised: bool=not R.txt(follow,"revised").is_empty() and R.txt(follow,"revised")!=R.txt(cause,"hypothesis")
	var followed := 2 if (decision=="standardise")==met(p) and (met(p) or revised) else (1 if decision=="revise" else 0)
	return [page,linked,traced,followed]

## 2 = target met at follow-up; 1 = moved toward the target; 0 = no movement.
static func outcome(p: Dictionary) -> int:
	if met(p): return 2
	var cur: float=R.num(R.step_data(p,"current"),"value")
	var tgt: float=R.num(R.step_data(p,"target"),"value")
	var val: float=R.num(R.step_data(p,"followup"),"value")
	return 1 if (val<cur if tgt<cur else val>cur) else 0
