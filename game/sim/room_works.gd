extends RefCounted
## #290 #291 #292: building works on a placed room while the factory runs. A resize, a renovation to another
## room type and a demolition each have a quote (cost, refund, minutes, what is in the way), start as a timed
## project on `s.room_works`, and finish by the minute count, so saves, Ghost copies and replays agree.
##   resize    the walls stay put and work carries on until the project finishes; equipment and stock in the
##             tiles the new walls would take block it. Growth is paid up front; a smaller room is credited
##             REFUND_PERCENT of the price drop when it finishes.
##   renovate  the room is closed (`closed` on the site room: no work routed in, no ability, no breaks) for the
##             minutes; it comes back as the new type. Equipment that does not fit the new use is flagged.
##   demolish  the room is closed; machines, stock, placed items and crew must be moved out first; the usual
##             resale credit lands when it finishes and the floor is open again.
## Money moves through model.spend so the books stay balanced. A project that cannot finish (the floor changed
## under it) is cancelled with its cost returned and an event, never dropped silently. Undo (Ctrl+Z) in the
## same minute takes a started project back through the shared site history.

const Placement=preload("res://game/sim/site_placement.gd")
const PlannerRooms=preload("res://game/sim/planner_rooms.gd")
const RoomAbilities=preload("res://game/sim/room_abilities.gd")
const Units=preload("res://game/sim/units.gd")
const L=preload("res://game/ui/localization.gd")

const KEY="room_works"
const KINDS=["resize","renovate","demolish"]
## How a sentence names the work.
const NAMES={"resize":"resize","renovate":"renovation","demolish":"demolition"}
const RENOVATION_PERCENT=50
const BASE_MINUTES={"resize":20,"renovate":30,"demolish":20}
const MINUTES_PER_TILE=10
## #1943: what is done in each third of the minutes, and how high a new wall stands then.
const STAGES={"resize":["marking out the new walls","raising the new walls","finishing the new walls"],
	"renovate":["clearing the room","fitting out the room","finishing the room"],
	"demolish":["clearing out","taking the walls down","sweeping up"]}
const RISE=[0.0,0.5,1.0]


static func works(state: Dictionary) -> Array:
	var list=state.get(KEY,[])
	return list if list is Array else []


## The running project of a placed room item, or {}.
static func active(state: Dictionary, uid: int) -> Dictionary:
	for work in works(state):
		if int(work.uid)==uid: return work
	return {}


static func stage(work: Dictionary, minute: int) -> int:
	return clampi((minute-int(work.start))*STAGES.size()/maxi(1,int(work.finish)-int(work.start)),0,2)


## How high the walls of a room stand, from 0 to 1, by its name, where that is not their full height. What the
## floor adds as meta ("rising", "still_works", building_show.gd) is never part of a save.
static func rising(model) -> Dictionary:
	var found: Dictionary=model.get_meta("rising",{}).duplicate()
	if model.get_meta("still_works",false): return found
	for work in works(model.s):
		if work.kind=="demolish": found[str(work.room)]=RISE[2-stage(work,int(model.s.minute))]
	return found


## The rooms that are being resized as they will be: [room, height of the new walls].
static func planned(model) -> Array:
	var found: Array=[]
	for work in works(model.s):
		if work.kind!="resize": continue
		var room: Dictionary=room_of(model.s,room_item(model.s,int(work.uid)))
		if not room.is_empty(): found.append([room.merged({"bounds":work.to},true),0.0 if model.get_meta("still_works",false) else RISE[stage(work,int(model.s.minute))]])
	return found


## For the layers that draw the walls only when they changed.
static func picture(model) -> Array: return [rising(model),planned(model).map(func(row): return [row[0].bounds,row[1]])]


static func room_of(state: Dictionary, item: Dictionary) -> Dictionary:
	for room in state.get("site",{}).get("rooms",[]):
		if room is Dictionary and str(room.get("name",""))==str(item.get("link","")): return room
	return {}


static func room_item(state: Dictionary, uid: int) -> Dictionary:
	var index: int=Placement.find(state,uid)
	if index<0: return {}
	var item: Dictionary=state.site_items[index]
	return item if str(item.effect)=="room" else {}


