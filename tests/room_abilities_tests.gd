extends SceneTree
## Rooms with abilities, departments and crew look: each room effect is traced when the room exists and
## absent when it does not; department/appearance records default, validate, save/load and stay isolated
## in Ghost copies; the procedural crew figure follows the department dress code.

const Model=preload("res://game/sim/simulation.gd")
const Rooms=preload("res://game/sim/room_abilities.gd")
const CrewLook=preload("res://game/render/crew_look.gd")
const PlannerRooms=preload("res://game/sim/planner_rooms.gd")
const People=preload("res://game/sim/people.gd")
const Practice=preload("res://game/sim/supervised_practice.gd")
const Save=preload("res://game/sim/save_validation.gd")
const CrewWellbeing=preload("res://game/sim/crew_wellbeing.gd")
const Maintenance=preload("res://game/sim/maintenance.gd")

const ALL_ROOMS=[
	{"name":"Rest area","bounds":[0,0,2,2],"capacity":2,"access":"qualified","purpose":"break"},
	{"name":"Training room","bounds":[10,0,2,1],"capacity":2,"access":"qualified"},
	{"name":"Maintenance bay","bounds":[10,1,2,1],"capacity":2,"access":"qualified"},
	{"name":"Tool crib","bounds":[10,2,2,1],"capacity":2,"access":"qualified"},
	{"name":"Aid station","kind":"r03","bounds":[10,3,2,1],"capacity":2,"access":"qualified"},
	{"name":"Locker room","bounds":[10,4,2,1],"capacity":2,"access":"qualified"}
]

var failures: Array[String]=[]

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)
		printerr("FAIL: "+label)

func run() -> void:
	room_mapping_and_validation()
	break_room_recovers_fatigue_faster()
	training_room_speeds_courses_and_practice()
	maintenance_bay_speeds_repairs()
	tool_crib_cuts_setup()
	first_aid_room_shortens_incident_control()
	locker_room_shortens_shift_change()
	departments_default_from_skills_and_hires()
	appearance_validation_and_old_saves()
	save_round_trip_and_ghost_isolation()
	crew_figure_follows_dress_code()
	await ui_shows_department_and_draws_crew()
	if failures.is_empty():
		print("PASS: room abilities (break recovery, training and practice speed, repair speed, tool-crib setup, first-aid incident control, locker-room shift change) traced when present and absent without the room; departments and appearance default, validate, save/load and stay isolated in Ghost copies; procedural crew look, roster and Crew Clipboard show the department.")
	quit(1 if not failures.is_empty() else 0)

func business(rooms: Array=[]) -> Model:
	var model=Model.new()
	model.start_business(1)
	if not rooms.is_empty():
		model.s.site={"width":Model.W,"height":Model.H,"receiving":[0,5],"rooms":rooms.duplicate(true)}
	return model

func events_with(model, text: String) -> Array:
	return model.s.events.filter(func(event): return str(event).contains(text))

func available_worker(model, skip: int=-1) -> int:
	for i in model.s.workers.size():
		var worker: Dictionary=model.s.workers[i]
		if i!=skip and worker.job<0 and worker.training==0 and worker.task=="Available" and worker.get("break_until",0)<=model.s.minute and model.within_worker_calendar(worker):
			return i
	return -1

func room_mapping_and_validation() -> void:
	check(Rooms.room_type({"name":"Tool Crib"}).get("ability")=="setup_time","room name maps to catalogue type (case-insensitive)")
	check(Rooms.room_type({"name":"Rest area","purpose":"break"}).get("ability")=="fatigue_recovery","break-purpose room is a Break room")
	check(Rooms.room_type({"name":"Rest area","kind":"r01","purpose":"break"}).get("ability")=="shift_change","explicit kind wins over purpose")
	check(Rooms.room_type({"name":"Process room"}).is_empty(),"ordinary work room has no ability")
	var site: Dictionary={"width":12,"height":10,"rooms":[{"name":"Bay","kind":"r10","bounds":[0,0,2,2],"capacity":1,"access":"qualified"}]}
	check(not PlannerRooms.parse(site).has("error"),"valid catalogue kind parses")
	site.rooms[0].kind="r99"
	check(PlannerRooms.parse(site).has("error"),"unknown catalogue kind is rejected")
	var model=business(ALL_ROOMS)
	var active: Dictionary=Rooms.active(model.s)
	for ability in Rooms.ABILITIES:
		check(active.has(ability),"layout activates "+ability)
	check(Rooms.summary(model.s).size()==Rooms.ABILITIES.size(),"room summary lists each active ability")
	check(Rooms.active(business().s).is_empty(),"no rooms, no abilities")

