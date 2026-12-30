extends RefCounted
## #1604 (ACC-6114): one slow change in the business. From shift BEGINS on, customers of the campaign move little by little from the
## first standard product to the second. Nobody announces it: it is in the names on the orders, in one ordinary line of the shift
## report and, now and then, in a question that the event log notes. Who says in time what is changing sells the wanted product
## BETTER_PERCENT dearer from the next shift on; who does not loses nothing, but never learns why. The ending shows the whole trail.
## The pace is a game assumption. State: slow_change {rows, named?}.
const Draws=preload("res://game/sim/draws.gd")
const Units=preload("res://game/sim/units.gd")
const Catalog=preload("res://game/sim/product_catalog.gd")
const Standards=preload("res://game/sim/standards_drift.gd")
const KEY="slow_change"
const BEGINS=4
const STEP_PERCENT=8
const MOST_PERCENT=70
const HINT_PERCENT=35
const BETTER_PERCENT=4
const WAIT=3 # shifts between two answers, so that trying them all is no way to find out
const ANSWERS=["product","hurry","suppliers","nothing"]
const RIGHT="product"
const MAX_ROWS=60

static func book(model) -> Dictionary: return model.s.get(KEY,{})
static func wanted(model) -> String: return Catalog.NAMES[int(model.s.business.sector)][1]
static func leaving(model) -> String: return Catalog.NAMES[int(model.s.business.sector)][0]

static func percent(shift: int) -> int: return clampi((shift-BEGINS+1)*STEP_PERCENT,0,MOST_PERCENT)

## After the orders of a new shift are written. The first orders belong to the chapter, or are the one a regular customer counts on.
static func open_shift(model, first: int) -> void:
	var business: Dictionary=model.s.business
	if not Standards.applies(model) or business.active_contract!="Repeat": return
	var now: int=Standards.shift(model)
	var run_seed: int=int(business.get("shift_problem",{}).get("seed",0))
	var named: Dictionary=book(model).get("named",{})
	var count: int=0
	for index in range(first,model.s.jobs.size()):
		var job: Dictionary=model.s.jobs[index]
		if index>=first+3 and Draws.chance(percent(now)/100.0,run_seed,"slow_change",str(index-first),now): job.name=wanted(model)
		if job.name!=wanted(model): continue
		count+=1
		if named.get("answer","")==RIGHT and int(named.shift)<now: job.price=roundi(int(job.price)*(100+BETTER_PERCENT)/100.0)
	var asked: bool=now>=BEGINS and Draws.chance(HINT_PERCENT/100.0,run_seed,"slow_change_hint","shift",now)
	if asked: model.log_f("A customer asked how many of %s you could make in a week.",[wanted(model)])
	var held: Dictionary=model.s.get_or_add(KEY,{"rows":[]})
	held.rows.append({"shift":now,"first":first,"count":count,"of":model.s.jobs.size()-first,"name":wanted(model),"asked":asked})
	if held.rows.size()>MAX_ROWS: held.rows.pop_front()

static func say(model, answer: String) -> String:
	if answer not in ANSWERS: return "Choose what you think is changing."
	if not model.s.has(KEY): return "There is not enough to go by yet."
	var now: int=Standards.shift(model)
	var named: Dictionary=book(model).get("named",{})
	if not named.is_empty() and now<int(named.shift)+WAIT: return "Give your last answer a few shifts before you change it."
	model.s[KEY].named={"shift":now,"answer":answer}
	return "Noted. Nobody can tell you today whether that is right. The orders of the next shifts will."

## The ordinary line of the shift report: this shift's orders by product, and nothing else.
static func report_counts(model) -> Array:
	if not model.s.has(KEY) or book(model).rows.is_empty() or int(book(model).rows.back().shift)!=Standards.shift(model): return []
	var tally: Dictionary={}
	var row: Dictionary=book(model).rows.back()
	for job in model.s.jobs.slice(int(row.first),int(row.first)+int(row.of)): tally[job.name]=int(tally.get(job.name,0))+1
	return tally.keys().map(func(name): return [name,tally[name]])

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var held=state[KEY]
	if not held is Dictionary or not state.has("business") or held.size()!=1+int(held.has("named")) or not held.get("rows") is Array or held.rows.size()>MAX_ROWS: return false
	var now: int=int(state.business.get("shift",1))
	for row in held.rows:
		if not row is Dictionary or row.size()!=6 or not Units.whole(row.get("shift"),1,now) or not Units.whole(row.get("first"),0,state.jobs.size()) or not Units.whole(row.get("of"),0,1000) or not Units.whole(row.get("count"),0,int(row.of)) or not row.get("name") is String or not row.get("asked") is bool: return false
	return not held.has("named") or (held.named is Dictionary and held.named.size()==2 and held.named.get("answer") in ANSWERS and Units.whole(held.named.get("shift"),1,now))
