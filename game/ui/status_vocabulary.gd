extends RefCounted
## Build 13B status vocabulary (PX-084, PX-085, PX-028). One glyph, shape and word per status so
## operation, hold, outage, selection and severity read in greyscale without relying on colour, a
## motion-free list that gives every moving batch a stable position, work state and urgency, and
## floor callouts that keep the selected machine and urgent alerts legible without covering HUD
## controls or neighbouring machines. Glyphs are ASCII so every font shows them.
##
## Floor markers drawn by floor_painter.gd use the same shapes (square working, diamond reserved,
## double bar interrupted, bar blocked, cross offline, ring idle); this module owns the HUD side.

const L=preload("res://game/ui/localization.gd")
const Model=preload("res://game/sim/simulation.gd")

## category, glyph, shape, word, tone (greyscale luminance 0–1 of the glyph's tint).
const STATES={
	"Working":{"category":"operation","glyph":"[>]","shape":"square","word":"Working","tone":0.92},
	"Reserved":{"category":"operation","glyph":"[~]","shape":"diamond","word":"Reserved","tone":0.80},
	"Available":{"category":"operation","glyph":"[ ]","shape":"ring","word":"Available","tone":0.70},
	"Waiting for shared tool":{"category":"hold","glyph":"[..]","shape":"dots","word":"Waiting for shared tool","tone":0.60},
	"Interrupted":{"category":"hold","glyph":"[||]","shape":"double bar","word":"Interrupted","tone":0.55},
	"Blocked output":{"category":"hold","glyph":"[=]","shape":"bar","word":"Output blocked","tone":0.50},
	"Stopped by lead":{"category":"hold","glyph":"[||]","shape":"double bar","word":"Stopped by lead","tone":0.55},
	"Offline":{"category":"outage","glyph":"[X]","shape":"cross","word":"Offline","tone":0.30},
	"Repair needed":{"category":"outage","glyph":"[X]","shape":"cross","word":"Repair needed","tone":0.30},
	"Safety stop":{"category":"outage","glyph":"[X!]","shape":"cross","word":"Safety stop","tone":0.22},
	"Assignment interrupted":{"category":"hold","glyph":"[||]","shape":"double bar","word":"Assignment interrupted","tone":0.55},
}
const SELECTED={"category":"selection","glyph":">>","shape":"double chevron","word":"Selected","tone":1.0}
## Severity is shown as a prefix: three steps that differ by glyph, word and at least 0.25 luminance.
const SEVERITY=[
	{"level":"info","glyph":"i","shape":"circle","word":"Note","tone":0.85},
	{"level":"warning","glyph":"!","shape":"triangle","word":"Warning","tone":0.55},
	{"level":"critical","glyph":"!!","shape":"octagon","word":"Critical","tone":0.20},
]
const CRITICAL_ISSUES=["Safety stop","Repair needed","Overdue"]

static func state(activity: String) -> Dictionary:
	return STATES.get(activity,STATES.Available)

## Machine state text: glyph, then the translated word ("[X] Offline").
static func state_text(activity: String) -> String:
	var entry: Dictionary=state(activity)
	return "%s %s" % [entry.glyph,L.t(entry.word)]

static func severity_for(issue: String) -> int:
	if issue.is_empty(): return 0
	return 2 if issue in CRITICAL_ISSUES else 1

static func severity_text(level: int) -> String:
	var entry: Dictionary=SEVERITY[clampi(level,0,2)]
	return "%s %s" % [entry.glyph,L.t(entry.word)]

## Machine board / inspector line: selection, state glyph and word, then severity when there is an issue.
## status_vocabulary.gd:machine_line
static func machine_line(name: String, activity: String, issue: String, selected: bool) -> String:
	var parts: Array=[]
	if selected: parts.append("%s %s" % [SELECTED.glyph,L.t(SELECTED.word)])
	var key: String=issue if STATES.has(issue) else activity
	parts.append(state_text(key))
	parts.append(name)
	if not issue.is_empty(): parts.append("%s: %s" % [severity_text(severity_for(issue)),L.t(issue)])
	return " · ".join(parts)

# ---------------------------------------------------------------- stable motion list (PX-085)

