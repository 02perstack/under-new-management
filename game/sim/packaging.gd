extends RefCounted
## Packaging and packing stations (MF-017, HF-08, MF-018). Model only; surfaced in 15B.
## `state.packaging` (optional) holds editable container profiles (carton, tote, pallet, skid, crate,
## returnable rack) with inner/outer size, tare, dunnage, consumable supplies, pack quantity, rated
## gross mass and the lifting equipment they need; packing stations with the container kinds they can
## build, a capacity, required and assigned packers and the lifting equipment they have; supply stock;
## and packed loads. A load has a unique id, its contents by order, item, lot and serial, a weight
## breakdown (net + tare + dunnage = gross), its printed label, a hold reason and an event history.
## A label that does not match a load's contents holds only that load; its contents and lots are kept.
## Records are JSON-safe; every check accepts whole floats so saved files validate after a round trip.

const Items=preload("res://game/sim/item_master.gd")
const Units=preload("res://game/sim/units.gd")
const KEY="packaging"
const KINDS=["carton","tote","pallet","skid","crate","rack"]
const LIFTS=["hand","forklift","crane"]
const HAND_LIMIT_KG=23
const FORKLIFT_LIMIT_KG=2500
## Load location/state; packaging writes "packed", load_plan.gd moves it on.
const LOAD_STATES=["packed","staged","loading","loaded","departed","delivered","refused","returned"]
const MAX_PROFILES=32
const MAX_STATIONS=16
const MAX_LOADS=512
const MAX_LINES=16
const MAX_HISTORY=64

static func dims_text(dims: Array) -> String:
	return "%d×%d×%d" % [int(dims[0]),int(dims[1]),int(dims[2])]

static func volume(dims: Array) -> int:
	return int(dims[0])*int(dims[1])*int(dims[2])

static func empty() -> Dictionary:
	return {"profiles":[],"stations":[],"supplies":{},"loads":[],"next_load":1}

static func find(records: Array, id: String) -> Dictionary:
	for record in records:
		if record is Dictionary and record.get("id")==id: return record
	return {}

static func load_record(pk: Dictionary, id: String) -> Dictionary:
	return find(pk.loads,id)

## Lifting equipment a packed gross mass needs, never less than the profile states.
static func required_lift(profile: Dictionary, gross_kg: int) -> String:
	var index: int=LIFTS.find(profile.get("lift","hand"))
	if gross_kg>FORKLIFT_LIMIT_KG: index=maxi(index,2)
	elif gross_kg>HAND_LIMIT_KG: index=maxi(index,1)
	return LIFTS[index]

# ---- profiles (HF-08, MF-017) ----

static func profile_issue(profile) -> String:
	if not profile is Dictionary or not Items.valid_id(profile.get("id")) or not Items.valid_name(profile.get("name")):
		return "Each packaging profile needs an id and a name."
	var label: String=profile.id
	if profile.get("kind") not in KINDS: return "%s kind must be %s." % [label,", ".join(KINDS)]
	if not Items.valid_dims(profile.get("inner_cm")) or not Items.valid_dims(profile.get("outer_cm")):
		return "%s needs inner_cm and outer_cm [length, width, height]." % label
	for axis in 3:
		if profile.inner_cm[axis]>profile.outer_cm[axis]: return "%s inner dimensions must fit inside its outer dimensions." % label
	if not Units.whole(profile.get("tare_kg"),0,Items.MAX_KG) or not Units.whole(profile.get("dunnage_kg",0),0,Items.MAX_KG):
		return "%s needs tare_kg and dunnage_kg." % label
	if not Units.whole(profile.get("max_gross_kg"),1,Items.MAX_KG) or int(profile.max_gross_kg)<=int(profile.tare_kg)+int(profile.get("dunnage_kg",0)):
		return "%s rated gross mass must exceed its tare and dunnage." % label
	if not Units.whole(profile.get("max_pieces"),1,10000): return "%s pack quantity must be 1–10,000 pieces." % label
	if not Units.whole(profile.get("minutes"),1,480): return "%s packing time must be 1–480 minutes." % label
	if profile.get("lift","hand") not in LIFTS: return "%s lift must be %s." % [label,", ".join(LIFTS)]
	if not profile.get("stackable",false) is bool or not profile.get("returnable",false) is bool:
		return "%s stackable and returnable are true or false." % label
	var supplies=profile.get("supplies",{})
	if not supplies is Dictionary or supplies.size()>8: return "%s supplies map up to 8 consumables to a count per load." % label
	for name in supplies:
		if not Items.valid_id(name) or not Units.whole(supplies[name],1,1000): return "%s supplies map up to 8 consumables to a count per load." % label
	return ""