static func rect_of(bounds: Array) -> Rect2i:
	return Rect2i(int(bounds[0]),int(bounds[1]),int(bounds[2]),int(bounds[3]))


static func minutes(kind: String, tiles: int) -> int:
	return BASE_MINUTES[kind]+MINUTES_PER_TILE*tiles


## What stands in `rect`: {machines, crew, stock, items} as display names.
static func contents(model, rect: Rect2i, tiles: Array=[]) -> Dictionary:
	var inside:=func(cell: Vector2i): return rect.has_point(cell) if tiles.is_empty() else cell in tiles
	var found: Dictionary={"machines":[],"crew":[],"stock":[],"items":[]}
	for station in model.s.stations:
		if model.station_cells(station).any(func(cell): return inside.call(cell)): found.machines.append(model.station_name(station))
	for worker in model.s.workers:
		if not worker.has("departed") and inside.call(model.cell_vec(worker.cell)): found.crew.append(str(worker.name))
	var locations: Array=model.s.get("supply",{}).get("warehouse",{}).get("locations",[])
	for index in locations.size():
		if inside.call(model.cell_vec(locations[index].cell)) and model.warehouse_load(index)>0: found.stock.append(str(locations[index].name))
	for item in Placement.items(model.s):
		if Placement.layer(str(item.id))=="zone": continue
		if Placement.item_cells(item).any(func(cell): return inside.call(cell)) and not found.stock.has(str(item.get("link",""))):
			found.items.append(Placement.label(item))
	return found


static func names(found: Dictionary, parts: Array) -> Array:
	var list: Array=[]
	for part in parts: list.append_array(found[part])
	return list


## Equipment standing in a room whose use is not work (break room, office): flagged, not blocked.
static func misfits(model) -> Array[String]:
	var flags: Array[String]=[]
	for room in model.s.get("site",{}).get("rooms",[]):
		if not room is Dictionary or room.get("purpose","work")=="work": continue
		var found: Dictionary=contents(model,rect_of(room.bounds),PlannerRooms.cells(room))
		for name in names(found,["machines","stock","items"]): flags.append(L.f("%s does not fit %s.",[name,L.site_name(str(room.name))]))
	return flags


static func purpose_of(id: String) -> String:
	return str(Placement.ROOM_PURPOSE.get(id,"work"))


## Room types a room can be renovated into (every other catalogue room).
static func renovation_types(item: Dictionary) -> Array[String]:
	var types: Array[String]=[]
	for id in Placement.SPECS:
		if Placement.layer(id)=="zone" and Placement.placeable(id) and id!=str(item.id): types.append(id)
	types.sort()
	return types


