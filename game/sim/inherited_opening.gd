extends RefCounted
## #1307: an inherited business. A small factory arrives with an unfinished improvement, a promised order and one odd workaround on a
## machine. The workaround has a real cause that only inspecting it reveals. Removing it without looking brings the problem back as a
## long stop on that machine; removing it after inspecting costs a short planned stop while the cause is handled. Optional state s.inherited.
const Units=preload("res://game/sim/units.gd")
const KEY="inherited"
const BLIND_STOP=45 ## minutes the machine is down when the cause comes back unannounced
const PLANNED_STOP=10 ## minutes to fit the proper fix first
const BLIND_DELAY=5
## One line per recorded event; the history page shows these exactly, so each is fixed English.
const TEXT={
	"opening":"Inherited: an unfinished improvement, a promised order and a workaround nobody explained.",
	"inspected":"Workaround inspected: its cause is on record.",
	"blind":"Workaround removed without looking: the problem it prevented came back.",
	"informed":"Workaround removed after inspecting: the cause was handled first.",
}

static func configure(model, spec) -> String:
	if not spec is Dictionary or not Units.whole(spec.get("station"),0,model.s.stations.size()-1) or not Units.whole(spec.get("order"),0,model.s.jobs.size()-1): return "The inherited block names a machine and a promised order."
	for field in ["cause","improvement","workaround"]:
		if not spec.get(field) is String or spec[field].strip_edges().is_empty() or spec[field].length()>200: return "The inherited block needs a short %s." % field
	model.s[KEY]={"station":int(spec.station),"order":int(spec.order),"cause":spec.cause,"improvement":spec.improvement,"workaround":spec.workaround,"present":true,"inspected":false,"history":[{"shift":1,"minute":0,"event":"opening"}]}
	return ""

static func record(model, event: String) -> void:
	model.s[KEY].history.append({"shift":int(model.s.get("business",{}).get("shift",1)),"minute":int(model.s.minute),"event":event})

## Looking at the workaround: the cause, from the record the previous owner left.
static func inspect(model) -> String:
	var book: Dictionary=model.s.get(KEY,{})
	if book.is_empty() or not book.present: return "There is no workaround to inspect."
	if not book.inspected:
		book.inspected=true
		record(model,"inspected")
	return "%s: %s" % [book.workaround,book.cause]

## Takes the workaround away. The machine stops either way; what differs is whether the cause was known.
static func remove(model) -> String:
	var book: Dictionary=model.s.get(KEY,{})
	if book.is_empty() or not book.present: return "There is no workaround to remove."
	book.present=false
	var blind: bool=not book.inspected
	var start: int=int(model.s.minute)+(BLIND_DELAY if blind else 0)
	var stop: int=PLANNED_STOP if not blind else BLIND_STOP
	var station: Dictionary=model.s.stations[int(book.station)]
	var windows: Array=station.get("outages",[])
	windows.append([start,start+stop])
	windows.sort_custom(func(a,b): return a[0]<b[0])
	station.outages=windows
	record(model,"blind" if blind else "informed")
	if blind: return "The workaround is gone and the problem it prevented is back: the machine is down %d minutes from minute %d." % [stop,start]
	return "The workaround is removed after the cause was handled: a planned %d minute stop." % stop

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var book=state[KEY]
	if not book is Dictionary or not Units.whole(book.get("station"),0,state.stations.size()-1) or not Units.whole(book.get("order"),0,state.jobs.size()-1): return false
	for field in ["cause","improvement","workaround"]:
		if not book.get(field) is String or book[field].length()>200: return false
	if not book.get("present") is bool or not book.get("inspected") is bool or not book.get("history") is Array or book.history.size()>8: return false
	for row in book.history:
		if not row is Dictionary or row.get("event") not in TEXT or not Units.whole(row.get("shift"),1,2147483647) or not Units.whole(row.get("minute"),0,int(state.minute)): return false
	return true
