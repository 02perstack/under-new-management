extends SceneTree
## ACC-019: playable template of a mature 50-person workshop.
## 30 fabricators and assemblers, 8 logistics, 5 maintenance, 2 quality, 5 office/leads; large storage and
## logistics area, pick/pack area, detailed fabrication hall and an overhead-crane zone (layout data only).

const Model=preload("res://game/sim/simulation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Balance=preload("res://game/sim/economy_balance.gd")
const PATH="res://Training/mature-workshop.json"

var failures: Array[String]=[]

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)
		printerr("FAIL: "+label)

func run() -> void:
	var source: String=FileAccess.get_file_as_string(PATH)
	var parsed: Dictionary=Scenario.parse(source)
	check(not parsed.has("error"),"template parses: "+str(parsed.get("error","")))
	if parsed.has("error"):
		quit(1)
		return
	var model=parsed.model
	roster_matches_the_brief(model)
	layout_has_every_area(model)
	plays_a_full_day(model)
	rejects_bad_workshop_data(source)
	if failures.is_empty():
		print("PASS: 50-person workshop template with roles, storage and logistics, pick/pack, fabrication hall and crane zone plays a full day on time.")
	quit(1 if not failures.is_empty() else 0)

func roster_matches_the_brief(model) -> void:
	var counts: Dictionary={}
	for worker in model.s.workers: counts[worker.get("role","")]=int(counts.get(worker.get("role",""),0))+1
	print("WORKSHOP roster: ",counts)
	check(model.s.workers.size()==50,"fifty people")
	check(int(counts.get("fabrication",0))+int(counts.get("assembly",0))==30,"thirty fabricators and assemblers")
	check(counts.get("logistics",0)==8 and counts.get("maintenance",0)==5 and counts.get("quality",0)==2 and counts.get("office",0)==5,"8 logistics, 5 maintenance, 2 quality, 5 office/leads")
	check(model.s.workers.filter(func(w): return w.get("role")=="logistics" and "forklift" in w.get("licences",[])).size()>=4,"logistics staff hold forklift licences")
	check(model.s.workers.filter(func(w): return w.get("role")=="quality").all(func(w): return 2 in w.skills),"quality staff are qualified for Inspection")

func inside(cell, bounds: Array) -> bool:
	return int(cell[0])>=bounds[0] and int(cell[0])<bounds[0]+bounds[2] and int(cell[1])>=bounds[1] and int(cell[1])<bounds[1]+bounds[3]

func layout_has_every_area(model) -> void:
	var site: Dictionary=model.s.site
	check(site.width==24 and site.height==24 and int(site.tile_cm)==250,"60 m x 60 m site")
	var storage: Array=site.get("zones",{}).get("storage",[])
	var racks: Array=model.s.supply.warehouse.locations
	check(storage.size()>=60 and racks.size()==8,"large storage area with eight racks (%d storage tiles)" % storage.size())
	check(racks.all(func(rack): return storage.has(rack.cell)),"racks stand in the storage zone")
	check(model.s.fleet.units.size()>=4 and model.s.fleet.docks.size()>=3,"logistics fleet and dock doors")
	var rooms: Dictionary={}
	for room in site.rooms: rooms[room.name]=room
	check(rooms.has("Pick and pack") and site.get("zones",{}).get("handoff",[]).size()>=20,"pick/pack room and handoff zone")
	check(model.s.shipping.stations.size()==3,"carton, crate and pallet packing")
	var hall: Array=rooms.get("Fabrication hall",{}).get("bounds",[0,0,0,0])
	var in_hall: Array=model.s.stations.filter(func(st): return inside(st.cell,hall))
	var hall_stages: Dictionary={}
	for station in in_hall: hall_stages[int(station.kind)]=true
	check(in_hall.size()>=15 and [0,3,4,5,6].all(func(kind): return hall_stages.has(kind)),"fabrication hall holds 15+ named machines across cutting, forming, machining, welding and finishing")
	check(in_hall.all(func(st): return st.has("name") and st.has("process_minutes") and st.has("max_workpiece")),"hall machines carry catalogue names, times and workpiece limits")
	var cranes: Array=model.s.workplace.get("overhead_cranes",[])
	check(cranes.size()==1 and int(cranes[0].capacity_kg)==5000,"one overhead crane zone")
	if cranes.size()==1:
		var welders: Array=model.s.stations.filter(func(st): return int(st.kind)==5)
		check(welders.all(func(st): return inside(st.cell,cranes[0].bounds)),"the crane zone covers the welding bay")
	for name in ["Production office","Break room","Maintenance bay","Tool crib","Training room","Locker room"]:
		check(rooms.has(name),"support room: "+name)
	check(Save.check_state(model.s),"template state validates as a save")
	var text: String=JSON.stringify(model.s)
	var restored=Save.normalize(JSON.parse_string(text))
	check(Save.check_state(restored) and restored.workplace.overhead_cranes==model.s.workplace.overhead_cranes,"crane zone and roles survive a save round trip")

func plays_a_full_day(model) -> void:
	var start_cash: float=model.s.cash
	while not model.shift_ended():
		Balance.maintain(model)
		model.tick()
	var support_worked: int=0
	for worker in model.s.workers:
		if worker.get("role","") in Model.SUPPORT_ROLES and int(worker.worked)>0: support_worked+=1
	print("WORKSHOP day: %d/%d orders delivered, %d on time, cash $%d -> $%d, trucks %s" % [
		model.s.completed,model.s.jobs.size(),model.on_time(),start_cash,model.s.cash,str(model.s.fleet.trucks.map(func(t): return t.phase))])
	check(model.validate_state() and Save.check_state(model.s),"a full day keeps the state valid")
	check(model.s.completed==model.s.jobs.size() and model.on_time()==model.s.jobs.size(),"the default plan delivers the day's book on time")
	check(support_worked==0,"logistics, maintenance and office staff are not pulled onto production batches")
	check(model.s.fleet.trucks.all(func(t): return t.phase=="Departed"),"inbound trucks are unloaded by the logistics fleet")
	check(model.s.cash>start_cash,"the day is profitable")

func rejects_bad_workshop_data(source: String) -> void:
	var base: Dictionary=JSON.parse_string(source)
	var cases: Dictionary={
		"unknown role":func(d): d.workers[0].role="pilot",
		"crane outside the site":func(d): d.overhead_cranes[0].bounds=[20,20,10,10],
		"crane without capacity":func(d): d.overhead_cranes[0].erase("capacity_kg"),
		"fifty-one people":func(d): d.workers.append({"name":"Extra","x":1,"y":10,"hourly_wage":30,"skills":[0]}),
		"unknown licence":func(d): d.workers[30].licences=["pilot"],
	}
	for label in cases:
		var copy: Dictionary=base.duplicate(true)
		cases[label].call(copy)
		check(Scenario.parse(JSON.stringify(copy)).has("error"),"rejects "+label)
	var state: Dictionary=Scenario.parse(source).model.s
	state.workers[0].role="pilot"
	check(not Save.check_state(state),"saves with an unknown role are rejected")
