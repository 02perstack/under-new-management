extends "res://tests/test_case.gd"
## Workplace catalogue and 8-stage simulation foundation.

const Model=preload("res://game/sim/simulation.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Templates=preload("res://game/sim/planner_equipment_templates.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Painter=preload("res://game/render/floor_painter.gd")
const MachineArt=preload("res://game/render/machine_art.gd")
const MotionArt=preload("res://game/render/motion_art.gd")
const EquipmentAudio=preload("res://game/audio/equipment_audio.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")

func run() -> void:
	catalogue_is_valid_and_matches_simulation()
	stage_table_drives_every_stage_list()
	catalogue_rejects_bad_data()
	new_stage_route_delivers()
	legacy_orders_finish_after_inspection()
	old_saves_migrate()
	training_uses_workplace_stages()
	catalogue_templates_build_valid_scenarios()
	await main_screen_draws_new_stage()
	if failures.is_empty():
		print("PASS: 80-machine catalogue, one stage table, 8-stage simulation, routed new-stage delivery, legacy completion, save migration, workplace-scoped training, catalogue templates and new-stage drawing.")
	quit(1 if not failures.is_empty() else 0)

func catalogue_is_valid_and_matches_simulation() -> void:
	var data: Dictionary=Catalogue.data()
	check(not data.is_empty(),"catalogue loads")
	check(data.stages.size()==Model.TYPES.size() and Model.DONE_STAGE==Model.TYPES.size(),"stage count matches simulation and done marker")
	for i in Model.TYPES.size():
		var stage: Dictionary=data.stages[i]
		check(stage.name==Model.TYPES[i],"stage %d name" % i)
		check(int(stage.minutes)==Model.DURATIONS[i] and int(stage.station_cost)==Model.PRICES[i],"stage %d minutes and cost match the simulation" % i)
		check(Catalogue.machines(i).size()==10,"stage %s has 10 machines" % Model.TYPES[i])
	check(data.machines.size()==80 and data.storage.size()==12 and data.handling.size()==10 and data.packing.size()==8 and data.rooms.size()==16 and data.site.size()==9,"catalogue section sizes")
	check(Catalogue.role(1)=="assembly" and Catalogue.role(2)=="inspection","core roles preserved")
	check(float(Catalogue.room("fatigue_recovery").multiplier)==3.0,"rooms expose simulation abilities")
	var laser: Dictionary=Catalogue.machines(0).filter(func(m): return m.name=="Fibre laser cutter")[0]
	check(int(laser.footprint[0])==5 and int(laser.footprint[1])==2 and laser.size_m[0]==9.5,"real size maps to tiles at 2 m per tile")

## E3: every per-stage list is a column of Catalogue.STAGES, so a ninth stage is one new row.
func stage_table_drives_every_stage_list() -> void:
	var live: Dictionary={"name":Model.TYPES,"minutes":Model.DURATIONS,"price":Model.PRICES,"machine":MachineArt.DEFAULTS,
		"motion":MotionArt.MOTIONS,"cue":EquipmentAudio.STAGE_CUES}
	for key in live: check(live[key]==Catalogue.stage_column(key),"%s is the table's %s column" % [key,key])
	check(Painter.COLORS==Catalogue.stage_column("color").map(func(hex): return Color(hex)),"floor colours are the table's colour column")
	check(Wellbeing.PROCESS_COUNT==Catalogue.STAGES.size() and Catalogue.STAGE_NAMES==Model.TYPES,"crew and catalogue counts follow the table")
	var ninth: Array=Catalogue.STAGES+[{"name":"Painting","minutes":12,"price":2500,"color":"c08bd6","motion":"spray","machine":"Paint booth","cue":"hum"}]
	for key in Catalogue.STAGES[0]: check(Catalogue.stage_column(key,ninth).size()==9,"a ninth stage gives nine %s entries" % key)
	check(Catalogue.ASSEMBLY==Catalogue.STAGE_NAMES.find("Assembly") and Catalogue.INSPECTION==Catalogue.STAGE_NAMES.find("Inspection"),"named stage ids point at their rows")
	check(Model.TYPES.is_read_only(),"derived lists cannot be changed at run time")

func catalogue_rejects_bad_data() -> void:
	var base: String=FileAccess.get_file_as_string(Catalogue.PATH)
	check(not Catalogue.decode(base).has("error"),"shipped catalogue validates")
	var cases: Dictionary={
		"duplicate machine id":func(c): c.machines[1].id=c.machines[0].id,
		"footprint far from real size":func(c): c.machines[0].footprint=[12,12],
		"renamed core stage":func(c): c.stages[1].name="Painting",
		"inspection role moved":func(c): c.stages[2].role="process",
		"room without multiplier":func(c): c.rooms[0].erase("multiplier"),
		"machine in unknown stage":func(c): c.machines[0].stage=9,
		"stage without machines":func(c): c.machines=c.machines.filter(func(m): return int(m.stage)!=5),
		"unknown department":func(c): c.stages[3].department="sales",
		"wrong version":func(c): c.version=2,
	}
	for label in cases:
		var bad: Dictionary=JSON.parse_string(base)
		cases[label].call(bad)
		check(Catalogue.decode(JSON.stringify(bad)).has("error"),"rejects "+label)

func new_stage_route_delivers() -> void:
	var model=Model.new()
	check(model.place(3,Vector2i(5,5)).is_empty() or model.s.stations.size()==4,"a Forming machine can be placed")
	check(model.s.stations.any(func(st): return int(st.kind)==3),"Forming station exists")
	model.s.workers[0].skills=[0,3]
	var job: Dictionary=model.s.jobs[0]
	job.route=[0,3,1,2]; job.route_index=0; job.stage=0
	check(3 in model.workplace_stages(),"workplace stages include Forming")
	var formed: bool=false
	for minute in 220:
		model.tick()
		if job.get("trace",[]).any(func(line): return str(line).contains("began Forming")): formed=true
		if job.status=="Delivered": break
	check(formed,"order was processed on the Forming machine: "+str(job.get("trace",[])))
	check(job.status=="Delivered" and job.stage==Model.DONE_STAGE,"routed order through a new stage is delivered (stage %s, %s)" % [job.stage,job.status])
	check(model.validate_state() and Save.check_state(model.s),"state with a new-stage machine validates")

func legacy_orders_finish_after_inspection() -> void:
	var model=Model.new()
	var job: Dictionary=model.s.jobs[1]
	check(not job.has("route"),"default orders keep the legacy core route")
	for minute in 220:
		model.tick()
		if job.status=="Delivered": break
	check(job.status=="Delivered" and job.stage==Model.DONE_STAGE,"legacy order completes after Inspection, never entering stage 3")
	check(model.remaining_operations({"stage":1}).size()==2,"legacy remaining operations stop at Inspection")

func old_saves_migrate() -> void:
	var model=Model.new()
	for minute in 160: model.tick()
	var legacy: Dictionary=model.s.duplicate(true)
	legacy.erase("stage_count")
	var done_jobs: int=0
	for job in legacy.jobs:
		if int(job.stage)==Model.DONE_STAGE: job.stage=3; done_jobs+=1
	legacy.crew_plan=[1,-1,-1]
	check(done_jobs>0,"fixture has finished orders")
	check(not Save.check_state(legacy),"unmigrated three-stage save is not accepted as current")
	Model.migrate_state(legacy)
	check(Save.check_state(legacy),"migrated save validates")
	check(legacy.jobs.filter(func(j): return int(j.stage)==Model.DONE_STAGE).size()==done_jobs,"finished orders stay finished after migration")
	check(legacy.crew_plan==[1,-1,-1,-1,-1,-1,-1,-1],"crew plan widened without changing preferences")
	var again: Dictionary=legacy.duplicate(true)
	Model.migrate_state(again)
	check(again==legacy,"migration is idempotent")
	var restored=Model.new(); restored.s=legacy
	for minute in 20: restored.tick()
	check(restored.validate_state(),"migrated save keeps simulating")

func training_uses_workplace_stages() -> void:
	var model=Model.new()
	var sam: Dictionary=model.s.workers[3]
	sam.skills=[0,1,2]
	check(model.train(3).contains("every process in this workplace"),"no paid training for stages the workplace does not use")
	check(model.place(4,Vector2i(5,5)).is_empty() or model.s.stations.any(func(st): return int(st.kind)==4),"place a Machining centre")
	check(model.train(3).begins_with("Training started") and sam.train_kind==4,"training targets the new Machining stage")
	check(model.set_crew_plan([0,-1,-1]).contains("saved") and model.s.crew_plan.size()==Model.TYPES.size(),"short crew plans are padded")
	var business=Model.new()
	business.start_business(1)
	var checks: Array=business.commissioning_readiness()
	check(checks.size()==1+2*business.workplace_stages().size(),"expansion commissioning only checks stages this workplace uses (%d checks)" % checks.size())
	business.place(5,Vector2i(5,5))
	check(business.commissioning_readiness().any(func(c): return str(c.evidence).begins_with("Welding")),"adding a Welding machine adds Welding to commissioning")

func catalogue_templates_build_valid_scenarios() -> void:
	var all: Array=Templates.all_process()
	check(all.size()==Templates.PROCESS.size()+80,"planner offers the original profiles plus 80 catalogue machines")
	check(all[0]==Templates.PROCESS[0],"original template indices are unchanged")
	var index: int=all.find_custom(func(spec): return spec[0]=="Press brake")
	check(index>=Templates.PROCESS.size() and all[index][1]==3,"catalogue press brake is a Forming template")
	var base: Dictionary=JSON.parse_string(Scenario.template())
	base.site.width=24
	base.site.height=24
	for i in range(Templates.PROCESS.size(),all.size()):
		var spec: Array=all[i]
		var placed: Dictionary=Templates.apply(base,i,false,Vector2i(14,12),i%4)
		check(placed.has("draft"),"%s template applies: %s" % [spec[0],placed.get("error","")])
		if not placed.has("draft"): continue
		var parsed: Dictionary=Scenario.parse(JSON.stringify(placed.draft))
		check(parsed.has("model"),"%s scenario parses: %s" % [spec[0],parsed.get("error","")])
		if parsed.has("model"):
			var station: Dictionary=parsed.model.s.stations.back()
			check(station.kind==spec[1] and station.process_minutes==spec[4],"%s keeps stage and cycle time" % spec[0])

func main_screen_draws_new_stage() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.reset_shift(false)
	game.shell.enter_session()
	game.model.place(6,Vector2i(5,5))
	game.model.s.workers[0].skills=[0,6]
	game.model.s.jobs[0].merge({"route":[0,6,1,2],"route_index":1,"stage":6,"status":"Waiting"},true)
	game.refresh(); game.queue_redraw()
	await process_frame
	await process_frame
	check(game.model.s.stations.any(func(st): return int(st.kind)==6),"finishing machine on the floor")
	check(game.is_inside_tree(),"main screen draws a new-stage machine and queue badge without errors")
	game.queue_free()
	await process_frame