## Measures fatigue recovered during a minute the worker spends settled in the break room.
func break_minute(model) -> Dictionary:
	model.tick()
	var index: int=available_worker(model)
	if index<0: return {"recovered":0,"reached":false}
	var worker: Dictionary=model.s.workers[index]
	worker.wellbeing.fatigue=500
	worker.break_until=model.s.minute+30
	worker.task="Available"
	for minute in 25:
		if worker.task=="Break room" and worker.break_until>model.s.minute+1:
			var before: int=int(worker.wellbeing.fatigue)
			model.tick()
			return {"recovered":before-int(worker.wellbeing.fatigue),"reached":true}
		model.tick()
	return {"recovered":0,"reached":false}

func break_room_recovers_fatigue_faster() -> void:
	var with_room=business(ALL_ROOMS)
	var plain_break=business([{"name":"Rest area","kind":"r07","bounds":[0,0,2,2],"capacity":2,"access":"qualified","purpose":"break"}])
	var boosted: Dictionary=break_minute(with_room)
	var ordinary: Dictionary=break_minute(plain_break)
	check(boosted.reached and ordinary.reached,"worker reaches the break room in both layouts")
	var base: int=CrewWellbeing.FATIGUE_BREAK_RECOVERY
	check(boosted.recovered==base*3,"Break room recovers 3x (%d)" % boosted.recovered)
	check(ordinary.recovered==base,"break area without the Break room ability recovers 1x (%d)" % ordinary.recovered)
	check(not events_with(with_room,"recovers fatigue 3x faster").is_empty(),"break-room boost is in the event log")
	check(events_with(plain_break,"recovers fatigue").is_empty(),"no boost event without the Break room")
	var no_rooms=business()
	no_rooms.tick()
	var worker: Dictionary=no_rooms.s.workers[0]
	worker.wellbeing.fatigue=500
	worker.break_until=no_rooms.s.minute+10
	no_rooms.tick()
	var before: int=int(worker.wellbeing.fatigue)
	no_rooms.tick()
	check(before-int(worker.wellbeing.fatigue)==base,"no rooms: break recovery unchanged")

func minutes_to_qualify(model) -> Dictionary:
	model.tick()
	var index: int=available_worker(model)
	if index<0: return {"minutes":-1}
	var message: String=model.train(index)
	if not message.begins_with("Training started"): return {"minutes":-1,"message":message}
	var minutes: int=0
	while model.s.workers[index].training>0 and minutes<60:
		model.tick()
		minutes+=1
	return {"minutes":minutes}

func practice_minutes(model) -> Dictionary:
	model.tick()
	for index in model.s.workers.size():
		var message: String=Practice.start(model,index)
		if message.contains("assigned"):
			var minutes: int=0
			while int(model.s.workers[index].practice.remaining)>0 and minutes<60:
				model.tick()
				minutes+=1
			return {"minutes":minutes}
	return {"minutes":-1}

func training_room_speeds_courses_and_practice() -> void:
	var fast=business(ALL_ROOMS)
	var slow=business()
	var quick: Dictionary=minutes_to_qualify(fast)
	var normal: Dictionary=minutes_to_qualify(slow)
	check(normal.minutes==30,"course takes 30m without a training room (%d %s)" % [normal.minutes,normal.get("message","")])
	check(quick.minutes==20,"Training room course takes 20m (%d %s)" % [quick.minutes,quick.get("message","")])
	check(not events_with(fast,"runs 1.5x faster").is_empty(),"training-room speed-up is in the event log")
	check(events_with(slow,"runs 1.5x faster").is_empty(),"no training-room event without the room")
	var practiced=practice_minutes(business(ALL_ROOMS))
	var unassisted=practice_minutes(business())
	check(unassisted.minutes==Practice.PRACTICE_MINUTES,"supervised practice takes %dm without the room (%d)" % [Practice.PRACTICE_MINUTES,unassisted.minutes])
	check(practiced.minutes>0 and practiced.minutes<unassisted.minutes,"Training room shortens supervised practice (%d)" % practiced.minutes)

