extends RefCounted
## #533: the hazard-hunt safety walk. Starting a walk freezes the findings the live floor really holds:
## every station and category that safety_work.gd's evidence supports (layout, equipment, materials,
## organisation, exposure). The player sees none of them until the debrief. Each note names a machine, a
## category and a reason. Scoring rewards thought, not haste: 2 points for the right machine and category,
## none otherwise (a near guess is not a finding), and no time term. Notes are capped at
## the number of findings plus two, so clicking everything cannot sweep the floor. Reporting is never
## penalised and nothing scores for leaving a problem unreported. Draft, not reviewed.

const Work=preload("res://game/sim/safety_work.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const Units=preload("res://game/sim/units.gd")

const KEY="safety_walk"
const SPARE_NOTES=2
const NOTHING="This floor has no planted hazards, so there is no score. That is not the same as safe."
const MAX_FINDINGS=200
const WHY={
	"layout":"Look along routes, aisles and service sides for items left in the way.",
	"equipment":"Look and listen at each machine: guards, stored energy, hot work and noise.",
	"materials":"Look at the floor and the air: spills, dust and fume.",
	"organisation":"Look at the load on people: heavy lifting and queues that push the pace.",
	"exposure":"Ask how long people have worked at a hazard, not only whether it is there.",
}

## The real findings on the floor now: one per station and evidence category.
static func survey(model) -> Array:
	var found: Array=[]
	for row in Work.assess(model):
		for category in row.categories: found.append({"station":int(row.station),"category":category})
	return found

static func start(model) -> String:
	var walk: Dictionary=model.s.get(KEY,{})
	if not walk.is_empty() and not walk.closed: return "A walk is already under way."
	var key: Array=survey(model)
	if key.size()>MAX_FINDINGS: key=key.slice(0,MAX_FINDINGS)
	model.s[KEY]={"minute":int(model.s.minute),"key":key,"notes":[],"closed":false}
	return "Safety walk started. Look, ask and note what you find."

static func active(model) -> bool:
	return model.s.has(KEY) and not model.s[KEY].closed

## A note: machine, category and the reason, in the player's words.
static func note(model, station: int, category: String, reason: String) -> String:
	if not active(model): return "Start a safety walk first."
	var walk: Dictionary=model.s[KEY]
	if station<0 or station>=model.s.stations.size() or category not in Work.CATEGORIES: return "Choose a machine and what kind of hazard you see."
	if not Safety.note_ok(reason): return "Say why in 1–160 characters."
	if walk.notes.any(func(n): return int(n.station)==station and n.category==category): return "You already noted that here."
	if walk.notes.size()>=walk.key.size()+SPARE_NOTES: return "Notes are full for this walk. Finish the walk to see the debrief."
	walk.notes.append({"station":station,"category":category,"reason":reason.strip_edges()})
	return "Noted."

## Takes a note of the running walk back. False when there is none.
static func take_back(model, station: int, category: String) -> bool:
	if not active(model): return false
	var notes: Array=model.s[KEY].notes
	for row in notes:
		if int(row.station)==station and row.category==category:
			notes.erase(row)
			return true
	return false

## A better reason for a note of the running walk; one that cannot be saved is refused.
static func explain(model, station: int, category: String, reason: String) -> bool:
	if not active(model) or not Safety.note_ok(reason): return false
	for row in model.s[KEY].notes:
		if int(row.station)==station and row.category==category:
			row.reason=reason.strip_edges()
			return true
	return false

static func points(walk: Dictionary, n: Dictionary) -> int:
	return 2 if walk.key.any(func(k): return int(k.station)==int(n.station) and k.category==n.category) else 0

## Close the walk and score it. The debrief lists every finding missed and where to look for it.
static func finish(model) -> Dictionary:
	if not active(model): return {}
	model.s[KEY].closed=true
	return debrief(model)

static func debrief(model) -> Dictionary:
	var walk: Dictionary=model.s.get(KEY,{})
	if walk.is_empty() or not walk.closed: return {}
	var missed: Array=[]
	for k in walk.key:
		if not walk.notes.any(func(n): return int(n.station)==int(k.station) and n.category==k.category):
			missed.append({"station":int(k.station),"category":k.category,"why":WHY[k.category]})
	var score: int=walk.notes.reduce(func(sum, n): return sum+points(walk,n),0)
	return {"found":walk.key.size()-missed.size(),"total":walk.key.size(),"score":score,"best":walk.key.size()*2,"missed":missed,
		"not_found":walk.notes.filter(func(n): return points(walk,n)==0).size()}

## Notes are capped in note(); a dismantled machine takes its findings out of the key, so the key does not limit them here.
static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var w=state[KEY]
	if not w is Dictionary or w.size()!=4 or not w.get("closed") is bool or not Units.whole(w.get("minute"),0,int(state.minute)): return false
	if not w.get("key") is Array or w.key.size()>MAX_FINDINGS or not w.get("notes") is Array or w.notes.size()>MAX_FINDINGS+SPARE_NOTES: return false
	var last: int=state.stations.size()-1
	for k in w.key:
		if not k is Dictionary or not Units.whole(k.get("station"),0,last) or k.get("category") not in Work.CATEGORIES: return false
	for n in w.notes:
		if not n is Dictionary or not Units.whole(n.get("station"),0,last) or n.get("category") not in Work.CATEGORIES or not Safety.note_ok(n.get("reason")): return false
	return true
