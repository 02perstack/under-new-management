extends RefCounted

## HF-30, MF-042 (sweep): longer improvement projects and operating policies on the shared clock.
## A project records its method, department, change owner, baseline, intervention effort and cost,
## approvals, a trial window, adoption and a later review of standard work. The review checks the
## local metric the project targeted against the whole system: delivery (on-time and late), quality
## (first-pass rate and rework), safety (recorded incidents) and cash. A local gain with a system
## loss is reported as such. State lives in s.improvement_projects; valid_state() checks saves.

const KEY := "improvement_projects"
const METHODS := {"lean_flow":"Lean flow","changeover":"Changeover reduction","dmaic":"DMAIC","commissioning":"Commissioning","kaizen":"Kaizen event","policy":"Operating policy"}
const DEPARTMENTS := ["production","quality","maintenance","logistics","office","safety"]
const PHASES := ["proposed","approved","trial","adopted","abandoned","reviewed"]
const LOCAL_METRICS := ["station_worked","travel","rework_minutes","changeover_minutes"]
const MAX_PROJECTS := 32
const MAX_TEXT := 120
const MAX_APPROVALS := 4

## The whole-system snapshot every project stores as its baseline and compares at review.
static func snapshot(model, local: Dictionary={}) -> Dictionary:
	var quality: Dictionary=model.quality_metrics()
	var checks: int=int(quality.get("first_checks",0))
	var row: Dictionary={"minute":int(model.s.minute),"completed":int(model.s.completed),"late":int(model.s.late),
		"on_time":int(model.on_time()),"cash":int(round(float(model.s.cash))),"travel":int(model.s.travel),
		"first_checks":checks,"first_passes":int(quality.get("first_passes",0)),"rework_minutes":int(quality.get("rework_minutes",0)),
		"incidents":model.s.get("safety_incidents",[]).size()}
	if not local.is_empty(): row.local=local_value(model,local)
	return row

static func local_value(model, local: Dictionary) -> int:
	var station: int=int(local.get("station",-1))
	match str(local.get("metric","")):
		"station_worked":
			return int(model.s.stations[station].get("worked",0)) if station>=0 and station<model.s.stations.size() else 0
		"travel": return int(model.s.travel)
		"rework_minutes": return int(model.quality_metrics().get("rework_minutes",0))
		"changeover_minutes":
			if station<0 or station>=model.s.stations.size(): return 0
			return int(model.s.stations[station].get("changeover_observation",{}).get("minutes",0))
	return 0

## Higher is better for station_worked; lower is better for the others.
static func local_better(metric: String, before: int, after: int) -> bool:
	return after>before if metric=="station_worked" else after<before

static func projects(model) -> Array:
	if not model.s.has(KEY): model.s[KEY]=[]
	return model.s[KEY]

static func find(model, id: int) -> Dictionary:
	for project in model.s.get(KEY,[]):
		if int(project.id)==id: return project
	return {}

static func text_ok(value) -> bool:
	return value is String and not value.strip_edges().is_empty() and value.length()<=MAX_TEXT and not value.contains("\n")