func repair(model) -> int:
	model.tick()
	var station: Dictionary=model.s.stations[0]
	station.broken=true
	model.s.supply.spares=1
	var message: String=model.service_station(0)
	check(message.begins_with("Repair started"),"repair starts: "+message)
	return int(station.get("service_left",0))

func maintenance_bay_speeds_repairs() -> void:
	var bay=business(ALL_ROOMS)
	var none=business()
	check(repair(none)==Model.REPAIR_TIME,"repair keeps its full time without a maintenance bay")
	check(repair(bay)==ceili(Model.REPAIR_TIME/2.0),"Maintenance bay halves repair time")
	check(not events_with(bay,"repair takes").is_empty(),"maintenance-bay repair is in the event log")
	check(events_with(none,"repair takes").is_empty(),"no maintenance-bay event without the room")
	for minute in ceili(Model.REPAIR_TIME/2.0): bay.tick()
	check(not bay.s.stations[0].get("broken",false),"machine returns after the shortened repair")
	maintenance_bay_speeds_work_orders()

## Build 17A (ACC-279): a maintenance work order uses the same Maintenance bay ability, and the
## repaired machine still waits for its restart checks.
func maintenance_bay_speeds_work_orders() -> void:
	var minutes: Array=[]
	for rooms in [ALL_ROOMS,[]]:
		var model=business(rooms)
		model.s.workers[3].role="maintenance"
		check(Maintenance.configure(model,{"restart_checks":["Guards refitted"]}).is_empty(),"work orders configure")
		model.s.supply.spares=1
		model.s.stations[0].broken=true
		model.tick()
		var order: Dictionary=model.s.maintenance.orders[0]
		check(order.state=="repair","the work order repair starts")
		minutes.append(int(order.until)-int(model.s.minute))
		for minute in Model.REPAIR_TIME+1: model.tick()
		check(order.state=="restart" and not model.station_available(model.s.stations[0]),"the repaired machine waits for restart checks")
	check(minutes[0]==ceili(Model.REPAIR_TIME/2.0) and minutes[1]==Model.REPAIR_TIME,"Maintenance bay halves the work-order repair (%s)" % str(minutes))

func changeover(model) -> Dictionary:
	var worker: Dictionary=model.s.workers[0]
	var job: Dictionary=model.s.jobs[0]
	if not job.has("product"): job.product={"module":0}
	job.stage=0
	worker.station=0
	worker.remaining=0
	model.s.stations[0].setup="9/9/9"
	model.apply_changeover(worker,job)
	return {"minutes":int(worker.remaining),"trace":"\n".join(job.get("trace",[]))}

func tool_crib_cuts_setup() -> void:
	var crib=changeover(business(ALL_ROOMS))
	var none=changeover(business())
	check(none.minutes==Model.CHANGEOVER_TIME,"changeover keeps its full setup without a tool crib")
	check(crib.minutes<none.minutes and crib.minutes==floori(Model.CHANGEOVER_TIME*0.8),"Tool crib cuts setup time (%d)" % crib.minutes)
	check(crib.trace.contains("Tool crib: tools staged, setup cut from 3m to 2m."),"tool-crib saving is in the order trace")
	check(not none.trace.contains("Tool crib"),"no tool-crib trace without the room")

func incident(model) -> Dictionary:
	model.tick()
	model.s.safety_incidents=[{"station":0,"minute":model.s.minute+1,"hazard":"Near miss","control_minutes":6}]
	model.tick()
	return model.s.safety_incidents[0]

