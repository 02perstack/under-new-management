extends SceneTree
## ACC-017: content for Forming, Machining, Welding, Finishing and Electrical.
## Campaign product modules route orders through each new stage; the saved plan drives
## commissioning, training and order flow; Training scenarios need each new stage.

const Model=preload("res://game/sim/simulation.gd")
const Catalog=preload("res://game/sim/product_catalog.gd")
const Balance=preload("res://game/sim/economy_balance.gd")
const NEW_STAGES=[3,4,5,6,7]
const SCENARIOS={"sheet-metal-enclosures":[3,5,6],"machined-pump-parts":[4],"control-panel-build":[7]}

var failures: Array[String]=[]

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)
		printerr("FAIL: "+label)

func run() -> void:
	every_new_stage_has_content()
	for module in Catalog.MODULES.size():
		if not Catalog.added_stages(module).is_empty(): campaign_module_runs(module)
	commissioning_checks_planned_stages()
	scenarios_need_their_stages()
	if failures.is_empty():
		print("PASS: every new stage has a campaign product module and a Training scenario; plans drive commissioning, training and routed delivery; scenarios need their stages.")
	quit(1 if not failures.is_empty() else 0)

func every_new_stage_has_content() -> void:
	for kind in NEW_STAGES:
		var modules: Array=range(Catalog.MODULES.size()).filter(func(m): return kind in Catalog.added_stages(m))
		check(modules.size()>=1,"%s has a campaign product module" % Model.TYPES[kind])
		var scenarios: Array=SCENARIOS.keys().filter(func(f): return kind in SCENARIOS[f])
		check(scenarios.size()>=1,"%s has a Training scenario" % Model.TYPES[kind])
	for module in Catalog.MODULES.size():
		var route: Array=Catalog.MODULES[module].route
		check(route.is_empty() or (route.back()==2 and not 2 in route.slice(0,-1)),"module %d ends in Inspection only" % module)

func campaign_module_runs(module: int) -> void:
	var kind: int=Catalog.added_stages(module)[0]
	var label: String=Catalog.MODULES[module].name
	var model=Model.new()
	model.start_business(1)
	var sector: int=Catalog.MODULES[module].sectors[0]
	model.s.business.sector=sector
	model.s.business.product_plan.sector=sector
	for material in Model.MATERIALS.size():
		model.s.supply.stock[material]+=40
		model.s.supply.received[material]+=40
	check(not kind in model.workplace_stages(),label+": stage unused before the plan")
	var message: String=model.set_product_plan(module,1)
	check(message.contains("saved") and message.contains("Install a %s station." % Model.TYPES[kind]) and message.contains("Qualify someone for %s." % Model.TYPES[kind]),label+": saving the plan names the missing machine and skill")
	check(kind in model.workplace_stages(),label+": the plan adds its stage to the workplace")
	var learner: int=-1
	for index in model.s.workers.size():
		var open: Array=model.workplace_stages().filter(func(stage): return stage not in model.s.workers[index].skills)
		if not open.is_empty() and int(open[0])==kind: learner=index
	if learner<0:
		model.s.workers[3].skills=range(Model.TYPES.size()).filter(func(stage): return stage!=kind and stage in model.workplace_stages())
		learner=3
	check(model.train(learner).begins_with("Training started") and int(model.s.workers[learner].train_kind)==kind,label+": training targets the planned stage")
	check(model.place(kind,Vector2i(6,6)).begins_with("Layout updated"),label+": a %s station can be installed" % Model.TYPES[kind])
	while not model.shift_ended(): model.tick()
	check(kind in model.s.workers[learner].skills,label+": the learner qualifies")
	check(model.product_plan_blockers().is_empty(),label+": the plan has no blockers once staffed and equipped")
	var first_new: int=model.s.jobs.size()
	check(model.next_business_shift().begins_with("New shift"),label+": next shift opens")
	var planned: Array=model.s.jobs.slice(first_new).filter(func(job): return kind in job.get("route",[]))
	# ACC-075: the shift opens as many orders as its demand level (6, 8 or 9); every one must route here.
	var opened: int=model.s.jobs.size()-first_new
	check(opened==int(Model.DEMAND_LEVELS[model.s.business.demand_level].orders) and planned.size()==opened,label+": every new order routes through %s" % Model.TYPES[kind])
	check(planned.all(func(job): return job.name.contains(label) and job.route==Catalog.route_for(sector,module)),label+": orders carry the module name and route")
	var worked_before: int=model.s.stations.filter(func(st): return int(st.kind)==kind).map(func(st): return int(st.worked)).reduce(func(a,b): return a+b,0)
	var guard: int=0
	while not model.shift_ended() and guard<Model.SHIFT_LENGTH:
		Balance.maintain(model); model.tick(); guard+=1
	var worked_after: int=model.s.stations.filter(func(st): return int(st.kind)==kind).map(func(st): return int(st.worked)).reduce(func(a,b): return a+b,0)
	check(worked_after>worked_before,label+": the %s station processes planned orders" % Model.TYPES[kind])
	check(planned.any(func(job): return model.s.jobs[job.id].status=="Delivered"),label+": a planned order is delivered through %s" % Model.TYPES[kind])
	check(model.validate_state(),label+": state stays valid")

func commissioning_checks_planned_stages() -> void:
	var model=Model.new()
	model.start_business(1)
	model.set_product_plan(7-2,1)
	model.s.business.project=1
	var evidence: Array=model.commissioning_readiness().map(func(check_entry): return check_entry.evidence)
	check(evidence.any(func(line): return line.begins_with("Forming equipment: 0 ready")) and evidence.any(func(line): return line.begins_with("Forming crew: 0 qualified")),"commissioning lists the planned Forming stage")
	check(model.first_commissioning_blocker(model.commissioning_readiness()).length()>0,"commissioning is blocked until the planned stage is ready")

func scenarios_need_their_stages() -> void:
	for file in SCENARIOS:
		var path: String="res://Training/%s.json" % file
		var passive: Dictionary=Balance.run_scenario(path)
		var sensible: Dictionary=Balance.run_scenario(path,"",true)
		check(not passive.has("error") and not sensible.has("error"),file+" parses")
		if passive.has("error") or sensible.has("error"): continue
		print("CONTENT %s: untrained %d/%d delivered; trained %s -> %d/%d on time, close $%d" % [file,passive.delivered,passive.orders,str(sensible.trained),sensible.on_time,sensible.orders,sensible.end_cash])
		for kind in SCENARIOS[file]: check(sensible.route_stages.has(kind),"%s routes through %s" % [file,Model.TYPES[kind]])
		check(passive.delivered==0,file+": without a qualified person for its new stage nothing ships")
		check(sensible.trained.size()==1 and sensible.on_time==sensible.orders,file+": training the missing skill delivers every order on time")
		check(sensible.valid and sensible.min_cash>=0,file+": the sensible run stays valid and solvent")
