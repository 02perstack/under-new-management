extends RefCounted
## Work-area hazards and controls (MF-025, ACC-272) and egress, access, housekeeping and
## load-stability preflight with stop-work (MF-024, ACC-271). Model only, in the optional state.hazards
## section; absent means no tick cost and old saves behave as before.
##
## A hazard area ties a hazard kind to one machine. While someone processes there, exposure accrues per
## worked minute at the area's rate, reduced by every control applied. A design control changes the
## workplace (cost and an install outage); a workflow control changes how the work is done (minutes
## added to each operation). compare_control runs both options against the same orders so the player
## sees the simulated change in exposure, output and cost. Results are a simulated index for comparing
## options in this game, never an engineering, occupational-hygiene or compliance assessment.
##
## Obstructions (pallets, carts, bins, a moved machine) are checked against the marked emergency
## route, each machine's working envelope and service side, aisles, and stack height. Each warning is
## named; an access or egress warning stops the affected machines (station.holds.obstruction) until the
## item is relocated, then the stop clears by itself.

const Receipt=preload("res://game/sim/receiving.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const Zones=preload("res://game/sim/planner_zones.gd")
const Units=preload("res://game/sim/units.gd")
const KEY="hazards"
const DISCLAIMER="Simulated exposure index for comparing options in this game. It is not an engineering, occupational-hygiene or compliance assessment."
const MAX_AREAS=16
const MAX_RATE=10
const MAX_OBSTRUCTIONS=16
const MAX_HEIGHT_CM=400
const STACK_LIMIT_CM=180
const EGRESS_REACH=3
const OBSTRUCTION_KINDS=["pallet","cart","bin","stock"]
const SECTORS=["Metal fabrication","Electrical assembly","Industrial equipment"]
const KINDS={
	"lifting":{"title":"Manual lifting and repetition","examples":["Loading sheet blanks onto the brake","Repeated cable-drum and panel lifts","Lifting gearbox housings to the bench"],
		"controls":{"lift_assist":{"title":"Vacuum lift assist","type":"design","reduction":70,"cost":1800,"install":30,"minutes":0},
			"rotation":{"title":"Job rotation and team lifts","type":"workflow","reduction":30,"cost":0,"install":0,"minutes":1}}},
	"noise":{"title":"Noise","examples":["Plasma cutting and grinding","Crimp presses and test benches","Impact tools on frames"],
		"controls":{"enclosure":{"title":"Acoustic enclosure","type":"design","reduction":60,"cost":2200,"install":40,"minutes":0},
			"quiet_rota":{"title":"Hearing protection and quiet rota","type":"workflow","reduction":30,"cost":0,"install":0,"minutes":1}}},
	"dust":{"title":"Dust and fume","examples":["Grinding and weld fume","Solder fume at the bench","Shot blasting housings"],
		"controls":{"extraction":{"title":"Local exhaust extraction","type":"design","reduction":70,"cost":2400,"install":35,"minutes":0},
			"wet_method":{"title":"Wet method and clean-as-you-go","type":"workflow","reduction":40,"cost":0,"install":0,"minutes":2}}},
	"spill":{"title":"Spills and slips","examples":["Cutting fluid around the saw","Cleaning solvent at the bench","Hydraulic oil at the test rig"],
		"controls":{"bunding":{"title":"Bunded drip trays","type":"design","reduction":70,"cost":600,"install":10,"minutes":0},
			"spill_round":{"title":"Spill-kit rounds each hour","type":"workflow","reduction":40,"cost":0,"install":0,"minutes":1}}},
	"hot_work":{"title":"Hot work","examples":["Welding and torch cutting","Brazing busbars","Heat-shrinking hydraulic fittings"],
		"controls":{"screens":{"title":"Welding screens and fire blanket bay","type":"design","reduction":60,"cost":900,"install":15,"minutes":0},
			"permit":{"title":"Hot-work permit and fire watch","type":"workflow","reduction":45,"cost":0,"install":0,"minutes":3}}},
	"guarding":{"title":"Machine guarding","examples":["Press brake point of operation","Cable stripper rollers","Lathe chuck and spindle"],
		"controls":{"interlock":{"title":"Interlocked guard","type":"design","reduction":85,"cost":1500,"install":25,"minutes":0},
			"guard_check":{"title":"Pre-use guard check","type":"workflow","reduction":35,"cost":0,"install":0,"minutes":1}}},
	"stored_energy":{"title":"Stored energy","examples":["Hydraulic press accumulators","Charged capacitors in drives","Spring-loaded clutch packs"],
		"controls":{"isolation":{"title":"Lockable isolation points","type":"design","reduction":75,"cost":1200,"install":20,"minutes":0},
			"lockout":{"title":"Lockout-tagout procedure","type":"workflow","reduction":45,"cost":0,"install":0,"minutes":2}}},
}

static func ensure(model) -> Dictionary:
	if not model.s.has(KEY): model.s[KEY]={"areas":[],"next":1,"obstructions":[],"next_obstruction":1,"egress":[]}
	return model.s[KEY]

static func sector_example(model, kind: String) -> String:
	var sector: int=clampi(int(model.s.get("business",{}).get("sector",0)),0,SECTORS.size()-1)
	return "%s: %s" % [SECTORS[sector],KINDS[kind].examples[sector]]

# --- Hazard areas and controls (MF-025) ---------------------------------------------------------

static func add_area(model, station: int, kind: String, rate: int) -> String:
	if station<0 or station>=model.s.stations.size(): return "Choose the machine where the hazard is."
	if not KINDS.has(kind): return "Choose a hazard: %s." % ", ".join(KINDS.keys())
	if rate<1 or rate>MAX_RATE: return "Exposure rate runs from 1 to %d per worked minute." % MAX_RATE
	var book: Dictionary=ensure(model)
	if book.areas.size()>=MAX_AREAS: return "Use at most %d hazard areas." % MAX_AREAS
	if book.areas.any(func(area): return int(area.station)==station and area.kind==kind): return "This hazard is already recorded at the machine."
	book.areas.append({"id":int(book.next),"station":station,"kind":kind,"rate":rate,"controls":[],"exposure":0,"exposed":{}})
	book.next=int(book.next)+1
	return "%s recorded at %s. %s" % [KINDS[kind].title,model.station_name(model.s.stations[station]),sector_example(model,kind)]

static func find_area(model, id: int) -> Dictionary:
	for area in model.s.get(KEY,{}).get("areas",[]):
		if int(area.id)==id: return area
	return {}

## Remaining share of the uncontrolled exposure, in percent, after every applied control.
static func residual(area: Dictionary) -> int:
	var left: int=100
	for control in area.controls: left=left*(100-int(KINDS[area.kind].controls[control].reduction))/100
	return left

static func apply_control(model, id: int, control: String) -> String:
	var area: Dictionary=find_area(model,id)
	if area.is_empty(): return "Choose a recorded hazard area."
	var options: Dictionary=KINDS[area.kind].controls
	if not options.has(control): return "Choose a control listed for %s." % KINDS[area.kind].title.to_lower()
	if control in area.controls: return "This control is already in place."
	var spec: Dictionary=options[control]
	if float(model.s.cash)<int(spec.cost): return "%s needs %s." % [spec.title,model.dollars(int(spec.cost))]
	var station: Dictionary=model.s.stations[int(area.station)]
	if int(spec.install)>0 and station.busy>=0: return "Let the running batch finish before installing %s." % spec.title.to_lower()
	area.controls.append(control)
	if int(spec.cost)>0: model.spend(int(spec.cost),"upkeep")
	if int(spec.install)>0: station.control_until=maxi(int(station.get("control_until",0)),int(model.s.minute)+int(spec.install))
	if int(spec.minutes)>0: station.control_minutes=int(station.get("control_minutes",0))+int(spec.minutes)
	var text: String="%s applied at %s (%s control). Remaining exposure %d%% of uncontrolled." % [spec.title,model.station_name(station),spec.type,residual(area)]
	model.log_event(text)
	return text

## Tick: exposure accrues to the area and the person processing there. Integer hundredths.
static func advance(model) -> void:
	var book: Dictionary=model.s[KEY]
	for area in book.areas:
		var station: Dictionary=model.s.stations[int(area.station)]
		if station.busy<0: continue
		var worker: Dictionary=model.s.workers[station.busy]
		if worker.task!="Processing" or model.station_outage_active(station) or not model.within_worker_calendar(worker): continue
		var dose: int=int(area.rate)*residual(area)
		area.exposure=int(area.exposure)+dose
		area.exposed[worker.name]=int(area.exposed.get(worker.name,0))+1
	if not book.obstructions.is_empty() or not book.egress.is_empty(): enforce(model)

## Who is exposed, to what, for how long, and what is in place.
static func exposure_lines(model) -> Array:
	var lines: Array=[]
	for area in model.s.get(KEY,{}).get("areas",[]):
		var people: Array=area.exposed.keys().map(func(name): return "%s %dm" % [name,int(area.exposed[name])])
		var controls: Array=area.controls.map(func(control): return KINDS[area.kind].controls[control].title)
		lines.append("%s at %s · index %.1f · %s · controls: %s · %s" % [KINDS[area.kind].title,model.station_name(model.s.stations[int(area.station)]),
			float(area.exposure)/100.0,", ".join(people) if not people.is_empty() else "nobody exposed yet",
			", ".join(controls) if not controls.is_empty() else "none",sector_example(model,area.kind)])
	return lines

## Run `sample` (a copy) for `minutes`. A named control goes in at the first idle minute of the machine.
static func measure(sample, id: int, control: String, minutes: int) -> Dictionary:
	var area: Dictionary=find_area(sample,id)
	var start: int=int(area.exposure)
	var cash: float=float(sample.s.cash)
	var completed: int=int(sample.s.completed)
	var worked: int=int(sample.s.stations[int(area.station)].worked)
	for minute in minutes:
		if sample.shift_ended(): break
		if control!="" and control not in find_area(sample,id).controls: apply_control(sample,id,control)
		sample.tick()
	area=find_area(sample,id)
	var minutes_worked: int=int(sample.s.stations[int(area.station)].worked)-worked
	var dose: float=float(int(area.exposure)-start)/100.0
	return {"exposure":dose,"completed":int(sample.s.completed)-completed,"worked_minutes":minutes_worked,
		"per_worked_minute":snappedf(dose/minutes_worked,0.01) if minutes_worked>0 else 0.0,"cash":float(sample.s.cash)-cash}

## Run the same orders with and without the control. Exposure is the index accrued over `minutes`.
static func compare_control(model, id: int, control: String, minutes: int) -> Dictionary:
	if find_area(model,id).is_empty() or not KINDS[find_area(model,id).kind].controls.has(control): return {"error":"Choose a recorded hazard area and one of its controls."}
	var first=model.copy_model()
	var second=model.copy_model()
	var a: Dictionary=measure(first,id,"",minutes)
	var b: Dictionary=measure(second,id,control,minutes)
	if control not in find_area(second,id).controls: return {"error":"The machine never stood idle long enough to fit the control."}
	var before: float=a.exposure
	var change: int=roundi(100.0*(b.exposure-before)/before) if before>0.0 else 0
	return {"same_orders":first.s.jobs.size()==second.s.jobs.size(),"without":a,"with":b,"exposure_change_percent":change,
		"control":KINDS[find_area(model,id).kind].controls[control].title,"note":DISCLAIMER}

# --- Obstructions, egress, envelopes (MF-024) ---------------------------------------------------

static func mark_egress(model, tiles: Array) -> String:
	if tiles.size()>model.MAX_SITE_SIZE*2: return "Mark at most %d emergency route tiles." % (model.MAX_SITE_SIZE*2)
	var cells: Array=[]
	for tile in tiles:
		if not tile is Array or tile.size()!=2 or not Units.whole(tile[0],0,model.MAX_SITE_SIZE-1) or not Units.whole(tile[1],0,model.MAX_SITE_SIZE-1): return "Emergency route tiles need whole [x, y] floor positions."
		if not model.floor_has(Vector2i(int(tile[0]),int(tile[1])))  or [int(tile[0]),int(tile[1])] in cells: return "Emergency route tiles must be distinct floor tiles."
		cells.append([int(tile[0]),int(tile[1])])
	ensure(model).egress=cells
	enforce(model)
	return "Emergency route marked over %d tiles." % cells.size()

static func place(model, name: String, kind: String, cell: Array, height_cm: int=120) -> String:
	if not Safety.note_ok(name) or name.length()>60: return "Name the item in 1–60 characters."
	if kind not in OBSTRUCTION_KINDS: return "Items are %s." % ", ".join(OBSTRUCTION_KINDS)
	if height_cm<1 or height_cm>MAX_HEIGHT_CM: return "Stack height runs from 1 to %d cm." % MAX_HEIGHT_CM
	if cell.size()!=2 or not model.floor_has(Vector2i(int(cell[0]),int(cell[1]))) or model.blocked(Vector2i(int(cell[0]),int(cell[1]))): return "Place the item on an open floor tile."
	var book: Dictionary=ensure(model)
	if book.obstructions.size()>=MAX_OBSTRUCTIONS: return "Use at most %d floor items." % MAX_OBSTRUCTIONS
	book.obstructions.append({"id":int(book.next_obstruction),"name":name.strip_edges(),"kind":kind,"cell":[int(cell[0]),int(cell[1])],"height_cm":height_cm})
	book.next_obstruction=int(book.next_obstruction)+1
	enforce(model)
	return "%s placed at column %d, row %d." % [name.strip_edges(),int(cell[0])+1,int(cell[1])+1]

static func relocate(model, id: int, cell: Array) -> String:
	for item in model.s.get(KEY,{}).get("obstructions",[]):
		if int(item.id)!=id: continue
		if cell.size()!=2 or not model.floor_has(Vector2i(int(cell[0]),int(cell[1]))) or model.blocked(Vector2i(int(cell[0]),int(cell[1]))): return "Move the item to an open floor tile."
		item.cell=[int(cell[0]),int(cell[1])]
		enforce(model)
		return "%s moved to column %d, row %d." % [item.name,int(cell[0])+1,int(cell[1])+1]
	return "Choose a placed item."

static func at(cell: Vector2i) -> String:
	return "column %d, row %d" % [cell.x+1,cell.y+1]

## Tiles a machine needs clear: its service side and the tiles touching its footprint.
static func envelope(model, index: int) -> Dictionary:
	var tiles: Dictionary={model.service_cell(index):true}
	for cell in model.station_cells(model.s.stations[index]):
		for step in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]: tiles[cell+step]=true
	for cell in model.station_cells(model.s.stations[index]): tiles.erase(cell)
	return tiles