func first_aid_room_shortens_incident_control() -> void:
	var aid=business(ALL_ROOMS)
	var none=business()
	var treated: Dictionary=incident(aid)
	var untreated: Dictionary=incident(none)
	check(int(untreated.control_minutes)==6 and not untreated.has("first_aid_from"),"incident control unchanged without a first-aid room")
	check(int(treated.control_minutes)==3 and int(treated.first_aid_from)==6,"First-aid room halves incident control time")
	check(not events_with(aid,"Aid station: controls can be signed off after 3m instead of 6m.").is_empty(),"first-aid effect is in the incident event")
	check(events_with(none,"controls can be signed off").is_empty(),"no first-aid event without the room")
	check(Save.check_state(aid.s),"state with a first-aid shortened incident validates")
	aid.tick()
	check(int(aid.s.safety_incidents[0].control_minutes)==3,"first-aid reduction applies once")

func open_second_shift(model) -> Model:
	check(Rooms.set_shift_change(model,6)=="Shift change set to 6m.","shift change configured")
	check(Rooms.set_shift_change(model,99).begins_with("Shift change must"),"shift change bounded")
	while not model.shift_ended(): model.tick()
	model.next_business_shift()
	return model

func locker_room_shortens_shift_change() -> void:
	var unset=business(ALL_ROOMS)
	while not unset.shift_ended(): unset.tick()
	unset.next_business_shift()
	check(unset.s.workers.all(func(member): return not member.has("shift_change_until")),"no shift-change time unless configured (old behaviour)")
	var lockers=open_second_shift(business(ALL_ROOMS))
	var none=open_second_shift(business())
	var start: int=lockers.s.minute
	check(lockers.s.workers.all(func(member): return int(member.shift_change_until)==start+3),"Locker room halves shift change to 3m")
	check(none.s.workers.all(func(member): return int(member.shift_change_until)==none.s.minute+6),"shift change takes 6m without a locker room")
	check(not events_with(lockers,"(Locker room cuts it from 6m)").is_empty(),"locker-room effect is in the event log")
	check(events_with(none,"Locker room").is_empty() and not events_with(none,"Shift change: the crew is changing").is_empty(),"shift change logged without a locker-room claim")
	var worker: Dictionary=lockers.s.workers[0]
	check(not lockers.within_worker_calendar(worker) and People.status(lockers,worker).begins_with("Changing for shift"),"crew is unavailable while changing")
	check(lockers.within_worker_calendar(worker,start+3),"crew is available once changed")
	check(Save.check_state(lockers.s),"shift-change state validates")

func departments_default_from_skills_and_hires() -> void:
	var model=Model.new()
	var expected={"Mara":"fabrication","Jules":"fabrication","Ren":"assembly","Sam":"quality"}
	for worker in model.s.workers:
		check(worker.get("department")==expected.get(worker.name),"%s defaults to %s" % [worker.name,expected.get(worker.name)])
		check(CrewLook.valid_appearance(worker.get("appearance")),"%s has a valid appearance" % worker.name)
	check(CrewLook.department_for_skills([5]).begins_with("fabrication") and CrewLook.default_appearance({"name":"W","skills":[5]}).headwear=="welding_helmet","welders get a welding helmet")
	check("esd_smock" in CrewLook.default_appearance({"name":"E","skills":[7]}).ppe,"electrical assemblers wear an ESD smock")
	check(CrewLook.department_for_skills([])=="logistics","no production skill defaults to logistics")
	check(CrewLook.department_for_skills([2,1,2])=="quality","majority of skills decides the department")
	var business_model=business()
	business_model.tick()
	var before: int=business_model.s.workers.size()
	var message: String=People.hire(business_model)
	check(business_model.s.workers.size()==before+1,"hire succeeds: "+message)
	var hire: Dictionary=business_model.s.workers.back()
	check(CrewLook.valid_department(hire.get("department")) and CrewLook.valid_appearance(hire.get("appearance")),"new hire gets a department and appearance")
	var index: int=business_model.s.workers.size()-1
	var skin: int=int(hire.appearance.skin)
	check(CrewLook.set_department(business_model,index,"maintenance").contains("moved to Maintenance"),"department can be reassigned")
	check(hire.department=="maintenance" and "overalls" in hire.appearance.ppe and hire.appearance.headwear=="cap" and int(hire.appearance.skin)==skin,"dress code follows the department and personal look stays")
	check(not events_with(business_model,"moved to Maintenance").is_empty(),"department change is logged")
	check(CrewLook.set_department(business_model,index,"pirates")=="Choose a department.","unknown department refused")
	check(Save.check_state(business_model.s),"state with departments validates")