## spec: title, method, department, owner (worker name), effort_minutes, cost, local {metric, station},
## trial_minutes, review_after (minutes after adoption).
static func propose(model, spec: Dictionary) -> Dictionary:
	var list: Array=projects(model)
	if list.size()>=MAX_PROJECTS: return {"error":"The improvement register is full."}
	if not text_ok(spec.get("title")): return {"error":"Name the project in 1–120 characters."}
	if not spec.get("method") in METHODS: return {"error":"Choose a method: %s." % ", ".join(METHODS.values())}
	if not spec.get("department") in DEPARTMENTS: return {"error":"Choose a department: %s." % ", ".join(DEPARTMENTS)}
	var owner=spec.get("owner")
	if not text_ok(owner) or not model.s.workers.any(func(w): return w.name==owner and not w.has("departed")): return {"error":"Name a current team member as change owner."}
	for key in ["effort_minutes","cost","trial_minutes","review_after"]:
		var value=spec.get(key,0)
		if not (value is int or value is float) or value<0 or value>model.MINUTES_PER_WEEK*4 or floor(value)!=value: return {"error":"%s must be a whole number from 0." % key.replace("_"," ")}
	if int(spec.get("trial_minutes",0))<1: return {"error":"Give the trial at least one minute."}
	if int(spec.get("review_after",0))<model.SHIFT_LENGTH: return {"error":"Review the standard work at least one shift after adoption."}
	var local: Dictionary={}
	if spec.has("local"):
		local=spec.local
		if not local is Dictionary or local.get("metric") not in LOCAL_METRICS: return {"error":"Local metric must be one of %s." % ", ".join(LOCAL_METRICS)}
		if local.metric in ["station_worked","changeover_minutes"] and not (int(local.get("station",-1))>=0 and int(local.get("station",-1))<model.s.stations.size()): return {"error":"Choose the station the project targets."}
		local={"metric":str(local.metric),"station":int(local.get("station",-1))}
	var id: int=0 if list.is_empty() else int(list.back().id)+1
	var project: Dictionary={"id":id,"title":spec.title.strip_edges(),"method":spec.method,"department":spec.department,"owner":owner,
		"created":int(model.s.minute),"phase":"proposed","effort_minutes":int(spec.get("effort_minutes",0)),"cost":int(spec.get("cost",0)),
		"trial_minutes":int(spec.trial_minutes),"review_after":int(spec.review_after),"local":local,
		"baseline":snapshot(model,local),"approvals":[],"history":[{"minute":int(model.s.minute),"phase":"proposed"}]}
	list.append(project)
	model.log_event("Improvement project proposed: %s (%s, owner %s)." % [project.title,METHODS[project.method],owner])
	return {"project":project}

static func advance_phase(model, project: Dictionary, phase: String) -> void:
	project.phase=phase
	project.history.append({"minute":int(model.s.minute),"phase":phase})

static func approve(model, id: int, by: String) -> String:
	var project: Dictionary=find(model,id)
	if project.is_empty(): return "Select a project."
	if project.phase!="proposed": return "Only a proposed project can be approved."
	if not text_ok(by): return "Name who approves it."
	if project.approvals.size()>=MAX_APPROVALS: return "This project has enough approvals."
	if project.cost>0 and model.s.cash<project.cost: return "The project needs $%d; cash is short." % project.cost
	project.approvals.append({"by":by.strip_edges(),"minute":int(model.s.minute)})
	if project.cost>0: model.spend(project.cost)
	advance_phase(model,project,"approved")
	model.log_event("Improvement project approved by %s: %s." % [by.strip_edges(),project.title])
	return ""

static func start_trial(model, id: int) -> String:
	var project: Dictionary=find(model,id)
	if project.is_empty(): return "Select a project."
	if project.phase!="approved": return "Approve the project before its trial."
	project.trial={"start":int(model.s.minute),"end":int(model.s.minute)+int(project.trial_minutes),"start_snapshot":snapshot(model,project.local)}
	advance_phase(model,project,"trial")
	model.log_event("Trial started: %s until %dm." % [project.title,int(project.trial.end)])
	return ""

## Adopt after the trial window ends, as standard work, scheduling the later review.
static func adopt(model, id: int) -> String:
	var project: Dictionary=find(model,id)
	if project.is_empty(): return "Select a project."
	if project.phase!="trial": return "Run a trial before adopting."
	if int(model.s.minute)<int(project.trial.end): return "Let the trial run until %dm." % int(project.trial.end)
	project.trial.result=compare(project.trial.start_snapshot,snapshot(model,project.local),project.local)
	project.adoption={"minute":int(model.s.minute),"review_due":int(model.s.minute)+int(project.review_after),"snapshot":snapshot(model,project.local)}
	advance_phase(model,project,"adopted")
	model.log_event("Adopted as standard work: %s. Review due at %dm." % [project.title,int(project.adoption.review_due)])
	return ""

