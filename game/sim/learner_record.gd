extends RefCounted
## Private learner record (#141): one local file on the learner's own machine, no network and no account. It keeps a
## random id made on first use and a display name the learner types; records are never matched by name.
## Four things stay apart on every attempt: achievements (game), outcome_score (what the simulation produced),
## process_score (an assessor's rubric result, null = not assessed, never zero) and competency, which only a human
## review may set and which this file never infers. Nothing here is a certificate or accredited qualification.
const Units=preload("res://game/sim/units.gd")
const OralExam=preload("res://game/sim/oral_exam.gd")
const VERSION=1
const NAME_MAX=40
const REFLECTION_MAX=2000
const STATUSES=["completed","abandoned"]
## #33: practice (the default when absent) or an independent transfer attempt on an unfamiliar case. Only a person
## marks an attempt as transfer; finishing shifts never does, and a transfer score is evidence, not proof of learning.
const EVIDENCE=["practice","transfer"]
const HAZARD_TEXT_MAX=400
const IDEAS_MAX=20
## #1787: an attempt some weeks after a session may say on which day it was done and what it checks. Only a person adds this.
const PURPOSE_MAX=200
## #1783: what a learner may tell about themselves, each with the decision that depends on it (docs/trial/README.md). All of it is optional.
const LANGUAGE_MAX=40
const YEARS=["Less than 1 year","1 to 5 years","More than 5 years"]
## Every finished lesson is one attempt with `lesson`: {kind, id, title, result}. The result is what the lesson itself said.
const LESSON_KINDS={"case":"Case file","module":"Method module","role_day":"Role day","dilemma":"Dilemma"}
## An attempt at a whole game names its mode; the pages give it a readable name.
const MODES={"campaign":"Campaign","sandbox":"Sandbox practice","training":"Guided practice"}
const L=preload("res://game/ui/localization.gd")
const Report=preload("res://game/sim/experiment_report.gd")
const Curriculum=preload("res://game/sim/curriculum_catalogue.gd")
const TeachingNotes=preload("res://game/sim/teaching_notes.gd")

var path: String
var data: Dictionary

func _init(file_path: String="user://learner_record.json") -> void:
	path=file_path
	data=_fresh()

static func _fresh() -> Dictionary:
	return {"version":VERSION,"learner_id":Crypto.new().generate_random_bytes(8).hex_encode(),"display_name":"","attempts":[]}

## Loads the file. A missing file starts an empty record; an unreadable or invalid one is renamed aside
## (quarantined, kept for the learner) and an empty record starts. Returns "" or a short note on what happened.
func load_record() -> String:
	if not FileAccess.file_exists(path): return ""
	var parsed=quiet_parse(FileAccess.get_file_as_string(path))
	var problem: String="not a JSON object" if not parsed is Dictionary else validate(parsed)
	if problem.is_empty():
		data=parsed
		return ""
	var aside: String="%s.corrupt-%d" % [path,int(Time.get_unix_time_from_system())]
	DirAccess.rename_absolute(path,aside)
	data=_fresh()
	return "Record could not be read (%s) and was kept as %s; starting a new record." % [problem,aside.get_file()]

## `at` is the moment of the last change. A copy keeps the moment of its original, so the newer of two copies can be told.
func save_record(at: String=Time.get_datetime_string_from_system()) -> bool:
	data.saved=at
	var tmp: String=path+".tmp"
	var file=FileAccess.open(tmp,FileAccess.WRITE)
	if file==null: return false
	file.store_string(JSON.stringify(data,"  "))
	file.flush()
	var write_error=file.get_error()
	file.close()
	if write_error!=OK: return false
	return DirAccess.rename_absolute(tmp,path)==OK

## An empty answer is taken out again.
func set_about(language: String, years: String) -> void:
	var about: Dictionary={"first_language":language.strip_edges().left(LANGUAGE_MAX),"years_in_job":years if years in YEARS else ""}
	for key in about.keys(): if about[key].is_empty(): about.erase(key)
	if about.is_empty(): data.erase("about")
	else: data.about=about

func set_display_name(name: String) -> void:
	data.display_name=name.strip_edges().left(NAME_MAX)