func appearance_validation_and_old_saves() -> void:
	var model=business()
	model.tick()
	var old: Dictionary=model.s.duplicate(true)
	for worker in old.workers:
		worker.erase("department")
		worker.erase("appearance")
	check(Save.check_state(old),"old saves without department or appearance stay valid")
	check(CrewLook.department(old.workers[3])=="quality" and CrewLook.valid_appearance(CrewLook.appearance(old.workers[3])),"old saves default department and look without migration")
	check(CrewLook.appearance(old.workers[0])==CrewLook.appearance(old.workers[0].duplicate(true)),"default look is deterministic")
	var crafted: Array=[
		func(state): state.workers[0].department="pirates",
		func(state): state.workers[0].appearance.skin=99,
		func(state): state.workers[0].appearance.headwear="crown",
		func(state): state.workers[0].appearance.ppe=["gloves","gloves"],
		func(state): state.workers[0].appearance.mood="happy",
		func(state): state.workers[0].appearance.glasses="yes",
		func(state): state.shift_change_minutes=999,
		func(state): state.workers[0].shift_change_until="soon",
		func(state): state.site={"width":12,"height":10,"receiving":[0,5],"rooms":[{"name":"X","kind":"r77","bounds":[0,0,1,1],"capacity":1,"access":"qualified"}]},
	]
	for index in crafted.size():
		var state: Dictionary=model.s.duplicate(true)
		crafted[index].call(state)
		check(not Save.check_state(state),"crafted save %d rejected" % index)
	var incident_state: Dictionary=model.s.duplicate(true)
	incident_state.safety_incidents=[{"station":0,"minute":5,"hazard":"Spill","control_minutes":4,"first_aid_from":3}]
	check(not Save.check_state(incident_state),"first-aid record that does not shorten control is rejected")

func save_round_trip_and_ghost_isolation() -> void:
	var model=business(ALL_ROOMS)
	model.tick()
	model.s.workers[1].appearance.hair_colour=4
	model.s.workers[1].appearance.glasses=true
	Rooms.set_shift_change(model,4)
	var restored=Model.new()
	restored.s=JSON.parse_string(JSON.stringify(model.s))
	check(Save.check_state(restored.s),"JSON round-trip validates")
	check(int(restored.s.workers[1].appearance.hair_colour)==4 and restored.s.workers[1].appearance.glasses==true,"personal look survives save/load")
	check(Rooms.active(restored.s).size()==Rooms.ABILITIES.size(),"room abilities survive save/load")
	check(repair(restored)==ceili(Model.REPAIR_TIME/2.0),"restored layout still repairs faster")
	for minute in 5: restored.tick()
	check(Save.check_state(restored.s),"restored state keeps simulating validly")
	var live=business(ALL_ROOMS)
	live.tick()
	var ghost=live.copy_model()
	ghost.s.site.rooms=ghost.s.site.rooms.filter(func(room): return room.name!="Maintenance bay")
	ghost.s.workers[0].department="office"
	ghost.s.workers[0].appearance.headwear="cap"
	check(repair(ghost)==Model.REPAIR_TIME,"Ghost without the bay repairs at full time")
	check(repair(live)==ceili(Model.REPAIR_TIME/2.0),"live plan keeps its bay after the Ghost edit")
	check(live.s.site.rooms.size()==ALL_ROOMS.size(),"Ghost room edits do not touch the live site")
	check(live.s.workers[0].department=="fabrication" and live.s.workers[0].appearance.headwear!="cap","Ghost department and look edits stay in the Ghost")
	check(events_with(live,"repair takes").size()==1 and events_with(ghost,"repair takes").is_empty(),"room effect logs stay in their own model")

