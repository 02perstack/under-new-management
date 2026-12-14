extends SceneTree
## Site placement (ACC-050..ACC-054): every non-machine catalogue item is placed, moved and
## dismantled at its real footprint and price; placement rules (footprint, clearance, outer-wall doors,
## leveller beside a door, crane bays, rotation, aisles), charges, 40% refunds and undo/redo shared with
## machine edits; simulation effects (warehouse racks, fleet units, rooms, crane rule, packing, staging,
## own vehicles, walkways and lanes, walls, the leveller rule); save round trips and validation; and the
## Build screen and floor tool drive it end to end.

const Model=preload("res://game/sim/simulation.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const PlacementTool=preload("res://game/ui/placement_tool.gd")
const Cranes=preload("res://game/sim/crane_zones.gd")
const RoomWorks=preload("res://game/sim/room_works.gd")
const Rooms=preload("res://game/sim/room_abilities.gd")
const Vehicles=preload("res://game/sim/vehicles.gd")
const Warehouse=preload("res://game/sim/warehouse.gd")
const Shipping=preload("res://game/sim/shipping.gd")
const FloorArt=preload("res://game/render/floor_art.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const L=preload("res://game/ui/localization.gd")
const ScenarioIo=preload("res://game/sim/scenario_io.gd")
const PlannerStructure=preload("res://game/sim/planner_structure.gd")

var failures: Array[String]=[]
var counts: Dictionary={}

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	counts.checks=int(counts.get("checks",0))+1
	if not condition:
		failures.append(label)
		printerr("FAIL: "+label)

func settle(frames: int=3) -> void:
	for i in frames: await process_frame

func run() -> void:
	catalogue_specs_and_prices()
	placement_rules()
	charges_refunds_and_undo()
	warehouse_racks_add_capacity()
	fleet_units_join_vehicles()
	rooms_activate_abilities()
	crane_rule_direction()
	crane_is_booked()
	packing_staging_and_own_vehicles()
	walkways_lanes_and_walls()
	leveller_rule_direction()
	machines_respect_placed_items()
	preview_matches_commit()
	save_round_trip_and_validation()
	await build_screen_end_to_end()
	print("site placement checks: %d" % int(counts.get("checks",0)))
	if failures.is_empty(): print("PASS: site placement, effects, persistence and Build screen")
	quit(1 if not failures.is_empty() else 0)


func valid_copy(model) -> bool:
	var parsed=JSON.parse_string(JSON.stringify(model.s))
	return Save.check_state(Save.normalize(parsed))


func item(model, uid: int) -> Dictionary:
	var index: int=Placement.find(model.s,uid)
	return model.s.site_items[index] if index>=0 else {}


func catalogue_specs_and_prices() -> void:
	var sections: Dictionary=Catalogue.SECTIONS
	var total: int=0
	for section in sections:
		for row in Catalogue.data().get(section,[]):
			total+=1
			check(Placement.placeable(str(row.id)),"%s (%s) is placeable" % [row.name,section])
			check(Placement.price(str(row.id))>=150 and Placement.price(str(row.id))%50==0,"%s has a $50-step price of at least $150" % row.name)
			var layer: String=Placement.layer(str(row.id))
			if layer in ["object","floor","door"] and FloorArt.sprite(str(row.id)).has("footprint"):
				check(FloorArt.item_size(str(row.id))==Placement.default_size(str(row.id)),"%s footprint matches its real-scale sprite" % row.name)
	check(total==55,"55 non-machine catalogue rows: %d" % total)
	check(Placement.price("s00")==300 and Placement.price("h03")==7000 and Placement.price("y00")==3500,"prices follow the machine rule (quarter of reference cost)")
	check(Placement.price("r00")==1600 and Placement.price("r00",Vector2i(4,4))==2600,"room price grows with its area")
	check(Placement.footprint("s00",0)==Vector2i(2,1) and Placement.footprint("s00",1)==Vector2i(1,2) and Placement.footprint("s00",3)==Vector2i(1,2),"rotation turns the footprint")
	check(Placement.footprint("r10",1,Vector2i(4,3))==Vector2i(4,3),"rooms keep their drawn size")
	check(Placement.refund({"cost":300})==120,"40% refund like machines")


func placement_rules() -> void:
	var model=Model.new()
	check(Placement.check(model,"s00",Vector2i(2,2))!="","racks cannot cover a machine")
	check(Placement.check(model,"s00",Vector2i(1,3))!="","racks cannot cover a machine service tile")
	check(Placement.check(model,"s04",Vector2i(0,5))!="","racks cannot cover receiving")
	check(Placement.check(model,"s00",Vector2i(4,0),2)!="","the access tile in front must be on the floor")
	check(Placement.check(model,"s00",Vector2i(4,1)).is_empty(),"a rack fits on free floor: "+Placement.check(model,"s00",Vector2i(4,1)))
	check(Placement.check(model,"s00",Vector2i(11,1)).contains("fit"),"a 2-tile rack cannot hang off the floor edge")
	check(Placement.check(model,"s00",Vector2i(11,1),1).is_empty(),"rotated a quarter it fits: "+Placement.check(model,"s00",Vector2i(11,1),1))
	check(Placement.check(model,"s04",Vector2i(1,8))!="","items cannot sit on a person")
	check(Placement.check(model,"y00",Vector2i(5,5))!="","dock doors only on an outer wall")
	check(Placement.check(model,"y00",Vector2i(0,1)).is_empty(),"a dock door on the west wall")
	check(Placement.dims_for(model,"y00",Vector2i(0,1),0,Vector2i.ZERO)==Vector2i(1,2),"a west-wall door runs along the wall")
	check(Placement.check(model,"y03",Vector2i(5,5))!="","a leveller needs a dock door beside it")
	check(Placement.check(model,"p06",Vector2i(0,1))!="","an own vehicle needs a dock door")
	# Clearance: a wall line cutting the floor in two is refused at the last section.
	var walls=Model.new()
	walls.s.cash=50000
	var placed: int=0
	for y in [0,2,4,6]:
		if Placement.place(walls,"y06",Vector2i(6,y),1).begins_with("Placed"): placed+=1
	check(placed==4,"four wall sections fit: %d" % placed)
	check(Placement.check(walls,"y06",Vector2i(6,8),1).contains("reachable"),"the wall that would cut machines off from receiving is refused: "+Placement.check(walls,"y06",Vector2i(6,8),1))
	# Aisles stay clear.
	var aisle=Model.new()
	aisle.s.site={"width":12,"height":10,"receiving":[0,5],"zones":{"aisle":[[5,1],[6,1]]}}
	check(Placement.check(aisle,"s00",Vector2i(5,1))=="Keep marked aisles clear.","racks keep off marked aisles")
	# Crane bay rules.
	var cranes=Model.new()
	cranes.s.cash=100000
	check(Placement.check(cranes,"h07",Vector2i(0,0),0,Vector2i(10,10))!="","a crane bay wider than the bridge span is refused")
	check(Placement.check(cranes,"h07",Vector2i(0,0),0,Vector2i(1,4))!="","a crane bay is at least 2 x 2")
	check(Placement.place(cranes,"h07",Vector2i(6,0),0,Vector2i(6,9)).begins_with("Placed"),"a 12 x 18 m runway bay fits")
	check(Placement.check(cranes,"h07",Vector2i(4,2),0,Vector2i(4,4)).contains("overlap"),"crane bays may not overlap")
	# Rooms may cover machines but not other rooms.
	var rooms=Model.new()
	rooms.s.cash=100000
	check(Placement.place(rooms,"r10",Vector2i(7,1),0,Vector2i(3,3)).begins_with("Placed"),"a room may enclose a machine")
	check(Placement.check(rooms,"r11",Vector2i(8,2),0,Vector2i(2,2))=="Rooms may not overlap.","rooms may not overlap")


## #80: the previews need no screen, change nothing and agree with the commit on the same state.
func preview_matches_commit() -> void:
	var model=Model.new()
	model.s.cash=20000
	var before: String=JSON.stringify(model.s)
	var site: Dictionary=PlacementTool.site_plan(model,"s00",Vector2i(4,1),0,Placement.default_size("s00"),-1)
	var machine: Dictionary=PlacementTool.machine_plan(model,0,Vector2i(5,7),0,Vector2i.ONE,-1,[])
	var taken: Dictionary=PlacementTool.machine_plan(model,0,model.cell_vec(model.s.stations[0].cell),0,Vector2i.ONE,-1,[])
	check(JSON.stringify(model.s)==before,"a preview changes nothing")
	check(site.error.is_empty() and Placement.place(model,"s00",Vector2i(4,1)).begins_with("Placed"),"a site preview with no error commits")
	check(PlacementTool.site_plan(model,"s00",Vector2i(4,1),0,Placement.default_size("s00"),-1).error==Placement.check(model,"s00",Vector2i(4,1)),"a site preview refuses what the commit refuses")
	check(machine.error.is_empty() and model.place(0,Vector2i(5,7)).begins_with("Layout updated"),"a machine preview with no error commits")
	check(not taken.error.is_empty() and not model.place(0,model.cell_vec(model.s.stations[0].cell)).begins_with("Layout updated"),"a machine preview refuses an occupied tile")


func charges_refunds_and_undo() -> void:
	var model=Model.new()
	var cash: float=model.s.cash
	var message: String=Placement.place(model,"s00",Vector2i(4,1))
	check(message.begins_with("Placed"),"rack placed: "+message)
	check(is_equal_approx(model.s.cash,cash-300),"price charged")
	var uid: int=int(model.s.site_items[0].uid)
	check(int(item(model,uid).cost)==300 and model.s.events.any(func(e): return str(e).contains("Installed Selective pallet rack ($300)")),"price recorded on the item and in the log")
	check(Placement.move(model,uid,Vector2i(4,6),1).begins_with("Moved") and is_equal_approx(model.s.cash,cash-400),"moving costs $100 and keeps the item")
	check(item(model,uid).size==[1,2],"the moved rack is turned a quarter")
	var after_move: float=model.s.cash
	check(Placement.dismantle(model,uid).contains("$120") and is_equal_approx(model.s.cash,after_move+120),"dismantle refunds 40%")
	check(not model.s.has("site_items"),"no placed items remain")
	check(Placement.undo(model)=="Layout change undone." and model.s.site_items.size()==1 and is_equal_approx(model.s.cash,after_move),"undo restores the rack and takes back the refund")
	check(Placement.redo(model)=="Layout change redone." and not model.s.has("site_items"),"redo dismantles it again")
	# One undo order with machine edits.
	var mixed=Model.new()
	mixed.s.cash=20000
	Placement.place(mixed,"s00",Vector2i(4,1))
	var stations: int=mixed.s.stations.size()
	check(mixed.place(0,Vector2i(5,7)).begins_with("Layout updated"),"a machine is placed after the rack")
	check(Placement.undo(mixed)=="Layout change undone." and mixed.s.stations.size()==stations and mixed.s.site_items.size()==1,"undo takes the newer machine first")
	check(Placement.undo(mixed)=="Layout change undone." and not mixed.s.has("site_items"),"then the rack")
	check(Placement.redo(mixed)=="Layout change redone." and mixed.s.site_items.size()==1 and mixed.s.stations.size()==stations,"redo brings the rack back first")
	check(Placement.redo(mixed)=="Layout change redone." and mixed.s.stations.size()==stations+1,"then the machine")
	mixed.tick()
	check(Placement.undo(mixed)!="Layout change undone." or mixed.s.stations.size()==stations,"undo after time passes follows the machine rule")
	var poor=Model.new()
	poor.s.cash=100
	check(Placement.place(poor,"s01",Vector2i(4,1))=="Insufficient cash for this change. Wait for customer payments or choose a cheaper option.","items cost real money")


func warehouse_site():
	var model=Model.new()
	model.start_business(1)
	var error: String=Warehouse.configure(model,{"intake_capacity":40,"transfer_minutes":4,"opening_locations":[-1,-1,-1],
		"locations":[{"name":"Rack A","cell":[5,8],"capacity":20}]})
	check(error.is_empty(),"warehouse configures: "+error)
	model.s.cash=60000
	return model


func warehouse_racks_add_capacity() -> void:
	var model=warehouse_site()
	check(model.move_stock_lot(0,1).contains("valid"),"no second rack before placement")
	var message: String=Placement.place(model,"s00",Vector2i(4,1))
	check(message.begins_with("Placed") and message.contains("64-unit"),"a selective rack becomes a 64-unit rack location: "+message)
	var racks: Array=model.s.supply.warehouse.locations
	check(racks.size()==2 and racks[1].name=="Selective pallet rack" and racks[1].cell==[4,2] and model.warehouse_capacity(1)==64,"the rack face is the access tile in front")
	check(model.move_stock_lot(0,1).begins_with("Moving lot"),"stock can be put away into the placed rack")
	check(valid_copy(model),"a warehouse with a placed rack saves valid")
	var uid: int=int(model.s.site_items[0].uid)
	check(Placement.dismantle(model,uid).contains("transfer") or Placement.dismantle(model,uid).contains("Empty"),"a rack in use cannot be dismantled")
	var empty=warehouse_site()
	Placement.place(empty,"s01",Vector2i(4,1))
	Placement.place(empty,"s04",Vector2i(9,4))
	check(empty.s.supply.warehouse.locations.size()==3,"two placed racks")
	check(Placement.dismantle(empty,int(empty.s.site_items[0].uid)).begins_with("Dismantled"),"an empty rack comes out")
	check(empty.s.supply.warehouse.locations.map(func(r): return r.name)==["Rack A","Bin shelving"],"later racks keep their stock records")
	check(valid_copy(empty),"renumbered warehouse saves valid")
	var plain=Model.new()
	check(Placement.place(plain,"s00",Vector2i(4,1)).contains("layout only") and Placement.storage_slots(plain.s)==8,"without a warehouse a rack is layout only and counted as floor slots")


func fleet_units_join_vehicles() -> void:
	var model=Model.new()
	model.s.cash=60000
	check(Vehicles.request_move(model,{"kind":"receiving"},{"kind":"station","index":1},900)!="","no fleet, no pallet move")
	check(Placement.place(model,"h01",Vector2i(3,6)).begins_with("Placed"),"a pallet jack is bought")
	check(model.s.fleet.units.size()==1 and model.s.fleet.units[0].type=="h01" and model.s.fleet.units[0].home==[3,6] and model.s.fleet.placed,"it joins the fleet parked on its tile")
	check(Vehicles.request_move(model,{"kind":"receiving"},{"kind":"station","index":1},900).is_empty(),"the fleet now moves a 900 kg pallet")
	check(Placement.place(model,"h03",Vector2i(3,6))!="","two units cannot share a tile")
	check(Placement.place(model,"h03",Vector2i(4,6)).begins_with("Placed") and model.s.fleet.units[1].name=="Counterbalance forklift","a forklift joins")
	check(valid_copy(model),"placed fleet saves valid")
	for minute in 3:
		model.s.minute+=1
		Vehicles.advance(model)
	var jack: int=Placement.find(model.s,int(model.s.site_items[0].uid))
	var busy: bool=int(model.s.fleet.units[0].move)>=0
	check(not busy or Placement.dismantle(model,int(model.s.site_items[jack].uid)).contains("idle"),"a unit on a move cannot be sold")
	var spare=Model.new()
	Placement.place(spare,"h00",Vector2i(3,6))
	check(Placement.dismantle(spare,int(spare.s.site_items[0].uid)).begins_with("Dismantled") and not spare.s.has("fleet"),"selling the only placed unit removes the empty placed fleet")


func rooms_activate_abilities() -> void:
	var model=Model.new()
	model.s.cash=60000
	check(Rooms.repair_minutes(model,26)==26,"no maintenance bay, normal repair")
	check(Placement.place(model,"r10",Vector2i(4,0)).begins_with("Placed"),"maintenance bay placed")
	check(model.s.site.rooms[0].kind=="r10" and model.s.site.rooms[0].bounds==[4,0,3,2],"it is a planner room of that catalogue kind")
	check(Rooms.repair_minutes(model,26)==13,"its ability halves repairs")
	check(Placement.place(model,"r00",Vector2i(4,6),0,Vector2i(2,2)).begins_with("Placed") and model.s.site.rooms[1].purpose=="break","a break room is a real break room")
	check(Rooms.ability(model.s,"fatigue_recovery").get("type","")=="Break room","break room ability active")
	check(valid_copy(model),"placed rooms save valid")
	check(Placement.dismantle(model,int(model.s.site_items[0].uid)).contains("Room works"),"a room comes down through Room works, not the instant dismantle")
	check(RoomWorks.start(model,int(model.s.site_items[0].uid),"demolish").contains("Started"),"demolishing the bay starts a project")
	while model.s.has(RoomWorks.KEY): model.tick()
	check(Rooms.repair_minutes(model,26)==26,"demolishing the bay removes its ability")


func crane_model() -> Object:
	var model=Model.new()
	model.s.cash=100000
	var station: Dictionary=model.s.stations[1]
	station.max_workpiece={"kg":300,"cm":200}
	var worker: Dictionary=model.s.workers[1]
	worker.job=0
	worker.station=1
	station.busy=1
	return model


func crane_rule_direction() -> void:
	var model=crane_model()
	var job: Dictionary=model.s.jobs[0]
	check(Rooms.setup_minutes(model,job,3)==3,"no crane: 3-minute changeover")
	check(Placement.place(model,"h07",Vector2i(6,0),0,Vector2i(6,9)).begins_with("Placed"),"overhead crane bay over the machine")
	check(Cranes.serving(model.s,model.s.stations[1]).is_empty() and Rooms.setup_minutes(model,job,3)==3,"an overhead crane needs a licensed operator")
	model.s.workers[2].licences=["crane"]
	check(Rooms.setup_minutes(model,job,3)==2,"crane-served heavy machine changes over in half the time (rounded up)")
	check(model.crane_lifts==1,"only the successful booking signals a lift")
	check(job.trace.any(func(line): return str(line).contains("lifted by crane")),"the order trace records the crane")
	check(Rooms.setup_minutes(model,job,1)==1,"never below one minute")
	model.s.stations[1].max_workpiece.kg=50
	check(Rooms.setup_minutes(model,job,3)==3,"light machines are not affected")
	var jib=crane_model()
	check(Placement.place(jib,"h08",Vector2i(9,4)).begins_with("Placed"),"jib crane placed beside the machine")
	check(Rooms.setup_minutes(jib,jib.s.jobs[0],3)==2,"a jib crane serves heavy machines within reach without a licence")
	jib.s.stations[1].max_workpiece.kg=900
	check(Rooms.setup_minutes(jib,jib.s.jobs[0],3)==3,"a 500 kg jib does not lift 900 kg parts")
	var crib=crane_model()
	crib.s.workers[2].licences=["crane"]
	Placement.place(crib,"h07",Vector2i(6,0),0,Vector2i(6,9))
	Placement.place(crib,"r11",Vector2i(0,0))
	check(Rooms.setup_minutes(crib,crib.s.jobs[0],5)==2,"tool crib (5 -> 4) then crane (4 -> 2)")
	var scenario=crane_model()
	scenario.s.workers[2].licences=["crane"]
	scenario.s.workplace={"overhead_cranes":[{"name":"Bay crane","bounds":[7,1,3,3],"capacity_kg":5000,"hook_cm":700}]}
	scenario.s.mode="workplace"
	check(Rooms.setup_minutes(scenario,scenario.s.jobs[0],3)==2,"scenario crane zones follow the same rule")


# ACC-981: one crane and one licensed operator serve one setup at a time.
func crane_is_booked() -> void:
	var model=crane_model()
	var second: Dictionary=model.s.workers[0]
	second.job=1
	second.station=1
	var operator: Dictionary=model.s.workers[2]
	operator.licences=["crane"]
	Placement.place(model,"h07",Vector2i(6,0),0,Vector2i(6,9))
	check(Rooms.setup_minutes(model,model.s.jobs[0],4)==2 and operator.task==Vehicles.DUTY,"the licensed operator is booked with the crane")
	check(not model.available_for_assignment(operator,0),"a booked operator takes no other work")
	check(Rooms.setup_minutes(model,model.s.jobs[1],4)==4,"a second job gets no assist while the crane is booked")
	check(Vehicles.valid_state(model.s) and Vehicles.valid_state(Save.normalize(JSON.parse_string(JSON.stringify(model.s)))),"an active booking saves")
	var copy=model.copy_model()
	check(Rooms.setup_minutes(copy,copy.s.jobs[1],4)==4,"a Ghost copy keeps the booking")
	model.s.minute+=2
	Vehicles.advance(model)
	check(not operator.has("crane") and operator.task=="Available","the booking ends with the setup")
	check(Rooms.setup_minutes(model,model.s.jobs[1],4)==2,"then the next job may use the crane")
	operator.break_until=model.s.minute+30
	Vehicles.advance(model)
	check(not operator.has("crane") and operator.task=="Available","an operator who leaves drops the booking")
	check(Rooms.setup_minutes(model,model.s.jobs[0],4)==4,"an operator on break cannot be booked")
	operator.break_until=0
	operator.trial_absence_until=model.s.minute+30
	check(Rooms.setup_minutes(model,model.s.jobs[0],4)==4,"nor can an absent one")
	operator.erase("trial_absence_until")
	operator.job=2
	check(Rooms.setup_minutes(model,model.s.jobs[0],4)==4,"nor a busy one")
	var broken: Dictionary=model.s.duplicate(true)
	broken.workers[2].crane={"until":"soon"}
	check(not Vehicles.valid_state(broken),"a malformed booking is rejected")


func shipping_model() -> Object:
	var model=Model.new()
	model.start_business(1)
	model.s.cash=100000
	var error: String=Shipping.configure(model,{"staging_slots":4,"carrier_slots":4,"first_pickup":30,"pickup_interval":30,
		"stations":[{"format":"Carton","max_kg":20,"max_cm":60,"minutes":8}]})
	check(error.is_empty(),"shipping configures: "+error)
	return model


func free_cell(model, id: String, rotation: int=0) -> Vector2i:
	for y in model.site_height():
		for x in model.site_width():
			if Placement.check(model,id,Vector2i(x,y),rotation).is_empty(): return Vector2i(x,y)
	return Vector2i(-1,-1)


## A real shipping scenario keeps saving valid with placed packing, staging, a door and an own truck.
func shipping_scenario_saves() -> void:
	var model=ScenarioIo.parse(FileAccess.get_file_as_string("res://Training/packaging-changeover.json")).get("model")
	check(model!=null and model.s.has("shipping"),"packaging scenario loads with shipping")
	if model==null: return
	model.s.cash=200000
	check(valid_copy(model),"the scenario saves valid before placement")
	var staging: int=int(model.s.shipping.staging_slots)
	for id in ["p00","p02","p03","p05","y01"]:
		var cell: Vector2i=free_cell(model,id)
		check(cell.x>=0 and Placement.place(model,id,cell).begins_with("Placed"),"%s placed in the scenario" % id)
	var door: Vector2i=model.cell_vec(model.s.fleet.docks.back().cell)
	check(Placement.place(model,"p06",door).begins_with("Placed"),"own truck at the scenario door")
	check(int(model.s.shipping.staging_slots)==mini(64,staging+3),"scenario staging grows by 3")
	check(valid_copy(model),"shipping with placed items saves valid")


func packing_staging_and_own_vehicles() -> void:
	shipping_scenario_saves()
	var model=shipping_model()
	check(Placement.place(model,"p00",Vector2i(4,1)).begins_with("Placed"),"packing bench placed")
	var carton: Dictionary=model.s.shipping.stations[0]
	check(carton.max_kg==35 and carton.max_cm==95 and carton.minutes==6,"the bench upgrades the carton profile")
	check(Placement.place(model,"p02",Vector2i(9,4)).begins_with("Placed") and model.s.shipping.stations.any(func(s): return s.format=="Pallet" and s.max_kg==1250),"a pallet wrapper adds a pallet profile")
	check(Placement.place(model,"p03",Vector2i(4,6)).begins_with("Placed") and model.s.shipping.stations[0].minutes==5,"weigh and label takes a minute off")
	var lane: String=Placement.place(model,"p05",Vector2i(9,7),0)
	check(lane.begins_with("Placed") and model.s.shipping.staging_slots==7,"an outbound staging lane adds 3 staging slots: "+lane)
	check(Placement.place(model,"y01",Vector2i(11,2)).begins_with("Placed") and model.s.fleet.docks[0].direction=="out","outbound door on the east wall")
	check(Placement.place(model,"p06",Vector2i(11,2)).begins_with("Placed") and model.s.shipping.carrier_slots==8,"own box truck at the door adds 4 slots per pickup")
	check(Placement.dismantle(model,int(model.s.site_items.filter(func(i): return i.id=="y01")[0].uid)).contains("Remove"),"a door with a vehicle cannot come out")
	for entry in model.s.site_items.duplicate().filter(func(i): return i.id=="p06"):
		Placement.dismantle(model,int(entry.uid))
	for entry in model.s.site_items.duplicate():
		check(Placement.dismantle(model,int(entry.uid)).begins_with("Dismantled"),"dismantled %s" % entry.id)
	check(model.s.shipping.staging_slots==4 and model.s.shipping.carrier_slots==4 and model.s.shipping.stations==[{"format":"Carton","max_kg":20,"max_cm":60,"minutes":8}],"removing everything restores the original shipping set-up")
	check(not model.s.has("site_base") and not model.s.has("fleet"),"no leftover records")


func walkways_lanes_and_walls() -> void:
	var model=Model.new()
	model.s.cash=60000
	check(Placement.place(model,"y07",Vector2i(5,4),0,Vector2i(1,3)).begins_with("Placed"),"a 3-tile walkway")
	check(model.s.fleet.walkways==[[5,4],[5,5],[5,6]],"walkway tiles reach the fleet rules")
	check(Placement.place(model,"y08",Vector2i(4,5),0,Vector2i(3,1)).begins_with("Placed"),"a vehicle lane across it")
	check(model.s.fleet.crossings==[[5,5]] and model.s.fleet.lanes==[[4,5],[6,5]],"the lane over the walkway is a marked crossing")
	var rules: Dictionary=Vehicles.floor_rules(model)
	var forklift: Dictionary=Vehicles.row("h03")
	check(not Vehicles.passable(model,rules,forklift,Vector2i(5,3),Vector2i(5,4),{}),"powered vehicles keep off the walkway")
	check(Vehicles.passable(model,rules,forklift,Vector2i(4,5),Vector2i(5,5),{}),"but cross at the crossing")
	check(valid_copy(model),"markings save valid")
	var walls=Model.new()
	check(Placement.place(walls,"y06",Vector2i(6,0)).begins_with("Placed") and not walls.floor_has(Vector2i(6,0)) and not walls.floor_has(Vector2i(7,0)),"a wall section closes its tiles")
	check(PlannerStructure.parse(walls.s.site).get("tiles",{}).get(Vector2i(6,0),"")=="wall","and is recorded as structure")
	check(valid_copy(walls),"walls save valid")
	Placement.dismantle(walls,int(walls.s.site_items[0].uid))
	check(walls.floor_has(Vector2i(6,0)) and not walls.s.site.has("mask"),"dismantling reopens the floor")
	var racks=Model.new()
	Placement.place(racks,"s00",Vector2i(4,1))
	Placement.place(racks,"h01",Vector2i(3,6))
	check(Vehicles.floor_rules(racks).obstacles.has(Vector2i(4,1)) and Vehicles.floor_rules(racks).obstacles.has(Vector2i(5,1)),"vehicles route around placed racks")


func leveller_run(levelled: bool) -> int:
	var model=Model.new()
	model.s.cash=60000
	check(Placement.place(model,"y00",Vector2i(0,7)).begins_with("Placed"),"inbound door")
	if levelled: check(Placement.place(model,"y03",Vector2i(1,6)).begins_with("Placed") and model.s.site_items[1].link=="Door 1","leveller inside the door")
	check(Placement.place(model,"h01",Vector2i(3,6)).begins_with("Placed"),"pallet jack")
	check(Vehicles.request_move(model,{"kind":"door","index":0},{"kind":"receiving"},500).is_empty(),"pallet move from the door")
	for minute in 60:
		model.s.minute+=1
		Vehicles.advance(model)
		var move: Dictionary=model.s.fleet.moves[0]
		if move.status=="Done": return int(move.finished)-int(move.picked)
	return 999


func leveller_rule_direction() -> void:
	var plain: int=leveller_run(false)
	var levelled: int=leveller_run(true)
	check(plain<999 and levelled<plain,"a pallet jack leaves a levelled door sooner (%d vs %d min)" % [levelled,plain])
	var model=Model.new()
	check(Placement.check(model,"y03",Vector2i(1,6))!="","no leveller without a door")


func machines_respect_placed_items() -> void:
	var model=Model.new()
	model.s.cash=60000
	Placement.place(model,"s00",Vector2i(4,1))
	check(model.place(0,Vector2i(4,1),-1,0,true).is_empty(),"the core machine rule does not know placed items")
	check(Placement.machine_blocker(model,Vector2i(4,1),0,Vector2i.ONE)!="","the Build tool refuses a machine on a placed rack")
	check(Placement.machine_blocker(model,Vector2i(4,2),2,Vector2i.ONE)!="","or on its access tile")
	check(Placement.machine_blocker(model,Vector2i(9,5),0,Vector2i.ONE).is_empty(),"free floor stays available")


func save_round_trip_and_validation() -> void:
	var model=warehouse_site()
	Placement.place(model,"s00",Vector2i(4,1))
	Placement.place(model,"h03",Vector2i(3,6))
	Placement.place(model,"y00",Vector2i(0,1))
	Placement.place(model,"r10",Vector2i(7,0))
	model.s.workers[2].licences=["crane"]
	Placement.place(model,"h07",Vector2i(6,0),0,Vector2i(6,9))
	Placement.place(model,"y07",Vector2i(9,9),0,Vector2i(2,1))
	check(model.s.site_items.size()==6,"six items placed: %d" % model.s.site_items.size())
	var text: String=JSON.stringify(model.s)
	var loaded=Save.normalize(JSON.parse_string(text))
	check(Save.check_state(loaded),"the save validates")
	var restored=Model.new()
	restored.s=loaded
	check(Rooms.repair_minutes(restored,26)==13 and restored.s.fleet.units.size()==1 and restored.warehouse_capacity(1)==64,"effects survive the round trip")
	check(Cranes.zones(restored.s).size()==1 and restored.s.site_items==model.s.site_items,"crane zone and placed items survive")
	var bad: Array=[
		func(s): s.site_items[0].id="z99",
		func(s): s.site_items[0].cost=0,
		func(s): s.site_items[1].uid=s.site_items[0].uid,
		func(s): s.site_items[0].rotation=4,
		func(s): s.site_items[0].cell=[30,1],
		func(s): s.site_item_next=1,
		func(s): s.fleet.units.clear(),
		func(s): s.fleet.placed=false,
		func(s): s.supply.warehouse.locations[1].name="Moved rack",
		func(s): s.site.rooms[0].kind="r11",
		func(s): s.site_items[0].effect="magic",
		func(s): s.site_base={"other":{}}
	]
	for index in bad.size():
		var copy: Dictionary=Save.normalize(JSON.parse_string(text))
		bad[index].call(copy)
		check(not Save.check_state(copy),"tampered save %d is rejected" % index)
	var old: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(Model.new().s)))
	check(Save.check_state(old) and Placement.valid(old),"saves without placed items stay valid")