## Named preflight warnings: {check, name, text, stations, stop}.
static func preflight(model) -> Array:
	var warnings: Array=[]
	var book: Dictionary=model.s.get(KEY,{})
	if book.is_empty(): return warnings
	var egress: Dictionary={}
	for tile in book.egress: egress[Vector2i(int(tile[0]),int(tile[1]))]=true
	var aisles: Dictionary={}
	var zones: Dictionary=Zones.tiles(model.s.get("site",{}))
	for tile in zones:
		if zones[tile]=="aisle": aisles[tile]=true
	var near_egress=func(cell: Vector2i) -> Array:
		var stations: Array=[]
		for index in model.s.stations.size():
			var service: Vector2i=model.service_cell(index)
			if absi(service.x-cell.x)+absi(service.y-cell.y)<=EGRESS_REACH: stations.append(index)
		return stations
	for item in book.obstructions:
		var cell: Vector2i=Vector2i(int(item.cell[0]),int(item.cell[1]))
		if egress.has(cell):
			warnings.append({"check":"egress","name":"Emergency route blocked","text":"Emergency route blocked: %s at %s." % [item.name,at(cell)],"stations":near_egress.call(cell),"stop":true})
		for index in model.s.stations.size():
			if envelope(model,index).has(cell):
				var station: String=model.station_name(model.s.stations[index])
				warnings.append({"check":"access","name":"Access blocked at %s" % station,"text":"Access blocked at %s: %s at %s is inside its working envelope." % [station,item.name,at(cell)],"stations":[index],"stop":true})
		if aisles.has(cell):
			warnings.append({"check":"housekeeping","name":"Aisle obstructed","text":"Housekeeping: %s left in the aisle at %s." % [item.name,at(cell)],"stations":[],"stop":false})
		if int(item.height_cm)>STACK_LIMIT_CM and item.kind in ["pallet","stock"]:
			warnings.append({"check":"load","name":"Unstable stack","text":"Load stability: %s stacked to %.1f m (scenario limit %.1f m)." % [item.name,int(item.height_cm)/100.0,STACK_LIMIT_CM/100.0],"stations":[],"stop":false})
	for index in model.s.stations.size():
		var station: String=model.station_name(model.s.stations[index])
		for cell in model.station_cells(model.s.stations[index]):
			if egress.has(cell):
				warnings.append({"check":"egress","name":"Emergency route blocked","text":"Emergency route blocked: %s stands on the marked route at %s." % [station,at(cell)],"stations":[index],"stop":true})
				break
		if egress.has(model.service_cell(index)):
			warnings.append({"check":"envelope","name":"Working envelope on route","text":"Working envelope of %s overlaps the emergency route at %s." % [station,at(model.service_cell(index))],"stations":[index],"stop":true})
	return warnings

