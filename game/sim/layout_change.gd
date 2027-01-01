extends RefCounted
## #1749 #1746: what it takes to turn one floor into another. On the drawing a machine moves for nothing. Once the floor is
## built, it moves on a day of its own while the rest of the old floor keeps working, and every such day has a shift of its own
## on a copy, so the orders that stay behind can be counted. The days are counted from the first move; nothing here touches
## the shift on the floor.
const Scenario=preload("res://game/sim/scenario_io.gd")
const LayoutTest=preload("res://game/sim/layout_trial.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const L=preload("res://game/ui/localization.gd")
const ALL_SHIFT=Scenario.Model.SHIFT_LENGTH
const WORDS={"add":"%s is installed","move":"%s moves","remove":"%s is taken out"}

## What differs between two plans, machine by machine: [{"kind":"add"|"move"|"remove","from":station or {},"to":station or {}}],
## and {"kind":"building"} when the hall itself changes. New machines come first: the old floor loses nothing by them.
static func pieces(old: Dictionary, new: Dictionary) -> Array:
	var left: Array=old.stations.duplicate()
	var rest: Array=[]
	for station in new.stations:
		var same: int=left.find_custom(func(other): return spot(other)==spot(station) and what(other)==what(station))
		if same>=0: left.remove_at(same)
		else: rest.append(station)
	var added: Array=[]
	var moved: Array=[]
	for station in rest:
		var was: int=left.find_custom(func(other): return what(other)==what(station))
		if was<0: added.append({"kind":"add","from":{},"to":station})
		else: moved.append({"kind":"move","from":left.pop_at(was),"to":station})
	var found: Array=added+moved+left.map(func(station): return {"kind":"remove","from":station,"to":{}})
	if ["width","height","mask","structure","rooms","windows","terrain","receiving","dispatch"].any(func(key): return plain(old.site,key)!=plain(new.site,key)) or old.get("links",[])!=new.get("links",[]):
		found.append({"kind":"building"})
	return found

## Paint closes no floor (#1940).
static func plain(site: Dictionary, key: String):
	if key!="rooms" or not site.get(key) is Array: return site.get(key)
	return site.rooms.map(func(room):
		var bare: Dictionary=room.duplicate()
		bare.erase("look")
		return bare)

static func spot(station: Dictionary) -> Array: return [int(station.x),int(station.y),int(station.get("rotation",0))]

static func what(station: Dictionary) -> Array: return [int(station.kind),str(station.get("name","")),station.get("footprint",[1.0,1.0])]

## The change split into days: [{"day","text","on_time","orders","lost"}]. `lost` is the price of the orders that an ordinary
## day on the old floor sends out on time and this day does not. A change that cannot be made piece by piece ends with one
## day on which the floor is closed.
static func stages(old_plan: String, new_plan: String) -> Array:
	var old: Dictionary=JSON.parse_string(old_plan)
	var new: Dictionary=JSON.parse_string(new_plan)
	var usual: Dictionary=LayoutTest.run(old_plan)
	var waiting: Array=pieces(old,new)
	var floor_now: Dictionary=old
	var days: Array=[]
	if usual.has("error"): return days
	while not waiting.is_empty():
		var next: int=-1
		var after: Dictionary={}
		for index in waiting.size():
			after=with_piece(floor_now,waiting[index],new)
			if after.is_empty(): continue
			next=index
			break
		if next<0:
			days.append(closed(days.size()+1,L.t("The rest changes together, with the floor closed"),usual))
			return days
		var piece: Dictionary=waiting.pop_at(next)
		if piece.kind=="building":
			days.append(closed(days.size()+1,L.t("The building or the belts change, with the floor closed"),usual))
			floor_now=after
			continue
		# A new machine stands there without working on its first day; one that moves or leaves is missing from its old place.
		var that_day: Dictionary=(after if piece.kind=="add" else floor_now).duplicate(true)
		var machine: Dictionary=piece.to if piece.kind=="add" else piece.from
		var at: int=that_day.stations.find_custom(func(station): return spot(station)==spot(machine))
		that_day.stations[at].outages=[[0,ALL_SHIFT]]
		var result: Dictionary=LayoutTest.run(JSON.stringify(that_day))
		days.append({"day":days.size()+1,"text":L.f(WORDS[piece.kind],[name_of(machine)]),"on_time":int(result.get("on_time",0)),"orders":int(usual.orders),
			"lost":maxi(0,int(usual.worth)-int(result.get("worth",0)))})
		floor_now=after
	return days

static func closed(day: int, text: String, usual: Dictionary) -> Dictionary:
	return {"day":day,"text":text,"on_time":0,"orders":int(usual.orders),"lost":int(usual.worth)}

static func name_of(station: Dictionary) -> String:
	return LayoutTest.shown_name(str(station.get("name",Scenario.Model.TYPES[int(station.kind)])))

## The floor after one piece of the change, or {} when it could not run like that. People step aside as the new plan has them.
static func with_piece(before: Dictionary, piece: Dictionary, new: Dictionary) -> Dictionary:
	var after: Dictionary=before.duplicate(true)
	match piece.kind:
		"add": after.stations.append(piece.to.duplicate(true))
		"building":
			after.site=new.site.duplicate(true)
			if new.has("links"): after.links=new.links.duplicate(true)
			else: after.erase("links")
		_:
			var at: int=after.stations.find_custom(func(station): return spot(station)==spot(piece.from))
			if piece.kind=="move": after.stations[at]=piece.to.duplicate(true)
			else: after.stations.remove_at(at)
	for crew in [before.workers,new.workers]:
		after.workers=crew.duplicate(true)
		if not Scenario.parse(JSON.stringify(after)).has("error"): return after
	return {}

## What the same change costs on the drawing and after the floor is built: {"now","later","buy","move","lost","days"}.
static func price(old_plan: String, new_plan: String) -> Dictionary:
	var days: Array=stages(old_plan,new_plan)
	var buy: int=0
	var move: int=0
	for piece in pieces(JSON.parse_string(old_plan),JSON.parse_string(new_plan)):
		if piece.kind=="add": buy+=LayoutTest.price(piece.to)
		if piece.kind in ["add","move"]: move+=Placement.MOVE_COST
	var lost: int=days.reduce(func(sum,day): return sum+int(day.lost),0)
	return {"now":buy,"later":buy+move+lost,"buy":buy,"move":move,"lost":lost,"days":days}
