extends RefCounted
## Rubric engine for method modules. A module's rubric gives each learning outcome levels (0 up), and each level above 0
## a `when` condition over the evidence the player's attempts recorded. The level of an outcome is the highest level whose
## condition holds. No random numbers, no clock, no hidden state: the same attempts always give the same score, whatever
## order the engine is asked in. Nothing here saves; the book is a plain dictionary a caller keeps in its own save section.
##
## Book: {"attempts": [{"n": 1, "scenario": id, "metrics": {name: bool|number|string}, "minute": int}]}. Attempts are only
## appended. Scoring reads the LATEST attempt of each scenario (a retry replaces the earlier one for the score; the earlier
## evidence stays in the book for the instructor).
## Condition: {"all": [leaf...], "any": [leaf...]} (either or both; all must hold and at least one `any`), leaf =
## {"metric": name, <op>: value} with op eq, neq, gt, gte, lt, lte or in. In `when`, a metric is "scenario:metric" and is
## read from that scenario's latest attempt. A metric with no evidence is false, never zero.
## A rubric whose outcomes are not all assessed shows pending, not a total (as run_rubric.gd does for runs).
const Text=preload("res://game/sim/module_text.gd")
const MAX_ATTEMPTS=60
## T-056: one scale for every lesson, whatever the goal: the lowest level, the ones between and the highest.
const SCALE=[{"en":"Not yet","es":"Aún no"},{"en":"Partly","es":"Parcial"},{"en":"Secure","es":"Seguro"}]
const OPS=["eq","neq","gt","gte","lt","lte","in"]

static func new_book() -> Dictionary:
	return {"attempts":[]}

static func valid_metrics(metrics) -> bool:
	if not metrics is Dictionary: return false
	for k in metrics:
		var v=metrics[k]
		if not (v is bool or v is String or v is int or v is float): return false
		if v is float and (is_nan(v) or is_inf(v)): return false
	return true

## Records one attempt. Returns "" or why it was refused.
static func record(book: Dictionary, scenario: String, metrics: Dictionary, minute: int=0) -> String:
	if scenario=="": return "Name the scenario."
	if not valid_metrics(metrics): return "Evidence must be true/false, numbers or text."
	if book.attempts.size()>=MAX_ATTEMPTS: return "The attempt book is full."
	book.attempts.append({"n":book.attempts.size()+1,"scenario":scenario,"metrics":metrics.duplicate(),"minute":minute})
	return ""

static func latest(book: Dictionary) -> Dictionary:
	var out: Dictionary={}
	for a in book.attempts: out[str(a.scenario)]=a
	return out

## The same book with only the first attempt kept for each scenario, to score where the learner started.
static func first(book: Dictionary) -> Dictionary:
	var seen: Array=[]
	var out: Dictionary=new_book()
	for a in book.attempts:
		if str(a.scenario) in seen: continue
		seen.append(str(a.scenario))
		out.attempts.append(a)
	return out

static func attempts_of(book: Dictionary, scenario: String) -> int:
	return book.attempts.filter(func(a): return str(a.scenario)==scenario).size()

# ---- conditions -------------------------------------------------------------------------------------------------------

static func leaf_holds(leaf: Dictionary, value) -> bool:
	if value==null: return false
	for op in OPS:
		if not leaf.has(op): continue
		var want=leaf[op]
		match op:
			"eq":
				if value is bool or want is bool: return value is bool and want is bool and value==want
				if value is String or want is String: return str(value)==str(want)
				return float(value)==float(want)
			"neq": return not leaf_holds({"eq":want},value)
			"gt": return float(value)>float(want)
			"gte": return float(value)>=float(want)
			"lt": return float(value)<float(want)
			"lte": return float(value)<=float(want)
			"in": return want is Array and want.any(func(w): return leaf_holds({"eq":w},value))
	return false

