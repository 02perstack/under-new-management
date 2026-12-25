extends RefCounted
## Instructor cohort view (#143) and proposed course pass rule (#144). Pure functions over learner-record dictionaries
## (LearnerRecord.data, e.g. read from exported files). Only assessed attempts carry a process score; null is never zero.
## Attempts are identified by (learner_id, attempt_id), so importing the same file twice changes nothing. Not a certificate.
const Units=preload("res://game/sim/units.gd")
const POLICIES=["latest","best","first"]
const RULE_FILE="res://Training/course-rule.json"
## #1016: per-level pass marks (draft, docs/PASS_MARKS.md). They replace the rule file's min_score.
const MARKS_FILE="res://game/data/pass_marks.json"
const GhostVariants=preload("res://game/sim/ghost_variants.gd")
const Experiment=preload("res://game/sim/experiment.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")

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
			if seen.has(key) or a.has("hazard") or a.has("lesson"): continue # lessons are on the completion record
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
		# #102: first, latest and best are always kept, so a view counting one still shows the others.
		var picks:={"first":null,"latest":null,"best":null}
		if not assessed.is_empty():
			picks={"first":assessed[0],"latest":assessed[-1],"best":assessed.reduce(func(m,a): return a if a.process_score>m.process_score else m)}
		var pick=picks[policy]
		for p in picks: picks[p]=null if picks[p]==null else float(picks[p].process_score)
		rows.append({"first":picks.first,"latest":picks.latest,"best":picks.best,"learner_id":cell.learner_id,"name":cell.name,"case":cell.case,"rubric_version":cell.rubric_version,"attempts":cell.attempts.size(),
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

## One course level's rule from the rule file, in the shape evaluate() takes, with that level's pass mark and case floor
## from MARKS_FILE (or its default). Returns no mark at all if MARKS_FILE is unreadable, so nothing can pass by accident.
static func level_rule(rule: Dictionary, level: String) -> Dictionary:
	var marks=JSON.parse_string(FileAccess.get_file_as_string(MARKS_FILE))
	var course: Dictionary=marks.get("course_level",{}) if marks is Dictionary else {}
	var mark: Dictionary=course.get("levels",{}).get(level,course.get("default",{"min_score":INF,"case_floor":INF}))
	return rule.get("levels",{}).get(level,{}).merged({"rubric_version":rule.get("rubric_version"),"min_score":mark.min_score,"case_floor":mark.case_floor},true)

## Draft pass rule: every mandatory case needs an assessed, completed attempt; the mean of the mandatory cases' selected
## scores must reach min_score and none may be below case_floor (if the rule has one). A pass counts each learner's best
## attempt (#102 decision). Returns {passes, reasons, mean, missing}. Missing or unassessed never qualifies.
static func evaluate(record: Dictionary, rule: Dictionary, policy: String="best") -> Dictionary:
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
		for c in rule.mandatory_cases:
			if scores[c]<float(rule.get("case_floor",0)): reasons.append("%s scored %s, below the case floor of %s" % [c,"%.1f" % scores[c],"%.1f" % float(rule.case_floor)])
		if mean<rule.min_score: reasons.append("mean %s is below %s" % ["%.1f" % mean,"%.1f" % float(rule.min_score)])
	return {"passes":reasons.is_empty() and mean!=null,"reasons":reasons,"mean":mean,"missing":missing}

## #66: the team result file, in the comparison export's format. The menu's own export exists only in debug builds.
static func team_export(model, ghost) -> String:
	return JSON.stringify({"format_version":1,"record_type":"shift_snapshot","time_unit":"simulated minute","distance_unit":"tile",
		"experiment":{},"current":model.s,"baseline":ghost.s})

## One team's row, read from that team's comparison export (the team result file). Returns {error} instead of
## guessing. The figures come from the exported factory itself, so they are the ones the team's own report shows.
static func team_result(text: String) -> Dictionary:
	if text.to_utf8_buffer().size()>GhostVariants.MAX_BYTES: return {"error":"The file is too large."}
	var parser=JSON.new()
	if parser.parse(text)!=OK or not parser.data is Dictionary or not Units.whole(parser.data.get("format_version"),1,1):
		return {"error":"This is not a comparison export."}
	var data: Dictionary=SaveValidation.normalize(parser.data)
	if data.get("record_type")!="shift_snapshot": return {"error":"This is a Ghost trial. Export the shift's comparison instead."}
	var saved: Dictionary=GhostVariants.restore_models({"plan":data.get("current"),"baseline":data.get("baseline")})
	if saved.has("error"): return saved
	var model=saved.plan
	var orders: Array=model.s.jobs.filter(func(job): return not job.has("component_for"))
	var due: Array=orders.filter(func(job): return int(job.due)<=int(model.s.minute))
	var attempt=model.s.get("learner_attempt")
	var quality: Dictionary=model.quality_metrics()
	return {"attempt_id":str(attempt.id) if attempt is Dictionary and attempt.has("id") else JSON.stringify(data.current).sha256_text(),
		"case":str(model.s.workplace.name) if model.is_workplace() else model.mode(),
		"horizon":[model.shift_start(),int(model.s.minute)],
		"due":due.size(),"on_time":due.filter(func(job): return int(job.finished)>=0 and int(job.finished)<=int(job.due)).size(),
		"delivered":int(model.s.completed),"cash":int(model.s.cash),
		"safety":model.s.get("safety_incidents",[]).size(),"first_passes":int(quality.first_passes),"first_checks":int(quality.first_checks),
		"decisions":Experiment.compare_inputs(model,saved.baseline)}

## "" when `result` can join `results`, else why not.
static func team_problem(results: Array, result: Dictionary) -> String:
	for other in results:
		if other.attempt_id==result.attempt_id: return "This attempt is already in the class comparison."
		if other.team==result.team: return "That team name is already used."
		if other.case!=result.case: return "This file is for another case: %s." % result.case
		if other.horizon!=result.horizon: return "This file covers minute %d to %d, not the same period as the others." % result.horizon
	return ""

## Rows in team-name order, or ranked by on-time orders. Equal teams share a rank and stay in name order.
static func team_table(results: Array, ranked: bool) -> Array:
	var rows: Array=results.duplicate(true)
	rows.sort_custom(func(a,b):
		if ranked and a.on_time!=b.on_time: return a.on_time>b.on_time
		return a.team.naturalnocasecmp_to(b.team)<0)
	for row in rows:
		row.rank=1+rows.filter(func(other): return other.on_time>row.on_time).size() if ranked else 0
		row.attainment=null if row.due==0 else 100.0*row.on_time/row.due
	return rows
