extends RefCounted
## #1543: the few measures a volunteer can hand to a study. They are worked out from the learner record when the page is opened and are
## kept nowhere; a file exists only after the volunteer saves it, and nothing is sent. No id, name, date, score or typed text is in it.
const L=preload("res://game/ui/localization.gd")
const LearnerRecord=preload("res://game/sim/learner_record.gd")
const FORMAT="under-new-management-study"
## Every measure in the file: its key, its name, and the question it answers (docs/PRIVACY.md has the same list).
const MEASURES=[
	["game_version","Version of the game","Which version do the answers belong to?"],
	["days","Days on which you finished something","Do people come back?"],
	["weeks","Whole weeks between the first and the last of those days","For how long do they keep playing?"],
	["cases","Shifts and cases finished","What do people use?"],
	["lessons","Lessons finished","What do people use?"],
	["hazard_answers","Hazard lessons answered","What do people use?"],
]

static func text(record: Dictionary) -> String:
	var days:={}
	for a in record.attempts: if LearnerRecord.is_day(str(a.get("finished","")).left(10)): days[str(a.finished).left(10)]=true
	var order: Array=days.keys()
	order.sort()
	var seconds: int=0 if order.is_empty() else int(Time.get_unix_time_from_datetime_string(order[-1])-Time.get_unix_time_from_datetime_string(order[0]))
	return JSON.stringify({"format":FORMAT,"version":1,"game_version":str(ProjectSettings.get_setting("application/config/version")),"days":days.size(),"weeks":seconds/(7*86400),
		"cases":record.attempts.filter(LearnerRecord.is_run).size(),"lessons":record.attempts.filter(func(a): return a.has("lesson")).size(),
		"hazard_answers":record.attempts.filter(func(a): return a.has("hazard")).size()},"\t",false)

## The file as the volunteer reads it before saving, made from the file's own text, so the two cannot differ.
static func preview(file: String) -> String:
	var data: Dictionary=JSON.parse_string(file)
	return "\n\n".join(MEASURES.map(func(measure):
		var value: String=str(data[measure[0]]) if data[measure[0]] is String else str(int(data[measure[0]]))
		return "%s: %s\n%s" % [L.t(measure[1]),value,L.t(measure[2])]))
