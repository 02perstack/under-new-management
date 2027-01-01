extends RefCounted
## #1589: the intent of a shift. The learner writes one page before they act; the crew then does what stands on it, and nothing for what does
## not. The sentences and the whole page as it was filled in are in the practice journal (`intents`), a row for each run, shift and learner:
## {"by", "run", "shift", "at", "purpose", "result", "amount": as typed, "first", "told": {line: "alone" or "ask"}}.
## The save holds no sentence, only what the crew acts on: state.intent = {"shift", "first", "told", "limit": -1 when no amount was written,
## "from", "until", "given", "seen"}, a window as live_exercise.gd knows it. Trouble in `seen` also has "looks", how often it was there.
const Live=preload("res://game/sim/live_exercise.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Units=preload("res://game/sim/units.gd")
const KEY="intent"
const OTHER="other" ## the last line of the page: everything that the crew cannot answer alone
const LINES=["repair","service","buy",OTHER]
const FIRST={"date":"Due date","value":"High value"} ## which order goes first -> the queue rule that does it

static func data(state: Dictionary) -> Dictionary:
	return state.get(KEY,{})

## The crew has the page of this shift and the clock has moved: it stands until the shift ends.
static func fixed(model) -> bool:
	return of_shift(model) and int(model.s.minute)>int(data(model.s).from)

static func of_shift(model) -> bool:
	var now: Dictionary=data(model.s)
	return not now.is_empty() and (int(model.s.minute)<=int(now.until) if model.is_sandbox() else int(now.shift)==Delegation.shift(model))

## The number of the page that can be written now. A sandbox has no shifts, so a page there holds for the length of one.
static func number(model) -> int:
	if not model.is_sandbox(): return Delegation.shift(model)
	return int(data(model.s).get("shift",0))+(0 if of_shift(model) else 1)

## Gives the page to the crew. `limit` is -1 when no amount was written. "" or why not.
static func give(model, told: Dictionary, limit: int, first: String) -> String:
	if not model.s.has("supply"): return "A crew can follow an intent in a running business."
	if model.shift_ended(): return "Start a shift first."
	if fixed(model): return "The crew has your page already. It holds until the shift ends."
	if limit<-1 or limit>Delegation.MAX_LIMIT: return "Spending limits run from $0 to $100,000 per shift."
	for role in ["floor","dock"]:
		if Live.INSTRUCTIONS.keys().any(func(id): return Live.INSTRUCTIONS[id].role==role and told.get(id,"")=="alone"): lead(model,role,limit)
	if FIRST.has(first): model.set_dispatch_policy(FIRST[first])
	var given: Array=Live.INSTRUCTIONS.keys().filter(func(id): return told.get(id,"")=="alone").map(func(id): return {"kind":"order","id":id,"times":0,"note":""})
	var page: int=number(model)
	var until: int=int(model.s.minute)+model.SHIFT_LENGTH if model.is_sandbox() else model.shift_limit()
	model.s[KEY]={"shift":page,"first":first,"told":told.duplicate(),"limit":limit,"from":int(model.s.minute),"until":until,"given":given,"seen":{}}
	return ""

## Who decides alone needs somebody who may. A lead who is named keeps the job; a written amount becomes the limit.
static func lead(model, role: String, limit: int) -> void:
	var entry: Dictionary=model.s.get(Delegation.KEY,{}).get("roles",{}).get(role,{})
	if not entry.is_empty():
		if limit>=0 and limit!=int(entry.limit): Delegation.appoint(model,role,int(entry.holder),int(entry.backup),limit)
		return
	var fit: Array=range(model.s.workers.size()).filter(func(index): return Delegation.qualified(model,role,index))
	if fit.size()>1: Delegation.appoint(model,role,fit[0],fit[1],maxi(0,limit))

static func line_for(kind: String) -> String:
	for id in Live.INSTRUCTIONS: if Live.INSTRUCTIONS[id].answers==kind: return id
	return OTHER

static func advance(model) -> void:
	var now: Dictionary=data(model.s)
	if model.shift_ended() or not of_shift(model) or int(model.s.minute)>int(now.until) or (int(model.s.minute)-int(now.from))%Live.LOOK!=0: return
	Live.look(model,now)
	for seen in now.seen.values():
		if int(seen.last)!=int(model.s.minute): continue
		seen.looks=int(seen.get("looks",0))+1
		if int(seen.looks)==1 and now.told.get(line_for(seen.kind),"")=="ask": model.log_event("The crew asks you first, as your page says: %s" % seen.text)

## What came of the page, the longest trouble first: [{"cause", "line", ...}]. Causes: "done" (told, and it worked), "idle" (told, never needed),
## "refused" (told, but it did not work), "no_amount" (the same, because no amount was written), "ask" (they waited for the learner) and "empty"
## (nothing stood there). The last two have "text", "first" and "minutes".
static func review(model) -> Array:
	var now: Dictionary=data(model.s)
	var found: Dictionary=Live.review(model,now)
	var rows: Array=found.missing.map(func(seen):
		var line: String=line_for(seen.kind)
		return {"cause":"ask" if now.told.get(line,"")=="ask" else "empty","line":line,"kind":seen.kind,"text":seen.text,"first":int(seen.first),"minutes":int(seen.get("looks",0))*Live.LOOK})
	rows=rows.filter(func(row): return row.minutes>=Live.MISSED_AFTER)
	rows.sort_custom(func(a,b): return [-a.minutes,a.first,a.text]<[-b.minutes,b.first,b.text])
	var told: Array=found.rows.map(func(row):
		var cause: String={"worked":"done","unused":"idle"}.get(row.result,"refused")
		if cause=="refused" and int(now.limit)<0 and str(row.note).contains("would exceed"): cause="no_amount"
		return {"cause":cause,"line":row.id,"times":int(row.times),"note":row.note,"minutes":now.seen.values().reduce(func(sum,seen): return sum+(int(seen.get("looks",0))*Live.LOOK if seen.kind==Live.INSTRUCTIONS[row.id].answers else 0),0)})
	return rows+told

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var now=state[KEY]
	return now is Dictionary and Live.valid_window(now,state) and now.given.all(func(row): return row.kind=="order") and now.seen.values().all(func(seen): return Units.whole(seen.get("looks",0),0,1000000)) \
		and Units.whole(now.get("shift"),1,2147483647) and Units.whole(now.get("limit"),-1,Delegation.MAX_LIMIT) and valid_told(now.get("told")) and (FIRST.has(now.get("first")) or now.get("first") is String and now.first=="")

static func valid_told(told) -> bool:
	return told is Dictionary and told.keys().all(func(line): return line in LINES) and told.values().all(func(how): return how is String and how in ["alone","ask"]) and told.get(OTHER,"")!="alone"
