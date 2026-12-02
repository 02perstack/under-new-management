extends SceneTree
## ACC-018: vehicles, dock capacity and rooms change measured outcomes, not just pictures.
## A/B runs on identical fixtures: dock doors and unit types change truck turnaround; driving a
## unit causes fatigue; rooms change repair time, qualification time and fatigue over a real shift.

const Model=preload("res://game/sim/simulation.gd")
const Vehicles=preload("res://game/sim/vehicles.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const ALL_ROOMS=[
	{"name":"Break room","bounds":[0,0,2,2],"capacity":4,"access":"qualified","purpose":"break"},
	{"name":"Training room","bounds":[9,0,2,2],"capacity":4,"access":"public","purpose":"office"},
	{"name":"Maintenance bay","bounds":[9,7,2,2],"capacity":2,"access":"qualified","purpose":"storage"},
]

var failures: Array[String]=[]

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)
		printerr("FAIL: "+label)

func run() -> void:
	dock_doors_and_units_change_turnaround()
	driving_is_tiring()
	rooms_change_shift_outcomes()
	if failures.is_empty():
		print("PASS: dock doors and unit choice change truck turnaround, drivers tire, rooms cut repair and qualification time and close-of-shift fatigue.")
	quit(1 if not failures.is_empty() else 0)

## Minutes until both inbound trucks (4 pallets each) have been unloaded and left.
func turnaround(doors: int, units: Array) -> int:
	var model=Model.new()
	for worker in model.s.workers:
		worker.skills=[]
		worker.licences=["forklift"]
	var docks: Array=[]
	for door in doors: docks.append({"name":"Door %d" % (door+1),"cell":[0,2+door*2],"direction":"in"})
	var spec: Dictionary={"units":units,"docks":docks,"trucks":[
		{"direction":"in","arrival":2,"pallets":4,"pallet_kg":700,"carrier":"North Freight"},
		{"direction":"in","arrival":3,"pallets":4,"pallet_kg":700,"carrier":"Lakeside"}]}
	var error: String=Vehicles.configure(model,spec)
	check(error.is_empty(),"fleet configures: "+error)
	if not error.is_empty(): return -1
	for minute in 400:
		if model.s.fleet.trucks.all(func(truck): return truck.phase=="Departed"): break
		model.tick()
	check(model.validate_state(),"fleet run stays valid")
	if not model.s.fleet.trucks.all(func(truck): return truck.phase=="Departed"): return 9999
	return model.s.fleet.trucks.map(func(truck): return int(truck.departed)).max()

func dock_doors_and_units_change_turnaround() -> void:
	var jack: Array=[{"type":"h01","cell":[3,6],"name":"Jack"}]
	var two_jacks: Array=jack+[{"type":"h01","cell":[4,6],"name":"Jack 2"}]
	var forklift: Array=[{"type":"h03","cell":[3,6],"name":"Forklift"}]
	var one_door_jack: int=turnaround(1,jack)
	var two_doors_jack: int=turnaround(2,jack)
	var two_doors_two_jacks: int=turnaround(2,two_jacks)
	var one_door_forklift: int=turnaround(1,forklift)
	print("EFFECT turnaround minutes: 1 door + pallet jack %d; 2 doors + pallet jack %d; 2 doors + 2 pallet jacks %d; 1 door + forklift %d" % [
		one_door_jack,two_doors_jack,two_doors_two_jacks,one_door_forklift])
	check(one_door_jack>0 and one_door_jack<9999,"both trucks clear with one door and one pallet jack")
	check(two_doors_two_jacks<two_doors_jack,"a second unit shortens turnaround when two doors are free")
	check(two_doors_two_jacks<one_door_jack,"dock capacity plus a second unit beats one door and one unit")
	check(one_door_forklift<one_door_jack,"a forklift turns trucks around faster than a manual pallet jack")

func driving_is_tiring() -> void:
	var model=Model.new()
	model.start_business(1)
	for worker in model.s.workers: worker.skills=[]
	var error: String=Vehicles.configure(model,{"units":[{"type":"h01","cell":[3,6],"name":"Jack"}],
		"docks":[{"name":"Door A","cell":[0,3],"direction":"in"}],
		"trucks":[{"direction":"in","arrival":1,"pallets":4,"pallet_kg":700,"carrier":"North Freight"}]})
	check(error.is_empty(),"business fleet configures: "+error)
	Wellbeing.ensure(model)
	var driver: int=-1
	var start_fatigue: int=0
	var gained: int=0
	for minute in 120:
		model.tick()
		var unit: Dictionary=model.s.fleet.units[0]
		if driver<0 and int(unit.operator)>=0:
			driver=int(unit.operator)
			start_fatigue=int(model.s.workers[driver].wellbeing.fatigue)
		if driver>=0 and model.s.workers[driver].task==Vehicles.DUTY:
			gained=maxi(gained,int(model.s.workers[driver].wellbeing.fatigue)-start_fatigue)
	check(driver>=0,"a worker takes the pallet jack")
	if driver<0: return
	var idle: Array=range(model.s.workers.size()).filter(func(i): return i!=driver)
	print("EFFECT driver fatigue peak +%d while on vehicle duty; idle colleagues at %s" % [gained,str(idle.map(func(i): return model.s.workers[i].wellbeing.fatigue))])
	check(gained>0,"walking a manual pallet jack builds fatigue instead of recovering it")
	check(Wellbeing.driving_fatigue(model,driver) in [Wellbeing.FATIGUE_WORK,Wellbeing.FATIGUE_POWERED_DRIVING],"driving fatigue rate is defined")

