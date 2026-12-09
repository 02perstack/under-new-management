extends RefCounted
## Instructor cohort view (#143) and proposed course pass rule (#144). Pure functions over learner-record dictionaries
## (LearnerRecord.data, e.g. read from exported files). Only assessed attempts carry a process score; null is never zero.
## Attempts are identified by (learner_id, attempt_id), so importing the same file twice changes nothing. Not a certificate.
const POLICIES=["latest","best","first"]
const RULE_FILE="res://Training/course-rule.json"

## One attempt per learner, case and rubric version, chosen by `policy` among that learner's assessed attempts.
static func cohort(records: Array, policy: String="latest") -> Dictionary:
	if not policy in POLICIES: return {"error":"policy must be latest, best or first"}
	var seen:={}
	var learners:={}
	var cells:={} # "learner|case|rubric" -> {row, picks}
	for r in records:
		if not r is Dictionary or not r.get("attempts") is Array: continue
		var lid: String=str(r.get("learner_id",""))
		learners[lid]=str(r.get("display_name",""))
		var ordered: Array=r.attempts.duplicate()
		ordered.sort_custom(func(x,y): return x.get("rubric_version")!=null and y.get("rubric_version")==null)
		for a in ordered:
			var key: String="%s|%s" % [lid,a.get("attempt_id","")]
			if seen.has(key): continue
			seen[key]=true
			var cell_key: String="%s|%s|%s" % [lid,a.get("scenario",""),a.get("rubric_version",null)]
			if a.get("rubric_version")==null: # an unassessed attempt joins the learner's cell for that case
				for k in cells: if k.begins_with("%s|%s|" % [lid,a.get("scenario","")]): cell_key=k
			var cell: Dictionary=cells.get_or_add(cell_key,{"learner_id":lid,"name":learners[lid],"case":a.get("scenario",""),"rubric_version":a.get("rubric_version",null),"attempts":[]})
			cell.attempts.append(a)
	var rows: Array=[]
	for cell in cells.values():
		var assessed: Array=cell.attempts.filter(func(a): return a.get("process_score")!=null)
		assessed.sort_custom(func(x,y): return str(x.get("finished",""))<str(y.get("finished","")))
		var pick=null
		if not assessed.is_empty():
			match policy:
				"latest": pick=assessed[-1]
				"first": pick=assessed[0]
				_: pick=assessed.reduce(func(m,a): return a if a.process_score>m.process_score else m)
		rows.append({"learner_id":cell.learner_id,"name":cell.name,"case":cell.case,"rubric_version":cell.rubric_version,"attempts":cell.attempts.size(),
			"attempt_ids":cell.attempts.map(func(a): return a.attempt_id),"score":null if pick==null else float(pick.process_score),
			"period":"" if pick==null else str(pick.get("finished","")).left(7)})
	rows.sort_custom(func(x,y): return "%s|%s" % [x.learner_id,x.case]<"%s|%s" % [y.learner_id,y.case])
	var by_case:={}
	for row in rows:
		var c: Dictionary=by_case.get_or_add(row.case,{"learners":0,"assessed":0,"sum":0.0})
		c.learners+=1
		if row.score!=null:
			c.assessed+=1
			c.sum+=row.score
	for c in by_case.values(): c["mean"]=null if c.assessed==0 else c.sum/c.assessed
	return {"policy":policy,"rows":rows,"by_case":by_case,"learner_count":learners.size()}

## Mean assessed score per period (YYYY-MM) for the rows of cohort(); unassessed rows have no period.
static func by_period(view: Dictionary) -> Dictionary:
	var acc:={}
	for row in view.rows:
		if row.score==null: continue
		var p: Dictionary=acc.get_or_add(row.period,{"n":0,"sum":0.0})
		p.n+=1
		p.sum+=row.score
	var out:={}
	for k in acc: out[k]={"n":acc[k].n,"mean":acc[k].sum/acc[k].n}
	return out

static func load_rule() -> Dictionary:
	var parsed=JSON.parse_string(FileAccess.get_file_as_string(RULE_FILE))
	return parsed if parsed is Dictionary else {}

## Proposed pass rule: every mandatory case needs an assessed, completed attempt, and the mean of the mandatory cases'
## selected scores must reach min_score. Returns {passes, reasons, mean, missing}. Missing or unassessed never qualifies.
static func evaluate(record: Dictionary, rule: Dictionary, policy: String="latest") -> Dictionary:
	var view: Dictionary=cohort([record],policy)
	if view.has("error"): return {"passes":false,"reasons":[view.error],"mean":null,"missing":[]}
	var scores:={}
	for row in view.rows:
		if row.score==null: continue
		var completed: bool=record.attempts.any(func(a): return a.scenario==row.case and a.status=="completed" and a.get("process_score")!=null)
		if completed and row.rubric_version==rule.get("rubric_version",row.rubric_version): scores[row.case]=row.score
	var missing: Array=rule.get("mandatory_cases",[]).filter(func(c): return not scores.has(c))
	var reasons: Array=missing.map(func(c): return "no assessed, completed attempt of "+c)
	var mean=null
	if missing.is_empty() and not scores.is_empty():
		var total:=0.0
		for c in rule.mandatory_cases: total+=scores[c]
		mean=total/rule.mandatory_cases.size()
		if mean<rule.min_score: reasons.append("mean %.1f is below %.1f" % [mean,float(rule.min_score)])
	return {"passes":reasons.is_empty() and mean!=null,"reasons":reasons,"mean":mean,"missing":missing}
