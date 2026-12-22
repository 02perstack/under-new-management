extends RefCounted

## #229: material routes, layout against layout. The plan's layout and the unchanged Ghost layout run the same orders
## forward on copies; each automated link says where material waits longer or shorter in the plan than in the Ghost.
const Traffic=preload("res://game/sim/planner_traffic.gd")
const Compare=preload("res://game/ui/ghost_plan_compare.gd")
const L=preload("res://game/ui/localization.gd")
const SitePlacement=preload("res://game/sim/site_placement.gd")
const Zones=preload("res://game/sim/planner_zones.gd")

var plan_of: Callable # the running plan, asked for each time so a loaded game is never missed
var ghost_of: Callable
var begin_page: Callable # (title): an empty report page
var add_link: Callable # (label, action)
var show_text: Callable # (text): fills the page and opens it
var jump: Callable # (event with a cell)
var areas_shown: Callable # whether the floor shows the site areas
var result: Dictionary={}

## #80: the panel works from these callbacks and never sees the main scene.
func _init(plan: Callable, ghost: Callable, page: Callable, link: Callable, text: Callable, jump_to: Callable, areas: Callable) -> void:
	plan_of=plan
	ghost_of=ghost
	begin_page=page
	add_link=link
	show_text=text
	jump=jump_to
	areas_shown=areas

func horizon() -> int:
	return clampi(Compare.remaining_minutes(plan_of.call()),1,120)

static func change_text(change: int) -> String:
	if change>0: return L.f("%d min longer here",change)
	if change<0: return L.f("%d min shorter here",-change)
	return L.t("the same")

func open() -> void:
	show_text.call(show_routes())

## ghost_evidence_ui-style page: one line and one jump link per link, largest difference first.
func show_routes() -> String:
	begin_page.call("MATERIAL ROUTES")
	if ghost_of.call()==null: return L.t("Fork a Ghost baseline first. Material routes compare your layout with the unchanged Ghost layout over the same orders.")
	result=Traffic.compare_links(plan_of.call(),ghost_of.call(),horizon())
	var lines: Array[String]=[L.f("MATERIAL ROUTES · your layout against the Ghost layout · next %d min",result.minutes)]
	if result.links.is_empty(): lines.append(L.t("Neither layout has a belt or automated link, so material does not wait on a route."))
	for row in result.links:
		var mine: int=int(row.first.get("wait_minutes",0))
		var theirs: int=int(row.second.get("wait_minutes",0))
		# `first` is the plan, `second` the Ghost, so a positive change means the Ghost waits longer; report from the plan's side.
		lines.append(L.f("Link %d (%d, %d) to (%d, %d): your layout %d min waiting, Ghost %d min · %s",[int(row.link)+1,int(row.from[0]),int(row.from[1]),int(row.to[0]),int(row.to[1]),mine,theirs,change_text(mine-theirs)]))
		var cell: Array=row.from
		add_link.call(L.f("Show link %d on the floor",int(row.link)+1),func(): jump.call({"cell":cell}))
	return "\n".join(lines)

## PX-037 / HF-24: the diagnosis of the belt, door, crossing or aisle tile the player clicked.
## Returns false when the tile is none of those, so the ordinary floor click carries on.
func inspect_tile(cell: Vector2i) -> bool:
	var lines: Array[String]=tile_lines(cell)
	if lines.is_empty(): return false
	begin_page.call("FLOOR DIAGNOSIS")
	show_text.call("\n".join(lines))
	return true

func tile_lines(cell: Vector2i) -> Array[String]:
	var model=plan_of.call()
	var lines: Array[String]=[]
	var area: Dictionary=model.SiteAreas.at(model.s.get("site",{}),cell)
	if areas_shown.call() and not area.is_empty():
		var seen: Dictionary=model.SiteAreas.occupancy(model,area)
		lines.append(L.f("AREA · %s · %s · capacity %d · %s · vehicles %s",[area.name,L.t(model.SiteAreas.STOCK_NAMES[area.stock]),int(area.capacity),L.t("Lead only" if area.access=="lead" else "Open to anyone"),L.t("allowed" if area.vehicles else "kept out")]))
		lines.append(L.f("People: %s",names(seen.people)))
		lines.append(order_line(seen.loads))
		for breach in seen.breaches: lines.append(L.dynamic(breach))
		return lines
	var links: Array=model.s.get("links",[])
	for index in links.size():
		var tiles: Array=links[index].get("route",[]) if not links[index].get("route",[]).is_empty() else [links[index].from,links[index].to]
		if not tiles.any(func(point): return model.cell_vec(point)==cell): continue
		var seen: Dictionary=Traffic.link_diagnosis(model,index,horizon())
		lines.append(L.f("BELT OR LINK %d · next %d min",[index+1,int(seen.minutes)]))
		lines.append(L.f("Throughput %d batch(es) · peak %d in transit · queue %d batch-min · held at a full end %d min",[int(seen.throughput),int(seen.peak_in_transit),int(seen.queue_minutes),int(seen.blocked_minutes)]))
		lines.append(order_line(seen.orders))
		return lines
	var site: Dictionary=model.s.get("site",{})
	var door: bool=SitePlacement.door_tiles(model).has(cell) or site.get("rooms",[]).any(func(room): return room.get("doors",[]).any(func(entry): return int(entry[0])==cell.x and int(entry[1])==cell.y))
	var crossing: bool=model.s.get("fleet",{}).get("crossings",[]).any(func(point): return model.cell_vec(point)==cell)
	var aisle: bool=Zones.tiles(site).get(cell,"")=="aisle"
	if not (door or crossing or aisle): return lines
	var kind: String="DOOR" if door else ("CROSSING" if crossing else "AISLE")
	lines.append(L.f("%s at (%d, %d) · next %d min",[L.t(kind),cell.x,cell.y,horizon()]))
	var traffic: Dictionary=Traffic.aisle_diagnosis(Traffic.analyze(model,horizon()),[cell])
	lines.append(L.f("Throughput %d step(s), %d carrying · waited to enter %d min · %d opposing crossing(s)",[int(traffic.throughput),int(traffic.material_steps),int(traffic.queue_minutes),int(traffic.crossings)]))
	lines.append(order_line(traffic.orders))
	var now: Dictionary=Traffic.affected_at(model,[cell])
	lines.append(L.t("If this closes, it affects:"))
	lines.append("  "+L.f("Loads: %s",names(now.loads.map(func(id): return L.f("order %d",id+1)))))
	lines.append("  "+L.f("People: %s",names(now.people)))
	lines.append("  "+L.f("Operations: %s",names(now.operations.map(func(index): return L.dynamic(model.station_name(model.s.stations[index]))))))
	return lines

static func names(list: Array) -> String:
	return L.t("none") if list.is_empty() else ", ".join(list.slice(0,8))+(" +%d" % (list.size()-8) if list.size()>8 else "")

static func order_line(orders: Array) -> String:
	return L.f("Orders affected: %s",names(orders.map(func(id): return L.f("order %d",int(id)+1))))
