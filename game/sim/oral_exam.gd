extends RefCounted
## #1575: an instructor questions a learner aloud about a finished case. Three questions belong to each kind of decision. The learner's own
## decisions stand beside them. The instructor's judgement of each answer is kept with its reason and the instructor's name in the attempt of
## the learner record, as `oral`; a later judgement is added and never replaces an earlier one. It is not a certificate and never a score.

const Track=preload("res://game/sim/shift_track.gd")
const CASE="Chose in a case"
const KINDS=Track.DID+[CASE]
## The questions are drafts: nobody has tried them on a learner.
const QUESTIONS={
	"Bought a machine":["What was the evidence that this step held the others up, and where did you see it?","What would the same money have done if you had spent it on people or on less waiting?","What must be true in a month for this machine to have been right, and who will check it?"],
	"Upgraded a machine":["What did the old machine do too slowly or too badly, in numbers?","Which other step holds the orders up now that this one is faster?","What did you give up to pay for it?"],
	"Hired someone":["Which work waited for a person and not for a machine, and how do you know?","What can this person do alone tomorrow, and who teaches the rest?","What will you say to them if there is less work in three months?"],
	"Trained someone":["Why this person and this skill, and who said so?","What stood still while they learned, and was it worth it?","How will you know that they can do it, other than by the certificate?"],
	"Bought material":["Which order needed it, and what would have happened if you had waited?","What did you know about the supplier when you chose?","How much of it is still on the shelf, and what does it cost you there?"],
	"Changed nothing":["What did you see that made you leave things as they were?","What would have made you act, and were you watching for it?","Who paid for the wait?"],
	CASE:["Who gains and who loses by this choice, and did they have a say?","What did you not know at that moment, and how could you have found out?","Tell me the best reason for the option that you turned down."],
}
const JUDGEMENTS={"sound":"Well reasoned","partly":"Partly reasoned","not_yet":"Not yet"}
const MAX_TEXT=300
const MAX_NAME=40
const MAX_ORAL=60

## [{"kind", "detail"}] of a shift, from the difference between its opening and now. Names in the detail stay as the shop has them.
static func of_shift(model, opening: Dictionary) -> Array:
	var state: Dictionary=model.s
	return Track.did(opening,state).map(func(kind):
		var detail: Array=[]
		match kind:
			"Bought a machine": detail=state.stations.slice(opening.stations.size()).map(func(station): return model.station_name(station))
			"Upgraded a machine": detail=state.stations.filter(func(station): return int(station.get("equipment_level",1))>1).map(func(station): return model.station_name(station))
			"Hired someone": detail=state.workers.slice(opening.workers.size()).map(func(worker): return str(worker.name))
			"Trained someone": detail=range(opening.workers.size()).filter(func(index): return int(state.workers[index].get("training",0))>0 or state.workers[index].skills.size()>opening.workers[index].skills.size()).map(func(index): return str(state.workers[index].name))
			"Bought material": detail=[model.dollars(int(state.supply.get("spend",0))-int(opening.supply.get("spend",0)))]
		return {"kind":kind,"detail":", ".join(detail).left(MAX_TEXT)})

## The choices of a role day or a dilemma, in the language of the page. What the learner wrote in a day without a question stays private.
static func of_case(id: String, picks: Array, spanish: bool) -> Array:
	var RoleDay=load("res://game/sim/role_day.gd") # loaded here: the learner record checks judgements and must stay light
	var moments: Array=RoleDay.followed(RoleDay.entry_for(id),picks).moments # a choice can bring moments of its own
	return range(picks.size()).map(func(index): return {"kind":CASE,"detail":RoleDay.text(moments[index].options[int(picks[index])].text,spanish).left(MAX_TEXT)})

## Adds one judgement to an attempt of a loaded learner record. "" or why not.
static func judge(record, attempt_id: String, decision: Dictionary, judgement: String, reason: String, by: String) -> String:
	if reason.strip_edges().is_empty(): return "Write the reason for your judgement."
	if by.strip_edges().is_empty(): return "Write who judges."
	for a in record.data.attempts:
		if a.attempt_id!=attempt_id: continue
		var rows: Array=a.get("oral",[]).duplicate(true)
		rows.append({"kind":decision.kind,"detail":decision.detail,"judgement":judgement,"reason":reason.strip_edges().left(MAX_TEXT),"by":by.strip_edges().left(MAX_NAME),"at":Time.get_datetime_string_from_system()})
		return record.update_attempt(attempt_id,{"oral":rows})
	return "Finish the case first: there is no attempt to keep the judgement with."

static func latest(attempt: Dictionary, decision: Dictionary) -> Dictionary:
	for index in range(attempt.get("oral",[]).size()-1,-1,-1):
		var row: Dictionary=attempt.oral[index]
		if row.kind==decision.kind and row.detail==decision.detail: return row
	return {}

static func valid(rows) -> bool:
	return rows is Array and rows.size()<=MAX_ORAL and rows.all(func(row): return row is Dictionary and row.get("kind") in KINDS and JUDGEMENTS.has(row.get("judgement")) \
		and row.get("detail") is String and row.detail.length()<=MAX_TEXT and row.get("reason") is String and not row.reason.strip_edges().is_empty() and row.reason.length()<=MAX_TEXT \
		and row.get("by") is String and not row.by.strip_edges().is_empty() and row.by.length()<=MAX_NAME and row.get("at") is String and row.at.length()<=30)
