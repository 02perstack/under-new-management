extends RefCounted
## Teaching notes (#147): one facilitator note per case file, in Training/cases/notes/<case file name>.
## Format: version 1, covers, title, learning_objectives[], prerequisite, debrief_questions[],
## common_misconceptions[], assessment_can_claim, assessment_cannot_claim. Notes are facilitator text, not scoring.
const DIR="res://Training/cases/"
const LISTS=["learning_objectives","debrief_questions","common_misconceptions"]
const TEXTS=["title","prerequisite","assessment_can_claim","assessment_cannot_claim"]

static func case_files() -> Array[String]:
	var out: Array[String]=[]
	for f in DirAccess.get_files_at(DIR): if f.ends_with(".json"): out.append(f)
	out.sort()
	return out

static func load_notes(case_file: String) -> Dictionary:
	var parsed=JSON.parse_string(FileAccess.get_file_as_string(DIR+"notes/"+case_file))
	return parsed if parsed is Dictionary else {}

## "" when the note is complete for its case file, else what is missing.
static func problem(case_file: String, notes: Dictionary) -> String:
	if notes.get("version",null)!=1 or notes.get("covers","")!=case_file: return case_file+": missing or mismatched version/covers"
	for k in TEXTS: if not notes.get(k,"") is String or notes.get(k,"").strip_edges().is_empty(): return "%s: %s is empty" % [case_file,k]
	for k in LISTS: if not notes.get(k,[]) is Array or notes.get(k,[]).is_empty(): return "%s: %s is empty" % [case_file,k]
	return ""