static func normalize_profile(profile: Dictionary) -> Dictionary:
	for field in [["dunnage_kg",0],["lift","hand"],["stackable",false],["returnable",false]]:
		if not profile.has(field[0]): profile[field[0]]=field[1]
	if not profile.has("supplies"): profile.supplies={}
	return profile

## Editing a profile replaces it after the same checks; packed loads keep the profile values they were built with.
static func edit_profile(pk: Dictionary, profile: Dictionary) -> String:
	var candidate: Dictionary=normalize_profile(profile.duplicate(true))
	var issue: String=profile_issue(candidate)
	if not issue.is_empty(): return issue
	for index in pk.profiles.size():
		if pk.profiles[index].id==candidate.id:
			pk.profiles[index]=candidate
			return ""
	if pk.profiles.size()>=MAX_PROFILES: return "Provide at most %d packaging profiles." % MAX_PROFILES
	pk.profiles.append(candidate)
	return ""

## A contents line for `key` (ITEM or ITEM@revision) from the item master's net dimensions and mass.
static func content_line(items: Array, key: String, qty: int, order: String, lots: Array=[], serials: Array=[]) -> Dictionary:
	var parts: PackedStringArray=key.split("@")
	var item: Dictionary=Items.find(items,parts[0])
	if item.is_empty(): return {"error":"Unknown item %s." % parts[0]}
	var number: int=int(parts[1]) if parts.size()>1 else int(item.default_revision)
	var record: Dictionary=Items.revision(item,number)
	if record.is_empty(): return {"error":"%s has no revision %d." % [item.id,number]}
	return {"order":order,"item":"%s@%d" % [item.id,number],"qty":qty,"unit_kg":int(record.mass_kg),
		"dims_cm":record.dims_cm.duplicate(),"lots":lots.duplicate(),"serials":serials.duplicate()}

static func line_issue(line) -> String:
	if not line is Dictionary or not Items.valid_id(line.get("order")) or not Items.valid_id(line.get("item")) \
		or not Units.whole(line.get("qty"),1,10000) or not Units.whole(line.get("unit_kg"),1,Items.MAX_KG) or not Items.valid_dims(line.get("dims_cm")):
		return "Each load line needs an order, an item, a quantity, a unit mass and dimensions."
	var lots=line.get("lots",[])
	var serials=line.get("serials",[])
	if not lots is Array or lots.size()>16 or not lots.all(func(v): return Items.valid_id(v)): return "Load line lots must be lot ids."
	if not serials is Array or not serials.all(func(v): return Items.valid_id(v)): return "Load line serials must be serial numbers."
	if not serials.is_empty() and serials.size()!=int(line.qty): return "%s lists %d serials for %d pieces." % [line.item,serials.size(),int(line.qty)]
	return ""

static func net_kg(lines: Array) -> int:
	var total: int=0
	for line in lines: total+=int(line.qty)*int(line.unit_kg)
	return total

## Empty when the contents fit the profile by size, pack quantity, volume and rated gross mass; otherwise the reason.
static func fit_issue(profile: Dictionary, lines: Array) -> String:
	var pieces: int=0
	var room: int=0
	for line in lines:
		if not Items.fits(line.dims_cm,profile.inner_cm):
			return "%s (%s cm) does not fit inside the %s (%s cm inside)." % [line.item,dims_text(line.dims_cm),profile.name,dims_text(profile.inner_cm)]
		pieces+=int(line.qty)
		room+=int(line.qty)*volume(line.dims_cm)
	if pieces>int(profile.max_pieces): return "The %s holds at most %d pieces; this load has %d." % [profile.name,int(profile.max_pieces),pieces]
	if room>volume(profile.inner_cm): return "%d pieces need more room than the %s holds." % [pieces,profile.name]
	var gross: int=net_kg(lines)+int(profile.tare_kg)+int(profile.get("dunnage_kg",0))
	if gross>int(profile.max_gross_kg): return "The %s is rated to %d kg; this load is %d kg." % [profile.name,int(profile.max_gross_kg),gross]
	return ""