func find_free(game, id: String, rotation: int=0) -> Vector2i:
	for y in game.model.site_height():
		for x in game.model.site_width():
			if Placement.check(game.model,id,Vector2i(x,y),rotation).is_empty(): return Vector2i(x,y)
	return Vector2i(-1,-1)


func build_screen_end_to_end() -> void:
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.restart()
	game.model.s.cash=60000
	await settle()
	game.open_build_catalogue("site:storage")
	await settle(3)
	var screen=game.build_catalogue
	check(screen.cards.size()==12,"storage tab lists the 12 storage rows")
	screen.selected=0
	screen.show_detail()
	check(screen.place_button.text==L.f("Place · $%s","300") and not screen.place_button.disabled,"site rows show a priced Place action: "+screen.place_button.text)
	check(screen.planner_button.visible,"the site planner stays one button away")
	check(screen.detail_note.text.contains("Effect"),"the detail panel states the effect")
	screen.place_selected()
	await settle()
	check(not screen.visible and game.site_build_id=="s00","Place hands the rack to the floor tool")
	var cell: Vector2i=find_free(game,"s00")
	check(cell.x>=0,"a free tile exists")
	var cash: float=game.model.s.cash
	game.hover=cell
	game.update_placement()
	check(game.placement_error.is_empty(),"the floor tool previews a valid placement")
	game.activate_floor_tile(cell)
	check(game.model.s.get("site_items",[]).size()==1 and is_equal_approx(game.model.s.cash,cash-300) and game.site_build_id.is_empty(),"clicking places the rack and charges it")
	game.queue_redraw()
	await settle(2)
	game.activate_floor_tile(cell)
	check(game.selected_item==int(game.model.s.site_items[0].uid),"clicking a placed item selects it")
	game.dismantle_selected()
	check(not game.model.s.has("site_items") and is_equal_approx(game.model.s.cash,cash-300+120),"Dismantle refunds 40%")
	game.layout_history_step(false)
	check(game.model.s.get("site_items",[]).size()==1,"undo brings it back")
	game.layout_history_step(true)
	check(not game.model.s.has("site_items"),"redo removes it again")
	game.begin_site_build("r06")
	var size: Vector2i=game.site_size
	var key=InputEventKey.new()
	key.pressed=true
	key.keycode=KEY_BRACKETRIGHT
	game._unhandled_key_input(key)
	check(game.site_size==size+Vector2i(1,0),"] widens a room")
	game.cancel_tool()
	game.begin_site_build("y00")
	var door: Vector2i=find_free(game,"y00")
	game.activate_floor_tile(door)
	check(game.model.s.fleet.docks.size()>=1,"a dock door placed through the floor tool")
	game.queue_redraw()
	await settle(2)
	# Loading another save drops Build mode and every selection: item uids restart per save.
	var other: Dictionary=game.model.s.duplicate(true)
	var other_items: int=other.get("site_items",[]).size()
	game.set_build_mode(true)
	game.selected_item=int(game.model.s.site_items[0].uid)
	game.selected_worker=0
	game.restore_save_data({"current":other,"ghost":null,"opening_shift":{},"guide_progress":{}})
	check(not game.build_mode and game.selected_item==-1 and game.selected_worker==-1,"loading a save clears Build mode and selections")
	game.dismantle_selected()
	check(game.model.s.get("site_items",[]).size()==other_items,"Delete after a load dismantles nothing")
	game.set_build_mode(true)
	game.selected_item=int(game.model.s.site_items[0].uid)
	game.selected_worker=0
	game.reset_shift(false)
	check(not game.build_mode and game.selected_item==-1 and game.selected_worker==-1,"a fresh shift clears Build mode and selections")
	screen.close()
	catalogue_price_preview(game)
	game.set_build_mode(false)
	game.queue_free()
	await settle()


