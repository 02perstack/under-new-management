extends RefCounted
## Instructor cohort view (#143) and proposed course pass rule (#144). Pure functions over learner-record dictionaries
## (LearnerRecord.data, e.g. read from exported files). Only assessed attempts carry a process score; null is never zero.
## Attempts are identified by (learner_id, attempt_id), so importing the same file twice changes nothing. Not a certificate.
const Units=preload("res://game/sim/units.gd")
const FileVersion=preload("res://game/sim/file_version.gd")
const POLICIES=["latest","best","first"]
const RULE_FILE="res://Training/course-rule.json"
## #1016: per-level pass marks (draft, docs/PASS_MARKS.md). They replace the rule file's min_score.
const MARKS_FILE="res://game/data/pass_marks.json"
const GhostVariants=preload("res://game/sim/ghost_variants.gd")
const Experiment=preload("res://game/sim/experiment.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const LearnerRecord=preload("res://game/sim/learner_record.gd")
const RunRubric=preload("res://game/sim/run_rubric.gd")
const Moments=preload("res://game/sim/debrief_moments.gd")

## One attempt per learner, case and rubric version, chosen by `policy` among that learner's assessed attempts.
static func cohort(records: Array, policy: String="latest") -> Dictionary:
	if not policy in POLICIES: return {"error":"policy must be latest, best or first"}
	var seen:={}
	var learners:={}
	var cells:={} # "learner|case|rubric" -> {row, picks}
	var last_cell:={} # "learner|case" -> the cell made last, so a class of a thousand is not searched for each attempt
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
				cell_key=last_cell.get("%s|%s" % [lid,a.get("scenario","")],cell_key)
			if not cells.has(cell_key): last_cell["%s|%s" % [lid,a.get("scenario","")]]=cell_key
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

## #1790: who came back for a follow-up, beside the scores. Everybody with an attempt was invited; a learner whose record never
## arrived is unknown here. A missing follow-up is counted as missing and never as zero. `after` is the mean of the assessed follow-ups.
## `before` and `after_paired` are means over the `paired` learners who also have a score from before it, so the same people are compared;
## `criteria` does the same for each criterion, what faded most first. `before_missing` is the first mean of those without an assessed
## follow-up, because the people who stay away may differ. `familiar` learners had met their follow-up case before.
## `unmarked` learners finished a follow-up case with the class, but no run of theirs has the mark: they came back, without a score.
## A mean is null when it comes from fewer than MIN_GROUP learners, or when it and a mean already shown would give away so few.
static func follow_up(records: Array) -> Dictionary:
	var learners:={}
	var opened:={}
	var last:={}
	var given:={} # follow-up case -> the first day anybody in this list took it
	for r in records:
		if not r is Dictionary or not r.get("attempts") is Array: continue
		var id: String=str(r.get("learner_id",""))
		opened[id]=LearnerRecord.first_opened(opened.get(id,{}),r.get("opened",{}))
		last[id]=LearnerRecord.last_opened([{"opened":last.get(id,{})},r])
		for a in r.attempts:
			if not LearnerRecord.is_run(a): continue
			learners.get_or_add(id,{})[str(a.get("attempt_id",""))]=a
			if a.get("follow_up")!=null: given=LearnerRecord.first_opened(given,{a.scenario:a.follow_up.date})
	var out:={"invited":learners.size(),"returned":0,"stopped":0,"missing":0,"assessed":0,"paired":0,"familiar":0,"unmarked":0,"before":null,"after":null,"after_paired":null,"before_missing":null,"criteria":[],"criteria_from":0}
	var sums:={"before":[],"after":[],"after_paired":[],"before_missing":[]}
	var levels: Array=[] # [before, after] of each learner with both
	for id in learners:
		var tries: Array=learners[id].values()
		var later: Array=tries.filter(func(a): return a.get("follow_up")!=null)
		var done: Array=later.filter(func(a): return a.get("status")=="completed")
		# Somebody who finished a follow-up case with the class came back, also when the trainer forgot the mark. Only a marked run gives a score.
		var unmarked: Array=tries.filter(func(a): return a.get("follow_up")==null and a.get("status")=="completed" and given.has(a.scenario) and str(a.get("finished","")).left(10)>=given[a.scenario])
		if later.is_empty() and not unmarked.is_empty(): out.unmarked+=1
		# The game records finished runs only, so a follow-up case that was opened with the class and never finished is a person who stopped.
		var left: bool=later.is_empty() and given.keys().any(func(case): return str(last[id].get(case,""))>=given[case])
		out["returned" if not done.is_empty() or not unmarked.is_empty() else "stopped" if left or not later.is_empty() else "missing"]+=1
		var after: Dictionary=_newest(done)
		# A score from before counts only up to the follow-up that is compared, or else up to the first one without the mark.
		var ends: Array=[after] if not after.is_empty() else unmarked if later.is_empty() else []
		var before: Dictionary=_newest(tries.filter(func(a): return a.get("follow_up")==null and not a in unmarked and ends.all(func(end): return str(a.get("finished",""))<=str(end.get("finished","")))))
		if after.is_empty():
			if not before.is_empty(): sums.before_missing.append(float(before.process_score))
			continue
		out.assessed+=1
		if LearnerRecord.met_before(tries,opened[id],after): out.familiar+=1
		sums.after.append(float(after.process_score))
		if before.is_empty(): continue
		out.paired+=1
		sums.before.append(float(before.process_score))
		sums.after_paired.append(float(after.process_score))
		var pair: Array=[_levels(before),_levels(after)]
		if not {} in pair: levels.append(pair)
	# The learners with criteria are among the paired, and those among the assessed: the difference of two shown means is a group too.
	var shown: Array=[]
	var large:=func(size: int) -> bool:
		if size<MIN_GROUP or shown.any(func(other): return other!=size and absi(other-size)<MIN_GROUP): return false
		shown.append(size)
		return true
	if large.call(out.paired): for key in ["before","after_paired"]: out[key]=mean(sums[key])
	if large.call(out.assessed): out.after=mean(sums.after)
	if sums.before_missing.size()>=MIN_GROUP: out.before_missing=mean(sums.before_missing)
	if large.call(levels.size()):
		out.criteria_from=levels.size()
		out.criteria=RunRubric.CRITERIA.map(func(c): return {"criterion":c,"before":mean(levels.map(func(pair): return float(pair[0][c]))),"after":mean(levels.map(func(pair): return float(pair[1][c])))})
		out.criteria.sort_custom(func(x,y): return x.criterion<y.criterion if x.after-x.before==y.after-y.before else x.after-x.before<y.after-y.before)
	return out

static func _newest(attempts: Array) -> Dictionary:
	var scored: Array=attempts.filter(func(a): return a.get("process_score")!=null)
	scored.sort_custom(func(x,y): return str(x.get("finished",""))<str(y.get("finished","")))
	return {} if scored.is_empty() else scored[-1]

## The level of every criterion in the newest assessment, or {} when a file does not give them all.
static func _levels(attempt: Dictionary) -> Dictionary:
	var kept=attempt.get("assessments")
	var given=kept[-1].get("levels") if kept is Array and not kept.is_empty() and kept[-1] is Dictionary else null
	return given if given is Dictionary and RunRubric.CRITERIA.all(func(c): return Units.whole(given.get(c),0,RunRubric.MAX_LEVEL)) else {}

static func mean(values: Array) -> float:
	return values.reduce(func(sum,value): return sum+value,0.0)/values.size()

## #1785: a group of fewer people is never shown. 39 of the 50 US states and Washington DC used 10 for school results in 2010
## (NCES 2011-603, SLDS Technical Brief 3, https://nces.ed.gov/pubs2011/2011603.pdf), which also describes hiding a second group.
const MIN_GROUP=10
## Two-sided 95% values of Student's t: [degrees of freedom, value]. The row at or below the real number is used, so a range is never too narrow.
const T95=[[9,2.262],[10,2.228],[12,2.179],[15,2.131],[20,2.086],[30,2.042],[60,2.000],[120,1.980]]

## #1540: assessed scores by a group the learners named themselves; `question` is a key of a record's `about`. Each learner counts
## once, with the mean of their assessed cases. Learners in a small group, or without an answer, are together `rest`, without a name or
## a mean. When `rest` itself is small it could be worked out from the total, so the smallest shown group joins it.
static func groups(records: Array, question: String, policy: String="latest") -> Dictionary:
	var scores:={}
	for row in cohort(records,policy).get("rows",[]): if row.score!=null: scores.get_or_add(row.learner_id,[]).append(row.score)
	var said:={}
	for r in records: if r is Dictionary and r.get("about") is Dictionary: said[str(r.get("learner_id",""))]=str(r.about.get(question,"")).strip_edges()
	var named:={}
	var rest: Array=[]
	for id in scores:
		var answer: String=said.get(id,"")
		if answer.is_empty(): rest.append(mean(scores[id]))
		else: named.get_or_add(answer.to_lower(),{"name":answer,"values":[]}).values.append(mean(scores[id]))
	var shown: Array=[]
	for group in named.values():
		if group.values.size()<MIN_GROUP: rest.append_array(group.values)
		else: shown.append(group)
	shown.sort_custom(func(x,y): return x.name<y.name if x.values.size()==y.values.size() else x.values.size()>y.values.size())
	while not rest.is_empty() and rest.size()<MIN_GROUP and not shown.is_empty(): rest.append_array(shown.pop_back().values)
	return {"learners":scores.size(),"rest":rest.size(),"shown":shown.map(func(group): return summary(group.name,group.values)),
		"differences":shown.slice(1).map(func(group): return difference(shown[0].name,shown[0].values,group.name,group.values))}

static func summary(name: String, values: Array) -> Dictionary:
	var middle: float=mean(values)
	var margin: float=t95(values.size()-1)*sqrt(spread(values)/values.size())
	return {"name":name,"n":values.size(),"mean":middle,"low":maxf(0.0,middle-margin),"high":minf(100.0,middle+margin)}

## #1789: Welch's comparison of two means, with the smaller group's degrees of freedom. `clear` is true when the range leaves out zero.
static func difference(a_name: String, a: Array, b_name: String, b: Array) -> Dictionary:
	var gap: float=mean(a)-mean(b)
	var margin: float=t95(mini(a.size(),b.size())-1)*sqrt(spread(a)/a.size()+spread(b)/b.size())
	return {"a":a_name,"b":b_name,"gap":gap,"low":gap-margin,"high":gap+margin,"clear":absf(gap)>margin+0.000001}

static func spread(values: Array) -> float:
	var middle: float=mean(values)
	return values.reduce(func(sum,value): return sum+pow(value-middle,2.0),0.0)/(values.size()-1)

static func t95(freedom: int) -> float:
	return T95.filter(func(row): return row[0]<=freedom)[-1][1]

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
	var read:=parser.parse(text)
	var wrong_version: String=FileVersion.refusal(parser.data.get("format_version")) if read==OK and parser.data is Dictionary else ""
	if not wrong_version.is_empty(): return {"error":wrong_version}
	if read!=OK or not parser.data is Dictionary or not Units.whole(parser.data.get("format_version"),1,1):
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
		"decisions":Experiment.compare_inputs(model,saved.baseline),"choices":Moments.choices(model,saved.baseline)}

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