## `read` maps a leaf's metric name to its value (or null).
static func holds(condition: Dictionary, read: Callable) -> bool:
	for leaf in condition.get("all",[]):
		if not leaf_holds(leaf,read.call(str(leaf.metric))): return false
	var any: Array=condition.get("any",[])
	if not any.is_empty() and not any.any(func(leaf): return leaf_holds(leaf,read.call(str(leaf.metric)))): return false
	return true

static func metric_names(condition: Dictionary) -> Array:
	var names: Array=[]
	for leaf in condition.get("all",[])+condition.get("any",[]): names.append(str(leaf.metric))
	return names

# ---- scoring ----------------------------------------------------------------------------------------------------------

static func outcome_level(outcome: Dictionary, reader: Callable) -> int:
	var best: int=0
	for level in outcome.levels:
		if level.has("when") and holds(level.when,reader): best=maxi(best,int(level.level))
	return best

## Scores the book against the module's rubric. Returns {
##   outcomes: [{id, level, max, name, descriptor, evidence: [{metric, value}], waiting_for: [scenario ids], transfer}],
##   pct (0..100 or null while pending), pending (bool), missing: [scenario ids not yet attempted],
##   undone: [scenario ids whose latest try is not `done`: no lesson is passed with one],
##   follow_up: {scenario, required, attempted, shown}, status: "pending" | "passed" | "not_passed" }.
## `transfer` is true/false for an outcome tested in the unfamiliar follow-up case, null when it is not tested or not attempted.
static func evaluate(module: Dictionary, book: Dictionary, lang: String="en") -> Dictionary:
	var rubric: Dictionary=module.get("rubric",{})
	var last: Dictionary=latest(book)
	var follow: Dictionary=rubric.get("follow_up",{})
	var follow_id: String=str(follow.get("scenario",""))
	var missing: Array=[]
	for s in module.get("scenarios",[]):
		if not last.has(str(s.id)): missing.append(str(s.id))
	var reader=func(name: String):
		var parts: PackedStringArray=name.split(":",true,1)
		if parts.size()<2: return null
		return last.get(parts[0],{}).get("metrics",{}).get(parts[1],null)
	var lines: Array=[]
	var weighted: float=0.0
	var weights: float=0.0
	var floor_ok: bool=true
	var min_each: int=int(rubric.get("pass",{}).get("min_each_level",1))
	for outcome in rubric.get("outcomes",[]):
		var level: int=outcome_level(outcome,reader)
		var top: int=int(outcome.levels[outcome.levels.size()-1].level)
		var used: Array=[]
		var waiting: Array=[]
		for l in outcome.levels:
			for name in metric_names(l.get("when",{})):
				var sid: String=name.split(":")[0]
				if not last.has(sid) and not sid in waiting: waiting.append(sid)
				elif reader.call(name)!=null: used.append({"metric":name,"value":reader.call(name)})
		var shown: Dictionary={}
		for l in outcome.levels:
			if int(l.level)==level: shown=l
		var transfer=null
		for t in follow.get("outcomes",[]):
			if str(t.id)==str(outcome.id) and last.has(follow_id):
				var f_reader=func(name: String): return last[follow_id].metrics.get(name,null)
				transfer=holds(t.get("when",{}),f_reader)
		lines.append({"id":str(outcome.id),"level":level,"max":top,"name":Text.pick(shown.get("name",""),lang),"descriptor":Text.pick(shown.get("descriptor",""),lang),
			"evidence":used,"waiting_for":waiting,"transfer":transfer})
		weighted+=float(outcome.get("weight",1))*level/maxf(1.0,top)
		weights+=float(outcome.get("weight",1))
		if level<min_each: floor_ok=false
	# the follow-up case is kept in follow_up_case, not scenarios, so it never appears in `missing`
	var attempted: bool=last.has(follow_id)
	var pct=null
	if missing.is_empty() and weights>0.0: pct=100.0*weighted/weights
	var required: bool=bool(follow.get("required",false))
	var undone: Array=last.keys().filter(func(sid): return (required or sid!=follow_id) and last[sid].metrics.get("done",true)==false) # tries saved before this rule have no mark
	var transferred: bool=true
	for line in lines:
		if line.transfer==false: transferred=false
	var status: String="pending"
	if pct!=null and (not required or attempted):
		status="passed" if pct>=float(rubric.get("pass",{}).get("min_pct",60)) and floor_ok and undone.is_empty() and (not required or transferred) else "not_passed"
	return {"outcomes":lines,"pct":pct,"pending":status=="pending","missing":missing,"undone":undone,"status":status,
		"follow_up":{"scenario":follow_id,"required":required,"attempted":attempted}}

