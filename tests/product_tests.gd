extends SceneTree

const Model=preload("res://game/sim/simulation.gd")
var failures: int=0

func check(condition: bool, message: String) -> void:
	if condition: return
	failures+=1
	printerr("FAIL: "+message)

func _initialize():
	var game=Model.new()
	game.start_business(1)
	var original: Dictionary=game.s.jobs[0].duplicate(true)
	check(game.set_product_plan(2,1).contains("incompatible"),"Controls cannot be applied to a metal product")
	check(game.set_product_plan(3,4).contains("1–3"),"Quantity is bounded")
	check(game.set_product_plan(3,2).contains("revision 2"),"Valid changes create a new revision")
	check(game.s.jobs[0]==original,"Committed orders keep their original design")
	while not game.shift_ended(): game.tick()
	game.next_business_shift()
	var order: Dictionary=game.s.jobs[8]
	check(order.route==[1,2] and order.stage==1,"Pre-cut hardware skips Cutting")
	check(order.bom==[4,0,2] and order.product.revision==2,"Mixed bill scales with quantity and records revision")
	check(not game.material_ready(order),"Missing one input blocks the entire lot")
	game.buy_material(0)
	game.buy_material(2)
	for i in range(Model.SUPPLY_LEAD-1): game.tick()
	check(order.started<0,"Order waits until delivery")
	game.tick()
	check(order.started==game.s.minute and game.s.supply.used[2]>=2,"Both materials issued together")
	while not game.shift_ended(): game.tick()
	check(game.validate_state(),"Configured production reconciles inventory and finance")
	check(order.trace.any(func(line): return line.contains("began Assembly")) and not order.trace.any(func(line): return line.contains("began Cutting")),"Actual order follows the selected alternate route")
	var industrial=Model.new()
	industrial.start_business(1)
	industrial.s.business.sector=2
	industrial.configure_contract(0)
	var frame: Dictionary=industrial.s.jobs[0]
	check(frame.route==[0,1,0,2],"Industrial equipment requires post-assembly machining")
	industrial.advance_operation(frame)
	industrial.advance_operation(frame)
	check(frame.stage==0 and frame.route_index==2,"Repeated Cutting has a distinct route cursor")
	industrial.advance_operation(frame)
	industrial.start_rework(frame)
	check(frame.stage==1 and frame.route_index==1,"Rework returns to the Assembly operation")
	industrial.set_product_plan(4,1)
	industrial.configure_contract(0)
	check(frame.route==[0,1,0,1,1,2] and frame.bom==[1,1,2],"Twin subassemblies add separate material and process requirements.")
	for step in range(5): industrial.advance_operation(frame)
	check(frame.trace.any(func(line): return line.contains("Frame subassembly completed")),"Frame completion is recorded.")
	check(frame.trace.any(func(line): return line.contains("Controls subassembly completed")),"Controls completion is recorded.")
	check(frame.trace.any(func(line): return line.contains("joined for final inspection")),"Joining precedes inspection.")
	industrial.start_rework(frame)
	check(frame.route_index==4,"Rework of a joined batch returns to the joining operation.")
	simplification()
	drawn_route()
	await simplify_screen()
	print("Product configuration: %d failures." % failures)
	if failures==0: print("PASS: product configuration — invalid controls and quantities rejected, valid changes create revisions while committed orders keep their design, routes skip or repeat operations correctly, mixed bills scale and block on any missing input, configured production reconciles inventory and finance, subassemblies and rework return to the right operation.")
	quit(1 if failures else 0)


## #1257 (ACC-3440, ACC-3441)
func simplification() -> void:
	var model=Model.new()
	model.start_business(1)
	var catalog=Model.Catalog
	check(model.set_product_plan(3,1,true).contains("no simpler design"),"Only authored products can be simplified")
	model.set_product_plan(1,1)
	model.configure_contract(0)
	var released: Dictionary=model.s.jobs[0].duplicate(true)
	var before: String=JSON.stringify(model.s)
	var preview: Dictionary=catalog.simplification_preview(model,1,1)
	check(JSON.stringify(model.s)==before,"The preview changes nothing")
	check(preview.stage=="Cutting","The twice-used stage is the constraint")
	check(preview.simplified.minutes<preview.current.minutes and preview.machine.minutes==preview.current.minutes,"Only simplifying removes minutes")
	check(preview.simplified.load<preview.current.load and preview.simplified.load<=preview.machine.load,"Simplifying relieves the constraint at least as much as a machine")
	check(preview.simplified.contribution<preview.current.contribution,"The simpler design gives up contribution")
	check(preview.simplified.horizon_cost<preview.machine.horizon_cost,"Simplifying can beat adding capacity")
	var cash: float=model.s.cash
	model.s.cash=10
	check(model.set_product_plan(1,1,true).contains("Insufficient cash"),"Engineering needs cash")
	model.s.cash=cash
	check(model.set_product_plan(1,1,true).contains("revision"),"The simpler design is a new revision")
	check(model.s.cash==cash-catalog.SIMPLIFICATIONS[1].cost,"Engineering cost is charged")
	check(model.s.jobs[0]==released,"Released orders keep their frozen revision and route")
	check(model.validate_state(),"A simplified plan is a valid save")
	model.configure_contract(1,1)
	var next: Dictionary=model.s.jobs[1]
	check(next.route==[0,1,2] and next.product.simplified and next.product.revision>released.product.revision,"New releases run the shorter route")
	check(released.route==[0,1,0,2],"The earlier release had the longer route")
	model.set_product_plan(1,1)
	cash=model.s.cash
	model.set_product_plan(1,1,true)
	check(model.s.cash==cash,"Engineering is paid once per design")
	var made: Dictionary=catalog.item_definition(0,1,2,Model.TYPES,Model.DURATIONS,true)
	check(made.routes[0].ops.size()==3,"The item revision carries the shorter route")

