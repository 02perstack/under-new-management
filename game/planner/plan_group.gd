extends RefCounted
## Several things of a plan as one group: cut out, turned, checked and put back (#1898). The things are the selected
## machines, people and area tiles, as ["stations"|"workers", index] or ["zones", tile]. A group keeps copies of them
## with places relative to its corner: {"at","size","items":[{"id":[kind,id],"item"}],"links":[...]}.
const SitePlan=preload("res://game/planner/site_plan.gd")
const Zones=preload("res://game/sim/planner_zones.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Partial=preload("res://game/sim/partial_blueprints.gd")
const L=preload("res://game/ui/localization.gd")
const NEW_NAMES=["Alex","Noor","Kim","Dana","Luis","Ivy","Omar","Tess"]
const MAX_LISTED=32

static func work_tile(item: Dictionary) -> Vector2i:
	var station: Dictionary=item.duplicate()
	var size: Vector2i=SitePlan.size_of(item)
	station.rotation=clampi(int(item.get("rotation",0)),0,3)
	station.footprint=[size.y,size.x] if station.rotation%2==1 else [size.x,size.y]
	station.cell=[int(item.x),int(item.y)]
	return Partial.service(station)

static func tile(point) -> Vector2i: return Vector2i(int(point[0]),int(point[1])) if point is Array and point.size()==2 else SitePlan.NOWHERE

static func name_of(id: Array, item: Dictionary) -> String:
	if id[0]=="zones": return L.f("The area on tile %d, %d",[id[1].x,id[1].y])
	if id[0]=="workers": return str(item.get("name",""))
	return SitePlan.LayoutTest.shown_name(str(item.get("name",Scenario.Model.TYPES[clampi(int(item.get("kind",0)),0,2)])))

## The things in a box between two tiles. A machine counts when any of its tiles is inside.
static func in_box(draft: Dictionary, zones: Dictionary, from: Vector2i, to: Vector2i) -> Array:
	var box=Rect2i(from,Vector2i.ZERO).expand(to)
	box.size+=Vector2i.ONE
	var found: Array=[]
	for kind in ["stations","workers"]:
		for index in SitePlan.items(draft,kind).size():
			var item: Dictionary=draft[kind][index]
			if box.intersects(Rect2i(SitePlan.corner(item),SitePlan.size_of(item) if kind=="stations" else Vector2i.ONE)): found.append([kind,index])
	for cell in zones:
		if box.has_point(cell): found.append(["zones",cell])
	return found

## The whole area that a tile belongs to: every tile of its kind that touches it.
static func area_at(zones: Dictionary, cell: Vector2i) -> Array:
	if not zones.has(cell): return []
	var found: Dictionary={cell:true}
	var open: Array=[cell]
	while not open.is_empty():
		var next: Vector2i=open.pop_back()
		for side in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			if zones.get(next+side,"")!=zones[cell] or found.has(next+side): continue
			found[next+side]=true
			open.append(next+side)
	return found.keys().map(func(part): return ["zones",part])

static func cut(draft: Dictionary, chosen: Array) -> Dictionary:
	var group: Dictionary={"items":[],"links":[]}
	var zones: Dictionary=zone_tiles(draft,chosen)
	var box=Rect2i()
	for id in chosen:
		var item: Dictionary
		if id[0]=="zones":
			var rule: Dictionary=Zones.rule_at(draft.site,id[1])
			item={"x":id[1].x,"y":id[1].y,"zone":zones[id[1]],"direction":rule.direction,"width":int(rule.width)}
		else: item=draft[id[0]][id[1]].duplicate(true)
		var stands=Rect2i(SitePlan.corner(item),size_in(id,item))
		box=stands if group.items.is_empty() else box.merge(stands)
		group.items.append({"id":id,"item":item})
	group.at=box.position
	group.size=box.size
	for link in SitePlan.items(draft,"links"):
		var ends: Array=[link.get("from"),link.get("to")].map(func(end): return owner(draft,chosen,tile(end)))
		if -1 in ends: continue
		var copy: Dictionary=link.duplicate(true)
		copy.owners=ends # places in items, so that the ends can follow the machines
		copy.path=copy.get("route",[]).map(func(point): return tile(point)-box.position)
		group.links.append(copy)
	for entry in group.items:
		entry.item.x=int(entry.item.x)-box.position.x
		entry.item.y=int(entry.item.y)-box.position.y
	return group

## The areas of the plan, read only when the group has some: a plan with faulty areas can still move its machines.
static func zone_tiles(draft: Dictionary, chosen: Array) -> Dictionary:
	return Zones.tiles(draft.site) if chosen.any(func(id): return id[0]=="zones") else {}

static func size_in(id: Array, item: Dictionary) -> Vector2i: return SitePlan.size_of(item) if id[0]=="stations" else Vector2i.ONE

## The place in `chosen` of the machine worked from this tile, or -1. A machine that stays keeps a tile it shares.
static func owner(draft: Dictionary, chosen: Array, cell: Vector2i) -> int:
	var found: int=-1
	for index in SitePlan.items(draft,"stations").size():
		if work_tile(draft.stations[index])!=cell: continue
		if ["stations",index] not in chosen: return -1
		if found<0: found=chosen.find(["stations",index])
	return found

## A quarter turn to the right, about the corner of the group.
static func turn(group: Dictionary) -> void:
	for entry in group.items:
		var item: Dictionary=entry.item
		var size: Vector2i=size_in(entry.id,item)
		var place=Vector2i(group.size.y-int(item.y)-size.y,int(item.x))
		item.x=place.x
		item.y=place.y
		if entry.id[0]=="stations": item.rotation=(int(item.get("rotation",0))+1)%4
		if entry.id[0]=="zones" and item.direction!="both":
			var way: Vector2i=Zones.DIRECTIONS[item.direction]
			item.direction=Zones.DIRECTIONS.find_key(Vector2i(-way.y,way.x))
	for link in group.links: link.path=link.path.map(func(step): return Vector2i(group.size.y-1-step.y,step.x))
	group.size=Vector2i(group.size.y,group.size.x)

## Why the group cannot stand with its corner at `at`, with the name of what does not fit, or "". `own` moves away.
static func problem(plan: SitePlan, draft: Dictionary, group: Dictionary, at: Vector2i, own: Array=[]) -> String:
	var others: Dictionary=SitePlan.all_standing(draft,own+followers(plan,draft,group,at,own).map(func(row): return ["workers",row[0]]))
	var zones: Dictionary=zone_tiles(draft,group.items.map(func(entry): return entry.id))
	for id in own: if id[0]=="zones": zones.erase(id[1])
	for entry in group.items:
		var why: String=""
		var size: Vector2i=size_in(entry.id,entry.item)
		for y in size.y:
			for x in size.x:
				var cell: Vector2i=at+SitePlan.corner(entry.item)+Vector2i(x,y)
				if not why.is_empty(): break
				if not plan.floor_has(cell): why=L.t("It does not fit there. Choose free floor inside the walls.")
				elif entry.id[0]=="zones":
					if zones.has(cell): why=L.t("Another area is already there.")
				elif cell in [plan.receiving_cell(),plan.dispatch_cell()]: why=L.t("Keep the entry and the exit free.")
				elif others.has(cell):
					var there: Array=others[cell]
					why=L.t("Something already stands there.")
					if group.items.size()>1: why=L.f("%s already stands there.",[name_of(there,draft[there[0]][there[1]])])
		if not why.is_empty(): return why if group.items.size()==1 else L.f("%s: %s",[name_of(entry.id,entry.item),why])
	return ""

## People who start on the work tile of a machine that moves, and are not chosen themselves, go with it when its new
## work tile is free: [[index, tile]].
static func followers(plan: SitePlan, draft: Dictionary, group: Dictionary, at: Vector2i, own: Array) -> Array:
	var found: Array=[]
	var taken: Dictionary=SitePlan.all_standing(draft,own)
	for entry in group.items: # what the group itself will cover
		if entry.id[0]=="zones": continue
		var size: Vector2i=size_in(entry.id,entry.item)
		for y in size.y:
			for x in size.x: taken[at+SitePlan.corner(entry.item)+Vector2i(x,y)]=[]
	for index in SitePlan.items(draft,"workers").size():
		if ["workers",index] in own: continue
		var from: Vector2i=SitePlan.corner(draft.workers[index])
		var place: int=owner(draft,own,from)
		if place<0: continue
		var to: Vector2i=at+work_tile(group.items[place].item)
		if to==from: continue
		if taken.get(to,["workers",index])!=["workers",index] or not plan.floor_has(to) or to in [plan.receiving_cell(),plan.dispatch_cell()]: continue
		found.append([index,to])
		taken[to]=[]
	return found

## Puts the chosen things at their new places in the plan. Returns what is chosen then and how many belts lost their
## drawn way, because only one end moved or something is in it.
static func move(plan: SitePlan, draft: Dictionary, group: Dictionary, at: Vector2i, own: Array) -> Dictionary:
	var follow: Array=followers(plan,draft,group,at,own)
	var ends: Array=[]
	for link in SitePlan.items(draft,"links"): ends.append(["from","to"].map(func(key): return owner(draft,own,tile(link.get(key)))))
	for entry in group.items:
		if entry.id[0]=="zones": Zones.set_tile(draft.site,entry.id[1],"")
	for entry in group.items:
		if entry.id[0]=="zones": continue
		var item: Dictionary=draft[entry.id[0]][entry.id[1]]
		item.x=at.x+int(entry.item.x)
		item.y=at.y+int(entry.item.y)
		if entry.item.has("rotation"): item.rotation=entry.item.rotation
	for row in follow: draft.workers[row[0]].merge({"x":row[1].x,"y":row[1].y},true)
	var lost: int=0
	var whole: int=0
	for index in ends.size():
		if ends[index]==[-1,-1]: continue
		var link: Dictionary=draft.links[index]
		for side in 2:
			if ends[index][side]<0: continue
			var end: Vector2i=at+work_tile(group.items[ends[index][side]].item)
			link["from" if side==0 else "to"]=[end.x,end.y]
		var path: Array=[]
		if -1 not in ends[index]:
			path=group.links[whole].path
			whole+=1
		if link.has("route"): lost+=int(not lay_belt(plan,draft,link,path,at))
	return {"chosen":own.filter(func(id): return id[0]!="zones")+put_zones(draft,group,at),"lost":lost}

## Puts copies of the group in the plan, with the belts between its machines.
static func paste(plan: SitePlan, draft: Dictionary, group: Dictionary, at: Vector2i) -> Dictionary:
	var chosen: Array=[]
	var placed: Dictionary={}
	for place in group.items.size():
		var entry: Dictionary=group.items[place]
		var kind: String=entry.id[0]
		if kind=="zones": continue
		var list: Array=SitePlan.items(draft,kind)
		var item: Dictionary=entry.item.duplicate(true)
		item.merge({"x":at.x+int(item.x),"y":at.y+int(item.y)},true)
		if kind=="workers": item.name=free_name(list)
		draft[kind]=list+[item]
		chosen.append([kind,list.size()])
		placed[place]=item
	var lost: int=0
	for link in group.links:
		var copy: Dictionary=link.duplicate(true)
		for side in 2:
			var end: Vector2i=work_tile(placed[link.owners[side]])
			copy["from" if side==0 else "to"]=[end.x,end.y]
		copy.erase("owners")
		copy.erase("path")
		if copy.has("route"): lost+=int(not lay_belt(plan,draft,copy,link.path,at))
		draft.links=SitePlan.items(draft,"links")+[copy]
	return {"chosen":chosen+put_zones(draft,group,at),"lost":lost}

static func put_zones(draft: Dictionary, group: Dictionary, at: Vector2i) -> Array:
	var chosen: Array=[]
	for entry in group.items:
		if entry.id[0]!="zones": continue
		var cell: Vector2i=at+SitePlan.corner(entry.item)
		Zones.set_tile(draft.site,cell,entry.item.zone)
		if entry.item.zone=="aisle": Zones.set_rule(draft.site,cell,entry.item.direction,int(entry.item.width))
		chosen.append(["zones",cell])
	return chosen

## The belt keeps its drawn way when that still leads from end to end over free floor. Else it is only a handoff.
static func lay_belt(plan: SitePlan, draft: Dictionary, link: Dictionary, path: Array, at: Vector2i) -> bool:
	var route: Array=path.map(func(step): return at+step)
	var standing: Dictionary=SitePlan.all_standing(draft)
	if route.size()>1 and route[0]==tile(link.from) and route[-1]==tile(link.to) and route.all(func(cell): return plan.floor_has(cell) and standing.get(cell,["workers"])[0]!="stations"):
		link.route=route.map(func(cell): return [cell.x,cell.y])
		return true
	link.erase("route")
	link.erase("buffer")
	return false

## Whether the plan has room in its lists for a copy.
static func has_room(draft: Dictionary, group: Dictionary) -> bool:
	for kind in ["stations","workers"]:
		var more: int=group.items.filter(func(entry): return entry.id[0]==kind).size()
		if more>0 and SitePlan.items(draft,kind).size()+more>(Scenario.MAX_WORKERS if kind=="workers" else MAX_LISTED): return false
	return SitePlan.items(draft,"links").size()+group.links.size()<=MAX_LISTED

static func free_name(people: Array) -> String:
	var taken: Array=people.map(func(worker): return str(worker.get("name","")).to_lower())
	var free: Array=NEW_NAMES.filter(func(word): return word.to_lower() not in taken)
	if not free.is_empty(): return free[0]
	var number: int=people.size()+1
	while L.f("Person %d",number).to_lower() in taken: number+=1
	return L.f("Person %d",number)