## attempt: {attempt_id, scenario, scenario_version, started, finished, status, outcome_score, process_score,
## rubric_version, hints_used, reflection, achievements}. Returns "" or why it was refused; a repeated attempt_id is
## refused so imports and retries never count an attempt twice.
func add_attempt(attempt: Dictionary) -> String:
	var a: Dictionary=attempt.duplicate(true)
	if not a.has("competency"): a["competency"]={"verified":false,"verified_by":null}
	var problem: String=_attempt_problem(a)
	if not problem.is_empty(): return problem
	for existing in data.attempts:
		if existing.attempt_id==a.attempt_id: return "duplicate attempt"
	data.attempts.append(a)
	return ""

## A finished run becomes one attempt (#141). Process is not assessed until a rubric is saved with set_assessment.
## Returns the new attempt id, or "" if it was refused.
func record_run(scenario: String, outcome, started: String, hints: int=0) -> String:
	var id: String=Crypto.new().generate_random_bytes(8).hex_encode()
	var problem: String=add_attempt({"attempt_id":id,"scenario":scenario,"scenario_version":1,"started":started,"finished":Time.get_datetime_string_from_system(),
		"status":"completed","outcome_score":outcome,"process_score":null,"rubric_version":null,"hints_used":hints,"reflection":"","achievements":[]})
	return id if problem.is_empty() and save_record() else ""

## Writes one finished lesson to this device's record. Returns "" or what to tell the player.
static func keep_lesson(kind: String, id: String, title: String, result: String, extra: Dictionary={}) -> String:
	var record=new()
	var note: String=record.load_record()
	var now: String=Time.get_datetime_string_from_system()
	var problem: String=record.add_attempt({"attempt_id":Crypto.new().generate_random_bytes(8).hex_encode(),"scenario":kind+"/"+id,"scenario_version":1,"started":now,"finished":now,
		"status":"completed","outcome_score":null,"process_score":null,"rubric_version":null,"hints_used":0,"reflection":"","achievements":[],
		"game_version":str(ProjectSettings.get_setting("application/config/version")),"lesson":{"kind":kind,"id":id,"title":title,"result":result}.merged(extra)})
	return note if problem.is_empty() and record.save_record() else "Could not save the learner record."

## #1782: remembers the first day a case was opened, because a learner who left it unfinished has met it too, and in `reopened`
## the last later day, because a learner can also leave it unfinished at the follow-up (#1531). Returns "" or what to tell the player.
static func note_opened(case: String, day: String=Time.get_date_string_from_system(), file_path: String="user://learner_record.json") -> String:
	var record=new(file_path)
	var note: String=record.load_record()
	var last: String=str(last_opened([record.data]).get(case,""))
	if day<=last: return note
	record.data.get_or_add("opened" if last.is_empty() else "reopened",{})[case]=day
	return note if record.save_record() else "Could not save the learner record."

## Two lists of opened cases as one, each case with its earlier day.
static func first_opened(a: Dictionary, b: Dictionary) -> Dictionary:
	var out: Dictionary=a.duplicate()
	for case in b: if not out.has(case) or str(b[case])<str(out[case]): out[case]=b[case]
	return out

## The last day each case was opened, in any of these files of one learner.
static func last_opened(records: Array) -> Dictionary:
	var out:={}
	for record in records: for days in [record.get("opened",{}),record.get("reopened",{})]: for case in days: if str(days[case])>str(out.get(case,"")): out[case]=days[case]
	return out

## #1782: whether the learner had finished or opened the case of this attempt before. A game mode has new problems each time.
static func met_before(attempts: Array, opened: Dictionary, attempt: Dictionary) -> bool:
	if MODES.has(attempt.scenario): return false
	var started: String=str(attempt.get("started",attempt.get("finished",""))).left(10)
	return str(opened.get(attempt.scenario,started))<started or attempts.any(func(a): return a.scenario==attempt.scenario and is_run(a) and str(a.get("finished",""))<str(attempt.get("finished","")))

## Lesson answers have pages of their own and are never counted as a run of a case.
static func is_run(a: Dictionary) -> bool:
	return not a.has("hazard") and not a.has("lesson")

## Stores an assessor's rubric result with the attempt (#142). `result` is RunRubric.score(); a pending result keeps
## process_score null. Earlier assessments stay in `assessments`, so a correction never erases what was first recorded.
func set_assessment(attempt_id: String, levels: Dictionary, result: Dictionary) -> String:
	for a in data.attempts:
		if a.attempt_id!=attempt_id: continue
		if not result.get("error","x").is_empty(): return result.get("error","bad result")
		a.process_score=result.process.total
		a.rubric_version=1
		a.get_or_add("assessments",[]).append({"levels":levels.duplicate(),"total":result.process.total,"assessed":result.process.assessed,"at":Time.get_datetime_string_from_system()})
		return "" if save_record() else "could not save"
	return "no such attempt"