## Urgency in words: overdue, due soon (30 minutes or less) or on track, with minutes.
## `blocked` is why the order cannot move; a blocked order never reads On track.
static func urgency(job: Dictionary, minute: int, blocked: String="") -> String:
	var left: int=int(job.get("due",0))-minute
	if job.get("status","") in ["Delivered","Consumed"]: return L.t("Complete")
	if left<0: return L.f("%s Overdue by %dm",[SEVERITY[2].glyph,-left])
	if left<=30: return L.f("%s Due in %dm",[SEVERITY[1].glyph,left])
	if not blocked.is_empty(): return L.f("%s · due in %dm",[L.t(blocked),left])
	return L.f("On track · due in %dm",left)

## Where a batch is now, without animation: carried by a person, on a machine, on a belt, in
## transit, staged or waiting. Each row also names its work state and urgency.
## status_vocabulary.gd:motion_rows
static func motion_rows(model) -> Array[Dictionary]:
	var rows: Array[Dictionary]=[]
	var types: Array=Model.TYPES
	for job in model.s.jobs:
		if job.status in ["Delivered","Scheduled","Consumed"]: continue
		var position: String=""
		var state_word: String=L.t(str(job.status))
		for worker in model.s.workers:
			if int(worker.get("job",-1))!=int(job.id): continue
			var cell: Vector2i=model.cell_vec(worker.cell)
			if worker.task=="Carrying": position=L.f("Carried by %s at tile %d,%d",[worker.name,cell.x,cell.y])
			elif int(worker.get("station",-1))>=0:
				position=L.f("At %s",model.station_name(model.s.stations[worker.station]))
				state_word=L.f("%s %s",[L.t(str(worker.task)),L.t(types[int(job.stage)]) if int(job.stage)<types.size() else ""]).strip_edges()
			else: position=L.f("With %s at tile %d,%d",[worker.name,cell.x,cell.y])
			break
		if position.is_empty():
			for index in model.s.stations.size():
				if int(model.s.stations[index].get("blocked_job",-1))==int(job.id): position=L.f("On %s (output blocked)",model.station_name(model.s.stations[index]))
		if position.is_empty():
			match str(job.status):
				"Automated transfer": position=L.t("On an automated transfer")
				"In transit": position=L.t("In transit to the customer")
				"Ready to dispatch": position=L.t("At dispatch staging")
				"Backlog": position=L.t("Not yet released")
				_:
					var cell: Vector2i=model.cell_vec(job.get("cell",[0,0]))
					position=L.f("Waiting at tile %d,%d",[cell.x,cell.y])
		var urgency_text: String=urgency(job,int(model.s.minute),load("res://game/ui/investigation.gd").blocked_reason(model,job))
		rows.append({"id":int(job.id),"position":position,"state":state_word,"urgency":urgency_text,
			"text":L.f("#%02d %s · %s · %s · %s",[int(job.id)+1,job.name,position,state_word,urgency_text])})
	return rows

