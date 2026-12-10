extends RefCounted
## #125 (ACC-1275): culture measures counted from recorded crew events, never an invented overall score. crew_wellbeing.gd
## records each event as it happens; safety concerns are read from the report book. Optional state.culture section.
## A measure with nothing to count is unavailable, not perfect, and raising a safety concern never lowers one.
const Units=preload("res://game/sim/units.gd")
const KEY="culture"
## shortcut: only the newest events are kept, so a measure covers that window; compact into totals if a run needs more.
const MAX_EVENTS=200
const KINDS=["kept","broken","approved","declined","ignored","sick","notice","left"]
## Measure -> [event kinds counted, the kinds that count as success ([] = a plain count)].
const MEASURES={
	"commitments":[["kept","broken"],["kept"]],
	"requests":[["approved","declined","ignored"],["approved"]],
	"absences":[["sick"],[]],
	"resignations":[["notice","left"],[]],
}

static func record(model, who: String, kind: String, note: String="") -> void:
	if not model.s.has(KEY): model.s[KEY]={"events":[]}
	var events: Array=model.s[KEY].events
	events.append({"shift":int(model.s.get("business",{}).get("shift",1)),"minute":int(model.s.minute),"who":who,"kind":kind,"note":note})
	if events.size()>MAX_EVENTS: events.pop_front()

static func events(model, measure: String) -> Array:
	return model.s.get(KEY,{}).get("events",[]).filter(func(event): return event.kind in MEASURES[measure][0])

## {count, success, percent}: percent is -1 when there is nothing to divide by or the measure is a plain count.
static func value(model, measure: String) -> Dictionary:
	var rows: Array=events(model,measure)
	var good: int=rows.filter(func(event): return event.kind in MEASURES[measure][1]).size()
	return {"count":rows.size(),"success":good,"percent":-1 if rows.is_empty() or MEASURES[measure][1].is_empty() else good*100/rows.size()}

## Promises made to people under notice that no shift close has judged yet.
static func open_commitments(model) -> Array:
	return model.s.workers.filter(func(worker):
		var notice: Dictionary=worker.get("wellbeing",{}).get("notice",{})
		return notice.has("commitment") and not notice.has("commitment_kept") and not worker.has("departed")).map(func(worker): return str(worker.name))

## Safety concerns closed (restarted or verified) out of those raised; none raised means unavailable.
static func concerns(model) -> Dictionary:
	var reports: Array=model.s.get("safety_reports",{}).get("reports",[])
	var closed: int=reports.filter(func(r): return r.has("restart") or r.has("verified")).size()
	return {"count":reports.size(),"success":closed,"percent":-1 if reports.is_empty() else closed*100/reports.size(),"reports":reports}

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.has(KEY): return true
	var book=state[KEY]
	if not book is Dictionary or not book.get("events") is Array or book.events.size()>MAX_EVENTS: return false
	for event in book.events:
		if not event is Dictionary or event.get("kind") not in KINDS or not Units.whole(event.get("shift"),1,2147483647) or not Units.whole(event.get("minute"),0,int(state.minute)): return false
		if not event.get("who") is String or not event.get("note") is String or event.who.length()>100 or event.note.length()>200: return false
	return true
