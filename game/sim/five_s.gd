extends RefCounted
## Workplace organisation (#240, ACC-307): Sort, Set in order, Shine, Standardise, Sustain. These English names are
## the common convention; the Japanese origin of the terms is UNVERIFIED here (no source was opened).
## Optional state section s.five_s: absent means the old behaviour, so older saves are unchanged.
## Mechanism: fetching tools and material costs search minutes, added to a routed task's working time
## (production_surface.gd:reserve calls charge()). Per area, per task:
##   search = ceil(unneeded items on the floor / 2) + needed items without a location + drifted locations
##            + MISSING_MIN for each needed item that was red-tagged and not yet returned.
## Drift is the Sustain mechanism: one placed item loses its location every decay_minutes without an audit.
## decay_minutes (default 480, one shift) and every minute cost below are GAME ASSUMPTIONS, not measured science.
## Shine only reads maintenance state (open work orders); it never edits it.
const Units=preload("res://game/sim/units.gd")
const KEY="five_s"
const SORT_MIN=2
const DISPOSE_MIN=1
const RESTORE_MIN=1
const SET_MIN=3
const SHINE_MIN=5
const AUDIT_MIN=10
const MISSING_MIN=15
const DEFAULT_DECAY=480
const MAX_ITEMS=40
const NAMES=["Sort","Set in order","Shine","Standardise","Sustain"]
const STATES=["floor","tagged","disposed"]

## Default bench: three tools in use (uses > 0) and five items nobody has used (uses 0).
static func default_area() -> Dictionary:
	var items: Array=[]
	for row in [["hammer",5],["gauge",3],["jig",2],["old_vice",0],["boxes",0],["rags",0],["scrap_bar",0],["spare_cable",0]]:
		items.append({"id":row[0],"name":str(row[0]).replace("_"," "),"uses":row[1],"state":"floor","placed":false})
	return {"id":"bench","name":"Assembly bench","items":items,"last_audit":0,"audits":0,"shine_at":-1,"shine_orders":0}

static func configure(model, spec) -> String:
	if not spec is Dictionary: return "The 5S block is an object."
	var decay=spec.get("decay_minutes",DEFAULT_DECAY)
	if not Units.whole(decay,60,4800): return "decay_minutes runs from 60 to 4800."
	var area: Dictionary=default_area()
	area.last_audit=int(model.s.minute)
	model.s[KEY]={"areas":[area],"decay_minutes":int(decay),"crew_minutes":0,"tasks":0,"saved":0,"baseline":0}
	model.s[KEY].baseline=search_minutes(model.s,int(model.s.minute))
	return ""

static func needed(item: Dictionary) -> bool:
	return int(item.uses)>0

static func drift(area: Dictionary, now: int, decay: int) -> int:
	return maxi(0,now-int(area.last_audit))/decay

static func area_search(area: Dictionary, now: int, decay: int) -> int:
	var clutter: int=0
	var loose: int=0
	var placed: int=0
	var missing: int=0
	for item in area.items:
		if item.state=="floor" and not needed(item): clutter+=1
		elif item.state=="floor" and needed(item):
			if item.placed: placed+=1
			else: loose+=1
		elif item.state=="tagged" and needed(item): missing+=1
	return (clutter+1)/2+loose+mini(drift(area,now,decay),placed)+MISSING_MIN*missing

static func search_minutes(state: Dictionary, now: int) -> int:
	if not state.has(KEY): return 0
	var total: int=0
	for area in state[KEY].areas: total+=area_search(area,now,int(state[KEY].decay_minutes))
	return total

## The one hook: search minutes for the task being reserved now, with measured evidence recorded. 0 when the section is absent.
static func charge(state: Dictionary) -> int:
	if not state.has(KEY): return 0
	var book: Dictionary=state[KEY]
	var search: int=search_minutes(state,int(state.minute))
	book.tasks=int(book.tasks)+1
	book.saved=int(book.saved)+int(book.baseline)-search
	return search

static func find_item(model, area_id: String, item_id: String) -> Dictionary:
	if not model.s.has(KEY): return {"error":"Workplace organisation is not enabled."}
	for area in model.s[KEY].areas:
		if area.id!=area_id: continue
		for item in area.items:
			if item.id==item_id: return {"area":area,"item":item}
		return {"error":"%s has no item %s." % [area.name,item_id]}
	return {"error":"No area %s." % area_id}

static func spend(model, minutes: int, message: String) -> String:
	model.s[KEY].crew_minutes=int(model.s[KEY].crew_minutes)+minutes
	model.log_event("%s (%d crew minutes)." % [message,minutes])
	return ""

## Sort: red-tag an item for review. It is quarantined, not discarded; tagging something needed leaves its users searching.
static func sort(model, area_id: String, item_id: String) -> String:
	var found: Dictionary=find_item(model,area_id,item_id)
	if found.has("error"): return found.error
	if found.item.state!="floor": return "%s is not on the floor." % found.item.name
	found.item.state="tagged"
	found.item.placed=false
	return spend(model,SORT_MIN,"Red-tagged %s" % found.item.name)

## A tagged item that is still needed cannot be disposed of; it stays tagged until returned.
static func dispose(model, area_id: String, item_id: String) -> String:
	var found: Dictionary=find_item(model,area_id,item_id)
	if found.has("error"): return found.error
	if found.item.state!="tagged": return "Red-tag %s before disposing of it." % found.item.name
	if needed(found.item): return "%s was used %d times: it is still needed, so it is kept. Return it to the floor." % [found.item.name,int(found.item.uses)]
	found.item.state="disposed"
	return spend(model,DISPOSE_MIN,"Disposed of %s" % found.item.name)