## #1257 (ACC-4044): the player finds the choice on the Products panel, reads the three options and saves it with the panel's own controls.
func simplify_screen() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	game.model.set_product_plan(1,1)
	var panel=game.product_panel
	panel.open()
	var shown: String=panel.comparison.text
	check(panel.is_visible_in_tree() and panel.simplify_box.is_visible_in_tree() and not panel.simplify_box.button_pressed,"The Products panel offers the simpler design")
	check(shown.contains("Current design: ") and shown.contains("Simplified: ") and shown.contains("Current + one more machine: "),"The panel compares it with today's design and another machine: "+shown)
	var released: Dictionary=game.model.s.jobs[0].duplicate(true)
	var cash: float=game.model.s.cash
	var save: Button=panel.find_children("*","Button",true,false).filter(func(button): return button.text=="Save configuration for next shift")[0]
	panel.simplify_box.button_pressed=true
	check(game.model.s.cash==cash,"Ticking the box spends nothing")
	save.pressed.emit()
	check(game.model.s.business.product_plan.simplified and game.model.s.cash==cash-Model.Catalog.SIMPLIFICATIONS[1].cost,"Saving keeps the simpler design and pays its engineering once")
	check(game.model.s.jobs[0]==released,"The released order is unchanged")
	var other: int=-1
	for index in panel.module_picker.item_count:
		if not Model.Catalog.SIMPLIFICATIONS.has(panel.module_picker.get_item_id(index)): other=index
	panel.open()
	check(panel.simplify_box.button_pressed,"The saved choice is shown when the panel opens again")
	panel.module_picker.select(other)
	panel.module_picker.item_selected.emit(other)
	check(other>=0 and not panel.simplify_box.visible,"A product without a simpler design offers none")
	game.queue_free()
	await process_frame

## #989 (ACC-3672): customer orders follow the route the player drew, and a check drawn earlier finds a poor fit
## before more work goes into the batch.
func drawn_route() -> void:
	var model=Model.new()
	model.start_business(1)
	model.set_product_plan(8,1)
	var made: Dictionary=Model.Catalog.item_definition(0,8,1,Model.TYPES,Model.DURATIONS)
	check(Model.RouteModel.configure(model,{"items":made.items,"routes":made.routes,"machines":made.machines}).is_empty(),"The coated product has a definition")
	check(model.product_route(0,8,false)==[0,1,6,2],"Nothing drawn: the catalogue route")
	var route: Dictionary=model.s.production_definition.routes[0]
	var coat: String=route.ops[2].id
	Model.RouteModel.add_op(route,"Inspection",Model.DURATIONS[2],true)
	var links: Array=[[route.ops[0].id,route.ops[1].id],[route.ops[1].id,"added-1"],["added-1",coat],[coat,route.ops[3].id]]
	route.merge(Model.RouteModel.redrawn(route,links),true)
	Model.RouteModel.aim_rework(route)
	route.drawn=true
	check(Model.RouteModel.op_index(route)["added-1"].rework_to==route.ops[1].id,"A failed piece goes back to the work before the check")
	check(model.product_route(0,8,false)==[0,1,2,6,2],"The drawing is the route: "+str(model.product_route(0,8,false)))
	model.configure_contract(0)
	var job: Dictionary=model.s.jobs[0]
	check(job.route==[0,1,2,6,2] and job.product.drawn,"New customer orders follow it")
	check(model.workplace_stages().has(6),"The added stage counts as used")
	job.spec=2
	job.erase("setup_checked")
	var bench: int=model.s.stations.find_custom(func(station): return int(station.kind)==Model.INSPECTION)
	model.advance_operation(job)
	model.advance_operation(job)
	model.finish_station_batch(bench,job)
	check(job.stage==Model.ASSEMBLY and job.route_index==1 and job.reworked,"The early check sends a poor fit back before it is coated")
	check(int(model.s.quality.first_checks)==1 and int(model.s.quality.first_passes)==0,"It counts as a failed first check")
	model.advance_operation(job)
	model.finish_station_batch(bench,job)
	check(job.stage==6 and job.route_index==3,"Once put right it goes on to coating")
	route.ops=route.ops.filter(func(op): return op.id!=coat)
	for op in route.ops: op.predecessors=op.predecessors.filter(func(id): return id!=coat)
	check(model.product_route(0,8,false)==[0,1,6,2],"A drawing without work the customer pays for is not used")
