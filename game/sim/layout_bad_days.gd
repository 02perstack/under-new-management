extends RefCounted
## #1743: bad days for a drawn plan. Each one changes a copy of the plan where it hurts this plan most (its busiest
## machine, person or walkway), and the copy runs one shift like any other test. The list goes from mild to hard.
const Scenario=preload("res://game/sim/scenario_io.gd")
const LayoutTest=preload("res://game/sim/layout_trial.gd")
const L=preload("res://game/ui/localization.gd")
const CHOSEN=10
const DAYS=[
	["rush","A rush order comes in"],
	["sooner","Every customer wants it sooner"],
	["late_start","The crew starts half an hour late"],
	["power","The power fails for half an hour"],
	["machine_hour","The busiest machine stops for an hour"],
	["slow","All work takes half as long again"],
	["aisle","The busiest walkway is blocked"],
	["person","The busiest person is away"],
	["double","The largest order comes twice"],
	["aisles","Two walkways are blocked"],
	["people","Two people are away"],
	["machine_day","The busiest machine stops all shift"],
	["demand","Every order comes twice"]]
## An outage or an absence can be written up to the end of a standard shift.
const ALL_SHIFT=Scenario.Model.SHIFT_LENGTH
const MAX_ORDERS=64

static func name_of(id: String) -> String:
	return DAYS.filter(func(day): return day[0]==id)[0][1]

## One bad day on this plan: {"id","brief","on_time","orders","out","minutes","breaks"} and, when there is one, the "cell" it is about.
## `usual` is the result of the ordinary shift. A day breaks the plan when more orders are late or stay in than usual.
static func run_day(id: String, usual: Dictionary) -> Dictionary:
	var day: Dictionary=prepare(id,usual)
	var result: Dictionary=LayoutTest.run(JSON.stringify(day.draft))
	var row: Dictionary={"id":id,"brief":day.brief,"on_time":0,"orders":day.draft.orders.size(),"out":0,"minutes":0,"breaks":true}
	if day.has("cell"): row.cell=day.cell
	if result.has("error"):
		row.error=result.error
		return row
	for key in ["on_time","orders","out","minutes"]: row[key]=result[key]
	row.breaks=int(row.orders)-int(row.on_time)>int(usual.orders)-int(usual.on_time)
	return row

static func first_break(rows: Array) -> Dictionary:
	var at: int=rows.find_custom(func(row): return row.breaks)
	return rows[at] if at>=0 else {}

## The plan as it is on that day, and a sentence that names what is wrong.
static func prepare(id: String, usual: Dictionary) -> Dictionary:
	var draft: Dictionary=JSON.parse_string(usual.plan)
	var machine: int=busiest_machine(usual)
	var stopped: String=LayoutTest.shown_name(usual.stations[machine].name)
	var people: Array=busiest_people(usual)
	match id:
		"rush":
			var due: int=maxi(1,mini(int(draft.orders.map(func(order): return order.due).min()),int(usual.minutes)/2))
			var small: Dictionary=draft.orders.reduce(func(best,order): return order if order.units<best.units else best)
			again(draft,small).due=due
			return {"draft":draft,"brief":L.f("%s comes in once more, wanted at minute %d.",[L.job(small.name),due])}
		"sooner":
			for order in draft.orders: order.due=maxi(1,int(order.due*0.8))
			return {"draft":draft,"brief":L.t("Every promise is a fifth earlier.")}
		"late_start":
			for worker in draft.workers: stop(worker,"incident_absences",0,30)
			return {"draft":draft,"brief":L.t("Nobody is there for the first 30 minutes.")}
		"power":
			for station in draft.stations: stop(station,"outages",60,90)
			return {"draft":draft,"brief":L.t("No machine works from minute 60 to minute 90.")}
		"machine_hour":
			stop(draft.stations[machine],"outages",40,100)
			return {"draft":draft,"brief":L.f("%s stands still from minute 40 to minute 100.",[stopped]),"cell":usual.stations[machine].cell}
		"machine_day":
			stop(draft.stations[machine],"outages",0,ALL_SHIFT)
			return {"draft":draft,"brief":L.f("%s does not work at all.",[stopped]),"cell":usual.stations[machine].cell}
		"slow":
			var longer=func(minutes) -> int: return mini(ceili(minutes*1.5),ALL_SHIFT)
			draft.process_minutes=draft.get("process_minutes",LayoutTest.Catalogue.stage_column("minutes").slice(0,3)).map(longer)
			for station in draft.stations: if station.has("process_minutes"): station.process_minutes=longer.call(station.process_minutes)
			for order in draft.orders: if order.has("operation_minutes"): order.operation_minutes=order.operation_minutes.map(longer)
			return {"draft":draft,"brief":L.t("Every job at every machine takes one and a half times as long.")}
		"person":
			stop(draft.workers[people[0]],"incident_absences",0,ALL_SHIFT)
			return {"draft":draft,"brief":L.f("%s does not come in.",[usual.people[people[0]]])}
		"people":
			for index in people.slice(0,2): stop(draft.workers[index],"incident_absences",0,ALL_SHIFT)
			return {"draft":draft,"brief":L.f("%s does not come in.",[usual.people[people[0]]]) if people.size()<2 else L.f("%s and %s do not come in.",[usual.people[people[0]],usual.people[people[1]]])}
		"double":
			var large: Dictionary=draft.orders.reduce(func(best,order): return order if order.units>best.units else best)
			again(draft,large)
			return {"draft":draft,"brief":L.f("%s comes in twice, for the same minute.",[L.job(large.name)])}
		"demand":
			for order in draft.orders.duplicate(): again(draft,order)
			return {"draft":draft,"brief":L.t("Every order comes in twice, for the same minute.")}
	return block(draft,usual,2 if id=="aisles" else 1)