static func abandon(model, id: int, reason: String) -> String:
	var project: Dictionary=find(model,id)
	if project.is_empty(): return "Select a project."
	if project.phase in ["abandoned","reviewed"]: return "This project is closed."
	if not text_ok(reason): return "Give a reason in 1–120 characters."
	project.abandon_reason=reason.strip_edges()
	advance_phase(model,project,"abandoned")
	model.log_event("Improvement project stopped: %s (%s)." % [project.title,project.abandon_reason])
	return ""

## Later review: gains since adoption must persist without new safety, quality or service problems.
static func review(model, id: int) -> Dictionary:
	var project: Dictionary=find(model,id)
	if project.is_empty(): return {"error":"Select a project."}
	if project.phase!="adopted": return {"error":"Only adopted standard work can be reviewed."}
	if int(model.s.minute)<int(project.adoption.review_due): return {"error":"Review after %dm, a later shift." % int(project.adoption.review_due)}
	var since_baseline: Dictionary=compare(project.baseline,snapshot(model,project.local),project.local)
	var since_adoption: Dictionary=compare(project.adoption.snapshot,snapshot(model,project.local),project.local)
	var verdict: String="holds"
	if since_baseline.local_gain and not since_baseline.system_ok: verdict="local_gain_system_loss"
	elif not since_adoption.system_ok: verdict="regressed"
	elif not since_baseline.local_gain and not project.local.is_empty(): verdict="no_local_gain"
	project.review={"minute":int(model.s.minute),"verdict":verdict,"since_baseline":since_baseline,"since_adoption":since_adoption}
	advance_phase(model,project,"reviewed")
	model.log_event("Standard work review — %s: %s." % [project.title,verdict_text(verdict)])
	return project.review

static func verdict_text(verdict: String) -> String:
	match verdict:
		"holds": return "the gain holds with no new safety, quality or service problems"
		"local_gain_system_loss": return "the local metric improved while delivery, quality, safety or cash got worse"
		"regressed": return "new problems appeared after adoption"
		"no_local_gain": return "the targeted metric did not improve"
	return verdict

## Differences between two snapshots. Delivery compares the late share of completions; quality the
## first-pass rate (each only once the earlier snapshot has completions or checks to compare with);
## safety counts new incidents.
static func compare(before: Dictionary, after: Dictionary, local: Dictionary) -> Dictionary:
	var minutes: int=maxi(1,int(after.minute)-int(before.minute))
	var completed: int=int(after.completed)-int(before.completed)
	var late: int=int(after.late)-int(before.late)
	var checks: int=int(after.first_checks)-int(before.first_checks)
	var passes: int=int(after.first_passes)-int(before.first_passes)
	var before_rate: float=float(before.first_passes)/float(before.first_checks) if int(before.first_checks)>0 else 1.0
	var rate: float=float(passes)/float(checks) if checks>0 else before_rate
	var before_late_rate: float=float(before.late)/float(before.completed) if int(before.completed)>0 else 0.0
	var late_rate: float=float(late)/float(completed) if completed>0 else before_late_rate
	var problems: PackedStringArray=[]
	if int(before.completed)>0 and late_rate>before_late_rate+0.001: problems.append("late share %d%% vs %d%%" % [roundi(late_rate*100),roundi(before_late_rate*100)])
	if int(before.first_checks)>0 and rate<before_rate-0.001: problems.append("first pass %d%% vs %d%%" % [roundi(rate*100),roundi(before_rate*100)])
	if int(after.incidents)>int(before.incidents): problems.append("%d new safety incident(s)" % (int(after.incidents)-int(before.incidents)))
	var result: Dictionary={"minutes":minutes,"completed":completed,"late":late,"first_pass_rate":snappedf(rate,0.01),
		"rework_minutes":int(after.rework_minutes)-int(before.rework_minutes),"cash":int(after.cash)-int(before.cash),
		"travel":int(after.travel)-int(before.travel),"problems":problems,"system_ok":problems.is_empty(),"local_gain":false}
	if not local.is_empty() and before.has("local") and after.has("local"):
		result.local_before=int(before.local)
		result.local_after=int(after.local)
		result.local_gain=local_better(str(local.metric),int(before.local),int(after.local))
	return result