## The first profile (in authored order) that fits, with the reason every earlier profile was rejected.
static func choose(pk: Dictionary, lines: Array) -> Dictionary:
	var rejected: Array=[]
	for profile in pk.profiles:
		var issue: String=fit_issue(profile,lines)
		if issue.is_empty(): return {"profile":profile.id,"rejected":rejected}
		rejected.append({"profile":profile.id,"reason":issue})
	return {"error":"No packaging profile fits this load.","rejected":rejected}

# ---- stations (MF-018) ----

static func station_issue(station, _profile_ids: Array) -> String:
	if not station is Dictionary or not Items.valid_id(station.get("id")) or not Items.valid_name(station.get("name")):
		return "Each packing station needs an id and a name."
	var kinds=station.get("kinds")
	if not kinds is Array or kinds.is_empty() or not kinds.all(func(k): return k in KINDS): return "%s must list the container kinds it can pack." % station.id
	if not Units.whole(station.get("capacity"),1,32): return "%s capacity must be 1–32 loads." % station.id
	if not Units.whole(station.get("staff_required"),1,8) or not Units.whole(station.get("staff",0),0,8): return "%s needs 1–8 required packers and 0–8 assigned." % station.id
	if station.get("lift","hand") not in LIFTS: return "%s lift must be %s." % [station.id,", ".join(LIFTS)]
	if not station.get("verifies_labels",true) is bool: return "%s verifies_labels is true or false." % station.id
	return ""

## Loads built at a station and still waiting there because they have not moved to staging.
static func occupancy(pk: Dictionary, station_id: String) -> int:
	return pk.loads.filter(func(unit_load): return unit_load.station==station_id and unit_load.state=="packed").size()

static func log_event(unit_load: Dictionary, minute: int, event: String, note: String="") -> void:
	if unit_load.history.size()>=MAX_HISTORY: unit_load.history.pop_front()
	unit_load.history.append({"minute":minute,"event":event,"note":note})

static func label_for(lines: Array) -> String:
	var orders: Array=[]
	for line in lines:
		if line.order not in orders: orders.append(line.order)
	orders.sort()
	return ",".join(orders)

## Build one load at a station. Returns {"load": record} or {"error": reason}; nothing changes on error.
## Blocks on capability, missing packers, a station full of loads waiting for staging, a packaging or
## supply shortage, a misfit, and lifting equipment the station does not have.
static func pack(pk: Dictionary, station_id: String, profile_id: String, lines: Array, minute: int) -> Dictionary:
	var station: Dictionary=find(pk.stations,station_id)
	var profile: Dictionary=find(pk.profiles,profile_id)
	if station.is_empty(): return {"error":"Unknown packing station %s." % station_id}
	if profile.is_empty(): return {"error":"Unknown packaging profile %s." % profile_id}
	if profile.kind not in station.kinds: return {"error":"%s cannot pack a %s." % [station.name,profile.kind]}
	if int(station.get("staff",0))<int(station.staff_required):
		return {"error":"%s needs %d packers; %d assigned." % [station.name,int(station.staff_required),int(station.get("staff",0))]}
	if occupancy(pk,station_id)>=int(station.capacity):
		return {"error":"%s is full: %d loads are waiting to move to staging." % [station.name,occupancy(pk,station_id)]}
	if lines.is_empty() or lines.size()>MAX_LINES: return {"error":"A load lists 1–%d lines." % MAX_LINES}
	for line in lines:
		var issue: String=line_issue(line)
		if not issue.is_empty(): return {"error":issue}
	for name in profile.supplies:
		var have: int=int(pk.supplies.get(name,0))
		if have<int(profile.supplies[name]):
			return {"error":"Packaging shortage: %s needs %d %s, %d on hand." % [profile.name,int(profile.supplies[name]),name,have]}
	var fit: String=fit_issue(profile,lines)
	if not fit.is_empty(): return {"error":fit}
	var net: int=net_kg(lines)
	var gross: int=net+int(profile.tare_kg)+int(profile.dunnage_kg)
	var lift: String=required_lift(profile,gross)
	if LIFTS.find(lift)>LIFTS.find(station.get("lift","hand")):
		return {"error":"This %s weighs %d kg and needs a %s; %s has %s only." % [profile.name,gross,lift,station.name,station.get("lift","hand")]}
	if pk.loads.size()>=MAX_LOADS: return {"error":"The load list is full."}
	for name in profile.supplies: pk.supplies[name]=int(pk.supplies[name])-int(profile.supplies[name])
	var label: String=label_for(lines)
	var unit_load: Dictionary={"id":"LD-%04d" % int(pk.next_load),"profile":profile.id,"kind":profile.kind,"station":station.id,
		"contents":lines.duplicate(true),"outer_cm":profile.outer_cm.duplicate(),"net_kg":net,"tare_kg":int(profile.tare_kg),
		"dunnage_kg":int(profile.dunnage_kg),"gross_kg":gross,"lift":lift,"stackable":profile.stackable,"label":label,"printed_label":label,
		"hold":"","state":"packed","packed_at":minute,"ready_at":minute+int(profile.minutes),"relabels":0,"repacks":0,"history":[]}
	log_event(unit_load,minute,"packed","%s at %s" % [profile.name,station.name])
	pk.next_load=int(pk.next_load)+1
	pk.loads.append(unit_load)
	return {"load":unit_load}

