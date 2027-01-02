extends RefCounted
## Teaching notes (#147): one facilitator note per case file, in Training/cases/notes/<case file name>.
## Each note also has `cases`: one entry per case in the file (objective, watch_for, questions, example_answer).
## Format: version 1, covers, title, learning_objectives[], prerequisite, debrief_questions[],
## common_misconceptions[], assessment_can_claim, assessment_cannot_claim. Notes are facilitator text, not scoring.
const DIR="res://Training/cases/"
## Files a player works through alone, with no facilitator: the campaign's own questions (#441), the dilemmas (#541), the days without a question (#1493),
## the visit to a customer (#1697), and the exercises on suggestions, measuring people and false messages (#1725, #1730, #1737).
const PLAYED_ALONE=["programme-checks.json","dilemmas.json","open-cases.json","customer-visit.json","automatic-suggestions.json","watch-agreement.json","false-messages.json"]
const LISTS=["learning_objectives","debrief_questions","common_misconceptions"]
const TEXTS=["title","prerequisite","assessment_can_claim","assessment_cannot_claim"]

static func case_files() -> Array[String]:
	var out: Array[String]=[]
	for f in DirAccess.get_files_at(DIR): if f.ends_with(".json") and f not in PLAYED_ALONE: out.append(f)
	out.sort()
	return out

static func load_notes(case_file: String) -> Dictionary:
	if not FileAccess.file_exists(DIR+"notes/"+case_file): return {}
	var parsed=JSON.parse_string(FileAccess.get_file_as_string(DIR+"notes/"+case_file))
	return parsed if parsed is Dictionary else {}

## "" when the note is complete for its case file, else what is missing.
static func problem(case_file: String, notes: Dictionary) -> String:
	if notes.get("version",null)!=1 or notes.get("covers","")!=case_file: return case_file+": missing or mismatched version/covers"
	for k in TEXTS: if not notes.get(k,"") is String or notes.get(k,"").strip_edges().is_empty(): return "%s: %s is empty" % [case_file,k]
	for k in LISTS: if not notes.get(k,[]) is Array or notes.get(k,[]).is_empty(): return "%s: %s is empty" % [case_file,k]
	return ""

const CASE_TEXTS=["objective","watch_for","example_answer"]
const NOT_CASES=["version","note","review_notes"]

## The cases inside a case file: scenario files for core and leadership, sections for learning, policy ids for strategy.
static func case_keys(case_file: String) -> Array[String]:
	var data=JSON.parse_string(FileAccess.get_file_as_string(DIR+case_file))
	var out: Array[String]=[]
	if not data is Dictionary: return out
	if data.get("cases") is Dictionary: out.assign(data.cases.keys())
	elif data.get("policies") is Array: for policy in data.policies: out.append(str(policy.id))
	else: for key in data: if key not in NOT_CASES: out.append(str(key))
	out.sort()
	return out

## "" when every case in the file has its own complete note, else what is missing.
static func case_problem(case_file: String, notes: Dictionary) -> String:
	var entries=notes.get("cases",{})
	if not entries is Dictionary: return case_file+": cases is not a table"
	for key in case_keys(case_file):
		var entry=entries.get(key)
		if not entry is Dictionary: return "%s: no note for case %s" % [case_file,key]
		for k in CASE_TEXTS: if not entry.get(k,"") is String or entry.get(k,"").strip_edges().is_empty(): return "%s/%s: %s is empty" % [case_file,key,k]
		if not entry.get("questions",[]) is Array or entry.get("questions",[]).size()<2: return "%s/%s: needs at least two discussion questions" % [case_file,key]
	for key in entries: if key not in case_keys(case_file): return "%s: note for unknown case %s" % [case_file,key]
	return ""

## The note for one scenario file such as "late-kit.json", or {} when none is authored.
static func for_scenario(scenario_file: String) -> Dictionary:
	for f in case_files():
		var entry=load_notes(f).get("cases",{}).get(scenario_file)
		if entry is Dictionary: return entry
	return {}
