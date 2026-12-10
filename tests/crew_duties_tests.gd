extends "res://tests/test_case.gd"
## #341: idle workers do routine workshop duties that give way at once to real work, and no path gives a
## worker work at a process they are not qualified and trained for.

const Model=preload("res://game/sim/simulation.gd")
const Save=preload("res://game/sim/save_validation.gd")
const IdleDuties=preload("res://game/sim/idle_duties.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Vehicles=preload("res://game/sim/vehicles.gd")
const ScenarioIo=preload("res://game/sim/scenario_io.gd")
const Variants=preload("res://game/sim/ghost_variants.gd")

func run() -> void:
	idle_duties()
	gives_way()
	break_room()
	qualification_paths()
	every_mode()
	if failures.is_empty():
		print("PASS: crew duties %d checks: idle crews clean, calibrate, tidy and take breaks without travel or cash; duties give way to work; unqualified work is refused on every path and in every mode." % checks)
	quit(1 if not failures.is_empty() else 0)

## A model with the training crew and no orders, so everyone is idle.
func idle_model():
	var model=Model.new()
	model.s.jobs.clear()
	return model

func idle_duties() -> void:
	var model=idle_model()
	var ghost=model.copy_model()
	var starts: Array=model.s.workers.map(func(w): return w.cell.duplicate())
	var seen: Dictionary={}
	var moved: bool=false
	for minute in 90:
		model.tick(); ghost.tick()
		for index in model.s.workers.size():
			var w: Dictionary=model.s.workers[index]
			var kind: String=IdleDuties.label(w)
			if not kind.is_empty(): seen[kind]=true
			if IdleDuties.shown_cell(w)!=w.cell: moved=true
			check(w.cell==starts[index],"%s keeps their model cell while on duties" % w.name)
			if kind=="Calibrating" and w.duty.has("station"):
				check(int(model.s.stations[int(w.duty.station)].kind) in w.skills,"%s calibrates only a machine of a process they are qualified for" % w.name)
		check(model.s.stations.all(func(st): return st.busy<0),"no duty reserves a machine (minute %d)" % model.s.minute)
	check(seen.has("Cleaning") and seen.has("Calibrating"),"idle workers clean and calibrate: "+str(seen.keys()))
	check(not seen.has("Informal break"),"without a break room nobody walks off for a break")
	check(moved,"idle workers are drawn moving around the floor")
	check(model.s.travel==0,"duty walking does not count toward the travel stat")
	check(JSON.stringify(model.s.workers)==JSON.stringify(ghost.s.workers),"Plan and Ghost copies stay in step")
	check(model.state_problem()=="","a floor of workers on duties validates: "+model.state_problem())
	# A full training shift with orders gives the same results as a crew that never does duties.
	var plan=Model.new()
	var still=plan.copy_model()
	var duties: int=0
	for minute in 300:
		for w in still.s.workers: w.erase("duty")
		plan.tick(); still.tick()
		duties+=plan.s.workers.filter(func(w): return not IdleDuties.label(w).is_empty()).size()
	for w in still.s.workers: w.erase("duty")
	check(duties>0,"workers do duties between orders in the training shift")
	var same: bool=plan.s.cash==still.s.cash and plan.s.travel==still.s.travel and plan.s.completed==still.s.completed and plan.s.late==still.s.late
	check(same and JSON.stringify(plan.s.jobs)==JSON.stringify(still.s.jobs),"duties change no cash, travel, shipped, late or order result")
	check(range(plan.s.workers.size()).all(func(i): return plan.s.workers[i].cell==still.s.workers[i].cell and plan.s.workers[i].task==still.s.workers[i].task),"duties change no worker's model cell or task")

func gives_way() -> void:
	var model=idle_model()
	while model.s.minute<30: model.tick()
	var mara: Dictionary=model.s.workers[0]
	check(not IdleDuties.label(mara).is_empty() or not model.s.workers[1].get("duty",{}).get("kind","").is_empty(),"the Cutting crew is on duties before work arrives")
	model.s.jobs.append(model.new_order(0,0))
	var taken: int=-1
	for minute in 6:
		model.tick()
		for index in 2:
			if model.s.workers[index].job==0: taken=index
		if taken>=0: break
	check(taken>=0,"a released order is taken by a qualified worker within minutes, duties or not")
	if taken<0: return
	var worker: Dictionary=model.s.workers[taken]
	check(worker.task in ["To pickup","Carrying"] and IdleDuties.label(worker).is_empty(),"the worker drops the duty for the order at once: "+worker.task)
	model.tick()
	check(not worker.has("duty"),"the duty record is cleared once real work starts")
	check(model.state_problem()=="","the floor stays valid: "+model.state_problem())
	# Leaving the floor ends a duty too, so nobody stays drawn at a duty spot while away.
	var away=idle_model()
	while away.s.minute<30: away.tick()
	var sam: Dictionary=away.s.workers[3]
	check(sam.has("duty"),"Sam is on duties before leaving")
	sam.incident_absences=[[away.s.minute+1,away.s.minute+30]]
	away.tick()
	check(not sam.has("duty") and IdleDuties.shown_cell(sam)==sam.cell,"an absent worker drops the duty")

func break_room() -> void:
	var model=idle_model()
	model.s.site=model.s.get("site",{})
	model.s.site.width=Model.W
	model.s.site.height=Model.H
	model.s.site.rooms=[{"name":"Rest area","bounds":[0,0,2,2],"capacity":2,"access":"qualified","purpose":"break"}]
	var rested: bool=false
	for minute in 120:
		model.tick()
		for w in model.s.workers:
			if IdleDuties.label(w)=="Informal break" and not IdleDuties.walking(w):
				rested=rested or Rect2i(0,0,2,2).has_point(model.cell_vec(IdleDuties.shown_cell(w)))
	check(rested,"with a break room, idle workers take an informal break inside it")
	check(model.s.travel==0,"walking to an informal break is not production travel")

func qualification_paths() -> void:
	var model=Model.new()
	# Nobody may cut: Mara and Jules lose Cutting.
	model.s.workers[0].skills=[]
	model.s.workers[1].skills=[1]
	for minute in 60:
		model.tick()
		check(model.state_problem()=="","dispatch keeps every worker on qualified work (minute %d): %s" % [model.s.minute,model.state_problem()])
	check(model.s.jobs.all(func(j): return j.stage>0 or j.status in ["Backlog","Waiting"]),"no Cutting work starts without a qualified cutter")
	check(not model.available_for_assignment(model.s.workers[3],0),"an idle, unqualified worker is not available for Cutting")
	var plan: Array=model.empty_crew_plan()
	plan[0]=3
	check(model.set_crew_plan(plan)=="Sam is not qualified for %s." % Model.TYPES[0],"the crew plan refuses an unqualified preference with a status message")
	check(Delegation.appoint(model,"quality",0,1,0).begins_with("Choose a qualified holder"),"delegation refuses an unqualified holder with a status message")
	var forklift: Dictionary={"licence":true,"kind":"vehicle"}
	check(not Vehicles.licensed(model.s.workers[0],forklift),"an unlicensed worker cannot take a vehicle's controls")
	# Routed tasks on a floor machine need its process skill even when the operation names no qualification.
	var fresh=Model.new()
	check(not fresh.routed_task_available({"person":"Ren","machine":"station-1","work_order":-1}),"a routed task refuses an operator not qualified for the machine")
	check(fresh.routed_task_available({"person":"Mara","machine":"station-1","work_order":-1}),"the same routed task accepts a qualified operator")
	# The validator, saves and plan or Ghost restores reject a worker on unqualified work.
	while fresh.s.minute<40: fresh.tick()
	var holder: int=fresh.s.workers.find_custom(func(w): return w.job>=0)
	check(holder>=0,"someone holds work at minute 40")
	if holder<0: return
	var forced: Dictionary=fresh.s.duplicate(true)
	forced.workers[holder].skills=[]
	var broken=Model.new()
	broken.s=forced
	check(broken.state_problem()=="%s holds work at a process they are not qualified for." % forced.workers[holder].name,"the validator names unqualified work: "+broken.state_problem())
	check(not Save.check_state(forced),"a save with unqualified work is refused")
	check(Variants.restore_models({"plan":forced.duplicate(true),"baseline":fresh.s.duplicate(true)}).has("error"),"an adopted plan or Ghost with unqualified work is refused")

## Training, sandbox, campaign and casual runs, each with a Ghost copy in step, never break the rule.
func every_mode() -> void:
	var runs: Dictionary={}
	runs.training=Model.new()
	var sandbox=Model.new(); sandbox.start_sandbox(1); runs.sandbox=sandbox
	var campaign=Model.new(); campaign.start_business(1); runs.campaign=campaign
	var parsed: Dictionary=ScenarioIo.parse(FileAccess.get_file_as_string("res://Training/fabrication-shop.json"))
	check(not parsed.has("error"),"the casual workplace loads")
	if not parsed.has("error"):
		parsed.model.s.casual_factory=true
		runs.casual=parsed.model
	for mode in runs:
		var plan=runs[mode]
		# Leave one cutter so unqualified people stand idle beside waiting work.
		var cutters: Array=range(plan.s.workers.size()).filter(func(i): return 0 in plan.s.workers[i].skills)
		for i in cutters.slice(1): plan.s.workers[i].skills.erase(0)
		var ghost=plan.copy_model()
		var problem: String=""
		var duties: int=0
		for minute in 240:
			plan.tick(); ghost.tick()
			for model in [plan,ghost]:
				if problem.is_empty(): problem=model.state_problem()
			duties+=plan.s.workers.filter(func(w): return not IdleDuties.label(w).is_empty()).size()
		check(problem.is_empty(),"%s: every minute keeps every worker on qualified work: %s" % [mode,problem])
		check(JSON.stringify(plan.s.workers)==JSON.stringify(ghost.s.workers),"%s: Plan and Ghost stay in step" % mode)
		check(duties>0,"%s: idle workers do duties during the run" % mode)
		var on_duty: int=plan.s.workers.find_custom(func(w): return w.has("duty"))
		if on_duty>=0:
			check(Save.problem(plan.s)=="","%s: a save with workers on duties is valid: %s" % [mode,Save.problem(plan.s)])
			var bad: Dictionary=plan.s.duplicate(true)
			bad.workers[on_duty].duty.kind="Juggling"
			check(not Save.check_state(bad),"%s: a save with an unknown duty is refused" % mode)