## The label as printed differs from the contents (a mislabel scenario).
static func misprint(pk: Dictionary, load_id: String, printed: String) -> String:
	var unit_load: Dictionary=load_record(pk,load_id)
	if unit_load.is_empty(): return "Unknown load %s." % load_id
	unit_load.printed_label=printed
	return ""

## Scan a load's label against its contents. A mismatch holds only that load; contents and lots stay.
static func verify_label(pk: Dictionary, load_id: String, minute: int) -> String:
	var unit_load: Dictionary=load_record(pk,load_id)
	if unit_load.is_empty(): return "Unknown load %s." % load_id
	if unit_load.printed_label==unit_load.label:
		log_event(unit_load,minute,"label verified")
		return ""
	unit_load.hold="label"
	var issue: String="Load %s held: its label reads %s; its contents are for %s." % [unit_load.id,unit_load.printed_label,unit_load.label]
	log_event(unit_load,minute,"held",issue)
	return issue

static func relabel(pk: Dictionary, load_id: String, minute: int) -> String:
	var unit_load: Dictionary=load_record(pk,load_id)
	if unit_load.is_empty(): return "Unknown load %s." % load_id
	unit_load.printed_label=unit_load.label
	unit_load.relabels=int(unit_load.relabels)+1
	if unit_load.hold=="label": unit_load.hold=""
	log_event(unit_load,minute,"relabelled")
	return ""

## Move the same contents (lots and serials kept) into another profile.
static func repack(pk: Dictionary, load_id: String, profile_id: String, minute: int) -> String:
	var unit_load: Dictionary=load_record(pk,load_id)
	var profile: Dictionary=find(pk.profiles,profile_id)
	if unit_load.is_empty(): return "Unknown load %s." % load_id
	if profile.is_empty(): return "Unknown packaging profile %s." % profile_id
	if unit_load.state not in ["packed","staged"]: return "Load %s can be repacked only at packing or staging." % unit_load.id
	for name in profile.supplies:
		if int(pk.supplies.get(name,0))<int(profile.supplies[name]):
			return "Packaging shortage: %s needs %d %s, %d on hand." % [profile.name,int(profile.supplies[name]),name,int(pk.supplies.get(name,0))]
	var fit: String=fit_issue(profile,unit_load.contents)
	if not fit.is_empty(): return fit
	# The same station limits pack() applies: what it can build and what it can lift.
	var station: Dictionary=find(pk.stations,unit_load.station)
	if profile.kind not in station.kinds: return "%s cannot pack a %s." % [station.name,profile.kind]
	var gross: int=int(unit_load.net_kg)+int(profile.tare_kg)+int(profile.dunnage_kg)
	var lift: String=required_lift(profile,gross)
	if LIFTS.find(lift)>LIFTS.find(station.get("lift","hand")):
		return "This %s weighs %d kg and needs a %s; %s has %s only." % [profile.name,gross,lift,station.name,station.get("lift","hand")]
	for name in profile.supplies: pk.supplies[name]=int(pk.supplies[name])-int(profile.supplies[name])
	unit_load.profile=profile.id
	unit_load.kind=profile.kind
	unit_load.outer_cm=profile.outer_cm.duplicate()
	unit_load.tare_kg=int(profile.tare_kg)
	unit_load.dunnage_kg=int(profile.dunnage_kg)
	unit_load.gross_kg=gross
	unit_load.lift=lift
	unit_load.stackable=profile.stackable
	unit_load.repacks=int(unit_load.repacks)+1
	if unit_load.hold=="damaged packaging": unit_load.hold=""
	log_event(unit_load,minute,"repacked",profile.name)
	return ""