static func lines(project: Dictionary) -> PackedStringArray:
	var out: PackedStringArray=["%s · %s · %s · owner %s · %s" % [project.title,METHODS.get(project.method,project.method),project.department,project.owner,project.phase]]
	out.append("Effort %dm · cost $%d · approvals %d" % [int(project.effort_minutes),int(project.cost),project.approvals.size()])
	if project.has("trial"): out.append("Trial %dm–%dm" % [int(project.trial.start),int(project.trial.end)])
	if project.has("adoption"): out.append("Adopted %dm · review due %dm" % [int(project.adoption.minute),int(project.adoption.review_due)])
	if project.has("review"):
		out.append("Review: "+verdict_text(project.review.verdict))
		for problem in project.review.since_baseline.problems: out.append("· "+problem)
	return out

# ---- save validation ----

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var list=state[KEY]
	if not list is Array or list.size()>MAX_PROJECTS: return false
	var minute: int=int(state.get("minute",0))
	var last: int=-1
	for project in list:
		if not project is Dictionary or not whole(project.get("id"),last+1,2147483647): return false
		last=int(project.id)
		if not text_ok(project.get("title")) or not text_ok(project.get("owner")): return false
		if project.get("method") not in METHODS or project.get("department") not in DEPARTMENTS or project.get("phase") not in PHASES: return false
		for key in ["effort_minutes","cost","trial_minutes","review_after"]:
			if not whole(project.get(key),0,2147483647): return false
		if not whole(project.get("created"),0,minute): return false
		var local=project.get("local")
		if not local is Dictionary or (not local.is_empty() and local.get("metric") not in LOCAL_METRICS): return false
		if not valid_snapshot(project.get("baseline")): return false
		var approvals=project.get("approvals")
		if not approvals is Array or approvals.size()>MAX_APPROVALS: return false
		for approval in approvals:
			if not approval is Dictionary or not text_ok(approval.get("by")) or not whole(approval.get("minute"),int(project.created),minute): return false
		var history=project.get("history")
		if not history is Array or history.is_empty() or history.size()>PHASES.size()+1: return false
		for entry in history:
			if not entry is Dictionary or entry.get("phase") not in PHASES or not whole(entry.get("minute"),int(project.created),minute): return false
		if history.back().phase!=project.phase: return false
		var phase_index: int=PHASES.find(project.phase)
		if project.phase!="abandoned":
			if (phase_index>=PHASES.find("approved"))!=(approvals.size()>0): return false
			if (phase_index>=PHASES.find("trial"))!=project.has("trial"): return false
			if (phase_index>=PHASES.find("adopted"))!=project.has("adoption"): return false
			if (project.phase=="reviewed")!=project.has("review"): return false
		else:
			if not text_ok(project.get("abandon_reason")): return false
		if project.has("trial"):
			var trial=project.trial
			if not trial is Dictionary or not whole(trial.get("start"),int(project.created),minute) or not whole(trial.get("end"),int(trial.start),2147483647): return false
			if not valid_snapshot(trial.get("start_snapshot")): return false
		if project.has("adoption"):
			var adoption=project.adoption
			if not adoption is Dictionary or not whole(adoption.get("minute"),0,minute) or not whole(adoption.get("review_due"),int(adoption.minute),2147483647): return false
			if not valid_snapshot(adoption.get("snapshot")): return false
		if project.has("review"):
			var reviewed=project.review
			if not reviewed is Dictionary or not whole(reviewed.get("minute"),0,minute) or not reviewed.get("verdict") in ["holds","local_gain_system_loss","regressed","no_local_gain"]: return false
	return true

static func valid_snapshot(value) -> bool:
	if not value is Dictionary: return false
	for key in ["minute","completed","late","on_time","travel","first_checks","first_passes","rework_minutes","incidents"]:
		if not whole(value.get(key),-2147483648,2147483647): return false
	return whole(value.get("cash"),-2147483648,2147483647) and (not value.has("local") or whole(value.local,-2147483648,2147483647))

static func whole(value, low: int, high: int) -> bool:
	return (value is int or value is float) and value>=low and value<=high and floor(value)==value