## With cash between a catalogue price and the stage's default price, the preview agrees with the click.
func catalogue_price_preview(game) -> void:
	for cheaper in [true,false]:
		game.restart()
		var specs: Array=Catalogue.process_templates().filter(func(s): return int(s[8])!=Model.PRICES[int(s[1])] and (int(s[8])<Model.PRICES[int(s[1])])==cheaper)
		check(not specs.is_empty(),"the catalogue has machines priced on both sides of the default")
		var spec: Array=specs[0]
		game.model.s.cash=mini(int(spec[8]),Model.PRICES[int(spec[1])])
		game.begin_catalogue_build(spec)
		var stations: int=game.model.s.stations.size()
		var cell: Vector2i=Vector2i(-1,-1)
		for x in game.model.site_width():
			for y in game.model.site_height():
				if cell.x<0 and game.model.place(int(spec[1]),Vector2i(x,y),-1,0,true,game.build_footprint,0).is_empty() and Placement.machine_blocker(game.model,Vector2i(x,y),0,game.build_footprint).is_empty(): cell=Vector2i(x,y)
		game.hover=cell
		game.update_placement()
		var allowed: bool=game.placement_error.is_empty()
		game.activate_floor_tile(cell)
		check(allowed==cheaper and (game.model.s.stations.size()>stations)==cheaper,"%s: preview and placement use the catalogue price" % spec[0])
		game.cancel_tool()
