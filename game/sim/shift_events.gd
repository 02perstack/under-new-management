extends RefCounted

const LIMIT=320
const Receipt=preload("res://game/sim/receiving.gd")
const Units=preload("res://game/sim/units.gd")

static func append(state: Dictionary,text: String,order: int=-1) -> void:
	var history: Array=state.get_or_add("event_history",[])
	var event={"minute":int(state.minute),"text":text}
	if order>=0: event.order=order
	history.append(event)
	if history.size()>LIMIT: history.pop_front()

static func valid_state(state: Dictionary) -> bool:
	var history=state.get("event_history",[])
	if not history is Array or history.size()>LIMIT: return false
	var previous: int=0
	for event in history:
		if not event is Dictionary or not Units.whole(event.get("minute"),previous,int(state.minute)): return false
		if not event.get("text") is String or event.text.is_empty() or event.text.length()>1000: return false
		if event.has("order") and not Units.whole(event.order,0,state.jobs.size()-1): return false
		if event.has("resource")!=event.has("cell"): return false
		if event.has("resource"):
			if not event.resource is String or event.resource.is_empty() or event.resource.length()>1000: return false
			if not event.cell is Array or event.cell.size()!=2: return false
			for coordinate in event.cell:
				if not Units.whole(coordinate,0,23): return false
		previous=int(event.minute)
	return true
