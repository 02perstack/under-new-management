extends "res://tests/test_case.gd"
## Material-handling fleet: catalogue units, vehicle rules, licences, lanes and walkways, dock doors and
## trucks, receiving/shipping integration, deterministic save/load, Ghost copies and drawing.

const Model=preload("res://game/sim/simulation.gd")
const Vehicles=preload("res://game/sim/vehicles.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Variants=preload("res://game/sim/ghost_variants.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const WallView=preload("res://game/ui/wall_view.gd")
const VehicleArt=preload("res://game/render/vehicle_art.gd")

func run() -> void:
	catalogue_units()
	loads_need_suitable_units()
	licences_and_operators()
	competing_loads_share_one_truck()
	aisles_walkways_and_lanes()
	room_delivery()
	dock_doors_and_trucks()
	receiving_unload_needs_a_vehicle()
	shipping_load_needs_a_vehicle()
	save_load_is_deterministic()
	ghost_copies_fleet()
	validation_rejects_corruption()
	await main_screen_draws_fleet()
	if failures.is_empty():
		print("PASS: catalogue fleet units, hand-cart limit, lift and capacity rules, forklift licences, aisle widths, walkways, crossings and lanes, dock door occupancy, receiving and shipping vehicle gates, deterministic save/load, Ghost copies, validation and fleet drawing.")
	quit(1 if not failures.is_empty() else 0)

func idle_crew(model) -> void:
	for worker in model.s.workers: worker.skills=[]

func fleet_model(units: Array, docks: Array=[], trucks: Array=[], extra: Dictionary={}):
	var model=Model.new()
	idle_crew(model)
	var spec: Dictionary={"units":units,"docks":docks,"trucks":trucks}
	spec.merge(extra,true)
	var error: String=Vehicles.configure(model,spec)
	check(error.is_empty(),"fleet configures: "+error)
	return model

func run_until(model, minutes: int, done: Callable) -> bool:
	for minute in minutes:
		if done.call(): return true
		model.tick()
	return done.call()

func catalogue_units() -> void:
	var expected: Dictionary={
		"h03":{"name":"Counterbalance forklift","capacity_kg":2500,"width_cm":115,"minutes_per_tile":1,"lift":4.5,"licence":true},
		"h04":{"name":"Reach truck","capacity_kg":1600,"width_cm":120,"minutes_per_tile":1,"lift":9.0,"licence":true},
		"h02":{"name":"Electric pallet truck","capacity_kg":1800,"width_cm":80,"minutes_per_tile":1,"lift":0.2,"licence":true},
		"h01":{"name":"Pallet jack","capacity_kg":2000,"width_cm":80,"minutes_per_tile":3,"lift":0.2,"licence":false},
	}
	for type in expected:
		var entry: Dictionary=Vehicles.row(type)
		var want: Dictionary=expected[type]
		check(entry.name==want.name and int(entry.capacity_kg)==want.capacity_kg and int(entry.width_cm)==want.width_cm,"%s capacity and width from catalogue" % type)
		check(int(entry.minutes_per_tile)==want.minutes_per_tile and is_equal_approx(Vehicles.lift_m(entry),want.lift) and entry.licence==want.licence,"%s speed, lift and licence from catalogue" % type)
	check(Vehicles.row("h07").is_empty() and Vehicles.row("h09").is_empty(),"cranes and conveyors are not floor fleet units")
	check(Vehicles.hand_cart_kg()==150,"hand-cart limit comes from the catalogue")
	var model=Model.new()
	check(Vehicles.configure(model,{"units":[{"type":"h07","cell":[3,5]}]}).contains("catalogue carts or vehicles"),"rejects a crane as a fleet unit")
	check(Vehicles.configure(model,{"units":[{"type":"h03","cell":[2,2]}]}).contains("open floor"),"rejects parking on a machine")
	check(Vehicles.configure(model,{"units":[{"type":"h03","cell":[3,5]},{"type":"h01","cell":[3,5]}]}).contains("own tile"),"rejects two units on one tile")
	check(not model.s.has("fleet"),"failed configuration leaves no fleet")

func loads_need_suitable_units() -> void:
	var model=fleet_model([{"type":"h00","cell":[3,5]}])
	var heavy: String=Vehicles.request_move(model,{"kind":"receiving"},{"kind":"station","index":1},400,120)
	check(heavy.contains("hand cart is limited"),"a 400 kg load cannot go on a hand cart: "+heavy)
	var long: String=Vehicles.request_move(model,{"kind":"receiving"},{"kind":"station","index":1},40,200)
	check(long.contains("hand cart is limited"),"an oversize 200 cm load cannot go on a hand cart")
	check(Vehicles.request_move(model,{"kind":"receiving"},{"kind":"station","index":1},90,60).is_empty(),"a light short load can go on a hand cart")
	check(Vehicles.needs_vehicle(151,60) and Vehicles.needs_vehicle(10,121) and not Vehicles.needs_vehicle(150,120),"hand-cart limit boundaries")
	var parsed: Dictionary=Scenario.parse(FileAccess.get_file_as_string("res://Training/two-loads-one-dock.json"))
	check(parsed.has("model"),"warehouse scenario parses")
	var racks=parsed.model
	idle_crew(racks)
	racks.s.workers[0].licences=["forklift"]
	var error: String=Vehicles.configure(racks,{"units":[{"type":"h03","cell":[6,7],"name":"FLT 1"},{"type":"h04","cell":[7,8],"name":"Reach 1"}],"rack_heights_m":[6.0,0.0]})
	check(error.is_empty(),"rack fleet configures: "+error)
	var too_high: String=Vehicles.request_move(racks,{"kind":"receiving"},{"kind":"rack","index":0},2000)
	check(too_high.contains("lifts 4.5 m"),"no unit can put 2000 kg at 6 m (forklift too low, reach truck too light): "+too_high)
	check(Vehicles.request_move(racks,{"kind":"receiving"},{"kind":"rack","index":1},2000).is_empty(),"forklift takes 2000 kg to a floor-level rack")
	check(Vehicles.request_move(racks,{"kind":"receiving"},{"kind":"rack","index":0},1200).is_empty(),"1200 kg can go to the 6 m rack")
	racks.tick()
	var high: Dictionary=racks.s.fleet.moves[1]
	check(high.lift_m==6.0 and int(high.unit)==1,"the high rack move is given to the reach truck (unit %d)" % int(high.unit))
	check(int(racks.s.fleet.moves[0].unit)==0,"the heavy floor move is given to the forklift")
	var delivered: bool=run_until(racks,80,func(): return racks.s.fleet.moves.all(func(m): return m.status=="Done"))
	check(delivered,"both rack moves finish with one licensed driver")
	check(racks.validate_state() and Save.check_state(racks.s),"rack fleet state validates")

func licences_and_operators() -> void:
	var model=fleet_model([{"type":"h03","cell":[3,5],"name":"FLT 1"}])
	check(Vehicles.request_move(model,{"kind":"receiving"},{"kind":"station","index":1},900).is_empty(),"forklift move queued")
	for minute in 5: model.tick()
	var unit: Dictionary=model.s.fleet.units[0]
	check(int(unit.operator)==-1 and unit.get("note")=="licence" and unit.cell==[3,5],"forklift waits without a licensed operator")
	check(model.s.events.any(func(e): return "waiting for a licensed operator" in e),"waiting for a licence is logged")
	check(Vehicles.grant_licence(model,2,"forklift").is_empty() and model.s.workers[2].licences==["forklift"],"licence granted")
	check(Vehicles.grant_licence(model,2,"forklift").contains("already"),"licence not granted twice")
	check(Vehicles.grant_licence(model,2,"pilot").contains("forklift or crane"),"unknown licence rejected")
	model.tick()
	check(int(unit.operator)==2 and model.s.workers[2].task==Vehicles.DUTY,"licensed worker takes the controls")
	check(not model.available_for_assignment(model.s.workers[2],0),"a driving worker is not assigned production work")
	check(run_until(model,40,func(): return model.s.fleet.moves[0].status=="Done"),"forklift delivers once licensed")
	model.tick()
	check(int(unit.operator)==-1 and model.s.workers[2].task=="Available","operator released when the unit is idle")
	var jack=fleet_model([{"type":"h01","cell":[3,5],"name":"Jack"}])
	check(Vehicles.request_move(jack,{"kind":"receiving"},{"kind":"station","index":1},900).is_empty(),"pallet jack move queued")
	jack.tick()
	check(int(jack.s.fleet.units[0].operator)>=0,"pallet jack needs no licence but has an operator")
	var steps: int=0
	var start: Array=jack.s.fleet.units[0].cell.duplicate()
	for minute in 6: jack.tick()
	steps=absi(int(jack.s.fleet.units[0].cell[0])-int(start[0]))+absi(int(jack.s.fleet.units[0].cell[1])-int(start[1]))
	check(steps<=2,"pallet jack moves one tile per 3 minutes (moved %d)" % steps)
	var state: Dictionary=model.s.duplicate(true)
	state.workers[1].licences=["forklift","forklift"]
	check(not Vehicles.valid_state(state),"duplicate licence rejected")
	state.workers[1].licences=["pilot"]
	check(not Vehicles.valid_state(state),"unknown licence rejected in saves")
	state.workers[1].licences="forklift"
	check(not Vehicles.valid_state(state),"licences must be a list")

# ACC-982: one forklift and one licensed operator take two loads one after the other.
func competing_loads_share_one_truck() -> void:
	var model=fleet_model([{"type":"h03","cell":[3,5],"name":"FLT 1"}])
	model.s.workers[2].licences=["forklift"]
	check(Vehicles.request_move(model,{"kind":"receiving"},{"kind":"station","index":1},600).is_empty(),"first load queued")
	check(Vehicles.request_move(model,{"kind":"receiving"},{"kind":"station","index":2},450).is_empty(),"second load queued")
	model.tick()
	var moves: Array=model.s.fleet.moves
	check(moves[0].status!="Queued" and moves[1].status=="Queued" and int(moves[1].unit)<0,"the second load waits for the one truck")
	var worker: Dictionary=model.s.workers[2]
	worker.trial_absence_until=model.s.minute+3
	model.tick()
	check(int(model.s.fleet.units[0].operator)==-1 and worker.task=="Available" and moves[0].status!="Done","an absent operator leaves the controls and the load stays in custody")
	check(model.validate_state() and Save.check_state(model.s),"the interrupted move saves")
	check(run_until(model,80,func(): return moves.all(func(m): return m.status=="Done")),"both finish after the operator returns")
	check(int(moves[1].picked)>=int(moves[0].finished),"the second pickup follows the first delivery")

func aisles_walkways_and_lanes() -> void:
	var model=Model.new()
	var aisle: Array=[]
	for y in 10: aisle.append([5,y])
	model.s.site={"width":12,"height":10,"receiving":[0,5],"tile_cm":100,"zones":{"aisle":aisle}}
	check(Save.check_site(model.s.site),"aisle site validates")
	check(Vehicles.configure(model,{"units":[{"type":"h03","cell":[3,5]},{"type":"h01","cell":[3,6]}]}).is_empty(),"aisle fleet configures")
	var rules: Dictionary=Vehicles.floor_rules(model)
	var forklift: Dictionary=Vehicles.row("h03")
	var jack: Dictionary=Vehicles.row("h01")
	check(rules.aisles.get(Vector2i(5,4))==100,"one-lane aisle is 100 cm at a 1 m tile pitch")
	check(Vehicles.route(model,rules,forklift,Vector2i(3,5),Vector2i(9,5)).is_empty(),"115 cm forklift cannot pass a 100 cm aisle")
	check(not Vehicles.route(model,rules,jack,Vector2i(3,5),Vector2i(9,5)).is_empty(),"80 cm pallet jack passes the 100 cm aisle")
	check(Vehicles.request_move(model,{"kind":"receiving"},{"kind":"station","index":2},300).is_empty(),"move across the aisle can be requested")
	model.s.site.aisle_rules=[{"tile":[5,7],"direction":"both","width":2}]
	rules=Vehicles.floor_rules(model)
	var wide: Array=Vehicles.route(model,rules,forklift,Vector2i(3,5),Vector2i(9,5))
	check(not wide.is_empty() and wide.filter(func(t): return t.x==5)==[Vector2i(5,7)],"forklift crosses only at the two-lane aisle tile: "+str(wide))
	model.s.site.aisle_rules=[{"tile":[5,7],"direction":"east","width":2}]
	rules=Vehicles.floor_rules(model)
	check(not Vehicles.route(model,rules,forklift,Vector2i(3,5),Vector2i(9,5)).is_empty(),"one-way aisle allows eastbound travel")
	check(Vehicles.route(model,rules,forklift,Vector2i(9,5),Vector2i(3,5)).is_empty(),"one-way aisle blocks westbound forklift")
	var walk=Model.new()
	var walkways: Array=[]
	for y in 10: walkways.append([6,y])
	check(Vehicles.configure(walk,{"units":[{"type":"h03","cell":[3,5]}],"walkways":walkways,"crossings":[[6,8]]}).is_empty(),"walkway fleet configures")
	rules=Vehicles.floor_rules(walk)
	var crossing: Array=Vehicles.route(walk,rules,forklift,Vector2i(3,5),Vector2i(9,5))
	check(crossing.filter(func(t): return t.x==6)==[Vector2i(6,8)],"forklift crosses the pedestrian walkway only at the marked crossing")
	var walking: Array=Vehicles.route(walk,rules,jack,Vector2i(3,5),Vector2i(9,5))
	check(walking.size()<crossing.size() and Vector2i(6,5) in walking,"manual pallet jack may use the walkway")
	check(Vehicles.configure(walk,{"units":[{"type":"h03","cell":[3,5]}],"crossings":[[6,8]]}).contains("walkway"),"a crossing must be on a walkway")
	var lanes=Model.new()
	var lane: Array=[]
	for x in range(1,11): lane.append([x,6])
	check(Vehicles.configure(lanes,{"units":[{"type":"h03","cell":[3,5]}],"lanes":lane}).is_empty(),"lane fleet configures")
	rules=Vehicles.floor_rules(lanes)
	var driven: Array=Vehicles.route(lanes,rules,forklift,Vector2i(3,5),Vector2i(9,5))
	check(not driven.is_empty() and driven.slice(0,driven.size()-1).all(func(t): return t.y==6),"forklift keeps to the marked vehicle lane: "+str(driven))

func dock_doors_and_trucks() -> void:
	var model=fleet_model([{"type":"h01","cell":[3,6],"name":"Jack"},{"type":"h02","cell":[4,6],"name":"EPT"}],
		[{"name":"Door A","cell":[0,3],"direction":"in"}],
		[{"direction":"in","arrival":2,"pallets":2,"pallet_kg":800,"carrier":"North Freight"},
		{"direction":"in","arrival":3,"pallets":2,"pallet_kg":800,"carrier":"Lakeside"}])
	model.s.workers[1].licences=["forklift"]
	check(Vehicles.configure(Model.new(),{"units":[{"type":"h00","cell":[3,5]}],"docks":[{"cell":[0,3],"direction":"in"}],
		"trucks":[{"direction":"in","arrival":2,"pallets":1,"pallet_kg":800}]}).contains("No unit in the fleet"),"truck pallets need a suitable unit")
	check(Vehicles.configure(Model.new(),{"units":[{"type":"h01","cell":[3,5]}],"docks":[{"cell":[0,3],"direction":"in"}],
		"trucks":[{"direction":"out","arrival":2,"pallets":1,"pallet_kg":800}]}).contains("outbound dock door"),"outbound trucks need an outbound door")
	check(Vehicles.configure(Model.new(),{"units":[{"type":"h01","cell":[3,5]}],"docks":[{"cell":[0,5],"direction":"in"}],
		"trucks":[{"direction":"in","arrival":2,"pallets":1,"pallet_kg":800}]}).contains("apart from the receiving"),"an inbound door on the receiving tile is refused: its pallets could never be moved")
	for minute in 4: model.tick()
	var fleet: Dictionary=model.s.fleet
	check(fleet.trucks[0].phase=="At door" and fleet.docks[0].occupant=="truck:0","first truck occupies the only inbound door")
	check(fleet.trucks[1].phase=="Yard","second truck waits in the yard while the door is occupied")
	check(fleet.moves.size()==2 and fleet.moves.all(func(m): return int(m.truck)==0 and m.from.kind=="door" and m.to.kind=="receiving"),"unloading creates door-to-receiving pallet moves")
	check(model.validate_state() and Save.check_state(model.s),"busy dock state validates")
	var first_left: bool=run_until(model,120,func(): return fleet.trucks[0].phase=="Departed")
	check(first_left,"first truck departs after its pallets are moved")
	model.tick()
	check(fleet.trucks[1].phase=="At door" and fleet.docks[0].occupant=="truck:1","second truck takes the door once it is free")
	check(run_until(model,160,func(): return fleet.trucks[1].phase=="Departed"),"second truck is unloaded and departs")
	check(fleet.docks[0].occupant=="" and fleet.moves.all(func(m): return m.status=="Done"),"door is free and all moves are done")
	check(fleet.units.any(func(u): return int(u.worked)>0),"units record their work")
	check(model.validate_state() and Save.check_state(model.s),"finished dock state validates")

func receiving_scenario(fleet):
	var source: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Training/two-loads-one-dock.json"))
	source.receiving.dock_skill=0
	var parsed: Dictionary=Scenario.parse(JSON.stringify(source))
	check(parsed.has("model"),"staffed receiving scenario parses: "+str(parsed.get("error","")))
	var model=parsed.model
	model.s.workers[3].skills=[]
	if fleet!=null:
		var error: String=Vehicles.configure(model,fleet)
		check(error.is_empty(),"receiving fleet configures: "+error)
	return model

func receiving_unload_needs_a_vehicle() -> void:
	var control=receiving_scenario(null)
	check(run_until(control,60,func(): return control.s.supply.receiving.receipts.size()>0 or Model.Receiving.ready(control.s.supply.receiving.dock,control.s.minute)),"control unload finishes")
	var control_done: int=control.s.minute
	var model=receiving_scenario({"units":[{"type":"h01","cell":[3,7],"name":"Jack"}],"docks":[{"name":"Goods in","cell":[0,4],"direction":"in"}]})
	var finished: bool=run_until(model,90,func(): return Model.Receiving.ready(model.s.supply.receiving.dock,model.s.minute) or model.s.supply.receiving.receipts.size()>0)
	check(finished,"unloading finishes with a pallet jack at the inbound door")
	check(model.s.minute>=control_done,"waiting for the vehicle never speeds unloading up")
	check(model.s.events.any(func(e): return "Jack sent to Goods in" in e),"the pallet jack is sent to the inbound door")
	check(model.validate_state() and Save.check_state(model.s),"receiving with fleet validates")
	var stuck=receiving_scenario({"units":[{"type":"h00","cell":[3,7],"name":"Cart"}],"docks":[{"name":"Goods in","cell":[0,4],"direction":"in"}]})
	for minute in 50: stuck.tick()
	var dock: Dictionary=stuck.s.supply.receiving.dock
	check(not dock.is_empty() and int(dock.unload_left)==int(stuck.s.supply.receiving.unload_minutes),"a 300 kg delivery cannot be unloaded with only a hand cart")
	check(stuck.s.fleet.docks[0].occupant=="receiving","the waiting delivery holds the inbound door")
	check(stuck.validate_state() and Save.check_state(stuck.s),"stuck receiving still validates")

func shipping_run(fleet, licences: bool):
	var parsed: Dictionary=Scenario.parse(FileAccess.get_file_as_string("res://Training/fabrication-shop.json"))
	var model=parsed.model
	if licences:
		for worker in model.s.workers: worker.licences=["forklift"]
	if fleet!=null: check(Vehicles.configure(model,fleet).is_empty(),"shipping fleet configures")
	while not model.shift_ended(): model.tick()
	return model

func shipping_load_needs_a_vehicle() -> void:
	var control=shipping_run(null,false)
	var crate: Dictionary=control.s.jobs[2]
	check(crate.has("dispatched_at"),"control crate is dispatched")
	var fleet: Dictionary={"units":[{"type":"h03","cell":[9,8],"name":"FLT 1"}],"docks":[{"name":"Goods out","cell":[11,5],"direction":"out"}]}
	var unlicensed=shipping_run(fleet,false)
	var held: Dictionary=unlicensed.s.jobs[2]
	check(not held.has("dispatched_at") and held.get("trace",[]).any(func(line): return "suitable vehicle" in line),"180 kg crate stays staged without a licensed forklift driver")
	check(unlicensed.s.jobs[0].has("dispatched_at") and unlicensed.s.jobs[1].has("dispatched_at"),"light cartons still leave through the outbound door")
	check(unlicensed.validate_state() and Save.check_state(unlicensed.s),"held outbound load validates")
	var licensed=shipping_run(fleet,true)
	check(licensed.s.jobs[2].has("dispatched_at"),"licensed forklift loads the crate")
	check(licensed.s.events.any(func(e): return "FLT 1 sent to Goods out" in e),"forklift is pre-positioned at the outbound door")
	check(licensed.validate_state() and Save.check_state(licensed.s),"licensed outbound state validates")

func busy_fleet():
	var model=fleet_model([{"type":"h03","cell":[3,6],"name":"FLT 1"},{"type":"h01","cell":[4,6],"name":"Jack"}],
		[{"name":"Door A","cell":[0,3],"direction":"in"},{"name":"Door B","cell":[11,4],"direction":"both"}],
		[{"direction":"in","arrival":2,"pallets":3,"pallet_kg":1200,"carrier":"North Freight"},
		{"direction":"out","arrival":4,"pallets":2,"pallet_kg":700,"carrier":"Coastline"}])
	model.s.workers[0].licences=["forklift"]
	return model

func save_load_is_deterministic() -> void:
	var model=busy_fleet()
	for minute in 9: model.tick()
	check(model.s.fleet.moves.any(func(m): return m.status in ["To pickup","Carrying"]),"fixture has moves in progress")
	var saved: String=JSON.stringify({"current":model.s})
	var data: Dictionary=SaveValidation.normalize(JSON.parse_string(saved))
	check(Save.check_state(data.current),"saved fleet state validates after JSON round trip")
	var restored=Model.new()
	restored.s=data.current
	check(restored.validate_state(),"restored model validates")
	for minute in 60:
		model.tick()
		restored.tick()
	var left=SaveValidation.normalize(JSON.parse_string(JSON.stringify(model.s)))
	var right=SaveValidation.normalize(JSON.parse_string(JSON.stringify(restored.s)))
	check(left.fleet==right.fleet and left.events==right.events and left.workers==right.workers,"save/load continues identically")
	var legacy: Dictionary=model.s.duplicate(true)
	legacy.erase("fleet")
	for worker in legacy.workers:
		if worker.task==Vehicles.DUTY: worker.task="Available"
	check(Save.check_state(legacy),"old saves without fleet still load")
	var old=Model.new()
	old.s=legacy
	for minute in 5: old.tick()
	check(old.validate_state() and not old.s.has("fleet"),"old saves keep running without a fleet")
	var orphan: Dictionary=legacy.duplicate(true)
	orphan.workers[0].task=Vehicles.DUTY
	check(not Save.check_state(orphan),"a driver without a fleet is rejected")

func ghost_copies_fleet() -> void:
	var model=busy_fleet()
	for minute in 6: model.tick()
	var ghost=model.copy_model()
	check(ghost.s.fleet==model.s.fleet,"Ghost copy carries the fleet")
	var before: String=JSON.stringify(model.s.fleet)
	for minute in 20: ghost.tick()
	check(JSON.stringify(model.s.fleet)==before,"running the Ghost leaves the live fleet unchanged")
	check(ghost.s.fleet!=model.s.fleet,"the Ghost fleet advanced on its own")
	for minute in 20: model.tick()
	check(JSON.stringify(model.s.fleet)==JSON.stringify(ghost.s.fleet),"Ghost and live fleets agree after the same minutes")
	var pair=Variants.restore_models(JSON.parse_string(JSON.stringify({"plan":model.s,"baseline":ghost.s})))
	check(pair.has("plan") and pair.plan.s.has("fleet") and pair.baseline.s.has("fleet"),"Ghost variants restore fleet state: "+str(pair.get("error","")))

func validation_rejects_corruption() -> void:
	var model=busy_fleet()
	for minute in 9: model.tick()
	check(Vehicles.valid_state(model.s),"fixture validates")
	var active: int=model.s.fleet.units.find_custom(func(u): return int(u.move)>=0)
	var cases: Dictionary={
		"unknown unit type":func(s): s.fleet.units[0].type="h07",
		"progress past speed":func(s): s.fleet.units[1].progress=3,
		"two units on one tile":func(s): s.fleet.units[1].cell=s.fleet.units[0].cell.duplicate(),
		"unit move missing":func(s): s.fleet.units[active].move=999,
		"move claims wrong unit":func(s): s.fleet.moves.filter(func(m): return m.status!="Queued" and m.status!="Done")[0].unit=1-active,
		"truck at door without door":func(s): s.fleet.docks[0].occupant="",
		"door names unknown truck":func(s): s.fleet.docks[1].occupant="truck:9",
		"departed truck with pallets left":func(s): s.fleet.trucks[0].merge({"phase":"Departed","departed":s.minute},true),
		"scheduled truck in the past":func(s): s.fleet.trucks.append({"id":2,"direction":"in","arrival":1,"pallets":1,"pallet_kg":10,"pallet_cm":120,"carrier":"X","phase":"Scheduled","door":-1,"handled":0}),
		"unlicensed forklift operator":func(s): unlicensed_operator(s),
		"driver not on a unit":func(s): s.workers[2].task=Vehicles.DUTY,
		"bad door direction":func(s): s.fleet.docks[0].direction="sideways",
		"over-heavy move":func(s): s.fleet.moves[0].kg=50000,
		"move ids out of order":func(s): s.fleet.moves.reverse(),
		"walkway off site":func(s): s.fleet.walkways=[[30,1]],
		"fleet is not an object":func(s): s.fleet=[],
	}
	for label in cases:
		var state: Dictionary=model.s.duplicate(true)
		cases[label].call(state)
		check(not Vehicles.valid_state(state),"rejects "+label)
		check(not Save.check_state(state),"save validation rejects "+label)
		# E1: the per-tick check runs the same system list as the load check.
		var running=model.copy_model()
		running.s=state
		check(not running.validate_state(),"per-tick validation rejects "+label)

func unlicensed_operator(state: Dictionary) -> void:
	for unit in state.fleet.units:
		if int(unit.operator)>=0: state.workers[int(unit.operator)].task="Available"
		unit.operator=-1
	state.fleet.units[0].operator=3
	state.workers[3].task=Vehicles.DUTY

func main_screen_draws_fleet() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.reset_shift(false)
	game.shell.enter_session()
	idle_crew(game.model)
	game.model.s.workers[0].licences=["forklift"]
	var error: String=Vehicles.configure(game.model,{"units":[{"type":"h03","cell":[3,6]},{"type":"h04","cell":[4,6]},{"type":"h02","cell":[5,6]},{"type":"h01","cell":[6,6]},{"type":"h00","cell":[7,6]}],
		"docks":[{"name":"Door A","cell":[0,3],"direction":"in"},{"name":"Door B","cell":[11,4],"direction":"out"}],
		"trucks":[{"direction":"in","arrival":1,"pallets":2,"pallet_kg":900},{"direction":"out","arrival":1,"pallets":1,"pallet_kg":400},{"direction":"in","arrival":2,"pallets":1,"pallet_kg":300}]})
	check(error.is_empty(),"drawn fleet configures: "+error)
	for minute in 5: game.model.tick()
	check(game.model.s.fleet.trucks[0].phase=="At door" and game.model.s.fleet.trucks[2].phase=="Yard","drawing fixture has trucks at doors and in the yard")
	game.refresh(); game.queue_redraw()
	await process_frame
	await process_frame
	check(game.is_inside_tree(),"main screen draws forklifts, reach truck, pallet trucks, operators and docked trucks without errors")
	# A unit that moves one tile this minute is drawn part-way while the game runs, and on its tile when paused.
	var unit: Dictionary=game.model.s.fleet.units[0]
	var from: Vector2i=game.model.cell_vec(unit.cell)
	VehicleArt.glide_point(game,game.model,0,from)
	unit.cell=[from.x,from.y+1]
	game.running=true
	game.speed=2
	game.accumulator=0.15
	var halfway: Vector2=VehicleArt.glide_point(game,game.model,0,game.model.cell_vec(unit.cell))
	check(halfway.is_equal_approx(Vector2(from)+Vector2(0,0.5)),"a moving unit glides between tiles: "+str(halfway))
	game.running=false
	check(VehicleArt.glide_point(game,game.model,0,game.model.cell_vec(unit.cell))==Vector2(from+Vector2i(0,1)),"a paused unit stands on its tile")
	game.queue_free()
	await process_frame

func room_delivery() -> void:
	var model=fleet_model([{"type":"h03","cell":[0,5]}],[{"direction":"both","cell":[9,6]}])
	model.s.workers[0].licences=["forklift"]
	model.s.site={"width":12,"height":10,"receiving":[0,5],"tile_cm":200,"rooms":[
		{"name":"Store","access":"qualified","capacity":2,"bounds":[8,6,2,2]}]}
	var door=Vector2i(9,7)
	var outside=Vector2i(9,8)
	var target=Vector2i(9,6)
	var start=Vector2i(8,5)
	var path=model.operational_path(start,target)
	check(path.has([9,8]) and path.has([9,7]),"walking into a room uses its south doorway")
	for kind in Vehicles.driven_types():
		var route=Vehicles.route(model,Vehicles.floor_rules(model),Vehicles.row(kind),start,target)
		check(route.has(outside) and route.has(door),"room doorway used by "+kind)
	var closed: Array=[]
	for y in model.site_height():
		closed.append(".........#.." if y==8 else "............")
	model.s.site.mask=closed
	check(model.operational_path(start,target).is_empty(),"blocking the doorway cannot create another opening")
	model.s.site.erase("mask")
	var view=WallView.new()
	for turn in 4:
		view.turn=turn
		for mode in 3:
			view.mode=mode
			var segments=view.segments(model)
			var west_wall=false
			var closed_door=false
			for segment in segments:
				if segment.kind!="room": continue
				if segment.a.x==7.5 and segment.b.x==7.5: west_wall=true
				if segment.a.y==7.5 and segment.b.y==7.5 and segment.a.x<9 and segment.b.x>9: closed_door=true
			check(west_wall and not closed_door,"drawn wall and opening match the route")
			check(model.operational_path(start,target)==path,"wall display leaves walking route intact")
	var move_error=Vehicles.request_move(model,{"kind":"receiving"},{"kind":"door","index":0},500,120,-1,201)
	check(move_error.is_empty(),"queue a wide pallet")
	model.tick()
	var move=model.s.fleet.moves[0]
	check(move.status=="Queued" and move.get("note")=="unreachable","201 cm load waits at a 200 cm opening")
	check(str(model.s.events).contains("201 cm load is too wide"),"the waiting move explains loaded clearance")
	model.s.site.tile_cm=201
	check(run_until(model,10,func(): return move.status=="Carrying"),"same pallet picked up once clearance fits")
	model.s.fleet.walkways=[[9,7]]
	for minute in 14: model.tick()
	check(move.status=="Carrying" and model.s.fleet.units[0].get("note")=="route","blocked opening holds the active delivery")
	check(str(model.s.events).contains("room doorway is blocked"),"the active unit identifies the blocked doorway")
	var restored=Model.new()
	restored.s=SaveValidation.normalize(JSON.parse_string(JSON.stringify(model.s)))
	var resumed=restored.s.fleet.moves[0]
	check(Save.check_state(restored.s),"waiting delivery survives save validation")
	restored.s.fleet.walkways=[]
	check(run_until(restored,45,func(): return resumed.status=="Done"),"reopened doorway completes the original saved delivery")
	check(resumed.id==move.id and restored.s.fleet.moves.size()==1,"one delivery keeps its identity")
