extends RefCounted
## Private learner record (#141): one local file on the learner's own machine, no network and no account. It keeps a
## random id made on first use and a display name the learner types; records are never matched by name.
## Four things stay apart on every attempt: achievements (game), outcome_score (what the simulation produced),
## process_score (an assessor's rubric result, null = not assessed, never zero) and competency, which only a human
## review may set and which this file never infers. Nothing here is a certificate or accredited qualification.
const VERSION=1
const NAME_MAX=40
const REFLECTION_MAX=2000
const STATUSES=["completed","abandoned"]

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

func save_record() -> bool:
	var tmp: String=path+".tmp"
	var file=FileAccess.open(tmp,FileAccess.WRITE)
	if file==null: return false
	file.store_string(JSON.stringify(data,"  "))
	file.flush()
	var write_error=file.get_error()
	file.close()
	if write_error!=OK: return false
	return DirAccess.rename_absolute(tmp,path)==OK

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
func record_run(scenario: String, outcome, started: String) -> String:
	var id: String=Crypto.new().generate_random_bytes(8).hex_encode()
	var problem: String=add_attempt({"attempt_id":id,"scenario":scenario,"scenario_version":1,"started":started,"finished":Time.get_datetime_string_from_system(),
		"status":"completed","outcome_score":outcome,"process_score":null,"rubric_version":null,"hints_used":0,"reflection":"","achievements":[]})
	return id if problem.is_empty() and save_record() else ""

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

## Instructor side: keeps an exported record in the cohort folder, one file per learner, so a newer export replaces it.
static func add_to_cohort(text: String, folder: String="user://cohort") -> bool:
	var parsed=quiet_parse(text)
	if not parsed is Dictionary or not validate(parsed).is_empty(): return false
	if DirAccess.make_dir_recursive_absolute(folder)!=OK: return false
	var copy=new(folder.path_join(parsed.learner_id.sha256_text()+".json")) # hashed: the id comes from the file
	copy.data=parsed
	return copy.save_record()

## Export for the instructor and import of such a file: attempts are merged by attempt_id; the learner id and name
## of the importing record are kept. Returns the number of attempts added, or -1 if the text is not a valid record.
func export_text() -> String:
	return JSON.stringify(data,"  ")

func import_text(text: String) -> int:
	var parsed=quiet_parse(text)
	if not parsed is Dictionary or not validate(parsed).is_empty(): return -1
	var added:=0
	for a in parsed.attempts: if add_attempt(a).is_empty(): added+=1
	return added

static func validate(d: Dictionary) -> String:
	if d.get("version",null)!=VERSION: return "unsupported version"
	if not d.get("learner_id","") is String or d.get("learner_id","").is_empty(): return "missing learner_id"
	if not d.get("display_name",null) is String or d.get("display_name","").length()>NAME_MAX: return "bad display_name"
	if not d.get("attempts",null) is Array: return "attempts must be a list"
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
	for k in ["outcome_score","process_score"]:
		var v=a.get(k,null) # null means not assessed
		if v!=null and not ((v is float or v is int) and v>=0 and v<=100): return k+" must be 0..100 or null"
	var h=a.get("hints_used",0)
	if not (h is int or h is float) or h<0 or h!=floorf(h): return "bad hints_used" # JSON numbers load as floats
	if not a.get("reflection","") is String or a.get("reflection","").length()>REFLECTION_MAX: return "bad reflection"
	if not a.get("achievements",[]) is Array: return "achievements must be a list"
	var c=a.get("competency",null)
	if not c is Dictionary or not c.get("verified",null) is bool: return "bad competency"
	if c.verified and c.get("verified_by",null)==null: return "verified competency needs a human reviewer"
	return ""

## JSON.parse_string logs an engine error on corrupt input; a corrupt record is expected data, so parse quietly.
static func quiet_parse(text: String):
	var json=JSON.new()
	return json.data if json.parse(text)==OK else null