## Quote for works on a room. kind: resize (arg = new [x,y,w,h]), renovate (arg = new type id), demolish.
## Returns {"ok","error","blockers":[names],"cost","credit","minutes","summary"}; ok is false when it cannot start.
static func quote(model, uid: int, kind: String, arg=null) -> Dictionary:
	var result: Dictionary={"ok":false,"error":"","blockers":[],"cost":0,"credit":0,"minutes":0,"summary":""}
	var item: Dictionary=room_item(model.s,uid)
	if item.is_empty():
		result.error=L.t("Select a placed room first.")
		return result
	var room: Dictionary=room_of(model.s,item)
	if room.is_empty() or kind not in KINDS:
		result.error=L.t("Select a placed room first.")
		return result
	if kind=="resize" and room.has("tiles"):
		result.error=L.t("A painted room keeps its shape. Dismantle it and paint it again.")
		return result
	if model.shift_ended():
		result.error=L.t("Start a new shift to change the layout.")
		return result
	if not active(model.s,uid).is_empty():
		result.error=L.t("This room already has works under way.")
		return result
	var old: Rect2i=rect_of(room.bounds)
	var id: String=str(item.id)
	match kind:
		"resize":
			if not arg is Array or arg.size()!=4:
				result.error=L.t("Choose the new walls first.")
				return result
			var target: Rect2i=rect_of(arg)
			if target==old:
				result.error=L.t("Move a wall to change the size.")
				return result
			var error: String=Placement.check(model,id,target.position,0,target.size,uid)
			if error.is_empty():
				if PlannerRooms.parse(Placement.site_with_room(model,str(room.name),id,target)).has("error"): error=L.t("That room does not fit the site plan.")
			if not error.is_empty():
				result.error=error
				return result
			var cut: Dictionary=cut_by(model,old,target)
			result.blockers=names(cut,["machines","stock","items"])+crossed(model,old,target)
			var delta: int=Placement.price(id,target.size)-Placement.price(id,old.size)
			result.delta=delta
			if target.size.x*target.size.y>old.size.x*old.size.y or delta==0: result.cost=maxi(Placement.MOVE_COST,delta)
			else: result.credit=Placement.refund({"cost":-delta})
			result.minutes=minutes(kind,absi(target.size.x*target.size.y-old.size.x*old.size.y)+1)
		"renovate":
			if not arg is String or arg not in renovation_types(item):
				result.error=L.t("Choose a room type to renovate into.")
				return result
			result.cost=maxi(150,roundi(float(Placement.price(str(arg),old.size))*RENOVATION_PERCENT/100.0/50.0)*50)
			result.minutes=minutes(kind,old.size.x*old.size.y)
			var busy: Array=[]
			for station in model.s.stations:
				if int(station.busy)>=0 and model.station_cells(station).any(func(cell): return old.has_point(cell)): busy.append(L.f("%s is still working.",L.dynamic(model.station_name(station))))
			result.blockers=busy
		"demolish":
			var found: Dictionary=contents(model,old)
			result.blockers=names(found,["machines","crew","stock","items"])
			if result.blockers.is_empty():
				result.error=Placement.sealed_by(model,Placement.site_without(model,str(room.name)))
				if not result.error.is_empty(): return result
			result.credit=Placement.refund(item)
			result.minutes=minutes(kind,old.size.x*old.size.y)
	if model.s.cash<int(result.cost): result.error=L.t("Insufficient cash for this change. Wait for customer payments or choose a cheaper option.")
	elif not result.blockers.is_empty():
		result.error=L.f("Move these out first: %s.",", ".join(PackedStringArray(result.blockers)))
	result.ok=result.error.is_empty()
	result.summary=_summary(kind,result)
	return result


static func _summary(kind: String, quote: Dictionary) -> String:
	var parts: Array=[L.f("Takes %d minutes",quote.minutes)]
	if int(quote.cost)>0: parts.append(L.f("costs %s",L.money(quote.cost)))
	if int(quote.credit)>0: parts.append(L.f("refunds %s",L.money(quote.credit)))
	parts.append(L.t("work in the room goes on meanwhile") if kind=="resize" else L.t("the room is closed meanwhile"))
	return ", ".join(PackedStringArray(parts))+"."


## Equipment, stock and items in the tiles of `old` that `target` no longer covers.
static func cut_by(model, old: Rect2i, target: Rect2i) -> Dictionary:
	var gone: Array=[]
	for y in range(old.position.y,old.end.y):
		for x in range(old.position.x,old.end.x):
			if not target.has_point(Vector2i(x,y)): gone.append(Vector2i(x,y))
	var found: Dictionary=contents(model,old)
	return {"machines":found.machines.filter(func(name): return _inside(model,gone,str(name))),
		"stock":found.stock.filter(func(name): return _location_in(model,gone,str(name))),
		"items":found.items.filter(func(name): return _item_in(model,gone,str(name))),"crew":[]}


## #1936: what a pulled wall would run through: machines and placed items, each with the tile people use in front of it.
## What the walls of `old` already cut, and what cut_by() names, is left out.
static func crossed(model, old: Rect2i, target: Rect2i) -> Array:
	var things: Array=[]
	for index in model.s.stations.size():
		things.append([model.station_name(model.s.stations[index]),model.station_cells(model.s.stations[index])+[model.service_cell(index)]])
	for item in Placement.items(model.s):
		if Placement.layer(str(item.id))!="object": continue
		things.append([Placement.label(item),Placement.item_cells(item)+[Placement.access_tile(model.cell_vec(item.cell),Vector2i(int(item.size[0]),int(item.size[1])),int(item.rotation))]])
	return things.filter(func(thing):
		var body: Array=thing[1].slice(0,-1)
		if body.any(func(cell): return old.has_point(cell) and not target.has_point(cell)): return false
		return [old,target].map(func(rect): return thing[1].any(func(cell): return rect.has_point(cell)) and not thing[1].all(func(cell): return rect.has_point(cell)))==[false,true]
	).map(func(thing): return str(thing[0]))