func has_part(list: Array, part: String, colour: String="") -> bool:
	return list.any(func(shape): return shape.part==part and (colour.is_empty() or shape.color.is_equal_approx(Color(colour))))

func crew_figure_follows_dress_code() -> void:
	var quality: Array=CrewLook.shapes({"name":"Sam","skills":[2]})
	check(has_part(quality,"torso","#F3F4F1") and has_part(quality,"collar","#6A4FB0"),"quality wears a white lab coat with purple collar")
	var logistics: Array=CrewLook.shapes({"name":"Lee","skills":[],"department":"logistics"})
	check(has_part(logistics,"vest","#D6E83A") and has_part(logistics,"reflective"),"logistics wears a hi-vis vest")
	var welder: Array=CrewLook.shapes({"name":"Wren","skills":[5]})
	check(has_part(welder,"visor") and has_part(welder,"apron") and not has_part(welder,"eye"),"welders wear helmet and apron")
	var maintenance: Array=CrewLook.shapes({"name":"Max","skills":[0],"department":"maintenance","appearance":CrewLook.default_appearance({"name":"Max","skills":[0]},"maintenance")})
	check(has_part(maintenance,"torso","#2C4770") and has_part(maintenance,"tool_belt") and has_part(maintenance,"straps"),"maintenance wears navy overalls and a tool belt")
	var office: Array=CrewLook.shapes({"name":"Ola","skills":[1],"department":"office","appearance":CrewLook.default_appearance({"name":"Ola","skills":[1]},"office")})
	check(has_part(office,"torso","#7E8F55") and has_part(office,"badge"),"office wears olive with a lanyard")
	var fabrication: Array=CrewLook.shapes({"name":"Mara","skills":[0]})
	check(has_part(fabrication,"torso","#C9562B") and has_part(fabrication,"ear_defenders") and has_part(fabrication,"glove"),"fabrication wears orange with ear defenders and gloves")
	check(CrewLook.shapes({"name":"Mara","skills":[0],"task":"Carrying"},"carry").any(func(shape): return shape.part=="box"),"carry pose holds a box")
	var a: Dictionary=CrewLook.default_appearance({"name":"Mara","skills":[0]})
	var b: Dictionary=CrewLook.default_appearance({"name":"Jules","skills":[0]})
	check(a!=b,"different names get different personal looks")

func ui_shows_department_and_draws_crew() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.reset_shift(false)
	game.shell.enter_session()
	game.model=Model.new()
	game.model.start_business(1)
	game.model.tick()
	var sam: int=-1
	for i in game.model.s.workers.size():
		if game.model.s.workers[i].name=="Sam": sam=i
	game.open_people(sam)
	await process_frame
	check(game.people_roster.get_item_text(sam).contains("Quality"),"roster shows the department: "+game.people_roster.get_item_text(sam))
	game.talk_to_worker(sam)
	await process_frame
	check(game.report_text.text.contains("Department · Quality · White lab coat with purple collar"),"Crew Clipboard shows the department")
	check(game.report_text.text.contains("PPE · lab coat, safety glasses"),"Crew Clipboard shows PPE")
	var canvas=Node2D.new()
	root.add_child(canvas)
	var drawn: Array=[0]
	var paint=func():
		for worker in game.model.s.workers:
			CrewLook.draw_worker(canvas,Vector2(100,100),1.25,worker,null)
			drawn[0]+=1
		CrewLook.draw_worker(canvas,Vector2(160,100),1.0,game.model.s.workers[0],game.workshop_art.crew_texture(0,"Available",false,0))
		drawn[0]+=1
	canvas.draw.connect(paint)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	check(drawn[0]==game.model.s.workers.size()+1,"procedural and overlay crew figures draw")
	game.model.s.workers[sam].appearance.hair_style=6
	game.save_game(0,"Departments")
	game.load_game(0)
	check(int(game.model.s.workers[sam].appearance.hair_style)==6 and game.model.s.workers[sam].department=="quality","department and look survive the game save slot")
	canvas.queue_free()
	game.queue_free()
	await process_frame
