extends RefCounted
## Hoshin Kanri / strategy deployment (#245, ACC-351). The LEI glossary page (lean.org/lexicon-terms/hoshin-kanri) was NOT
## opened in this session: the description used here (a few breakthrough objectives cascaded to owned targets, measures
## and review dates, with catch-ball between levels) comes from the issue text and is UNVERIFIED against the page.
## Optional state section s.hoshin: absent means the old behaviour, so older saves are unchanged.
## A bounded target record (objective, owner, measure, target, review date, status) sits over the balanced scorecard
## (daily_management.gd:scorecard); it adds no strategy engine and no reward for entering targets or holding meetings.
##   - Focus: no more than max_active objectives are open at once (default MAX_ACTIVE, a GAME ASSUMPTION: the point of
##     Hoshin is focus). A closed objective frees its slot.
##   - A draft may lack an owner or a measure; the audit flags it and review refuses it. Nothing is closed by assertion.
##   - A target must improve on the baseline read when it is set, so a target already met earns nothing.
##   - Catch-ball: a proposal to a level (Operations, Supply, Quality, Finance) and an agreed target. A lowered target is
##     kept in history and shown, never overwritten silently.
##   - Review reads the scorecard. At or after the review date: met, missed, or unbalanced (target reached but the guardrail,
##     first-pass yield, fell below its baseline). With no data (empty denominator) the state is no_data, not success.
## Assessment scores process (owned, measured, caught-ball, reviewed on time) apart from outcome (met, missed, unbalanced).
const Daily=preload("res://game/sim/daily_management.gd")
const Units=preload("res://game/sim/units.gd")
const KEY="hoshin"
const MAX_ACTIVE=3 ## GAME ASSUMPTION: focus means few objectives
const MAX_OBJECTIVES=12
const MAX_NOTES=16
const MAX_REVIEWS=200
const LEVELS=["Operations","Supply","Quality","Finance"]
const MEASURES={"schedule_attainment":"higher","first_pass_yield":"higher","throughput":"higher","open_incidents":"lower"}
const GUARD="first_pass_yield"
const STATUSES=["active","met","missed","unbalanced"]

static func configure(model, spec) -> String:
	if not spec is Dictionary: return "The Hoshin block is an object."
	if not Units.whole(spec.get("max_active",MAX_ACTIVE),1,5): return "max_active runs from 1 to 5."
	model.s[KEY]={"max_active":int(spec.get("max_active",MAX_ACTIVE)),"objectives":[],"reviews":[],"next":1}
	return ""

## One measure from a scorecard: {value, data}. data is false when the denominator is empty (the scorecard then shows 100%).
static func reading(card: Dictionary, checks: int, measure: String) -> Dictionary:
	match measure:
		"schedule_attainment": return {"value":roundi(100.0*float(card.delivery.schedule_attainment)),"data":int(card.delivery.due)>0}
		"first_pass_yield": return {"value":roundi(100.0*float(card.quality.first_pass_yield)),"data":checks>0}
		"throughput": return {"value":int(card.delivery.throughput),"data":true}
		"open_incidents": return {"value":int(card.safety.open_incidents),"data":true}
	return {"value":0,"data":false}

static func read_now(model, measure: String) -> Dictionary:
	return reading(Daily.scorecard(model),int(model.quality_metrics().get("first_checks",0)),measure)

static func better(measure: String, a: int, b: int) -> bool:
	return a>b if MEASURES[measure]=="higher" else a<b

static func find(book: Dictionary, id: String) -> Dictionary:
	for objective in book.objectives:
		if objective.id==id: return objective
	return {}

static func active_count(book: Dictionary) -> int:
	return book.objectives.filter(func(objective): return objective.status=="active").size()