## The order once more, with the material it needs: the day tests the floor and not the store.
static func again(draft: Dictionary, order: Dictionary) -> Dictionary:
	var copy: Dictionary=order.duplicate(true)
	copy.erase("outbound_order") # one desk order is filled once
	if draft.orders.size()<MAX_ORDERS: draft.orders.append(copy)
	for need in [copy]+copy.get("components",[]): draft.stock[int(need.material)]+=int(need.units)
	return copy

static func busiest_machine(usual: Dictionary) -> int:
	return range(usual.stations.size()).reduce(func(best,index): return index if usual.stations[index].busy>usual.stations[best].busy else best)

## The crew by the minutes they had something to do, the busiest first.
static func busiest_people(usual: Dictionary) -> Array:
	var busy: Array=range(usual.crew).map(func(person): return usual.frames.filter(func(frame): return frame.crew[person][1]!="Available").size())
	var order: Array=range(usual.crew)
	order.sort_custom(func(a,b): return busy[a]>busy[b] or (busy[a]==busy[b] and a<b))
	return order

## Adds a window to a list of [start, end] minutes, joined with those it touches.
static func stop(item: Dictionary, key: String, from: int, to: int) -> void:
	var windows: Array=item.get(key,[]).map(func(window): return [int(window[0]),int(window[1])])+[[from,to]]
	windows.sort()
	var joined: Array=[]
	for window in windows:
		if not joined.is_empty() and window[0]<=joined.back()[1]: joined.back()[1]=maxi(joined.back()[1],window[1])
		else: joined.append(window)
	item[key]=joined

## The most walked tiles become impassable. A tile is taken when the plan still opens without it, or when it was the only
## way through; a tile that a door, a machine or a rack needs is left alone, because no pallet is put down there.
static func block(draft: Dictionary, usual: Dictionary, count: int) -> Dictionary:
	var tiles: Array=usual.walked.keys()
	tiles.sort_custom(func(a,b): return usual.walked[a]>usual.walked[b] or (usual.walked[a]==usual.walked[b] and [a.y,a.x]<[b.y,b.x]))
	var kept: Array=usual.stations.map(func(station): return station.cell)
	for worker in draft.workers: kept.append(Vector2i(int(worker.x),int(worker.y)))
	for door in ["receiving","dispatch"]: if draft.site.has(door): kept.append(Vector2i(int(draft.site[door][0]),int(draft.site[door][1])))
	var blocked: Array=[]
	for cell in tiles:
		if blocked.size()==count: break
		if cell in kept: continue
		var next: Dictionary=without(draft,cell)
		var error: String=Scenario.parse(JSON.stringify(next)).get("error","")
		if not error.is_empty() and not error.contains("access tiles connected"): continue
		draft=next
		blocked.append(cell)
		if not error.is_empty(): break
	if blocked.is_empty(): return {"draft":draft,"brief":L.t("This plan has no walkway that a pallet could block.")}
	return {"draft":draft,"cell":blocked[0],"brief":L.f("Nobody can walk over the tile (%d, %d).",[blocked[0].x,blocked[0].y]) if blocked.size()==1
		else L.f("Nobody can walk over the tiles (%d, %d) and (%d, %d).",[blocked[0].x,blocked[0].y,blocked[1].x,blocked[1].y])}

static func without(draft: Dictionary, cell: Vector2i) -> Dictionary:
	var next: Dictionary=draft.duplicate(true)
	var site: Dictionary=next.site
	if site.get("mask",[]).is_empty(): site.mask=range(int(site.height)).map(func(_row): return ".".repeat(int(site.width)))
	site.mask[cell.y][cell.x]="#"
	var free=func(point) -> bool: return Vector2i(int(point[0]),int(point[1]))!=cell
	for kind in site.get("zones",{}): site.zones[kind]=site.zones[kind].filter(free)
	for rule in site.get("aisle_rules",[]).duplicate(): if rule.has("tile") and not free.call(rule.tile): site.aisle_rules.erase(rule)
	for area in site.get("areas",[]): area.tiles=area.tiles.filter(free)
	return next