## Stop machines named by stopping warnings; clear the stop when the condition clears.
static func enforce(model) -> void:
	var stops: Dictionary={}
	for warning in preflight(model):
		if not warning.stop: continue
		for index in warning.stations:
			if not stops.has(index): stops[index]=warning.name
	for index in model.s.stations.size():
		var station: Dictionary=model.s.stations[index]
		var current: String=str(station.get("holds",{}).get("obstruction",""))
		var wanted: String=str(stops.get(index,""))
		if current==wanted: continue
		if wanted.is_empty():
			Safety.release(station,"obstruction")
			model.log_event("%s cleared at %s. Work may continue." % [current,model.station_name(station)])
		else:
			Safety.hold(station,"obstruction",wanted)
			model.log_event("%s: work stopped at %s until the item is moved." % [wanted,model.station_name(station)])
			if station.busy>=0: model.trace_order(model.s.jobs[model.s.workers[station.busy].job],"%s. Work stopped until it is cleared." % wanted)

# --- Validation ----------------------------------------------------------------------------------

static func valid_state(state: Dictionary) -> bool:
	for station in state.stations:
		if station.has("control_until") and not Units.whole(station.control_until,1,2147483647): return false
		if station.has("control_minutes") and not Units.whole(station.control_minutes,1,60): return false
	if not state.has(KEY):
		return state.stations.all(func(station): return not station.get("holds",{}).has("obstruction"))
	var book=state[KEY]
	if not book is Dictionary or book.size()!=5: return false
	for key in ["areas","obstructions","egress"]:
		if not book.get(key) is Array: return false
	if not Units.whole(book.get("next"),1,100000) or not Units.whole(book.get("next_obstruction"),1,100000): return false
	if book.areas.size()>MAX_AREAS or book.obstructions.size()>MAX_OBSTRUCTIONS or book.egress.size()>48: return false
	var ids: Dictionary={}
	for area in book.areas:
		if not area is Dictionary or area.size()!=7 or not Units.whole(area.get("id"),1,int(book.next)-1) or ids.has(area.id): return false
		ids[area.id]=true
		if not Units.whole(area.get("station"),0,state.stations.size()-1) or not KINDS.has(area.get("kind")) or not Units.whole(area.get("rate"),1,MAX_RATE): return false
		if not area.get("controls") is Array or area.controls.size()>2 or not Units.whole(area.get("exposure"),0,2147483647) or not area.get("exposed") is Dictionary: return false
		var seen: Array=[]
		for control in area.controls:
			if not KINDS[area.kind].controls.has(control) or control in seen: return false
			seen.append(control)
		for name in area.exposed:
			if not name is String or not Units.whole(area.exposed[name],1,2147483647): return false
	ids={}
	for item in book.obstructions:
		if not item is Dictionary or item.size()!=5 or not Units.whole(item.get("id"),1,int(book.next_obstruction)-1) or ids.has(item.id): return false
		ids[item.id]=true
		var name=item.get("name")
		if not Safety.note_ok(name) or name.length()>60 or item.get("kind") not in OBSTRUCTION_KINDS or not Units.whole(item.get("height_cm"),1,MAX_HEIGHT_CM): return false
		if not Safety.valid_zone([item.get("cell")],24): return false
	if not Safety.valid_zone(book.egress.slice(0,12),24): return false
	for tile in book.egress:
		if not tile is Array or tile.size()!=2 or not Units.whole(tile[0],0,23) or not Units.whole(tile[1],0,23): return false
	return true