static func add(model, title: String, owner: String, measure: String, target: int, review_at: int) -> String:
	if not model.s.has(KEY): return "Hoshin Kanri is not enabled."
	var book: Dictionary=model.s[KEY]
	if title.strip_edges().is_empty() or title.length()>80: return "An objective needs a title of up to 80 characters."
	if owner.length()>40 or (not measure.is_empty() and not MEASURES.has(measure)): return "Unknown measure or owner too long."
	if book.objectives.size()>=MAX_OBJECTIVES: return "The record holds %d objectives." % MAX_OBJECTIVES
	if active_count(book)>=int(book.max_active): return "Focus: %d objectives are already open. Close or review one first." % int(book.max_active)
	if not Units.whole(target,0,100000) or not Units.whole(review_at,int(model.s.minute)+1,2147483647): return "A target is a whole number and the review date lies in the future."
	var baseline: int=-1
	var guard: int=-1
	if not measure.is_empty():
		var now: Dictionary=read_now(model,measure)
		if now.data:
			baseline=int(now.value)
			if not better(measure,target,baseline): return "The target must improve on today's %d." % baseline
	var guard_now: Dictionary=read_now(model,GUARD)
	if guard_now.data: guard=int(guard_now.value)
	var id: String="HK-%03d" % int(book.next)
	book.next=int(book.next)+1
	book.objectives.append({"id":id,"title":title.strip_edges(),"owner":owner.strip_edges(),"measure":measure,"target":target,"first_target":target,"baseline":baseline,
		"guard_baseline":guard,"set_at":int(model.s.minute),"review_at":review_at,"status":"active","catchball":[],"history":[]})
	model.log_event("Objective %s set: %s." % [id,title.strip_edges()])
	return ""

## Name the owner and measure of a draft (the audit flags a draft without them).
static func assign(model, id: String, owner: String, measure: String) -> String:
	if not model.s.has(KEY): return "Hoshin Kanri is not enabled."
	var objective: Dictionary=find(model.s[KEY],id)
	if objective.is_empty() or objective.status!="active": return "No open objective %s." % id
	if owner.strip_edges().is_empty() or owner.length()>40 or not MEASURES.has(measure): return "Give a named owner and a known measure."
	objective.owner=owner.strip_edges()
	if objective.measure!=measure:
		objective.measure=measure
		var now: Dictionary=read_now(model,measure)
		objective.baseline=int(now.value) if now.data else -1
		if now.data and not better(measure,int(objective.target),int(now.value)): return "Measure set, but the target no longer improves on today's %d: revise it by catch-ball." % int(now.value)
	return ""

## The action the owner will take towards the target (#245). Optional key, so earlier saves stay valid.
static func set_action(model, id: String, text: String) -> String:
	if not model.s.has(KEY): return "Hoshin Kanri is not enabled."
	var objective: Dictionary=find(model.s[KEY],id)
	if objective.is_empty() or objective.status!="active": return "No open objective %s." % id
	if text.strip_edges().is_empty() or text.length()>120: return "Describe the action in up to 120 characters."
	objective["action"]=text.strip_edges()
	return ""

## Catch-ball with one level: a proposal and an agreed target. A changed target is kept in history, a lowered one is flagged.
static func catchball(model, id: String, level: String, agreed: int, note: String) -> String:
	if not model.s.has(KEY): return "Hoshin Kanri is not enabled."
	var objective: Dictionary=find(model.s[KEY],id)
	if objective.is_empty() or objective.status!="active": return "No open objective %s." % id
	if level not in LEVELS or note.strip_edges().is_empty() or note.length()>120 or not Units.whole(agreed,0,100000): return "Catch-ball needs a level, an agreed target and a note."
	if objective.catchball.size()>=MAX_NOTES: return "Catch-ball record is full."
	if not objective.measure.is_empty() and int(objective.baseline)>=0 and not better(objective.measure,agreed,int(objective.baseline)): return "The agreed target must improve on the baseline %d." % int(objective.baseline)
	var old: int=int(objective.target)
	if agreed!=old:
		objective.history.append({"minute":int(model.s.minute),"from":old,"to":agreed,"level":level})
		objective.target=agreed
	objective.catchball.append({"minute":int(model.s.minute),"level":level,"proposed":old,"agreed":agreed,"note":note.strip_edges()})
	return ""

static func lowered(objective: Dictionary) -> bool:
	if objective.measure.is_empty(): return false
	return better(objective.measure,int(objective.first_target),int(objective.target))

