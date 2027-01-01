extends RefCounted
## #1573: reads every result file of a folder into the cohort, one file for each call of read_next(), so a page can show how far it is.
## A file that adds nothing of its own or cannot be read is in `listed` by name; a damaged one changes nothing.

const LearnerRecord=preload("res://game/sim/learner_record.gd")
const CohortView=preload("res://game/sim/cohort_view.gd")
const FileVersion=preload("res://game/sim/file_version.gd")
const MAX_BYTES=4194304

var folder: String
var cohort: String
var files: PackedStringArray=[]
var at:=0 # files read so far
var listed:={} # kind -> file names: damaged, newer_version, older_version, repeated, older, unsaved, other, folders, unread
var learners:={} # learner_id -> the record in the cohort folder, with everything this folder added
var newest:={} # learner_id -> the file here that decides
var contents:={} # learner_id -> what each file of that learner held

func _init(cohort_folder: String="user://cohort") -> void:
	cohort=cohort_folder

func open(path: String) -> String:
	var dir=DirAccess.open(path)
	if dir==null: return "Could not open that folder."
	dir.include_hidden=true
	folder=path
	files=dir.get_files()
	for name in dir.get_directories(): _list("folders",name)
	return ""

func done() -> bool: return at>=files.size()

func stop() -> void:
	for name in files.slice(at): _list("unread",name)
	files=files.slice(0,at)

func read_next() -> void:
	var name: String=files[at]
	at+=1
	if name.get_extension().to_lower()!="json": return _list("other",name)
	var file=FileAccess.open(folder.path_join(name),FileAccess.READ)
	var text: String="" if file==null or file.get_length()>MAX_BYTES else file.get_buffer(file.get_length()).get_string_from_utf8().trim_prefix("\uFEFF")
	var parsed=LearnerRecord.quiet_parse(text)
	if not parsed is Dictionary or not LearnerRecord.validate(parsed).is_empty():
		return _list({FileVersion.NEWER:"newer_version",FileVersion.OLDER:"older_version"}.get(FileVersion.unmarked(parsed),"damaged"),name)
	var id: String=parsed.learner_id
	var before: Dictionary=learners[id] if learners.has(id) else _kept(id)
	if not LearnerRecord.add_to_cohort(text,cohort): return _list("unsaved",name)
	learners[id]=_kept(id)
	var content: String=_content(parsed)
	var earlier: bool=not before.is_empty() and LearnerRecord.changed_at(parsed)<LearnerRecord.changed_at(before)
	var copies: Array=contents.get_or_add(id,[])
	if content in copies or content==_content(before) or (not earlier and _content(learners[id])==_content(before)): _list("repeated",name)
	elif earlier: _list("older",name)
	else:
		if newest.has(id): _list("older",newest[id])
		newest[id]=name
	copies.append(content)

func _list(kind: String, name: String) -> void:
	listed.get_or_add(kind,[]).append(name)

func _kept(id: String) -> Dictionary:
	var path: String=LearnerRecord.cohort_path(id,cohort)
	var parsed=LearnerRecord.quiet_parse(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return parsed if parsed is Dictionary and LearnerRecord.validate(parsed).is_empty() else {}

## Every export has a new `saved` time, so two exports of the same results differ only there.
static func _content(record: Dictionary) -> String:
	var bare: Dictionary=record.duplicate()
	bare.erase("saved")
	return JSON.stringify(bare)

## One row for each learner and case, by name and never by score, and for each case the class as one spread. Scores made with different
## versions of the rubric are not put together. `low` and `high` hold the middle half; they are null for fewer than MIN_GROUP scores.
func table(policy: String="latest") -> Dictionary:
	var rows: Array=CohortView.cohort(learners.values(),policy).rows
	rows.sort_custom(func(x,y): return [x.name.to_lower(),x.learner_id,x.case]<[y.name.to_lower(),y.learner_id,y.case])
	var spreads:={}
	var with_rows:={}
	for row in rows:
		with_rows[row.learner_id]=true
		var group: Dictionary=spreads.get_or_add([row.case,row.rubric_version if row.score!=null else null],{"case":row.case,"rubric_version":row.rubric_version,"n":0,"scores":[]})
		group.n+=1
		if row.score!=null: group.scores.append(row.score)
	for group in spreads.values():
		var scores: Array=group.scores
		scores.sort()
		var large: bool=scores.size()>=CohortView.MIN_GROUP
		group.low=scores[floori((scores.size()-1)*0.25)] if large else null
		group.high=scores[ceili((scores.size()-1)*0.75)] if large else null
	var cases: Array=spreads.values()
	cases.sort_custom(func(x,y): return x.case<y.case if x.case!=y.case else x.scores.size()>y.scores.size())
	return {"rows":rows,"cases":cases,"without_case":learners.size()-with_rows.size()}