static func orders_of(unit_load: Dictionary) -> Array:
	return Array(unit_load.label.split(",")) if not unit_load.label.is_empty() else []

## What is inside a load, why it weighs what it does, where it is and which orders it serves.
static func describe(unit_load: Dictionary) -> Array:
	var lines: Array=["Load %s: %s, %s." % [unit_load.id,unit_load.profile,unit_load.state]]
	for line in unit_load.contents:
		var tracking: String=""
		if not line.serials.is_empty(): tracking=" serials %s" % ", ".join(line.serials)
		elif not line.lots.is_empty(): tracking=" lots %s" % ", ".join(line.lots)
		lines.append("%d × %s for order %s%s." % [int(line.qty),line.item,line.order,tracking])
	lines.append("Weight %d kg = %d kg parts + %d kg tare + %d kg dunnage." % [int(unit_load.gross_kg),int(unit_load.net_kg),int(unit_load.tare_kg),int(unit_load.dunnage_kg)])
	lines.append("Serves orders %s." % unit_load.label.replace(",",", "))
	if not unit_load.hold.is_empty(): lines.append("On hold: %s." % unit_load.hold)
	return lines

# ---- state ----

static func load_issue(unit_load, pk: Dictionary, seen: Dictionary, serials: Dictionary) -> String:
	if not unit_load is Dictionary or not unit_load.get("id") is String or not unit_load.id.begins_with("LD-") or seen.has(unit_load.id): return "Each load needs a unique id."
	seen[unit_load.id]=true
	for field in ["profile","kind","station","label","printed_label","hold","state","lift"]:
		if not unit_load.get(field) is String: return "Load %s is missing %s." % [unit_load.id,field]
	if unit_load.kind not in KINDS or unit_load.state not in LOAD_STATES or unit_load.lift not in LIFTS: return "Load %s has an unknown kind, state or lift." % unit_load.id
	if find(pk.stations,unit_load.station).is_empty(): return "Load %s names an unknown station." % unit_load.id
	if not Items.valid_dims(unit_load.get("outer_cm")) or not unit_load.get("stackable") is bool: return "Load %s needs outer_cm." % unit_load.id
	var contents=unit_load.get("contents")
	if not contents is Array or contents.is_empty() or contents.size()>MAX_LINES: return "Load %s needs 1–%d lines." % [unit_load.id,MAX_LINES]
	for line in contents:
		var issue: String=line_issue(line)
		if not issue.is_empty(): return issue
		for serial in line.get("serials",[]):
			if serials.has(serial): return "Serial %s is in two loads." % serial
			serials[serial]=true
	for field in ["net_kg","tare_kg","dunnage_kg","gross_kg","packed_at","ready_at","relabels","repacks"]:
		if not Units.whole(unit_load.get(field),0,2147483647): return "Load %s %s must be a whole number." % [unit_load.id,field]
	if int(unit_load.net_kg)!=net_kg(contents) or int(unit_load.gross_kg)!=int(unit_load.net_kg)+int(unit_load.tare_kg)+int(unit_load.dunnage_kg):
		return "Load %s weights do not add up." % unit_load.id
	if unit_load.label!=label_for(contents): return "Load %s label does not match its contents." % unit_load.id
	var history=unit_load.get("history")
	if not history is Array or history.size()>MAX_HISTORY: return "Load %s history is invalid." % unit_load.id
	for entry in history:
		if not entry is Dictionary or not Units.whole(entry.get("minute"),0,2147483647) or not entry.get("event") is String or not entry.get("note","") is String:
			return "Load %s history is invalid." % unit_load.id
	return ""