## Pure judgement of one reading against an objective. state: no_data | on_track | behind | met | missed | unbalanced.
static func judge(objective: Dictionary, value: int, data: bool, guard_value: int, guard_data: bool, now: int) -> String:
	if not data: return "no_data"
	var reached: bool=value>=int(objective.target) if MEASURES[objective.measure]=="higher" else value<=int(objective.target)
	var breached: bool=guard_data and int(objective.guard_baseline)>=0 and guard_value<int(objective.guard_baseline)
	if now<int(objective.review_at): return "on_track" if reached and not breached else "behind"
	if reached and breached: return "unbalanced"
	return "met" if reached else "missed"

static func review(model, id: String) -> String:
	if not model.s.has(KEY): return "Hoshin Kanri is not enabled."
	var book: Dictionary=model.s[KEY]
	var objective: Dictionary=find(book,id)
	if objective.is_empty() or objective.status!="active": return "No open objective %s." % id
	if objective.owner.is_empty() or objective.measure.is_empty(): return "%s has no %s: name one before reviewing it." % [id,"owner" if objective.owner.is_empty() else "measure"]
	if not objective.has("action"): return "%s has no action: record what the owner will do before reviewing it." % id
	var now: Dictionary=read_now(model,objective.measure)
	var guard: Dictionary=read_now(model,GUARD)
	var state: String=judge(objective,int(now.value),bool(now.data),int(guard.value),bool(guard.data),int(model.s.minute))
	if book.reviews.size()>=MAX_REVIEWS: book.reviews.pop_front()
	book.reviews.append({"id":id,"minute":int(model.s.minute),"value":int(now.value) if now.data else -1,"target":int(objective.target),"state":state})
	if state in ["met","missed","unbalanced"]: objective.status=state
	model.log_event("Review of %s: %s." % [id,state.replace("_"," ")])
	return ""

static func overdue(objective: Dictionary, reviews: Array, now: int) -> bool:
	return objective.status=="active" and now>int(objective.review_at) and not reviews.any(func(row): return row.id==objective.id and int(row.minute)>=int(objective.review_at))

## What is wrong with the record: no owner, no measure, no catch-ball, overdue review, lowered target.
static func audit(state: Dictionary) -> Array:
	var flags: Array=[]
	if not state.has(KEY): return flags
	var book: Dictionary=state[KEY]
	for objective in book.objectives:
		if objective.owner.is_empty(): flags.append("%s has no owner" % objective.id)
		if objective.measure.is_empty(): flags.append("%s has no measure" % objective.id)
		if objective.catchball.is_empty(): flags.append("%s has had no catch-ball" % objective.id)
		if overdue(objective,book.reviews,int(state.minute)): flags.append("%s review is overdue (due minute %d)" % [objective.id,int(objective.review_at)])
		if lowered(objective): flags.append("%s target was lowered from %d to %d" % [objective.id,int(objective.first_target),int(objective.target)])
	return flags

## Process (owned, measured, caught-ball, reviewed on time) is scored apart from outcome (what the reviews found).
static func assessment(state: Dictionary) -> Dictionary:
	if not state.has(KEY): return {}
	var book: Dictionary=state[KEY]
	var all: Array=book.objectives
	var now: int=int(state.minute)
	var owned: bool=not all.is_empty() and all.all(func(o): return not o.owner.is_empty())
	var measured: bool=not all.is_empty() and all.all(func(o): return not o.measure.is_empty())
	var caught: bool=not all.is_empty() and all.all(func(o): return not o.catchball.is_empty())
	var reviewed: bool=not all.is_empty() and not all.any(func(o): return overdue(o,book.reviews,now)) and all.all(func(o): return o.status=="active" or book.reviews.any(func(row): return row.id==o.id))
	var steps: Array=[owned,measured,caught,reviewed]
	var counts: Dictionary={}
	for status in STATUSES: counts[status]=all.filter(func(o): return o.status==status).size()
	return {"steps":steps,"process":steps.count(true),"passed":not steps.has(false),"counts":counts,"flags":audit(state).size()}

