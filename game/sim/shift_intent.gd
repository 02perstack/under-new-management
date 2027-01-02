extends RefCounted
## #1589: the intent of a shift. The learner writes one page before they act; the crew then does what stands on it, and nothing for what does
## not. The sentences and the whole page as it was filled in are in the practice journal (`intents`), a row for each run, shift and learner:
## {"by", "run", "shift", "at", "purpose", "result", "amount": as typed, "first", "told": {line: "alone" or "ask"}}.
## The save holds no sentence, only what the crew acts on: state.intent = {"shift", "first", "told", "limit": -1 when no amount was written,
## "from", "until", "given", "seen"}, a window as live_exercise.gd knows it. Trouble in `seen` also has "looks", how often it was there.
## Also there, but not in a page of the first version: "page": the `at` of its row in the journal; "back": what the page changed, so that it
## ends with the shift: {"site", "policy"?: {"was", "set"}, "floor"?, "dock"?: the same with {} or {"holder", "backup", "limit", "spent"}};
## "held": whether those changes are in force; "asked": {material: the last minute the crew wanted to order it and had to ask}.
const Live=preload("res://game/sim/live_exercise.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Units=preload("res://game/sim/units.gd")
const KEY="intent"
const OTHER="other" ## the last line of the page: everything that the crew cannot answer alone
const LINES=["repair","service","buy",OTHER]
const ROLES=["floor","dock"]
const FIRST={"date":"Due date","value":"High value"} ## which order goes first -> the queue rule that does it

static func data(state: Dictionary) -> Dictionary:
	return state.get(KEY,{})

## The crew has the page of this shift and the clock has moved: it stands until the shift ends.
static func fixed(model) -> bool:
	return of_shift(model) and int(model.s.minute)>int(data(model.s).from)

## Whether the page is in force: a shift that is over has given back what the page changed, until a night goes on with it.
static func holds(model) -> bool:
	return of_shift(model) and data(model.s).get("held",true)

static func of_shift(model) -> bool:
	var now: Dictionary=data(model.s)
	return not now.is_empty() and (int(model.s.minute)<=int(now.until) if model.is_sandbox() else int(now.shift)==Delegation.shift(model))

## The number of the page that can be written now. A sandbox has no shifts, so a page there holds for the length of one.
static func number(model) -> int:
	if not model.is_sandbox(): return Delegation.shift(model)
	return int(data(model.s).get("shift",0))+(0 if of_shift(model) else 1)

## Which page of the journal the crew has.
static func set_page(model, at: String) -> void:
	model.s[KEY].page=at

## Gives the page to the crew. `limit` is -1 when no amount was written. "" or why not.
static func give(model, told: Dictionary, limit: int, first: String) -> String:
	if not model.s.has("supply"): return "A crew can follow an intent in a running business."
	if model.shift_ended(): return "Start a shift first."
	if fixed(model): return "The crew has your page already. It holds until the shift ends."
	if limit<-1 or limit>Delegation.MAX_LIMIT: return "Spending limits run from $0 to $100,000 per shift."
	var page: int=number(model)
	var old: Dictionary=data(model.s).get("back",{})
	if data(model.s).get("held",false): swap(model,"set","was") # the last page counts, from how things stood before the first
	var back: Dictionary={"site":model.SiteMarket.current(model.s)}
	for role in ROLES:
		var was: Dictionary=terms(model.s,role)
		lead(model,role,limit,Live.INSTRUCTIONS.keys().any(func(id): return Live.INSTRUCTIONS[id].role==role and told.get(id,"")=="alone"))
		if was.is_empty() and old.has(role) and not terms(model.s,role).is_empty(): model.s[Delegation.KEY].roles[role].spent=int(old[role].set.spent)
		if terms(model.s,role)!=was: back[role]={"was":was,"set":terms(model.s,role)}
	if FIRST.has(first) and model.s.policy!=FIRST[first]:
		back.policy={"was":model.s.policy,"set":FIRST[first]}
		model.set_dispatch_policy(FIRST[first])
	var given: Array=Live.INSTRUCTIONS.keys().filter(func(id): return told.get(id,"")=="alone").map(func(id): return {"kind":"order","id":id,"times":0,"note":""})
	var until: int=int(model.s.minute)+model.SHIFT_LENGTH if model.is_sandbox() else model.shift_limit()
	model.s[KEY]={"shift":page,"first":first,"told":told.duplicate(),"limit":limit,"from":int(model.s.minute),"until":until,"given":given,"seen":{},"page":"","back":back,"held":true,"asked":{}}
	return ""

## Who decides alone needs somebody who may. A lead who is named keeps the job; a written amount becomes the limit, and without that
## line on the page it only lowers one.
static func lead(model, role: String, limit: int, alone: bool) -> void:
	var entry: Dictionary=model.s.get(Delegation.KEY,{}).get("roles",{}).get(role,{})
	if not entry.is_empty():
		if limit<0 or limit==int(entry.limit) or (not alone and limit>int(entry.limit)): return
		Delegation.appoint(model,role,int(entry.holder),int(entry.backup),limit)
		model.s[Delegation.KEY].roles[role].limit=limit # also where the lead has left and only the backup still acts
		return
	if not alone: return
	var fit: Array=range(model.s.workers.size()).filter(func(index): return Delegation.qualified(model,role,index))
	if fit.size()>1: Delegation.appoint(model,role,fit[0],fit[1],maxi(0,limit))

static func terms(floor: Dictionary, role: String) -> Dictionary:
	var entry: Dictionary=floor.get(Delegation.KEY,{}).get("roles",{}).get(role,{})
	return {} if entry.is_empty() else {"holder":int(entry.holder),"backup":int(entry.backup),"limit":int(entry.limit),"spent":int(entry.spent)}

## Takes what the page changed back (from "set" to "was"), or puts it in force again. What somebody changed by hand meanwhile stays, and
## the page lets go of it. True when anything changed.
static func swap(model, from: String, to: String) -> bool:
	var now: Dictionary=data(model.s)
	var back: Dictionary=now.back
	now.held=to=="set"
	var away: bool=back.site!=model.SiteMarket.current(model.s) # the leads stand on the floor where the page was given
	if away and to=="set": return false
	var floor: Dictionary=model.SiteMarket.data(model.s).get("parked",{}).get(back.site,{}).get("floor",{}) if away else model.s
	var moved: bool=false
	if back.has("policy"):
		if model.s.policy==back.policy[from]:
			model.s.policy=back.policy[to]
			moved=true
		else: back.erase("policy")
	for role in ROLES:
		if not back.has(role): continue
		var change: Dictionary=back[role]
		var here: Dictionary=terms(floor,role)
		var same: bool
		if change.was.is_empty(): same=here.is_empty() if change[from].is_empty() else ["holder","backup","limit"].all(func(part): return here.get(part,-1)==int(change.set[part])) and not floor[Delegation.KEY].roles[role].has("successor")
		else: same=here.get("limit",-1)==int(change[from].limit)
		if same and change[to].is_empty():
			change.set=here # what was spent counts again when a night goes on
			floor[Delegation.KEY].roles.erase(role)
		elif same and change[from].is_empty():
			if not [int(change.set.holder),int(change.set.backup)].all(func(index): return Delegation.qualified(model,role,index)): continue
			floor[Delegation.KEY].roles[role]=change.set.merged({"spent_shift":Delegation.shift(model)})
		elif same: floor[Delegation.KEY].roles[role].limit=int(change[to].limit)
		else:
			back.erase(role)
			continue
		moved=true
	if to=="was" and back.has("dock"): # a stock rule that only the page's amount stopped may try again
		for rule in floor.get(Delegation.KEY,{}).get("rules",{}).values(): rule.waiting=false
	return moved

## The shift is over, and its night.
static func end(model) -> void:
	if not data(model.s).get("held",false): return
	data(model.s).asked={}
	if swap(model,"set","was"): model.log_event("The shift is over. What your page changed is as it was before: limits, queue rule and leads.")

## A night belongs to the shift, so the page goes on.
static func resume(model) -> void:
	if of_shift(model) and not data(model.s).get("held",true): swap(model,"was","set")

## "Ask me first" stands on this line: standing rules and the dispatch lead wait too.
static func asks(model, line: String) -> bool:
	return holds(model) and data(model.s).told.get(line,"")=="ask"

## A limit that stands outside the page, no higher than the amount on it.
static func cap(model, limit: int) -> int:
	return mini(limit,int(data(model.s).limit)) if holds(model) and int(data(model.s).limit)>=0 else limit

## The crew would order this material now and may not.
static func ask(model, material: int) -> void:
	var asked: Dictionary=data(model.s).get_or_add("asked",{})
	if int(model.s.minute)-int(asked.get(str(material),-Live.RETRY))>=Live.RETRY: model.log_event("The crew asks you first, as your page says: %s" % ("Order more %s?" % model.MATERIALS[material]))
	asked[str(material)]=int(model.s.minute)

## The materials that the crew wants to order at this minute and waits for a yes.
static func requests(model) -> Array:
	var asked: Dictionary=data(model.s).get("asked",{})
	return asked.keys().filter(func(key): return int(asked[key])==int(model.s.minute) and Delegation.incoming(model,int(key))==0).map(func(key): return int(key))

static func line_for(kind: String) -> String:
	for id in Live.INSTRUCTIONS: if Live.INSTRUCTIONS[id].answers==kind: return id
	return OTHER

static func advance(model) -> void:
	var now: Dictionary=data(model.s)
	if not of_shift(model) or (model.shift_ended() and not model.is_sandbox()): return end(model)
	if not model.is_sandbox(): now.until=maxi(int(now.until),maxi(model.shift_limit(),int(model.s.minute))) # a night makes the shift longer
	if model.shift_ended() or (int(model.s.minute)-int(now.from))%Live.LOOK!=0: return
	Live.look(model,now)
	for seen in now.seen.values():
		if int(seen.last)!=int(model.s.minute): continue
		seen.looks=int(seen.get("looks",0))+1
		if int(seen.looks)==1 and now.told.get(line_for(seen.kind),"")=="ask": model.log_event("The crew asks you first, as your page says: %s" % seen.text)

## What came of the page, the longest trouble first: [{"cause", "line", ...}]. Causes: "done" (told, and it worked), "idle" (told, never needed),
## "refused" (told, but it did not work), "no_amount" (the same, because no amount was written), "used_up" (the limit of the lead was), "ask" (they waited for the learner) and "empty"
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
		if cause=="refused" and str(row.note).contains("would exceed"):
			if not str(row.note).ends_with("spent of %s." % model.dollars(0)): cause="used_up"
			elif int(now.limit)<0: cause="no_amount"
		return {"cause":cause,"line":row.id,"times":int(row.times),"note":row.note,"minutes":now.seen.values().reduce(func(sum,seen): return sum+(int(seen.get("looks",0))*Live.LOOK if seen.kind==Live.INSTRUCTIONS[row.id].answers else 0),0)})
	return rows+told

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var now=state[KEY]
	return now is Dictionary and Live.valid_window(now,state) and now.given.all(func(row): return row.kind=="order") and now.seen.values().all(func(seen): return Units.whole(seen.get("looks",0),0,1000000)) \
		and Units.whole(now.get("shift"),1,2147483647) and Units.whole(now.get("limit"),-1,Delegation.MAX_LIMIT) and valid_told(now.get("told")) and (FIRST.has(now.get("first")) or now.get("first") is String and now.first=="") \
		and now.get("page","") is String and now.get("page","").length()<=40 and now.get("held",false) is bool and now.has("held")==now.has("back") and (not now.has("back") or valid_back(now.back)) \
		and now.get("asked",{}) is Dictionary and now.get("asked",{}).keys().all(func(key): return str(key) in ["0","1","2"]) and now.get("asked",{}).values().all(func(minute): return Units.whole(minute,0,int(state.minute)))

static func valid_back(back) -> bool:
	if not back is Dictionary or not back.get("site") is String: return false
	if back.has("policy") and not (back.policy is Dictionary and ["was","set"].all(func(part): return back.policy.get(part) is String and back.policy[part] in FIRST.values())): return false
	return ROLES.all(func(role): return not back.has(role) or back[role] is Dictionary and valid_terms(back[role].get("set")) and (valid_terms(back[role].get("was")) or back[role].get("was") is Dictionary and back[role].was.is_empty()))

static func valid_terms(entry) -> bool:
	return entry is Dictionary and entry.size()==4 and ["holder","backup"].all(func(part): return Units.whole(entry.get(part),0,100000)) and ["limit","spent"].all(func(part): return Units.whole(entry.get(part),0,Delegation.MAX_LIMIT))

static func valid_told(told) -> bool:
	return told is Dictionary and told.keys().all(func(line): return line in LINES) and told.values().all(func(how): return how is String and how in ["alone","ask"]) and told.get(OTHER,"")!="alone"