static func restore(model, area_id: String, item_id: String) -> String:
	var found: Dictionary=find_item(model,area_id,item_id)
	if found.has("error"): return found.error
	if found.item.state!="tagged": return "%s is not red-tagged." % found.item.name
	found.item.state="floor"
	return spend(model,RESTORE_MIN,"Returned %s to the floor" % found.item.name)

## Set in order: give a needed item a marked location at its point of use.
static func set_in_order(model, area_id: String, item_id: String) -> String:
	var found: Dictionary=find_item(model,area_id,item_id)
	if found.has("error"): return found.error
	if found.item.state!="floor" or not needed(found.item): return "Only a needed item on the floor gets a location."
	if found.item.placed: return "%s already has a location." % found.item.name
	found.item.placed=true
	return spend(model,SET_MIN,"Marked a location for %s" % found.item.name)

## Shine: clean and inspect; records how many maintenance work orders are open (read only).
static func shine(model, area_id: String) -> String:
	if not model.s.has(KEY): return "Workplace organisation is not enabled."
	for area in model.s[KEY].areas:
		if area.id!=area_id: continue
		area.shine_at=int(model.s.minute)
		area.shine_orders=model.s.get("maintenance",{}).get("orders",[]).filter(func(order): return order.state!="closed").size()
		return spend(model,SHINE_MIN,"Cleaned and inspected %s" % area.name)
	return "No area %s." % area_id

## Audit: standardise and sustain. Checks every location against the standard and restores drifted ones.
static func audit(model, area_id: String) -> String:
	if not model.s.has(KEY): return "Workplace organisation is not enabled."
	for area in model.s[KEY].areas:
		if area.id!=area_id: continue
		var lost: int=mini(drift(area,int(model.s.minute),int(model.s[KEY].decay_minutes)),area.items.filter(func(item): return item.state=="floor" and item.placed).size())
		area.last_audit=int(model.s.minute)
		area.audits=int(area.audits)+1
		return spend(model,AUDIT_MIN,"Audited %s: %d drifted locations restored" % [area.name,lost])
	return "No area %s." % area_id

## Process (did they do each practice) is scored apart from outcome (measured minutes).
static func assessment(state: Dictionary) -> Dictionary:
	if not state.has(KEY): return {}
	var book: Dictionary=state[KEY]
	var now: int=int(state.minute)
	var sorted: bool=true
	var placed: bool=true
	var shone: bool=true
	var audited: bool=true
	var current: bool=true
	for area in book.areas:
		for item in area.items:
			if item.state=="floor" and not needed(item): sorted=false
			if item.state=="floor" and needed(item) and not item.placed: placed=false
		shone=shone and int(area.shine_at)>=0
		audited=audited and int(area.audits)>0
		current=current and drift(area,now,int(book.decay_minutes))==0
	var steps: Array=[sorted,placed,shone,audited,audited and current]
	return {"steps":steps,"process":steps.count(true),"search_now":search_minutes(state,now),"search_before":int(book.baseline),
		"saved":int(book.saved),"crew_minutes":int(book.crew_minutes),"net":int(book.saved)-int(book.crew_minutes),"tasks":int(book.tasks),
		"passed":not steps.has(false)}

static func page_lines(state: Dictionary) -> Array[String]:
	var lines: Array[String]=[]
	if not state.has(KEY): return lines
	var book: Dictionary=state[KEY]
	var result: Dictionary=assessment(state)
	lines.append("%s (common convention; origin of the terms UNVERIFIED)" % " · ".join(NAMES) if result.passed else "WORKPLACE ORGANISATION")
	lines.append("Search per task: %d min now, %d min before. Drift: one location per %d min without an audit (game assumption)." % [result.search_now,result.search_before,int(book.decay_minutes)])
	lines.append("Measured over %d tasks: %d search minutes saved, %d crew minutes spent, net %d." % [result.tasks,result.saved,result.crew_minutes,result.net])
	lines.append("Process %d of 5: %s. Outcome is the net above." % [result.process,", ".join(range(5).map(func(i): return "%s %s" % [NAMES[i],"done" if result.steps[i] else "not yet"]))])
	for area in book.areas:
		lines.append("%s · last audit minute %d · audits %d · inspected %s" % [area.name,int(area.last_audit),int(area.audits),"minute %d (%d open maintenance orders)" % [int(area.shine_at),int(area.shine_orders)] if int(area.shine_at)>=0 else "never"])
		for item in area.items:
			lines.append("  %s · used %d times · %s%s" % [item.name,int(item.uses),item.state,", has a location" if item.placed and item.state=="floor" else ""])
	return lines

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var book=state[KEY]
	if not book is Dictionary or book.size()!=6 or not book.get("areas") is Array or book.areas.is_empty() or book.areas.size()>4: return false
	if not Units.whole(book.get("decay_minutes"),60,4800): return false
	for field in ["crew_minutes","tasks","baseline"]:
		if not Units.whole(book.get(field),0,2147483647): return false
	if not Units.whole(book.get("saved"),-2147483647,2147483647): return false
	for area in book.areas:
		if not area is Dictionary or area.size()!=7 or not area.get("id") is String or not area.get("name") is String or not area.get("items") is Array or area.items.size()>MAX_ITEMS: return false
		for field in ["last_audit","audits","shine_orders"]:
			if not Units.whole(area.get(field),0,2147483647): return false
		if not Units.whole(area.get("shine_at"),-1,2147483647) or int(area.last_audit)>int(state.minute): return false
		for item in area.items:
			if not item is Dictionary or item.size()!=5 or not item.get("id") is String or not item.get("name") is String or item.get("state") not in STATES or not item.get("placed") is bool: return false
			if not Units.whole(item.get("uses"),0,1000000): return false
	return true