static func _inside(model, tiles: Array, station_name: String) -> bool:
	for station in model.s.stations:
		if model.station_name(station)==station_name: return model.station_cells(station).any(func(cell): return tiles.has(cell))
	return false


static func _location_in(model, tiles: Array, location_name: String) -> bool:
	for location in model.s.get("supply",{}).get("warehouse",{}).get("locations",[]):
		if str(location.name)==location_name: return tiles.has(model.cell_vec(location.cell))
	return false


static func _item_in(model, tiles: Array, label: String) -> bool:
	for item in Placement.items(model.s):
		if Placement.label(item)==label and Placement.item_cells(item).any(func(cell): return tiles.has(cell)): return true
	return false


## Starts works. Returns a player message; succeeded(model) tells whether the project began.
static func start(model, uid: int, kind: String, arg=null) -> String:
	model.set_meta("room_works_done",false)
	var offer: Dictionary=quote(model,uid,kind,arg)
	if not offer.ok: return str(offer.error)
	var item: Dictionary=room_item(model.s,uid)
	var room: Dictionary=room_of(model.s,item)
	var before: Dictionary=Placement.snapshot(model.s)
	var work: Dictionary={"uid":uid,"room":str(room.name),"kind":kind,"start":int(model.s.minute),"finish":int(model.s.minute)+int(offer.minutes),
		"cost":int(offer.cost),"credit":int(offer.credit)}
	if kind=="resize":
		var target: Rect2i=rect_of(arg)
		work.to=[target.position.x,target.position.y,target.size.x,target.size.y]
		work.delta=int(offer.delta)
	elif kind=="renovate": work.type=str(arg)
	if kind!="resize": room.closed=true
	if not model.s.get(KEY) is Array: model.s[KEY]=[]
	model.s[KEY].append(work)
	model.spend(int(work.cost),"site_items")
	if model.s.get("friday",false): model.s.interventions+=int(work.cost)
	model.replan_travel()
	Placement.record(model,before,int(work.cost),NAMES[kind]+" "+str(room.name))
	model.log_event("Started %s of %s: ready in %d minutes ($%d)." % [NAMES[kind],room.name,int(offer.minutes),int(work.cost)])
	model.set_meta("room_works_done",true)
	return L.f("Started %s of %s. Ready at minute %d.",[L.t(NAMES[kind]),L.site_name(str(room.name)),int(work.finish)])


static func succeeded(model) -> bool:
	return bool(model.get_meta("room_works_done",false))


## Per-minute step (registered in Simulation.systems): finishes every project whose time is up.
static func advance(model) -> void:
	for work in works(model.s).duplicate():
		if int(model.s.minute)>=int(work.finish): finish(model,work)
	if works(model.s).is_empty() and model.s.has(KEY): model.s.erase(KEY)


static func finish(model, work: Dictionary) -> void:
	var item: Dictionary=room_item(model.s,int(work.uid))
	var room: Dictionary=room_of(model.s,item)
	model.s[KEY].erase(work)
	if item.is_empty() or room.is_empty(): return
	room.erase("closed")
	var failure: String=_complete(model,work,item,room)
	if failure.is_empty(): return
	model.spend(-int(work.cost),"site_items")
	if model.s.get("friday",false): model.s.interventions-=int(work.cost)
	var notice: String="%s of %s was cancelled: %s Cost returned ($%d)." % [NAMES[work.kind].capitalize(),work.room,failure,int(work.cost)]
	model.log_event(notice)
	model.set_meta("works_cancelled",model.get_meta("works_cancelled",[])+[[int(work.uid),notice,int(model.s.minute)]]) # for who runs the clock on to this minute