static func state_issue(pk) -> String:
	if not pk is Dictionary: return "Packaging must be an object."
	for field in ["profiles","stations","loads"]:
		if not pk.get(field) is Array: return "Packaging needs %s." % field
	if pk.profiles.size()>MAX_PROFILES or pk.stations.size()>MAX_STATIONS or pk.loads.size()>MAX_LOADS: return "Packaging lists too many records."
	var ids: Array=[]
	for profile in pk.profiles:
		var issue: String=profile_issue(profile)
		if not issue.is_empty(): return issue
		if profile.id in ids: return "Packaging profile %s is listed twice." % profile.id
		ids.append(profile.id)
	var station_ids: Array=[]
	for station in pk.stations:
		var issue: String=station_issue(station,ids)
		if not issue.is_empty(): return issue
		if station.id in station_ids: return "Packing station %s is listed twice." % station.id
		station_ids.append(station.id)
	var supplies=pk.get("supplies")
	if not supplies is Dictionary or supplies.size()>32: return "Packaging supplies map a consumable to a count on hand."
	for name in supplies:
		if not Items.valid_id(name) or not Units.whole(supplies[name],0,1000000): return "Packaging supplies map a consumable to a count on hand."
	if not Units.whole(pk.get("next_load"),1,1000000): return "Packaging needs next_load."
	var seen: Dictionary={}
	var serials: Dictionary={}
	for unit_load in pk.loads:
		var issue: String=load_issue(unit_load,pk,seen,serials)
		if not issue.is_empty(): return issue
		if int(unit_load.id.substr(3))>=int(pk.next_load): return "Load %s is newer than next_load." % unit_load.id
	return ""

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.has(KEY): return true
	return state_issue(state[KEY]).is_empty()

## Scenario key `packaging`: profiles, stations and supplies (no packed loads).
static func configure(model, data) -> String:
	if not data is Dictionary: return "Packaging must be an object."
	for key in data:
		if key not in ["profiles","stations","supplies"]: return "Packaging contains profiles, stations and supplies."
	var pk: Dictionary=empty()
	var profiles=data.get("profiles",[])
	var stations=data.get("stations",[])
	if not profiles is Array or not stations is Array: return "Packaging profiles and stations are lists."
	for profile in profiles:
		if not profile is Dictionary: return "Each packaging profile needs an id and a name."
		pk.profiles.append(profile.duplicate(true))
	for station in stations:
		if not station is Dictionary: return "Each packing station needs an id and a name."
		pk.stations.append(station.duplicate(true))
	pk.supplies=data.get("supplies",{}).duplicate(true) if data.get("supplies",{}) is Dictionary else data.get("supplies")
	migrate({KEY:pk}) # record defaults
	var issue: String=state_issue(pk)
	if not issue.is_empty(): return "Packaging: "+issue
	model.s[KEY]=pk
	return ""

## Build 15A (ACC-229): save migration. Packaging written before a field existed gains the defaults
## that configure() and normalize_profile() give new records (profile dunnage, lift, stackable,
## returnable and supplies; station staff, lift and label verification; the load counter, supply
## stock and load list). Idempotent; saves without packaging are unchanged.
static func migrate(state) -> void:
	if not state is Dictionary or not state.get(KEY) is Dictionary: return
	var pk: Dictionary=state[KEY]
	var defaults: Dictionary=empty()
	var counter_missing: bool=not pk.has("next_load")
	for key in defaults:
		if not pk.has(key): pk[key]=defaults[key].duplicate() if defaults[key] is Array or defaults[key] is Dictionary else defaults[key]
	for profile in pk.profiles if pk.profiles is Array else []:
		if profile is Dictionary: normalize_profile(profile)
	for station in pk.stations if pk.stations is Array else []:
		if not station is Dictionary: continue
		if not station.has("staff"): station.staff=station.get("staff_required",1)
		if not station.has("lift"): station.lift="hand"
		if not station.has("verifies_labels"): station.verifies_labels=true
	# A missing counter starts after the newest saved load; a saved counter is never rewritten.
	if counter_missing and pk.loads is Array:
		var highest: int=0
		for unit_load in pk.loads:
			if unit_load is Dictionary and unit_load.get("id") is String and unit_load.id.begins_with("LD-"): highest=maxi(highest,unit_load.id.substr(3).to_int())
		pk.next_load=highest+1