## Changes fields of one attempt (#33, e.g. {"evidence":"transfer"}) and saves. A change that would make the attempt
## invalid is refused and nothing is changed. Returns "" or why not.
func update_attempt(attempt_id: String, changes: Dictionary) -> String:
	for a in data.attempts:
		if a.attempt_id!=attempt_id: continue
		var changed: Dictionary=a.duplicate(true)
		changed.merge(changes,true)
		var problem: String=_attempt_problem(changed)
		if not problem.is_empty(): return problem
		a.merge(changes,true)
		return "" if save_record() else "could not save"
	return "no such attempt"

## The moment of the last change. Files from before `saved` was written have only the days of their attempts and assessments.
static func changed_at(record: Dictionary) -> String:
	var moments: Array=[str(record.get("saved",""))]
	for a in record.attempts:
		moments.append(str(a.get("finished","")))
		var rated=a.get("assessments")
		if rated is Array and not rated.is_empty() and rated[-1] is Dictionary: moments.append(str(rated[-1].get("at","")))
	return moments.max()

static func cohort_path(learner_id: String, folder: String) -> String:
	return folder.path_join(learner_id.sha256_text()+".json") # hashed: the id comes from the file

## Instructor side: keeps an exported record in the cohort folder, one file per learner. The newer of two files decides, and
## attempts that only the older one has are added to it, so no order of importing loses a result.
static func add_to_cohort(text: String, folder: String="user://cohort") -> bool:
	var parsed=quiet_parse(text)
	if not parsed is Dictionary or not validate(parsed).is_empty(): return false
	if DirAccess.make_dir_recursive_absolute(folder)!=OK: return false
	var copy=new(cohort_path(parsed.learner_id,folder))
	copy.load_record()
	var kept: Dictionary=copy.data
	var newer: bool=kept.learner_id!=parsed.learner_id or changed_at(parsed)>=changed_at(kept)
	if newer: copy.data=parsed
	copy.import_text(JSON.stringify(kept if newer else parsed)) # adds only the attempts and opened cases that are missing
	return copy.save_record(changed_at(copy.data))

## The next learner on a shared computer (ACC-6406): this record moves to the cohort folder, so nothing is lost, and an empty
## one with an id of its own starts. Without the copy nothing changes.
func start_next_learner(folder: String="user://cohort") -> bool:
	if FileAccess.file_exists(path) and not (save_record() and add_to_cohort(export_text(),folder)): return false
	data=_fresh()
	return save_record()

## The record on this computer that holds an attempt: the one in use, else the newest copy in the cohort folder. Null when none does.
static func holding(attempt_id: String, folder: String="user://cohort"):
	var own=new()
	own.load_record()
	var holds=func(record: Dictionary) -> bool: return record.attempts.any(func(a): return a.attempt_id==attempt_id)
	if holds.call(own.data): return own
	var found=null
	for file in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
		var copy=new(folder.path_join(file))
		var parsed=quiet_parse(FileAccess.get_file_as_string(copy.path))
		if not parsed is Dictionary or not validate(parsed).is_empty() or not holds.call(parsed): continue
		copy.data=parsed
		if found==null or changed_at(parsed)>changed_at(found.data): found=copy
	return found

## Export for the instructor and import of such a file: attempts are merged by attempt_id; the learner id and name
## of the importing record are kept. Returns the number of attempts added, or -1 if the text is not a valid record.
func export_text() -> String:
	return JSON.stringify(data,"  ")

func import_text(text: String) -> int:
	var parsed=quiet_parse(text)
	if not parsed is Dictionary or not validate(parsed).is_empty(): return -1
	var added:=0
	for a in parsed.attempts: if add_attempt(a).is_empty(): added+=1
	if parsed.has("opened"):
		var last: Dictionary=last_opened([data,parsed])
		data.opened=first_opened(data.get("opened",{}),parsed.opened)
		for case in last: if str(last[case])>str(data.opened.get(case,"")): data.get_or_add("reopened",{})[case]=last[case]
	return added

