extends RefCounted
## Root-cause evidence that survives log rotation (#115, WIM-RCA-REF-002).
## A learner pins one shift event as the evidence for a stated hypothesis. The pin keeps the event's stable id (never
## its array offset, minute or translated text) plus a bounded snapshot, so it still reads correctly after the rolling
## 320-event log has dropped the original row. A hypothesis is a claim, the evidence is what was seen: pinning
## never marks a cause as proven. Evidence about a different order than the one under investigation is refused,
## which is how a machine outage elsewhere stays a distractor.

const KEY="rca_evidence"
const MAX_PINS=12
const Lot=preload("res://game/sim/lot_corrective_action.gd")
const Units=preload("res://game/sim/units.gd")

static func find_event(model, event_id: int) -> Dictionary:
	for event in model.s.get("event_history",[]):
		if int(event.get("id",0))==event_id: return event
	return {}

## about: the order being investigated, or -1 for none.
static func pin(model, event_id: int, hypothesis: String, about: int=-1) -> String:
	var list: Array=model.s.get(KEY,[])
	if list.size()>=MAX_PINS: return "Close out an evidence pin before adding another."
	if not Lot.valid_note(hypothesis): return "State the hypothesis in 1-160 characters."
	var event: Dictionary=find_event(model,event_id)
	if event.is_empty(): return "That event is no longer in the log, so it cannot be pinned now."
	for row in list:
		if int(row.event_id)==event_id: return "That event is already pinned."
	if about>=0 and int(event.get("order",-1))!=about: return "That event is about a different order, so it is not evidence for this one."
	var order: int=int(event.get("order",-1))
	var snapshot: Dictionary={"event_id":event_id,"minute":int(event.minute),"text":str(event.text).left(160),"order":order,
		"order_name":str(model.s.jobs[order].name) if order>=0 and order<model.s.jobs.size() else "",
		"hypothesis":hypothesis.strip_edges(),"pinned_at":int(model.s.minute)}
	list.append(snapshot)
	model.s[KEY]=list
	return ""

## Where a pin stands now: "live" (still in the log), "rotated" (kept only as the snapshot); and whether its order still exists.
static func status(model, row: Dictionary) -> Dictionary:
	var live: Dictionary=find_event(model,int(row.event_id))
	var order: int=int(row.order)
	var order_exists: bool=order>=0 and order<model.s.jobs.size() and str(model.s.jobs[order].name)==str(row.order_name)
	return {"live":not live.is_empty(),"order_exists":order_exists}

static func remove(model, index: int) -> void:
	var list: Array=model.s.get(KEY,[])
	if index>=0 and index<list.size(): list.remove_at(index)

static func valid(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var list=state[KEY]
	if not list is Array or list.size()>MAX_PINS: return false
	var seen: Dictionary={}
	for row in list:
		if not row is Dictionary or not Units.whole(row.get("event_id"),1,1000000000) or seen.has(int(row.event_id)): return false
		seen[int(row.event_id)]=true
		if not Units.whole(row.get("minute"),0,int(state.minute)) or not Units.whole(row.get("pinned_at"),0,int(state.minute)): return false
		if not Lot.valid_note(row.get("text")) or not Lot.valid_note(row.get("hypothesis")) or not row.get("order_name") is String: return false
		if not Units.whole(row.get("order"),-1,1000000): return false
	return true