## PX-085 (sweep): the motion-free equivalent for moving handling units and trucks, kept separate
## from motion_rows() so batch rows keep their order ids. Each row has a stable position, a work
## state and an urgency word; "kind" is unit, truck, inbound_yard or outbound_yard.
static func vehicle_motion_rows(model) -> Array[Dictionary]:
	var rows: Array[Dictionary]=[]
	if model.s.has("fleet"):
		var fleet: Dictionary=model.s.fleet
		for index in fleet.units.size():
			var unit: Dictionary=fleet.units[index]
			var cell: Vector2i=model.cell_vec(unit.cell)
			var state_word: String=L.t("Parked")
			var urgency_word: String=L.t("Routine")
			if int(unit.move)>=0:
				var move: Dictionary=Model.Vehicles.move_by_id(fleet,int(unit.move))
				if not move.is_empty():
					var goal: String=Model.Vehicles.endpoint_name(model,move.from if move.status=="To pickup" else move.to)
					state_word=L.f("To pick up at %s",goal) if move.status=="To pickup" else L.f("Carrying %d kg to %s",[int(move.kg),goal])
					if int(move.truck)>=0: urgency_word=L.t("Truck waiting")
			elif unit.has("duty"): state_word=L.f("On duty at %s",str(fleet.docks[int(unit.duty.door)].name))
			if unit.get("note","")=="route": urgency_word=L.t("No route")
			rows.append({"kind":"unit","id":index,"position":L.f("Tile %d,%d",[cell.x,cell.y]),"state":state_word,"urgency":urgency_word,
				"text":L.f("%s · tile %d,%d · %s · %s",[str(unit.name),cell.x,cell.y,state_word,urgency_word])})
		for truck in fleet.trucks:
			if truck.phase=="Departed": continue
			var where: String=L.t("Scheduled") if truck.phase=="Scheduled" else (L.t("In the yard") if truck.phase=="Yard" else L.f("At %s",str(fleet.docks[int(truck.door)].name)))
			var state_word: String=L.f("%d of %d pallets handled",[int(truck.handled),int(truck.pallets)])
			var urgency_word: String=L.f("Arrives at %dm",int(truck.arrival)) if truck.phase=="Scheduled" else (L.t("Waiting for a door") if truck.phase=="Yard" else L.t("Loading"))
			rows.append({"kind":"truck","id":int(truck.id),"position":where,"state":state_word,"urgency":urgency_word,
				"text":L.f("%s %s truck · %s · %s · %s",[str(truck.carrier),{"in":L.t("Inbound"),"out":L.t("Outbound")}.get(str(truck.direction),L.t("Two-way")),where,state_word,urgency_word])})
	for pair in [["inbound_yard",model.s.get("supply",{}).get("receiving",{}).get("yard_truck",{})],["outbound_yard",model.s.get("shipping",{}).get("yard_truck",{})]]:
		var truck: Dictionary=pair[1]
		if truck.is_empty() or not truck.has("cell"): continue
		var cell: Vector2i=model.cell_vec(truck.cell)
		var phase: String=L.t(str(truck.get("phase","")))
		rows.append({"kind":pair[0],"id":-1,"position":L.f("Tile %d,%d",[cell.x,cell.y]),"state":phase,"urgency":L.t("Routine"),
			"text":L.f("%s truck · tile %d,%d · %s",[L.t("Inbound") if pair[0]=="inbound_yard" else L.t("Outbound"),cell.x,cell.y,phase])})
	return rows

# ---------------------------------------------------------------- floor callouts (PX-028)

const CALLOUT_FONT=14
const CALLOUT_PAD=Vector2(10,6)
const MAX_ALERT_CALLOUTS=3

## Screen rectangle a machine sprite and its name label occupy at the current zoom.
static func station_rect(point: Vector2, zoom: float) -> Rect2:
	return Rect2(point+Vector2(-34,-72)*zoom,Vector2(68,92)*zoom)

## Places callout rectangles for `requests` (selected first, then urgent alerts), each of `size`,
## near its anchor. A callout stays inside `view`, off every rect in `avoid` (HUD controls) and off
## every other machine's rect in `stations`; callouts never overlap each other. A request with no
## free spot is returned in `overflow` (shown as a count, never drawn over a control).
## status_vocabulary.gd:place_callouts
static func place_callouts(requests: Array, view: Rect2, avoid: Array, stations: Array) -> Dictionary:
	var placed: Array=[]
	var overflow: Array=[]
	for request in requests:
		var anchor: Rect2=request.anchor
		var size: Vector2=request.size
		var spots: Array=[
			Vector2(anchor.end.x+6,anchor.position.y+anchor.size.y*0.25),
			Vector2(anchor.position.x-size.x-6,anchor.position.y+anchor.size.y*0.25),
			Vector2(anchor.get_center().x-size.x/2.0,anchor.position.y-size.y-6),
			Vector2(anchor.get_center().x-size.x/2.0,anchor.end.y+6),
			Vector2(anchor.end.x+6,anchor.position.y-size.y-6),
			Vector2(anchor.position.x-size.x-6,anchor.end.y+6),
		]
		var chosen: Rect2=Rect2()
		var found: bool=false
		for spot in spots:
			var rect: Rect2=Rect2(spot,size)
			if not view.encloses(rect): continue
			if avoid.any(func(other: Rect2): return other.intersects(rect)): continue
			if placed.any(func(other: Dictionary): return other.rect.intersects(rect)): continue
			var crowded: bool=false
			for index in stations.size():
				if index==int(request.station): continue
				if (stations[index] as Rect2).intersects(rect): crowded=true
			if crowded: continue
			chosen=rect
			found=true
			break
		if found: placed.append({"station":int(request.station),"rect":chosen,"text":request.text,"kind":request.kind})
		else: overflow.append(request)
	return {"placed":placed,"overflow":overflow}