static func validate(d: Dictionary) -> String:
	if not Units.whole(d.get("version"),VERSION,VERSION): return "unsupported version"
	if not d.get("learner_id","") is String or d.get("learner_id","").is_empty(): return "missing learner_id"
	if not d.get("display_name",null) is String or d.get("display_name","").length()>NAME_MAX: return "bad display_name"
	if not d.get("saved","") is String: return "bad saved time"
	if not d.get("attempts",null) is Array: return "attempts must be a list"
	var about=d.get("about",{})
	if not about is Dictionary or not about.get("first_language","") is String or about.get("first_language","").length()>LANGUAGE_MAX or not about.get("years_in_job",YEARS[0]) in YEARS: return "bad answers about the learner"
	for opened in [d.get("opened",{}),d.get("reopened",{})]: if not opened is Dictionary or not opened.keys().all(func(case): return case is String and not case.is_empty() and is_day(opened[case])): return "bad list of opened cases"
	var seen:={}
	for a in d.attempts:
		if not a is Dictionary: return "attempt is not an object"
		var problem: String=_attempt_problem(a)
		if not problem.is_empty(): return problem
		if seen.has(a.attempt_id): return "duplicate attempt"
		seen[a.attempt_id]=true
	return ""

static func _attempt_problem(a: Dictionary) -> String:
	if not a.get("attempt_id","") is String or a.get("attempt_id","").is_empty(): return "attempt needs attempt_id"
	if not a.get("scenario","") is String or a.get("scenario","").is_empty(): return "attempt needs scenario"
	if not a.get("status","") in STATUSES: return "bad status"
	if not a.get("evidence","practice") in EVIDENCE: return "bad evidence"
	for k in ["outcome_score","process_score"]:
		var v=a.get(k,null) # null means not assessed
		if v!=null and not ((v is float or v is int) and v>=0 and v<=100): return k+" must be 0..100 or null"
	var h=a.get("hints_used",0)
	if not (h is int or h is float) or h<0 or h!=floorf(h): return "bad hints_used" # JSON numbers load as floats
	if not a.get("reflection","") is String or a.get("reflection","").length()>REFLECTION_MAX: return "bad reflection"
	if not a.get("achievements",[]) is Array: return "achievements must be a list"
	if a.get("follow_up")!=null: # null, or no such key, is an ordinary attempt
		var later=a.follow_up
		if not later is Dictionary or not is_day(later.get("date")) or not later.get("purpose") is String or later.purpose.strip_edges().is_empty() or later.purpose.length()>PURPOSE_MAX: return "A follow-up needs a day (YYYY-MM-DD) and a purpose."
	if a.has("hazard"): # an answer to a hazard lesson (hazard_results.gd)
		var answer=a.hazard
		if not answer is Dictionary or not answer.get("defensible") is bool or not answer.get("cost_named",true) is bool: return "bad hazard answer"
		for k in ["lesson","title","response","label"]:
			if not answer.get(k) is String or answer[k].is_empty() or answer[k].length()>HAZARD_TEXT_MAX: return "bad hazard answer"
	if a.has("lesson"):
		var lesson=a.lesson
		if not lesson is Dictionary or not LESSON_KINDS.has(lesson.get("kind")): return "bad lesson"
		for k in ["id","title","result"]:
			if not lesson.get(k) is String or lesson[k].is_empty() or lesson[k].length()>HAZARD_TEXT_MAX: return "bad lesson"
		# #1566, #1547: only later role days have these; the reasoning is kept apart from the result.
		if lesson.has("reasoning") and (not lesson.reasoning is String or lesson.reasoning.is_empty() or lesson.reasoning.length()>HAZARD_TEXT_MAX): return "bad lesson"
		# #1816: only a day from a trainer's file is assessed, and it always says so; a day of the game never is.
		if lesson.has("use") and lesson.use not in ["practice","assessed"] or (lesson.get("use","practice")=="assessed")!=str(lesson.id).begins_with("assessed/"): return "bad lesson"
		if lesson.has("version") and not Units.whole(lesson.version,1,99): return "bad lesson"
		# #1756: the ideas behind the first tries of a method lesson, by their ids in the lesson file.
		if lesson.has("ideas") and (not lesson.ideas is Array or lesson.ideas.size()>IDEAS_MAX or not lesson.ideas.all(func(id): return id is String and id.length()<=NAME_MAX)): return "bad lesson"
		# #1572: the kinds of mistake behind the answers of a case file (mistake_kinds.gd).
		if lesson.has("mistakes") and (not lesson.mistakes is Array or lesson.mistakes.size()>IDEAS_MAX or not lesson.mistakes.all(func(id): return id is String and id.length()<=NAME_MAX)): return "bad lesson"
		if lesson.has("noticed") and not lesson.noticed is bool: return "bad lesson" # #1568: only a day that hides something has it
	if a.has("oral") and not OralExam.valid(a.oral): return "bad oral judgement" # #1575
	var c=a.get("competency",null)
	if not c is Dictionary or not c.get("verified",null) is bool: return "bad competency"
	if c.verified and c.get("verified_by",null)==null: return "verified competency needs a human reviewer"
	return ""

