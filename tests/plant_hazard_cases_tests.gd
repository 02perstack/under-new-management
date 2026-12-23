extends SceneTree
## #497-#531 plant hazard learning scenarios: authored data for all 32. #497-#504 and the sixteen lessons in PLAYED: each
## response played on its own fresh model (hazard_lesson.gd). The other eight: their hazard left running and stopped.

const Lesson=preload("res://game/sim/hazard_lesson.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const FILE="res://Training/plant-hazards/plant-hazard-cases.json"
const DIR="res://Training/plant-hazards/"
const ISSUES=[497,498,499,500,501,502,503,504]
const DRAFTS=[506,507,508,509,510,511,512,513,515,516,517,518,519,520,521,522,524,525,526,527,528,529,530,531]
## The later lessons whose hazard is measured left running and stopped, but not response by response.
const MEASURED=[506,507,509,515,518,521,522,524]
## The later lessons where each of the three responses is played.
const PLAYED=[508,510,511,512,513,516,517,519,520,525,526,527,528,529,530,531]
const REVIEW="not reviewed by a qualified person"
const GRAPHIC="\\b(blood|dead|death|killed|amput\\w*|fatal\\w*|gore|crush\\w*)\\b"
var failures: Array[String]=[]
var checks: int=0

func check(condition: bool, message: String) -> void:
	checks+=1
	if not condition:
		failures.append(message)
		printerr("CHECK FAILED: "+message)

func _initialize() -> void:
	var doc=JSON.parse_string(FileAccess.get_file_as_string(FILE))
	check(doc is Dictionary and doc.get("cases") is Array,"the plant hazard case file loads")
	if doc is Dictionary and doc.get("cases") is Array:
		check(doc.cases.map(func(c): return int(c.issue))==ISSUES,"one case for each of #497 to #504")
		for entry in doc.cases:
			content(entry)
			entry.run=doc.run
			one_case(entry)
	drafts()
	if failures.is_empty(): print("PASS: plant hazard cases %d checks: each of the 32 has an evidence trail, two defensible responses and one that is not, a follow-up, sources and an unreviewed label." % checks)
	quit(0 if failures.is_empty() else 1)

## ACC-4601, ACC-4602: the 24 later lessons.
func drafts() -> void:
	var issues: Array=[]
	var measured: Array=[]
	var played: Array=[]
	for file in DirAccess.get_files_at(DIR):
		if not file.begins_with("draft-cases") or not file.ends_with(".json"): continue
		var doc: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(DIR+file))
		for entry in doc.cases:
			issues.append(int(entry.issue))
			content(entry)
			entry.run=doc.run
			if entry.has("sim"):
				played.append(int(entry.issue))
				responses(entry)
				continue
			measured.append(int(entry.issue))
			check(entry.sim_hazard in Safety.REPORT_HAZARDS,str(entry.id)+" uses a hazard label the report book accepts")
			var stopped: Dictionary=Lesson.play(entry,{"pattern":"stop_fix"})
			var running: Dictionary=Lesson.play(entry,{"pattern":"keep_running"})
			check(running.exposed>0 and not running.restarted,"%s: left running, the hazard keeps people exposed (%d minutes)" % [entry.id,running.exposed])
			check(stopped.exposed==0 and stopped.refused_early and stopped.restarted,str(entry.id)+": stopped, nobody is exposed and the restart waits for evidence")
	check(issues==DRAFTS and measured==MEASURED and played==PLAYED,"one lesson for each later issue, sixteen played and eight measured: %s %s %s" % [issues,played,measured])

## ACC-4604 to ACC-4619: the first fact a lesson shows is its risk. The response that is not defensible must measure the
## most of it, the two defensible ones must differ, and nothing the lesson asked for may have been refused.
func responses(entry: Dictionary) -> void:
	var id: String=str(entry.id)
	var facts: Array=Lesson.shown(entry)
	check(facts.size()>=3 and facts.all(func(f): return Lesson.FACTS.has(f)),id+" shows only facts the game counts")
	check(entry.sim_hazard==null or entry.sim_hazard in Safety.REPORT_HAZARDS,id+" uses a hazard label the report book accepts")
	check(str(entry.sim.note).length()>20 and str(entry.sim.es.note).length()>20 and entry.sim.note!=entry.sim.es.note,id+" says in both languages what the model leaves out")
	for start in Lesson.STARTS: one_start(entry,start)
	var mean: Array=Lesson.results(entry)
	var good: Array=range(3).filter(func(i): return entry.responses[i].defensible).map(func(i): return mean[i])
	var bad: Dictionary=mean[range(3).filter(func(i): return not entry.responses[i].defensible)[0]]
	check(facts.any(func(f): return good[0][f]!=good[1][f]),id+": the two defensible responses measure differently")
	if "output" in facts: check(good.all(func(g): return int(g.output)<=int(bad.output)),"%s: a defensible response is never shown as free extra output (%s v %d)" % [id,good.map(func(g): return g.output),bad.output])