## Where the learner started: {outcome id: that outcome's line from evaluate(), scored on the first attempts only}. Only
## outcomes that read a scenario tried more than once are listed: with one try there is nothing to compare.
static func started(module: Dictionary, book: Dictionary, lang: String="en") -> Dictionary:
	var out: Dictionary={}
	var before: Array=evaluate(module,first(book),lang).outcomes
	for i in before.size():
		for l in module.rubric.outcomes[i].levels:
			if metric_names(l.get("when",{})).any(func(n): return attempts_of(book,n.split(":")[0])>1): out[before[i].id]=before[i]
	return out

## The scenarios already tried that keep an outcome from the level after `level`; [] when nothing tried holds it back.
static func held_back(outcome: Dictionary, level: int, book: Dictionary) -> Array:
	var out: Array=[]
	if level+1>=outcome.levels.size(): return out
	var last: Dictionary=latest(book)
	var next: Dictionary=outcome.levels[level+1].when
	var fails=func(leaf): return not leaf_holds(leaf,last.get(str(leaf.metric).get_slice(":",0),{}).get("metrics",{}).get(str(leaf.metric).split(":",true,1)[-1],null))
	var any: Array=next.get("any",[])
	for leaf in next.get("all",[]).filter(fails)+(any if any.all(fails) else []):
		if last.has(str(leaf.metric).get_slice(":",0)): out.append(str(leaf.metric).get_slice(":",0))
	return out

## The weakest outcome the learner has tried, and the scenario that holds it back: {id, scenario}, or {} when nothing
## tried falls short. Work not yet attempted is not a weakness. Equal outcomes keep the module's order.
static func weakest(module: Dictionary, book: Dictionary) -> Dictionary:
	var score: Dictionary=evaluate(module,book)
	var found: Dictionary={}
	var lowest: float=INF
	for i in score.outcomes.size():
		var line: Dictionary=score.outcomes[i]
		var share: float=float(line.level)/maxf(1.0,line.max)
		if share>=lowest: continue
		var short: Array=held_back(module.rubric.outcomes[i],line.level,book)
		if line.transfer==false: short.append(str(score.follow_up.scenario))
		if short.is_empty(): continue
		lowest=share
		found={"id":line.id,"scenario":short[0]}
	return found

## Misconceptions the evidence shows, each once per scenario: [{id, title, explain, scenario, attempt}]. Looks at every attempt
## (not only the latest) so a corrected slip is still named for the debrief.
static func misconceptions(module: Dictionary, book: Dictionary, lang: String="en") -> Array:
	var found: Array=[]
	for m in module.get("misconceptions",[]):
		for a in book.attempts:
			if not str(a.scenario) in m.exposed_by: continue # the same metric name can mean something else in another scenario
			var metrics: Dictionary=a.metrics
			if holds(m.get("detect",{}),func(name: String): return metrics.get(name,null)) and not found.any(func(f): return f.id==str(m.id) and f.scenario==str(a.scenario)):
				found.append({"id":str(m.id),"title":Text.pick(m.get("title",""),lang),"explain":Text.pick(m.get("explain",""),lang),"scenario":str(a.scenario),"attempt":int(a.n)})
	return found

# ---- data checking for authors ----------------------------------------------------------------------------------------