## A real day written as YYYY-MM-DD. The ranges are checked first, because the engine logs an error for month 13.
static func is_day(value) -> bool:
	if not value is String or RegEx.create_from_string("^\\d{4}-(0[1-9]|1[0-2])-(0[1-9]|[12]\\d|3[01])$").search(value)==null: return false
	var parts: PackedStringArray=value.split("-")
	var year: int=int(parts[0])
	var leap: bool=year%4==0 and (year%100!=0 or year%400==0)
	return int(parts[2])<=[31,29 if leap else 28,31,30,31,30,31,31,30,31,30,31][int(parts[1])-1]

## JSON.parse_string logs an engine error on corrupt input; a corrupt record is expected data, so parse quietly.
static func quiet_parse(text: String):
	var json=JSON.new()
	return json.data if json.parse(text)==OK else null

## The concepts a case practises: the curriculum objectives, else the teaching note's objective. Attempts name the
## scenario, so the file is found by that name; an unknown name has no concepts and none are guessed.
static func concepts(scenario: String) -> Array:
	for file in DirAccess.get_files_at("res://Training"):
		if not file.ends_with(".json"): continue
		var data=quiet_parse(FileAccess.get_file_as_string("res://Training/"+file))
		if not data is Dictionary or str(data.get("name",""))!=scenario: continue
		for case in Curriculum.load_catalogue().get("cases",[]):
			if case.scenario==file: return case.objectives
		var note: Dictionary=TeachingNotes.for_scenario(file)
		return [note.objective] if note.has("objective") else []
	return []

## Limit (#77): only the newest attempts are listed so the record stays one page.
const PAGE_ATTEMPTS=15

## #1542: printed on every completion record and certificate.
const LIMITS="The game certifies nobody. It is not an engineering course, combat training or proof of calm in danger."