## The risk must come out the same wherever in the working day the lesson starts, so it is no accident of timing.
func one_start(entry: Dictionary, start: int) -> void:
	var id: String="%s from minute %d" % [entry.id,start]
	var good: Array=[]
	var bad: Dictionary={}
	for response in entry.responses:
		check(response.has("sim"),"%s %s has its own steps" % [id,response.id])
		var out: Dictionary=Lesson.play(entry,response,start)
		var problem: String=out.model.state_problem()
		check(out.refused.is_empty() and problem.is_empty(),"%s %s plays as written: %s %s" % [id,response.id,out.refused,problem])
		for action in Lesson.steps(entry,response):
			if action[1]=="report": check((int(action[3])>0)==out.restarted and (int(action[3])==0 or out.refused_early),"%s %s: the restart waits for the evidence" % [id,response.id])
		if response.defensible: good.append(out)
		else: bad=out
	var risk: String=Lesson.shown(entry)[0]
	check(good.all(func(g): return int(g[risk])<int(bad[risk])),"%s: the response that is not defensible has the most '%s' (%s v %d)" % [id,risk,good.map(func(g): return g[risk]),bad[risk]])

func content(entry: Dictionary) -> void:
	var id: String=str(entry.id)
	check(entry.evidence_trail.size()==3 and entry.es.evidence_trail.size()==3,id+" has an evidence trail in both languages")
	for key in ["title","situation"]: check(str(entry.es[key]).length()>10 and entry.es[key]!=entry[key],"%s %s has Spanish" % [id,key])
	var fu: Dictionary=entry.follow_up
	check(str(fu.situation).length()>20 and str(fu.principle).length()>20 and fu.es.situation!=fu.situation and fu.es.principle!=fu.principle,id+" has an unfamiliar follow-up in both languages")
	check(entry.review.status==REVIEW and entry.review.qualified_person_check=="outstanding",id+" says it is not reviewed by a qualified person")
	var places: Array=entry.sources.map(func(s): return str(s.jurisdiction))
	check(places.any(func(p): return p=="New South Wales") and places.any(func(p): return p.begins_with("federal OSHA")),id+" cites New South Wales and federal OSHA")
	for source in entry.sources:
		check(str(source.url).begins_with("https://") and str(source.type)!="" and str(source.version)!="" and not str(source.get("claim","")).is_empty(),"%s source %s is labelled" % [id,source.title])
	var text: String=JSON.stringify(entry).to_lower()
	var graphic=RegEx.create_from_string(GRAPHIC).search(text)
	check(graphic==null,id+" avoids graphic harm")
	check(not text.contains("reviewed by a qualified person\"") or text.contains(REVIEW),id+" never claims review")
	var defensible: Array=entry.responses.filter(func(r): return r.defensible)
	check(entry.responses.size()==3 and defensible.size()==2,id+" has two defensible responses and one that is not")
	for response in entry.responses:
		for key in ["label","benefit","cost","debrief"]: check(str(response[key]).length()>10,"%s %s states its %s" % [id,response.id,key])
		check(response.es.label!=response.label and response.es.debrief!=response.debrief,"%s %s has Spanish" % [id,response.id])

func one_case(entry: Dictionary) -> void:
	var id: String=str(entry.id)
	check(entry.sim_hazard in Safety.REPORT_HAZARDS,id+" uses a hazard label the report book accepts")
	var measured: Dictionary={}
	for response in entry.responses: measured[response.pattern]=Lesson.play(entry,response)
	var fix: Dictionary=measured.stop_fix
	var redesign: Dictionary=measured.stop_redesign
	var keep: Dictionary=measured.keep_running
	check(fix.refused_early and redesign.refused_early,id+": restart is refused before the investigation, action and evidence")
	check(fix.restarted and redesign.restarted and fix.exposed==0 and redesign.exposed==0,id+": both defensible responses restart after evidence with no exposure while stopped")
	check(redesign.held>fix.held and fix.held>0,id+": redesigning holds the machine longer than the quick fix (%d v %d)" % [redesign.held,fix.held])
	check(keep.exposed>0 and keep.held==0 and not keep.restarted,id+": working on past the concern stays exposed and fixes nothing (%d minutes)" % keep.exposed)