## One campaign shift with a scheduled breakdown and a cross-training course.
func shift_outcome(rooms: Array, start_fatigue: int=550) -> Dictionary:
	var model=Model.new()
	model.start_business(1)
	if not rooms.is_empty():
		model.s.site={"width":Model.W,"height":Model.H,"receiving":[0,5],"rooms":rooms.duplicate(true)}
	Wellbeing.ensure(model)
	for worker in model.s.workers: worker.wellbeing.fatigue=start_fatigue
	model.tick()
	var trainee: int=-1
	for index in model.s.workers.size():
		if model.s.workers[index].job<0 and model.train(index).begins_with("Training started"):
			trainee=index
			break
	check(trainee>=0,"a worker starts cross-training")
	var skills_before: int=model.s.workers[trainee].skills.size() if trainee>=0 else 0
	var broke_at: int=-1
	var repaired_at: int=-1
	var qualified_at: int=-1
	while not model.shift_ended():
		var station: Dictionary=model.s.stations[1]
		if broke_at<0 and model.s.minute>=40 and model.station_available(station):
			station.broken=true
			model.s.supply.spares=1
			check(model.service_station(1).begins_with("Repair started"),"repair starts")
			broke_at=model.s.minute
		model.tick()
		if broke_at>=0 and repaired_at<0 and not station.get("broken",false) and int(station.get("service_left",0))==0: repaired_at=model.s.minute
		if trainee>=0 and qualified_at<0 and model.s.workers[trainee].skills.size()>skills_before: qualified_at=model.s.minute
	var fatigue: int=0
	for worker in model.s.workers: fatigue+=int(worker.wellbeing.fatigue)
	return {"repair":repaired_at-broke_at,"qualified":qualified_at,"fatigue":fatigue/model.s.workers.size(),"on_time":model.on_time(),
		"valid":model.validate_state()}

## A plain campaign shift for a tired crew: no scripted breakdown or training.
func close_fatigue(rooms: Array) -> Dictionary:
	var model=Model.new()
	model.start_business(1)
	if not rooms.is_empty():
		model.s.site={"width":Model.W,"height":Model.H,"receiving":[0,5],"rooms":rooms.duplicate(true)}
	Wellbeing.ensure(model)
	for worker in model.s.workers: worker.wellbeing.fatigue=790
	var in_room: int=0
	while not model.shift_ended():
		model.tick()
		for worker in model.s.workers:
			if worker.task=="Break room": in_room+=1
	var fatigue: int=0
	for worker in model.s.workers: fatigue+=int(worker.wellbeing.fatigue)
	return {"fatigue":fatigue/model.s.workers.size(),"in_room":in_room,"on_time":model.on_time(),"valid":model.validate_state()}

func rooms_change_shift_outcomes() -> void:
	var plain: Dictionary=shift_outcome([])
	var roomed: Dictionary=shift_outcome(ALL_ROOMS)
	print("EFFECT one shift without rooms: repair %dm, qualified at %d, mean fatigue %d, on time %d; with Break room, Training room and Maintenance bay: repair %dm, qualified at %d, mean fatigue %d, on time %d" % [
		plain.repair,plain.qualified,plain.fatigue,plain.on_time,roomed.repair,roomed.qualified,roomed.fatigue,roomed.on_time])
	check(plain.valid and roomed.valid,"room comparison states stay valid")
	check(roomed.repair>0 and roomed.repair<plain.repair,"the Maintenance bay shortens a real breakdown")
	check(roomed.qualified>0 and roomed.qualified<plain.qualified,"the Training room qualifies the trainee sooner")
	var rested: Dictionary=close_fatigue([ALL_ROOMS[0]])
	var unrested: Dictionary=close_fatigue([])
	print("EFFECT crew starting at fatigue 790, mean fatigue at close: no rooms %d, Break room %d (%d minutes recovering in the room)" % [unrested.fatigue,rested.fatigue,rested.in_room])
	check(rested.in_room>0 and unrested.in_room==0,"self-directed recovery breaks are taken in the Break room")
	check(rested.fatigue<unrested.fatigue,"the Break room leaves a tired crew less tired at close")
	check(rested.on_time>=unrested.on_time,"Break room walks do not cost deliveries")
	check(roomed.on_time>=plain.on_time,"rooms never cost deliveries in this shift")