## The completion record of one learner record, as lines of text and as a printable page with the same content.
static func completion_record(record: Dictionary) -> Dictionary:
	var answers: Array=record.attempts.filter(func(a): return a.has("hazard")) # listed apart: an answer is not a finished case
	var runs: Array=record.attempts.filter(is_run)
	var done: Array=runs.filter(func(a): return a.status=="completed")
	var cases:={}
	for a in done: cases[a.scenario]=true
	var title: String="Completion record · %s" % (record.display_name if not record.display_name.is_empty() else "learner "+str(record.learner_id).left(6))
	var summary: String="%d completed attempts of %d different cases. %d incomplete attempts are not counted." % [done.size(),cases.size(),runs.size()-done.size()]
	var hazards:={}
	for a in answers: hazards.get_or_add(a.hazard.title,[]).append(a)
	var lessons: Array=hazards.keys().map(func(name): return "%s: first answer %s, %d answers in all" % [name,"not defensible" if not hazards[name][0].hazard.defensible else "defensible" if hazards[name][0].hazard.get("cost_named",true) else "defensible, its cost not named",hazards[name].size()])
	var finished:={} # one line per lesson: its latest result
	for a in record.attempts.filter(func(a): return a.has("lesson")): finished.get_or_add(a.scenario,[]).append(a)
	var other: Array=finished.values().map(func(tries): return "%s (%s): %s, %s%s" % [L.dynamic(tries[-1].lesson.title),L.t(LESSON_KINDS[tries[-1].lesson.kind]),L.dynamic(tries[-1].lesson.result)+("" if not tries[-1].lesson.has("reasoning") else ", "+L.dynamic(tries[-1].lesson.reasoning))+("" if not tries[-1].lesson.has("noticed") else ", "+L.t("noticed what nobody pointed out" if tries[-1].lesson.noticed else "did not notice what nobody pointed out"))+("" if not tries[-1].lesson.has("use") else ", "+L.t("assessed day" if tries[-1].lesson.use=="assessed" else "practice day")),str(tries[-1].get("finished","")).left(10),
		"" if tries.size()==1 else L.f(", finished %d times",[tries.size()])])
	# One line per case, its latest run last; every run an assessor scored keeps a line of its own.
	var groups:={}
	for a in done:
		var key: String=str(a.scenario)+("" if a.get("process_score")==null else "|"+str(a.attempt_id))
		var group: Array=groups.get(key,[])
		groups.erase(key)
		groups[key]=group+[a]
	var shown: Array=groups.values().slice(-PAGE_ATTEMPTS)
	var hidden: int=done.size()-shown.reduce(func(sum,group): return sum+group.size(),0)
	var rows: Array=shown.map(func(group):
		var a: Dictionary=group[-1]
		return [str(MODES.get(a.scenario,a.scenario))+("" if group.size()==1 else ", latest of %d" % group.size()),str(int(a.get("scenario_version",1))),str(a.get("finished","")).left(10),
			"not recorded" if a.get("outcome_score")==null else "%d/100" % int(a.outcome_score),
			"not assessed" if a.get("process_score")==null else "%d/100" % int(a.process_score)])
	var heads: Array=["Case","Case version","Completed","Game result","Assessed score"]
	var practised: Array=cases.keys().filter(func(case): return not concepts(case).is_empty()).map(func(case): return "%s: %s" % [L.dynamic(case),"; ".join(concepts(case).map(func(goal): return L.dynamic(goal)))])
	var notice: String="This is a completion record. It is not proof of accreditation or competence."
	var transfer: Array=transfer_lines(record)
	var later: Array=follow_up_lines(record)
	var unfinished: Array=record.get("opened",{}).keys().filter(func(case): return not cases.has(case)).map(func(case): return "%s, %s" % [L.dynamic(case),record.opened[case]])
	var lines: Array=[title,notice,LIMITS,summary]
	if hidden>0: lines.append("%d earlier attempts are not listed." % hidden)
	for row in rows: lines.append("%s (version %s), completed %s: game result %s, assessed score %s" % row)
	if not other.is_empty(): lines.append_array(["Lessons finished"]+other)
	if not unfinished.is_empty(): lines.append_array([L.t("Cases opened and not finished")]+unfinished)
	if not practised.is_empty(): lines.append_array(["Concepts practised"]+practised)
	if not lessons.is_empty(): lines.append_array(["Hazard lessons answered"]+lessons)
	lines.append_array(transfer+later)
	var body: Array=["<p><strong>%s</strong></p><p><strong>%s</strong></p><p>%s</p>" % [said(notice),said(LIMITS),said(summary)]]
	if hidden>0: body.append("<p>%s</p>" % said("%d earlier attempts are not listed." % hidden))
	body.append(table(heads,rows.map(func(row): return row.map(func(cell): return L.dynamic(cell)))))
	if not other.is_empty(): body.append("<h2>%s</h2><ul>" % said("Lessons finished")+"".join(other.map(func(line): return "<li>"+said(line)+"</li>"))+"</ul>")
	if not unfinished.is_empty(): body.append("<h2>%s</h2><ul>" % said("Cases opened and not finished")+"".join(unfinished.map(func(line): return "<li>"+Report.escape(line)+"</li>"))+"</ul>")
	if not practised.is_empty(): body.append("<h2>%s</h2><ul>" % said("Concepts practised")+"".join(practised.map(func(line): return "<li>"+said(line)+"</li>"))+"</ul>")
	if not lessons.is_empty(): body.append("<h2>%s</h2><ul>" % said("Hazard lessons answered")+"".join(lessons.map(func(line): return "<li>"+said(line)+"</li>"))+"</ul>")
	body.append("<h2>%s</h2>" % Report.escape(transfer[0])+"".join(transfer.slice(1).map(func(line): return "<p>"+Report.escape(line)+"</p>")))
	if not later.is_empty(): body.append("<h2>%s</h2>" % Report.escape(later[0])+"".join(later.slice(1).map(func(line): return "<p>"+Report.escape(line)+"</p>")))
	return {"text":"\n".join(lines),"html":printable(L.dynamic(title),body)}