static func _complete(model, work: Dictionary, item: Dictionary, room: Dictionary) -> String:
	var name: String=str(room.name)
	match str(work.kind):
		"resize":
			var target: Rect2i=rect_of(work.to)
			var error: String=Placement.check(model,str(item.id),target.position,0,target.size,int(work.uid))
			if error.is_empty():
				var cut: Array=names(cut_by(model,rect_of(room.bounds),target),["machines","stock","items"])+crossed(model,rect_of(room.bounds),target)
				if not cut.is_empty(): error=L.f("%s is in the way.",", ".join(PackedStringArray(cut)))
			if error.is_empty():
				var old: Dictionary=room.duplicate(true)
				PlannerRooms.carry_openings(room,target,model.s.site)
				room.bounds=work.to.duplicate()
				if PlannerRooms.parse(model.s.site).has("error"):
					room.clear()
					room.merge(old)
					error=L.t("That room does not fit the site plan.")
			if not error.is_empty(): return error
			item.cell=[int(work.to[0]),int(work.to[1])]
			item.size=[int(work.to[2]),int(work.to[3])]
			item.cost=maxi(1,int(item.cost)+int(work.delta))
			_credit(model,int(work.credit))
			model.log_event("%s now measures %d × %d tiles.%s" % [name,int(work.to[2]),int(work.to[3]),_credit_text(work)])
		"renovate":
			var kind: String=str(work.type)
			var others: Array=model.s.site.rooms.filter(func(r): return r!=room).map(func(r): return r.name)
			var type_name: String=str(Placement.row(kind).name)
			room.name=Placement.unique_name(others,type_name)
			room.kind=kind
			room.purpose=purpose_of(kind)
			if room.purpose=="break": room.access="qualified"
			item.id=kind
			item.link=room.name
			item.cost=int(item.cost)+int(work.cost)
			model.log_event("%s is now %s and open again." % [name,room.name])
			for flag in misfits(model): model.log_event(flag)
		"demolish":
			var message: String=Placement.dismantle(model,int(work.uid),true)
			if not Placement.succeeded(model): return message
			model.log_event("%s was demolished; the floor is open again." % name)
	model.replan_travel()
	return ""


static func _credit(model, credit: int) -> void:
	if credit<=0: return
	model.spend(-credit,"site_items")
	if model.s.get("friday",false): model.s.interventions-=credit


static func _credit_text(work: Dictionary) -> String:
	return " Resale credit: $%d." % int(work.credit) if int(work.credit)>0 else ""


## Save rule: every project names a placed room, sits within its minutes, and a room is closed only by
## a renovation or demolition under way.
static func valid_state(state: Dictionary) -> bool:
	var closed: Dictionary={}
	for room in state.get("site",{}).get("rooms",[]):
		if room is Dictionary and room.get("closed",false): closed[str(room.get("name",""))]=true
	if not state.has(KEY): return closed.is_empty()
	var list=state[KEY]
	if not list is Array or list.is_empty() or list.size()>Placement.MAX_ROOMS: return false
	var seen: Dictionary={}
	var minute: int=int(state.get("minute",0))
	for work in list:
		if not work is Dictionary or str(work.get("kind","")) not in KINDS: return false
		if not Units.whole(work.get("uid"),0,2147483647) or seen.has(int(work.uid)): return false
		seen[int(work.uid)]=true
		var item: Dictionary=room_item(state,int(work.uid))
		var room: Dictionary=room_of(state,item) if not item.is_empty() else {}
		if room.is_empty() or str(work.get("room",""))!=str(room.name): return false
		if not Units.whole(work.get("start"),0,minute) or not Units.whole(work.get("finish"),int(work.start)+1,2147483647): return false
		if not Units.whole(work.get("cost"),0,10000000) or not Units.whole(work.get("credit"),0,10000000): return false
		match str(work.kind):
			"resize":
				if not work.get("to") is Array or work.to.size()!=4 or not Units.whole(work.get("delta"),-10000000,10000000): return false
				for value in work.to:
					if not Units.whole(value,0,Placement.MAX_SITE): return false
				if room.get("closed",false) or int(work.to[2])<1 or int(work.to[3])<1: return false
			"renovate":
				if not work.get("type") is String or work.type not in renovation_types(item) or not room.get("closed",false): return false
			"demolish":
				if not room.get("closed",false): return false
		if str(work.kind)!="resize": closed.erase(str(room.name))
	return closed.is_empty()
