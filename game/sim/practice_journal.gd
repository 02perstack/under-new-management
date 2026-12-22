extends RefCounted
## Private practice journal (#542): the learner's own notes beside a lesson or case, and the day each module scenario was
## last practised. It has a file of its own on this device and never enters the saved state, the learner record or the log,
## because portable saves, problem reports, course reports, cohort exports and SCORM are made from those. The end-of-shift
## reflection (reflection.gd) lives in the save, so a private note cannot live there.
## Data: {"version": 1, "notes": [{"about": "module/<id>", "text", "written": day, "changed"?: day}], "practised": {"<module>/<scenario>": day}}
const LearnerRecord=preload("res://game/sim/learner_record.gd")
const Units=preload("res://game/sim/units.gd")
const PATH="user://practice_journal.json"
const VERSION=1
const LIMIT=280

## The file name an unreadable journal was kept under, "" when none was.
static var kept_aside: String=""

static func today() -> String:
	return Time.get_date_string_from_system()

static func valid(data) -> bool:
	if not data is Dictionary or not Units.whole(data.get("version"),VERSION,VERSION) or not data.get("notes") is Array or not data.get("practised") is Dictionary: return false
	var day:=RegEx.create_from_string("^\\d{4}-(0[1-9]|1[0-2])-(0[1-9]|[12]\\d|3[01])$")
	var is_day=func(value) -> bool: return value is String and day.search(value)!=null
	for note in data.notes:
		if not note is Dictionary or not note.get("about") is String or not note.get("text") is String or note.text.length()>LIMIT: return false
		if not is_day.call(note.get("written")) or (note.has("changed") and not is_day.call(note.changed)): return false
	return data.practised.values().all(is_day)

## A journal that cannot be read is renamed, never overwritten, and an empty one starts.
static func read() -> Dictionary:
	if FileAccess.file_exists(PATH):
		var parsed=LearnerRecord.quiet_parse(FileAccess.get_file_as_string(PATH))
		if valid(parsed): return parsed
		var aside: String="%s.corrupt-%d" % [PATH,int(Time.get_unix_time_from_system())]
		if DirAccess.rename_absolute(PATH,aside)==OK: kept_aside=aside.get_file()
	return {"version":VERSION,"notes":[],"practised":{}}

static func store(data: Dictionary) -> String:
	var file=LearnerRecord.new(PATH) # for its safe write only: nothing of the learner record goes in
	file.data=data
	return "" if file.save_record() else "The journal could not be saved on this device."

## The notes on one lesson or case, or all of them when `about` is "", newest first.
static func notes(about: String="") -> Array:
	var found: Array=read().notes.filter(func(note): return about=="" or note.about==about)
	found.reverse()
	return found

static func problem(text: String) -> String:
	if text.strip_edges().is_empty(): return "Write something first."
	return "Keep the note to 280 characters or fewer." if text.length()>LIMIT else ""

## add, change and delete return "" when saved, otherwise the reason. The text is kept exactly as typed.
static func add(about: String, text: String) -> String:
	if problem(text)!="": return problem(text)
	var data: Dictionary=read()
	data.notes.append({"about":about,"text":text,"written":today()})
	return store(data)

static func change(note: Dictionary, text: String) -> String:
	if problem(text)!="": return problem(text)
	var data: Dictionary=read()
	var at: int=data.notes.find(note)
	if at<0: return "That note is no longer in the journal."
	data.notes[at].text=text
	data.notes[at].changed=today()
	return store(data)

static func delete(note: Dictionary) -> String:
	var data: Dictionary=read()
	data.notes.erase(note)
	return store(data)

static func practise(module_id: String, scenario_id: String) -> String:
	var data: Dictionary=read()
	if data.practised.get(module_id+"/"+scenario_id)==today(): return ""
	data.practised[module_id+"/"+scenario_id]=today()
	return store(data)

## Whole days from one day to another; below 0 when the device clock was set back.
static func days_between(from: String, to: String) -> int:
	return roundi((Time.get_unix_time_from_datetime_string(to)-Time.get_unix_time_from_datetime_string(from))/86400.0)