static func page_lines(state: Dictionary) -> Array[String]:
	var lines: Array[String]=[]
	if not state.has(KEY): return lines
	var book: Dictionary=state[KEY]
	var r: Dictionary=assessment(state)
	lines.append("STRATEGY DEPLOYMENT (Hoshin Kanri description UNVERIFIED; at most %d open objectives is a game assumption)" % int(book.max_active))
	var names: Array=["owned","measured","caught-ball","reviewed on time"]
	lines.append("Process %d of 4: %s. Outcome: %d met, %d missed, %d unbalanced, %d open." % [r.process,", ".join(range(4).map(func(i): return "%s %s" % [names[i],"yes" if r.steps[i] else "no"])),r.counts.met,r.counts.missed,r.counts.unbalanced,r.counts.active])
	for objective in book.objectives:
		var last: String="not reviewed"
		for row in book.reviews:
			if row.id==objective.id: last="last review minute %d: %s (%s vs target %d)" % [int(row.minute),str(row.state).replace("_"," "),"no data" if int(row.value)<0 else str(int(row.value)),int(row.target)]
		lines.append("  %s %s · owner %s · measure %s · target %d (baseline %s) · review minute %d · %s · %s" % [objective.id,objective.title,objective.owner if not objective.owner.is_empty() else "NONE",
			objective.measure if not objective.measure.is_empty() else "NONE",int(objective.target),"unknown" if int(objective.baseline)<0 else str(int(objective.baseline)),int(objective.review_at),objective.status,last])
		lines.append("    action: %s" % objective.get("action","NONE"))
	for flag in audit(state): lines.append("! "+flag)
	return lines

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var book=state[KEY]
	if not book is Dictionary or book.size()!=4 or not Units.whole(book.get("max_active"),1,5) or not Units.whole(book.get("next"),1,100000): return false
	if not book.get("objectives") is Array or book.objectives.size()>MAX_OBJECTIVES or not book.get("reviews") is Array or book.reviews.size()>MAX_REVIEWS: return false
	var ids: Array=[]
	var open: int=0
	for o in book.objectives:
		if not o is Dictionary or o.size()!=(14 if o.has("action") else 13) or not o.get("id") is String or o.id in ids or not o.get("title") is String or o.title.is_empty() or not o.get("owner") is String or not o.get("measure") is String: return false
		ids.append(o.id)
		if not o.measure.is_empty() and not MEASURES.has(o.measure): return false
		if o.has("action") and (not o.action is String or o.action.is_empty() or o.action.length()>120): return false
		if o.get("status") not in STATUSES or not o.get("catchball") is Array or o.catchball.size()>MAX_NOTES or not o.get("history") is Array or o.history.size()>MAX_NOTES: return false
		open+=int(o.status=="active")
		for field in ["target","first_target"]:
			if not Units.whole(o.get(field),0,100000): return false
		for field in ["baseline","guard_baseline"]:
			if not Units.whole(o.get(field),-1,100000): return false
		if not Units.whole(o.get("set_at"),0,int(state.minute)) or not Units.whole(o.get("review_at"),1,2147483647): return false
		for row in o.catchball:
			if not row is Dictionary or row.size()!=5 or row.get("level") not in LEVELS or not row.get("note") is String or not Units.whole(row.get("minute"),0,int(state.minute)) or not Units.whole(row.get("proposed"),0,100000) or not Units.whole(row.get("agreed"),0,100000): return false
		for row in o.history:
			if not row is Dictionary or row.size()!=4 or row.get("level") not in LEVELS or not Units.whole(row.get("minute"),0,int(state.minute)) or not Units.whole(row.get("from"),0,100000) or not Units.whole(row.get("to"),0,100000): return false
	if open>int(book.max_active): return false
	for row in book.reviews:
		if not row is Dictionary or row.size()!=5 or row.get("id") not in ids or not Units.whole(row.get("minute"),0,int(state.minute)) or not Units.whole(row.get("value"),-1,100000) or not Units.whole(row.get("target"),0,100000): return false
		if row.get("state") not in ["no_data","on_track","behind","met","missed","unbalanced"]: return false
	return true
