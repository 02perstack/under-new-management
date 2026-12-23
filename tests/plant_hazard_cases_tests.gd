extends SceneTree
## #497-#531 plant hazard learning scenarios: authored data for all 32. #497-#504: each response measured on the safety
## report book. The later lessons that name a report-book hazard: that hazard measured left running and stopped.

const Model=preload("res://game/sim/simulation.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const FILE="res://Training/plant-hazards/plant-hazard-cases.json"
const DIR="res://Training/plant-hazards/"
const ISSUES=[497,498,499,500,501,502,503,504]
const DRAFTS=[506,507,508,509,510,511,512,513,515,516,517,518,519,520,521,522,524,525,526,527,528,529,530,531]
## The later lessons whose hazard the report book can hold. The other sixteen are written situations, not measured on the floor.
const MEASURED=[506,507,509,515,518,521,522,524]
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
			one_case(entry,doc.run)
	drafts()
	if failures.is_empty(): print("PASS: plant hazard cases %d checks: each of the 32 has an evidence trail, two defensible responses and one that is not, a follow-up, sources and an unreviewed label." % checks)
	quit(0 if failures.is_empty() else 1)

## ACC-4601, ACC-4602: the 24 later lessons.
func drafts() -> void:
	var issues: Array=[]
	var measured: Array=[]
	for file in DirAccess.get_files_at(DIR):
		if not file.begins_with("draft-cases") or not file.ends_with(".json"): continue
		var doc: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(DIR+file))
		for entry in doc.cases:
			issues.append(int(entry.issue))
			content(entry)
			if entry.sim_hazard==null: continue
			measured.append(int(entry.issue))
			check(entry.sim_hazard in Safety.REPORT_HAZARDS,str(entry.id)+" uses a hazard label the report book accepts")
			var stopped: Dictionary=play(entry,"stop_fix",doc.run)
			var running: Dictionary=play(entry,"keep_running",doc.run)
			check(running.exposed>0 and not running.restarted,"%s: left running, the hazard keeps people exposed (%d minutes)" % [entry.id,running.exposed])
			check(stopped.exposed==0 and stopped.refused_early and stopped.restarted,str(entry.id)+": stopped, nobody is exposed and the restart waits for evidence")
	check(issues==DRAFTS and measured==MEASURED,"one lesson for each later issue, and eight measured: %s %s" % [issues,measured])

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

func one_case(entry: Dictionary, run: Dictionary) -> void:
	var id: String=str(entry.id)
	check(entry.sim_hazard in Safety.REPORT_HAZARDS,id+" uses a hazard label the report book accepts")
	var measured: Dictionary={}
	for response in entry.responses: measured[response.pattern]=play(entry,str(response.pattern),run)
	var fix: Dictionary=measured.stop_fix
	var redesign: Dictionary=measured.stop_redesign
	var keep: Dictionary=measured.keep_running
	check(fix.refused_early and redesign.refused_early,id+": restart is refused before the investigation, action and evidence")
	check(fix.restarted and redesign.restarted and fix.exposed==0 and redesign.exposed==0,id+": both defensible responses restart after evidence with no exposure while stopped")
	check(redesign.held>fix.held and fix.held>0,id+": redesigning holds the machine longer than the quick fix (%d v %d)" % [redesign.held,fix.held])
	check(keep.exposed>0 and keep.held==0 and not keep.restarted,id+": working on past the concern stays exposed and fixes nothing (%d minutes)" % keep.exposed)

## Plays one response pattern: report at minute `report_at`, then the report book's own steps.
func play(entry: Dictionary, pattern: String, run: Dictionary) -> Dictionary:
	var model=Model.new()
	model.start_business(1)
	Delegation.appoint(model,"floor",1,2,500)
	Delegation.appoint(model,"gm",3,0,2000)
	for tick in int(run.floor_ticks): model.tick()
	var station: int=int(entry.station)
	var out: Dictionary={"refused_early":false,"restarted":false}
	var start: int=int(model.s.minute)
	var at: int=int(run.report_at)
	var restart_at: int=int(run.restart_at_redesign if pattern=="stop_redesign" else run.restart_at_fix)
	for step in range(int(run.run_to)+1):
		var text: String=""
		if step==at: Safety.report(model,0,station,str(entry.sim_hazard),str(entry.evidence_trail[0]).left(150),"concern",pattern!="keep_running")
		if pattern!="keep_running":
			if step==at+1: out.refused_early=Safety.authorise_restart(model,1,1).contains("stays in place")
			if step==at+2: Safety.investigate(model,1,1,"Check "+str(entry.evidence_trail[1]).left(120))
			if step==at+3: Safety.correct(model,1,str(entry.title).left(100))
			if step==at+4: Safety.record_evidence(model,1,1,"Reviewed the evidence trail")
			if step==restart_at: out.restarted=Safety.authorise_restart(model,1,1).contains("authorised restart")
		model.tick()
	var record: Dictionary=Safety.reports(model.s)[0]
	out.exposed=int(record.get("exposed",0))
	out.held=int(record.get("held",0))
	return out