static func condition_issue(condition, where: String) -> String:
	if not condition is Dictionary or (not condition.has("all") and not condition.has("any")): return "%s: a condition needs all or any" % where
	for leaf in condition.get("all",[])+condition.get("any",[]):
		if not leaf is Dictionary or str(leaf.get("metric",""))=="" or OPS.filter(func(op): return leaf.has(op)).size()!=1: return "%s: each test needs a metric and exactly one of eq, neq, gt, gte, lt, lte, in" % where
	return ""

## "" when usable. `scenario_ids` are the module's scenarios (not the follow-up case).
static func rubric_issue(module: Dictionary) -> String:
	var rubric=module.get("rubric",{})
	if not rubric is Dictionary or rubric.get("outcomes",[]).is_empty(): return "rubric: needs outcomes"
	var scenario_ids: Array=module.get("scenarios",[]).map(func(s): return str(s.id))
	var outcome_ids: Array=module.get("outcomes",[]).map(func(o): return str(o.id))
	var seen: Array=[]
	for o in rubric.outcomes:
		var id: String=str(o.get("id",""))
		if not id in outcome_ids or id in seen: return "rubric: outcome %s is not one of the module's learning outcomes (or is repeated)" % id
		seen.append(id)
		if float(o.get("weight",1))<=0.0: return "rubric: outcome %s needs a weight above 0" % id
		var levels: Array=o.get("levels",[])
		if levels.size()<2: return "rubric: outcome %s needs at least 2 levels" % id
		for i in levels.size():
			var l: Dictionary=levels[i]
			if int(l.get("level",-1))!=i: return "rubric: outcome %s levels must run 0, 1, 2 ... in order" % id
			if not Text.has_english(l.get("name","")) or not Text.has_english(l.get("descriptor","")): return "rubric: outcome %s level %d needs a name and descriptor" % [id,i]
			if l.name!=SCALE[0 if i==0 else (2 if i==levels.size()-1 else 1)]: return "rubric: outcome %s level %d must be called %s" % [id,i,SCALE[0 if i==0 else (2 if i==levels.size()-1 else 1)].en]
			if i==0:
				if l.has("when"): return "rubric: outcome %s level 0 is the default and takes no condition" % id
				continue
			var issue: String=condition_issue(l.get("when",null),"rubric %s level %d" % [id,i])
			if issue!="": return issue
			for name in metric_names(l.when):
				if not name.split(":")[0] in scenario_ids+[str(module.get("follow_up_case",{}).get("id","-"))] or not ":" in name: return "rubric: %s names a scenario that does not exist (use scenario:metric)" % name # the unfamiliar case grades its own outcome levels
	for id in outcome_ids:
		if not id in seen: return "rubric: learning outcome %s has no rubric levels" % id
	var follow: Dictionary=rubric.get("follow_up",{})
	if follow.is_empty() or str(follow.get("scenario",""))!=str(module.get("follow_up_case",{}).get("id","-")): return "rubric: follow_up.scenario must be the id of follow_up_case"
	for t in follow.get("outcomes",[]):
		if not str(t.get("id","")) in seen: return "rubric: follow_up outcome %s is not rubric outcome" % t.get("id","")
		var cond: String=condition_issue(t.get("when",null),"rubric follow_up "+str(t.id))
		if cond!="": return cond
	for m in module.get("misconceptions",[]):
		if str(m.get("id",""))=="" or not Text.has_english(m.get("title","")) or not Text.has_english(m.get("explain","")): return "misconception: each needs id, title and explain"
		var detect: String=condition_issue(m.get("detect",null),"misconception "+str(m.get("id","")))
		if detect!="": return detect
		if m.get("exposed_by",[]).is_empty() or m.exposed_by.any(func(s): return not str(s) in scenario_ids and str(s)!=str(follow.get("scenario",""))): return "misconception %s must name the scenarios built to expose it" % m.id
	return ""