## #1787: the attempts some weeks after a session, with their day and purpose; [] when there are none.
static func follow_up_lines(record: Dictionary) -> Array:
	var marked: Array=record.attempts.filter(func(a): return a.get("follow_up")!=null)
	return [] if marked.is_empty() else [L.t("Follow-up attempts")]+marked.map(func(a): return L.f("%s, %s: %s. Purpose: %s",[a.follow_up.date,L.dynamic(a.scenario),
		L.t("stopped before the end") if a.status!="completed" else L.t("not assessed") if a.get("process_score")==null else L.f("assessed score %d/100",int(a.process_score)),a.follow_up.purpose]))

## #33: transfer evidence apart from practice. Every attempt a person marked as transfer is listed, an interrupted one
## too, with the hints the game recorded; nothing is inferred from completed practice.
static func transfer_lines(record: Dictionary) -> Array:
	var lines: Array=[L.t("Transfer evidence"),L.t("Completed cases are practice. They do not show that learning transfers to a new case or to work.")]
	var marked: Array=record.attempts.filter(func(a): return a.get("evidence","practice")=="transfer")
	if marked.is_empty(): lines.append(L.t("No transfer attempt is recorded. An instructor marks one after an unfamiliar case run without help."))
	for a in marked:
		var hints: int=int(a.get("hints_used",0))
		var state: String=L.t("interrupted, not assessed") if a.status!="completed" else (L.t("not assessed") if a.get("process_score")==null else L.f("assessed score %d/100",int(a.process_score)))
		lines.append(L.f("%s (version %s), %s: %s; hints recorded by the game: %d%s",[a.scenario,str(int(a.get("scenario_version",1))),str(a.get("finished","")).left(10),state,hints,
			"" if hints==0 else " · "+L.t("help given, so not independent")]))
	if not marked.is_empty(): lines.append(L.t("A transfer score is evidence a person judged, not proof of learning."))
	return lines

## #144: only for a level the caller has already evaluated as passed. Says what it is not.
static func certificate(record: Dictionary, level: String, mean: float, rule: Dictionary) -> Dictionary:
	var who: String=record.display_name if not record.display_name.is_empty() else "learner "+str(record.learner_id).left(6)
	var title: String="Provisional certificate · %s level" % level
	var lines: Array=["%s passed the %s level with a mean assessed score of %d/100 (pass mark %d)." % [who,level,roundi(mean),int(rule.min_score)],
		"Cases: %s." % ", ".join(rule.mandatory_cases.map(L.dynamic)),
		"The pass mark is a proposal awaiting course-owner agreement. This is not an accreditation or proof of competence.",LIMITS]
	return {"text":"\n".join([title]+lines),"html":printable(L.dynamic(title),lines.map(func(line): return "<p>"+said(line)+"</p>"))}

## A line of a printed page, in the language of the game.
static func said(line: String) -> String:
	return Report.escape(L.dynamic(line))

static func table(heads: Array, rows: Array) -> String:
	var out: String="<table><thead><tr>"+"".join(heads.map(func(h): return '<th scope="col">'+Report.escape(L.t(h))+"</th>"))+"</tr></thead><tbody>"
	for row in rows: out+="<tr>"+"".join(row.map(func(c): return "<td>"+Report.escape(c)+"</td>"))+"</tr>"
	return out+"</tbody></table>"

## One A4 page for a browser to print. `body` is already escaped HTML.
static func printable(title: String, body: Array) -> String:
	return '<!doctype html><html lang="%s"><meta charset="utf-8"><title>%s</title><style>@page{size:A4;margin:12mm}body{font:11px/1.35 system-ui,sans-serif;color:#193836;max-width:180mm;margin:auto;font-variant-numeric:tabular-nums}h1{font-size:17px;border-bottom:3px solid #d98b39}h2{font-size:13px;margin:8px 0 4px;break-after:avoid}table{border-collapse:collapse;width:100%%}th,td{border:1px solid #9eb4ad;padding:2px 5px;text-align:left;overflow-wrap:break-word}th{background:#dcebe4}tr:nth-child(even){background:#f5f7ef}tr,svg{break-inside:avoid}svg{width:100%%;height:auto}@media screen{body{font-size:15px;padding:3vw}th,td{padding:6px}h1{font-size:24px}h2{font-size:19px}}</style><main><h1>%s</h1>%s</main></html>' % ["es" if L.spanish() else "en",Report.escape(title),Report.escape(title),"\n".join(body)]
